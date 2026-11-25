import XCTest
@testable import LivenKit

/// Tooled's two built-in looks, `tooled` by day and `tooled-night`, and a style's twin, the other half it names.
final class TooledStyleTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-tooled-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    func testBothLooksLoadWithTooledsHandTypeAndNoShadow() throws {
        for name in ["tooled", "tooled-night"] {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            XCTAssertEqual(style.name, name)
            XCTAssertEqual(style.font, "IBMPlexSerif-Bold", name)
            XCTAssertEqual(style.shadow.alpha, 0, name)
            var hand = Style.Drawing()
            hand.wobble = 3
            XCTAssertEqual(style.drawing, hand, name)
            XCTAssertEqual(style.drawing.line(at: 240), 6)
            XCTAssertEqual(style.drawing.line(at: 24), 1)
            for role in ["hide", "line", "edge", "letter", "cobalt", "barn", "sun", "leaf", "peony", "cream", "walnut", "coal"] {
                XCTAssertNotNil(style.palette[role], "\(name) lacks \(role)")
            }
            // The roles a scene written for another look names are drawn in Tooled's paints.
            XCTAssertEqual(style.palette["blue"], style.palette["cobalt"])
            XCTAssertEqual(style.palette["red"], style.palette["barn"])
        }
        XCTAssertTrue(Style.builtIn.contains("tooled"))
        XCTAssertTrue(Style.builtIn.contains("tooled-night"))
        // Only Tooled draws by a hand that strays in motion.
        for name in ["liven", "tug"] { XCTAssertEqual(try Style.load(name: name, dir: nil, overrides: [:]).drawing.wobble, 0, name) }
    }

    /// A scene written when the looks were Carved's still draws: `carved` and `carved-night` load as `tooled` and
    /// `tooled-night`, by those names so the twin switch still finds its other half, and are never offered.
    func testTheFormerCarvedNamesLoadAsTooled() throws {
        for (old, new) in ["carved": "tooled", "carved-night": "tooled-night"] {
            let style = try Style.load(name: old, dir: nil, overrides: [:])
            XCTAssertEqual(style.name, new)
            XCTAssertEqual(style.palette, try Style.load(name: new, dir: nil, overrides: [:]).palette, old)
        }
        XCTAssertFalse(Style.builtIn.contains("carved"))
        // A styles folder's own `carved.toml` is still the file it names.
        try "[palette]\nink = \"#123456\"\n".write(to: scratch.appendingPathComponent("carved.toml"), atomically: true, encoding: .utf8)
        let own = try Style.load(name: "carved", dir: scratch, overrides: [:])
        XCTAssertEqual(own.name, "carved")
        XCTAssertEqual(own.palette["ink"], "#123456")
    }

    /// Nothing changes between the two but the ground, `letter` and `edge`, the light edge dimmed by night.
    func testThePairDiffersOnlyInTheGroundLetterAndEdge() throws {
        let day = try Style.load(name: "tooled", dir: nil, overrides: [:])
        let night = try Style.load(name: "tooled-night", dir: nil, overrides: [:])
        var dayPalette = day.palette, nightPalette = night.palette
        XCTAssertEqual(dayPalette.removeValue(forKey: "letter"), "#55300f")
        XCTAssertEqual(nightPalette.removeValue(forKey: "letter"), "#f6efe0")
        XCTAssertEqual(dayPalette.removeValue(forKey: "edge"), "#f7dcaa")
        XCTAssertEqual(nightPalette.removeValue(forKey: "edge"), "#9a7448")
        XCTAssertLessThan(Style.lightness("#9a7448"), Style.lightness("#f7dcaa"), "the night's edge is the dimmer")
        XCTAssertEqual(dayPalette, nightPalette)
        XCTAssertEqual(day.ground.color, "#d39a55")
        XCTAssertEqual(day.ground.color, day.palette["hide"], "the day ground is the color of hide")
        XCTAssertEqual(day.ground.pattern, "plain")
        XCTAssertEqual(night.ground.color, "#1c1c1e")
        XCTAssertEqual(night.ground.pattern, "dots")
        XCTAssertEqual(day.font, night.font)
        XCTAssertEqual(day.drawing, night.drawing)
        XCTAssertEqual(day.shadow.alpha, night.shadow.alpha)
    }

    /// A scene in each shows its ground, and the Tooled prop of the examples draws in both.
    func testASceneDrawsInEach() throws {
        for (name, ground) in [("tooled", (0xd3, 0x9a, 0x55)), ("tooled-night", (0x1c, 0x1c, 0x1e))] {
            let text = "size = [800, 600]\nend = 1\n[style]\nname = \"\(name)\"\n\n[[shape]]\nprop = \"flamingo\"\nat = [400, 300]\nsize = 320\n"
            let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/tooled-test.liven"))
            XCTAssertEqual(drawing.env.style.name, name)
            let image = try drawing.image(at: 0, scale: 0.25, ground: true)
            let w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            // A corner of the frame is bare ground.
            XCTAssertLessThanOrEqual(abs(Int(data[0]) - ground.0), 3, name)
            XCTAssertLessThanOrEqual(abs(Int(data[1]) - ground.1), 3, name)
            XCTAssertLessThanOrEqual(abs(Int(data[2]) - ground.2), 3, name)
        }
    }

    func testTheTwinsNameEachOtherAndATwinReadsBackFromItsText() throws {
        let day = try Style.load(name: "tooled", dir: nil, overrides: [:])
        let night = try Style.load(name: "tooled-night", dir: nil, overrides: [:])
        XCTAssertEqual(day.twin, "tooled-night")
        XCTAssertEqual(night.twin, "tooled")
        XCTAssertNil(try Style.load(name: "liven", dir: nil, overrides: [:]).twin)
        XCTAssertNil(try Style.load(name: "tug", dir: nil, overrides: [:]).twin)
        XCTAssertTrue(day.toml.hasPrefix("name = \"tooled\"\ntwin = \"tooled-night\"\n\n[ground]\n"))
        XCTAssertFalse(try Style.load(name: "liven", dir: nil, overrides: [:]).toml.contains("twin = "))
        let back = try Style(Table(try TOML.parse(day.toml), path: "style"))
        XCTAssertEqual(back.twin, "tooled-night")
    }

    /// A user's own pair of style files names each other the same way; a style that names itself is refused.
    func testAStyleFileNamesItsTwin() throws {
        let styles = scratch.appendingPathComponent("styles")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        try "twin = \"dusk\"\n[ground]\ncolor = \"#ffffff\"\n".write(to: styles.appendingPathComponent("dawn.toml"), atomically: true, encoding: .utf8)
        try "twin = \"dusk\"\n".write(to: styles.appendingPathComponent("dusk.toml"), atomically: true, encoding: .utf8)
        XCTAssertEqual(try Style.load(name: "dawn", dir: styles, overrides: [:]).twin, "dusk")
        // Read as a file, by `liven style`, its twin is read too.
        XCTAssertEqual(try Style.resolve(styles.appendingPathComponent("dawn.toml").path, styles: nil).twin, "dusk")
        XCTAssertTrue(message { _ = try Style.load(name: "dusk", dir: styles, overrides: [:]) }.contains("the style itself"))
    }
}
