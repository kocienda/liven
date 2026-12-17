import Foundation
import XCTest
@testable import PartsKit

/// The stops are the kind's table: a raw word is taken only at a raw stop and stands for that stay, Block's gate and
/// `next` hold its raw stop, and Close waits on the user's word, which the audit reads against what changed since
/// Close began.
final class StopsTests: XCTestCase {
    func raw(_ words: String) throws -> UserWord.Recorded {
        try UserWord.recording(XCTUnwrap(UserWord.parse("/part knob raw: \(words)")), date: "e")
    }

    func testTheTableSaysWhichStepsStopAndWhichHoldARawStop() {
        XCTAssertEqual(Kind.part.steps.filter(\.asksUser).map(\.name), ["visualize", "design", "block", "vary", "close"])
        XCTAssertEqual(Kind.part.steps.filter(\.raw).map(\.name), ["visualize", "block"])
        XCTAssertEqual(Kind.map.steps.filter(\.asksUser).count, Kind.map.steps.count)
        XCTAssertTrue(Kind.map.steps.allSatisfy { !$0.raw })
    }

    func testBlocksRawWordIsTakenOnceAFormIsKeptAndHeldByNext() throws {
        let gates = BuildingGatesTests()
        try gates.at("Block") { subject in
            XCTAssertThrowsError(try raw("too early")) { error in
                XCTAssertTrue("\(error)".contains("no pass is kept in Block"), "\(error)")
            }
            XCTAssertTrue(Ledger(subject: subject).lines("word").isEmpty, "nothing was recorded")
            let pass = try gates.keptPass(subject, model: "x = 2\n")
            let next = try Gate.next(subject: subject).joined(separator: "\n")
            XCTAssertTrue(next.contains("STOP for the user's raw look"), next)
            XCTAssertTrue(next.contains("\(pass)/alone.png"), next)
            XCTAssertThrowsError(try Ledger.move(subject, verb: "pass", [], date: "d"), "the gate holds the raw stop")
            _ = try raw("the dome sits too far back")
            XCTAssertFalse(try Gate.next(subject: subject).joined().contains("STOP"))
            XCTAssertNotNil(Ledger(subject: subject).rawLook(in: Kind.part.step("block"), kind: .part))
        }
    }

    func testARawLookFromAnEarlierStayDoesNotStand() throws {
        let gates = BuildingGatesTests()
        try gates.at("Block") { subject in
            _ = try gates.keptPass(subject, model: "x = 2\n")
            _ = try raw("the dome sits too far back")
            XCTAssertEqual(Gate.rawStop(Kind.part.step("block"), subject: subject), [])
            var ledger = Ledger(subject: subject)
            try ledger.append("state", "Block -> Design", date: "d")
            try ledger.append("state", "Design -> Block", date: "d")
            XCTAssertEqual(Gate.rawStop(Kind.part.step("block"), subject: subject).count, 1, "a new stay wants a new raw look")
        }
    }

    func testARawWordIsRefusedAwayFromARawStop() throws {
        try UserWordTests().checkout(state: "done", ledger: "d state Close, for the user -> done\n") { _, knob in
            XCTAssertThrowsError(try raw("it looks fine")) { error in
                XCTAssertTrue("\(error)".contains("which is no raw stop"), "\(error)")
                XCTAssertTrue("\(error)".contains("Visualize and Block"), "\(error)")
            }
            XCTAssertEqual(Ledger(subject: knob).lines.count, 1, "nothing was recorded")
        }
        try UserWordTests().checkout(state: "Refine", ledger: "d state Block, for the user -> Refine\n") { _, knob in
            XCTAssertThrowsError(try raw("it looks fine"))
            XCTAssertEqual(Ledger(subject: knob).lines.count, 1)
        }
    }

    func testCloseWaitsForTheWordAndTheAuditListsWhatChangedSinceCloseBegan() throws {
        let ledger = "d state Vary, for the user -> Close\nd state Close -> Close, for the user\n"
        try UserWordTests().checkout(state: "Close, for the user", ledger: ledger) { root, knob in
            let next = try Gate.next(subject: knob).joined(separator: "\n")
            XCTAssertTrue(next.contains("waiting on the user"), next)
            XCTAssertThrowsError(try Ledger.move(knob, verb: "approved", [], date: "e"), "no command records the word")
            try FileManager.default.createDirectory(atPath: "Tools/parts", withIntermediateDirectories: true)
            try "// what the part taught\n".write(toFile: "Tools/parts/Taught.swift", atomically: true, encoding: .utf8)
            try UserWordTests.commit(root)
            let recorded = try UserWord.recording(XCTUnwrap(UserWord.parse("/part knob approved")), date: "e")
            XCTAssertTrue(recorded.toUser?.contains("since Close began: A Tools/parts/Taught.swift") == true, "\(recorded.toUser ?? "nothing")")
            XCTAssertEqual(try Ledger.agreeing(knob).1, .done)
        }
    }
}
