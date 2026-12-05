import XCTest
@testable import LivenKit

/// A limb lit in two tones: its color on the side toward the light, its `shade` on the side away from it, the edge
/// parallel to the bone at `lit` of its width, whichever way it or its group is turned or flipped; and `facing`.
final class TwoToneLimbTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-limb-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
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

    func picture(_ s: Scene, _ painter: Painter) throws -> LookBitmap {
        try LookBitmap(try Painter.during(painter) { try s.image(at: 0, scale: 1, ground: true) })
    }

    /// The pixel at `p` as its four bytes.
    func pixel(_ b: LookBitmap, _ p: (Double, Double)) -> [UInt8] {
        let i = (Int(p.1) * b.width + Int(p.0)) * 4
        return Array(b.bytes[i..<i + 4])
    }

    func near(_ a: [UInt8], _ hex: String) -> Bool {
        guard let (rgb, _) = Shade.parse(hex) else { return false }
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= 3 }
    }

    let head = "size = [400, 400]\n[style]\nname = \"neomod\"\n"

    /// One case: the limb's ends in its group, the group's tilt and scale, and the bone's direction in the frame.
    struct Case { var name: String; var from: [Double]; var to: [Double]; var tilt: Double; var scale: String; var bone: (Double, Double) }

    let cases = [
        Case(name: "tilt 0", from: [-100, 0], to: [100, 0], tilt: 0, scale: "1", bone: (1, 0)),
        Case(name: "tilt 90", from: [0, -100], to: [0, 100], tilt: 0, scale: "1", bone: (0, 1)),
        Case(name: "tilt 180", from: [100, 0], to: [-100, 0], tilt: 0, scale: "1", bone: (-1, 0)),
        Case(name: "tilt 270", from: [0, 100], to: [0, -100], tilt: 0, scale: "1", bone: (0, -1)),
        Case(name: "group turned 90", from: [-100, 0], to: [100, 0], tilt: 90, scale: "1", bone: (0, 1)),
        Case(name: "group mirrored", from: [-100, 0], to: [100, 0], tilt: 0, scale: "[-1, 1]", bone: (-1, 0)),
    ]

    func limb(_ c: Case, _ paint: String) -> String {
        "[[shape]]\nkind = \"limb\"\nin = \"g\"\nfrom = [\(c.from[0]), \(c.from[1])]\nto = [\(c.to[0]), \(c.to[1])]\nwidth = 60\nshadow = false\n" + paint
    }

    func group(_ c: Case) -> String { "[group.g]\nat = [200, 200]\ntilt = \(c.tilt)\nscale = \(c.scale)\n" }

    func testALitLimbIsItsShadeUnderItsColorClippedToTheLightsSide() throws {
        let away = (0.894427, 0.447214)
        let red = "#e2262c"
        for c in cases {
            let lit = try scene(head + group(c) + limb(c, "color = \"red\"\nlit = 0.64\n"))
            let shade = try lit.env.style.hex("red-shade")
            // The normal to the bone on the side away from the light, and the band toward the light as a rect.
            var n = (-c.bone.1, c.bone.0)
            if n.0 * away.0 + n.1 * away.1 < 0 { n = (-n.0, -n.1) }
            let edge = 0.14 * 60
            let center = (200 + n.0 * (edge - 500), 200 + n.1 * (edge - 500))
            let angle = atan2(c.bone.1, c.bone.0) * 180 / .pi
            let half = "[[shape]]\nkind = \"rect\"\nid = \"half\"\nradius = 0\nhide = true\nat = [\(center.0), \(center.1)]\nsize = [2000, 1000]\ntilt = \(angle)\n"
            let reference = try scene(head + group(c) + half + limb(c, "color = \"\(shade)\"\n") + limb(c, "color = \"red\"\nclip = \"half\"\n"))
            for painter in [Painter.coreGraphics, .gpu] {
                let now = try picture(lit, painter), then = try picture(reference, painter)
                let result = LookComparison.compare(then, now)
                XCTAssertTrue(result.passes, "\(c.name) \(painter): \(result)")
                XCTAssertTrue(near(pixel(now, (200 + n.0 * 20, 200 + n.1 * 20)), shade), "\(c.name) \(painter): the side away from the light")
                XCTAssertTrue(near(pixel(now, (200 - n.0 * 20, 200 - n.1 * 20)), red), "\(c.name) \(painter): the side toward the light")
            }
        }
    }

    /// A `frame.color` carries the shade side with it where the limb names no `shade`, so a limb that turns from
    /// near to far changes both its tones; a written `shade` stays as written.
    func testAFrameColorCarriesTheShadeSideItNamesNone() throws {
        let c = cases[0]
        let framed = "color = \"red\"\nlit = 0.64\nframe = { color = \"= if t < 1 then 'red' else 'cream'\" }\n"
        let following = try scene("end = 2\n" + head + group(c) + limb(c, framed))
        let written = try scene("end = 2\n" + head + group(c) + limb(c, framed + "shade = \"black\"\n"))
        let style = following.env.style
        for painter in [Painter.coreGraphics, .gpu] {
            func at(_ s: Scene, _ t: Double) throws -> LookBitmap { try LookBitmap(try Painter.during(painter) { try s.image(at: t, scale: 1, ground: true) }) }
            XCTAssertTrue(near(pixel(try at(following, 0), (200, 220)), try style.hex("red-shade")), "\(painter): red's shade")
            let later = try at(following, 1.5)
            XCTAssertTrue(near(pixel(later, (200, 220)), try style.hex("cream-shade")), "\(painter): cream's shade, \(pixel(later, (200, 220)))")
            XCTAssertTrue(near(pixel(later, (200, 180)), try style.hex("cream")), "\(painter): cream")
            XCTAssertTrue(near(pixel(try at(written, 1.5), (200, 220)), try style.hex("black")), "\(painter): the written shade")
        }
    }

    func testAnUnlitLimbDrawsAsBeforeAndALightStraightOnDrawsItsColorAlone() throws {
        let plain = Case(name: "plain", from: [-100, 0], to: [100, 0], tilt: 0, scale: "1", bone: (1, 0))
        let unlit = try scene(head + group(plain) + limb(plain, "color = \"red\"\n"))
        let headOn = try scene(head + "[light]\nsky = \"#b9dfea\"\nfrom = [0, 0, 1]\n" + group(plain) + limb(plain, "color = \"red\"\nlit = 0.64\n"))
        for painter in [Painter.coreGraphics, .gpu] {
            XCTAssertEqual(try picture(unlit, painter), try picture(headOn, painter), "\(painter)")
        }
    }

    func testTheDefaultShadeIsTheColorsShadeAtTheLightsAmount() throws {
        let plain = Case(name: "plain", from: [-100, 0], to: [100, 0], tilt: 0, scale: "1", bone: (1, 0))
        let s = try scene(head + "[light]\nsky = \"#b9dfea\"\namount = 0.5\n" + group(plain) + limb(plain, "color = \"red\"\nlit = 0.64\n"))
        let shade = try Shade.of("red", depth: 0.5, style: s.env.style)
        XCTAssertTrue(near(pixel(try picture(s, .coreGraphics), (220, 220)), shade))
        let given = try scene(head + group(plain) + limb(plain, "color = \"red\"\nlit = 0.64\nshade = \"#123456\"\n"))
        XCTAssertTrue(near(pixel(try picture(given, .coreGraphics), (220, 220)), "#123456"))
    }

    func testTheRefusals() throws {
        let plain = Case(name: "plain", from: [-100, 0], to: [100, 0], tilt: 0, scale: "1", bone: (1, 0))
        func refusal(_ paint: String) -> String {
            do { _ = try scene(head + group(plain) + limb(plain, paint)); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal("color = \"red\"\nlit = 1.5\n").contains("from 0 to 1"))
        XCTAssertTrue(refusal("color = \"red\"\nlit = 0.5\nfill = false\nstroke = \"ink\"\n").contains("no body"))
        XCTAssertTrue(refusal("color = { from = \"#000000\", to = \"#ffffff\" }\nlit = 0.5\nshade = \"ink\"\n").contains("not a gradient"))
        XCTAssertTrue(refusal("color = \"red\"\nshade = \"ink\"\n").contains("goes with `lit`"))
    }

    func testFacingReadsTheLight() throws {
        let s = try scene(head + "[[shape]]\nkind = \"disc\"\nat = [200, 200]\nsize = 40\n")
        guard case .number(let toward) = try Bingo.evaluate("= facing([0, 0, 1])", in: s.scope),
              case .number(let across) = try Bingo.evaluate("= facing([1, 0, 0])", in: s.scope),
              case .number(let flat) = try Bingo.evaluate("= facing([2, 0])", in: s.scope) else { return XCTFail("not numbers") }
        XCTAssertEqual(toward, 0.922, accuracy: 0.001)
        XCTAssertEqual(across, -0.346, accuracy: 0.001)
        XCTAssertEqual(flat, -0.346, accuracy: 0.001)
        XCTAssertThrowsError(try Bingo.evaluate("= facing([0, 0])", in: s.scope))
        let lit = try scene(head + "[light]\nsky = \"#b9dfea\"\nfrom = [0, 3, 4]\n[[shape]]\nkind = \"disc\"\nat = [200, 200]\nsize = 40\n")
        XCTAssertEqual(try Bingo.evaluate("= facing([0, 1, 0])", in: lit.scope), .number(0.6))
    }
}
