import AppKit
import XCTest
@testable import LivenKit

/// The `states` form down the frame and the choice of direction: Tug's golden `states-arc-lifecycle.json`, the full
/// sketch-to-join lifecycle, rewritten as a Liven entry and laid out both ways; with no `orient` the direction whose
/// measure is larger, across on a tie and a written `orient` never overruled; and the main line's budget, five states
/// across and seven down, noted at layout.
extension StatesLayoutTests {
    /// Tug's golden spec, rewritten by rote, its keyed table left out; `orient` written as given, or not at all.
    func lifecycle(orient: String?) -> String {
        """
        [[diagram]]
        form = "states"
        title = "Every arc runs sketch to join; a planned one is devised and reviewed first"
        \(orient.map { "orient = \"\($0)\"" } ?? "")
        start = "sketch"
        states = [
          { id = "sketch", name = "sketch", sub = "the conversation's shape" },
          { id = "brief", name = "brief", sub = "an entry on a cycle" },
          { id = "devise", name = "devise", sub = "writes the plan" },
          { id = "review", name = "review", sub = "reads the plan cold" },
          { id = "implement", name = "implement", sub = "one step a turn" },
          { id = "audit", name = "audit", sub = "reads the diff cold" },
          { id = "joined", name = "joined", tone = "good", end = true },
          { id = "waiting", name = "waiting", sub = "on another entry", tone = "caution", under = "brief" },
          { id = "stopped", name = "stopped", sub = "one reason, resumable", tone = "caution", under = "review" },
          { id = "discarded", name = "discarded", tone = "bad", under = "implement", end = true },
        ]
        transitions = [
          { from = "sketch", to = "brief" },
          { from = "brief", to = "devise", label = "/arc, planned" },
          { from = "devise", to = "review" },
          { from = "review", to = "implement", label = "stamp" },
          { from = "implement", to = "audit" },
          { from = "audit", to = "joined", label = "join", tone = "good" },
          { from = "brief", to = "implement", label = "/arc with a task list" },
          { from = "brief", to = "waiting", label = "waits on an entry", dashed = true },
          { from = "waiting", to = "brief", label = "that entry joins" },
          { from = "review", to = "stopped", label = "stops", dashed = true },
          { from = "stopped", to = "review", label = "resume" },
          { from = "implement", to = "discarded", label = "discard", tone = "bad", dashed = true },
        ]

        """
    }

    /// Whether the main line runs down: the second state stands below the first.
    func runsDown(_ parts: [Pen.Part]) throws -> Bool { try box(parts, 2).minY > box(parts, 1).maxY }

    func testTheLifecycleLaysOutDownItsBoxWithNothingNoted() throws {
        let (parts, notes) = try lay(lifecycle(orient: "vertical"), (900, 1600))
        XCTAssertEqual(notes, [])
        let e = try env()
        let bounds = CGRect(x: -450, y: -800, width: 900, height: 1600).insetBy(dx: -0.5, dy: -0.5)
        for p in parts { XCTAssertTrue(bounds.contains(extent(p, e)), "\(p.id) \(extent(p, e))") }

        // The main line stands in a column, in the order written, each state centered on it.
        let main = try (1...7).map { try box(parts, $0) }
        for i in 1..<7 {
            XCTAssertLessThan(main[i - 1].maxY, main[i].minY)
            XCTAssertEqual(main[i].midX, main[0].midX, accuracy: 1e-9)
        }
        // Each side state stands beside its own, to its right.
        for (side, own) in [(8, 2), (9, 4), (10, 5)] {
            let (s, o) = (try box(parts, side), try box(parts, own))
            XCTAssertGreaterThan(s.minX, main.map(\.maxX).max()!, "state \(side) stands right of the line")
            XCTAssertTrue(s.minY < o.maxY && o.minY < s.maxY, "state \(side) stands level with state \(own)")
        }
        // A step runs straight down into the next state.
        let step = try head(parts, "d/transition-1")
        XCTAssertEqual(step.direction, .down)
        XCTAssertEqual(step.tip.y, main[1].minY, accuracy: 1e-9)
        // The lane from brief to implement runs left of the line, coming in from the left.
        let lane = try route(parts, "d/transition-7")
        XCTAssertLessThan(lane.map(\.x).min()!, main.map(\.minX).min()!)
        XCTAssertEqual(try head(parts, "d/transition-7").direction, .right)
        // A drop runs right, into its side state; its rise comes back left.
        XCTAssertEqual(try head(parts, "d/transition-8").direction, .right)
        XCTAssertEqual(try head(parts, "d/transition-9").direction, .left)
        // The start is the first state, so its arrow comes in along the line, from above.
        let start = try head(parts, "d/start")
        XCTAssertEqual(start.direction, .down)
        XCTAssertEqual(start.tip.y, main[0].minY, accuracy: 1e-9)
    }

