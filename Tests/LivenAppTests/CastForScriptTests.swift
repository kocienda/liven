import LivenAppCore
import LivenKit
import XCTest

/// Make Cast for Script…: what the script is, and the prepared prompt it sends in the scene's own conversation.
final class CastForScriptTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("CastForScriptTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func scene(_ text: String) throws -> URL {
        let url = scratch.appendingPathComponent("show.liven")
        try Data(text.utf8).write(to: url)
        return url
    }

    /// The script is the file `[narration].script` names, read beside the scene.
    func testTheScriptIsTheNarrationsScriptFile() throws {
        let url = try scene("size = [1080, 1080]\nfps = 30\nend = 2\n\n[narration]\nscript = \"talk.md\"\n")
        try Data("# Talk\n\nA baker carries a crate past the lighthouse.\n".utf8).write(to: scratch.appendingPathComponent("talk.md"))
        let script = try XCTUnwrap(try CastForScript.script(for: url))
        XCTAssertEqual(script.source, .narration("talk.md"))
        XCTAssertTrue(script.text.contains("past the lighthouse"))
        XCTAssertEqual(script.source.named, "the scene's script, `talk.md`")
    }

    /// With no script named, the words file's lines are the script; with neither there is none, and a file is asked
    /// for. A script named but not there is refused, as `liven transcribe` refuses it.
    func testTheWordsFileStandsInAndWithNeitherAFileIsAskedFor() throws {
        let url = try scene("size = [1080, 1080]\nfps = 30\nend = 2\n")
        XCTAssertNil(try CastForScript.script(for: url))
        let words = [("The", 0.0, 0.2), ("owl", 0.2, 0.5), ("waits.", 0.5, 1.0), ("Dawn", 2.0, 2.3), ("comes.", 2.3, 2.8)]
            .map { "{\"text\": \"\($0.0)\", \"start\": \($0.1), \"end\": \($0.2)}" }.joined(separator: ", ")
        try Data("{\"words\": [\(words)]}".utf8).write(to: FolderExport.wordsFile(for: url))
        let script = try XCTUnwrap(try CastForScript.script(for: url))
        XCTAssertEqual(script.source, .words)
        XCTAssertEqual(script.text, "The owl waits.\nDawn comes.")
        let missing = try scene("size = [1080, 1080]\nfps = 30\nend = 2\n\n[narration]\nscript = \"gone.md\"\n")
        XCTAssertThrowsError(try CastForScript.script(for: missing))
    }

    /// A chosen file is read as text and marked as not the scene's narration.
    func testAChosenFileIsReadAsText() throws {
        let file = scratch.appendingPathComponent("other.txt")
        try Data("A robot and a rooster.".utf8).write(to: file)
        let script = try CastForScript.script(chosen: file)
        XCTAssertEqual(script.source, .chosen("other.txt"))
        XCTAssertTrue(script.source.named.contains("not the scene's narration"))
        XCTAssertThrowsError(try CastForScript.script(chosen: scratch.appendingPathComponent("none.txt")))
    }

    /// The prompt names the script's text, the three parts of the cast, the confirmation between the list and the
    /// drawing, the loop each member is drawn by, and the rule that the scene file is not changed.
    func testThePromptNamesTheScriptTheCastAndTheRule() {
        let told = CastForScript.prompt(CastForScript.Script(text: "  A baker carries a crate.\n", source: .narration("talk.md")))
        XCTAssertTrue(told.hasSuffix("The script:\n\nA baker carries a crate."))
        XCTAssertTrue(told.contains("the scene's script, `talk.md`"))
        for part in ["Internal Cast", "External Cast", "Built-In Cast"] { XCTAssertTrue(told.contains(part), part) }
        XCTAssertTrue(told.contains("Draw nothing yet"))
        XCTAssertTrue(told.contains("When I confirm the list"))
        XCTAssertTrue(told.contains("one at a time"))
        XCTAssertTrue(told.contains("draw it alone on the ground of the scene's manner, and on each where the manner has a day and a night"))
        XCTAssertTrue(told.contains("Never change the scene's own file in this job"))
        XCTAssertEqual(CastForScript.title, "Make Cast for Script…")
    }
}
