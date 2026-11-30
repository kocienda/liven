import XCTest
@testable import LivenKit

/// The schedule a scene gives a timeline: every shape and group the file writes, by address, with when it arrives,
/// when it leaves for good, and each act's start and end, as the frames are drawn.
final class ScheduleTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func example(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)")) as? Scene)
    }

    func scene(_ toml: String) throws -> Scene {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-schedule-\(UUID().uuidString).toml")
        try toml.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    /// The posted Shorts' overtures and vhome's chirp, drawn with their style and no pictures; `short-layout` is a pile,
    /// which has no schedule.
    func corpus() throws -> [(String, Scene)] {
        let vids = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids")
        let styles = FileManager.default.temporaryDirectory.appendingPathComponent("liven-schedule-styles-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: styles) }
        for name in ["tug", "paper"] {
            try FileManager.default.copyItem(at: vids.appendingPathComponent("style-\(name).toml"), to: styles.appendingPathComponent("\(name).toml"))
        }
        var scenes: [(String, Scene)] = []
        for name in ["short-atoms", "short-git", "short-language", "short-shell", "short-status", "vhome-chirp"] {
            let drawing = try loadDrawing(scene: vids.appendingPathComponent("\(name).toml"), styles: styles, lenient: true)
            scenes.append((name, try XCTUnwrap(drawing as? Scene, name)))
        }
        return scenes
    }

    func assertAct(_ act: SceneSchedule.Act?, _ name: String, _ start: Double, _ end: Double, file: StaticString = #filePath, line: UInt = #line) {
        guard let act else { return XCTFail("no \(name)", file: file, line: line) }
        XCTAssertEqual(act.name, name, file: file, line: line)
        XCTAssertEqual(act.start, start, accuracy: 1e-9, "\(name) start", file: file, line: line)
        XCTAssertEqual(act.end, end, accuracy: 1e-9, "\(name) end", file: file, line: line)
    }

    func testHelloHasItsLengthBeatsAndActs() throws {
        let schedule = try example("hello.toml").schedule
        XCTAssertEqual(schedule.length, 4.2)
        XCTAssertEqual(schedule.beats, [.init(name: "count", time: 1.4), .init(name: "answer", time: 2.1), .init(name: "out", time: 3.5)])
        XCTAssertEqual(schedule.items.map(\.address.description), ["shape[0]", "shape[1]", "shape[2]", "shape[3]", "shape[4]"])

        // A fly ends at `land` and takes off a flight before it, the style's 0.4; the template's exit is its own.
        let block = schedule.items[0]
        XCTAssertEqual(block.acts.map(\.name), ["fly", "exit"])
        assertAct(block.acts[0], "fly", 0.3 - 0.4, 0.3)
        assertAct(block.acts[1], "exit", 3.5, 4.0)
        XCTAssertEqual(block.arrives, 0.3 - 0.4, accuracy: 1e-9)
        XCTAssertEqual(block.leaves, 4.0, accuracy: 1e-9)
        XCTAssertNil(block.parent)

        // An appear runs from `at` to when it has grown, 1.2 of its duration, and is first drawn at 0.3 of it.
        let numeral = schedule.items[3]
        assertAct(numeral.acts[0], "appear", 1.4, 1.4 + 0.3 * 1.2)
        assertAct(numeral.acts[1], "move", 2.1, 2.4)
        XCTAssertEqual(numeral.acts[1].move, 0)
        XCTAssertEqual(numeral.acts[1].address, "shape[3].move")
        XCTAssertEqual(numeral.arrives, 1.4 + 0.3 * 0.3, accuracy: 1e-9)
        XCTAssertEqual(numeral.leaves, 2.4, accuracy: 1e-9)
    }

    func testChirpsGroupsCastMemberAndGatesAreScheduled() throws {
        let schedule = try example("chirp.toml").schedule
        XCTAssertEqual(schedule.length, 6.9)
        XCTAssertEqual(schedule.beats.map(\.name), ["plug", "chirp", "telnet"])
        // The groups, then the file's own shapes; the cast member's shapes are its use's, which is one item.
        XCTAssertEqual(schedule.items.map(\.address.description), ["group.cable", "shape[13]", "group.terminal"] + (0..<13).map { "shape[\($0)]" })
        XCTAssertEqual(schedule.items[1].kind, .castMember(group: "phone", castMember: "phone"))

        let cable = try XCTUnwrap(schedule.item(at: "group.cable"))
        assertAct(cable.acts.first, "fly", 0.7, 1.2)
        // A child is first in the frame with its group, and leaves with it.
        let plug = try XCTUnwrap(schedule.item(at: "shape[0]"))
        XCTAssertEqual(plug.parent, "group.cable")
        XCTAssertEqual(plug.arrives, 0.7, accuracy: 1e-9)
        XCTAssertEqual(plug.leaves, .infinity)

        let phone = try XCTUnwrap(schedule.item(at: "shape[13]"))
        assertAct(phone.acts.first, "fly", 0, 0.5)

        // "$ telnet iphone" is 15 characters at 30 a second from telnet + 0.5: the last is there 14 / 30 s on.
        let command = try XCTUnwrap(schedule.item(at: "shape[9]"))
        XCTAssertEqual(command.parent, "group.terminal")
        assertAct(command.acts.last, "type", 2.6, 2.6 + 14.0 / 30)

        // The cursor: dark for 0.38 s three times, 0.9 s apart, from telnet + 2.14, and lit for good after.
        let cursor = try XCTUnwrap(schedule.item(at: "shape[12]"))
        XCTAssertEqual(cursor.acts.map(\.name), ["appear", "blink"])
        assertAct(cursor.acts[0], "appear", 3.7, 3.7 + 0.2 * 1.2)
        let blink = cursor.acts[1]
        assertAct(blink, "blink", 4.24, 4.24 + 2 * 0.9 + 0.38)
        XCTAssertEqual(blink.dark.count, 3)
        for (i, span) in blink.dark.enumerated() {
            XCTAssertEqual(span.start, 4.24 + Double(i) * 0.9, accuracy: 1e-9)
            XCTAssertEqual(span.end, 4.24 + Double(i) * 0.9 + 0.38, accuracy: 1e-9)
        }
    }

    func testTheActsAreInTheEnginesOrderAndAStaggerAndAGoneBlinkCount() throws {
        let s = try scene("""
        end = 5
        [beats]
        snap = 2
        [[shape]]
        kind = "rect"
        at = [100, 100]
        size = [50, 50]
        index = 2
        blink = { at = 0.2, on = 0.3, off = 0.1, count = 2, stay = false }
        exit = { at = 4, dur = 0.25 }
        tuck = { cell = [0, 0, 10, 10], stagger = 0.1, dur = 0.5 }
        move = [{ at = 1, stagger = 0.2 }, { at = 1.5, dur = 0.4 }]
        fly = { land = 0.5, from = [0, 100], flight = 0.25 }
        [[shape]]
        kind = "text"
        text = "abcde"
        at = [100, 300]
        size = [200, 40]
        type = { at = 1, dur = 2 }
        """)
        let schedule = s.schedule
        let a = schedule.items[0]
        XCTAssertEqual(a.acts.map(\.name), ["fly", "move", "move", "tuck", "exit", "blink"])
        assertAct(a.acts[0], "fly", 0.25, 0.5)
        assertAct(a.acts[1], "move", 1 + 2 * 0.2, 1.4 + 0.3)
        XCTAssertEqual(a.acts[2].move, 1)
        XCTAssertEqual(a.acts[2].address, "shape[0].move[1]")
        assertAct(a.acts[2], "move", 1.5, 1.9)
        // A tuck with no `at` is timed to `snap`, staggered by the shape's index.
        assertAct(a.acts[3], "tuck", 2 + 2 * 0.1, 2.2 + 0.5)
        assertAct(a.acts[4], "exit", 4, 4.25)
        // With `stay = false` the blink ends where its last dark begins, and that dark has no end.
        assertAct(a.acts[5], "blink", 0.2, 0.2 + 0.4)
        XCTAssertEqual(a.acts[5].dark.count, 2)
        XCTAssertEqual(a.acts[5].dark[0].start, 0.2, accuracy: 1e-9)
        XCTAssertEqual(a.acts[5].dark[0].end, 0.3, accuracy: 1e-9)
        XCTAssertEqual(a.acts[5].dark[1].start, 0.6, accuracy: 1e-9)
        XCTAssertEqual(a.acts[5].dark[1].end, .infinity)
        XCTAssertEqual(a.leaves, 0.6, accuracy: 1e-9)

        // `dur` on a type sets its rate: five characters over 2 s, the last there 4 / 2.5 s on.
        assertAct(schedule.items[1].acts[0], "type", 1, 1 + 4 / 2.5)
        XCTAssertEqual(schedule.items[1].arrives, 0)
    }

    /// A thing is in motion in the layout exactly inside one of its bars: never outside them, and always at the
    /// middle of each. Over the examples and every scene of the corpus, at every frame.
    func testAThingIsInMotionOnlyInsideItsBars() throws {
        var scenes = try corpus()
        XCTAssertEqual(scenes.count, 6)
        scenes += [("hello", try example("hello.toml")), ("chirp", try example("chirp.toml"))]
        let moving: Set<String> = ["fly", "appear", "move", "tuck", "exit"]
        for (name, s) in scenes {
            let schedule = s.schedule
            XCTAssertFalse(schedule.items.isEmpty, name)
            let first = s.layout(at: 0)
            let rows = schedule.items.map { (item: $0, index: first.index(of: $0.address)!) }
            for f in 0..<s.frames {
                let t = Double(f) / s.env.fps
                let layout = s.layout(at: t)
                for (item, i) in rows where layout.items[i].holders == nil {
                    let inside = item.acts.contains { moving.contains($0.name) && t >= $0.start && t <= $0.end }
                    XCTAssertTrue(inside, "\(name): \(item.address) in motion at \(t) outside its bars")
                }
            }
            for (item, i) in rows {
                for act in item.acts where moving.contains(act.name) && act.end > act.start {
                    let mid = (act.start + act.end) / 2
                    XCTAssertNil(s.layout(at: mid).items[i].holders, "\(name): \(item.address) still at the middle of its \(act.name)")
                }
            }
        }
    }
}

extension ScheduleTests {
    func testAMadeMoveIsAnActOfItsStateAndTheGoesAreEarliestFirst() throws {
        let s = try scene("size = [400, 300]\nend = 6\n\n[state.focus]\ncard = { at = [250, 120] }\n\n[[go]]\nto = \"rest\"\nat = 3\n\n[[go]]\nto = \"focus\"\nat = 1\n\n[[shape]]\nkind = \"rect\"\nid = \"card\"\nat = [100, 100]\nsize = [40, 20]\nmove = { at = 2, to = [10, 10], dur = 0.5 }\n")
        XCTAssertEqual(s.schedule.goes, [SceneSchedule.Go(index: 1, state: "focus", time: 1), SceneSchedule.Go(index: 0, state: "rest", time: 3)])
        let moves = s.schedule.items[0].acts.filter { $0.name == "move" }
        XCTAssertEqual(moves.map(\.state?.state), ["focus", nil, "rest"])
        XCTAssertEqual(moves.map(\.move), [nil, 0, nil])
        XCTAssertEqual(moves[0].state?.address, "go[1]")
        XCTAssertNil(moves[0].address)
    }

    /// A disc in the group `g` with `keys`.
    func kid(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nsize = 10\nat = [0, 0]\nin = \"g\"\n\(keys)\n"
    }

    func testClockedItemTimes() throws {
        let head = "size = [400, 400]\nfps = 30\nend = 3\n\n[group.g]\nat = [200, 200]\n"
        let s = try scene(head + "clock = { start = 1, speed = 2 }\n" + kid("move = { at = 0.2, dur = 0.5, to = [50, 0] }"))
        let item = try XCTUnwrap(s.schedule.item(at: "shape[0]"))
        assertAct(item.acts.first, "move", 1.1, 1.35)
        let map = try XCTUnwrap(item.timeMap)
        XCTAssertEqual(map.local(1.1), 0.2, accuracy: 1e-12)
        XCTAssertEqual(map.scene(0.7), 1.35, accuracy: 1e-12)
        XCTAssertFalse(item.underFormula)
        XCTAssertNil(try XCTUnwrap(s.schedule.item(at: "group.g")).timeMap, "a group's own acts run on the time outside it")

        // Backward, the act's local end is drawn first, so its ends swap.
        let back = try scene(head + "clock = { start = 1, speed = -2, span = 1 }\n" + kid("move = { at = 0.2, dur = 0.5, to = [50, 0] }"))
        let reversed = try XCTUnwrap(back.schedule.item(at: "shape[0]"))
        assertAct(reversed.acts.first, "move", 1.15, 1.4)
        XCTAssertEqual(try XCTUnwrap(reversed.timeMap).local(1.15), 0.7, accuracy: 1e-12)

        // A blink's dark spans go with it, latest first when it runs backward.
        let blinking = try scene(head + "clock = { start = 1, speed = -1, span = 2 }\n" + kid("blink = { at = 0, count = 2, on = 0.5, off = 0.25 }"))
        let dark = try XCTUnwrap(blinking.schedule.item(at: "shape[0]")?.acts.first { $0.name == "blink" }).dark
        XCTAssertEqual(dark.map(\.start), [2, 2.75])
        XCTAssertEqual(dark.map(\.end), [2.25, 3])
    }

    func testClockPasses() throws {
        let head = "size = [400, 400]\nfps = 30\n"
        let counted = try scene(head + "end = 5\n\n[group.g]\nat = [200, 200]\nclock = { mode = \"loop\", count = 3, span = 1, start = 0.5 }\n" + kid("move = { at = 0, dur = 1, to = [50, 0] }"))
        let clock = try XCTUnwrap(counted.schedule.item(at: "group.g")?.clock)
        XCTAssertEqual(clock.passes, [.init(start: 0.5, end: 1.5), .init(start: 1.5, end: 2.5), .init(start: 2.5, end: 3.5)])
        XCTAssertEqual(clock.mode, "loop")
        XCTAssertEqual(clock.inside.map { SceneSchedule.Span(start: $0.start, end: $0.end) }, [.init(start: 0.5, end: 1.5)])
        XCTAssertEqual(clock.address, "group.g.clock")

        let open = try scene(head + "end = 4.2\n\n[group.g]\nat = [200, 200]\nclock = { mode = \"loop\", span = 1, start = 0.5 }\n" + kid("move = { at = 0, dur = 1, to = [50, 0] }"))
        XCTAssertEqual(try XCTUnwrap(open.schedule.item(at: "group.g")?.clock).passes.count, 4)

        let formula = try scene(head + "end = 2\n\n[group.g]\nat = [200, 200]\nclock = \"= t / 2\"\n" + kid("move = { at = 0.2, dur = 0.5, to = [50, 0] }"))
        let byFormula = try XCTUnwrap(formula.schedule.item(at: "group.g")?.clock)
        XCTAssertEqual(byFormula.mode, "formula")
        XCTAssertEqual(byFormula.passes, [])
        let child = try XCTUnwrap(formula.schedule.item(at: "shape[0]"))
        XCTAssertNil(child.timeMap)
        XCTAssertTrue(child.underFormula)
        assertAct(child.acts.first, "move", 0.2, 0.7)
    }
}
