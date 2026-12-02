import LivenAppCore
import LivenKit
import XCTest

/// What a scene opens with beside itself: the styles folder and the bindings, as the app keeps them in its defaults
/// and passes them to the engine, with the scene opened leniently.
final class OpenOptionsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var defaults: UserDefaults!
    var suite: String!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-open-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        suite = "liven-open-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
        defaults.removePersistentDomain(forName: suite)
    }

    var fixtures: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids") }

    func testASceneUsesTheLibrarysBehaviorsAndBingoThroughItsOptions() throws {
        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        let scene = scratch.appendingPathComponent("project/scene.liven")
        func write(_ text: String, _ url: URL) throws {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        try write("summary = \"Steps right.\"\n\n[frame]\nat = \"= pose + [shift, 0]\"\n", library.folder(.behaviors).appendingPathComponent("step.toml"))
        try write("let shift = 25\n", library.folder(.bingo).appendingPathComponent("shift.bingo"))
        try write("size = [200, 200]\nend = 1\n\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\ncolor = \"blue\"\nat = [50, 50]\nsize = 20\nbehave = \"step\"\n", scene)
        let settings = Settings(defaults)
        // With no library the behavior is not found, by name.
        guard case .failure(let missing) = SceneLoad.open(scene, with: settings.options(for: scene)) else { return XCTFail("step was found") }
        XCTAssertTrue(missing.description.contains("no behavior `step`"), missing.description)
        settings.libraryFolder = library.folder
        let options = settings.options(for: scene)
        XCTAssertEqual(options.behaviors, library.folder(.behaviors))
        XCTAssertEqual(options.bingo, library.folder(.bingo))
        let opened = try SceneLoad.open(scene, with: options).get()
        guard case .point(let x, _)? = opened.drawing.run(of: .named("dot"), key: "at")?.values.last else { return XCTFail("the dot has a place") }
        XCTAssertEqual(x, 75, accuracy: 1e-9)
    }

    /// A styles folder as `vids` keeps one: the fixtures' `style-<name>.toml`, under the names a scene looks up.
    func stylesFolder() throws -> URL {
        let styles = scratch.appendingPathComponent("styles")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        for name in ["tug", "paper"] {
            try FileManager.default.copyItem(at: fixtures.appendingPathComponent("style-\(name).toml"), to: styles.appendingPathComponent("\(name).toml"))
        }
        return styles
    }

    func testAPostedShortsOvertureOpensLenientlyWithTheStylesFolderAndNoBindings() throws {
        let styles = try stylesFolder()
        let scene = fixtures.appendingPathComponent("short-layout.toml")
        // Without leniency the cells it names are refused, since no bindings say where they are.
        guard case .failure = SceneLoad.load(scene, styles: styles) else { return XCTFail("short-layout opened with no bindings, not leniently") }
        let drawing = try SceneLoad.open(scene, with: OpenOptions(styles: styles)).get().drawing
        XCTAssertTrue(drawing.env.lenient)
        XCTAssertEqual(drawing.sources.map(\.lastPathComponent), ["short-layout.toml", "tug.toml"])
        XCTAssertGreaterThan(drawing.frames, 0)
    }

    func testTheBindingsArePassedThroughAndWatched() throws {
        let scene = scratch.appendingPathComponent("s.toml")
        try Data("size = [200, 100]\nend = 1\n[beats]\nsnap = 0.5\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ntuck = { cell = \"row.a\" }\n".utf8).write(to: scene)
        let bind = scratch.appendingPathComponent("s.bind.json")
        try Data(#"{"cells": {"row.a": [10, 20, 30, 40]}}"#.utf8).write(to: bind)
        let options = OpenOptions(bindings: bind)
        let drawing = try SceneLoad.open(scene, with: options).get().drawing
        XCTAssertEqual(drawing.env.bindings.cells["row.a"], [10, 20, 30, 40])
        XCTAssertEqual(Reload.watched(scene: scene, sources: drawing.sources, also: options.watched), [scene, bind])
    }

    func testTheScriptTheNarrationNamesIsWatched() throws {
        let scene = scratch.appendingPathComponent("s.liven")
        try Data("size = [200, 100]\nend = 1\n[narration]\nscript = \"script/x.md\"\n".utf8).write(to: scene)
        let options = Settings(defaults).options(for: scene)
        let script = scratch.appendingPathComponent("script/x.md")
        XCTAssertEqual(options.script?.standardizedFileURL, script.standardizedFileURL)
        XCTAssertTrue(options.watched.map(\.standardizedFileURL).contains(script.standardizedFileURL))
        // A scene that names no script watches none.
        try Data("size = [200, 100]\nend = 1\n".utf8).write(to: scene)
        XCTAssertNil(Settings(defaults).options(for: scene).script)
    }

    func testBindingsThatDoNotReadRefuseTheOpenAndAreStillWatched() throws {
        let scene = package.appendingPathComponent("Examples/hello.toml")
        let bind = scratch.appendingPathComponent("broken.bind.json")
        try Data("[1, 2]".utf8).write(to: bind)
        let options = OpenOptions(bindings: bind)
        guard case .failure(let failure) = SceneLoad.open(scene, with: options) else { return XCTFail("broken bindings opened") }
        XCTAssertTrue(failure.description.contains("is not a JSON object"), failure.description)
        XCTAssertEqual(Reload.watched(scene: scene, sources: nil, also: options.watched), [scene, bind])
    }

    func testAStyleTheFolderDoesNotHaveOpensInTheFallbackLookWithANote() throws {
        let scene = scratch.appendingPathComponent("s.toml")
        try Data("size = [100, 100]\nend = 1\n[style]\nname = \"chalk\"\n[[shape]]\nkind = \"rect\"\nat = [50, 50]\nsize = [10, 10]\n".utf8).write(to: scene)
        let none = try SceneLoad.open(scene, with: OpenOptions()).get().drawing.env.style
        XCTAssertEqual(none.name, Style.fallbackLook)
        XCTAssertEqual(none.missingNote, "note: no style `chalk` was found (no styles folder given); the movie is drawn in `\(Style.fallbackLook)` until it is (the movie draws as it is)")
        let missing = try SceneLoad.open(scene, with: OpenOptions(styles: try stylesFolder())).get().drawing.env.style
        XCTAssertEqual(missing.name, Style.fallbackLook)
        XCTAssertTrue(try XCTUnwrap(missing.missingNote).hasPrefix("note: no style `chalk` was found (looked for"), missing.missingNote ?? "")
    }

    func testTheSettingsKeepOneStylesFolderAndOpenEachSceneWithTheBindingsBesideIt() {
        let settings = Settings(defaults)
        let a = URL(fileURLWithPath: "/tmp/a/scene.toml"), b = URL(fileURLWithPath: "/tmp/b/scene.toml")
        XCTAssertEqual(settings.options(for: a), OpenOptions(bindings: URL(fileURLWithPath: "/tmp/a/scene.bind.json"), data: URL(fileURLWithPath: "/tmp/a/scene.data.json"), words: URL(fileURLWithPath: "/tmp/a/scene.words.json")))
        settings.stylesFolder = URL(fileURLWithPath: "/tmp/styles", isDirectory: true)
        // Read back through a second value over the same defaults, as the next launch would.
        let again = Settings(defaults)
        XCTAssertEqual(again.options(for: a), OpenOptions(styles: URL(fileURLWithPath: "/tmp/styles", isDirectory: true), bindings: URL(fileURLWithPath: "/tmp/a/scene.bind.json"), data: URL(fileURLWithPath: "/tmp/a/scene.data.json"), words: URL(fileURLWithPath: "/tmp/a/scene.words.json")))
        XCTAssertEqual(again.options(for: b).bindings, URL(fileURLWithPath: "/tmp/b/scene.bind.json"))
        again.stylesFolder = nil
        XCTAssertNil(Settings(defaults).options(for: a).styles)
    }

    func testTheConnectionIsUnchosenUntilSetAndKeepsWhatWasChosen() {
        XCTAssertNil(Settings(defaults).connection)
        for kind in AIConnectionKind.allCases {
            Settings(defaults).connection = kind
            XCTAssertEqual(Settings(defaults).connection, kind)
        }
        Settings(defaults).connection = nil
        XCTAssertNil(Settings(defaults).connection)
        defaults.set("bedrock", forKey: "AIConnection")
        XCTAssertNil(Settings(defaults).connection)
    }
}
