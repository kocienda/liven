import LivenAppCore
import LivenKit
import XCTest

/// The timeline's graph lanes: which rows have them and which keys, each line scaled to its own range with its least
/// and greatest, the reading under the pointer, and where rows and lanes stand when stacked.
final class TimelineGraphsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func rows(_ drawing: Drawing) throws -> [TimelineRow] {
        let scene = try XCTUnwrap(drawing as? Scene)
        return TimelineRows.make(scene.schedule, file: nil)
    }

    /// A ball of the bounce graphs its formula's opacity, then its place and velocity, each a point's two lines;
    /// the floor and the paddle, moved by their acts, have none.
    func testASimulatedRowsLanes() throws {
        let bounce = try loadDrawing(scene: package.appendingPathComponent("Examples/bounce.liven"))
        let all = try rows(bounce)
        let ball = try XCTUnwrap(all.first { $0.address == "shape[2]" && $0.copy == 0 })
        XCTAssertEqual(TimelineGraphs.keys(of: ball, in: bounce), ["opacity", "place", "velocity"])
        let graphs = TimelineGraphs.graphs(of: ball, in: bounce)
        XCTAssertEqual(graphs.map(\.label), ["Opacity", "Place", "Velocity"])
        XCTAssertEqual(graphs.map { $0.lines.map(\.name) }, [[""], ["x", "y"], ["x", "y"]])
        let run = try XCTUnwrap(bounce.run(of: .address("shape[2]", copy: 0), key: "place"))
        XCTAssertEqual(graphs[1].values, run.values, "the run, not worked out again")
        // Its height falls and rises: the greatest y is where it is lowest on the screen.
        let y = graphs[1].lines[1]
        let ys = run.values.compactMap { v -> Double? in if case .point(_, let y)? = v { return y } else { return nil } }
        XCTAssertEqual(y.least?.value, ys.min())
        XCTAssertEqual(y.greatest?.value, ys.max())
        XCTAssertEqual(y.values[y.greatest!.frame], ys.max())
        XCTAssertEqual(graphs[1].lines[0].least?.value, run.values.compactMap { v -> Double? in if case .point(let x, _)? = v { return x } else { return nil } }.min(), "the x line's own range")
        for name in ["shape[0]", "shape[1]"] {
            let row = try XCTUnwrap(all.first { $0.address.description == name })
            XCTAssertEqual(TimelineGraphs.keys(of: row, in: bounce), [], name)
            XCTAssertEqual(TimelineGraphs.graphs(of: row, in: bounce), [], name)
        }
        XCTAssertEqual(TimelineGraphs.graphs(of: ball, in: nil), [])
    }

    /// Each numeric new key opens a lane, `scale` and `skew` two lines each, a scale given as one number among them;
    /// a color and a text open none.
    func testTheNewKeysLanes() throws {
        let text = "size = [1000, 1000]\nfps = 10\nend = 2\n\n[[shape]]\nkind = \"rect\"\nat = [100, 100]\nsize = 40\nframe = { scale = \"= 1 + t\", skew = \"= [t * 10, 0]\", color = '= \"red\"', draw = \"= t / 2\" }\n\n[[shape]]\nkind = \"text\"\ntext = \"0\"\nat = [300, 300]\nsize = 40\nframe = { text = \"= floor(t)\" }\n"
        let drawing = try loadDrawing(text: text, at: URL(fileURLWithPath: "/tmp/graphs.liven"))
        let all = try rows(drawing)
        let rect = try XCTUnwrap(all.first { $0.address == "shape[0]" })
        XCTAssertEqual(TimelineGraphs.keys(of: rect, in: drawing), ["scale", "skew", "draw"])
        let graphs = TimelineGraphs.graphs(of: rect, in: drawing)
        XCTAssertEqual(graphs.map(\.label), ["Scale", "Skew", "Drawn"])
        XCTAssertEqual(graphs.map { $0.lines.map(\.name) }, [["x", "y"], ["x", "y"], [""]])
        XCTAssertEqual(graphs[0].lines[1].values[10], 2, "one number is both its x and its y")
        XCTAssertEqual(graphs[2].lines[0].greatest?.value, 1)
        let word = try XCTUnwrap(all.first { $0.address == "shape[1]" })
        XCTAssertEqual(TimelineGraphs.keys(of: word, in: drawing), [])
    }

    /// A line stands at its greatest at the lane's top and its least at its foot, inside the pad; one that never
    /// changes stands at the middle.
    func testALineIsScaledToItsOwnRange() throws {
        let run = ValueRun(key: "tilt", fps: 10, values: [.number(-5), .number(0), nil, .number(15), .number(15)])
        let graph = TimelineGraph(key: "tilt", run: run)
        XCTAssertEqual(graph.label, "Angle")
        let line = try XCTUnwrap(graph.lines.first)
        XCTAssertEqual(line.least?.frame, 0)
        XCTAssertEqual(line.greatest?.frame, 3, "the first of a tie")
        XCTAssertEqual(TimelineGraphs.y(15, of: line), TimelineGraphs.pad)
        XCTAssertEqual(TimelineGraphs.y(-5, of: line), TimelineGraphs.height - TimelineGraphs.pad)
        XCTAssertEqual(TimelineGraphs.y(5, of: line), TimelineGraphs.height / 2)
        let still = TimelineGraph(key: "opacity", run: ValueRun(key: "opacity", fps: 10, values: [.number(1), .number(1)]))
        XCTAssertEqual(TimelineGraphs.y(1, of: still.lines[0]), TimelineGraphs.height / 2)
        let none = TimelineGraph(key: "opacity", run: ValueRun(key: "opacity", fps: 10, values: [nil, nil]))
        XCTAssertNil(none.lines[0].least)
    }

    /// The pointer reads the frame at or before its time and the value there, as `liven trace` writes it.
    func testThePointerReadsTheValueAtItsTime() {
        let run = ValueRun(key: "at", fps: 10, values: [nil, .point(1.234, 5), .point(2, 6)])
        let graph = TimelineGraph(key: "at", run: run)
        XCTAssertEqual(graph.lines.map(\.name), ["x", "y"])
        XCTAssertEqual(graph.reading(at: 0.05), "0.00 s  Position —")
        XCTAssertEqual(graph.reading(at: 0.19), "0.10 s  Position [1.23, 5]")
        XCTAssertEqual(graph.reading(at: 9), "0.20 s  Position [2, 6]", "held to the run")
        XCTAssertEqual(TimelineGraph(key: "velocity", run: run).label, "Velocity")
        XCTAssertEqual(TimelineGraph(key: "ticks", run: run).label, "ticks")
    }

    /// Rows stack at the row height, and a row's open lanes stand under it and push the rows after it down; a press
    /// on a lane is the lane's, the gap a dragged row would drop in is under a row's lanes, and with no lane open the
    /// stack is the rows alone, as before.
    func testRowsAndLanesStack() {
        let r = TimelineHeights.row, g = TimelineGraphs.height
        let plain = TimelineStack(count: 3)
        XCTAssertEqual(plain.height, 3 * r)
        XCTAssertEqual((0...3).map(plain.top(of:)), [0, r, 2 * r, 3 * r])
        XCTAssertEqual(plain.hit(at: r + 1), .row(1))
        XCTAssertEqual(plain.gap(at: 1.4 * r), 1)
        XCTAssertEqual(plain.gap(at: 1.6 * r), 2)
        XCTAssertNil(plain.hit(at: -1))
        XCTAssertNil(plain.hit(at: 3 * r))

        let open = TimelineStack(count: 3) { $0 == 0 ? 2 : 0 }
        XCTAssertEqual(open.height, 3 * r + 2 * g)
        XCTAssertEqual(open.top(of: 1), r + 2 * g)
        XCTAssertEqual(open.top(of: 0, lane: 1), r + g)
        XCTAssertEqual(open.hit(at: r - 1), .row(0))
        XCTAssertEqual(open.hit(at: r + 1), .lane(row: 0, lane: 0))
        XCTAssertEqual(open.hit(at: r + g + 1), .lane(row: 0, lane: 1))
        XCTAssertEqual(open.hit(at: r + 2 * g + 1), .row(1))
        XCTAssertEqual(open.row(at: r + g + 1), 0)
        XCTAssertEqual(open.gap(at: r + 2), 0, "nearer the first row's top than the foot of its lanes")
        XCTAssertEqual(open.gap(at: r + 2 * g - 2), 1, "under its lanes")
    }

    /// A row's lanes are opened by its key: a copy's row is its own.
    func testAnOpenRowIsKeyedByItsCopy() throws {
        let bounce = try loadDrawing(scene: package.appendingPathComponent("Examples/bounce.liven"))
        let all = try rows(bounce)
        let written = try XCTUnwrap(all.first { $0.address == "shape[2]" && $0.copy == nil })
        let second = try XCTUnwrap(all.first { $0.address == "shape[2]" && $0.copy == 1 })
        let stack = TimelineStack(rows: [written, second], open: [TimelineGraphs.Key(second)]) { TimelineGraphs.graphs(of: $0, in: bounce).count }
        XCTAssertEqual(stack.lanes, [0, 3])
        XCTAssertNotEqual(TimelineGraphs.graphs(of: second, in: bounce)[1].values, TimelineGraphs.graphs(of: written, in: bounce)[1].values, "ball-2 is not ball-1")
    }
}
