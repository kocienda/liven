import LivenAppCore
import LivenKit
import XCTest

/// The prompt area's logic: which connection it uses on first use, and the one undo step a prompt makes, undone
/// through the same guarded save as every other step.
final class PromptingTests: XCTestCase {
    func testTheChosenConnectionStandsAndFirstUseChoosesClaudeCodeThenTheAPI() {
        XCTAssertEqual(ConnectionChoice.choose(saved: .anthropicAPI, claudeReady: true, apiKeySet: false), .anthropicAPI)
        XCTAssertEqual(ConnectionChoice.choose(saved: .claudeCode, claudeReady: false, apiKeySet: true), .claudeCode)
        XCTAssertEqual(ConnectionChoice.choose(saved: nil, claudeReady: true, apiKeySet: true), .claudeCode)
        XCTAssertEqual(ConnectionChoice.choose(saved: nil, claudeReady: false, apiKeySet: true), .anthropicAPI)
        XCTAssertNil(ConnectionChoice.choose(saved: nil, claudeReady: false, apiKeySet: false))
    }

    func testAPromptIsOneUndoStepBackToTheBytesFromBeforeTheSend() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-prompt-\(UUID().uuidString).toml")
        defer { try? FileManager.default.removeItem(at: url) }
        let original = "# a scene, with its comments\nsize = [200, 100]\nend = 1\n\n[[shape]]\nkind = \"rect\" # the block\nat = [100, 50]\nsize = [40, 40]\n"
        try Data(original.utf8).write(to: url)
        let undo = PromptUndo(before: original)

        // The AI writes the file twice while the prompt runs; the app reads what it left.
        try Data(original.replacingOccurrences(of: "end = 1", with: "end = 2").utf8).write(to: url)
        let added = original + "\n[[shape]]\nkind = \"rect\"\nat = [40, 50]\nsize = [10, 10]\n"
        try Data(added.replacingOccurrences(of: "end = 1", with: "end = 2").utf8).write(to: url)
        let left = try SceneFile(contentsOf: url)
        let step = try XCTUnwrap(undo.step(after: left.text))
        XCTAssertEqual(step.name, "Prompt")

        guard case .saved(let restored, let redo) = Editing.undo(step, on: left) else { return XCTFail("the prompt did not undo") }
        XCTAssertEqual(try Data(contentsOf: url), Data(original.utf8))
        XCTAssertEqual(restored.text, original)
        XCTAssertEqual(redo, step.reversed)

        // A prompt that left the text as it was makes no step.
        XCTAssertNil(undo.step(after: original))
    }

    func testAPromptsUndoIsNotMadeOnAFileSomebodyElseChanged() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-prompt-\(UUID().uuidString).toml")
        defer { try? FileManager.default.removeItem(at: url) }
        let original = "size = [200, 100]\nend = 1\n"
        try Data(original.utf8).write(to: url)
        let undo = PromptUndo(before: original)
        try Data("size = [200, 100]\nend = 2\n".utf8).write(to: url)
        let left = try SceneFile(contentsOf: url)
        let step = try XCTUnwrap(undo.step(after: left.text))
        try Data("size = [200, 100]\nend = 3\n".utf8).write(to: url)
        guard case .dropped = Editing.undo(step, on: left) else { return XCTFail("an undo was made over somebody else's change") }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "size = [200, 100]\nend = 3\n")
    }
}
