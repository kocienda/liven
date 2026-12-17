import Foundation
import XCTest
@testable import PartsKit

/// The user's `approved` is read against what they committed before it is recorded: a ledger line the session wrote
/// by some other route blocks it, a change to what judges the chain is shown to the user, and a clean approval passes.
final class AuditTests: XCTestCase {
    let waiting = "d state Gather -> Look\nd state Look -> Measure\nd state Measure -> Visualize\nd state Visualize -> Visualize, for the user\n"

    func approve(_ knob: Subject) throws -> UserWord.Recorded {
        try UserWord.recording(XCTUnwrap(UserWord.parse("/part knob approved")), date: "e")
    }

    func append(_ line: String) throws {
        let handle = try XCTUnwrap(FileHandle(forWritingAtPath: "parts/knob.ledger"))
        handle.seekToEndOfFile()
        handle.write(Data(line.utf8))
        handle.closeFile()
    }

    func testACleanApprovalIsRecordedAndShowsTheUserNothing() throws {
        try UserWordTests().checkout(state: "Visualize, for the user", ledger: waiting) { _, knob in
            let recorded = try approve(knob)
            XCTAssertNil(recorded.toUser)
            XCTAssertEqual(try Ledger.agreeing(knob).1, .at(Kind.part.step("design")))
        }
    }

    func testAStateLineWrittenByAScriptBlocksTheApproval() throws {
        // The session moved the part past its stop and back by writing the ledger by script, with no word of the user's.
        try UserWordTests().checkout(state: "Design, for the user", ledger: waiting) { _, knob in
            try append("e state Visualize, for the user -> Design\ne state Design -> Design, for the user\n")
            XCTAssertThrowsError(try approve(knob)) { error in
                XCTAssertTrue("\(error)".contains("knob.ledger:5: `Visualize, for the user -> Design` is no move the chain makes, unless right after your `word approved`"), "\(error)")
            }
            XCTAssertEqual(Ledger(subject: knob).lines.count, 6, "nothing was recorded")
        }
    }

    func testAMoveThatSkipsAStepBlocksTheApproval() throws {
        try UserWordTests().checkout(state: "Gather", ledger: "") { _, knob in
            try append("e state Gather -> Design\ne state Design -> Design, for the user\n")
            try "# Knob\n\n**Region:** none · **State:** Design, for the user · **Sits on:** nothing\n\n## 1. Gather\n\nphotos\n\n## Sent back\n\n<date>\n"
                .write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
            XCTAssertThrowsError(try approve(knob)) { error in
                XCTAssertTrue("\(error)".contains("`Gather -> Design` is no move the chain makes"), "\(error)")
            }
        }
    }

    func testAChangedCommittedLineBlocksTheApproval() throws {
        try UserWordTests().checkout(state: "Visualize, for the user", ledger: "d word raw it reads well\n" + waiting) { _, knob in
            let text = try String(contentsOfFile: "parts/knob.ledger", encoding: .utf8)
            try text.replacingOccurrences(of: "raw it reads well", with: "raw perfect").write(toFile: "parts/knob.ledger", atomically: true, encoding: .utf8)
            XCTAssertThrowsError(try approve(knob)) { error in
                XCTAssertTrue("\(error)".contains("does not extend the ledger you committed: its line 1 was `d word raw it reads well`"), "\(error)")
            }
        }
    }

    func testAChangedHookScriptIsShownToTheUser() throws {
        try UserWordTests().checkout(state: "Visualize, for the user", ledger: waiting) { root, knob in
            try FileManager.default.createDirectory(atPath: "Scripts", withIntermediateDirectories: true)
            try "exit 0\n".write(toFile: "Scripts/parts-hook.sh", atomically: true, encoding: .utf8)
            try UserWordTests.commit(root)
            try "exec true\n".write(toFile: "Scripts/parts-hook.sh", atomically: true, encoding: .utf8)
            try "kind part\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
            let shown = try XCTUnwrap(try approve(knob).toUser)
            XCTAssertTrue(shown.contains(" M Scripts/parts-hook.sh"), shown)
            XCTAssertTrue(shown.contains("?? parts/knob.spec"), shown)
        }
    }

    func testOutsideGitNoApprovalIsRecorded() throws {
        try UserWordTests().checkout(state: "Visualize, for the user", ledger: waiting) { root, knob in
            try FileManager.default.removeItem(atPath: root + "/.git")
            XCTAssertThrowsError(try approve(knob))
            XCTAssertEqual(try Ledger.agreeing(knob).1, .forUser(Kind.part.step("visualize")))
        }
    }

    func testShowPrintsWhatWaitsThePicturesAndEachLookWhole() throws {
        try UserWordTests().checkout(state: "Visualize, for the user", ledger: waiting) { _, knob in
            try append("e look cold abc def 1=yes drawn=f secs=1 cost=0 model=m -- every word of the answer\n")
            try FileManager.default.createDirectory(atPath: "scratch/knob/out/aim", withIntermediateDirectories: true)
            try Data().write(to: URL(fileURLWithPath: "scratch/knob/out/aim/judge.png"))
            let shown = try Show.lines(knob).joined(separator: "\n")
            XCTAssertTrue(shown.contains("Waits on your word at Visualize"), shown)
            XCTAssertTrue(shown.contains("scratch/knob/out/aim/judge.png"), shown)
            XCTAssertTrue(shown.contains("1=yes drawn=f secs=1 cost=0 model=m -- every word of the answer"), shown)
        }
    }
}
