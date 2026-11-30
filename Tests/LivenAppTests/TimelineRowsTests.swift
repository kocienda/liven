@testable import LivenAppCore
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

    /// Groups, a group in a group, a group with nothing in it, a cast member's use, and the shapes around them.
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
    cast-member = "phone"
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
        // A group with something in it opens; an empty one and a cast member's use do not.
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

    func testAccentsAreMovingBarsNumberedByTheirEntry() throws {
        let text = "size = [400, 400]\nend = 3\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\naccent = [{ at = 1, scale = 1.2 }, { at = 2, by = [10, 0] }]\n"
        let row = try XCTUnwrap(try rows(text).first)
        XCTAssertEqual(row.bars.map(\.label), ["accent 1", "accent 2"])
        XCTAssertEqual(row.bars.map(\.kind), [.moving, .moving])
        XCTAssertEqual(row.bars.map(\.entry), [0, 1])
        let lone = try XCTUnwrap(try rows(text.replacingOccurrences(of: ", { at = 2, by = [10, 0] }", with: "")).first)
        XCTAssertEqual(lone.bars.map(\.label), ["accent"])
    }

    func testANamedMovesBarIsLabeledWithTheMoveAndStandsForItsUse() throws {
        let text = "size = [400, 400]\nend = 3\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"pop\"\naccent = [\"shake\", { at = 2, tilt = 5 }, { move = \"shake\", at = 2.5 }]\n"
        let row = try XCTUnwrap(try rows(text).first)
        XCTAssertEqual(row.bars.map(\.label), ["pop", "shake 1", "accent 2", "shake 3"])
        XCTAssertEqual(row.bars.map(\.act), ["appear", "accent", "accent", "accent"])
        XCTAssertEqual(row.bars.map { TimelinePart.of($0, on: row) }, [
            .act(thing: "shape[0]", act: "enter", entry: nil), .act(thing: "shape[0]", act: "accent", entry: 0),
            .act(thing: "shape[0]", act: "accent", entry: 1), .act(thing: "shape[0]", act: "accent", entry: 2)])
        XCTAssertNil(row.bars[0].template)
        // A use the shape's template writes is the template's, and its bar is hatched and does not drag.
        let given = "size = [400, 400]\nend = 3\n\n[template.card]\nenter = \"pop\"\n\n[[shape]]\nkind = \"rect\"\nlike = \"card\"\nat = [200, 200]\nsize = [100, 60]\n"
        let from = try XCTUnwrap(try rows(given).first)
        XCTAssertEqual(from.bars.map(\.label), ["pop"])
        XCTAssertEqual(from.bars.first?.template, "card")
    }

    func testAClosedGroupHidesWhatIsInItAtAnyDepth() throws {
        let rows = try rows(nested)
        XCTAssertEqual(TimelineRows.visible(rows, closed: ["group.outer"]).map(\.caption), ["shape[0]", "group.outer", "shape[3]", "group.empty"])
        XCTAssertEqual(TimelineRows.visible(rows, closed: ["group.inner"]).map(\.caption), ["shape[0]", "group.outer", "group.inner", "shape[2]", "shape[3]", "group.empty"])
        XCTAssertEqual(TimelineRows.visible(rows, closed: []).count, rows.count)
    }

    func testEachActsKeyframesAreItsPosesTimes() throws {
        let rows = try rows("""
        end = 6

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [10, 10]
        fly = { land = 1, from = [100, 0], flight = 0.5 }
        move = [{ at = 2, dur = 0.5, to = [5, 5] }, { at = 3, dur = 0.25, to = [9, 9] }]
        exit = { at = 4, dur = 0.5 }

        [[shape]]
        kind = "text"
        text = "hello"
        at = [0, 0]
        size = [100, 20]
        appear = { at = 1, dur = 0.5 }
        type = { at = 1, dur = 0.5 }

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [10, 10]
        blink = { at = 1, off = 0.25, on = 0.5, count = 2 }

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [10, 10]
        blink = { at = 1, off = 0.25, on = 0.5, count = 2, stay = false }
        """)
        func dots(_ bar: TimelineBar) -> [String] {
            bar.dots.map { dot in
                switch dot.pose {
                case .start: return "start \(dot.time)"
                case .end: return "end \(dot.time)"
                case .change(let n): return "\(n) \(dot.time)"
                }
            }
        }
        // A fly from take-off to `land`; each step of a move and an exit from start to end.
        XCTAssertEqual(rows[0].bars.map(dots), [["start 0.5", "end 1.0"], ["start 2.0", "end 2.5"], ["start 3.0", "end 3.25"], ["start 4.0", "end 4.5"]])
        // An appear over 1.2 of its `dur`, and a type from `at` to its last character: four gaps of five, 0.4 of 0.5.
        XCTAssertEqual(rows[1].bars.map(dots), [["start 1.0", "end 1.6"]])
        XCTAssertEqual(rows[1].gates.map(dots), [["start 1.0", "end 1.4"]])
        // A blink at each change of dark and lit; one that never relights has no last change.
        XCTAssertEqual(rows[2].gates.map(dots), [["0 1.0", "1 1.25", "2 1.75", "3 2.0"]])
        XCTAssertEqual(rows[3].gates.map(dots), [["0 1.0", "1 1.25", "2 1.75"]])
    }

    func testADotThatWouldCrowdItsNeighborIsNotShown() {
        let blink = TimelineBar(act: "blink", move: nil, entry: nil, label: "blink", kind: .gating, start: 1, end: 2, dark: [
            SceneSchedule.Span(start: 1, end: 1.25), SceneSchedule.Span(start: 1.75, end: 2),
        ])
        func times(_ pps: Double) -> [Double] { TimelineDot.shown(blink, pointsPerSecond: pps, gap: 10).map(\.time) }
        // Wide, every change; at 30 points a second the quarter-second darks crowd, and each keeps its later end.
        XCTAssertEqual(times(100), [1, 1.25, 1.75, 2])
        XCTAssertEqual(times(30), [1.25, 2])
        // A bar shorter than the gap shows none, so it is dragged by its body alone.
        XCTAssertEqual(times(8), [])
        let move = TimelineBar(act: "move", move: 0, entry: nil, label: "move", kind: .moving, start: 1, end: 1.1, dark: [])
        XCTAssertEqual(TimelineDot.shown(move, pointsPerSecond: 200, gap: 10).map(\.pose), [.start, .end])
        XCTAssertEqual(TimelineDot.shown(move, pointsPerSecond: 50, gap: 10).map(\.pose), [])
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

    // MARK: A breakdown's shots

    /// A shot is a row in no group, in the shots' order, whether it holds things, is a camera shot or is still empty.
    func testABreakdownsRowsAreItsShotsInOrder() throws {
        let url = package.appendingPathComponent("Examples/breakdown.liven")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let breakdown = try XCTUnwrap(scene.breakdown)
        let file = try SceneFile(contentsOf: url)
        let rows = TimelineRows.make(scene.schedule, file: file, breakdown: breakdown)
        let top = rows.filter { $0.depth == 0 }
        XCTAssertEqual(top.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(top.map(\.address.description), ["shot.open", "shot.hello", "shot.numbers", "shot.quiet", "shot.back", "shot.close"])
        XCTAssertEqual(top.map { $0.shot?.number }, [1, 2, 3, 4, 5, 6])
        XCTAssertEqual(top.map { $0.shot?.kind }, [.scene, .camera, .split, .overlay, .camera, .scene])
        XCTAssertEqual(top.map(\.shown), ["1 open", "2 hello", "3 numbers", "4 quiet", "5 back", "6 close"])
        XCTAssertEqual(top.map(\.caption), ["scene", "camera", "split", "overlay", "camera", "scene"])
        // Each stands for its shot's whole stretch.
        XCTAssertEqual(top.map(\.arrives), breakdown.shots.map(\.start))
        XCTAssertEqual(top.map(\.leaves), breakdown.shots.map(\.end))
        // A camera shot's row is made from the shot alone: nothing on its lane and nothing under it.
        for row in top where row.shot?.kind == .camera {
            XCTAssertFalse(row.opens, row.name)
            XCTAssertTrue(row.bars.isEmpty && row.gates.isEmpty, row.name)
            XCTAssertNil(row.clock, row.name)
        }
        // A shot that holds things opens, and its clock, which the file does not write, has no handle to drag.
        for row in top where row.shot?.kind != .camera {
            XCTAssertTrue(row.opens, row.name)
            XCTAssertEqual(row.clock?.hasHandle, false, row.name)
        }
        // A shot's things stand under it in the order its own list writes them, a group where its first shape is.
        XCTAssertEqual(rows.map(\.address.description), [
            "shot.open", "shot.open.shape[0]", "shot.open.shape[1]",
            "shot.hello",
            "shot.numbers", "shot.numbers.group.column", "shot.numbers.shape[0]", "shot.numbers.shape[1]", "shot.numbers.shape[2]",
            "shot.quiet", "shot.quiet.shape[0]",
            "shot.back",
            "shot.close", "shot.close.shape[0]",
        ])
        XCTAssertEqual(rows.map(\.depth), [0, 1, 1, 0, 0, 1, 2, 2, 2, 0, 1, 0, 0, 1])
        XCTAssertTrue(rows.filter { $0.depth > 0 }.allSatisfy { $0.shot == nil })
        // A shot's row does not drag among the rows: the shots' order is the list's.
        XCTAssertNil(TimelineReordering.place(of: top[2], at: 0, in: rows))
    }

    func testEveryShotsRowStartsClosedButTheChosenShots() throws {
        let url = package.appendingPathComponent("Examples/breakdown.liven")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let rows = TimelineRows.make(scene.schedule, file: try SceneFile(contentsOf: url), breakdown: scene.breakdown)
        let all: Set<SceneFile.Address> = ["shot.open", "shot.hello", "shot.numbers", "shot.quiet", "shot.back", "shot.close"]
        XCTAssertEqual(TimelineRows.foldedAtFirst(rows), all)
        XCTAssertEqual(TimelineRows.foldedAtFirst(rows, chosen: "numbers"), all.subtracting(["shot.numbers"]))
        // Closed, the Score is one row a shot; with a shot chosen, its things show under it and no other's.
        XCTAssertEqual(TimelineRows.visible(rows, closed: TimelineRows.foldedAtFirst(rows)).count, 6)
        XCTAssertEqual(TimelineRows.visible(rows, closed: TimelineRows.foldedAtFirst(rows, chosen: "numbers")).count, 10)
    }

    /// With no breakdown the rows are what they were, and so are the rows that start closed.
    func testWithNoBreakdownTheRowsAreUnchanged() throws {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        XCTAssertNil(scene.breakdown)
        let file = try SceneFile(contentsOf: url)
        let rows = TimelineRows.make(scene.schedule, file: file)
        XCTAssertEqual(TimelineRows.make(scene.schedule, file: file, breakdown: nil), rows)
        XCTAssertTrue(rows.allSatisfy { $0.shot == nil })
        XCTAssertEqual(TimelineRows.foldedAtFirst(rows, chosen: "numbers"), TimelineRows.foldedAtFirst(rows))
        XCTAssertEqual(rows.map(\.shown), rows.map(\.name))
    }

    /// A thing worked out in each frame says which keys after its name, and each copy of it says the same.
    func testARowCarriesItsFrameKeys() throws {
        let rows = try rows("end = 2\n\n[[shape]]\nkind = \"disc\"\nid = \"spark\"\nsize = 10\neach = 2\nat = \"= [100 + 100 * i, 100]\"\nframe = { tilt = \"= t * 90\", at = \"= pose + [t, 0]\" }\n\n[[shape]]\nkind = \"disc\"\nsize = 10\nat = [0, 0]\n")
        XCTAssertEqual(rows.map(\.framed), [["at", "tilt"], ["at", "tilt"], ["at", "tilt"], []])
        XCTAssertEqual(rows.map(\.copy), [nil, 0, 1, nil])
    }
}
