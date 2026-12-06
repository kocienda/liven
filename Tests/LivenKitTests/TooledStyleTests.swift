import XCTest
@testable import LivenKit

/// Tooled's one look, `tooled`, on its dark hide ground, retired from the carried styles to the preset
/// `Presets/tooled/` and read from a library's styles folder that holds it; the names it was once given; and a
/// style's twin, the other half it names, which Tooled no longer has but any other style may.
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

    func testTheLookLoadsWithTooledsHandTypeAndNoShadow() throws {
        let style = try TooledPreset.style()
        XCTAssertEqual(style.name, "tooled")
        XCTAssertEqual(style.font, "IBMPlexSerif-Bold")
        XCTAssertEqual(style.shadow.alpha, 0)
        XCTAssertEqual(style.drawing.line(at: 240), 6)
        XCTAssertEqual(style.drawing.line(at: 24), 1)
        XCTAssertEqual(style.drawing.wobble, 3)
        for role in ["hide", "line", "edge", "letter", "cobalt", "barn", "sun", "leaf", "peony", "cream", "walnut", "coal"] {
            XCTAssertNotNil(style.palette[role], "tooled lacks \(role)")
        }
        // The roles a scene written for another look names are drawn in Tooled's paints.
        XCTAssertEqual(style.palette["blue"], style.palette["cobalt"])
        XCTAssertEqual(style.palette["red"], style.palette["barn"])
        XCTAssertEqual(style.palette["ink"], style.palette["coal"])
        XCTAssertFalse(Style.builtIn.contains("tooled"), "Tooled is retired: no longer built in")
        XCTAssertNil(StyleFolder.find(look: "tooled", in: StyleFolder.carriedRoot))
        XCTAssertNil(StyleFolder.find(look: "tooled-night", in: TooledPreset.styles), "Tooled has one look")
        // Only Tooled draws by a hand that strays in motion.
        for name in ["liven", "tug", "neomod"] { XCTAssertEqual(try Style.load(name: name, dir: nil, overrides: [:]).drawing.wobble, 0, name) }
    }

    /// With no library holding the preset, a movie that names `tooled` draws in Neomod, the fallback look, with the
    /// note that says so; a name given on the command line is refused.
    func testWithoutThePresetTooledStandsInAsNeomod() throws {
        let standing = try Style.load(name: "tooled", dir: nil, overrides: [:], standIn: true)
        XCTAssertEqual(standing.name, "neomod")
        XCTAssertEqual(standing.missing, "tooled")
        XCTAssertThrowsError(try Style.load(name: "tooled", dir: nil, overrides: [:]))
    }

    /// The one look's ground is a plain dark hide, hsb(34, 45, 35); the bare hide is a lighter piece on it, the
    /// names cream, and the light edge dims as a thing shrinks.
    func testTheGroundIsADarkHideAndTheLightEdgeDimsBySize() throws {
        let style = try TooledPreset.style()
        XCTAssertEqual(style.ground.color, "#594831")
        XCTAssertEqual(style.ground.pattern, "plain")
        XCTAssertLessThan(Style.lightness(style.ground.color), 0.5, "the ground is a dark one")
        XCTAssertEqual(style.palette["hide"], "#d39a55")
        XCTAssertEqual(style.palette["line"], "#2a1708")
        XCTAssertEqual(style.palette["letter"], "#f6efe0")
        XCTAssertEqual(style.palette["edge"], "#b48c5a")
        XCTAssertGreaterThan(Style.lightness(style.palette["hide"]!), Style.lightness(style.ground.color))
        XCTAssertLessThan(Style.lightness(style.palette["line"]!), Style.lightness(style.ground.color), "the cut reads below the ground")
        XCTAssertEqual(style.drawing.edgeTone(at: 240), 0.85, accuracy: 1e-9)
        XCTAssertEqual(style.drawing.edgeTone(at: 96), 0.75, accuracy: 1e-9)
        XCTAssertEqual(style.drawing.edgeTone(at: 48), 0.65, accuracy: 1e-9)
        XCTAssertEqual(style.drawing.edgeTone(at: 24), 0.55, accuracy: 1e-9)
        XCTAssertNil(style.twin, "Tooled has no other half")
        XCTAssertFalse(style.toml.contains("twin = "))
    }

    /// The names Tooled was once given still draw where a library holds the preset: `carved`, and `tooled-night`
    /// and `carved-night`, from when it had a night look, all load as its one look, by its name, and are never offered.
    func testTheFormerNamesLoadAsTooled() throws {
        let tooled = try TooledPreset.style()
        for old in ["carved", "tooled-night", "carved-night"] {
            let style = try Style.load(name: old, dir: TooledPreset.styles, overrides: [:])
            XCTAssertEqual(style.name, "tooled", old)
            XCTAssertEqual(style.palette, tooled.palette, old)
            XCTAssertEqual(style.ground.color, tooled.ground.color, old)
            XCTAssertFalse(Style.builtIn.contains(old), old)
        }
        // A styles folder's own `carved.toml` is still the file it names.
        try "[palette]\nink = \"#123456\"\n".write(to: scratch.appendingPathComponent("carved.toml"), atomically: true, encoding: .utf8)
        let own = try Style.load(name: "carved", dir: scratch, overrides: [:])
        XCTAssertEqual(own.name, "carved")
        XCTAssertEqual(own.palette["ink"], "#123456")
        // And a styles folder's own `tooled-night.toml` too.
        try "[ground]\ncolor = \"#000000\"\n".write(to: scratch.appendingPathComponent("tooled-night.toml"), atomically: true, encoding: .utf8)
        XCTAssertEqual(try Style.load(name: "tooled-night", dir: scratch, overrides: [:]).ground.color, "#000000")
    }

    /// A scene in the look shows its ground, and the Tooled cast member of the examples draws in it.
    func testASceneDrawsInTheLook() throws {
        for name in ["tooled", "tooled-night"] {
            let text = "size = [800, 600]\nend = 1\n[style]\nname = \"\(name)\"\n\n[[shape]]\ncast-member = \"flamingo\"\nat = [400, 300]\nsize = 320\n"
            let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/tooled-test.liven"), styles: TooledPreset.styles)
            XCTAssertEqual(drawing.env.style.name, "tooled")
            let image = try drawing.image(at: 0, scale: 0.25, ground: true)
            let w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            // A corner of the frame is bare ground.
            XCTAssertLessThanOrEqual(abs(Int(data[0]) - 0x59), 3, name)
            XCTAssertLessThanOrEqual(abs(Int(data[1]) - 0x48), 3, name)
            XCTAssertLessThanOrEqual(abs(Int(data[2]) - 0x31), 3, name)
        }
    }

    /// A style folder with two looks still has twins that name each other, and a twin reads back from its text.
    func testAFoldersTwinsNameEachOtherAndATwinReadsBackFromItsText() throws {
        let ink = scratch.appendingPathComponent("ink", isDirectory: true)
        try FileManager.default.createDirectory(at: ink, withIntermediateDirectories: true)
        try "twin = \"ink-night\"\n[ground]\ncolor = \"#f0f0f0\"\n".write(to: ink.appendingPathComponent("style.toml"), atomically: true, encoding: .utf8)
        try "twin = \"ink\"\n[ground]\ncolor = \"#101010\"\n".write(to: ink.appendingPathComponent("style-night.toml"), atomically: true, encoding: .utf8)
        let day = try Style.load(name: "ink", dir: scratch, overrides: [:])
        let night = try Style.load(name: "ink-night", dir: scratch, overrides: [:])
        XCTAssertEqual(day.twin, "ink-night")
        XCTAssertEqual(night.twin, "ink")
        XCTAssertNil(try Style.load(name: "liven", dir: nil, overrides: [:]).twin)
        XCTAssertNil(try Style.load(name: "tug", dir: nil, overrides: [:]).twin)
        XCTAssertTrue(day.toml.hasPrefix("name = \"ink\"\ntwin = \"ink-night\"\n\n[ground]\n"))
        XCTAssertFalse(try Style.load(name: "liven", dir: nil, overrides: [:]).toml.contains("twin = "))
        let back = try Style(Table(try TOML.parse(day.toml), path: "style"))
        XCTAssertEqual(back.twin, "ink-night")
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
