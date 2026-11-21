import LivenKit
import XCTest
@testable import LivenAppCore

/// What a drag on a bar writes, against the text of real scenes: the time key moved in the terms it is written in,
/// and the key that sets an act's length.
final class TimelineDraggingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func text(_ path: String) throws -> String {
        try String(contentsOf: package.appendingPathComponent(path), encoding: .utf8)
    }

    private func bar(_ act: String, _ start: Double, _ end: Double) -> TimelineBar {
        TimelineBar(act: act, move: act == "move" ? 0 : nil, entry: nil, label: act, kind: TimelineRows.kind(of: act), start: start, end: end, dark: [])
    }

    private func part(_ thing: String, _ act: String) -> TimelinePart {
        .act(thing: SceneFile.Address(stringLiteral: thing), act: act, entry: nil)
    }

    /// The edit made on the text: its name, and the lines it changed, before and after.
    private func apply(_ result: Result<Edit, Placing.Refusal>, to text: String,
                       file: StaticString = #filePath, line: UInt = #line) throws -> (name: String, changed: [String]) {
        let edit = try result.get()
        var f = try SceneFile(text: text)
        try edit.make(&f)
        let before = text.components(separatedBy: "\n"), after = f.text.components(separatedBy: "\n")
        XCTAssertEqual(before.count, after.count, "an edit to a time changes lines and adds none", file: file, line: line)
        let changed = zip(before, after).filter { $0 != $1 }.flatMap { [$0, $1] }
        return (edit.name, changed)
    }

    // MARK: a time's text

    func testATimeIsReadAsTheEngineReadsItAndWrittenTheOtherWayRound() {
        XCTAssertEqual(TimelineTime(0.5), .seconds(0.5))
        XCTAssertEqual(TimelineTime(2), .seconds(2))
        XCTAssertEqual(TimelineTime("plug"), .beat("plug", offset: 0))
        XCTAssertEqual(TimelineTime("telnet+1.6"), .beat("telnet", offset: 1.6))
        XCTAssertEqual(TimelineTime("chirp - 0.15"), .beat("chirp", offset: -0.15))
        XCTAssertNil(TimelineTime(nil))
        XCTAssertNil(TimelineTime([1, 2]))
        XCTAssertNil(TimelineTime("snap+x"))

        XCTAssertEqual(TimelineTime.seconds(0.5).moved(by: 0.254).written as? Double, 0.75)
        XCTAssertEqual(TimelineTime.seconds(0.5).moved(by: 0.5).written as? Int, 1)
        XCTAssertEqual(TimelineTime.beat("telnet", offset: 1.6).moved(by: 0.15).written as? String, "telnet+1.75")
        XCTAssertEqual(TimelineTime.beat("plug", offset: 0).moved(by: -0.2).written as? String, "plug-0.2")
        XCTAssertEqual(TimelineTime.beat("telnet", offset: 0.5).moved(by: -0.5).written as? String, "telnet")
        XCTAssertEqual(TimelineTime.beat("telnet", offset: 0.5).moved(by: -0.501).written as? String, "telnet")
        XCTAssertEqual(TimelineTime.beat("snap", offset: 0).moved(by: 1).written as? String, "snap+1")
    }

    // MARK: the body

    func testABodyDragMovesAnOffsetAndKeepsItsBeat() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        // The third line types at `telnet+1.6` (3.7 s) at 30 a second.
        let typed = try apply(TimelineDragging.move(part("shape[11]", "type"), bar: bar("type", 3.7, 4.2), by: 0.15, in: file), to: chirp)
        XCTAssertEqual(typed.name, "Type At")
        XCTAssertEqual(typed.changed, [#"type = { at = "telnet+1.6", cps = 30 }"#, #"type = { at = "telnet+1.75", cps = 30 }"#])
        // A bare beat gains a negative offset; an offset that comes to nothing leaves the bare name.
        let cable = try apply(TimelineDragging.move(part("group.cable", "fly"), bar: bar("fly", 0.7, 1.2), by: -0.2, in: file), to: chirp)
        XCTAssertEqual(cable.name, "Fly Land")
        XCTAssertEqual(cable.changed, [#"fly = { land = "plug", from = [0, 420], flight = 0.5 }"#, #"fly = { land = "plug-0.2", from = [0, 420], flight = 0.5 }"#])
        let first = try apply(TimelineDragging.move(part("shape[9]", "type"), bar: bar("type", 2.6, 3.0), by: -0.5, in: file), to: chirp)
        XCTAssertEqual(first.changed.last, #"type = { at = "telnet", cps = 30 }"#)
    }

    func testABodyDragWritesANumberAsANumberAndStopsAtZero() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        let phone = try apply(TimelineDragging.move(part("shape[13]", "fly"), bar: bar("fly", 0, 0.5), by: 0.25, in: file), to: chirp)
        XCTAssertEqual(phone.changed, ["fly = { land = 0.5, from = [1000, 0], flight = 0.5 }", "fly = { land = 0.75, from = [1000, 0], flight = 0.5 }"])
        // A fly lands no earlier than 0.
        let early = try apply(TimelineDragging.move(part("shape[13]", "fly"), bar: bar("fly", 0, 0.5), by: -5, in: file), to: chirp)
        XCTAssertEqual(early.changed.last, "fly = { land = 0, from = [1000, 0], flight = 0.5 }")
    }

    func testATuckWithNoAtIsTimedToSnapAndGainsIt() throws {
        let status = try text("Tests/LivenKitTests/Fixtures/vids/short-status.toml")
        let file = try SceneFile(text: status)
        // The TIME popup writes `tuck = { cell = "cells.time" }`; its template gives the tuck's other keys.
        let edit = try TimelineDragging.move(part("shape[0]", "tuck"), bar: bar("tuck", 2, 2.55), by: 0.1, in: file).get()
        XCTAssertEqual(edit.name, "Tuck At")
        var f = file
        try edit.make(&f)
        XCTAssertEqual(f.value(at: "shape[0].tuck.at") as? String, "snap+0.1")
        XCTAssertNil(f.value(at: "template.popup.tuck.at"), "the template is never written")
        XCTAssertEqual(f.value(at: "shape[0].tuck.cell") as? String, "cells.time")
    }

    // MARK: the ends

    func testAnEndDragWritesTheKeyThatSetsTheLength() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        // A fly's handle is its start, and writes `flight`.
        let fly = try apply(TimelineDragging.size(part("group.cable", "fly"), bar: bar("fly", 0.7, 1.2), to: 0.6, in: file), to: chirp)
        XCTAssertEqual(fly.name, "Fly Flight")
        XCTAssertEqual(fly.changed.last, #"fly = { land = "plug", from = [0, 420], flight = 0.6 }"#)
        // An appear's bar is 1.2 of its `dur`.
        let appear = try apply(TimelineDragging.size(part("shape[12]", "appear"), bar: bar("appear", 3.7, 3.94), to: 4.3, in: file), to: chirp)
        XCTAssertEqual(appear.name, "Appear Duration")
        XCTAssertEqual(appear.changed.last, #"appear = { at = "telnet+1.6", dur = 0.5, scale = 1.0 }"#)
        // A type at 30 a second made to take twice as long types at 15.
        let typed = try apply(TimelineDragging.size(part("shape[9]", "type"), bar: bar("type", 2.6, 3.0), to: 3.4, in: file), to: chirp)
        XCTAssertEqual(typed.name, "Type Per Second")
        XCTAssertEqual(typed.changed.last, #"type = { at = "telnet+0.5", cps = 15 }"#)
        // A blink has no end to drag.
        guard case .failure(let refusal) = TimelineDragging.size(part("shape[12]", "blink"), bar: bar("blink", 4.24, 6.94), to: 7, in: file) else {
            return XCTFail("a blink's end dragged")
        }
        XCTAssertEqual(refusal.message, "A blink's length is its On, Off and Count, in the inspector")
    }

    func testALengthTheStyleGaveIsWrittenOnTheActAndNeverUnderAHundredth() throws {
        let scene = """
        end = 4

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [10, 10]
        move = { at = 1, to = [5, 5] }

        [[shape]]
        kind = "text"
        text = "hello"
        at = [0, 0]
        size = [100, 20]
        type = { at = 1, dur = 0.5 }
        """
        let file = try SceneFile(text: scene)
        let move = try TimelineDragging.size(part("shape[0]", "move"), bar: bar("move", 1, 1.4), to: 2, in: file).get()
        XCTAssertEqual(move.name, "Move Duration")
        var f = file
        try move.make(&f)
        XCTAssertEqual(f.value(at: "shape[0].move.dur") as? Int, 1)
        let short = try TimelineDragging.size(part("shape[0]", "move"), bar: bar("move", 1, 1.4), to: 0.5, in: file).get()
        f = file
        try short.make(&f)
        XCTAssertEqual(f.value(at: "shape[0].move.dur") as? Double, 0.01)
        // A type that says `dur` keeps saying it: four gaps between five characters take 0.4 s of its 0.5.
        let typed = try TimelineDragging.size(part("shape[1]", "type"), bar: bar("type", 1, 1.4), to: 1.8, in: file).get()
        XCTAssertEqual(typed.name, "Type Duration")
        f = file
        try typed.make(&f)
        XCTAssertEqual(f.value(at: "shape[1].type.dur") as? Int, 1)
        XCTAssertNil(f.value(at: "shape[1].type.cps"))
    }

    func testAnActTheTemplateGivesWhollyIsNotDragged() throws {
        let scene = """
        [template.pop]
        kind = "rect"
        appear = { at = 1 }

        [[shape]]
        like = "pop"
        at = [0, 0]
        size = [10, 10]
        """
        let file = try SceneFile(text: scene)
        guard case .failure(let refusal) = TimelineDragging.move(part("shape[0]", "appear"), bar: bar("appear", 1, 1.36), by: 0.5, in: file) else {
            return XCTFail("a template's act dragged")
        }
        XCTAssertEqual(refusal.message, "The `appear` is from template `pop`: change it there, in the text")
    }

    func testAKeyTheTemplateGivesIsReadAsTheEngineMergesIt() throws {
        let scene = """
        [beats]
        part = 1

        [template.pop]
        kind = "rect"
        appear = { at = "part+0.2", dur = 0.4 }

        [template.word]
        kind = "text"
        type = { dur = 0.5 }

        [[shape]]
        like = "pop"
        at = [0, 0]
        size = [10, 10]
        appear = { scale = 0.5 }

        [[shape]]
        like = "word"
        text = "hello"
        at = [0, 0]
        size = [100, 20]
        type = { at = 1 }
        """
        let file = try SceneFile(text: scene)
        // The shape writes the appear, and its time is the template's: the drag moves that time onto the shape.
        var f = file
        try TimelineDragging.move(part("shape[0]", "appear"), bar: bar("appear", 1.2, 1.68), by: 0.1, in: file).get().make(&f)
        XCTAssertEqual(f.value(at: "shape[0].appear.at") as? String, "part+0.3")
        XCTAssertEqual(f.value(at: "template.pop.appear.at") as? String, "part+0.2", "the template is never written")
        // The template says the type's `dur`, so the shape's end writes `dur` and never `cps` beside it.
        let typed = try TimelineDragging.size(part("shape[1]", "type"), bar: bar("type", 1, 1.4), to: 1.8, in: file).get()
        XCTAssertEqual(typed.name, "Type Duration")
        f = file
        try typed.make(&f)
        XCTAssertEqual(f.value(at: "shape[1].type.dur") as? Int, 1)
        XCTAssertNil(f.value(at: "shape[1].type.cps"))
    }

    func testWhatADragWritesStillReads() throws {
        let chirp = try text("Examples/chirp.toml")
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        var f = file
        try TimelineDragging.move(part("shape[11]", "type"), bar: bar("type", 3.7, 4.2), by: 0.15, in: file).get().make(&f)
        try TimelineDragging.size(part("shape[12]", "appear"), bar: bar("appear", 3.7, 3.94), to: 4.3, in: file).get().make(&f)
        let scene = try XCTUnwrap(try loadDrawing(text: f.text, at: url) as? Scene)
        let rows = TimelineRows.make(scene.schedule, file: f)
        let third = try XCTUnwrap(rows.first { $0.caption == "shape[11]" })
        XCTAssertEqual(third.gates[0].start, 3.85, accuracy: 1e-9)
        let cursor = try XCTUnwrap(rows.first { $0.caption == "shape[12]" })
        XCTAssertEqual(cursor.bars[0].end, 3.7 + 0.5 * 1.2, accuracy: 1e-9)
    }
}
