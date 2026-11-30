import LivenKit
import XCTest
@testable import LivenAppCore

/// A clock on the timeline and in the Arrange pane: the ghosts of its later passes, its start's handle, a drag of what
/// runs on it, and the Clock section's fields.
final class ClockingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func rows(_ text: String) throws -> [TimelineRow] {
        let url = package.appendingPathComponent("Examples/clocking-test.liven")
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        return TimelineRows.make(scene.schedule, file: try SceneFile(text: text))
    }

    private func row(_ rows: [TimelineRow], _ address: SceneFile.Address) throws -> TimelineRow {
        try XCTUnwrap(rows.first { $0.address == address && $0.copy == nil })
    }

    /// The file after the edit.
    private func applied(_ result: Result<Edit, Placing.Refusal>, to text: String) throws -> SceneFile {
        try applied(result.get(), to: text)
    }

    private func applied(_ edit: Edit, to text: String) throws -> SceneFile {
        var f = try SceneFile(text: text)
        try edit.make(&f)
        return f
    }

    private func refusal(_ result: Result<Edit, Placing.Refusal>, file: StaticString = #filePath, line: UInt = #line) -> String? {
        guard case .failure(let r) = result else {
            XCTFail("the edit was not refused", file: file, line: line)
            return nil
        }
        return r.message
    }

    private let head = "size = [400, 400]\nfps = 30\nend = 5\n\n[group.g]\nat = [200, 200]\n"

    private func kid(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nsize = 10\nat = [0, 0]\nin = \"g\"\n\(keys)\n"
    }

    private func spans(_ bars: [TimelineBar]) -> [[Double]] {
        bars.map { [($0.start * 1e9).rounded() / 1e9, ($0.end * 1e9).rounded() / 1e9] }
    }

    func testGhostsPerPass() throws {
        let move = kid("move = { at = 0.2, dur = 0.3, to = [50, 0] }")
        // A loop of three passes from 0.5: the move on the first pass, then the same move a pass later, twice.
        let looped = try row(rows(head + "clock = { mode = \"loop\", count = 3, span = 1, start = 0.5 }\n" + move), "group.g")
        let clock = try XCTUnwrap(looped.clock)
        XCTAssertEqual(clock.start, 0.5)
        XCTAssertEqual(clock.address, "group.g.clock")
        XCTAssertTrue(clock.hasHandle)
        XCTAssertEqual(spans(clock.inside), [[0.7, 1.0]])
        XCTAssertEqual(clock.inside.map(\.kind), [.moving])
        XCTAssertEqual(clock.inside.map(\.label), ["move"])
        XCTAssertEqual(spans(clock.ghosts), [[1.7, 2.0], [2.7, 3.0]])

        // A ping-pong's back leg mirrors the pass: the move ends where it started on the first, 0.2 s before the end.
        let pinged = try row(rows(head + "clock = { mode = \"ping-pong\", count = 3, span = 1, start = 0.5 }\n" + move), "group.g")
        XCTAssertEqual(spans(try XCTUnwrap(pinged.clock).ghosts), [[2.0, 2.3], [2.7, 3.0]])

        // A ghost that starts past the scene's end is not drawn.
        let bars = [TimelineBar(act: "move", move: 0, entry: nil, label: "move", kind: .moving, start: 0.7, end: 1.0, dark: [])]
        let passes = [SceneSchedule.Span(start: 0.5, end: 1.5), .init(start: 1.5, end: 2.5), .init(start: 2.5, end: 3.5)]
        XCTAssertEqual(spans(TimelineClock.ghosts(of: bars, passes: passes, pingPong: false, length: 2.5)), [[1.7, 2.0]])

        // What runs on the clock is on the clock's time: its rate is 1 and its line from the scene's time is the clock's.
        let child = try row(rows(head + "clock = { mode = \"loop\", count = 3, span = 1, start = 0.5 }\n" + move), "shape[0]")
        XCTAssertEqual(child.rate, 1)
        XCTAssertEqual(try XCTUnwrap(child.timeMap).local(0.7), 0.2, accuracy: 1e-12)
        XCTAssertNil(child.clock)

        // A clock given by a formula has no handle, and what runs on it no rate.
        let formula = try rows(head + "clock = \"= t / 2\"\n" + move)
        XCTAssertFalse(try XCTUnwrap(row(formula, "group.g").clock).hasHandle)
        XCTAssertNil(try row(formula, "shape[0]").rate)

        // A press within 4 points of the handle takes it; one further off does not.
        let scale = TimelineScale(pointsPerSecond: 100, length: 5)
        XCTAssertTrue(TimelinePicking.onHandle(looped, at: 53, scale: scale))
        XCTAssertFalse(TimelinePicking.onHandle(looped, at: 56, scale: scale))
        var selection = Selection(), part: TimelinePart?
        XCTAssertNil(TimelinePicking.clock(on: looped, selection: &selection, part: &part))
        XCTAssertEqual(part, .clock(thing: "group.g"))
        XCTAssertEqual(selection.addresses, ["group.g"])
    }

    func testMoveClockStart() throws {
        let numbered = head + "clock = { mode = \"loop\", start = 0.5 }\n"
        let later = try applied(TimelineDragging.moveClock(of: "group.g", by: 0.3, in: SceneFile(text: numbered)), to: numbered)
        XCTAssertEqual(later.value(at: "group.g.clock.start") as? Double, 0.8)
        // Seconds stay at 0 or later.
        let earliest = try applied(TimelineDragging.moveClock(of: "group.g", by: -1, in: SceneFile(text: numbered)), to: numbered)
        XCTAssertEqual(earliest.value(at: "group.g.clock.start") as? Int, 0)
        // Under a clock above at speed 2, a drag of the scene's 0.1 s is 0.2 s of the group's time.
        let faster = try applied(TimelineDragging.moveClock(of: "group.g", by: 0.1, in: SceneFile(text: numbered), rate: 2), to: numbered)
        XCTAssertEqual(faster.value(at: "group.g.clock.start") as? Double, 0.7)

        // A beat keeps its beat, and its offset moves.
        let beat = "size = [400, 400]\nend = 5\n\n[beats]\nintro = 1\n\n[group.g]\nat = [200, 200]\nclock = { start = \"intro+0.5\" }\n"
        let moved = try applied(TimelineDragging.moveClock(of: "group.g", by: 0.25, in: SceneFile(text: beat)), to: beat)
        XCTAssertEqual(moved.value(at: "group.g.clock.start") as? String, "intro+0.75")

        // A start not written is 0; a clock not written is written with the start alone.
        let unstarted = head + "clock = { mode = \"loop\" }\n"
        let started = try applied(TimelineDragging.moveClock(of: "group.g", by: 0.3, in: SceneFile(text: unstarted)), to: unstarted)
        XCTAssertEqual(started.value(at: "group.g.clock.start") as? Double, 0.3)
        XCTAssertEqual(started.value(at: "group.g.clock.mode") as? String, "loop")
        let unclocked = try applied(TimelineDragging.moveClock(of: "group.g", by: 0.3, in: SceneFile(text: head)), to: head)
        XCTAssertTrue(unclocked.text.contains("clock = { start = 0.3 }"), unclocked.text)

        // A formula clock, a locked group and a start a param holds are refused.
        let formula = head + "clock = \"= t / 2\"\n"
        XCTAssertEqual(refusal(TimelineDragging.moveClock(of: "group.g", by: 0.3, in: try SceneFile(text: formula))),
                       "`group.g`'s clock is given by a formula: change it in the text")
        let locked = head + "lock = true\nclock = { start = 0.5 }\n"
        XCTAssertEqual(refusal(TimelineDragging.moveClock(of: "group.g", by: 0.3, in: try SceneFile(text: locked))),
                       "`group.g` is locked: unlock it in the Score to change it")
        let held = head + "clock = { start = \"$wait\" }\n"
        XCTAssertEqual(refusal(TimelineDragging.moveClock(of: "group.g", by: 0.3, in: try SceneFile(text: held))),
                       "`group.g.clock.start` is held by the param `$wait`: change the param, or release the field to a plain value.")

        // Delete with the handle selected removes the clock; the arrows move its start.
        let removed = try applied(TimelineParts.remove(.clock(thing: "group.g"), in: SceneFile(text: numbered)), to: numbered)
        XCTAssertNil(removed.value(at: "group.g.clock"))
        let nudged = try applied(TimelineParts.nudge(.clock(thing: "group.g"), by: 0.1, rows: [], in: SceneFile(text: numbered)), to: numbered)
        XCTAssertEqual(nudged.value(at: "group.g.clock.start") as? Double, 0.6)
    }

    func testDragUnderAClock() throws {
        let clocked = head + "clock = { start = 1, speed = 2 }\n"
        let moving = clocked + kid("move = { at = 0.2, dur = 0.5, to = [50, 0] }")
        let child = try row(rows(moving), "shape[0]")
        XCTAssertEqual(child.rate, 2)
        let bar = try XCTUnwrap(child.bars.first)
        XCTAssertEqual(bar.start, 1.1, accuracy: 1e-12)
        let part = TimelinePart.of(bar, on: child)
        // Half a second of the scene's is a second of the group's at speed 2.
        let file = try SceneFile(text: moving)
        let later = try applied(TimelineDragging.move(part, bar: bar, by: 0.5, in: file, rate: child.rate, map: child.timeMap), to: moving)
        XCTAssertEqual(later.value(at: "shape[0].move.at") as? Double, 1.2)
        // It is kept from starting before its own 0.
        let earliest = try applied(TimelineDragging.move(part, bar: bar, by: -5, in: file, rate: child.rate, map: child.timeMap), to: moving)
        XCTAssertEqual(earliest.value(at: "shape[0].move.at") as? Int, 0)
        // Its end dragged to the scene's 1.6 is the group's 1.2, so its `dur` from 0.2 is 1.
        let end = try applied(TimelineDragging.drag(part, bar: bar, dot: TimelineDot(.end, at: bar.end), to: 1.6, in: file,
                                                    rate: child.rate, map: child.timeMap), to: moving)
        XCTAssertEqual(end.value(at: "shape[0].move.dur") as? Int, 1)

        // A simulated child's `physics.from` is its own time too.
        let falling = clocked + kid("physics = { from = 0.5, gravity = [0, 100] }")
        let simulated = try row(rows(falling), "shape[0]")
        let sim = try XCTUnwrap(simulated.bars.first { $0.kind == .simulating })
        let from = try applied(TimelineDragging.move(.simulation(thing: "shape[0]"), bar: sim, by: 0.5, in: SceneFile(text: falling),
                                                     rate: simulated.rate, map: simulated.timeMap), to: falling)
        XCTAssertEqual(from.value(at: "shape[0].physics.from") as? Double, 1.5)

        // Under a clock given by a formula, nothing is dragged.
        let formula = head + "clock = \"= t / 2\"\n" + kid("move = { at = 0.2, dur = 0.5, to = [50, 0] }")
        let under = try row(rows(formula), "shape[0]")
        let underBar = try XCTUnwrap(under.bars.first)
        XCTAssertEqual(refusal(TimelineDragging.move(.of(underBar, on: under), bar: underBar, by: 0.5, in: try SceneFile(text: formula),
                                                     rate: under.rate, map: under.timeMap)),
                       "`shape[0]` runs on a clock given by a formula: change its times in the text")
        XCTAssertEqual(refusal(TimelineParts.nudge(.of(underBar, on: under), by: 0.1, rows: [under], in: try SceneFile(text: formula))),
                       "`shape[0]` runs on a clock given by a formula: change its times in the text")
    }

    func testClockingFields() throws {
        let file = try SceneFile(text: head)
        // Mode Loop on a group with no clock writes one.
        let looped = try applied(Clocking.set("mode", "loop", of: "group.g"), to: head)
        XCTAssertTrue(looped.text.contains("clock = { mode = \"loop\" }"), looped.text)
        XCTAssertEqual(Clocking.set("mode", "loop", of: "group.g").name, "Clock Mode")
        XCTAssertEqual(Clocking.shown(of: "group.g", in: looped), .keys(start: nil, span: nil, mode: "loop", count: nil, speed: nil))
        XCTAssertEqual(Clocking.shown(of: "group.g", in: file), .none)

        // Speed 1 is the default, and writes no key.
        let fast = head + "clock = { mode = \"loop\", speed = 2 }\n"
        let plain = try applied(Clocking.set("speed", 1.0, of: "group.g"), to: fast)
        XCTAssertNil(plain.value(at: "group.g.clock.speed"))
        XCTAssertEqual(plain.value(at: "group.g.clock.mode") as? String, "loop")
        // The last key gone takes the clock with it.
        let only = head + "clock = { speed = 2 }\n"
        XCTAssertNil(try applied(Clocking.set("speed", 1.0, of: "group.g"), to: only).value(at: "group.g.clock"))
        // Mode Once removes `count` with it; Hold does too.
        let counted = head + "clock = { mode = \"loop\", count = 3, span = 2 }\n"
        let once = try applied(Clocking.set("mode", "once", of: "group.g"), to: counted)
        XCTAssertNil(once.value(at: "group.g.clock.mode"))
        XCTAssertNil(once.value(at: "group.g.clock.count"))
        XCTAssertEqual(once.value(at: "group.g.clock.span") as? Int, 2)
        let hold = try applied(Clocking.set("mode", "hold", of: "group.g"), to: counted)
        XCTAssertEqual(hold.value(at: "group.g.clock.mode") as? String, "hold")
        XCTAssertNil(hold.value(at: "group.g.clock.count"))
        // A start typed as a beat and an offset, and one that is 0.
        let beat = try applied(Clocking.setStart(typed: "intro+0.5", of: "group.g"), to: counted)
        XCTAssertEqual(beat.value(at: "group.g.clock.start") as? String, "intro+0.5")
        let zero = try applied(Clocking.setStart(typed: "0", of: "group.g"), to: head + "clock = { start = 2, span = 2 }\n")
        XCTAssertNil(zero.value(at: "group.g.clock.start"))

        // A formula clock is shown as its text and its keys are not set; its Formula row writes the whole clock.
        let formula = head + "clock = \"= t / 2\"\n"
        XCTAssertEqual(Clocking.shown(of: "group.g", in: try SceneFile(text: formula)), .formula("= t / 2"))
        XCTAssertThrowsError(try applied(Clocking.set("speed", 2.0, of: "group.g"), to: formula))
        let rewritten = try applied(Clocking.setFormula("= t * 2", of: "group.g"), to: formula)
        XCTAssertEqual(rewritten.value(at: "group.g.clock") as? String, "= t * 2")
        XCTAssertNil(try applied(Clocking.setFormula("", of: "group.g"), to: formula).value(at: "group.g.clock"))

        // The section is a group's and a cast member use's, never a plain shape's.
        let mixed = try SceneFile(text: head + "\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 10\n\n[[shape]]\ncast-member = \"phone\"\nat = [0, 0]\n")
        XCTAssertTrue(Clocking.applies("group.g", in: mixed))
        XCTAssertTrue(Clocking.applies("shape[1]", in: mixed))
        XCTAssertFalse(Clocking.applies("shape[0]", in: mixed))
    }
}
