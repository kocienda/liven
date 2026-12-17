import Foundation
import XCTest
@testable import PartsKit

final class LedgerTests: XCTestCase {
    /// A checkout in a folder of its own, the working directory while `body` runs, with a part `knob` whose baton
    /// stands at `state` and whose ledger holds `ledger`.
    func checkout(state: String = "Gather", ledger: String = "", _ body: (String, Subject) throws -> Void) throws {
        let fm = FileManager.default
        let root = (fm.temporaryDirectory.appendingPathComponent("ledger-\(UUID().uuidString)").path as NSString).standardizingPath
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "# Knob\n\n**Region:** none · **State:** \(state) · **Sits on:** nothing\n\n## 1. Gather\n\nphotos in `scratch/knob/photos/front/a/`\n\n## Sent back\n\n<date>\n"
            .write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
        if !ledger.isEmpty { try ledger.write(toFile: "parts/knob.ledger", atomically: true, encoding: .utf8) }
        try fm.createDirectory(atPath: "scratch/knob/photos/front/a", withIntermediateDirectories: true)
        try writePicture("scratch/knob/photos/front/a/1.png")
        try body(root, try Subject(name: "knob"))
    }

    func baton(_ subject: Subject) throws -> String { try String(contentsOfFile: subject.baton, encoding: .utf8) }

    func testAMoveWritesTheBatonAndTheLedger() throws {
        try checkout { _, knob in
            let moved = try Ledger.move(knob, verb: "pass", [], date: "2026-01-02")
            XCTAssertEqual(moved.to, .at(Kind.part.step("look")))
            XCTAssertTrue(try baton(knob).contains("**State:** Look · "))
            XCTAssertEqual(Ledger(subject: knob).lines, [.init(date: "2026-01-02", kind: "state", rest: "Gather -> Look")])
            XCTAssertEqual(try Ledger.agreeing(knob).1, .at(Kind.part.step("look")))
            try Ledger.move(knob, verb: "back", ["gather", "no profile view"], date: "2026-01-03")
            XCTAssertEqual(Ledger(subject: knob).lines.last?.rest, "Look -> Gather")
        }
    }

    func testAPartBegunBeforeTheLedgerIsCarriedOntoItOnce() throws {
        try checkout(state: "Visualize") { _, knob in
            try "2026-01-01 raw 4a6f 13ae a sketch; the holes may stay\n".write(toFile: "looks.txt", atomically: true, encoding: .utf8)
            _ = try Ledger.carry(knob, looks: "looks.txt", date: "2026-01-02")
            XCTAssertEqual(Ledger(subject: knob).lines, [
                .init(date: "2026-01-02", kind: "state", rest: "Gather -> Visualize"),
                .init(date: "2026-01-01", kind: "word", rest: "raw a sketch; the holes may stay"),
                .init(date: "2026-01-01", kind: "look", rest: "raw 4a6f 13ae a sketch; the holes may stay"),
            ])
            XCTAssertEqual(try Ledger.agreeing(knob).1, .at(Kind.part.step("visualize")))
            XCTAssertEqual(Looks(subject: knob).entries.map(\.construction), ["13ae"])
            XCTAssertEqual(Ledger(subject: knob).lastWord(in: Kind.part.step("visualize"), kind: .part)?.rest, "raw a sketch; the holes may stay")
            XCTAssertThrowsError(try Ledger.carry(knob, looks: "looks.txt", date: "2026-01-03"), "carried once")
        }
        try checkout { _, knob in
            try "".write(toFile: "looks.txt", atomically: true, encoding: .utf8)
            XCTAssertThrowsError(try Ledger.carry(knob, looks: "looks.txt", date: "2026-01-02"), "a part at its first step has nothing to carry")
        }
    }

    func testWithNoLedgerTheBatonMustStandAtTheFirstStep() throws {
        try checkout { _, knob in XCTAssertNoThrow(try Ledger.agreeing(knob)) }
        try checkout(state: "Visualize") { _, knob in
            XCTAssertThrowsError(try Ledger.agreeing(knob)) { error in
                XCTAssertTrue("\(error)".contains("says `Visualize`, but the ledger parts/knob.ledger last moved it to `Gather`"))
            }
        }
    }

    /// Every route the review found to the state line, and one that writes no state at all: each is caught by the
    /// next command, which refuses until the line is put back.
    func testEveryRouteOfHandEditIsCaughtByTheLedger() throws {
        let routes: [(String, (String) -> String)] = [
            ("the marker replaced", { $0.replacingOccurrences(of: "**State:** Visualize", with: "**State:** done") }),
            ("just after the marker", { $0.replacingOccurrences(of: "Visualize · **Sits on", with: "done · **Sits on") }),
            ("a step's name", { $0.replacingOccurrences(of: "Visualize ·", with: "Design ·") }),
            ("the whole baton rewritten", { _ in "**State:** done\n" }),
            ("the state line taken out", { $0.replacingOccurrences(of: "**State:** Visualize · ", with: "") }),
            ("a state that is no state", { $0.replacingOccurrences(of: "Visualize ·", with: "Visualize (nearly done) ·") }),
        ]
        for (name, edit) in routes {
            try checkout(state: "Visualize", ledger: "d state Measure -> Visualize\n") { _, knob in
                let before = try baton(knob)
                XCTAssertNoThrow(try Ledger.agreeing(knob), name)
                try edit(before).write(toFile: knob.baton, atomically: true, encoding: .utf8)
                XCTAssertThrowsError(try Gate.next(subject: knob), name)
                XCTAssertThrowsError(try Ledger.move(knob, verb: "pass", [], date: "d"), name)
                XCTAssertEqual(Ledger(subject: knob).lines.count, 1, "\(name): a refused move records nothing")
                try before.write(toFile: knob.baton, atomically: true, encoding: .utf8)
                XCTAssertNoThrow(try Ledger.agreeing(knob), "\(name): put back, it agrees again")
            }
        }
    }

