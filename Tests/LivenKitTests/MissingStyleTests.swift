import XCTest
@testable import LivenKit

/// A scene that names a style Liven does not have still opens, in the fallback look, with a note that says which
/// style was not found and which was used. A style named on the command line or asked for by name still refuses.
final class MissingStyleTests: XCTestCase {
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-missing-style-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// A still scene in the style `name`, under `overrides` lines of its `[style]`, written beside the test.
    func scene(_ name: String, _ overrides: String = "", file: String = "scene.liven") throws -> URL {
        let url = folder.appendingPathComponent(file)
        try """
        size = [200, 200]
        fps = 30
        end = 1

        [style]
        name = "\(name)"
        \(overrides)

        [[shape]]
        kind = "rect"
        id = "marker-block"
        color = "blue"
        at = [100, 100]
        size = [120, 80]
        """.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func pixels(_ drawing: Drawing) throws -> Data {
        try XCTUnwrap(try drawing.image(at: 0, scale: 1, ground: true).dataProvider?.data) as Data
    }

    func testAMissingStyleIsDrawnInTheFallbackLookWithANote() throws {
        XCTAssertEqual(Style.fallbackLook, "neomod", "the fallback cast's folder names the fallback look")
        let drawing = try loadDrawing(scene: try scene("no-such-style"))
        XCTAssertEqual(drawing.env.style.name, Style.fallbackLook)
        XCTAssertEqual(drawing.env.style.missing, "no-such-style")
        let note = try XCTUnwrap(drawing.summary.first { $0.contains("no style `no-such-style`") })
        XCTAssertTrue(note.hasPrefix("note: "), "a note, which fails nothing: \(note)")
        XCTAssertTrue(note.contains("`\(Style.fallbackLook)`"), "it names the look used: \(note)")
        // Drawn exactly as the same scene naming the fallback look is.
        let named = try loadDrawing(scene: try scene(Style.fallbackLook, file: "named.liven"))
        XCTAssertNil(named.env.style.missing)
        XCTAssertFalse(named.summary.contains { $0.contains("no style") })
        XCTAssertEqual(try pixels(drawing), try pixels(named))
    }

    func testTheScenesOwnOverridesStillApplyToTheStandIn() throws {
        let drawing = try loadDrawing(scene: try scene("no-such-style", "ground = { color = \"#123456\" }"))
        XCTAssertEqual(drawing.env.style.missing, "no-such-style")
        XCTAssertEqual(drawing.env.style.ground.color.lowercased(), "#123456")
    }

    func testAMissingStyleFileTheSceneNamesStandsInToo() throws {
        let drawing = try loadDrawing(scene: try scene("styles/gone.toml"))
        XCTAssertEqual(drawing.env.style.name, Style.fallbackLook)
        XCTAssertEqual(drawing.env.style.missing, "styles/gone.toml")
    }

    func testAStyleNamedByTheCallerStillRefuses() throws {
        let url = try scene("neomod")
        XCTAssertThrowsError(try loadDrawing(scene: url, style: "no-such-style")) { error in
            XCTAssertTrue("\(error)".contains("no style `no-such-style`"), "\(error)")
        }
        // `liven style <name>` asks for a style by name.
        XCTAssertThrowsError(try Style.resolve("no-such-style", styles: nil))
        XCTAssertThrowsError(try Style.load(name: "no-such-style", dir: nil, overrides: [:]))
    }

    /// Default was dropped, not renamed: a scene that still names `default` is drawn in the fallback look with the
    /// note, its file untouched, and no former name hides the change.
    func testASceneNamingTheDroppedDefaultTakesTheMissingPath() throws {
        let url = try scene("default", file: "old.liven")
        let before = try Data(contentsOf: url)
        let drawing = try loadDrawing(scene: url)
        XCTAssertEqual(drawing.env.style.name, "neomod")
        XCTAssertEqual(drawing.env.style.missing, "default")
        XCTAssertNotNil(drawing.env.style.missingNote)
        XCTAssertEqual(try Data(contentsOf: url), before, "the scene's file is untouched")
        XCTAssertNil(Style.formerNames["default"])
    }

    func testAFoundStyleCarriesNoNote() throws {
        for look in ["neomod", "tooled", "tug"] {
            let drawing = try loadDrawing(scene: try scene(look, file: "\(look).liven"))
            XCTAssertNil(drawing.env.style.missing, look)
            XCTAssertNil(drawing.env.style.missingNote, look)
        }
    }
}
