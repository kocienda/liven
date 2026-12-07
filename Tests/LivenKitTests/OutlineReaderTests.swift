import XCTest
@testable import LivenKit

/// `along('name', f)`, `heading('name', f)` and `length('name')`: a point, a direction and a length read from a
/// shape's outline as it stands in the frame, in the space `at` answers in.
final class OutlineReaderTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let head = "size = [800, 600]\nfps = 30\nend = 4\n"

    /// A line from (100, 100) to (500, 100), a circle of radius 100 about (400, 300), and a path of two strokes, one
    /// above the other, each 100 long, in a box about (50, 50).
    let tracks = """

    [[shape]]
    kind = "line"
    id = "bar"
    from = [100, 100]
    to = [500, 100]
    stroke = "ink"

    [[shape]]
    kind = "disc"
    id = "ring"
    at = [400, 300]
    size = [200, 200]

    [[shape]]
    kind = "path"
    id = "two"
    at = [50, 50]
    size = [100, 100]
    d = "M 0 0 L 100 0 M 0 50 L 100 50"
    stroke = "ink"

    """

    func drawing(_ text: String, in folder: String = "/tmp") throws -> Drawing {
        try loadDrawing(text: text, at: URL(fileURLWithPath: folder).appendingPathComponent("outline-scene.liven"))
    }

    func refusal(_ make: () throws -> Any) -> String {
        do {
            _ = try make()
            return "no refusal"
        } catch {
            return "\(error)"
        }
    }

    /// A formula's value as `liven bingo --eval` prints it, read back as its numbers.
    func numbers(_ formula: String, _ d: Drawing, at t: Double = 1, thing: String? = nil) throws -> [Double] {
        let text = try ValueText.eval(formula, scene: d, at: t, thing: thing)
        let inner = text.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        return try inner.components(separatedBy: ",").map {
            try XCTUnwrap(Double($0.trimmingCharacters(in: .whitespaces)), "a number in `\(text)`")
        }
    }

    func assertNear(_ got: [Double], _ want: [Double], accuracy: Double = 1e-6, _ message: String = "", line: UInt = #line) {
        XCTAssertEqual(got.count, want.count, message, line: line)
        for (a, b) in zip(got, want) { XCTAssertEqual(a, b, accuracy: accuracy, message, line: line) }
    }

    func testALineIsReadAlongItsLength() throws {
        let d = try drawing(head + tracks)
        assertNear(try numbers("length('bar')", d), [400])
        assertNear(try numbers("along('bar', 0)", d), [100, 100])
        assertNear(try numbers("along('bar', 0.25)", d), [200, 100])
        assertNear(try numbers("along('bar', 1)", d), [500, 100])
        assertNear(try numbers("heading('bar', 0.5)", d), [0], "a line to the right heads at 0")
    }

    func testAnOpenOutlineIsHeldAtItsEnds() throws {
        let d = try drawing(head + tracks)
        assertNear(try numbers("along('bar', 1.5)", d), [500, 100], "past the end, at the end")
        assertNear(try numbers("along('bar', -2)", d), [100, 100], "before the start, at the start")
    }

    func testAClosedOutlineWraps() throws {
        let d = try drawing(head + tracks)
        assertNear(try numbers("length('ring')", d), [2 * Double.pi * 100], accuracy: 0.1)
        assertNear(try numbers("along('ring', 0)", d), [500, 300], accuracy: 1e-3, "a disc's outline starts at its right")
        assertNear(try numbers("along('ring', 0.25)", d), [400, 400], accuracy: 0.05, "and runs down first")
        assertNear(try numbers("along('ring', 1.25)", d), try numbers("along('ring', 0.25)", d), "a share past a turn wraps")
        assertNear(try numbers("along('ring', -0.25)", d), try numbers("along('ring', 0.75)", d), "and so does one before it")
        assertNear(try numbers("heading('ring', 0)", d), [90], accuracy: 1e-3, "heading down at its start, 90 down")
        assertNear(try numbers("heading('ring', 0.5)", d), [-90], accuracy: 0.5, "and up halfway round")
    }

    func testSubpathsAreRunEndToEndInTheOrderWritten() throws {
        let d = try drawing(head + tracks)
        assertNear(try numbers("length('two')", d), [200], "the jump between them is not run")
        assertNear(try numbers("along('two', 0.25)", d), [50, 0], "the first stroke's middle")
        assertNear(try numbers("along('two', 0.75)", d), [50, 50], "the second's middle")
        assertNear(try numbers("along('two', 1.5)", d), [100, 50], "open, so held at the second's end")
    }

    func testATiltedTrackIsReadAsItIsDrawn() throws {
        let d = try drawing(head + """

        [[shape]]
        kind = "path"
        id = "rail"
        at = [400, 300]
        size = [200, 10]
        tilt = 90
        d = "M 0 5 L 200 5"
        stroke = "ink"
        """)
        assertNear(try numbers("along('rail', 0)", d), [400, 200], "turned to run down the frame")
        assertNear(try numbers("along('rail', 1)", d), [400, 400])
        assertNear(try numbers("heading('rail', 0.5)", d), [90])
        assertNear(try numbers("length('rail')", d), [200])
    }

    func testATrackInAGroupIsReadInTheFrame() throws {
        let d = try drawing(head + """

        [group.carrier]
        at = [100, 50]
        scale = 2

        [[shape]]
        kind = "line"
        id = "rail"
        in = "carrier"
        from = [0, 0]
        to = [100, 0]
        stroke = "ink"
        """)
        assertNear(try numbers("along('rail', 0)", d), [100, 50])
        assertNear(try numbers("along('rail', 1)", d), [300, 50])
        assertNear(try numbers("length('rail')", d), [200], "its length as it is drawn, in px")
    }

    func testThePointIsInTheSpaceAtAnswersIn() throws {
        let d = try drawing(head + tracks + """

        [group.turned]
        at = [100, 0]
        tilt = 90

        [[shape]]
        kind = "disc"
        id = "rider"
        in = "turned"
        at = [0, 0]
        size = 10
        """)
        // The line's middle is its place, and its direction its tilt, read from inside a turned group.
        assertNear(try numbers("along('bar', 0.5)", d, thing: "rider"), try numbers("at('bar')", d, thing: "rider"))
        assertNear(try numbers("heading('bar', 0.5)", d, thing: "rider"), try numbers("tilt('bar')", d, thing: "rider"))
        assertNear(try numbers("along('bar', 0)", d, thing: "rider"), [100, 0])
    }

    func testAFormulaRidesAnOutline() throws {
        let d = try drawing(head + tracks + """

        [[shape]]
        kind = "disc"
        id = "rider"
        at = [0, 0]
        size = 10
        frame = { at = "= along('bar', t / 4)", tilt = "= heading('ring', t / 4)" }
        """)
        let s = try XCTUnwrap(d as? Scene)
        let n = try XCTUnwrap(s.actors.indices.first { s.label(.shape($0)) == "rider" })
        let p = try XCTUnwrap(s.framePose(s.actors[n], 2)?.0)
        XCTAssertEqual(p.x, 300, accuracy: 1e-6)
        XCTAssertEqual(p.y, 100, accuracy: 1e-6)
        XCTAssertEqual(p.tilt, -90, accuracy: 0.5, "half way round the ring, heading up")
    }

    func testAShapeInACastMemberIsReadByItsUseAndId() throws {
        let d = try drawing(head + """

        [[shape]]
        cast-member = "spinner"
        id = "looping"
        at = [340, 540]
        """, in: package.appendingPathComponent("Examples").path)
        assertNear(try numbers("along('looping/hub', 0)", d), [360, 540], accuracy: 1e-3)
        XCTAssertTrue(refusal { try self.numbers("length('looping')", d) }.contains("`looping` is a group or a cast member's use, which has no outline"))
    }

    func testANameWithNoOutlineIsRefusedWhenTheSceneIsRead() throws {
        let group = refusal { try self.drawing(self.head + """

        [group.box]
        at = [0, 0]

        [[shape]]
        kind = "disc"
        at = [0, 0]
        size = 10
        frame = { at = "= along('box', t)" }
        """) }
        XCTAssertEqual(group, "`shape[0].frame.at`: `along('box', …)`: `box` is a group or a cast member's use, which has no outline: a `path`, `rect`, `disc`, `text`, `line`, `arc`, `polygon` or `star` has one, and a shape inside a cast member's use is read as `<use>/<id>`")
        let symbol = refusal { try self.drawing(self.head + """

        [[shape]]
        kind = "symbol"
        id = "star-sign"
        name = "star"
        at = [100, 100]
        size = 40

        [[shape]]
        kind = "disc"
        at = [0, 0]
        size = 10
        frame = { tilt = "= heading('star-sign', 0)" }
        """) }
        XCTAssertTrue(symbol.contains("`star-sign` is a `symbol`, which has no outline"), symbol)
        let shape = refusal { try ValueText.eval("along('bar')", scene: try self.drawing(self.head + self.tracks), at: 1) }
        XCTAssertTrue(shape.contains("`along(name, f)` takes a thing's name in quotes, a share of its outline and at most a copy"), shape)
    }

    func testAFilesOwnFunctionOfTheNameWins() throws {
        let d = try drawing(head + "bingo = \"\"\"\nfn length(x) = x * 2\nfn along(a, b) = [a, b]\n\"\"\"\n" + tracks + """

        [[shape]]
        kind = "disc"
        id = "rider"
        at = [0, 0]
        size = 10
        frame = { at = "= along(length(3), 4)" }
        """)
        let s = try XCTUnwrap(d as? Scene)
        let n = try XCTUnwrap(s.actors.indices.first { s.label(.shape($0)) == "rider" })
        let p = try XCTUnwrap(s.framePose(s.actors[n], 1)?.0)
        XCTAssertEqual(p.x, 6)
        XCTAssertEqual(p.y, 4)
    }

    // MARK: - The readers' rules

    func pose(_ d: Drawing, _ id: String, at t: Double) throws -> Scene.Pose {
        let s = try XCTUnwrap(d as? Scene)
        let n = try XCTUnwrap(s.actors.indices.first { s.label(.shape($0)) == id }, "no `\(id)`")
        return try XCTUnwrap(s.framePose(s.actors[n], t)?.0)
    }

    /// Three rings of radius 50, copies of one disc, at x = 100, 300 and 500.
    let rings = """

    [[shape]]
    kind = "disc"
    id = "loop"
    each = 3
    at = "= [100 + i * 200, 300]"
    size = 100

    """

    func testACopyIsReadByNumber() throws {
        let d = try drawing(head + rings)
        assertNear(try numbers("along('loop', 0, 1)", d), [350, 300], accuracy: 1e-3, "copy 1's outline")
        assertNear(try numbers("length('loop', 2)", d), [Double.pi * 100], accuracy: 0.1)
        let past = refusal { try self.drawing(self.head + self.rings + "\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 10\nframe = { at = \"= along('loop', 0, 3)\" }\n") }
        XCTAssertTrue(past.contains("`loop` has 3 copies, 0 to 2, not 3"), past)
        let late = refusal { try self.drawing(self.head + self.rings + "\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 10\nframe = { at = \"= along('loop', 0, t)\" }\n") }
        XCTAssertTrue(late.contains("the copy `along` reads is worked out when the file is read"), late)
    }

    func testATotalReachesEachCopy() throws {
        let d = try drawing(head + rings + """

        [[shape]]
        kind = "disc"
        id = "middle"
        at = [0, 0]
        size = 10
        frame = { at = "= sum(k, 3, along('loop', 0.5, k)) / 3" }
        """)
        let p = try pose(d, "middle", at: 1)
        XCTAssertEqual(p.x, 250, accuracy: 1e-3, "the mean of each ring's leftmost point")
        XCTAssertEqual(p.y, 300, accuracy: 0.05)
        // A copy that reads every copy's outline, its own among them, reads itself.
        let itself = refusal { try self.drawing(self.head + """

        [[shape]]
        kind = "disc"
        id = "loop"
        each = 3
        at = [0, 0]
        size = 100
        frame = { at = "= sum(k, 3, along('loop', 0, k)) * 0 + [i * 200, 300]" }
        """) }
        XCTAssertTrue(itself.contains("a thing cannot read itself"), itself)
    }

    func testAMomentReadsTheOutlineAsItStoodThen() throws {
        // A track that morphs from a short line to a long one over the first two seconds.
        let d = try drawing(head + """

        [[shape]]
        kind = "path"
        id = "grow"
        at = [400, 300]
        size = [200, 10]
        d = "M 0 5 L 100 5"
        stroke = "ink"
        move = { at = 0, dur = 2, d = "M 0 5 L 200 5", ease = "linear" }
        """)
        let then = try numbers("along('grow', 1)", d, at: 1)
        XCTAssertNotEqual(then, try numbers("along('grow', 1)", d, at: 3), "the track has moved on")
        assertNear(try numbers("ago(2, along('grow', 1))", d, at: 3), then)
        assertNear(try numbers("at_time(1, length('grow'))", d, at: 3), try numbers("length('grow')", d, at: 1))
    }

    func testAClockAboveTheReaderOrTheTrackIsHandledAsForAt() throws {
        // The rider runs on a loop of one second, so its `t` is its own; the track it reads is read at the scene's time.
        let rider = try drawing(head + tracks + """

        [group.lap]
        at = [0, 0]
        clock = { mode = "loop", span = 1 }

        [[shape]]
        kind = "disc"
        id = "rider"
        in = "lap"
        at = [0, 0]
        size = 10
        frame = { at = "= along('bar', t)" }
        """)
        XCTAssertEqual(try pose(rider, "rider", at: 1.25).x, 200, accuracy: 1e-6, "a quarter of the way along on its second pass")
        XCTAssertEqual(try pose(rider, "rider", at: 1.25).y, 100, accuracy: 1e-6)
        // A track that slides 100 px right on a loop of one second is read where it is drawn now, across the seam.
        let track = try drawing(head + """

        [group.slide]
        at = [0, 0]
        clock = { mode = "loop", span = 1 }

        [[shape]]
        kind = "line"
        id = "rail"
        in = "slide"
        from = [100, 100]
        to = [300, 100]
        stroke = "ink"
        move = { at = 0, dur = 1, to = [300, 100], ease = "linear" }

        [[shape]]
        kind = "disc"
        id = "reader"
        at = [0, 0]
        size = 10
        frame = { at = "= along('rail', 0.5)" }
        """)
        for t in [0.5, 0.98, 1.3] {
            let drawn = try pose(track, "rail", at: t), read = try pose(track, "reader", at: t)
            XCTAssertEqual(read.x, drawn.x, accuracy: 1e-6, "t = \(t)")
            XCTAssertEqual(read.y, drawn.y, accuracy: 1e-6, "t = \(t)")
        }
    }

    func testALoopThroughAnOutlineReadIsRefused() throws {
        let two = refusal { try self.drawing(self.head + self.tracks + """

        [[shape]]
        kind = "disc"
        id = "a"
        at = [0, 0]
        size = 10
        frame = { at = "= along('b', t)" }

        [[shape]]
        kind = "disc"
        id = "b"
        at = [0, 0]
        size = 40
        frame = { at = "= at('a') + [100, 0]" }
        """) }
        XCTAssertTrue(two.contains("`a` reads `b`, which reads `a`: a thing cannot read itself, through others or not"), two)
        let op = refusal { try self.drawing(self.head + """

        [[shape]]
        kind = "disc"
        id = "a"
        at = [0, 0]
        size = 40
        frame = { at = "= pose + along('both', 0) * 0" }

        [[shape]]
        kind = "disc"
        id = "c"
        at = [20, 0]
        size = 40

        [[shape]]
        kind = "path"
        id = "both"
        op = "union"
        of = ["a", "c"]
        color = "red"
        """) }
        XCTAssertTrue(op.contains("`a` reads `both`, which is built from `a`"), op)
        let own = refusal { try self.drawing(self.head + "\n[[shape]]\nkind = \"disc\"\nid = \"me\"\nat = [0, 0]\nsize = 40\nframe = { tilt = \"= heading('me', 0)\" }\n") }
        XCTAssertTrue(own.contains("`me` reads `me`: a thing cannot read itself"), own)
    }

    // MARK: The example

    /// A value of a run as its numbers.
    func values(_ v: Bingo.Value?) -> [Double] {
        switch v {
        case .number(let n)?: return [n]
        case .point(let x, let y)?: return [x, y]
        case .point3(let x, let y, let z)?: return [x, y, z]
        case .word?, .list?, .turn?, .transform?: return []
        case nil: return []
        }
    }

    /// `Examples/ride.liven`: the square rides the ring a turn in four seconds facing along it, the dot rides the
    /// rail at 120 px a second and stops at its end, and the triangle rides the ring by the bare formulas half a turn
    /// on; each one's run is where its readers put it.
    func testTheRideExamplesRuns() throws {
        let s = try loadDrawing(scene: package.appendingPathComponent("Examples/ride.liven"))
        let rider = try XCTUnwrap(s.run(of: .named("rider"), key: "at"))
        let facing = try XCTUnwrap(s.run(of: .named("rider"), key: "tilt"))
        // The ring, radius 320 about (540, 460), starts at its right and runs clockwise down the frame.
        assertNear(values(rider.value(at: 0)), [860, 460], accuracy: 1e-3)
        assertNear(values(rider.value(at: 1)), [540, 780], accuracy: 1e-3)
        assertNear(values(rider.value(at: 4)), [860, 460], accuracy: 1e-3, "a closed track goes round")
        assertNear(values(facing.value(at: 0)), [90], accuracy: 1e-3)
        assertNear(values(facing.value(at: 1.5)), [-135], accuracy: 1e-3, "climbing up and to the left")
        let runner = try XCTUnwrap(s.run(of: .named("runner"), key: "at"))
        assertNear(values(runner.value(at: 2)), [380, 960], accuracy: 1e-6)
        assertNear(values(runner.value(at: 7)), [940, 960], accuracy: 1e-6, "an open track stops at its end")
        assertNear(values(runner.value(at: 8)), [940, 960], accuracy: 1e-6)
        let chaser = try XCTUnwrap(s.run(of: .named("chaser"), key: "at"))
        let turned = try XCTUnwrap(s.run(of: .named("chaser"), key: "tilt"))
        assertNear(values(chaser.value(at: 0)), [220, 460], accuracy: 1e-3)
        assertNear(values(turned.value(at: 0)), [-90], accuracy: 1e-3, "a heading is an angle as `angle` gives it, from -180 to 180")
        for k in [0, 30, 95, 150] {
            let t = Double(k) / 30
            let back = try XCTUnwrap(s.run(of: .named("rider"), key: "at")).value(at: t + 2)
            assertNear(values(chaser.value(at: t)), values(back), accuracy: 1e-3, "half a turn on is two seconds on, at frame \(k)")
        }
    }

    /// Each rider has a course, where its run has it at every frame; the ring and the rail, which nothing moves, have
    /// none.
    func testTheRideExamplesCourses() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/ride.liven")) as? Scene)
        let g = s.guides(at: 2)
        XCTAssertEqual(g.courses.map(\.address), ["shape[2]", "shape[3]", "shape[4]"])
        for (course, name) in zip(g.courses, ["rider", "runner", "chaser"]) {
            let run = try XCTUnwrap(s.run(of: .named(name), key: "at"))
            XCTAssertEqual(course.points.count, s.frames)
            XCTAssertEqual(course.ticks, s.frames, "\(name) is in the frame throughout")
            for k in 0..<s.frames {
                let p = try XCTUnwrap(course.points[k])
                assertNear([p.x, p.y], values(run.values[k]), accuracy: 1e-9, "\(name) at frame \(k)")
            }
        }
        XCTAssertEqual(s.courses("shape[0]", at: 2), [])
        XCTAssertEqual(s.courses("shape[1]", at: 2), [])
    }

    func testTheBakeReadsNoOutlineWorkedOutFromTheSimulation() throws {
        let framed = refusal { try self.drawing(self.head + """

        [[shape]]
        kind = "disc"
        id = "ball"
        at = [0, 0]
        size = 20
        physics = { from = 0, step = { place = "= along('ring', t)" } }

        [[shape]]
        kind = "disc"
        id = "ring"
        at = [0, 0]
        size = 200
        frame = { at = "= at('ball')" }
        """) }
        XCTAssertTrue(framed.contains("`ball` is simulated and reads `ring`, whose pose is worked out from the simulation (`ring` reads `ball`)"), framed)
        // A track moved by its acts alone may be read by the bake.
        XCTAssertNoThrow(try drawing(head + tracks + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\nat = [0, 0]\nsize = 20\nphysics = { from = 0, step = { place = \"= along('ring', t)\" } }\n"))
    }
}
