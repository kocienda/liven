import XCTest
@testable import PartsKit

final class PassTests: XCTestCase {
    /// A subject standing at Block with a model file, in a temporary checkout that is the current directory.
    func building(state: String = "Block", _ body: (Subject) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        try fm.createDirectory(atPath: root + "/props", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "method cage-grid\nview front\nmodel props/knob.toml\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        try "# Knob\n\n**State:** \(state) · **Sits on:** nothing\n".write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
        try "x = 1\n".write(toFile: "props/knob.toml", atomically: true, encoding: .utf8)
        let subject = try Subject(name: "knob")
        var ledger = Ledger(subject: subject)
        try ledger.append("state", "Design, for the user -> \(state)", date: "d")
        try body(subject)
    }

    /// Draws a pass's pictures from the model as it stands (`drawModel`), and counts what was drawn.
    final class Drawer {
        var drawn: [String] = []
        func draw(_ subject: Subject) -> (String) throws -> Void {
            { pass in
                self.drawn.append(pass)
                try drawModel(subject)(pass)
            }
        }
    }

    func model() -> String { (try? String(contentsOfFile: "props/knob.toml", encoding: .utf8)) ?? "" }
    func edit(_ text: String) throws { try text.write(toFile: "props/knob.toml", atomically: true, encoding: .utf8) }

    func testBeginTakesTheLockCopiesTheFileAndNextNamesThePass() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            let pass = try passes.begin(date: "d")
            XCTAssertEqual(pass.name, "p1")
            XCTAssertEqual(pass.before, "start")
            XCTAssertEqual(drawer.drawn, [], "nothing is drawn at a pass's begin: its pictures are drawn at its look")
            XCTAssertTrue(try String(contentsOfFile: "scratch/building.txt", encoding: .utf8).hasPrefix("knob, Block"))
            XCTAssertEqual(try String(contentsOfFile: passes.saved("p1"), encoding: .utf8), "x = 1\n")
            XCTAssertThrowsError(try passes.begin(date: "d"), "one pass in flight at a time")
            let next = try Gate.next(subject: subject).joined(separator: "\n")
            XCTAssertTrue(next.contains("`p1` is in flight"), "a fresh session reads the pass in flight: \(next)")
            XCTAssertEqual(Passes(subject: subject).inFlight?.name, "p1", "read back from the ledger alone")
        }
    }

    func testAPassBelongsToABuildingStepWithAModel() throws {
        try building(state: "Measure") { subject in
            var passes = Passes(subject: subject)
            XCTAssertThrowsError(try passes.begin(date: "d"))
        }
        try building { subject in
            try FileManager.default.createDirectory(atPath: "scratch", withIntermediateDirectories: true)
            try "nose, Block, d\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
            var passes = Passes(subject: subject)
            XCTAssertThrowsError(try passes.begin(date: "d"), "another part holds the file") { error in
                XCTAssertTrue("\(error)".contains("nose"))
            }
        }
    }

    func testKeepFollowsThePairedLooksAnswer() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            XCTAssertThrowsError(try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: f"), date: "d", draw: drawer.draw(subject)),
                                 "an unchanged model is no pass")
            try edit("x = 2\n")
            // a.png is the later pass, and the look picked a; changed over, the second look picked b: kept.
            let kept = try passes.keep(agent: FakeAgent.picksThePass(fault: "the tip is round"), date: "d",
                                       draw: drawer.draw(subject), afterFirst: true)
            XCTAssertEqual(kept.kept, true)
            XCTAssertEqual(kept.fault, "the tip is round")
            XCTAssertEqual(passes.said(of: "p1"), "the paired look picked this pass in both orders")
            XCTAssertEqual(model(), "x = 2\n")
            XCTAssertEqual(passes.lastKept?.name, "p1")

            let next = try passes.begin(date: "d")
            XCTAssertEqual(next.before, "p1", "a pass is judged against the last one kept")
            try edit("x = 3\n")
            // a.png is the later pass, and the look picked b: dropped, and the file put back.
            let dropped = try passes.keep(agent: FakeAgent(answer: "pick=b\nfault: the bridge sags"), date: "d",
                                          draw: drawer.draw(subject), afterFirst: true)
            XCTAssertEqual(dropped.kept, false)
            XCTAssertEqual(model(), "x = 2\n", "a dropped pass puts the file back")
            XCTAssertNil(Passes(subject: subject).inFlight)
            XCTAssertEqual(drawer.drawn, ["p1", "p1-before", "p2", "p2-before"], "each keep draws the pass and, from its copy, the model before it")
        }
    }

    func testAPassIsKeptOnlyWhereItIsPickedInBothOrders() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("x = 2\n")
            // A looker that picks the first picture whatever it shows: the pass as a, then the model before as a.
            let first = FakeAgent(answer: "pick=a\nfault: the tip is round", then: "pick=a\nfault: the bridge sags")
            let dropped = try passes.keep(agent: first, date: "d", draw: drawer.draw(subject), afterFirst: true)
            XCTAssertEqual(dropped.kept, false)
            XCTAssertEqual(dropped.fault, "the bridge sags", "the fault of the look that did not pick the pass")
            XCTAssertEqual(model(), "x = 1\n", "the file is put back")
            XCTAssertEqual(first.handed, [["a", "b"], ["a", "b"]])
            XCTAssertEqual(drawer.drawn, ["p1", "p1-before"], "the second look is of the same two sheets, changed over")
            XCTAssertTrue(passes.said(of: "p1").contains("picture A both times"), passes.said(of: "p1"))
            let pairs = Ledger(subject: subject).lines("pair").map(\.rest)
            XCTAssertEqual(pairs, ["p1 p1-before a=after", "p1 p1-before a=before"])
            let looks = Looks(subject: subject).entries.filter { $0.kind == "paired" }
            XCTAssertEqual(looks.map { $0.field("round") }, ["1", "2"])
            XCTAssertEqual(looks.map { $0.field("better") }, ["after", "before"])
            XCTAssertEqual(Passes(subject: subject).passes.last?.end, "drop")

            // A second look that picks neither drops the pass too, and is no pick of a place.
            try passes.begin(date: "d")
            try edit("x = 3\n")
            let neither = FakeAgent(answer: "pick=a\nfault: flat", then: "pick=none\nfault: they look alike")
            XCTAssertEqual(try passes.keep(agent: neither, date: "d", draw: drawer.draw(subject), afterFirst: true).kept, false)
            XCTAssertFalse(passes.said(of: "p2").contains("both times"))

            // A first look that does not pick the pass is the only look: no second could keep it.
            try passes.begin(date: "d")
            try edit("x = 4\n")
            let once = FakeAgent(answer: "pick=b\nfault: flat")
            XCTAssertEqual(try passes.keep(agent: once, date: "d", draw: drawer.draw(subject), afterFirst: true).kept, false)
            XCTAssertEqual(once.handed.count, 1)

            var again = Looks(subject: subject)
            XCTAssertThrowsError(try again.paired(pass: "p1", agent: once, date: "d"), "one look for each order a pass was paired in")
        }
    }

    func testDropPutsTheFileBackWithNoLook() throws {
        try building { subject in
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("broken")
            XCTAssertThrowsError(try passes.drop(why: "", date: "d"), "a drop says why")
            try passes.drop(why: "the cage tore at the rim", date: "d")
            XCTAssertEqual(model(), "x = 1\n")
            XCTAssertEqual(Passes(subject: subject).passes.last?.end, "drop")
        }
    }

    func testThreeDropsInARowWantADiagnosis() throws {
        try building { subject in
            var passes = Passes(subject: subject)
            for _ in 0..<3 {
                try passes.begin(date: "d")
                try passes.drop(why: "it did not read", date: "d")
            }
            XCTAssertThrowsError(try passes.begin(date: "d")) { error in
                XCTAssertTrue("\(error)".hasPrefix("diagnose"), "\(error)")
            }
            XCTAssertTrue(try Gate.next(subject: subject).joined(separator: "\n").contains("diagnose"))
            XCTAssertThrowsError(try passes.diagnose("dunno", date: "d"), "a diagnosis is a sentence")
            try passes.diagnose("the rim is pinned by the bridge row, so the next pass frees the bridge", date: "d")
            XCTAssertNoThrow(try passes.begin(date: "d"), "counting starts again after a diagnosis")
            XCTAssertThrowsError(try passes.diagnose("the rim is pinned by the bridge row and more", date: "d"), "nothing has stalled")
        }
    }

    func testTheSameFaultOnThreeKeptPassesWantsADiagnosis() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            for (index, fault) in ["The tip is too round.", "the tip is too round", "THE TIP IS TOO ROUND!"].enumerated() {
                try passes.begin(date: "d")
                try edit("x = \(index + 10)\n")
                let (kept, _) = try passes.keep(agent: FakeAgent.picksThePass(fault: fault), date: "d",
                                                draw: drawer.draw(subject), afterFirst: true)
                XCTAssertTrue(kept)
            }
            XCTAssertNotNil(passes.stall)
            XCTAssertThrowsError(try passes.begin(date: "d"))
        }
    }

    func testAKeptPassBetweenDropsBreaksTheRun() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            for keep in [false, false, true, false, false] {
                try passes.begin(date: "d")
                if keep {
                    try edit("x = 9\n")
                    try passes.keep(agent: FakeAgent.picksThePass(), date: "d", draw: drawer.draw(subject), afterFirst: true)
                } else {
                    try passes.drop(why: "it did not read", date: "d")
                }
            }
            XCTAssertNil(passes.stall)
        }
    }
}
