import Foundation
import XCTest
@testable import PartsKit

/// A method reports what its check held, what was set aside and which views went unchecked, through its interface; the
/// check writes them into its ledger line, fails when it held nothing, and holding less than at the user's raw look
/// wants a new raw look.
extension RawLookTests {
    /// The sandbox case: every traced curve set aside with `unused` and no view with an `edge` line.
    func setEverythingAside(_ method: CageGridMethod) throws {
        try "unused front side no reason\nunused front shadow a fold, no outline\n"
            .write(toFile: method.contoursSpec, atomically: true, encoding: .utf8)
    }

    func testTheMethodReportsWhatItHeld() throws {
        try checkout(ledger: "", state: "Visualize") { _, method in
            try makeAim(method)
            let holding = method.holding()
            XCTAssertEqual(holding.held, ["front side, read by the list `tip`"])
            XCTAssertEqual(holding.setAside, ["front shadow: a fold, no outline"])
            XCTAssertEqual(holding.unchecked, ["front"], "no `edge` line, so the view's shape is not checked")
            try "ground #000000\nview front 10 10 20 20\nedge front side\n".write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
            XCTAssertEqual(method.holding().held.count, 2)
            XCTAssertEqual(method.holding().unchecked, [])
        }
    }

    func testTheCheckWritesWhatItHeldIntoItsLine() throws {
        try checkout(ledger: "", state: "Visualize") { subject, method in
            try makeAim(method)
            let (lines, passed) = try subject.runCheck(date: "d")
            XCTAssertTrue(passed, lines.joined(separator: "\n"))
            let last = try XCTUnwrap(Ledger(subject: subject).lines("check").last)
            XCTAssertEqual(last.rest, "pass \(subject.digest()) held=1 aside=1 unchecked=front")
            XCTAssertTrue(lines.contains("views not checked: front"), lines.joined(separator: "\n"))
            XCTAssertTrue(subject.checkStands())
        }
    }

    func testACheckThatHeldNothingFails() throws {
        try checkout(ledger: "", state: "Visualize") { subject, method in
            try makeAim(method)
            try setEverythingAside(method)
            XCTAssertTrue(try method.check().passed, "the method's own measure finds nothing wrong")
            let (lines, passed) = try subject.runCheck(date: "d")
            XCTAssertFalse(passed)
            XCTAssertTrue(lines.contains { $0.hasPrefix("FAIL the check held nothing") }, lines.joined(separator: "\n"))
            XCTAssertEqual(lines.last, "check: FAIL")
            let last = try XCTUnwrap(Ledger(subject: subject).lines("check").last)
            XCTAssertEqual(last.rest, "fail \(subject.digest()) held=0 aside=2 unchecked=front")
            XCTAssertFalse(subject.checkStands())
        }
    }

    func testHoldingLessThanAtTheRawLookWantsANewOne() throws {
        try checkout(ledger: "a state Measure -> Visualize\n", state: "Visualize") { subject, method in
            try makeAim(method)
            _ = try UserWord.record(try XCTUnwrap(UserWord.parse("/part knob raw the tip sits low")), date: "d")
            var looks = Looks(subject: subject)
            XCTAssertEqual(looks.entries.last?.field("held"), "1")
            XCTAssertTrue(looks.rawStands())
            _ = try subject.runCheck(date: "d")
            // A cold look of this construction, so only a shortfall lets a second raw look in.
            var ledger = Ledger(subject: subject)
            try ledger.append("look", "cold \(subject.digest()) \(subject.construction()) 1=yes -- 1=yes", date: "d")

            try setEverythingAside(method)
            looks = Looks(subject: subject)
            XCTAssertEqual(looks.rawShortfall()?.then, 1)
            XCTAssertEqual(looks.rawShortfall()?.now, 0)
            XCTAssertFalse(looks.rawStands())
            let next = try Gate.next(subject: subject).joined(separator: "\n")
            XCTAssertTrue(next.contains("STOP for a new raw look"), next)
            XCTAssertTrue(next.contains("holds 0 of the aim, less than the 1"), next)
            XCTAssertTrue(Gate.visualize(subject).contains { $0.contains("a new raw look is wanted") })

            _ = try UserWord.record(try XCTUnwrap(UserWord.parse("/part knob raw now nothing is traced")), date: "e")
            looks = Looks(subject: subject)
            XCTAssertNil(looks.rawShortfall())
            XCTAssertTrue(looks.rawStands())
            XCTAssertEqual(looks.entries.last?.field("held"), "0")
        }
    }

    func testARawLookAfterAColdLookIsStillRefusedWithNoShortfall() throws {
        try checkout(ledger: "a state Measure -> Visualize\n", state: "Visualize") { subject, method in
            try makeAim(method)
            _ = try UserWord.record(try XCTUnwrap(UserWord.parse("/part knob raw the tip sits low")), date: "d")
            var ledger = Ledger(subject: subject)
            try ledger.append("look", "cold \(subject.digest()) \(subject.construction()) 1=yes -- 1=yes", date: "d")
            XCTAssertThrowsError(try UserWord.record(try XCTUnwrap(UserWord.parse("/part knob raw again")), date: "e"))
        }
    }
}
