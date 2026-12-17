import XCTest
@testable import PartsKit

final class BuildingGatesTests: XCTestCase {
    /// A subject at a building step with its sections filled, a model file and the lock not yet taken.
    func at(_ state: String, from: String = "Design, for the user", section: String = "Filled.", _ body: (Subject) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        for folder in ["parts", "props", "scratch"] { try fm.createDirectory(atPath: "\(root)/\(folder)", withIntermediateDirectories: true) }
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "method cage-grid\nview front\nmodel props/knob.toml\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        let sections = ["6. Block", "7. Refine", "8. Vary", "9. Close"].map { "## \($0)\n\n\(section)\n" }.joined(separator: "\n")
        try "# Knob\n\n**State:** \(state) · **Sits on:** nothing\n\n\(sections)\n## Sent back\n\nnone\n".write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
        try "x = 1\n".write(toFile: "props/knob.toml", atomically: true, encoding: .utf8)
        let subject = try Subject(name: "knob")
        var ledger = Ledger(subject: subject)
        try ledger.append("state", "\(from) -> \(state)", date: "d")
        try body(subject)
    }

    func faults(_ subject: Subject, _ step: String, running: Bool = false) throws -> [String] {
        Gate.faults(step: Kind.part.step(step), subject: subject, baton: try Baton(subject: subject), running: running)
    }

    let draw: (Subject) -> (String) throws -> Void = drawModel

    /// One pass begun, the model changed, and kept by a paired look.
    func keptPass(_ subject: Subject, model: String) throws -> String {
        var passes = Passes(subject: subject)
        let pass = try passes.begin(date: "d")
        try model.write(toFile: "props/knob.toml", atomically: true, encoding: .utf8)
        let (kept, _) = try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: flat"), date: "d", draw: draw(subject), afterFirst: true)
        XCTAssertTrue(kept)
        return pass.name
    }

    func testBlocksGateWantsTheLockAKeptPassAChangedModelAndTheUsersRawLook() throws {
        try at("Block") { subject in
            let before = try faults(subject, "block").joined(separator: "\n")
            XCTAssertTrue(before.contains("not held"), before)
            XCTAssertTrue(before.contains("no pass is kept"), before)
            _ = try keptPass(subject, model: "x = 2\n")
            XCTAssertEqual(try faults(subject, "block").count, 1)
            XCTAssertTrue(try faults(subject, "block").joined().contains("raw look"))
            _ = try UserWord.recording(XCTUnwrap(UserWord.parse("/part knob raw: the dome sits too far back")), date: "d")
            XCTAssertEqual(try faults(subject, "block"), [])
            try "x = 1\n".write(toFile: "props/knob.toml", atomically: true, encoding: .utf8)
            XCTAssertTrue(try faults(subject, "block").joined().contains("as it was"), "a model put back as it began is no work")
        }
    }

    func testAPassFromAnEarlierStayDoesNotCount() throws {
        try at("Block") { subject in
            _ = try keptPass(subject, model: "x = 2\n")
            var ledger = Ledger(subject: subject)
            try ledger.append("state", "Block -> Design", date: "d")
            try ledger.append("state", "Design -> Block", date: "d")
            try "nose, Block, d\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
            let found = try faults(subject, "block").joined(separator: "\n")
            XCTAssertTrue(found.contains("no pass is kept"), found)
            XCTAssertTrue(found.contains("another part holds"), found)
        }
    }

    func testRefinesGateWantsTheStrangerToReadItAsReal() throws {
        try at("Refine", from: "Block, for the user") { subject in
            let pass = try keptPass(subject, model: "x = 3\n")
            XCTAssertTrue(try faults(subject, "refine").joined().contains("no captionless look"))
            var looks = Looks(subject: subject)
            try looks.captionless(pass: pass, agent: FakeAgent(answer: "A grey bolt.\nreal=no"), date: "d", draw: draw(subject))
            XCTAssertTrue(try faults(subject, "refine").joined().contains("A grey bolt."))
        }
        try at("Refine", from: "Block, for the user") { subject in
            let pass = try keptPass(subject, model: "x = 3\n")
            var looks = Looks(subject: subject)
            try looks.captionless(pass: pass, agent: FakeAgent(answer: "A nose.\nreal=yes"), date: "d", draw: draw(subject))
            XCTAssertEqual(try faults(subject, "refine"), [])
        }
    }

