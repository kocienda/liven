import XCTest
@testable import LivenKit

/// A cast shade: a `path` with `cast`, `onto` and `reach`, the caster's outline moved away from the light by its
/// reach at its group's scale and laid on the receiver's, in the receiver's color's shade unless it gives its own.
final class CastShadeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-cast-\(UUID().uuidString)")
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
    /// The panel's light, `from` about (-0.346, -0.173), falls away across the frame along this.
    let away = (0.894427, 0.447214)

    func group(scale: Double) -> String { "[group.g]\nat = [200, 200]\nscale = \(scale)\n" }

    func rect(_ id: String, at: (Double, Double), size: (Double, Double), color: String, extra: String = "") -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\nin = \"g\"\nradius = 0\nshadow = false\nat = [\(at.0), \(at.1)]\nsize = [\(size.0), \(size.1)]\ncolor = \"\(color)\"\n" + extra
    }

    let arm = (at: (-30.0, -10.0), size: (30.0, 80.0))
    let chest = (at: (10.0, 10.0), size: (80.0, 100.0))

    func cast(_ extra: String = "") -> String {
        "[[shape]]\nkind = \"path\"\nin = \"g\"\ncast = \"arm\"\nonto = \"chest\"\nreach = 8\nshadow = false\n" + extra
    }

    /// The same picture built by hand: the arm copied, moved `moved` in its group, clipped to the chest.
    func reference(_ light: String, scale: Double, moved: (Double, Double), color: String) throws -> Scene {
        let copy = rect("copy", at: (arm.at.0 + moved.0, arm.at.1 + moved.1), size: arm.size, color: color, extra: "clip = \"chest\"\n")
        return try scene(head + light + group(scale: scale) + rect("arm", at: arm.at, size: arm.size, color: "red") + rect("chest", at: chest.at, size: chest.size, color: "cream") + copy)
    }

    func testACastShadeIsTheCasterMovedAwayFromTheLightOnTheReceiver() throws {
        for (light, scale, moved) in [("", 1.0, (8 * away.0, 8 * away.1)),
                                      ("", 2.0, (8 * away.0, 8 * away.1)),
                                      ("[light]\nsky = \"#b9dfea\"\nfrom = [0, 0, 1]\n", 1.0, (0.0, 0.0))] {
            let made = try scene(head + light + group(scale: scale) + rect("arm", at: arm.at, size: arm.size, color: "red") + rect("chest", at: chest.at, size: chest.size, color: "cream") + cast())
            let shade = try made.env.style.hex("cream-shade")
            let by = try reference(light, scale: scale, moved: moved, color: shade)
            for painter in [Painter.coreGraphics, .gpu] {
                let now = try picture(made, painter), then = try picture(by, painter)
                let result = LookComparison.compare(then, now)
                XCTAssertTrue(result.passes, "scale \(scale) \(light.isEmpty ? "panel" : "head on") \(painter): \(result)")
            }
            // Inside the chest just past the arm's right edge: in shade where the light moves the arm's shade there.
            let edge = (200 + (arm.at.0 + arm.size.0 / 2 + 4) * scale, 200 + 20 * scale)
            let p = pixel(try picture(made, .coreGraphics), edge)
            if moved.0 > 0 {
                XCTAssertTrue(near(p, shade), "scale \(scale): the shade reaches past the arm")
            } else {
                XCTAssertTrue(near(p, try made.env.style.hex("cream")), "head on: nothing moves")
            }
        }
    }

    func testItsColor() throws {
        let made = try scene(head + group(scale: 1) + rect("arm", at: arm.at, size: arm.size, color: "red") + rect("chest", at: chest.at, size: chest.size, color: "cream") + cast())
        XCTAssertTrue(near(pixel(try picture(made, .coreGraphics), (200 - 15 + 4, 200 + 20)), try made.env.style.hex("cream-shade")))
        let given = try scene(head + group(scale: 1) + rect("arm", at: arm.at, size: arm.size, color: "red") + rect("chest", at: chest.at, size: chest.size, color: "cream") + cast("color = \"#123456\"\n"))
        XCTAssertTrue(near(pixel(try picture(given, .coreGraphics), (200 - 15 + 4, 200 + 20)), "#123456"))
        let half = try scene(head + "[light]\nsky = \"#b9dfea\"\namount = 0.5\n" + group(scale: 1) + rect("arm", at: arm.at, size: arm.size, color: "red") + rect("chest", at: chest.at, size: chest.size, color: "cream") + cast())
        XCTAssertTrue(near(pixel(try picture(half, .coreGraphics), (200 - 15 + 4, 200 + 20)), try Shade.of("cream", depth: 0.5, style: half.env.style)))
    }

    /// A cast shade's `frame` fades it and sets its depth, which place nothing: one faded out draws nothing, and one
    /// set in front of its caster lies over it. Any other `frame` key is refused.
    func testItsFrameFadesItAndSetsItsDepth() throws {
        let body = group(scale: 1) + rect("chest", at: chest.at, size: chest.size, color: "cream") + rect("arm", at: arm.at, size: arm.size, color: "red")
        let shade = (200 - 15 + 4.0, 200 + 20.0)
        let faded = try scene("end = 2\n" + head + body + cast("frame = { opacity = \"= if t < 1 then 1 else 0\" }\n"))
        let cream = try faded.env.style.hex("cream"), deep = try faded.env.style.hex("cream-shade")
        for painter in [Painter.coreGraphics, .gpu] {
            func at(_ s: Scene, _ t: Double) throws -> LookBitmap { try LookBitmap(try Painter.during(painter) { try s.image(at: t, scale: 1, ground: true) }) }
            XCTAssertTrue(near(pixel(try at(faded, 0), shade), deep), "\(painter): shown")
            XCTAssertTrue(near(pixel(try at(faded, 1.5), shade), cream), "\(painter): faded out")
            // Written before the chest it would lie under it; its `z` puts it over the chest and under the arm.
            let early = try scene("end = 1\n" + head + group(scale: 1) + cast("frame = { z = \"= 1\" }\n") + rect("chest", at: chest.at, size: chest.size, color: "cream") + rect("arm", at: arm.at, size: arm.size, color: "red", extra: "z = 2\n"))
            XCTAssertTrue(near(pixel(try at(early, 0), shade), deep), "\(painter): over the chest by its z")
            XCTAssertTrue(near(pixel(try at(early, 0), (200 - 30, 200 - 10)), try early.env.style.hex("red")), "\(painter): under the arm")
        }
        do { _ = try scene(head + body + cast("frame = { at = \"= [0, 0]\" }\n")); XCTFail("a frame.at") } catch {
            XCTAssertTrue("\(error)".contains("takes `opacity` and `z` alone"), "\(error)")
        }
    }

    func testTheRefusals() throws {
        func refusal(_ chestColor: String, _ extra: String) -> String {
            let chestTable = "[[shape]]\nkind = \"rect\"\nid = \"chest\"\nin = \"g\"\nat = [10, 10]\nsize = [80, 100]\n" + chestColor
            do { _ = try scene(head + group(scale: 1) + rect("arm", at: arm.at, size: arm.size, color: "red") + chestTable + extra); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal("color = \"cream\"\n", cast("d = \"M0 0 L1 1\"\n")).contains("beside `cast`"))
        XCTAssertTrue(refusal("color = { from = \"#000000\", to = \"#ffffff\" }\n", cast()).contains("in a gradient"))
        XCTAssertTrue(refusal("", cast()).contains("no written `color`"))
        XCTAssertTrue(refusal("color = \"cream\"\n", "[[shape]]\nkind = \"path\"\ncast = \"arm\"\nonto = \"chest\"\nreach = 0\n").contains("more than 0"))
        XCTAssertTrue(refusal("color = \"cream\"\n", "[[shape]]\nkind = \"path\"\ncast = \"nope\"\nonto = \"chest\"\nreach = 4\ncolor = \"ink\"\n").contains(".cast` names `nope`"))
    }
}
