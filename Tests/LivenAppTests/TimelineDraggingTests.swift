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

    /// A bar's end dot dragged to `time`, as its end handle was.
    private func end(_ part: TimelinePart, _ bar: TimelineBar, to time: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let dot = bar.act == "fly" ? TimelineDot(.start, at: bar.start) : TimelineDot(.end, at: bar.end)
        return TimelineDragging.drag(part, bar: bar, dot: dot, to: time, in: file)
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

    func testANamedMovesBarWritesItsUsesTimeAndLength() throws {
        let head = "size = [400, 400]\nend = 3\n\n[beats]\nsnap = 2\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\n"
        let popped = head + "enter = \"pop\"\naccent = [{ at = 2, tilt = 5 }, { move = \"shake\", at = 2.5 }]\n"
        let file = try SceneFile(text: popped)
        let pop = TimelinePart.act(thing: "shape[0]", act: "enter", entry: nil)
        // `pop` is an appear of 1.2 × its 0.45 s: a bar of 0.54 s from 0.
        let body = try apply(TimelineDragging.move(pop, bar: bar("appear", 0, 0.54), by: 0.5, in: file), to: popped)
        XCTAssertEqual(body.name, "Enter At")
        XCTAssertEqual(body.changed, ["enter = \"pop\"", "enter = { move = \"pop\", at = 0.5 }"])
        // Its end from a span of 0.54 s to 1.08 s doubles the move's 0.45 s.
        let longer = try apply(end(pop, bar("appear", 0, 0.54), to: 1.08, in: file), to: popped)
        XCTAssertEqual(longer.name, "Enter Duration")
        XCTAssertEqual(longer.changed, ["enter = \"pop\"", "enter = { move = \"pop\", dur = 0.9 }"])
        // Its start moves its `at` and keeps its end.
        let start = try apply(TimelineDragging.drag(pop, bar: bar("appear", 0, 0.54), dot: TimelineDot(.start, at: 0), to: 0.18, in: file), to: popped)
        XCTAssertEqual(start.changed, ["enter = \"pop\"", "enter = { move = \"pop\", at = 0.18, dur = 0.3 }"])
        // A keyframe of a named bar is not dragged.
        guard case .failure(let dot) = TimelineDragging.drag(pop, bar: bar("appear", 0, 0.54), dot: TimelineDot(.change(1), at: 0.2), to: 0.3, in: file) else {
            return XCTFail("a named bar's keyframe dragged")
        }
        XCTAssertEqual(dot.message, "This act is the move `pop`: drag its bar, or change it in the Property Inspector")
        // A named accent in a list is its entry; a raw one beside it is still its own.
        let shake = try apply(TimelineDragging.move(.act(thing: "shape[0]", act: "accent", entry: 1), bar: bar("accent", 2.5, 2.9), by: 0.1, in: file), to: popped)
        XCTAssertEqual(shake.changed.last, "accent = [{ at = 2, tilt = 5 }, { move = \"shake\", at = 2.6 }]")
        XCTAssertNoThrow(try TimelineDragging.move(.act(thing: "shape[0]", act: "accent", entry: 0), bar: bar("accent", 2, 2.3), by: 0.1, in: file).get())

        // A leave with no `at` is timed from `snap`, and keeps it.
        let faded = head + "fly = { land = 1, from = [-400, 0] }\nleave = \"fade-out\"\n"
        let leave = try apply(TimelineDragging.move(.act(thing: "shape[0]", act: "leave", entry: nil), bar: bar("exit", 2, 2.4), by: 0.2,
                                                    in: try SceneFile(text: faded)), to: faded)
        XCTAssertEqual(leave.changed, ["leave = \"fade-out\"", "leave = { move = \"fade-out\", at = \"snap+0.2\" }"])

        // A fly from a move is timed by its take-off, its use's `at`, so its land follows.
        let moved = head + "enter = { move = \"slide-in\", at = 0.2 }\n"
        let fly = try apply(TimelineDragging.move(pop, bar: bar("fly", 0.2, 0.8), by: 0.3, in: try SceneFile(text: moved)), to: moved)
        XCTAssertEqual(fly.changed.last, "enter = { move = \"slide-in\", at = 0.5 }")
        // No earlier than 0.
        let early = try apply(TimelineDragging.move(pop, bar: bar("fly", 0.2, 0.8), by: -1, in: try SceneFile(text: moved)), to: moved)
        XCTAssertEqual(early.changed.last, "enter = { move = \"slide-in\", at = 0 }")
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

    // MARK: the dots

    func testAnEndDragWritesTheKeyThatSetsTheLength() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        // A fly's take-off writes `flight`.
        let fly = try apply(end(part("group.cable", "fly"), bar("fly", 0.7, 1.2), to: 0.6, in: file), to: chirp)
        XCTAssertEqual(fly.name, "Fly Flight")
        XCTAssertEqual(fly.changed.last, #"fly = { land = "plug", from = [0, 420], flight = 0.6 }"#)
        // An appear's bar is 1.2 of its `dur`.
        let appear = try apply(end(part("shape[12]", "appear"), bar("appear", 3.7, 3.94), to: 4.3, in: file), to: chirp)
        XCTAssertEqual(appear.name, "Appear Duration")
        XCTAssertEqual(appear.changed.last, #"appear = { at = "telnet+1.6", dur = 0.5, scale = 1.0 }"#)
        // A type at 30 a second made to take twice as long types at 15.
        let typed = try apply(end(part("shape[9]", "type"), bar("type", 2.6, 3.0), to: 3.4, in: file), to: chirp)
        XCTAssertEqual(typed.name, "Type Per Second")
        XCTAssertEqual(typed.changed.last, #"type = { at = "telnet+0.5", cps = 15 }"#)
        // A blink has no end to drag: its dots are its changes.
        guard case .failure(let refusal) = TimelineDragging.drag(part("shape[12]", "blink"), bar: bar("blink", 4.24, 6.94),
                                                                 dot: TimelineDot(.end, at: 6.94), to: 7, in: file) else {
            return XCTFail("a blink's end dragged")
        }
        XCTAssertEqual(refusal.message, "A blink's dots are its changes of dark and lit")
    }

    func testAStartDragMovesTheTimeAndKeepsTheEnd() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        // The cursor appears at `telnet+1.6` (3.7 s) for 0.2 s, its bar 0.24 long: started at 3.82, it keeps its end.
        let appear = try apply(TimelineDragging.drag(part("shape[12]", "appear"), bar: bar("appear", 3.7, 3.94),
                                                     dot: TimelineDot(.start, at: 3.7), to: 3.82, in: file), to: chirp)
        XCTAssertEqual(appear.name, "Appear At")
        XCTAssertEqual(appear.changed.last, #"appear = { at = "telnet+1.72", dur = 0.1, scale = 1.0 }"#)
        // A fly's `land` moves and its `flight` keeps the take-off: the cable took off at 0.7 and lands at 1.4.
        let land = try apply(TimelineDragging.drag(part("group.cable", "fly"), bar: bar("fly", 0.7, 1.2),
                                                   dot: TimelineDot(.end, at: 1.2), to: 1.4, in: file), to: chirp)
        XCTAssertEqual(land.name, "Fly Land")
        XCTAssertEqual(land.changed.last, #"fly = { land = "plug+0.2", from = [0, 420], flight = 0.7 }"#)
        // A line started later types faster, so it ends where it did: 0.4 s at 30 a second becomes 0.2 at 60.
        let typed = try apply(TimelineDragging.drag(part("shape[9]", "type"), bar: bar("type", 2.6, 3.0),
                                                    dot: TimelineDot(.start, at: 2.6), to: 2.8, in: file), to: chirp)
        XCTAssertEqual(typed.name, "Type At")
        XCTAssertEqual(typed.changed.last, #"type = { at = "telnet+0.7", cps = 60 }"#)
        // A start never goes past the end, nor before 0.
        let scene = """
        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [10, 10]
        move = { at = 1, dur = 0.5, to = [5, 5] }
        """
        let moving = try SceneFile(text: scene)
        var f = moving
        try TimelineDragging.drag(part("shape[0]", "move"), bar: bar("move", 1, 1.5), dot: TimelineDot(.start, at: 1), to: 3, in: moving).get().make(&f)
        XCTAssertEqual(f.value(at: "shape[0].move.at") as? Double, 1.49)
        XCTAssertEqual(f.value(at: "shape[0].move.dur") as? Double, 0.01)
        f = moving
        try TimelineDragging.drag(part("shape[0]", "move"), bar: bar("move", 1, 1.5), dot: TimelineDot(.start, at: 1), to: -2, in: moving).get().make(&f)
        XCTAssertEqual(f.value(at: "shape[0].move.at") as? Int, 0)
        XCTAssertEqual(f.value(at: "shape[0].move.dur") as? Double, 1.5)
    }

    func testABlinksChangesWriteItsAtOffAndOn() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let scene = try XCTUnwrap(try loadDrawing(text: chirp, at: url) as? Scene)
        let cursor = try XCTUnwrap(TimelineRows.make(scene.schedule, file: file).first { $0.caption == "shape[12]" })
        let blink = try XCTUnwrap(cursor.gates.first { $0.act == "blink" })
        // Dark at 4.24 for 0.38, lit for 0.52, three times: six changes.
        XCTAssertEqual(blink.dots.count, 6)
        func drag(_ n: Int, to t: Double) throws -> (name: String, changed: [String]) {
            try apply(TimelineDragging.drag(part("shape[12]", "blink"), bar: blink, dot: blink.dots[n], to: t, in: file), to: chirp)
        }
        let at = try drag(0, to: 4.34)
        XCTAssertEqual(at.name, "Blink At")
        XCTAssertEqual(at.changed.last, #"blink = { at = "telnet+2.24", off = 0.38, on = 0.52, count = 3 }"#)
        // The first dark ends at 4.24 + off.
        let off = try drag(1, to: 4.74)
        XCTAssertEqual(off.name, "Blink Off")
        XCTAssertEqual(off.changed.last, #"blink = { at = "telnet+2.14", off = 0.5, on = 0.52, count = 3 }"#)
        // The third dark ends at 4.24 + 2 × 0.52 + 3 × off.
        let thirdOff = try drag(5, to: 4.24 + 1.04 + 0.9)
        XCTAssertEqual(thirdOff.changed.last, #"blink = { at = "telnet+2.14", off = 0.3, on = 0.52, count = 3 }"#)
        // The second dark begins at 4.24 + off + on.
        let on = try drag(2, to: 4.24 + 0.38 + 0.62)
        XCTAssertEqual(on.name, "Blink On")
        XCTAssertEqual(on.changed.last, #"blink = { at = "telnet+2.14", off = 0.38, on = 0.62, count = 3 }"#)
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
        let move = try end(part("shape[0]", "move"), bar("move", 1, 1.4), to: 2, in: file).get()
        XCTAssertEqual(move.name, "Move Duration")
        var f = file
        try move.make(&f)
        XCTAssertEqual(f.value(at: "shape[0].move.dur") as? Int, 1)
        let short = try end(part("shape[0]", "move"), bar("move", 1, 1.4), to: 0.5, in: file).get()
        f = file
        try short.make(&f)
        XCTAssertEqual(f.value(at: "shape[0].move.dur") as? Double, 0.01)
        // A type that says `dur` keeps saying it: four gaps between five characters take 0.4 s of its 0.5.
        let typed = try end(part("shape[1]", "type"), bar("type", 1, 1.4), to: 1.8, in: file).get()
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
        let typed = try end(part("shape[1]", "type"), bar("type", 1, 1.4), to: 1.8, in: file).get()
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
        try end(part("shape[12]", "appear"), bar("appear", 3.7, 3.94), to: 4.3, in: file).get().make(&f)
        let scene = try XCTUnwrap(try loadDrawing(text: f.text, at: url) as? Scene)
        let rows = TimelineRows.make(scene.schedule, file: f)
        let third = try XCTUnwrap(rows.first { $0.caption == "shape[11]" })
        XCTAssertEqual(third.gates[0].start, 3.85, accuracy: 1e-9)
        let cursor = try XCTUnwrap(rows.first { $0.caption == "shape[12]" })
        XCTAssertEqual(cursor.bars[0].end, 3.7 + 0.5 * 1.2, accuracy: 1e-9)
    }
}
