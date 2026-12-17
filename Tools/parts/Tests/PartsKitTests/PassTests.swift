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

    /// Draws a pass's judge sheet as a blank file, and counts what was drawn.
    final class Drawer {
        var drawn: [String] = []
        func draw(_ subject: Subject) -> (String) throws -> Void {
            { pass in
                self.drawn.append(pass)
                let folder = Sheets(subject: subject).folder(pass)
                try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
                try Data().write(to: URL(fileURLWithPath: "\(folder)/judge.png"))
            }
        }
    }

    func model() -> String { (try? String(contentsOfFile: "props/knob.toml", encoding: .utf8)) ?? "" }
    func edit(_ text: String) throws { try text.write(toFile: "props/knob.toml", atomically: true, encoding: .utf8) }

    func testBeginTakesTheLockCopiesTheFileAndNextNamesThePass() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            let pass = try passes.begin(date: "d", draw: drawer.draw(subject))
            XCTAssertEqual(pass.name, "p1")
            XCTAssertEqual(pass.before, "start")
            XCTAssertEqual(drawer.drawn, ["start"], "the model as it stands is drawn once, as the first pass's before")
            XCTAssertTrue(try String(contentsOfFile: "scratch/building.txt", encoding: .utf8).hasPrefix("knob, Block"))
            XCTAssertEqual(try String(contentsOfFile: passes.saved("p1"), encoding: .utf8), "x = 1\n")
            XCTAssertThrowsError(try passes.begin(date: "d", draw: drawer.draw(subject)), "one pass in flight at a time")
            let next = try Gate.next(subject: subject).joined(separator: "\n")
            XCTAssertTrue(next.contains("`p1` is in flight"), "a fresh session reads the pass in flight: \(next)")
            XCTAssertEqual(Passes(subject: subject).inFlight?.name, "p1", "read back from the ledger alone")
        }
    }

    func testAPassBelongsToABuildingStepWithAModel() throws {
        try building(state: "Measure") { subject in
            var passes = Passes(subject: subject)
            XCTAssertThrowsError(try passes.begin(date: "d", draw: Drawer().draw(subject)))
        }
        try building { subject in
            try FileManager.default.createDirectory(atPath: "scratch", withIntermediateDirectories: true)
            try "nose, Block, d\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
            var passes = Passes(subject: subject)
            XCTAssertThrowsError(try passes.begin(date: "d", draw: Drawer().draw(subject)), "another part holds the file") { error in
                XCTAssertTrue("\(error)".contains("nose"))
            }
        }
    }

    func testKeepFollowsThePairedLooksAnswer() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            try passes.begin(date: "d", draw: drawer.draw(subject))
            XCTAssertThrowsError(try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: f"), date: "d", draw: drawer.draw(subject)),
                                 "an unchanged model is no pass")
            try edit("x = 2\n")
            // a.png is the later pass, and the look picked a: kept.
            let kept = try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: the tip is round"), date: "d",
                                       draw: drawer.draw(subject), afterFirst: true)
            XCTAssertEqual(kept.kept, true)
            XCTAssertEqual(model(), "x = 2\n")
            XCTAssertEqual(passes.lastKept?.name, "p1")

            let next = try passes.begin(date: "d", draw: drawer.draw(subject))
            XCTAssertEqual(next.before, "p1", "a pass is judged against the last one kept")
            try edit("x = 3\n")
            // a.png is the later pass, and the look picked b: dropped, and the file put back.
            let dropped = try passes.keep(agent: FakeAgent(answer: "pick=b\nfault: the bridge sags"), date: "d",
                                          draw: drawer.draw(subject), afterFirst: true)
            XCTAssertEqual(dropped.kept, false)
            XCTAssertEqual(model(), "x = 2\n", "a dropped pass puts the file back")
            XCTAssertNil(Passes(subject: subject).inFlight)
            XCTAssertEqual(drawer.drawn, ["start", "p1", "p2"])
        }
    }

    func testDropPutsTheFileBackWithNoLook() throws {
        try building { subject in
            var passes = Passes(subject: subject)
            try passes.begin(date: "d", draw: Drawer().draw(subject))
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
                try passes.begin(date: "d", draw: Drawer().draw(subject))
                try passes.drop(why: "it did not read", date: "d")
            }
            XCTAssertThrowsError(try passes.begin(date: "d", draw: Drawer().draw(subject))) { error in
                XCTAssertTrue("\(error)".hasPrefix("diagnose"), "\(error)")
            }
            XCTAssertTrue(try Gate.next(subject: subject).joined(separator: "\n").contains("diagnose"))
            XCTAssertThrowsError(try passes.diagnose("dunno", date: "d"), "a diagnosis is a sentence")
            try passes.diagnose("the rim is pinned by the bridge row, so the next pass frees the bridge", date: "d")
            XCTAssertNoThrow(try passes.begin(date: "d", draw: Drawer().draw(subject)), "counting starts again after a diagnosis")
            XCTAssertThrowsError(try passes.diagnose("the rim is pinned by the bridge row and more", date: "d"), "nothing has stalled")
        }
    }

    func testTheSameFaultOnThreeKeptPassesWantsADiagnosis() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            for (index, fault) in ["The tip is too round.", "the tip is too round", "THE TIP IS TOO ROUND!"].enumerated() {
                try passes.begin(date: "d", draw: drawer.draw(subject))
                try edit("x = \(index + 10)\n")
                let (kept, _) = try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: \(fault)"), date: "d",
                                                draw: drawer.draw(subject), afterFirst: true)
                XCTAssertTrue(kept)
            }
            XCTAssertNotNil(passes.stall)
            XCTAssertThrowsError(try passes.begin(date: "d", draw: drawer.draw(subject)))
        }
    }

    func testAKeptPassBetweenDropsBreaksTheRun() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            for keep in [false, false, true, false, false] {
                try passes.begin(date: "d", draw: drawer.draw(subject))
                if keep {
                    try edit("x = 9\n")
                    try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: flat"), date: "d", draw: drawer.draw(subject), afterFirst: true)
                } else {
                    try passes.drop(why: "it did not read", date: "d")
                }
            }
            XCTAssertNil(passes.stall)
        }
    }
}
