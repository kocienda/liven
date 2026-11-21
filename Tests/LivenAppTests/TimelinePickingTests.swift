import LivenAppCore
import LivenKit
import XCTest

/// What a click on the timeline selects: the things, as the canvas selects them, and beside them an act or a beat.
final class TimelinePickingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    let text = """
    end = 4

    [beats]
    snap = 1
    land = 2.5

    [group.outer]
    at = [100, 100]

    [[shape]]
    kind = "rect"
    id = "back"
    at = [0, 0]
    size = [10, 10]
    move = { at = "snap", to = [20, 0] }

    [[shape]]
    kind = "pill"
    word = "go"
    in = "outer"
    at = [0, 0]
    size = [100, 40]
    move = [{ at = 1 }, { at = 2, to = [5, 5] }]
    blink = { at = 3 }

    [[shape]]
    kind = "text"
    text = "hi"
    in = "outer"
    at = [0, 0]
    size = [100, 20]
    """

    private func open(_ text: String) throws -> (rows: [TimelineRow], beats: [SceneSchedule.Beat], file: SceneFile) {
        let url = package.appendingPathComponent("Examples/timeline-picking-test.toml")
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        let file = try SceneFile(text: text)
        return (TimelineRows.make(scene.schedule, file: file), scene.schedule.beats, file)
    }

    private func row(_ rows: [TimelineRow], _ address: String) throws -> TimelineRow {
        try XCTUnwrap(rows.first { $0.caption == address })
    }

    func testARowsNameSelectsAsTheCanvasDoesAtTheLevelOfItsGroup() throws {
        let (rows, _, _) = try open(text)
        var selection = Selection()
        var part: TimelinePart? = .beat("snap")
        TimelinePicking.row(try row(rows, "shape[1]"), shift: false, selection: &selection, part: &part)
        XCTAssertEqual(selection, Selection([SceneFile.Address(stringLiteral: "shape[1]")], scope: SceneFile.Address(stringLiteral: "group.outer")))
        XCTAssertNil(part, "a click on a row's name drops the act or beat")
        // Shift adds within the level, and takes away what was selected.
        TimelinePicking.row(try row(rows, "shape[2]"), shift: true, selection: &selection, part: &part)
        XCTAssertEqual(selection.addresses.map(\.description), ["shape[1]", "shape[2]"])
        TimelinePicking.row(try row(rows, "shape[1]"), shift: true, selection: &selection, part: &part)
        XCTAssertEqual(selection.addresses.map(\.description), ["shape[2]"])
        // A thing at another level starts the selection again, there.
        TimelinePicking.row(try row(rows, "shape[0]"), shift: true, selection: &selection, part: &part)
        XCTAssertEqual(selection, Selection([SceneFile.Address(stringLiteral: "shape[0]")], scope: nil))
        TimelinePicking.row(try row(rows, "group.outer"), shift: true, selection: &selection, part: &part)
        XCTAssertEqual(selection.addresses.map(\.description), ["shape[0]", "group.outer"])
    }

    func testABarSelectsItsThingAndThatActWhichOpensItsRowInTheActsPane() throws {
        let (rows, _, file) = try open(text)
        let pill = try row(rows, "shape[1]")
        var selection = Selection([SceneFile.Address(stringLiteral: "shape[0]")])
        var part: TimelinePart?
        TimelinePicking.bar(pill.bars[1], on: pill, selection: &selection, part: &part)
        XCTAssertEqual(selection, Selection([pill.address], scope: SceneFile.Address(stringLiteral: "group.outer")))
        XCTAssertEqual(part, .act(thing: pill.address, act: "move", entry: 1))
        XCTAssertTrue(part!.names(pill.bars[1], on: pill))
        XCTAssertFalse(part!.names(pill.bars[0], on: pill))
        XCTAssertEqual(part?.actsRow(in: file)?.id, "move#1")
        // A gate is an act too; a move written as one table is its row with no entry.
        TimelinePicking.bar(pill.gates[0], on: pill, selection: &selection, part: &part)
        XCTAssertEqual(part?.actsRow(in: file)?.id, "blink")
        let back = try row(rows, "shape[0]")
        TimelinePicking.bar(back.bars[0], on: back, selection: &selection, part: &part)
        XCTAssertEqual(part, .act(thing: back.address, act: "move", entry: nil))
        XCTAssertEqual(part?.actsRow(in: file)?.id, "move")
        XCTAssertEqual(selection, Selection([back.address]))
    }

    func testABeatLeavesTheThingsAndEmptyRowsClearEverything() throws {
        var selection = Selection([SceneFile.Address(stringLiteral: "shape[0]")])
        var part: TimelinePart?
        TimelinePicking.beat("land", part: &part)
        XCTAssertEqual(part, .beat("land"))
        XCTAssertEqual(selection.addresses.map(\.description), ["shape[0]"])
        TimelinePicking.empty(selection: &selection, part: &part)
        XCTAssertTrue(selection.isEmpty)
        XCTAssertNil(part)
    }

    func testThePartOutlivesAReloadOnlyWhileItIsThere() throws {
        let (rows, beats, _) = try open(text)
        let pill = SceneFile.Address(stringLiteral: "shape[1]")
        let move = TimelinePart.act(thing: pill, act: "move", entry: 1)
        XCTAssertEqual(move.resolved(rows: rows, beats: beats, selection: Selection([pill])), move)
        // Another thing selected, or the act gone from the file, drops it.
        XCTAssertNil(move.resolved(rows: rows, beats: beats, selection: Selection([SceneFile.Address(stringLiteral: "shape[0]")])))
        let fewer = try open(text.replacingOccurrences(of: "move = [{ at = 1 }, { at = 2, to = [5, 5] }]", with: "move = [{ at = 1 }]"))
        XCTAssertNil(move.resolved(rows: fewer.rows, beats: fewer.beats, selection: Selection([pill])))
        // A beat stands while the table has it.
        XCTAssertEqual(TimelinePart.beat("land").resolved(rows: rows, beats: beats, selection: Selection()), .beat("land"))
        let renamed = try open(text.replacingOccurrences(of: "land = 2.5", with: "drop = 2.5"))
        XCTAssertNil(TimelinePart.beat("land").resolved(rows: renamed.rows, beats: renamed.beats, selection: Selection()))
    }
}
