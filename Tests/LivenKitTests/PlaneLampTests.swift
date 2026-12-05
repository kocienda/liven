import XCTest
@testable import LivenKit

/// A shape with `faces` is a plane: turned from its light it takes its color's dimmer tone, half a tone at the
/// light's amount. A plane that names a lamp of its light is tinted, right after it is painted, in concentric steps
/// about the lamp, each its share of the way to the lamp's color, at the opacity its `glass` thing stands at.
final class PlaneLampTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-plane-\(UUID().uuidString)")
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
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= 2 }
    }

    func hex(_ c: CGColor) -> String {
        let k = Ink.components(c).map { Int(($0 * 255).rounded()) }
        return String(format: "#%02x%02x%02x", k[0], k[1], k[2])
    }

    let head = "size = [600, 800]\n[style]\nname = \"neomod\"\n"
    let light = "[light]\nsky = \"#b9dfea\"\n"
    let lamp = "[[light.lamp]]\nid = \"lamp\"\nat = [300, 400]\nreach = 250\nsteps = 2\n"

    func wall(_ extra: String) -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"wall\"\nradius = 0\nat = [300, 400]\nsize = [600, 800]\ncolor = \"#f3deb4\"\n" + extra
    }

    func testAPlaneTakesItsLitOrDimmerTone() throws {
        let style = try scene(head + light + wall("")).env.style
        let dim = try Shade.of("#f3deb4", depth: 0.5, style: style)
        for (faces, want) in [("right", dim), ("front", "#f3deb4"), ("up", "#f3deb4"), ("[0.2, 0, 0.8]", "#f3deb4"), ("[0.8, 0, 0.2]", dim)] {
            let value = faces.hasPrefix("[") ? faces : "\"\(faces)\""
            let s = try scene(head + light + wall("faces = \(value)\n"))
            for painter in [Painter.coreGraphics, .gpu] {
                XCTAssertTrue(near(pixel(try picture(s, painter), (300, 400)), want), "\(faces) \(painter)")
            }
        }
        // A wall turned from the light on a panel is dim too, by the manner's light from the upper left.
        let panel = pixel(try picture(try scene(head + wall("faces = \"right\"\n")), .coreGraphics), (300, 400))
        XCTAssertTrue(near(panel, dim), "\(panel) against \(dim)")
    }

    func testALampTintsItsPlaneInSteps() throws {
        let s = try scene(head + light + lamp + wall("lamp = \"lamp\"\n"))
        let tone = rgb("#f3deb4"), warm = rgb("#fff3cf")
        let outer = hex(Ink.mix(tone, warm, 1.0 / 3)), inner = hex(Ink.mix(tone, warm, 2.0 / 3))
        for painter in [Painter.coreGraphics, .gpu] {
            let b = try picture(s, painter)
            XCTAssertTrue(near(pixel(b, (500, 400)), outer), "\(painter): 200 px out, the outer step, \(pixel(b, (500, 400))) against \(outer)")
            XCTAssertTrue(near(pixel(b, (400, 400)), inner), "\(painter): 100 px out, the inner step")
            XCTAssertTrue(near(pixel(b, (300, 100)), "#f3deb4"), "\(painter): 300 px out, the wall")
        }
    }

    func testAnUnlitGlassShowsTheWallAlone() throws {
        let bulb = "[[shape]]\nkind = \"disc\"\nid = \"bulb\"\nat = [300, 400]\nsize = 20\ncolor = \"#fff3cf\"\nopacity = 0\n"
        let s = try scene(head + light + lamp + "glass = \"bulb\"\n" + wall("lamp = \"lamp\"\n") + bulb)
        for painter in [Painter.coreGraphics, .gpu] {
            let b = try picture(s, painter)
            XCTAssertTrue(near(pixel(b, (500, 400)), "#f3deb4"), "\(painter)")
            XCTAssertTrue(near(pixel(b, (400, 400)), "#f3deb4"), "\(painter)")
        }
    }

    func testAShotsLampFindsItsGlassAmongTheShotsThings() throws {
        // A shot's own light names its glass bare, as the shot writes its things; the shot knows it as `a/bulb`.
        let text = """
        size = [600, 800]
        [style]
        name = "neomod"

        [shots]
        shoot = "voice-over"

        [shot.a]
        length = 1

        [shot.a.light]
        sky = "#b9dfea"

        [[shot.a.light.lamp]]
        id = "lamp"
        at = [300, 400]
        reach = 250
        steps = 2
        glass = "bulb"

        [[shot.a.shape]]
        kind = "rect"
        id = "wall"
        radius = 0
        at = [300, 400]
        size = [600, 800]
        color = "#f3deb4"
        lamp = "lamp"

        [[shot.a.shape]]
        kind = "disc"
        id = "bulb"
        at = [300, 400]
        size = 20
        color = "#fff3cf"
        opacity = 0
        """
        let s = try scene(text)
        guard case .shape(let wall)? = s.named["a/wall"], case .shape(let bulb)? = s.named["a/bulb"] else { return XCTFail("no wall or bulb") }
        guard case .shape(let glass)? = s.actors[wall].glass else { return XCTFail("the lamp found no glass") }
        XCTAssertEqual(glass, bulb)
        // The bulb is out, so the wall shows alone.
        XCTAssertTrue(near(pixel(try picture(s, .coreGraphics), (500, 400)), "#f3deb4"))
    }

    func testTheRefusals() throws {
        func refusal(_ text: String) -> String {
            do { _ = try scene(text); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(head + light + lamp + wall("lamp = \"nope\"\n")).contains("which no lamp of its light is"))
        XCTAssertTrue(refusal(head + wall("lamp = \"lamp\"\n")).contains("stands under none"))
        XCTAssertTrue(refusal(head + light + lamp.replacingOccurrences(of: "steps = 2", with: "steps = 7") + wall("")).contains("1 to 6"))
        XCTAssertTrue(refusal(head + light + lamp.replacingOccurrences(of: "reach = 250\n", with: "") + wall("")).contains("reach"))
        XCTAssertTrue(refusal(head + light + wall("faces = \"sideways\"\n")).contains("the way a plane faces"))
        XCTAssertTrue(refusal(head + light + "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\nfaces = \"up\"\n").contains("no written `color`"))
        XCTAssertTrue(refusal(head + light + lamp + "glass = \"nope\"\n" + wall("lamp = \"lamp\"\n")).contains("`glass` names `nope`"))
    }
}
