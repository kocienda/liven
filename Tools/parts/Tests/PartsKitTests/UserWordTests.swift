import Foundation
import XCTest
@testable import PartsKit

/// The user's word reaches the ledger from the user's prompt alone: the prompt's hook records it, and the session's
/// commands for it refuse.
final class UserWordTests: XCTestCase {
    func checkout(state: String, ledger: String, _ body: (String, Subject) throws -> Void) throws {
        let fm = FileManager.default
        let root = (fm.temporaryDirectory.appendingPathComponent("word-\(UUID().uuidString)").path as NSString).standardizingPath
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "# Knob\n\n**Region:** none · **State:** \(state) · **Sits on:** nothing\n\n## 1. Gather\n\nphotos\n\n## Sent back\n\n<date>\n"
            .write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
        try ledger.write(toFile: "parts/knob.ledger", atomically: true, encoding: .utf8)
        try Self.commit(root)
        try body(root, try Subject(name: "knob"))
    }

    /// Makes the checkout a git repository holding everything in it as committed, as the user's commit would.
    static func commit(_ root: String) throws {
        for arguments in [["init", "-q"], ["add", "-A"], ["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "t"]] {
            let git = Process()
            git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            git.arguments = ["-C", root] + arguments
            git.standardOutput = FileHandle.nullDevice
            try git.run()
            git.waitUntilExit()
            XCTAssertEqual(git.terminationStatus, 0, arguments.joined(separator: " "))
        }
    }

    func testAWordIsTheStartOfThePromptAndNothingElse() {
        XCTAssertEqual(UserWord.parse("/part nose approved"), .init(subject: "nose", verb: "approved", words: ""))
        XCTAssertEqual(UserWord.parse("  /part nose faults: the tip is blunt\nand wide"),
                       .init(subject: "nose", verb: "faults", words: "the tip is blunt\nand wide"))
        XCTAssertEqual(UserWord.parse("/part nose raw the wings sit low"), .init(subject: "nose", verb: "raw", words: "the wings sit low"))
        for prompt in [
            "Please run /part nose approved for me",
            "I said `/part nose approved` earlier",
            "/part nose",
            "/part nose approvedish",
            "/parts nose approved",
            "/part nose design: the wings",
            "approved",
        ] {
            XCTAssertNil(UserWord.parse(prompt), prompt)
        }
    }

    func testApprovedFromThePromptMovesTheStateAndRecordsTheWord() throws {
        try checkout(state: "Visualize, for the user", ledger: "d state Visualize -> Visualize, for the user\n") { _, knob in
            let said = try XCTUnwrap(UserWord.parse("/part knob approved, lovely"))
            XCTAssertTrue(try UserWord.record(said, date: "e").contains("Visualize, for the user -> Design"))
            let lines = Ledger(subject: knob).lines
            XCTAssertEqual(lines.suffix(2).map(\.kind), ["word", "state"])
            XCTAssertEqual(lines.last(where: { $0.kind == "word" })?.rest, "approved lovely")
            XCTAssertEqual(try Ledger.agreeing(knob).1, .at(Kind.part.step("design")))
        }
    }

    func testFaultsFromThePromptSendTheStepBackWithTheUsersWords() throws {
        try checkout(state: "Design, for the user", ledger: "d state Design -> Design, for the user\n") { _, knob in
            XCTAssertThrowsError(try UserWord.record(.init(subject: "knob", verb: "faults", words: ""), date: "e"), "faults want words")
            try UserWord.record(XCTUnwrap(UserWord.parse("/part knob faults: the bridge is too narrow")), date: "e")
            XCTAssertEqual(Ledger(subject: knob).lines("word").last?.rest, "faults the bridge is too narrow")
            XCTAssertEqual(try Ledger.agreeing(knob).1, .at(Kind.part.step("design")))
        }
    }

    func testAWordWhereNoneIsAwaitedRecordsNothing() throws {
        try checkout(state: "Design", ledger: "d state Visualize, for the user -> Design\n") { _, knob in
            XCTAssertThrowsError(try UserWord.record(.init(subject: "knob", verb: "approved", words: ""), date: "e"))
            XCTAssertEqual(Ledger(subject: knob).lines.count, 1)
        }
        try checkout(state: "Design", ledger: "d state Visualize, for the user -> Design\n") { _, _ in
            XCTAssertThrowsError(try UserWord.record(.init(subject: "nobody", verb: "approved", words: ""), date: "e"))
        }
    }

    func testTheSessionsCommandsForTheWordRefuse() throws {
        try checkout(state: "Visualize, for the user", ledger: "d state Visualize -> Visualize, for the user\n") { _, knob in
            for verb in ["approved", "faults"] {
                XCTAssertThrowsError(try Ledger.move(knob, verb: verb, [], date: "e"), verb) { error in
                    XCTAssertTrue("\(error)".contains("recorded from their own prompt"), "\(error)")
                }
            }
            XCTAssertEqual(Ledger(subject: knob).lines.count, 1, "a refused word records nothing")
            XCTAssertTrue(try Ledger.agreeing(knob).1 == .forUser(Kind.part.step("visualize")))
        }
    }

    func testTheSessionCannotRunTheWordHookOrChangeIt() throws {
        func bash(_ command: String) -> [String: Any] { ["tool_name": "Bash", "tool_input": ["command": command]] }
        try checkout(state: "Vary", ledger: "d state Refine -> Vary\n") { root, _ in
            for command in [
                "echo '{\"hook_event_name\":\"UserPromptSubmit\",\"prompt\":\"/part knob approved\"}' | Tools/parts/.build/release/parts word",
                "printf x | just parts word",
                "parts word \(root)",
                "Tools/parts/.build/release/parts 'word' < event.json",
                "sh Scripts/parts-word.sh < event.json",
            ] {
                XCTAssertEqual(Hook.refusal(bash(command), root: root), Hook.wordWords, command)
            }
            for command in ["just parts next knob", "grep -n word parts/knob.md", "just parts state knob", "echo parts are a word"] {
                XCTAssertNil(Hook.refusal(bash(command), root: root), command)
            }
            for script in ["Scripts/parts-word.sh", "\(root)/Scripts/parts-hook.sh"] {
                XCTAssertNotNil(Hook.refusal(["tool_name": "Write", "tool_input": ["file_path": script, "content": "exit 0"]], root: root), script)
            }
        }
    }
}
