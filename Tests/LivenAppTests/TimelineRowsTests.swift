import LivenAppCore
import LivenKit
import XCTest

/// The timeline's rows: their order, their names, and the bars on their lanes.
final class TimelineRowsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func rows(_ text: String) throws -> [TimelineRow] {
        let url = package.appendingPathComponent("Examples/timeline-rows-test.toml")
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        return TimelineRows.make(scene.schedule, file: try SceneFile(text: text))
    }

    /// Groups, a group in a group, a group with nothing in it, a prop's use, and the shapes around them.
    let nested = """
    end = 4

    [group.outer]
    at = [100, 100]

    [group.inner]
    in = "outer"
    at = [0, 0]
    appear = { at = 1 }

    [group.empty]
    at = [0, 0]

    [template.label]
    kind = "text"
    text = "from the template"

    [[shape]]
    kind = "rect"
    id = "back"
    at = [0, 0]
    size = [10, 10]

    [[shape]]
    kind = "text"
    text = "hi"
    in = "inner"
    at = [0, 0]
    size = [100, 20]
    type = { at = 1 }

    [[shape]]
    kind = "pill"
    word = "go"
    in = "outer"
    at = [0, 0]
    size = [100, 40]
    move = [{ at = 1 }, { at = 2, to = [5, 5] }]
    blink = { at = 3 }

    [[shape]]
    prop = "phone"
    at = [500, 500]
    fly = { land = 0.5, from = [1000, 0] }

    [[shape]]
    like = "label"
    in = "inner"
    at = [0, 0]
    size = [100, 20]
    """

    func testRowsStandInTheFilesOrderWithGroupsHoldingTheirChildren() throws {
        let rows = try rows(nested)
        XCTAssertEqual(rows.map(\.caption), ["shape[0]", "group.outer", "group.inner", "shape[1]", "shape[4]", "shape[2]", "shape[3]", "group.empty"])
        XCTAssertEqual(rows.map(\.depth), [0, 0, 1, 2, 2, 1, 0, 0])
        XCTAssertEqual(rows.map(\.parent?.description), [nil, nil, "group.outer", "group.inner", "group.inner", "group.outer", nil, nil])
        // A group with something in it opens; an empty one and a prop's use do not.
        XCTAssertEqual(rows.map(\.opens), [false, true, true, false, false, false, false, false])
    }

    func testARowIsNamedByItsIdElseItsKindAndWords() throws {
        let rows = try rows(nested)
        XCTAssertEqual(rows.map(\.name), ["back", "outer", "inner", "text \u{201C}hi\u{201D}", "text \u{201C}from the template\u{201D}", "pill \u{201C}go\u{201D}", "phone", "empty"])
        // A `.json` scene has no file to read words from: a shape is its kind.
        let url = package.appendingPathComponent("Examples/timeline-rows-test.toml")
        let scene = try XCTUnwrap(try loadDrawing(text: nested, at: url) as? Scene)
        XCTAssertEqual(TimelineRows.make(scene.schedule, file: nil).map(\.name)[3], "text")
    }

    func testTheLanesHoldTheActsAndTheStripTheGates() throws {
        let rows = try rows(nested)
        let pill = rows[5]
        XCTAssertEqual(pill.bars.map(\.label), ["move 1", "move 2"])
        XCTAssertEqual(pill.bars.map(\.kind), [.moving, .moving])
        XCTAssertEqual(pill.bars.map(\.move), [0, 1])
        XCTAssertEqual(pill.gates.map(\.act), ["blink"])
        XCTAssertEqual(pill.gates[0].dark.count, 3)
        XCTAssertEqual(pill.arrives, 0)
        XCTAssertEqual(pill.leaves, .infinity)
        // A child arrives with its group.
        let typed = rows[3]
        XCTAssertEqual(typed.gates.map(\.act), ["type"])
        XCTAssertEqual(typed.arrives, 1 + 0.3 * 0.3, accuracy: 1e-9)
        let phone = rows[6]
        XCTAssertEqual(phone.bars.map(\.label), ["fly"])
        XCTAssertEqual(phone.bars[0].kind, .arriving)
    }

    func testAClosedGroupHidesWhatIsInItAtAnyDepth() throws {
        let rows = try rows(nested)
        XCTAssertEqual(TimelineRows.visible(rows, closed: ["group.outer"]).map(\.caption), ["shape[0]", "group.outer", "shape[3]", "group.empty"])
        XCTAssertEqual(TimelineRows.visible(rows, closed: ["group.inner"]).map(\.caption), ["shape[0]", "group.outer", "group.inner", "shape[2]", "shape[3]", "group.empty"])
        XCTAssertEqual(TimelineRows.visible(rows, closed: []).count, rows.count)
    }

    func testChirpsRowsReadAsItsFile() throws {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let rows = TimelineRows.make(scene.schedule, file: try SceneFile(contentsOf: url))
        XCTAssertEqual(rows.map(\.caption), ["group.cable"] + (0...5).map { "shape[\($0)]" } + ["shape[6]", "group.terminal"] + (7...12).map { "shape[\($0)]" } + ["shape[13]"])
        XCTAssertEqual(rows[7].name, "mac")
        XCTAssertEqual(rows[11].name, "text \u{201C}$ telnet iphone\u{201D}")
        XCTAssertEqual(rows.last?.name, "phone")
    }
}