    func testTheLifecycleAcrossIsNotedPastItsBudget() throws {
        let (parts, notes) = try lay(lifecycle(orient: "horizontal"), (1800, 700))
        XCTAssertFalse(try runsDown(parts))
        XCTAssertEqual(try box(parts, 1).midY, try box(parts, 7).midY, accuracy: 1e-9)
        XCTAssertLessThan(try box(parts, 6).maxX, try box(parts, 7).minX)
        XCTAssertEqual(notes, ["`diagram[0]` has 7 states on the main line; it reads well with at most 5 across the frame, so split it into two figures"])
    }

    func testAMainLinePastSevenIsNotedDownTheFrame() throws {
        let names = (1...8).map { "s\($0)" }
        let text = """
        [[diagram]]
        form = "states"
        orient = "vertical"
        states = [\(names.map { "{ id = \"\($0)\", name = \"\($0)\" }" }.joined(separator: ", "))]
        transitions = [\(zip(names, names.dropFirst()).map { "{ from = \"\($0)\", to = \"\($1)\" }" }.joined(separator: ", "))]

        """
        let (parts, notes) = try lay(text, (600, 1800))
        XCTAssertTrue(try runsDown(parts))
        XCTAssertEqual(notes, ["`diagram[0]` has 8 states on the main line; it reads well with at most 7 down the frame, so split it into two figures"])
    }

    func testTwoSideStatesBesideOneAndFourLanesAreNotedAndDrawn() throws {
        let text = """
        [[diagram]]
        form = "states"
        orient = "horizontal"
        states = [
          { id = "a", name = "a" }, { id = "b", name = "b" }, { id = "c", name = "c" },
          { id = "d", name = "d" }, { id = "e", name = "e" },
          { id = "x", name = "x", under = "b" }, { id = "y", name = "y", under = "b" },
        ]
        transitions = [
          { from = "a", to = "c" }, { from = "a", to = "d" }, { from = "b", to = "e" }, { from = "e", to = "a" },
          { from = "b", to = "x" }, { from = "b", to = "y" },
        ]

        """
        let (parts, notes) = try lay(text, (1800, 900))
        XCTAssertEqual(notes, ["`diagram[0]` has 2 side states beside `b`; it reads well with at most 1",
                               "`diagram[0]` has 4 lanes over the main line; it reads well with at most 3, so reorder its states or split it into two figures"])
        // Drawn all the same: both side states and every lane.
        XCTAssertNoThrow(try box(parts, 7))
        XCTAssertNoThrow(try route(parts, "d/transition-4"))
    }

    func testWithNoOrientTheLargerMeasureChoosesTheDirection() throws {
        // A tall box reads larger down the frame, a wide one across it.
        XCTAssertTrue(try runsDown(lay(diffStore(orient: nil), (900, 1600)).parts))
        XCTAssertFalse(try runsDown(lay(diffStore(orient: nil), (1600, 500)).parts))
        XCTAssertTrue(try runsDown(lay(lifecycle(orient: nil), (900, 1600)).parts))
        // Each is the larger of the two: the chosen figure's name type is at least the other's.
        func nameSize(_ parts: [Pen.Part]) throws -> Double {
            guard case let .text(_, _, size, _, _, _) = try part(parts, "d/state-1/name").mark else { XCTFail(); return 0 }
            return size
        }
        let chosen = try nameSize(lay(diffStore(orient: nil), (900, 1600)).parts)
        let across = try nameSize(lay(diffStore(orient: "horizontal"), (900, 1600)).parts)
        XCTAssertGreaterThan(chosen, across)
    }

    func testAWrittenOrientIsNeverOverruled() throws {
        let across = diffStore(orient: "horizontal")
        XCTAssertFalse(try runsDown(lay(across, (900, 1600)).parts))
        let down = diffStore(orient: "vertical")
        XCTAssertTrue(try runsDown(lay(down, (1600, 500)).parts))
    }

    func testWhereBothReachTheCapTheFigureIsDrawnAcross() throws {
        // A cap of 10 is reached both ways in a box this large, so the tie is drawn across, even in a tall box.
        XCTAssertFalse(try runsDown(lay(diffStore(orient: nil), (4000, 8000), limits: 1...10).parts))
    }

    func testOnTheTallFrameTheLifecycleRunsDownWithOnlyItsTitleCut() throws {
        // At the tall frame's floor the figure stands down a box nearly the frame's width; only the title, wider than
        // the box, is cut to it.
        let (parts, notes) = try lay(lifecycle(orient: nil), (1000, 1700), limits: nil)
        XCTAssertTrue(try runsDown(parts))
        XCTAssertEqual(notes, ["`diagram[0]` is drawn at its least type, 23.8 px; cut to fit: "
                               + "Every arc runs sketch to join; a planned one is devised and reviewed first"])
        let e = try env()
        let bounds = CGRect(x: -500, y: -850, width: 1000, height: 1700).insetBy(dx: -0.5, dy: -0.5)
        for p in parts { XCTAssertTrue(bounds.contains(extent(p, e)), "\(p.id) \(extent(p, e))") }
    }
}
