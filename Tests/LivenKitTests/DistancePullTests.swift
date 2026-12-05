import XCTest
@testable import LivenKit

/// A group or a use with `distance` stands far: every color painted in it is mixed toward its light's sky by that
/// share, roles and hex alike, its defaults, a `frame.color`, its contact shadow and a gradient's stops too, nested
/// distances combining as `1 − (1 − a)(1 − b)`.
final class DistancePullTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-pull-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        // A member of two plates, the light enamel over its shade.
        let member = """
        about = "two plates"

        [[shape]]
        kind = "rect"
        id = "top"
        radius = 0
        at = [0, -50]
        size = [100, 100]
        color = "cream"

        [[shape]]
        kind = "rect"
        id = "bottom"
        radius = 0
        at = [0, 50]
        size = [100, 100]
        color = "cream-shade"
        """
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/plates.toml"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func picture(_ s: Scene, _ painter: Painter, at t: Double = 0) throws -> LookBitmap {
        try LookBitmap(try Painter.during(painter) { try s.image(at: t, scale: 1, ground: true) })
    }

    func pixel(_ b: LookBitmap, _ p: (Double, Double)) -> [UInt8] {
        let i = (Int(p.1) * b.width + Int(p.0)) * 4
        return Array(b.bytes[i..<i + 4])
    }

    func near(_ a: [UInt8], _ hex: String, by most: Int = 2) -> Bool {
        guard let (rgb, _) = Shade.parse(hex) else { return false }
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= most }
    }

    let head = "size = [600, 800]\n[style]\nname = \"neomod\"\n"
    let light = "[light]\nsky = \"#b9dfea\"\n"

    func plates(_ extra: String = "") -> String {
        "[[shape]]\ncast-member = \"plates\"\nid = \"far\"\nat = [300, 300]\n" + extra
    }

    func testAFarUseIsMixedTowardTheSky() throws {
        // The spike's hand-mixed far tones: `cream` and `cream-shade` toward the sky by 0.55.
        let blank = "[[shape]]\nkind = \"rect\"\nradius = 0\nin = \"back\"\nat = [0, 0]\nsize = [100, 100]\n"
        let s = try scene(head + light + "[group.back]\nat = [300, 600]\ndistance = 0.55\n" + plates("distance = 0.55\n") + blank)
        let blue = Pull(sky: "#b9dfea", share: 0.55).apply(hex: try s.env.style.hex("blue"))
        for painter in [Painter.coreGraphics, .gpu] {
            let b = try picture(s, painter)
            XCTAssertTrue(near(pixel(b, (300, 250)), "#d5e5e1"), "\(painter): cream far, \(pixel(b, (300, 250)))")
            XCTAssertTrue(near(pixel(b, (300, 350)), "#bbccc7"), "\(painter): cream-shade far, \(pixel(b, (300, 350)))")
            XCTAssertTrue(near(pixel(b, (300, 600)), blue), "\(painter): a rect's default blue, pulled")
        }
        // The style the movie is read in is the one as written, after.
        XCTAssertEqual(try s.env.style.hex("cream"), "#f7ecd7")
    }

    func testAFrameColorIsPulled() throws {
        let rect = "[[shape]]\nkind = \"rect\"\nradius = 0\nin = \"back\"\nat = [0, 0]\nsize = [100, 100]\ncolor = \"red\"\nframe = { color = \"= 'cream'\" }\n"
        let s = try scene("end = 1\n" + head + light + "[group.back]\nat = [300, 300]\ndistance = 0.55\n" + rect)
        for painter in [Painter.coreGraphics, .gpu] {
            XCTAssertTrue(near(pixel(try picture(s, painter), (300, 300)), "#d5e5e1"), "\(painter)")
        }
    }

    func testNestedDistancesCombine() throws {
        let s = try scene(head + light + "[group.back]\nat = [0, 0]\ndistance = 0.3\n" + plates("in = \"back\"\ndistance = 0.3\n"))
        let use = try XCTUnwrap(s.groups.firstIndex { $0.castMember == "plates" })
        XCTAssertEqual(try XCTUnwrap(s.groups[use].pull).share, 0.51, accuracy: 1e-9)
        let want = Pull(sky: "#b9dfea", share: 0.51).apply(hex: "#f7ecd7")
        for painter in [Painter.coreGraphics, .gpu] {
            XCTAssertTrue(near(pixel(try picture(s, painter), (300, 250)), want), "\(painter)")
        }
    }

    func testTheContactShadowIsTheFloorsShadePulled() throws {
        let floor = "[[shape]]\nkind = \"rect\"\nid = \"floor\"\nradius = 0\nat = [300, 600]\nsize = [600, 400]\ncolor = \"#e0b07a\"\n"
        let block = "[[shape]]\nkind = \"rect\"\nin = \"back\"\nradius = 0\nat = [0, 0]\nsize = [100, 200]\ncolor = \"red\"\n"
        let s = try scene(head + light + floor + "[group.back]\nat = [300, 400]\ndistance = 0.55\nfloor = \"floor\"\n" + block)
        let g = try XCTUnwrap(s.groups.firstIndex { $0.name == "back" })
        let c = try XCTUnwrap(s.contact(.group(g), at: 0))
        let shade = try Shade.of("#e0b07a", depth: 1, style: s.env.style)
        let want = Pull(sky: "#b9dfea", share: 0.55).apply(hex: shade)
        let got = Ink.components(c.color).map { Int(($0 * 255).rounded()) }
        XCTAssertTrue(near(got.map { UInt8($0) }, want, by: 1), "\(got) against \(want)")
        for painter in [Painter.coreGraphics, .gpu] {
            XCTAssertTrue(near(pixel(try picture(s, painter), (322, 505)), want), "\(painter)")
        }
    }

    func testAGradientsStopsArePulled() throws {
        let pull = Pull(sky: "#b9dfea", share: 0.55)
        func rect(_ from: String, _ to: String) -> String {
            "[[shape]]\nkind = \"rect\"\nradius = 0\nin = \"back\"\nat = [0, 0]\nsize = [300, 300]\ncolor = { from = \"\(from)\", to = \"\(to)\" }\n"
        }
        let far = try scene(head + light + "[group.back]\nat = [300, 400]\ndistance = 0.55\n" + rect("#000000", "red"))
        let byHand = try scene(head + light + "[group.back]\nat = [300, 400]\n" + rect(pull.apply(hex: "#000000"), pull.apply(hex: try far.env.style.hex("red"))))
        for painter in [Painter.coreGraphics, .gpu] {
            let result = LookComparison.compare(try picture(byHand, painter), try picture(far, painter))
            XCTAssertTrue(result.passes, "\(painter): \(result)")
        }
    }

    func testFramesDrawnTogetherEqualFramesDrawnAlone() throws {
        let rect = "[[shape]]\nkind = \"rect\"\nradius = 0\nin = \"back\"\nat = [0, 0]\nsize = [200, 200]\ncolor = \"red\"\nframe = { color = \"= if t < 1 then 'cream' else 'blue'\", tilt = \"= 20 * t\" }\n"
        let s = try scene("end = 2\n" + head + light + "[group.back]\nat = [300, 400]\ndistance = 0.4\n" + plates("distance = 0.55\n") + rect)
        let times = (0..<12).map { Double($0) / 6 }
        let alone = try times.map { try picture(s, .coreGraphics, at: $0).bytes }
        var together = [[UInt8]?](repeating: nil, count: times.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: times.count) { k in
            let b = try? picture(s, .coreGraphics, at: times[k]).bytes
            lock.lock(); together[k] = b; lock.unlock()
        }
        for k in times.indices { XCTAssertEqual(together[k], alone[k], "frame at \(times[k])") }
    }

    func testTheRefusals() throws {
        func refusal(_ text: String) -> String {
            do { _ = try scene(text); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(head + plates("distance = 0.5\n")).contains("stands under none"))
        XCTAssertTrue(refusal(head + light + plates("distance = 1.5\n")).contains("a distance is 0"))
        XCTAssertTrue(refusal(head + light + "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ndistance = 0.5\n").contains("distance"))
    }
}