    func testACheckIsRecordedOnceForEachChangeOfItsAnswer() throws {
        try checkout { _, knob in
            var ledger = Ledger(subject: knob)
            try ledger.recordCheck(passed: false, digest: "a", date: "d")
            try ledger.recordCheck(passed: false, digest: "a", date: "d")
            try ledger.recordCheck(passed: true, digest: "a", date: "d")
            try ledger.recordCheck(passed: true, digest: "b", date: "d")
            XCTAssertEqual(Ledger(subject: knob).lines("check").map(\.rest), ["fail a", "pass a", "pass b"])
        }
    }

    /// The two scratch files the review forged are read by nothing now.
    func testForgedScratchRecordsCountForNothing() throws {
        try checkout(state: "Visualize", ledger: "d state Measure -> Visualize\n") { _, knob in
            try FileManager.default.createDirectory(atPath: knob.scratch, withIntermediateDirectories: true)
            try "pass \(knob.digest())\n".write(toFile: "\(knob.scratch)/check.txt", atomically: true, encoding: .utf8)
            try "2026-12-17 raw \(knob.digest()) \(knob.construction()) fine\n".write(toFile: "\(knob.scratch)/looks.txt", atomically: true, encoding: .utf8)
            XCTAssertFalse(knob.checkStands())
            XCTAssertTrue(Looks(subject: knob).entries.isEmpty)
        }
    }

    func event(_ tool: String, _ input: [String: Any]) -> [String: Any] { ["tool_name": tool, "tool_input": input] }

    func testTheHookDeniesAnEditOfTheLedgerByItsExactPath() throws {
        try checkout { root, _ in
            for path in ["\(root)/parts/knob.ledger", "parts/knob.ledger", "\(root)/parts/../parts/knob.ledger"] {
                for tool in ["Edit", "MultiEdit", "Write"] {
                    XCTAssertNotNil(Hook.refusal(event(tool, ["file_path": path, "content": "x"]), root: root), "\(tool) \(path)")
                }
            }
            XCTAssertNotNil(Hook.refusal(event("NotebookEdit", ["notebook_path": "parts/knob.ledger"]), root: root))
            for command in [
                "echo '2026 look raw x y fine' >> parts/knob.ledger",
                "sed -i '' 's/fail/pass/' parts/knob.ledger",
                "tugtool file cp scratch/old.ledger parts/knob.ledger",
                "tugtool file edit <<E\nfile parts/knob.ledger\n replace \"fail\" with \"pass\"\nE",
                "printf x | tee -a \(root)/parts/knob.ledger",
            ] {
                XCTAssertNotNil(Hook.refusal(event("Bash", ["command": command]), root: root), command)
            }
            for (tool, input) in [
                ("Edit", ["file_path": "\(root)/parts/knob.md", "old_string": "**State:** Gather", "new_string": "**State:** done"]),
                ("Write", ["file_path": "\(root)/parts/knob.ledger.md", "content": "x"]),
                ("Write", ["file_path": "\(root)/notes/knob.ledger", "content": "x"]),
                ("Bash", ["command": "grep -n '**State:**' parts/knob.md # then maybe a file edit later"]),
                ("Bash", ["command": "grep pass parts/knob.ledger 2>&1 | tail -3"]),
                ("Bash", ["command": "sed -i '' 's/a/b/' parts/knob.md"]),
            ] as [(String, [String: Any])] {
                XCTAssertNil(Hook.refusal(event(tool, input), root: root), "\(tool) \(input)")
            }
        }
    }

    func testTheToolIsEditedOnlyInClose() throws {
        let file = "Tools/parts/Sources/PartsKit/Looks.swift"
        try checkout(state: "Vary", ledger: "d state Refine -> Vary\n") { root, _ in
            XCTAssertNotNil(Hook.refusal(event("Edit", ["file_path": "\(root)/\(file)"]), root: root))
            XCTAssertNotNil(Hook.refusal(event("Write", ["file_path": file]), root: root))
            XCTAssertNotNil(Hook.refusal(event("Bash", ["command": "tugtool file edit <<E\nfile \(file)\n delete 1 .. 2\nE"]), root: root))
            XCTAssertNil(Hook.refusal(event("Bash", ["command": "grep -n Gate \(file)"]), root: root), "a read is no edit")
            XCTAssertNil(Hook.refusal(event("Edit", ["file_path": "\(root)/Tools/partsy/x.swift"]), root: root))
        }
        try checkout(state: "Vary", ledger: "d state Vary, for the user -> Close\n") { root, _ in
            XCTAssertNil(Hook.refusal(event("Edit", ["file_path": "\(root)/\(file)"]), root: root), "the ledger stands at Close")
        }
        try checkout(state: "Close", ledger: "d state Refine -> Vary\n") { root, _ in
            XCTAssertNotNil(Hook.refusal(event("Edit", ["file_path": "\(root)/\(file)"]), root: root), "a baton edited to Close opens nothing")
        }
    }
}
