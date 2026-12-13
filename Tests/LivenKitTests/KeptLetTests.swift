import XCTest
@testable import LivenKit

/// A `let` whose value cannot differ between two reads in one scope is worked out once for the scope, a use's or
/// the movie's, and kept; one that reads the copy, the frame's time, a reader, a list or a moment is worked out
/// where it is read, as it always was.
final class KeptLetTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-kept-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (name, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml"))
        }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func centers(_ s: Scene) -> [[Double]] {
        s.layout(at: 1).items.filter { $0.kind == .shape("disc") }.compactMap { $0.outline.map { [$0.x, $0.y] } }
    }

    let block = """
    fn double(k) = k * 2
    let quarter = pi / 4
    let wide = frame_w / 2
    let late = drop + 1
    let both = double(late) + quarter
    let summed = sum(k, 3, k * late)
    let word = 'up'
    let seeded = rand(late, 2)
    let copy = i * 10
    let now = t
    let given = pose
    let there = at('x')
    let back = ago(1, late)
    let many = count(team)
    let spaced = spread(0, 10)
    let place = 3
    let velocity = 2
    let reads = place + 1
    let wrong = [1, 2] / [3, 4]
    """

    func program() throws -> Bingo.Program {
        try Bingo.Program(parsing: block, reserved: ["drop"], source: nil)
    }

    func testFrameKeepableNames() throws {
        let program = try Bingo.Program(parsing: block + "\nlet later = now + late\nlet swung = sin(t * 90) * quarter\nlet led = now + copy\n", reserved: ["drop"], source: nil)
        let names = program.frameKeepable(beats: ["drop"], frame: true)
        XCTAssertEqual(names, ["now", "later", "swung"], "a `let` reading `t`, alone or with what a kept `let` reads")
        XCTAssertFalse(names.contains("quarter"), "kept for the whole movie, not for a moment")
        for refused in ["given", "copy", "there", "back", "many", "spaced", "reads", "led"] {
            XCTAssertFalse(names.contains(refused), refused)
        }
    }

    func testAFrameLetIsAUsesOwn() throws {
        let member = """
        bingo = \"\"\"
        let swing = [t * $reach, 0]
        \"\"\"

        [params]
        reach = 10

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = [0, 0]
        frame = { at = "= swing" }
        """
        let s = try scene("""
        size = [400, 400]
        fps = 30
        end = 2

        [[shape]]
        cast-member = "swinger"
        at = [0, 0]

        [[shape]]
        cast-member = "swinger"
        at = [0, 100]
        with = { reach = 30 }
        """, props: ["swinger": member])
        XCTAssertEqual(centers(s), [[10, 0], [30, 100]])
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].frame["at"] != nil })
        XCTAssertEqual(s.actors[n].frame["at"]?.last?.scope.frameLets?.names, ["swing"])
    }

    func testAFrameLetInTwoShotsIsEachShotsOwn() throws {
        let member = """
        bingo = \"\"\"
        let swing = [t * 10, 0]
        \"\"\"

        [[shape]]
        kind = "disc"
        id = "dot"
        color = "blue"
        at = [0, 0]
        size = 60
        frame = { at = "= swing" }
        """
        let s = try scene("""
        size = [400, 400]
        fps = 10

        [shot.o]
        kind = "camera"
        length = 2

        [shot.a]
        kind = "graphic"
        length = 3

          [[shot.a.shape]]
          cast-member = "swinger"
          id = "b"
          at = [200, 200]

        [shot.c]
        kind = "graphic"
        length = 8

          [[shot.c.shape]]
          cast-member = "swinger"
          id = "b"
          at = [200, 200]
        """, props: ["swinger": member])
        let a = try XCTUnwrap(s.run(of: .named("a/b/dot"), key: "at"))
        let c = try XCTUnwrap(s.run(of: .named("c/b/dot"), key: "at"))
        XCTAssertEqual(a.values[30], .point(10, 0), "1 s into the first shot, which starts at 2 s")
        XCTAssertEqual(c.values[60], .point(10, 0), "1 s into the second shot, which starts at 5 s")
        XCTAssertEqual(c.values[70], .point(20, 0), "2 s into the second shot")
    }

    func testAFrameLetLeavesEachCopyItsOwn() throws {
        let s = try scene("""
        size = [400, 400]
        fps = 30
        end = 2
        bingo = \"\"\"
        let spot = [200 + t * 10 + i * 40, 200]
        \"\"\"

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        each = 3
        at = [0, 0]
        frame = { at = "= spot" }
        """)
        XCTAssertEqual(centers(s), [[210, 200], [250, 200], [290, 200]])
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].frame["at"] != nil })
        XCTAssertNil(s.actors[n].frame["at"]?.last?.scope.frameLets, "a `let` reading `i` is each copy's own")
    }

    func testKeepableNames() throws {
        let names = try program().keepable(beats: ["drop"], frame: true)
        // `many` reads a list by its name, which is fixed for a scope as a beat is, so it is named; this scope has
        // no such list, so it is left out when the values are worked out, as `wrong` is.
        XCTAssertEqual(Set(names), ["quarter", "wide", "late", "both", "summed", "word", "seeded", "wrong", "many"])
        for (after, before) in [("both", "late"), ("both", "quarter"), ("summed", "late"), ("seeded", "late")] {
            XCTAssertLessThan(try XCTUnwrap(names.firstIndex(of: before)), try XCTUnwrap(names.firstIndex(of: after)), "\(before) before \(after)")
        }
        XCTAssertFalse(try program().keepable(beats: ["drop"], frame: false).contains("wide"), "no frame, no `frame_w`")
        XCTAssertFalse(try program().keepable(beats: [], frame: true).contains("late"), "a name that is no beat")
    }

    /// A list function of a worked-out list keeps where the list does: the list is a kept `let`'s value, fixed for
    /// the scope as a list read by its name is, so what reads it is worked out once and not at every read.
    func testAListFunctionOfAKeptListIsKept() throws {
        let program = try Bingo.Program(parsing: "let pts = list(k, 3, 2 * k)\nlet top = most(pts)\nlet past = top + 1\nlet moving = most(list(k, 2, t))\n", reserved: [], source: nil)
        let names = program.keepable(beats: [], frame: false)
        XCTAssertEqual(Set(names), ["pts", "top", "past"])
        XCTAssertLessThan(try XCTUnwrap(names.firstIndex(of: "pts")), try XCTUnwrap(names.firstIndex(of: "top")))
        let kept = Bingo.Scope(program: program, beats: [:], frame: nil).keepingLets()
        XCTAssertEqual(Set(kept.kept.keys.map(\.text)), ["pts", "top", "past"])
        XCTAssertEqual(kept.kept[Bingo.Symbol("past")], .number(5))
        XCTAssertEqual(try Bingo.evaluate("= past", in: Bingo.Scope(program: program, beats: [:], frame: nil)), .number(5))
    }

    func testAKeptLetGivesWhatItsBodyGives() throws {
        let before = Bingo.Scope(program: try program(), beats: ["drop": 2], frame: (800, 600))
        let after = before.keepingLets()
        XCTAssertEqual(Set(after.kept.keys), ["quarter", "wide", "late", "both", "summed", "word", "seeded"])
        for name in after.kept.keys.sorted() {
            XCTAssertEqual(try Bingo.evaluate("= \(name)", in: after), try Bingo.evaluate("= \(name)", in: before), name.text)
            XCTAssertEqual(after.kept[name], try Bingo.evaluate("= \(name)", in: before), name.text)
        }
    }

    func testAFailingLetIsNotKeptAndFailsWhereRead() throws {
        let before = Bingo.Scope(program: try program(), beats: ["drop": 2], frame: (800, 600))
        let after = before.keepingLets()
        XCTAssertNil(after.kept["wrong"])
        func refusal(_ scope: Bingo.Scope) -> String {
            do {
                _ = try Bingo.evaluate("= wrong + 1", in: scope)
                XCTFail("not refused")
            } catch { return "\(error)" }
            return ""
        }
        XCTAssertFalse(refusal(before).isEmpty)
        XCTAssertEqual(refusal(after), refusal(before))
    }

    func testSettingAnInputEmptiesTheTable() throws {
        let kept = Bingo.Scope(program: try program(), beats: ["drop": 2], frame: (800, 600)).keepingLets()
        XCTAssertFalse(kept.kept.isEmpty)
        var a = kept
        a.beats = ["drop": 5]
        XCTAssertTrue(a.kept.isEmpty)
        XCTAssertEqual(try Bingo.evaluate("= late", in: a), .number(6), "worked out from the new beats")
        var b = kept
        b.program = try Bingo.Program(parsing: "let late = 9", reserved: [], source: nil)
        XCTAssertTrue(b.kept.isEmpty)
        var c = kept
        c.frame = (10, 10)
        XCTAssertTrue(c.kept.isEmpty)
        var d = kept
        d.shots = ["a": 1]
        XCTAssertTrue(d.kept.isEmpty)
        var e = kept
        e.each = (1, 4)
        XCTAssertEqual(e.kept, kept.kept, "a copy reads what its scope kept")
    }

    func testEachCopyStillHasItsOwn() throws {
        let s = try scene("""
        size = [400, 400]
        fps = 30
        end = 2
        bingo = \"\"\"
        let outer = polar(40, i * 90)
        let middle = [200, 200]
        \"\"\"

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        each = 4
        at = "= middle + outer"
        """)
        let got = centers(s).map { $0.map { ($0 * 1000).rounded() / 1000 } }
        XCTAssertEqual(got, [[240, 200], [200, 240], [160, 200], [200, 160]])
        let fireworks = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/fireworks.liven")
        XCTAssertNoThrow(try loadDrawing(scene: fireworks))
    }

    func testAUseKeepsItsOwn() throws {
        let member = """
        bingo = \"\"\"
        let out = $reach * 2
        let spot = [out, 0]
        \"\"\"

        [params]
        reach = 10

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = "= spot"
        """
        let s = try scene("""
        size = [400, 400]
        fps = 30
        end = 2

        [[shape]]
        cast-member = "hand"
        at = [0, 0]

        [[shape]]
        cast-member = "hand"
        at = [0, 100]
        with = { reach = 30 }

        [[shape]]
        cast-member = "hand"
        at = [0, 200]
        """, props: ["hand": member])
        XCTAssertEqual(centers(s), [[20, 0], [60, 100], [20, 200]])
    }

    func testUsesInTwoShotsKeepTheirOwnMarkers() throws {
        let member = """
        bingo = \"\"\"
        let when = mark
        \"\"\"

        [[shape]]
        kind = "disc"
        id = "dot"
        color = "blue"
        at = [0, 0]
        size = 60
        appear = { at = "= when" }
        """
        let s = try scene("""
        size = [400, 400]

        [beats]
        mark = 6

        [shot.o]
        kind = "camera"
        length = 2

        [shot.a]
        kind = "graphic"
        length = 3

          [[shot.a.shape]]
          cast-member = "blip"
          id = "b"
          at = [200, 200]

        [shot.c]
        kind = "graphic"
        length = 8

          [[shot.c.shape]]
          cast-member = "blip"
          id = "b"
          at = [200, 200]
        """, props: ["blip": member])
        func start(_ name: String) -> Double? {
            guard case .shape(let n)? = s.named[name], case .appear(let e) = s.actors[n].enter else { return nil }
            return e.at
        }
        XCTAssertEqual(start("a/b/dot"), 4, "the marker in the first shot's own time")
        XCTAssertEqual(start("c/b/dot"), 1, "the marker in the second shot's own time")
    }

    /// A step formula reads a kept `let` as its body gives it; and a `state` value cannot take a `let`'s name, so
    /// no state stands in for a `let` a kept value read.
    func testAStepFormulaReadsItsStateOverAKeptLet() throws {
        func movie(_ step: String, state: String = "heat = 0") -> String {
            """
            size = [400, 400]
            fps = 30
            end = 2
            bingo = \"\"\"
            let speed = 2
            let twice = speed * 2
            \"\"\"

            [[shape]]
            kind = "disc"
            id = "ball"
            color = "blue"
            at = [200, 200]
            size = 20
            physics = { gravity = [0, 0], state = { \(state) }, step = { heat = "\(step)" } }
            """
        }
        let kept = try scene(movie("= heat + twice * dt"))
        let written = try scene(movie("= heat + 4 * dt"))
        let a = try XCTUnwrap(kept.run(of: .named("ball"), key: "heat"))
        let b = try XCTUnwrap(written.run(of: .named("ball"), key: "heat"))
        XCTAssertEqual(a.values, b.values)
        XCTAssertNotEqual(a.values.last, .number(0))
        XCTAssertThrowsError(try scene(movie("= speed * dt", state: "speed = 0"))) { error in
            XCTAssertTrue("\(error)".contains("so a state value cannot take it"), "\(error)")
        }
    }
}
