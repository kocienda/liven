import XCTest
@testable import LivenKit

/// The stretches of a movie in which its picture may change (`ChangeSpans`), the quiet spans between them, and the
/// frame keys that say which frames share a picture: every frame drawn at its span's first frame is the frame drawn
/// alone.
final class ChangeSpanTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ body: String, top: String = "", end: Double = 4, fps: Double = 10, style: String = "neomod") throws -> Scene {
        let text = "size = [400, 300]\nfps = \(fps)\nend = \(end)\n\(top)\n[style]\nname = \"\(style)\"\n" + body
        return try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func rect(_ keys: String = "") -> String {
        "\n[[shape]]\nkind = \"rect\"\ncolor = \"#ff0000\"\nshadow = false\nat = [100, 100]\nsize = [40, 40]\n\(keys)\n"
    }

    func disc(_ keys: String = "", in group: String = "g") -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nshadow = false\nsize = 10\nat = [0, 0]\nin = \"\(group)\"\n\(keys)\n"
    }

    func assertStirs(_ s: Scene, _ expected: [ClosedRange<Double>], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(s.changeSpans.whole, "stirs the whole movie", file: file, line: line)
        XCTAssertEqual(s.changeSpans.stirs.count, expected.count, "\(s.changeSpans.stirs)", file: file, line: line)
        for (a, b) in zip(s.changeSpans.stirs, expected) {
            XCTAssertEqual(a.lowerBound, b.lowerBound, accuracy: 1e-9, file: file, line: line)
            XCTAssertEqual(a.upperBound, b.upperBound, accuracy: 1e-9, file: file, line: line)
        }
    }

    func assertWhole(_ s: Scene, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(s.changeSpans.whole, file: file, line: line)
        XCTAssertEqual(s.frameKeys, Array(0..<s.frames), file: file, line: line)
    }

    func testAMovieOfRestingShapesHasOnePicture() throws {
        let s = try scene(rect(), end: 2)
        XCTAssertTrue(s.isStill)
        XCTAssertTrue(s.changeSpans.stirs.isEmpty)
        XCTAssertFalse(s.changeSpans.whole)
        XCTAssertEqual(s.frameKeys, Array(repeating: 0, count: s.frames))
        XCTAssertFalse(s.summary.contains { $0.hasPrefix("pictures:") })
    }

    func testAMoveIsItsOwnStretchAndTheQuietBeforeAndAfterShare() throws {
        let s = try scene(rect("move = { at = 1, dur = 1, to = [300, 100] }"))
        assertStirs(s, [1...2])
        XCTAssertEqual(s.frames, 41)
        // Frame 10 at 1.0 s and frame 20 at 2.0 s touch the stir, so they are their own.
        XCTAssertEqual(s.frameKeys, Array(repeating: 0, count: 10) + Array(10...20) + Array(repeating: 21, count: 20))
        XCTAssertTrue(s.summary.contains("pictures: 13 in 41 frames"), "\(s.summary)")
        XCTAssertEqual(s.changeSpans.span(at: 0.5), 0)
        XCTAssertNil(s.changeSpans.span(at: 1))
        XCTAssertNil(s.changeSpans.span(at: 1.5))
        XCTAssertNil(s.changeSpans.span(at: 2))
        XCTAssertEqual(s.changeSpans.span(at: 3), 1)
    }

    func testEachActGivesItsStretch() throws {
        // An appearance draws nothing until 0.3 of its `dur` is gone, so its picture first changes there.
        assertStirs(try scene(rect("appear = { at = 1, dur = 0.02 }")), [1.006...1.024])
        assertStirs(try scene(rect("blink = { at = 1, off = 0.4, on = 0.5, count = 3 }")), [1...3.2])
        assertStirs(try scene("\n[[shape]]\nkind = \"text\"\ncolor = \"#000000\"\nat = [100, 100]\nsize = [200, 40]\ntext = \"abcd\"\ntype = { at = 1, cps = 10 }\n"), [1...1.3])
        assertStirs(try scene(rect("stroke = \"#000000\"\nstroke_width = 2\ndraw = { at = 1, dur = 0.5 }")), [1...1.5])
        assertStirs(try scene(rect("accent = { at = 1, dur = 0.5, scale = 1.2 }")), [1...1.5])
        assertStirs(try scene(rect("exit = { at = 1, dur = 0.5 }")), [1...1.5])
        // A tuck that lights its cell: the tuck, the light coming up as it arrives, and every light going out.
        assertStirs(try scene(rect("tuck = { cell = [120, 105, 160, 90], at = 1, dur = 0.5, light = true }")), [1...1.5, 1.52...1.82])
    }

    /// The frames of an appearance before anything of it is drawn are the frames before it began, byte for byte.
    func testAnAppearanceSharesItsUndrawnStartWithTheQuietBefore() throws {
        let s = try scene("\n[group.page]\nat = [0, 0]\nappear = { at = 1, dur = 0.5 }\n" + rect() + rect("in = \"page\"\nopacity = 0.5"))
        XCTAssertEqual(Array(s.frameKeys[0...11]), Array(repeating: 0, count: 12))
        XCTAssertEqual(s.frameKeys[12], 12)
        let start = try XCTUnwrap(s.image(at: 0, panels: []).dataProvider?.data) as Data
        for f in [10, 11] {
            XCTAssertEqual(try XCTUnwrap(s.image(at: Double(f) / 10, panels: []).dataProvider?.data) as Data, start, "frame \(f)")
        }
    }

    func testAStaggerTakesEachCopyItsOwnStretch() throws {
        let s = try scene(rect("each = 2\nmove = { at = 1, dur = 0.5, stagger = 1, to = [300, 100] }"))
        assertStirs(s, [1...1.5, 2...2.5])
    }

    func testAOnceClockTakesItsThingsOutToTheMoviesTime() throws {
        let s = try scene("\n[group.g]\nat = [200, 150]\nclock = { start = 2 }\n" + disc("move = { at = 0, dur = 1, to = [50, 0] }"))
        assertStirs(s, [2...3])
        let fast = try scene("\n[group.g]\nat = [200, 150]\nclock = { start = 1, speed = 2 }\n" + disc("move = { at = 0, dur = 1, to = [50, 0] }"))
        assertStirs(fast, [1...1.5])
    }

    func testAClockThatRepeatsOrIsAFormulaStirsTheWholeMovie() throws {
        assertWhole(try scene("\n[group.g]\nat = [200, 150]\nclock = { mode = \"loop\", span = 1 }\n" + disc("move = { at = 0, dur = 1, to = [50, 0] }")))
        assertWhole(try scene("\n[group.g]\nat = [200, 150]\nclock = { mode = \"ping-pong\", span = 1 }\n" + disc("move = { at = 0, dur = 1, to = [50, 0] }")))
        assertWhole(try scene("\n[group.g]\nat = [200, 150]\nclock = \"= t * 2\"\n" + disc("move = { at = 0, dur = 1, to = [50, 0] }")))
    }

    func testWhatCannotBeBoundedStirsTheWholeMovie() throws {
        // A formula that reads the time.
        assertWhole(try scene(rect("frame = { at = \"= [100 + t * 10, 100]\" }")))
        // A simulation.
        assertWhole(try scene("\n[group.g]\nat = [200, 150]\n" + disc("physics = { gravity = [0, 100] }")))
        // A kind that moves while it stands.
        assertWhole(try scene("\n[[shape]]\nkind = \"wave\"\nsize = 100\nat = [200, 150]\n"))
        // An echo.
        assertWhole(try scene(rect("echo = { count = 2 }\nmove = { at = 1, dur = 1, to = [300, 100] }")))
        // A move along another shape.
        let track = "\n[[shape]]\nkind = \"path\"\nid = \"track\"\nd = \"M 0 0 L 100 0\"\nbox = [100, 10]\nsize = [100, 10]\nat = [200, 150]\nstroke = \"#000000\"\nhide = true\n"
        assertWhole(try scene(track + rect("move = { at = 1, dur = 1, along = \"track\" }")))
    }

    /// A path built by `op` stands where its operands are in the frame: it stirs where an operand, or a group above
    /// one, does, and with them at rest it stirs nothing.
    func testAPathBuiltByOpStirsWhereItsOperandsDo() throws {
        func operands(_ a: String = "", group: String = "") -> String {
            "\n[group.h]\nat = [0, 0]\n\(group)\n\n[[shape]]\nkind = \"rect\"\nid = \"a\"\nat = [100, 100]\nsize = [40, 40]\nhide = true\nin = \"h\"\n\(a)\n\n[[shape]]\nkind = \"rect\"\nid = \"b\"\nat = [120, 100]\nsize = [40, 40]\nhide = true\n"
        }
        let made = "\n[[shape]]\nkind = \"path\"\nid = \"made\"\nop = \"union\"\nof = [\"a\", \"b\"]\ncolor = \"#ff0000\"\n"
        let resting = try scene(operands() + made + rect("move = { at = 3, dur = 0.5, to = [300, 100] }"))
        assertStirs(resting, [3...3.5])
        let path = try XCTUnwrap(resting.actors.first { $0.kind == "path" })
        XCTAssertEqual(try XCTUnwrap(resting.stirs(of: path)), [])
        let moved = try scene(operands("move = { at = 1, dur = 1, to = [200, 100] }") + made)
        XCTAssertEqual(try XCTUnwrap(moved.stirs(of: try XCTUnwrap(moved.actors.first { $0.kind == "path" }))), [1...2])
        let carried = try scene(operands(group: "move = { at = 2, dur = 0.5, to = [50, 0] }") + made)
        XCTAssertEqual(try XCTUnwrap(carried.stirs(of: try XCTUnwrap(carried.actors.first { $0.kind == "path" }))), [2...2.5])
        let looped = try scene("\n[group.l]\nat = [0, 0]\nclock = { mode = \"loop\", span = 1 }\n\n[group.h]\nat = [0, 0]\nin = \"l\"\nmove = { at = 0, dur = 1, to = [50, 0] }\n\n[[shape]]\nkind = \"rect\"\nid = \"a\"\nat = [100, 100]\nsize = [40, 40]\nhide = true\nin = \"h\"\n\n[[shape]]\nkind = \"rect\"\nid = \"b\"\nat = [120, 100]\nsize = [40, 40]\nhide = true\n" + made)
        XCTAssertNil(looped.stirs(of: try XCTUnwrap(looped.actors.first { $0.kind == "path" })))
    }

    /// A formula that reads another thing, and not the clock, stirs where that thing does, and where a group above the
    /// reader does: a reader of a resting thing stirs nothing, and one that reads the time as well stirs the whole movie.
    func testAReaderStirsWhereWhatItReadsDoes() throws {
        let reader = "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nshadow = false\nsize = 10\nat = [50, 50]\nframe = { tilt = \"= tilt('mover')\" }\n"
        let moved = try scene(rect("id = \"mover\"\nmove = { at = 1, dur = 1, tilt = 90 }") + reader)
        let follower = try XCTUnwrap(moved.actors.first { $0.kind == "disc" })
        XCTAssertEqual(try XCTUnwrap(moved.stirs(of: follower)), [1...2])
        assertStirs(moved, [1...2])
        let resting = try scene(rect("id = \"mover\"") + reader)
        XCTAssertEqual(try XCTUnwrap(resting.stirs(of: try XCTUnwrap(resting.actors.first { $0.kind == "disc" }))), [])
        assertStirs(resting, [])
        let carried = try scene("\n[group.g]\nat = [200, 150]\nmove = { at = 2, dur = 0.5, to = [50, 0] }\n" + rect("id = \"mover\"")
                                + disc("frame = { tilt = \"= tilt('mover')\" }"))
        let inGroup = try XCTUnwrap(carried.actors.first { $0.kind == "disc" })
        XCTAssertEqual(try XCTUnwrap(carried.stirs(of: inGroup)), [2...2.5])
        assertWhole(try scene(rect("id = \"mover\"") + "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nshadow = false\nsize = 10\nat = [50, 50]\nframe = { tilt = \"= tilt('mover') + t\" }\n"))
    }

    func testAStillFormulaStirsNothingOfItsOwn() throws {
        let s = try scene(rect("frame = { at = \"= pose + [5, 0]\" }\nmove = { at = 1, dur = 1, to = [300, 100] }"))
        assertStirs(s, [1...2])
    }

    func testAGroundThatClearsStirsWhileItClears() throws {
        let s = try scene(rect(), top: "clear = 1\n")
        assertStirs(s, [1...(1 + s.env.style.motion.clear)])
    }

    func testAHandThatBendsWhatMovesStirsAFrameLonger() throws {
        let plain = try scene(rect("move = { at = 1, dur = 1, to = [300, 100] }"), style: "neomod")
        let tooled = try scene(rect("move = { at = 1, dur = 1, to = [300, 100] }"), style: TooledPreset.name)
        XCTAssertEqual(plain.env.style.drawing.wobble, 0)
        XCTAssertGreaterThan(tooled.env.style.drawing.wobble, 0)
        assertStirs(plain, [1...2])
        assertStirs(tooled, [1...2.1])
    }

    func testEachShotsFirstFrameStartsANewPicture() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/shots.liven")) as? Scene)
        let ranges = try XCTUnwrap(s.shotFrames)
        for r in ranges where !r.isEmpty && r.lowerBound > 0 {
            XCTAssertEqual(s.frameKeys[r.lowerBound], r.lowerBound, "the shot starting at frame \(r.lowerBound)")
        }
    }

    func testTheSpansOfStirsThatTouchAreMerged() {
        let spans = ChangeSpans(stirs: [2...3, 0...1, 1...1.5, 5...5], whole: false)
        XCTAssertEqual(spans.stirs, [0...1.5, 2...3, 5...5])
        XCTAssertEqual(spans.span(at: -1), 0)
        XCTAssertEqual(spans.span(at: 1.7), 1)
        XCTAssertEqual(spans.span(at: 4), 2)
        XCTAssertNil(spans.span(at: 5))
        XCTAssertEqual(spans.span(at: 6), 3)
        XCTAssertTrue(ChangeSpans(stirs: [-Double.infinity...Double.infinity], whole: false).whole)
        XCTAssertEqual(ChangeSpans.unknown.frameKeys(fps: 10, count: 3), [0, 1, 2])
    }

    /// The examples the frame sweep reads: every frame drawn at its span's first frame is the frame drawn alone.
    static let sweep = ["bounce.liven", "fireworks.liven", "chirp.toml", "beads.liven", "spinner.liven", "walk.liven", "chart.liven", "leaderboard.liven", "narration.liven", "tooled.liven", "neomod.liven", "wobble.liven", "corners.liven", "ride.liven", "words.liven", "frame-keys.liven", "animals.liven", "flora.liven", "garden.liven",
                        "hello.toml", "shots.liven", "silent.liven", "shot-kinds.liven", "rig.liven", "expressions.liven", "layers.liven", "states-diagram.liven", "behaviors.liven", "behaviors-physics.liven", "handback.liven", "spring.liven", "flock.liven", "nudge.liven", "pinwheels.liven", "series/show.liven"]

    func testEveryFrameIsTheFrameAtItsSpansStart() throws {
        var compared = 0
        for name in Self.sweep {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples").appendingPathComponent(name))
            let keys = drawing.frameKeys
            XCTAssertEqual(keys.count, drawing.frames, name)
            let step = max(1, drawing.frames / 24)
            for f in stride(from: 0, to: drawing.frames, by: step) where keys[f] != f {
                let fps = drawing.env.fps
                let alone = try XCTUnwrap(drawing.image(at: Double(f) / fps, panels: []).dataProvider?.data) as Data
                let kept = try XCTUnwrap(drawing.image(at: Double(keys[f]) / fps, panels: []).dataProvider?.data) as Data
                XCTAssertEqual(alone, kept, "\(name): frame \(f) is not frame \(keys[f])")
                compared += 1
            }
        }
        XCTAssertGreaterThan(compared, 0)
    }
}
