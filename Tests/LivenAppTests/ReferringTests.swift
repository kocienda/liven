import LivenKit
import XCTest
@testable import LivenAppCore

/// A scene that refers to another in the app: what a copy of it carries.
final class ReferringTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-referring-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String, _ path: String) throws -> URL {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }

    func testSaveAsCarriesACastingsMember() throws {
        _ = try write("[params]\ncolor = \"red\"\n[[shape]]\nkind = \"disc\"\ncolor = \"$color\"\nsize = 40\nat = [0, 0]\n", "props/badge.toml")
        let scene = try write("""
        size = [400, 400]

        [template.base]
        cast-member = "badge"

        [template.hero]
        like = "base"
        with = { color = "blue" }

        [[shape]]
        like = "hero"
        at = [200, 200]

        """, "s.liven")
        let copy = try TemplateCopy.saveAs(scene, to: scratch.appendingPathComponent("saved/copy.liven"), styles: nil)
        XCTAssertEqual(copy.files.map { $0.to.lastPathComponent }, ["badge.toml"], "the member a casting names goes with the copy")
    }

    // MARK: Copies keep naming the same referred files

    func testSaveAsToAnotherFolderRewritesRefer() throws {
        _ = try write("size = [100, 100]\n", "show.liven")
        let scene = try write("refer = \"../show.liven\"\nend = 1\n", "shots/one.liven")
        let copy = try TemplateCopy.saveAs(scene, to: scratch.appendingPathComponent("a/b/two.liven"), styles: nil)
        try copy.perform()
        let saved = try SceneFile(contentsOf: copy.scene)
        XCTAssertEqual(saved.value(at: "refer") as? String, "../../show.liven")
        XCTAssertEqual(try loadDrawing(scene: copy.scene).env.referral?.files.map(\.standardizedFileURL), [scratch.appendingPathComponent("show.liven")])
        XCTAssertFalse(copy.files.contains { $0.from.lastPathComponent == "show.liven" }, "the referred file is never copied")

        // A list in a JSON scene, through its object.
        _ = try write("size = [100, 100]\n", "other.liven")
        let json = try write(#"{"refer": ["../show.liven", "../other.liven"], "end": 1}"#, "shots/three.json")
        let jcopy = try TemplateCopy.saveAs(json, to: scratch.appendingPathComponent("a/b/four.json"), styles: nil)
        try jcopy.perform()
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: jcopy.scene)) as? [String: Any]
        XCTAssertEqual(object?["refer"] as? [String], ["../../show.liven", "../../other.liven"])
        XCTAssertEqual(object?["end"] as? Int, 1)
    }

    func testSaveAsInTheSameFolderLeavesReferAsWritten() throws {
        _ = try write("size = [100, 100]\n", "show.liven")
        let text = "refer = \"../show.liven\" # the series\nend = 1\n"
        let scene = try write(text, "shots/one.liven")
        let copy = try TemplateCopy.saveAs(scene, to: scratch.appendingPathComponent("shots/two.liven"), styles: nil)
        XCTAssertNil(copy.text, "the copy is the scene's text as it stands")
    }

    func testNewFromTemplateAndSaveAsTemplateRewriteRefer() throws {
        _ = try write("size = [100, 100]\n", "show.liven")
        let scene = try write("refer = \"../show.liven\"\nend = 1\n\n[style]\nname = \"tooled\"\n", "shots/one.liven")
        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        try library.saveTemplate(of: scene, named: "Shot", styles: nil).perform()
        let template = library.folder(.templates).appendingPathComponent("Shot.liven")
        XCTAssertEqual(try SceneFile(contentsOf: template).value(at: "refer") as? String, "../../show.liven")
        let made = scratch.appendingPathComponent("shots/later/new.liven")
        try library.newScene(from: template, at: made).perform()
        XCTAssertEqual(try SceneFile(contentsOf: made).value(at: "refer") as? String, "../../show.liven")
        XCTAssertEqual(try loadDrawing(scene: made).env.referral?.files.map(\.standardizedFileURL), [scratch.appendingPathComponent("show.liven")])
    }

    func testAWholeReferPathIsLeftAsWritten() throws {
        let show = try write("size = [100, 100]\n", "show.liven")
        let scene = try write("refer = \"\(show.path)\"\nend = 1\n", "shots/one.liven")
        let copy = try TemplateCopy.saveAs(scene, to: scratch.appendingPathComponent("elsewhere/two.liven"), styles: nil)
        XCTAssertNil(copy.text)
        try copy.perform()
        XCTAssertEqual(try SceneFile(contentsOf: copy.scene).value(at: "refer") as? String, show.path)
    }

    // MARK: The assistant reads referred files and never writes them

    func testBothSystemPromptsCarryTheReferringText() {
        let scene = scratch.appendingPathComponent("s.liven")
        XCTAssertTrue(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains(ClaudeCode.referring))
        let api = AnthropicAPI.system(reference: "# Liven").compactMap { $0["text"] as? String }.joined(separator: "\n")
        XCTAssertTrue(api.contains(ClaudeCode.referring))
        XCTAssertTrue(ClaudeCode.referring.contains("Never change a file the scene refers to"))
    }

    func testTheContextListsReferredFilesAndCastings() throws {
        let (scene, _, drawing) = try series()
        let referred = try XCTUnwrap(ReferredList.read(drawing: drawing, scene: scene))
        let show = scratch.appendingPathComponent("show.liven")
        XCTAssertEqual(referred.files.map(\.standardizedFileURL), [show])
        XCTAssertTrue(referred.text.contains("`\(show.path)`"))
        XCTAssertTrue(referred.text.contains("never change it"))
        XCTAssertTrue(referred.lines.contains("- `maya`: the cast member `badge`, with color = \"green\" (from ../show.liven)"), referred.text)
        let lines = PromptContext(cast: CastList(), referred: referred).lines()
        XCTAssertEqual(lines.last, referred.text)
    }

    func testAReferredFileIsDeniedToEdit() throws {
        let show = scratch.appendingPathComponent("show.liven")
        let checker = URL(fileURLWithPath: "/tmp/liven")
        func disallowed(_ arguments: [String]) -> [String] {
            guard let i = arguments.firstIndex(of: "--disallowedTools") else { return [] }
            return arguments[i + 1].split(separator: ",").map(String.init)
        }
        let denied = disallowed(ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", checker: checker, referred: [show]))
        XCTAssertTrue(denied.contains("Edit(/\(show.path))"), "\(denied)")
        let bare = disallowed(ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", checker: checker))
        XCTAssertFalse(bare.isEmpty)
        XCTAssertTrue(bare.allSatisfy { $0.hasPrefix("Bash(") }, "only the shell editors' rules: \(bare)")
    }

    func testASceneWithNoReferHasNoReferredLine() throws {
        let scene = try write("size = [100, 100]\nend = 1\n", "alone.liven")
        XCTAssertNil(ReferredList.read(drawing: try loadDrawing(scene: scene), scene: scene))
        XCTAssertFalse(PromptContext().lines().contains { $0.contains("refers to") })
    }

    // MARK: The References section and taken values

    let show = "size = [800, 600]\nfps = 24\n\n[style]\nname = \"tooled\"\n\n[data]\nscores = [1, 2, 3]\n\n[template.maya]\nprop = \"badge\"\nwith = { color = \"green\" }\n"

    /// A series: the shared file, and a shot one folder down that refers to it.
    func series(_ shot: String = "") throws -> (scene: URL, file: SceneFile, drawing: Drawing) {
        _ = try write("[params]\ncolor = \"red\"\nsize = 40\n[[shape]]\nkind = \"disc\"\ncolor = \"$color\"\nsize = \"$size\"\nat = [0, 0]\n", "props/badge.toml")
        _ = try write(show, "show.liven")
        let scene = try write("refer = \"../show.liven\"\nend = 2\n" + shot + "\n[[shape]]\nlike = \"maya\"\nat = [100, 100]\n", "shots/one.liven")
        return (scene, try SceneFile(contentsOf: scene), try loadDrawing(scene: scene))
    }

    func applied(_ edit: Edit, to text: String) throws -> SceneFile {
        var file = try SceneFile(text: text)
        try edit.make(&file)
        return file
    }

    func testRowsListTheScenesOwnReferencesAndMarkAMissingOne() throws {
        _ = try write(show, "show.liven")
        let scene = scratch.appendingPathComponent("a.liven")
        let file = try SceneFile(text: "refer = [\"show.liven\", \"gone.liven\"]\n")
        let rows = Referring.rows(file: file, scene: scene)
        XCTAssertEqual(rows.map(\.written), ["show.liven", "gone.liven"])
        XCTAssertEqual(rows.map(\.missing), [false, true])
        XCTAssertEqual(rows[0].url, scratch.appendingPathComponent("show.liven").standardizedFileURL)
        XCTAssertEqual(Referring.rows(file: try SceneFile(text: "size = [10, 10]\n"), scene: scene), [])
    }

    func testARowShowsItsFilesNameWithThePathAsItsTooltip() throws {
        _ = try write(show, "show.liven")
        let scene = scratch.appendingPathComponent("shots/a.liven")
        let file = try SceneFile(text: "refer = [\"../show.liven\", \"../old/a very long name for a series opener.liven\"]\n")
        let rows = Referring.rows(file: file, scene: scene)
        XCTAssertEqual(rows.map(\.name), ["show.liven", "a very long name for a series opener.liven"], "the file's name, never its path")
        XCTAssertEqual(rows[0].help, "../show.liven", "the path as written is the tooltip")
        XCTAssertTrue(rows[1].missing)
        XCTAssertEqual(rows[1].help, "../old/a very long name for a series opener.liven\nNot found", "a missing file's tooltip says so")
    }

    func testAddWritesAStringThenAList() throws {
        let scene = scratch.appendingPathComponent("shots/a.liven")
        let first = try applied(Referring.add(scratch.appendingPathComponent("show.liven"), to: scene), to: "size = [10, 10]\n")
        XCTAssertEqual(first.value(at: "refer") as? String, "../show.liven")
        let second = try applied(Referring.add(scratch.appendingPathComponent("shots/cast.liven"), to: scene), to: first.text)
        XCTAssertEqual(second.value(at: "refer") as? [String], ["../show.liven", "cast.liven"])
    }

    func testAddRefusesTheSceneItselfANonSceneAndADuplicate() throws {
        let scene = scratch.appendingPathComponent("a.liven")
        XCTAssertThrowsError(try applied(Referring.add(scene, to: scene), to: "size = [10, 10]\n"))
        XCTAssertThrowsError(try applied(Referring.add(scratch.appendingPathComponent("notes.txt"), to: scene), to: "size = [10, 10]\n"))
        XCTAssertThrowsError(try applied(Referring.add(scratch.appendingPathComponent("show.liven"), to: scene), to: "refer = \"show.liven\"\n")) { error in
            XCTAssertTrue("\(error)".contains("already"), "\(error)")
        }
    }

    func testRemoveTakesTheKeyAwayWithTheLast() throws {
        let two = try applied(Referring.remove("b.liven"), to: "refer = [\"a.liven\", \"b.liven\"]\nsize = [10, 10]\n")
        XCTAssertEqual(two.value(at: "refer") as? String, "a.liven")
        let none = try applied(Referring.remove("a.liven"), to: two.text)
        XCTAssertNil(none.value(at: "refer"))
        XCTAssertNotNil(none.value(at: "size"))
    }

    func testTakenNamesTheReferredFileForSizeRateAndStyle() throws {
        let (scene, file, drawing) = try series()
        let shared = scratch.appendingPathComponent("show.liven").standardizedFileURL
        for key in ["size", "fps", "style.name"] {
            XCTAssertEqual(Referring.taken(key, file: file, drawing: drawing)?.standardizedFileURL, shared, key)
        }
        XCTAssertEqual(Referring.caption("size", file: file, drawing: drawing, scene: scene), "From ../show.liven", "a file in another folder is named by its path")
    }

    func testAValueTheSceneWritesIsNotTaken() throws {
        let (scene, file, drawing) = try series("fps = 30\n")
        XCTAssertNil(Referring.taken("fps", file: file, drawing: drawing))
        XCTAssertNil(Referring.caption("fps", file: file, drawing: drawing, scene: scene))
        XCTAssertNotNil(Referring.taken("size", file: file, drawing: drawing))
    }

    func testTheStyleShownIsTheTakenOneAndChoosingItWritesTheScenesOwn() throws {
        let (_, file, drawing) = try series()
        XCTAssertEqual(Styling.current(in: file, drawing: drawing), "tooled", "the referred file's style, not the default")
        XCTAssertEqual(Styling.current(in: file), "tug", "with no drawing, only what the file writes is read")
        let chosen = try applied(Styling.choose("tooled", taken: true), to: file.text)
        XCTAssertEqual(chosen.value(at: "style.name") as? String, "tooled", "a taken style chosen is written as the scene's own")
    }

    func testADataListFromAReferredFileSaysWhere() throws {
        let (_, _, drawing) = try series()
        XCTAssertEqual(DataListing.rows(of: drawing), [DataListing.Row(name: "scores", detail: "3 numbers · in show.liven")])
    }

    func testACastingsParamsAreReadAndCaptioned() throws {
        let (scene, file, drawing) = try series()
        let use = SceneFile.Address([.key("shape"), .index(0)])
        XCTAssertEqual(Params.castMember(of: use, in: file, drawing: drawing), "badge")
        XCTAssertEqual(Params.cast("color", of: use, in: file, drawing: drawing), "green")
        XCTAssertNil(Params.cast("size", of: use, in: file, drawing: drawing), "the casting gives no size")
        XCTAssertEqual(Params.taken("color", of: use, in: file, drawing: drawing, scene: scene), "From maya in ../show.liven")
        // A param the use writes is its own.
        let own = try applied(Params.set("color", to: "blue", of: use), to: file.text)
        XCTAssertNil(Params.cast("color", of: use, in: own, drawing: drawing))
        XCTAssertNil(Params.taken("color", of: use, in: own, drawing: drawing, scene: scene))
        // A casting of the scene's own says only its name.
        let local = try SceneFile(text: "[template.lee]\nprop = \"badge\"\nwith = { color = \"red\" }\n\n[[shape]]\nlike = \"lee\"\nat = [0, 0]\n")
        XCTAssertEqual(Params.taken("color", of: use, in: local, drawing: nil, scene: scene), "From lee")
    }

    func testTheWatchIncludesReferredFiles() throws {
        let (scene, _, drawing) = try series()
        let watched = Reload.watched(scene: scene, sources: drawing.env.sources).map(\.standardizedFileURL)
        XCTAssertTrue(watched.contains(scratch.appendingPathComponent("show.liven").standardizedFileURL), "\(watched)")
    }

    /// A scene whose referred file is not there never opens, so no drawing names its sources: the file is watched
    /// by the scene's own `refer`, and the scene comes up when it appears.
    func testASceneThatDoesNotOpenStillWatchesTheFilesItNames() throws {
        let scene = try write("refer = [\"../show.liven\", \"look.liven\"]\n", "shots/a.liven")
        XCTAssertThrowsError(try loadDrawing(scene: scene))
        let named = Referring.named(by: scene)
        XCTAssertEqual(named, [scratch.appendingPathComponent("show.liven").standardizedFileURL, scratch.appendingPathComponent("shots/look.liven").standardizedFileURL])
        XCTAssertEqual(Reload.watched(scene: scene, sources: nil, also: named), [scene] + named)
        XCTAssertEqual(Referring.named(by: try write("size = [10, 10]\n", "shots/b.liven")), [])
    }

    func testFilePathsMatchesTheStylePathRule() throws {
        let scene = scratch.appendingPathComponent("shots/a.liven")
        let style = scratch.appendingPathComponent("looks/mine.toml")
        XCTAssertEqual(FilePaths.path(to: style, from: scene), Styling.reference(to: style, from: scene, styles: nil))
        XCTAssertEqual(FilePaths.path(to: style, from: scene), "../looks/mine.toml")
        XCTAssertEqual(FilePaths.path(to: URL(fileURLWithPath: "/elsewhere.liven"), from: scene), "/elsewhere.liven")
    }
}
