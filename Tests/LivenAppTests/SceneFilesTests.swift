import LivenKit
import XCTest
@testable import LivenAppCore

/// A scene's own extension, `.liven`: which files are scenes, what New, Save as Template and Save As… name their
/// files, and a `.liven` scene read, edited and exported as its `.toml` twin is.
final class SceneFilesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var hello: URL { package.appendingPathComponent("Examples/hello.toml") }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-files-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func pixels(_ drawing: Drawing, at t: Double) throws -> Data {
        try XCTUnwrap(try drawing.image(at: t, panels: []).dataProvider?.data) as Data
    }

    func testWhichFilesAreScenesAndWhichAreTOMLText() {
        func url(_ name: String) -> URL { URL(fileURLWithPath: "/tmp/\(name)") }
        XCTAssertEqual(SceneFiles.extensions, ["liven", "toml", "json"])
        for name in ["a.liven", "a.toml", "a.json", "A.LIVEN"] { XCTAssertTrue(SceneFiles.isScene(url(name)), name) }
        for name in ["a.bind.json", "a.data.json", "a.words.json", "A.Words.JSON", "a.png", "a", "a.liven.txt"] { XCTAssertFalse(SceneFiles.isScene(url(name)), name) }
        XCTAssertTrue(SceneFiles.isTOML(url("a.liven")))
        XCTAssertTrue(SceneFiles.isTOML(url("a.toml")))
        XCTAssertFalse(SceneFiles.isTOML(url("a.json")))
        // A copy is a `.liven`, but a `.json` keeps its extension, since its text is JSON.
        XCTAssertEqual(SceneFiles.copyExtension(of: url("a.toml")), "liven")
        XCTAssertEqual(SceneFiles.copyExtension(of: url("a.liven")), "liven")
        XCTAssertEqual(SceneFiles.copyExtension(of: url("a.json")), "json")
        // Its bindings are `<scene>.bind.json`, as a `.toml`'s are.
        XCTAssertEqual(FolderExport.bindingsFile(for: url("chirp.liven")).lastPathComponent, "chirp.bind.json")
    }

    func testALivenSceneReadsEditsAndDrawsAsItsTOMLTwin() throws {
        let liven = scratch.appendingPathComponent("twin.liven"), toml = scratch.appendingPathComponent("twin.toml")
        try FileManager.default.copyItem(at: hello, to: liven)
        try FileManager.default.copyItem(at: hello, to: toml)
        let a = try SceneLoad.open(liven, with: OpenOptions()).get(), b = try SceneLoad.open(toml, with: OpenOptions()).get()
        XCTAssertNotNil(a.file, "a `.liven` scene is TOML text the app edits")
        XCTAssertEqual(a.drawing.frames, b.drawing.frames)
        for k in 0...4 {
            let t = a.drawing.until * Double(k) / 4
            XCTAssertEqual(try pixels(a.drawing, at: t), try pixels(b.drawing, at: t), "at \(t)")
        }
        // An edit saves the same text in each.
        let edit = Edit("Canvas Size") { try $0.set([640, 360], at: "size") }
        guard case .saved(let edited, _) = Editing.perform(edit, on: try XCTUnwrap(a.file)),
              case .saved(let twin, _) = Editing.perform(edit, on: try XCTUnwrap(b.file)) else { return XCTFail("the edit was not saved") }
        XCTAssertEqual(edited.text, twin.text)
        XCTAssertEqual(try read(liven), try read(toml))
        XCTAssertEqual(try loadDrawing(scene: liven).env.width, 640)
    }

    func testAFolderExportTakesLivenTOMLAndJSONTogetherAsTheCommandDoes() throws {
        let folder = scratch.appendingPathComponent("scenes")
        try write("size = [64, 48]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"green\"\nat = [32, 24]\nsize = 20\n", to: folder.appendingPathComponent("a.liven"))
        try write("size = [64, 48]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [32, 24]\nsize = [20, 20]\n", to: folder.appendingPathComponent("b.toml"))
        try write(#"{"size": [64, 48], "shape": [{"kind": "disc", "color": "red", "at": [32, 24], "size": 10}]}"#, to: folder.appendingPathComponent("c.json"))
        try write("{}", to: folder.appendingPathComponent("a.bind.json"))
        let export = try FolderExport(folder: folder, out: scratch.appendingPathComponent("out"), what: .frames)
        XCTAssertEqual(export.jobs.map(\.scene.lastPathComponent), ["a.liven", "b.toml", "c.json"])
        XCTAssertEqual(export.skipped.map(\.file.lastPathComponent), ["a.bind.json"])
        let result = export.run()
        XCTAssertEqual(result.written.map(\.scene.lastPathComponent), ["a.liven", "b.toml", "c.json"])
        XCTAssertEqual(result.failed, [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: export.out.path).sorted(), ["a.png", "b.png", "c.png"])
        // The command, built beside the tests, reads a `.liven` scene as it reads a `.toml` one.
        let tool = Bundle(for: SceneFilesTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        let process = Process()
        process.executableURL = tool
        process.arguments = ["check", folder.appendingPathComponent("a.liven").path]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }

    func testTemplatesAreSavedAsLivenAndBothKindsList() throws {
        let scene = scratch.appendingPathComponent("project/scene.toml")
        try FileManager.default.createDirectory(at: scene.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: hello, to: scene)
        XCTAssertEqual(try library.template(named: "Hello", of: scene).lastPathComponent, "Hello.liven")
        XCTAssertEqual(try library.template(named: "Hello", of: scratch.appendingPathComponent("j.json")).lastPathComponent, "Hello.json")
        try library.saveTemplate(of: scene, named: "Hello", styles: nil).perform()
        // A `.toml` template from before still lists beside it.
        try FileManager.default.copyItem(at: hello, to: library.folder(.templates).appendingPathComponent("Older.toml"))
        XCTAssertEqual(library.templates.map(\.file.lastPathComponent).sorted(), ["Hello.liven", "Older.toml"])
        // A scene made from a template is TOML text either way, and draws as the template does: one that names no
        // look names `tug`, the look it was drawn in, so the scene does not lean on the fallback.
        let made = scratch.appendingPathComponent("other/new.liven")
        try library.newScene(from: library.folder(.templates).appendingPathComponent("Older.toml"), at: made).perform()
        var named = try SceneFile(contentsOf: hello)
        XCTAssertNil(named.value(at: "style.name"))
        try named.set("tug", at: "style.name")
        XCTAssertEqual(try read(made), named.text)
        XCTAssertNoThrow(try loadDrawing(scene: made, lenient: false))
        // A `.liven` dropped on a scene is a scene, not a cast member or a style.
        guard case .refused(let why) = Dropping.read(made, library: library) else { return XCTFail("a scene was dropped in") }
        XCTAssertTrue(why.contains("is a scene"), why)
    }

    func testSaveAsCopiesTheSceneWithWhatItDrawsFromAndLeavesTheTOMLAsItIs() throws {
        let project = scratch.appendingPathComponent("project")
        let scene = project.appendingPathComponent("card.toml")
        try write("size = [200, 100]\nend = 1\n\n[[shape]]\nprop = \"dot\"\nat = [50, 50]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [10, 10]\ntuck = { cell = \"slot\", at = 0.5 }\n", to: scene)
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [20, 20]\n", to: project.appendingPathComponent("props/dot.toml"))
        try write(#"{"cells": {"slot": [10, 20, 30, 40]}}"#, to: project.appendingPathComponent("card.bind.json"))
        let before = try read(scene)

        // The panel's name is a `.liven` by default; one typed `.toml` stays, and anything else is a `.liven`.
        let elsewhere = scratch.appendingPathComponent("elsewhere")
        XCTAssertEqual(TemplateCopy.saveAsExtensions(of: scene), ["liven", "toml"])
        XCTAssertEqual(TemplateCopy.saveAsExtensions(of: project.appendingPathComponent("j.json")), ["json"])
        XCTAssertEqual(TemplateCopy.saveAsTarget(elsewhere.appendingPathComponent("card.toml"), from: scene).lastPathComponent, "card.toml")
        XCTAssertEqual(TemplateCopy.saveAsTarget(elsewhere.appendingPathComponent("card.txt"), from: scene).lastPathComponent, "card.liven")
        let to = TemplateCopy.saveAsTarget(elsewhere.appendingPathComponent("card.liven"), from: scene)

        let copy = try TemplateCopy.saveAs(scene, to: to, styles: nil)
        XCTAssertEqual(copy.files.map { $0.to.path.replacingOccurrences(of: elsewhere.path + "/", with: "") }, ["props/dot.toml", "card.bind.json"])
        try copy.perform()
        XCTAssertEqual(try read(to), before)
        XCTAssertEqual(try read(scene), before, "the `.toml` is left as it is")
        // The copy draws strictly from its own folder, with its real rects.
        let drawn = try loadDrawing(scene: to, bindings: FolderExport.bindingsBeside(to), lenient: false)
        XCTAssertEqual(drawn.env.bindings.cells["slot"], [10, 20, 30, 40])
    }
}
