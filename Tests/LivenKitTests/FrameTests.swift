import XCTest
@testable import LivenKit

/// A shape's or group's `frame`: formulas worked out in each frame from `t` and `pose` after the acts, in a scene
/// and in a cast member; what is refused, and when; the sweep over every frame time when the scene is read; and that a
/// draw writes nothing.
final class FrameTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/frame-scene.toml")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-frame-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: text, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// The pose of the scene's `n`th shape in the frame at `t`.
    func pose(_ s: Scene, _ n: Int, _ t: Double, line: UInt = #line) throws -> Scene.Pose {
        try XCTUnwrap(s.framePose(s.actors[n], t)?.0, "shape \(n) at \(t)", line: line)
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 3\n"

    /// A blue disc at `[100, 200]`, 40 across, with `keys` beside; `at` replaced where `keys` writes its own.
    func disc(_ keys: String) -> String {
        let at = keys.split(separator: "\n").contains { $0.hasPrefix("at = ") } ? "" : "at = [100, 200]\n"
        return "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\n\(at)size = 40\n\(keys)\n"
    }

    // MARK: - Each key

    func testAtReadsTheTimeAndThePose() throws {
        let s = try scene(head + disc("frame = { at = \"= pose + [t * 100, 0]\" }"))
        let p = try pose(s, 0, 1)
        XCTAssertEqual(p.x, 200, accuracy: 1e-9)
        XCTAssertEqual(p.y, 200, accuracy: 1e-9)
        XCTAssertEqual(p.w, 40)
        XCTAssertEqual(p.tilt, 0)
        XCTAssertEqual(p.alpha, 1)
        XCTAssertFalse(s.isStill, "a formula moves it")
    }

    func testEachKeyChangesOnlyItsMeasure() throws {
        let size = try pose(try scene(head + disc("frame = { size = \"= pose * (1 + t)\" }")), 0, 1)
        XCTAssertEqual([size.x, size.y, size.w, size.h, size.tilt, size.alpha], [100, 200, 80, 80, 0, 1])
        let tilt = try pose(try scene(head + disc("tilt = 5\nframe = { tilt = \"= pose + t * 10\" }")), 0, 2)
        XCTAssertEqual([tilt.x, tilt.y, tilt.w, tilt.h, tilt.tilt, tilt.alpha], [100, 200, 40, 40, 25, 1])
        let fade = try pose(try scene(head + disc("opacity = 0.8\nframe = { opacity = \"= pose * 0.5\" }")), 0, 1)
        XCTAssertEqual([fade.x, fade.y, fade.w, fade.h, fade.tilt], [100, 200, 40, 40, 0])
        XCTAssertEqual(fade.alpha, 0.4, accuracy: 1e-12, "`pose` for opacity is the whole alpha the acts give")
        let over = try pose(try scene(head + disc("frame = { opacity = \"= 1 + t\" }")), 0, 1)
        XCTAssertEqual(over.alpha, 1, "opacity is held at 1")
    }

    func testPoseIsTheActsValueMidMove() throws {
        let s = try scene(head + disc("move = { at = 1, dur = 1, to = [300, 200], ease = \"linear\" }\nframe = { at = \"= pose + [0, 50]\" }"))
        let p = try pose(s, 0, 1.5)
        XCTAssertEqual(p.x, 200, accuracy: 1e-9, "halfway through the move")
        XCTAssertEqual(p.y, 250, accuracy: 1e-9)
    }

    func testAFormulaThatReadsNoTimeIsStill() throws {
        let program = "bingo = \"\"\"\nlet lift = 50\nlet drift = t * 10\nfn up(k) = k * lift\nfn slide(k) = k * drift\n\"\"\"\n"
        func still(_ formula: String, more: String = "") throws -> Bool {
            let s = try scene(program + head + disc("id = \"a\"\nframe = { at = \"\(formula)\" }") + more)
            return try XCTUnwrap(s.actors[0].frame["at"]?.first).still
        }
        XCTAssertTrue(try still("= pose + [0, 50]"), "`pose` is given, not read from the time")
        XCTAssertTrue(try still("= place + [0, up(2)]"), "a `let` and a `fn` that read no time")
        XCTAssertFalse(try still("= pose + [t, 0]"))
        XCTAssertFalse(try still("= pose + [drift, 0]"), "`t` through a `let`")
        XCTAssertFalse(try still("= pose + [slide(2), 0]"), "`t` through a `fn`'s `let`")
        XCTAssertFalse(try still("= at('b') + [0, 50]", more: disc("id = \"b\"\nat = [500, 500]")), "another thing may move")
        XCTAssertFalse(try still("= ago(0.1, pose)"), "another moment")
    }

    func testAStillFormulaIsWorkedOutOnceAndStillFollowsItsPose() throws {
        // A still formula on a thing that a move carries: kept, and worked out again when the move changes `pose`.
        let s = try scene(head + disc("move = { at = 1, dur = 1, to = [300, 200], ease = \"linear\" }\nframe = { at = \"= pose + [0, 50]\", tilt = \"= pose + 5\" }"))
        let owners = s.stamped.keys.map(\.owner)
        XCTAssertEqual(Set(owners.compactMap { if case .thing(_, let key, _) = $0 { return key } else { return nil } }).count, 2, "each key's formula is kept, by its thing since a move carries it")
        XCTAssertFalse(owners.contains { if case .shared = $0 { return true } else { return false } }, "a thing a move carries keeps its last value alone, not one for every pose")
        for (t, x) in [(0.5, 100.0), (1.5, 200), (1.25, 150), (2.5, 300), (0.0, 100)] {
            let p = try pose(s, 0, t)
            XCTAssertEqual(p.x, x, accuracy: 1e-9, "at \(t)")
            XCTAssertEqual(p.y, 250, accuracy: 1e-9)
            XCTAssertEqual(p.tilt, 5)
        }
        // One that reads the time is never kept.
        let timed = try scene(head + disc("frame = { at = \"= pose + [t * 100, 0]\" }"))
        XCTAssertTrue(timed.stamped.keys.isEmpty)
        XCTAssertEqual(try pose(timed, 0, 1).x, 200, accuracy: 1e-9)
        XCTAssertEqual(try pose(timed, 0, 2).x, 300, accuracy: 1e-9)
    }

    func testAThingThatRestsThroughoutIsSweptOnceAndReadsTheSameAtEveryFrame() throws {
        // Three things with a formula: one that rests, one a move carries and one that reads the time.
        let s = try scene(head + disc("id = \"rests\"\nframe = { at = \"= pose + [0, 50]\" }")
            + disc("id = \"carried\"\nmove = { at = 1, dur = 1, to = [300, 200], ease = \"linear\" }\nframe = { at = \"= pose + [0, 50]\" }")
            + disc("id = \"timed\"\nframe = { at = \"= pose + [t * 100, 0]\" }"))
        XCTAssertEqual(s.actors.map(\.rests), [true, false, false])
        let frames = 91
        let rests = try XCTUnwrap(s.run(of: .named("rests"), key: "at"))
        XCTAssertEqual(rests.values.count, frames, "a value at every frame, though it was worked out at one")
        XCTAssertTrue(rests.values.allSatisfy { $0 == .point(100, 250) })
        let carried = try XCTUnwrap(s.run(of: .named("carried"), key: "at"))
        XCTAssertEqual(carried.values.count, frames)
        XCTAssertEqual(carried.values[0], .point(100, 250))
        XCTAssertEqual(carried.values[45], .point(200, 250), "halfway through its move")
        XCTAssertEqual(carried.values[90], .point(300, 250))
        let timed = try XCTUnwrap(s.run(of: .named("timed"), key: "at"))
        XCTAssertEqual(timed.values[30], .point(200, 200))
        XCTAssertEqual(timed.values[60], .point(300, 200))
    }

    func testAThingAnActMovesDoesNotRestThroughout() throws {
        func rests(_ keys: String) throws -> Bool { try scene(head + disc(keys)).actors[0].rests }
        XCTAssertTrue(try rests("frame = { at = \"= pose + [0, 50]\" }"))
        XCTAssertTrue(try rests(""), "nothing moves it and it has no formula")
        XCTAssertFalse(try rests("fly = { land = 1, from = [0, -50] }"))
        XCTAssertFalse(try rests("move = { at = 1, to = [300, 200] }"))
        XCTAssertFalse(try rests("exit = { at = 2 }"))
        XCTAssertFalse(try rests("accent = { at = 1, by = [0, -20] }"))
        XCTAssertFalse(try rests("frame = { at = \"= pose + [t, 0]\" }"))
    }

    func testUsesOfOneCastMemberShareTheirWorkAndKeepTheirOwnParams() throws {
        // A member whose first shape reads `r`, whose second reads `lift` in a `frame` formula and whose third reads
        // no param: three uses, two with the same params.
        try Data("""
        bingo = \"\"\"
        fn twice(k) = k * 2
        \"\"\"

        [params]
        r = 10
        lift = 5

        [[shape]]
        kind = "disc"
        color = "blue"
        size = "= twice($r)"
        at = [0, 0]

        [[shape]]
        kind = "disc"
        color = "red"
        size = 4
        at = [20, 0]
        frame = { at = "= pose + [0, twice($lift)]" }

        [[shape]]
        kind = "disc"
        color = "gold"
        size = 6
        at = [40, 0]
        """.utf8).write(to: scratch.appendingPathComponent("props/pin.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data("""
        size = [1000, 1000]
        end = 1

        [[shape]]
        cast-member = "pin"
        at = [100, 100]

        [[shape]]
        cast-member = "pin"
        at = [100, 300]
        with = { r = 30, lift = 50 }

        [[shape]]
        cast-member = "pin"
        at = [100, 500]

        [[shape]]
        cast-member = "pin"
        at = [100, 700]
        with = { lift = 50 }
        """.utf8).write(to: at)
        let s = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        XCTAssertEqual(s.actors.count, 12)
        // Each use's shapes are its own: sized and lifted by its own params, standing at its own place.
        let sizes = try (0..<4).map { try pose(s, $0 * 3, 0).w }
        XCTAssertEqual(sizes, [20, 60, 20, 20])
        let lifted = try (0..<4).map { try pose(s, $0 * 3 + 1, 0.5) }
        XCTAssertEqual(lifted.map(\.x), [120, 120, 120, 120])
        XCTAssertEqual(lifted.map(\.y), [110, 400, 510, 800])
        XCTAssertEqual(try (0..<4).map { try pose(s, $0 * 3 + 2, 0).y }, [100, 300, 500, 700])
        // The formula is kept once for the uses that give `lift` the same value, and once for each other value.
        let kept = try (0..<4).map { try XCTUnwrap(s.actors[$0 * 3 + 1].frame["at"]?.first).id }
        XCTAssertEqual(kept[0], kept[2], "the first and third use give the same params")
        XCTAssertEqual(kept[1], kept[3], "the second and fourth give `lift` the same value, whatever `r` is")
        XCTAssertNotEqual(kept[0], kept[1])
        // A value is kept by its formula and the pose it read, so uses standing in one group's space would share one.
        XCTAssertEqual(Set(s.stamped.keys.filter { if case .shared = $0.owner { return true } else { return false } }.map(\.kept)), Set(kept))
    }

    func testAUseThatHandsItsMemberAListIsWorkedOutWhole() throws {
        try Data("""
        [params]
        rows = [{ w = 10 }]

        [[shape]]
        kind = "disc"
        color = "blue"
        each = "$rows"
        size = "$w"
        at = "= [i * 50, 0]"
        """.utf8).write(to: scratch.appendingPathComponent("props/row.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data("""
        size = [1000, 1000]
        end = 1

        [[shape]]
        cast-member = "row"
        at = [100, 100]
        with = { rows = [{ w = 20 }, { w = 30 }] }

        [[shape]]
        cast-member = "row"
        at = [100, 300]
        with = { rows = [{ w = 40 }] }
        """.utf8).write(to: at)
        let s = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        XCTAssertEqual(try s.actors.indices.map { try pose(s, $0, 0).w }, [20, 30, 40])
    }

    func testAGroupsFrameCarriesItsChildren() throws {
        let s = try scene(head + "\n[group.box]\nat = [500, 500]\nframe = { at = \"= pose + [0, t * 10]\" }\n" + disc("in = \"box\"\nat = [10, 0]"))
        let p = try pose(s, 0, 2)
        XCTAssertEqual(p.x, 510, accuracy: 1e-9)
        XCTAssertEqual(p.y, 520, accuracy: 1e-9)
    }

    // MARK: - Refusals

    func testWhatFrameDoesNotTakeIsRefused() throws {
        let groupSize = refusal(head + "\n[group.box]\nat = [500, 500]\nframe = { size = \"= pose\" }\n" + disc("in = \"box\"\nat = [0, 0]"))
        XCTAssertTrue(groupSize.contains("`group.box.frame.size`: a group is sized by `scale`"), groupSize)
        let spin = refusal(head + disc("frame = { spin = \"= t\" }"))
        XCTAssertTrue(spin.contains("`shape[0].frame.spin` is not a key of `frame`: it takes at, size, tilt, opacity, scale, skew, color, stroke, stroke_width, draw"), spin)
        let plain = refusal(head + disc("frame = { at = [1, 2] }"))
        XCTAssertTrue(plain.contains("`shape[0].frame.at` is [1, 2]: a value under `frame` is a formula"), plain)
        let operands = disc("id = \"a\"") + disc("id = \"b\"")
        let op = refusal(head + operands + "\n[[shape]]\nkind = \"path\"\nop = \"union\"\nof = [\"a\", \"b\"]\ncolor = \"red\"\nframe = { at = \"= pose\" }\n")
        XCTAssertTrue(op.contains("`shape[2].frame.at`: a path built by `op` stands where its operands do, so its `frame` takes `opacity` and `z` alone"), op)
    }

    func testAFrameNameOutsideFrameIsRefusedWithAPointerToIt() throws {
        let at = refusal(head + disc("at = \"= [t, 0]\""))
        XCTAssertTrue(at.contains("`shape[0].at` is `= [t, 0]`: `t` is read in each frame, so a formula that reads it is written under `frame`, as `frame.at`"), at)
        let block = "bingo = \"\"\"\nlet drift = [t * 10, 0]\n\"\"\"\n"
        let s = try scene(block + head + disc("frame = { at = \"= pose + drift\" }"))
        XCTAssertEqual(try pose(s, 0, 1).x, 110, accuracy: 1e-9, "a `let` reading `t` works under `frame`")
        let outside = refusal(block + head + disc("at = \"= drift\""))
        XCTAssertTrue(outside.contains("`t` is read in each frame"), outside)
    }

    func testAFormulaThatFailsAtSomeMomentIsRefusedWhenTheSceneIsRead() throws {
        let late = refusal(head + disc("frame = { at = \"= pose + [sqrt(2 - t), 0]\" }"))
        XCTAssertTrue(late.contains("`shape[0].frame.at` is `= pose + [sqrt(2 - t), 0]`"), late)
        XCTAssertTrue(late.hasSuffix("at t = 2.03 s (frame 61)"), late)
        let kind = refusal(head + disc("frame = { at = \"= t\" }"))
        XCTAssertTrue(kind.contains("a point for `frame.at`, not a number (0)"), kind)
        let endless = refusal("size = [1000, 1000]\n" + disc("frame = { at = \"= pose + [t, 0]\" }"))
        XCTAssertTrue(endless.contains("never leaves"), endless)
    }

    // MARK: - Cast members

    func testACastMembersFrameTakesItsParams() throws {
        try Data("""
        [params]
        speed = 50

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = [0, 0]
        exit = { at = 2 }
        frame = { at = "= pose + [t * $speed, 0]" }
        """.utf8).write(to: scratch.appendingPathComponent("props/drift.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data("size = [1000, 1000]\nend = 2\n\n[[shape]]\ncast-member = \"drift\"\nat = [100, 100]\nwith = { speed = 20 }\n".utf8).write(to: at)
        let s = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        XCTAssertEqual(try pose(s, 0, 1).x, 120, accuracy: 1e-9, "the use's speed, in the scene")
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/drift.toml"))
        XCTAssertEqual(try pose(alone, 0, 1).x - (try pose(alone, 0, 0).x), 50, accuracy: 1e-9, "the param's own value, drawn alone")
    }

    func testACastMemberDrawnAloneRecordsAMissingBeatWhenReadAndNotWhenDrawn() throws {
        try Data("""
        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = [0, 0]
        exit = { at = 2 }
        frame = { at = "= pose + [max(t - burst, 0) * 10, 0]" }
        """.utf8).write(to: scratch.appendingPathComponent("props/late.toml"))
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/late.toml"))
        XCTAssertEqual(alone.env.missingBeats, ["burst"], "the sweep records the beat")
        for t in [0.5, 1.0, 1.5] { _ = alone.layout(at: t) }
        XCTAssertEqual(alone.env.missingBeats, ["burst"], "drawing records nothing")
    }

    // MARK: - Reading another thing

    func testALoopThroughAReadIsRefusedWhicheverWayItCloses() throws {
        let direct = refusal(head + disc("id = \"a\"\nframe = { at = \"= at('b')\" }") + disc("id = \"b\"\nframe = { at = \"= at('a')\" }"))
        XCTAssertTrue(direct.contains("`a` reads `b`, which reads `a`: a thing cannot read itself"), direct)
        let group = refusal(head + "\n[group.box]\nat = [500, 500]\nframe = { at = \"= pose + at('kid') * 0\" }\n" + disc("id = \"kid\"\nin = \"box\"\nat = [0, 0]"))
        XCTAssertTrue(group.contains("`box` reads `kid`, which is in `box`"), group)
        let track = "\n[[shape]]\nkind = \"path\"\nid = \"track\"\nd = \"M 0 0 L 100 0\"\nstroke = \"white\"\nat = [100, 100]\nsize = [100, 10]\nframe = { at = \"= at('rider')\" }\n"
        let along = refusal(head + track + disc("id = \"rider\"\nat = [0, 0]\nmove = { at = 0, dur = 1, along = \"track\" }"))
        XCTAssertTrue(along.contains("`track` reads `rider`, which travels along `track`"), along)
        let operands = disc("id = \"a\"\nframe = { at = \"= pose + at('both') * 0\" }") + disc("id = \"b\"")
        let op = refusal(head + operands + "\n[[shape]]\nkind = \"path\"\nid = \"both\"\nop = \"union\"\nof = [\"a\", \"b\"]\ncolor = \"red\"\n")
        XCTAssertTrue(op.contains("`a` reads `both`, which is built from `a`"), op)
    }

    func testANameNoThingHasIsRefusedListingTheNames() throws {
        let missing = refusal(head + disc("id = \"spark\"\nframe = { at = \"= at('flsh')\" }"))
        XCTAssertTrue(missing.contains("`shape[0].frame.at`: `at('flsh')`: `flsh` is no thing's `id` or group's name (there are: spark)"), missing)
    }

    func testACopyIsReadByNumber() throws {
        let past = refusal(head + disc("id = \"spark\"\neach = 16\nframe = { at = \"= pose + at('spark', 16) * 0\" }"))
        XCTAssertTrue(past.contains("`spark` has 16 copies, 0 to 15, not 16"), past)
        XCTAssertTrue(past.hasSuffix("at t = 0.00 s (frame 0)"), past)
        let chain = try scene(head + disc("id = \"spark\"\neach = 4\nframe = { at = \"= if i > 0 then at('spark', i - 1) + [20, 0] else pose\" }"))
        XCTAssertEqual((0..<4).map { (try? pose(chain, $0, 1).x) ?? .nan }, [100, 120, 140, 160], "each copy 20 px right of the one before")
        let itself = refusal(head + disc("id = \"spark\"\neach = 4\nframe = { at = \"= at('spark', max(i - 1, 0)) + [20, 0]\" }"))
        XCTAssertTrue(itself.contains("`spark-1` reads `spark-1`: a thing cannot read itself"), itself)
        let late = refusal(head + disc("id = \"spark\"\neach = 2\nframe = { at = \"= pose + at('spark', t) * 0\" }"))
        XCTAssertTrue(late.contains("the copy `at` reads is worked out when the file is read"), late)
    }

    func testATotalReadsTheCopiesOfAnEach() throws {
        let boids = disc("id = \"boid\"\neach = 4\nat = \"= [100 + i * 100, 200 + i * 20]\"")
        // A thing outside the copies may read their center.
        let flock = try scene(head + boids + disc("id = \"center\"\nframe = { at = \"= sum(k, 4, at('boid', k)) * 0.25\" }"))
        let c = try pose(flock, 4, 1)
        XCTAssertEqual(c.x, 250, accuracy: 1e-9)
        XCTAssertEqual(c.y, 230, accuracy: 1e-9)
        // A copy that is not the index itself still reads the copies it may reach.
        let ahead = try scene(head + boids + disc("id = \"lead\"\nframe = { at = \"= sum(k, 3, at('boid', k + 1)) * 0 + at('boid', 3)\" }"))
        XCTAssertEqual(try pose(ahead, 4, 1).x, 400, accuracy: 1e-9)

        // A copy whose `frame` totals over every copy reads itself.
        let selfRead = refusal(head + disc("id = \"boid\"\neach = 4\nat = \"= [100 + i * 100, 200]\"\nframe = { at = \"= pose + sum(k, 4, at('boid', k)) * 0\" }"))
        XCTAssertTrue(selfRead.contains("`boid-1` reads `boid-1`: a thing cannot read itself"), selfRead)
        // So does one through a copy worked out from the index.
        let shifted = refusal(head + disc("id = \"boid\"\neach = 4\nframe = { at = \"= pose + sum(k, 1, at('boid', 3 - k)) * 0\" }"))
        XCTAssertTrue(shifted.contains("a thing cannot read itself"), shifted)
        // A copy that reads `t` as well as the index is still worked out from what only a frame knows.
        let late = refusal(head + boids + disc("frame = { at = \"= sum(k, 2, at('boid', k + t)) * 0\" }"))
        XCTAssertTrue(late.contains("the copy `at` reads is worked out when the file is read"), late)
        let none = refusal(head + disc("id = \"lone\"") + disc("frame = { at = \"= sum(k, 2, at('lone', k))\" }"))
        XCTAssertTrue(none.contains("`at('lone', …)`: `lone` is no thing's `id` or group's name"), none)
        // A group's copies have no size, through a total as through a copy written out.
        let sized = refusal(head + "\n[group.box]\neach = 3\nat = \"= [100 + i * 100, 500]\"\n" + disc("in = \"box\"\nat = [0, 0]") + disc("frame = { at = \"= sum(k, 3, size('box', k))\" }"))
        XCTAssertTrue(sized.contains("`size('box', …)`: `box` is a group, which has no size"), sized)
    }

    func testACastMembersFormulaReadsItsOwnUse() throws {
        try Data("""
        [[shape]]
        kind = "disc"
        id = "flash"
        color = "white"
        size = 10
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "dot"
        color = "blue"
        size = 4
        at = [0, 0]
        frame = { at = "= at('flash') + [0, 10]" }
        """.utf8).write(to: scratch.appendingPathComponent("props/pop.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data("""
        size = [1000, 1000]
        end = 2

        [[shape]]
        cast-member = "pop"
        id = "left"
        at = [100, 100]

        [[shape]]
        cast-member = "pop"
        id = "right"
        at = [700, 300]

        [[shape]]
        kind = "disc"
        id = "follower"
        color = "red"
        size = 6
        at = [0, 0]
        frame = { at = "= at('right/flash') + [50, 0]" }
        """.utf8).write(to: at)
        let s = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        let dots = s.actors.indices.filter { s.actors[$0].w == 4 }
        XCTAssertEqual(try dots.map { n -> [Double] in let p = try pose(s, n, 1); return [p.x, p.y] }, [[100, 110], [700, 310]])
        let follower = try pose(s, s.actors.count - 1, 1)
        XCTAssertEqual([follower.x, follower.y], [750, 300])
    }

    func testAPlaceIsReadInTheReadersSpace() throws {
        let s = try scene(head + "\n[group.turned]\nat = [500, 500]\ntilt = 90\nscale = 2\n" + disc("id = \"target\"\nat = [600, 500]") + disc("id = \"reader\"\nin = \"turned\"\nat = [0, 0]\nframe = { at = \"= at('target')\" }"))
        let local = try XCTUnwrap(s.pose(s.actors[1], 1)?.0)
        XCTAssertEqual(local.x, 0, accuracy: 1e-9)
        XCTAssertEqual(local.y, -50, accuracy: 1e-9)
        XCTAssertEqual(try pose(s, 1, 1).x, 600, accuracy: 1e-9, "and so stands on the target in the frame")
    }

    func testLandAndLeave() throws {
        let s = try scene(head + disc("id = \"flier\"\nfly = { land = 1.5, from = [-300, 0] }") + disc("id = \"watcher\"\nframe = { tilt = \"= land('flier') * 10\" }"))
        XCTAssertEqual(try pose(s, 1, 0.5).tilt, 15, accuracy: 1e-9)
        let never = refusal(head + disc("id = \"stays\"") + disc("id = \"watcher\"\nframe = { tilt = \"= leave('stays')\" }"))
        XCTAssertTrue(never.contains("`stays` never leaves"), never)
        let gone = try scene(head + disc("id = \"goes\"\nexit = { at = 2 }") + disc("id = \"watcher\"\nframe = { tilt = \"= leave('goes')\" }"))
        XCTAssertGreaterThan(try pose(gone, 1, 0).tilt, 2)
    }
}
