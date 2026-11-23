import LivenAppCore
import LivenKit
import XCTest

/// A simulated thing in the editor: a drag on the canvas moves where it starts, its simulation is a bar on the
/// timeline whose start writes `physics.from`, and a rename carries the names its physics reads.
final class PhysicsEditingTests: XCTestCase {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("physics-editing.liven")

    /// A disc at rest at [540, 200] that falls from `from`, with `more` added to its table.
    func ball(from: String = "0.5", more: String = "") -> String {
        """
        size = [1000, 1000]
        fps = 30
        end = 3

        [beats]
        drop = 0.5

        [physics]
        gravity = [0, 400]

        [[shape]]
        kind = "disc"
        id = "ball"
        color = "red"
        at = [540, 200]
        size = 40
        physics = { from = \(from) }
        \(more)
        """
    }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
    }

    func applied(_ result: Result<Edit, Placing.Refusal>, to text: String) throws -> SceneFile {
        var file = try SceneFile(text: text)
        try result.get().make(&file)
        return file
    }

    let shape: SceneFile.Address = "shape[0]"

    func testADragMovesWhereItStarts() throws {
        let text = ball()
        let layout = try scene(text).layout(at: 2)
        let item = try XCTUnwrap(layout.items.first { $0.address == shape })
        XCTAssertGreaterThan(try XCTUnwrap(item.outline).y, 300, "at 2 s it has fallen")
        let file = try applied(Placing.edit(.move(dx: 10, dy: 0), of: [shape], in: layout, file: try SceneFile(text: text)), to: text)
        XCTAssertEqual(file.value(at: "shape[0].at") as? [Int], [550, 200], "the drag moves where it starts, not where it is")
    }

    func testADragOfAThingInMotionAtFromIsRefused() throws {
        // A move under way when the simulation takes it: what held its place then is still moving.
        let text = ball(more: "move = { at = 0.2, dur = 0.6, to = [600, 200] }")
        let layout = try scene(text).layout(at: 2)
        guard case .failure = Placing.edit(.move(dx: 10, dy: 0), of: [shape], in: layout, file: try SceneFile(text: text)) else {
            return XCTFail("dragged a thing its acts were moving at its handover")
        }
    }

    func testAResizeAfterFromWritesTheSizeHeldNow() throws {
        // Its size is its acts' still: a move of its size ending at 1 s holds it at 2 s.
        let text = ball(more: "move = { at = 0.6, dur = 0.4, size = [80] }")
        let layout = try scene(text).layout(at: 2)
        let outline = try XCTUnwrap(layout.items.first { $0.address == shape }?.outline)
        XCTAssertEqual(outline.w, 80, accuracy: 0.5)
        var bigger = outline
        bigger.w = 100; bigger.h = 100
        let file = try applied(Placing.edit(.size(bigger), of: [shape], in: layout, file: try SceneFile(text: text)), to: text)
        XCTAssertEqual(file.value(at: "shape[0].move.size") as? [Int], [100], "the move that holds its size now is written")
        XCTAssertEqual(file.value(at: "shape[0].size") as? Int, 40, "not the written size")
    }

    func testTheBar() throws {
        let text = ball()
        let rows = TimelineRows.make(try scene(text).schedule, file: try SceneFile(text: text))
        let row = try XCTUnwrap(rows.first { $0.address == shape })
        let bar = try XCTUnwrap(row.bars.first { $0.kind == .simulating })
        XCTAssertEqual(bar.label, "physics")
        XCTAssertEqual(bar.start, 0.5, accuracy: 1e-9)
        XCTAssertEqual(bar.end, 3, accuracy: 1e-9, "it runs to the scene's end")
        let part = TimelinePart.of(bar, on: row)
        XCTAssertEqual(part, .simulation(thing: shape))

        let moved = try applied(TimelineDragging.move(part, bar: bar, by: 0.25, in: try SceneFile(text: text)), to: text)
        XCTAssertEqual(moved.value(at: "shape[0].physics.from") as? Double, 0.75)
        let started = try applied(TimelineDragging.drag(part, bar: bar, dot: TimelineDot(.start, at: bar.start), to: 0.75, in: try SceneFile(text: text)), to: text)
        XCTAssertEqual(started.value(at: "shape[0].physics.from") as? Double, 0.75, "its start drags as its body does")
        let early = try applied(TimelineDragging.move(part, bar: bar, by: -2, in: try SceneFile(text: text)), to: text)
        XCTAssertEqual((early.value(at: "shape[0].physics.from") as? NSNumber)?.doubleValue, 0, "kept from going below 0")

        let beat = ball(from: "\"drop\"")
        let onBeat = try applied(TimelineDragging.move(part, bar: bar, by: 0.25, in: try SceneFile(text: beat)), to: beat)
        XCTAssertEqual(onBeat.value(at: "shape[0].physics.from") as? String, "drop+0.25", "a beat keeps its beat")
        let beforeTheBeat = try applied(TimelineDragging.move(part, bar: bar, by: -2, in: try SceneFile(text: beat)), to: beat)
        XCTAssertEqual(beforeTheBeat.value(at: "shape[0].physics.from") as? String, "drop-0.5", "a beat's start is kept from going below 0")
        let draggedEarly = try applied(TimelineDragging.drag(part, bar: bar, dot: TimelineDot(.start, at: bar.start), to: -1, in: try SceneFile(text: beat)), to: beat)
        XCTAssertEqual(draggedEarly.value(at: "shape[0].physics.from") as? String, "drop-0.5", "and so is its start dot's")

        guard case .failure(let end) = TimelineDragging.drag(part, bar: bar, dot: TimelineDot(.end, at: bar.end), to: 2, in: try SceneFile(text: text)) else {
            return XCTFail("dragged a simulation's end")
        }
        XCTAssertEqual(end.message, "A simulation runs to its thing's end")
        guard case .failure(let removal) = TimelineParts.remove(part, in: try SceneFile(text: text)) else { return XCTFail("removed physics") }
        XCTAssertEqual(removal.message, "Remove `physics` in the text")
    }

    func testARenameCarriesPhysicsNames() throws {
        let text = """
        size = [1000, 1000]
        fps = 30
        end = 3

        [[shape]]
        kind = "disc"
        id = "anchor"
        color = "blue"
        at = [500, 100]
        size = 20

        [[shape]]
        kind = "disc"
        id = "bob"
        color = "red"
        at = [500, 300]
        size = 40
        physics = { from = 0, spring = { to = "anchor", stiffness = 20 }, step = { velocity = "= velocity + (at('anchor') - place) * dt" } }
        """
        _ = try scene(text)
        var file = try SceneFile(text: text)
        try Renaming.rename("shape[0]", to: "post", in: file).make(&file)
        XCTAssertEqual(file.value(at: "shape[1].physics.spring.to") as? String, "post")
        XCTAssertEqual(file.value(at: "shape[1].physics.step.velocity") as? String, "= velocity + (at('post') - place) * dt")
        _ = try scene(file.text)
    }
}