    func testVaryEndsOnALookThatSaysYesAndItsStopShowsTheModelAloneFirst() throws {
        try at("Vary", from: "Refine") { subject in
            let first = try keptPass(subject, model: "x = 4\n")
            var looks = Looks(subject: subject)
            try looks.captionless(pass: first, agent: FakeAgent(answer: "A melted candle.\nreal=no"), date: "d", draw: draw(subject))
            XCTAssertTrue(try faults(subject, "vary").joined().contains("A melted candle."), "a stop for the user is reached on a yes")
            XCTAssertThrowsError(try Ledger.move(subject, verb: "pass", [], date: "d"))
            let pass = try keptPass(subject, model: "x = 5\n")
            try looks.captionless(pass: pass, agent: FakeAgent(answer: "A human nose, in clay.\nreal=yes"), date: "d", draw: draw(subject))
            XCTAssertEqual(try faults(subject, "vary"), [])
            try Ledger.move(subject, verb: "pass", [], date: "d")
            let next = try Gate.next(subject: subject)
            XCTAssertTrue(next[1].contains("\(pass)/alone.png"), "the model alone, before anything else: \(next)")
            XCTAssertTrue(next[2].contains("A human nose, in clay."))
        }
    }

    func testClosesGateRunsTheChecksItselfOnlyWhenItMovesTheState() throws {
        let was = Gate.runCheck
        defer { Gate.runCheck = was }
        var ran: [String] = []
        Gate.runCheck = { ran.append($0); return $0 != "./check-looks" }
        try at("Close", from: "Vary, for the user", section: "The standing gate: `reels/measure/knob.measure.toml`.") { subject in
            try "knob, Close, d\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
            XCTAssertTrue(try faults(subject, "close").contains { $0.contains("names `reels/measure/knob.measure.toml`, which is not there") })
            try FileManager.default.createDirectory(atPath: "reels/measure", withIntermediateDirectories: true)
            try "[measure]\n".write(toFile: "reels/measure/knob.measure.toml", atomically: true, encoding: .utf8)
            XCTAssertTrue(try faults(subject, "close").contains { $0.contains("no pass was ever kept") })
            var ledger = Ledger(subject: subject)
            try ledger.append("pass", "begin p1 block before=start model=abc", date: "d")
            try ledger.append("pass", "keep p1 -- fault: flat", date: "d")
            XCTAssertEqual(try faults(subject, "close"), [], "reading the gate runs nothing")
            XCTAssertTrue(ran.isEmpty)
            XCTAssertThrowsError(try Ledger.move(subject, verb: "pass", [], date: "d")) { error in
                XCTAssertTrue("\(error)".contains("`./check-looks` is red"), "\(error)")
            }
            XCTAssertEqual(ran, Gate.closeChecks)
            Gate.runCheck = { _ in true }
            XCTAssertEqual(try Ledger.move(subject, verb: "pass", [], date: "d").to, .forUser(Kind.part.step("close")), "Close waits on the user's word")
        }
    }

    func testClosesChecksDoNotRunWhileTheSectionIsUnfinished() throws {
        let was = Gate.runCheck
        defer { Gate.runCheck = was }
        var ran = 0
        Gate.runCheck = { _ in ran += 1; return true }
        try at("Close", from: "Vary, for the user", section: "<the tests and the gate>") { subject in
            try "knob, Close, d\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
            XCTAssertThrowsError(try Ledger.move(subject, verb: "pass", [], date: "d"))
            XCTAssertEqual(ran, 0)
        }
    }

    func testASectionLongerThanAScreenIsRefused() throws {
        let long = (1...60).map { "line \($0)" }.joined(separator: "\n")
        try at("Block", section: long) { subject in
            XCTAssertTrue(try faults(subject, "block").contains { $0.hasPrefix("section 6 is 60 lines") })
        }
        let wide = String(repeating: "word ", count: 1_100)
        try at("Block", section: wide) { subject in
            XCTAssertTrue(try faults(subject, "block").contains { $0.contains("characters at most") })
        }
    }
}
