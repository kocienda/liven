import XCTest
@testable import LivenKit

/// A group's or a cast member use's `clock`: how it is read and refused, the local time it gives by mode, its maps back to
/// the outer time, and the span it takes from what is inside when none is written.
final class ClockTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/clock-scene.toml")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-clock-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, end: Double? = 2) throws -> Scene {
        let head = "size = [1080, 1080]\nfps = 30\n" + (end.map { "end = \($0)\n" } ?? "")
        guard let s = try loadDrawing(text: head + text, at: url) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String, end: Double? = 2, line: UInt = #line) -> String {
        do {
            _ = try scene(text, end: end)
            XCTFail("not refused", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// `text` written as a `.liven` in the scratch folder beside `props/` holding `props`, and drawn.
    func scene(_ text: String, props: [String: String]) throws -> Scene {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(("size = [1080, 1080]\nfps = 30\nend = 2\n" + text).utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func group(_ s: Scene, _ name: String) throws -> Scene.Actor {
        try XCTUnwrap(s.groups.first { $0.name == name }, "no group \(name)")
    }

    /// A blue disc 10 across in the group `g`, with `keys`.
    func disc(_ keys: String = "", in group: String = "g") -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nsize = 10\nat = [0, 0]\nin = \"\(group)\"\n\(keys)\n"
    }

    func clock(_ mode: Clock.Mode = .once, start: Double = 0, span: Double? = nil, count: Int? = nil, speed: Double = 1) -> Clock {
        Clock(mode: mode, start: start, span: span, count: count, speed: speed, path: "group.g")
    }

    func testLocalTimeByMode() {
        // once: unbounded on both sides, so a cast member's run-up before `start` plays.
        let once = clock(start: 1)
        XCTAssertEqual(once.local(0.5), -0.5)
        XCTAssertEqual(once.local(2.5), 1.5)
        // hold: as once, then the last moment.
        let hold = clock(.hold, start: 1, span: 2)
        XCTAssertEqual(hold.local(0.5), -0.5)
        XCTAssertEqual(hold.local(2), 1)
        XCTAssertEqual(hold.local(5), 2)
        // loop: the run-up as once, then each pass from 0; on a boundary the next pass has begun.
        let loop = clock(.loop, start: 1, span: 2)
        XCTAssertEqual(loop.local(0.5), -0.5)
        XCTAssertEqual(loop.local(2), 1)
        XCTAssertEqual(loop.local(3), 0)
        XCTAssertEqual(loop.local(4.5), 1.5)
        XCTAssertEqual(loop.local(101.5), 0.5)
        let twice = clock(.loop, start: 1, span: 2, count: 2)
        XCTAssertEqual(twice.local(4.5), 1.5)
        XCTAssertEqual(twice.local(5.5), 2, "after the last pass it holds the pass's end")
        // ping-pong: each leg a pass, the odd ones back.
        let pp = clock(.pingPong, span: 1)
        XCTAssertEqual(pp.local(0.25), 0.25)
        XCTAssertEqual(pp.local(1.25), 0.75)
        XCTAssertEqual(pp.local(2.25), 0.25)
        XCTAssertEqual(clock(.pingPong, span: 1, count: 2).local(3), 0, "an even count ends on a back leg, at 0")
        XCTAssertEqual(clock(.pingPong, span: 1, count: 3).local(3.5), 1, "an odd count ends on a forward leg, at the span")
        XCTAssertEqual(clock(.pingPong, span: 1, count: 3).local(1.5), 0.5)
        // speed
        XCTAssertEqual(clock(start: 1, speed: 2).local(1.5), 1)
        let back = clock(span: 2, speed: -1)
        XCTAssertEqual(back.local(0), 2)
        XCTAssertEqual(back.local(0.5), 1.5)
        XCTAssertEqual(clock(.loop, span: 1, speed: -1).local(0.25), 0.75)
        XCTAssertEqual(clock(.loop, span: 1, speed: -1).local(1.25), 0.75)
        let still = clock(start: 1, speed: 0)
        XCTAssertEqual(still.local(5), 0)
        XCTAssertEqual(still.local(-3), 0)
        // A forward clock of speed 1 gives the outer time less its start, bit for bit.
        for t in stride(from: 0.0, through: 3, by: 1.0 / 30) { XCTAssertEqual(clock(start: 0.9).local(t), t - 0.9) }
    }

    func testFirstPassAndForGood() {
        let fast = clock(start: 1, speed: 2)
        XCTAssertEqual(fast.firstPass(1), 1.5)
        XCTAssertEqual(fast.forGood(1), 1.5)
        XCTAssertEqual(fast.forGood(.infinity), .infinity)
        let back = clock(start: 1, span: 2, speed: -1)
        XCTAssertEqual(back.firstPass(0.5), 2.5)
        XCTAssertEqual(back.forGood(0.5), .infinity, "backward never leaves for good")
        XCTAssertNil(clock(speed: 0).firstPass(1))
        XCTAssertEqual(clock(speed: 0).forGood(1), .infinity)
        let hold = clock(.hold, start: 1, span: 2)
        XCTAssertEqual(hold.forGood(1), 2)
        XCTAssertEqual(hold.forGood(3), .infinity, "a leaving past the span is never reached")
        XCTAssertEqual(clock(.loop, span: 1).forGood(0.5), .infinity, "a loop with no count never ends")
        XCTAssertEqual(clock(.loop, span: 1, count: 3).forGood(0.5), 2.5)
        XCTAssertEqual(clock(.pingPong, span: 1, count: 2).forGood(0.5), .infinity, "the last leg runs back")
        XCTAssertEqual(clock(.pingPong, span: 1, count: 3).forGood(0.5), 2.5)
        let fast2 = try! XCTUnwrap(fast.linear)
        XCTAssertEqual(fast2.rate, 2)
        XCTAssertEqual(fast2.offset, -2)
        let backLine = try! XCTUnwrap(back.linear)
        XCTAssertEqual(backLine.rate * 1 + backLine.offset, 2, "at its start a backward clock stands at the span")
        XCTAssertEqual(backLine.rate * 2.5 + backLine.offset, back.local(2.5))
        XCTAssertNil(clock(speed: 0).linear)
    }

    func testClockRefusals() {
        XCTAssertTrue(refusal(disc("clock = { start = 1 }", in: "g") + "\n[group.g]\nat = [540, 540]\n")
            .contains("a shape takes no `clock`; put it in a group of one"))
        func group(_ clock: String) -> String { "\n[group.g]\nat = [540, 540]\nclock = \(clock)\n" + disc("move = { at = 0, dur = 1, to = [100, 0] }") }
        XCTAssertTrue(refusal(group("{ begin = 1 }")).contains("`group.g.clock.begin` is not a key here"))
        XCTAssertTrue(refusal(group("{ mode = \"bounce\" }")).contains("it is once, loop, ping-pong or hold"))
        XCTAssertTrue(refusal(group("{ count = 2 }")).contains("`group.g.clock.count` is for `loop` and `ping-pong`; a `once` or a `hold` plays one pass"))
        XCTAssertTrue(refusal(group("{ mode = \"hold\", count = 2 }")).contains("is for `loop` and `ping-pong`"))
        XCTAssertTrue(refusal(group("{ mode = \"loop\", count = 0 }")).contains("is a whole number, at least 1"))
        XCTAssertTrue(refusal(group("{ mode = \"loop\", count = 1.5 }")).contains("is a whole number, at least 1"))
        XCTAssertTrue(refusal(group("{ span = 0 }")).contains("`group.g.clock.span` is a time of at least 0.001, the local seconds one pass plays"))
        XCTAssertTrue(refusal(group("5")).contains("`group.g.clock` is 5: it is a table of `start`, `span`, `mode`, `count` and `speed`"))
        XCTAssertTrue(refusal("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\" }\n" + disc())
            .contains("`group.g.clock` needs `span`: nothing inside has an act that ends, so there is no pass to repeat"))
        XCTAssertTrue(refusal("\n[group.g]\nat = [540, 540]\nclock = { speed = -1 }\n" + disc()).contains("needs `span`"))
        let thing = "`group.g.clock` is `%@`: a clock reads `t` and the file's names, never a thing"
        for f in ["= at('d')", "= pose", "= ago(0.1, t)"] {
            let text = "\n[group.g]\nat = [540, 540]\nclock = \"\(f)\"\n" + disc("id = \"d\"\nmove = { at = 0, dur = 1, to = [100, 0] }")
            XCTAssertTrue(refusal(text).contains(String(format: thing, f)), f)
        }
        XCTAssertTrue(refusal("\n[group.g]\nat = [540, 540]\nclock = \"= [t, t]\"\n" + disc("move = { at = 0, dur = 1, to = [100, 0] }"))
            .contains("`group.g.clock` is `= [t, t]`: it gives"))
    }

    func testDefaultSpan() throws {
        let inside = disc("move = { at = 0, dur = 0.8, to = [100, 0] }") + disc("appear = { at = 0.2, dur = 0.5 }")
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\" }\n" + inside)
        XCTAssertEqual(try group(s, "g").clock?.span ?? 0, 0.8, accuracy: 1e-12)
        XCTAssertTrue(s.summary.contains { $0.contains("group g (clock loop from 0.00 s, span 0.80 s)") }, "\(s.summary)")
        // A clocked `once` inside adds its finish, in the outer group's time.
        let nested = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\" }\n" + inside
            + "\n[group.h]\nat = [0, 0]\nin = \"g\"\nclock = { start = 0.5 }\n" + disc("move = { at = 0, dur = 1, to = [100, 0] }", in: "h"))
        XCTAssertEqual(try group(nested, "h").clock?.span ?? 0, 1, accuracy: 1e-12)
        XCTAssertEqual(try group(nested, "g").clock?.span ?? 0, 1.5, accuracy: 1e-12)
        // What runs on a clock knows it, and how fast.
        XCTAssertFalse(try group(nested, "g").underClock)
        XCTAssertTrue(try group(nested, "h").underClock)
        XCTAssertTrue(nested.actors.allSatisfy(\.underClock))
        let fast = try scene("\n[group.g]\nat = [540, 540]\nclock = { speed = 2 }\n\n[group.h]\nat = [0, 0]\nin = \"g\"\nclock = { speed = 3 }\n" + disc("move = { at = 0, dur = 1, to = [100, 0] }", in: "h"))
        XCTAssertEqual(fast.actors[0].pace, 6)
        XCTAssertEqual(try group(fast, "h").pace, 2)
        // A written span stands.
        let written = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\", span = 3 }\n" + inside)
        XCTAssertEqual(try group(written, "g").clock?.span, 3)
    }

    // MARK: Everything inside runs on the clock

    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A group `g` at the frame's center with `clock`, holding a disc that moves from x 0 to 100 over 1 s.
    func mover(_ clock: String, ease: String = "", end: Double? = 6) throws -> Scene {
        try scene("\n[group.g]\nat = [540, 540]\nclock = \(clock)\n" + disc("move = { at = 0, dur = 1, to = [100, 0]\(ease) }"), end: end)
    }

    /// Where the disc is across its group, at scene time `t`; nil while it is not in the frame.
    func x(_ s: Scene, _ t: Double, _ n: Int = 0) -> Double? {
        s.framePose(s.actors[n], t).map { $0.0.x - 540 }
    }

    func testLoopRepeatsThePose() throws {
        let s = try mover("{ start = 0.5, mode = \"loop\" }")
        let first = try XCTUnwrap(x(s, 0.75))
        XCTAssertGreaterThan(first, 0)
        XCTAssertEqual(x(s, 1.75), first)
        XCTAssertEqual(x(s, 2.75), first)
        XCTAssertEqual(x(s, 0.4), 0, "before its start the disc stands where its run-up has it, before its move")
    }

    func testPingPongHoldSpeedBackward() throws {
        // Ping-pong: 2.25 is local 0.25 on the back leg, 1.25 local 0.75 on the first, and in-out-cubic is symmetric.
        let pp = try mover("{ start = 0.5, mode = \"ping-pong\" }")
        XCTAssertEqual(try XCTUnwrap(x(pp, 2.25)), 100 - (try XCTUnwrap(x(pp, 1.25))), accuracy: 1e-9)
        XCTAssertEqual(x(try mover("{ start = 0.5, mode = \"hold\" }"), 3), 100)
        XCTAssertEqual(try XCTUnwrap(x(try mover("{ start = 0.5, speed = 2 }"), 0.75)), 50, accuracy: 1e-9, "local 0.5, half way")
        XCTAssertEqual(x(try mover("{ start = 0.5, speed = -1 }"), 0.5), 100, "backward starts at the span's end")
        XCTAssertEqual(x(try mover("{ start = 0.5, mode = \"loop\", count = 2 }"), 5), 100, "a finished loop holds its pass's end")
    }

    func testNestedClocks() throws {
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1 }\n\n[group.h]\nat = [0, 0]\nin = \"g\"\nclock = { speed = 2 }\n"
            + disc("move = { at = 0, dur = 1, to = [100, 0] }", in: "h"))
        XCTAssertEqual(s.ownTime(s.actors[0], 1.5), 1)
        XCTAssertEqual(s.ownTime(try group(s, "h"), 1.5), 0.5, "a group's own acts run on the time outside it")
        XCTAssertEqual(x(s, 1.5), 100)
    }

    func testFormulaClock() throws {
        let s = try mover("\"= min(t, 2) / 2\"")
        XCTAssertEqual(x(s, 4), 100)
        XCTAssertEqual(try XCTUnwrap(x(s, 1)), 50, accuracy: 1e-9, "local 0.5")
    }

    func testFrameFormulaSeesLocalT() throws {
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1 }\n" + disc("frame = { at = \"= [t * 100, 0]\" }"))
        XCTAssertEqual(try XCTUnwrap(x(s, 1.5)), 50, accuracy: 1e-9)
    }

    func testWaveLoopsWithTheClock() throws {
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\", span = 2 }\n\n[[shape]]\nkind = \"wave\"\nsize = 100\nat = [0, 0]\nin = \"g\"\n", end: 6)
        let wave = s.actors[0]
        func since(_ t: Double) throws -> Double? {
            let (p, since) = try XCTUnwrap(s.framePose(wave, t))
            return s.shapeFrame(wave, p, since: since, at: t, shown: nil, scale: 1).sinceLand
        }
        XCTAssertEqual(try since(0.5), 0.5)
        XCTAssertEqual(try since(2.5), 0.5, "its loop starts again each pass")
        XCTAssertEqual(try since(4.5), 0.5)
    }

    func testGoneComesBackNextPass() throws {
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\", span = 1 }\n" + disc("move = { at = 0, dur = 0.8, to = [100, 0], gone = true }"), end: 3)
        XCTAssertNil(x(s, 0.9))
        XCTAssertNotNil(x(s, 1.1))
        XCTAssertNil(x(s, 1.9))
    }

    func testAgoAndEchoWrap() throws {
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\", span = 1 }\n"
            + disc("id = \"d\"\nshadow = false\necho = { count = 1, gap = 0.04, fade = false }\nmove = { at = 0, dur = 1, to = [100, 0], ease = \"linear\" }")
            + disc("id = \"e\"\nframe = { at = \"= ago(0.04, at('d'))\" }"), end: 3)
        // Local 0.02 of the second pass: the moment before it is the end of the first pass, not the run-up.
        let back = try XCTUnwrap(x(s, 0.98))
        XCTAssertEqual(back, 98, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(x(s, 1.02, 1)), back, accuracy: 1e-9)
        // The echo's copy one gap back stands where the disc stood at the first pass's end.
        let image = try s.image(at: 1.02, scale: 1, ground: false)
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        func alpha(_ px: Int, _ py: Int) -> UInt8 { data[(py * w + px) * 4 + 3] }
        XCTAssertEqual(alpha(540 + 98, 540), 255, "the echo at local 0.98 of the pass before")
        XCTAssertEqual(alpha(540 + 50, 540), 0)
    }

    /// A trail and a follower of the same number agree under any clock: both look back in the thing's own time, so at
    /// speed 2, backward, on a ping-pong's return leg and under a formula clock the echo's copy stands where `ago`
    /// says the thing stood, `0.3` of its own seconds ago.
    func testAgoAndEchoAgreeAtEverySpeed() throws {
        // The clock, the scene time, where the disc stood 0.3 of its own seconds ago, and where a gap in the scene's
        // seconds would have drawn it.
        let cases: [(clock: String, t: Double, then: Int, scene: Int)] = [
            ("{ mode = \"loop\", span = 1, speed = 2 }", 0.3, 30, 0),
            ("{ mode = \"once\", span = 1, speed = -1 }", 0.3, 40, 100),
            ("{ mode = \"ping-pong\", span = 1 }", 1.3, 40, 100),
            ("\"= t * 2\"", 0.3, 30, 0),
        ]
        for c in cases {
            let s = try scene("\n[group.g]\nat = [540, 540]\nclock = \(c.clock)\n"
                + disc("id = \"d\"\nshadow = false\necho = { count = 1, gap = 0.3, fade = false }\nmove = { at = 0, dur = 1, to = [100, 0], ease = \"linear\" }")
                + disc("id = \"e\"\nframe = { at = \"= ago(0.3, at('d')) + [0, 200]\" }"), end: 3)
            XCTAssertEqual(try XCTUnwrap(x(s, c.t, 1)), Double(c.then), accuracy: 1e-6, "ago under \(c.clock)")
            let image = try s.image(at: c.t, scale: 1, ground: false)
            let w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            func alpha(_ px: Int, _ py: Int) -> UInt8 { data[(py * w + px) * 4 + 3] }
            XCTAssertEqual(alpha(540 + c.then, 540), 255, "the echo where ago reads, under \(c.clock)")
            XCTAssertEqual(alpha(540 + c.scene, 540), 0, "no echo a gap of scene seconds back, under \(c.clock)")
        }
    }

    /// A loop written as a formula jumps back at each seam, and a moment back from the seam is the end of the pass
    /// before, as under a keyed loop: the slope `ago` and `echo` look back along is the formula's line, not its jump.
    func testAgoAtAFormulaLoopsSeam() throws {
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = \"= t - floor(t)\"\n"
            + disc("id = \"d\"\nshadow = false\necho = { count = 1, gap = 0.3, fade = false }\nmove = { at = 0, dur = 1, to = [100, 0], ease = \"linear\" }")
            + disc("id = \"e\"\nframe = { at = \"= ago(0.3, at('d')) + [0, 200]\" }"), end: 3)
        for t in [1.0, 2.0, 1.5] {
            XCTAssertEqual(try XCTUnwrap(x(s, t, 1)), t == 1.5 ? 20 : 70, accuracy: 1e-6, "ago at \(t)")
        }
        let image = try s.image(at: 1, scale: 1, ground: false)
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        XCTAssertEqual(data[(540 * w + 540 + 70) * 4 + 3], 255, "the echo at the end of the pass before")
    }

    /// A span below a thousandth of a second is refused, written or taken from what is inside, and the pass
    /// arithmetic stops nothing, whatever the span and the time.
    func testATinySpanIsRefused() {
        XCTAssertTrue(refusal("\n[group.g]\nat = [540, 540]\nclock = { mode = \"ping-pong\", span = 1e-19 }\n" + disc()).contains("`group.g.clock.span` is a time of at least 0.001"))
        XCTAssertTrue(refusal("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\" }\n" + disc("move = { at = 0, dur = 0.0005, to = [100, 0] }")).contains("a pass is at least 0.001 s, so give `span`"))
        for mode in [Clock.Mode.loop, .pingPong] {
            for t in [1e10, 1e300, Double.greatestFiniteMagnitude] {
                XCTAssertTrue(clock(mode, span: 1e-19).local(t).isFinite, "\(mode) at \(t)")
                XCTAssertTrue(clock(mode, span: 1e-19).rate(t).isFinite)
            }
        }
    }

    /// At real frame times, `frame / 30`, a loop's local time is the frame's whole steps past its pass's start: a
    /// time that falls a hair short of a seam in floating point is the next pass's first moment, never the last
    /// pass's end.
    func testALoopsSeamAtRealFrameTimes() {
        for (start, span) in [(0.1, 0.1), (0.1, 0.3), (0.3, 0.1), (0.3, 0.3), (0, 0.1), (0.2, 0.7)] {
            let c = clock(.loop, start: start, span: span)
            let s30 = Int((start * 30).rounded()), p30 = Int((span * 30).rounded())
            for f in s30..<(s30 + 120) {
                let want = Double((f - s30) % p30) / 30
                XCTAssertEqual(c.local(Double(f) / 30), want, accuracy: 1e-9, "start \(start), span \(span), frame \(f)")
            }
        }
    }

    func testSceneEndUnderClocks() throws {
        let once = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 2 }\n" + disc("move = { at = 0, dur = 1, to = [100, 0], gone = true }"), end: nil)
        XCTAssertEqual(once.until, 3)
        XCTAssertTrue(refusal("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\" }\n" + disc("move = { at = 0, dur = 1, to = [100, 0], gone = true }"), end: nil)
            .contains("give `end` at the top of the file (a thing under a clock that loops, holds past its leaving or runs backward never leaves for good)"))
        let counted = try scene("\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\", count = 3, span = 1, start = 0.5 }\n" + disc("move = { at = 0, dur = 0.5, to = [100, 0], gone = true }"), end: nil)
        XCTAssertEqual(counted.until, 0.5 + 2 + 0.5)
    }

    func testGoUnderClockRefused() {
        let text = "\n[group.g]\nat = [540, 540]\nclock = { mode = \"loop\", span = 1 }\n\n[state.wide]\ncard = { at = [200, 0] }\n\n[[go]]\nto = \"wide\"\nat = 1\n" + disc("id = \"card\"")
        XCTAssertTrue(refusal(text).contains("the `go` to `wide` changes `shape[0]`, which runs on `group.g`'s clock: a state's change is on the movie's time; give the thing its own acts"))
    }

    /// Under a forward `once` a moment of the movie's is one moment of the thing's, so a go's change is made there,
    /// in the clock's own time and at its speed.
    func testGoUnderAForwardOnceLandsAtTheMoviesTime() throws {
        func text(_ clock: String) -> String {
            "\n[group.g]\nat = [540, 540]\nclock = \(clock)\n\n[state.wide]\ncard = { at = [200, 0] }\n\n[[go]]\nto = \"wide\"\nat = 1.5\ndur = 0.4\n" + disc("id = \"card\"")
        }
        let once = try scene(text("{ start = 1 }"))
        XCTAssertEqual(once.actors[0].moves.map(\.at), [0.5])
        XCTAssertEqual(once.actors[0].moves.map(\.dur), [0.4])
        let fast = try scene(text("{ start = 1, speed = 2 }"))
        XCTAssertEqual(fast.actors[0].moves.map(\.at), [1])
        XCTAssertEqual(fast.actors[0].moves.map(\.dur), [0.8])
        for clock in ["{ mode = \"ping-pong\", span = 1 }", "{ mode = \"hold\", span = 1 }", "{ speed = -1, span = 1 }"] {
            XCTAssertTrue(refusal(text(clock)).contains("a state's change is on the movie's time"), clock)
        }
    }

    func testUnclockedIsUnchanged() throws {
        let at = package.appendingPathComponent("Examples/chirp.toml")
        let text = try String(contentsOf: at, encoding: .utf8)
        let plain = try XCTUnwrap(try loadDrawing(text: text, at: at) as? Scene)
        let clocked = try XCTUnwrap(try loadDrawing(text: text + "\n[group.later]\nat = [0, 0]\nclock = { start = 1 }\n", at: at) as? Scene)
        func bytes(_ s: Scene, _ t: Double) throws -> Data {
            let image = try s.image(at: t, scale: 0.5, ground: true)
            return try XCTUnwrap(image.dataProvider?.data as Data?)
        }
        for k in 0..<10 {
            let t = plain.until * Double(k) / 9
            XCTAssertEqual(try bytes(plain, t), try bytes(clocked, t), "t = \(t)")
        }
    }

    /// A disc outside every group at the frame's origin, with `keys`.
    func loose(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nsize = 10\nat = [0, 0]\n\(keys)\n"
    }

    func testReadersOnAClockedThing() throws {
        // `at` reads the arm where it is drawn now, across a pass boundary.
        let arm = "[[shape]]\nid = \"arm\"\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\nmove = { at = 0, dur = 1, to = [100, 0], ease = \"linear\" }\n"
        let spun = try scene("\n[[shape]]\ncast-member = \"spinner\"\nid = \"spinner\"\nat = [540, 540]\nclock = { mode = \"loop\" }\n"
            + loose("frame = { at = \"= at('spinner/arm')\" }"), props: ["spinner": arm])
        let armIndex = try XCTUnwrap(spun.actors.firstIndex { $0.parent != nil })
        let readerIndex = try XCTUnwrap(spun.actors.firstIndex { $0.parent == nil })
        for t in [0.5, 0.98, 1.3] {
            let drawn = try XCTUnwrap(spun.framePose(spun.actors[armIndex], t)).0
            let read = try XCTUnwrap(spun.framePose(spun.actors[readerIndex], t)).0
            XCTAssertEqual(read.x, drawn.x, accuracy: 1e-9, "t = \(t)")
            XCTAssertEqual(read.y, drawn.y, accuracy: 1e-9, "t = \(t)")
        }

        // `land`: the first pass's scene time for a reader on the scene's clock, the local time for a sibling.
        let kid = disc("id = \"kid\"\nappear = { at = 0, dur = 0.25 }")
        let landed = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1, speed = 2 }\n" + kid
            + disc("frame = { at = \"= [land('kid'), 0]\" }")
            + loose("frame = { at = \"= [land('kid'), 0]\" }"))
        XCTAssertEqual(try XCTUnwrap(x(landed, 1.5, 1)), 0.3, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(landed.framePose(landed.actors[2], 1.5)).0.x, 1.15, accuracy: 1e-9)

        // `leave` under a loop: the first pass's.
        let left = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1, mode = \"loop\", span = 1 }\n"
            + disc("id = \"kid\"\nmove = { at = 0.5, dur = 0.2, to = [100, 0], gone = true }")
            + loose("frame = { at = \"= [leave('kid'), 0]\" }"), end: 4)
        XCTAssertEqual(try XCTUnwrap(left.framePose(left.actors[1], 0.5)).0.x, 1.7, accuracy: 1e-9)

        // Under a formula clock: refused from outside, the local time for a sibling under the same clock.
        let formula = "\n[group.g]\nat = [540, 540]\nclock = \"= t / 2\"\n" + kid
        XCTAssertTrue(refusal(formula + loose("frame = { at = \"= [land('kid'), 0]\" }"))
            .contains("`kid` runs on a clock given by a formula, whose times do not map back to the movie's"))
        let sibling = try scene(formula + disc("frame = { at = \"= [land('kid'), 0]\" }"))
        XCTAssertEqual(try XCTUnwrap(x(sibling, 1.5, 1)), 0.3, accuracy: 1e-9)
    }

    func testSimulationRefusedUnderRepeatingClocks() {
        let cases = [
            ("{ mode = \"loop\", span = 1 }", "loops"),
            ("{ mode = \"ping-pong\", span = 1 }", "plays ping-pong"),
            ("{ mode = \"hold\", span = 1 }", "holds"),
            ("{ speed = -1, span = 1 }", "runs backward"),
            ("{ speed = 0 }", "stands still"),
            ("\"= t / 2\"", "is a formula"),
        ]
        for (clock, why) in cases {
            let text = "\n[group.g]\nat = [540, 540]\nclock = \(clock)\n" + disc("physics = { gravity = [0, 100] }")
            let message = refusal(text)
            XCTAssertTrue(message.contains("`shape[0]` is simulated, and `group.g`'s clock \(why): a simulation runs one way, so a simulated thing may only be under a `once` clock with a positive `speed`"), "\(clock): \(message)")
        }
    }

    func testSimulationUnderOnce() throws {
        let shifted = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1 }\n" + disc("physics = { from = 0.5, gravity = [0, 100] }"), end: 3)
        XCTAssertEqual(shifted.handoverTime(of: 0), 1.5, accuracy: 1e-12)

        // Under speed 2 the fall is the unclocked fall with gravity ·4 and drag ·2, step for step.
        let s = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1, speed = 2 }\n"
            + disc("physics = { from = 0.5, gravity = [0, 1000], drag = 2 }")
            + "\n[group.h]\nat = [540, 540]\n"
            + disc("physics = { from = 1.25, gravity = [0, 4000], drag = 4 }", in: "h"), end: 2)
        try s.bake()
        XCTAssertEqual(s.handoverTime(of: 0), 1.25, accuracy: 1e-12)
        XCTAssertEqual(s.handoverTime(of: 1), 1.25, accuracy: 1e-12)
        let top = try XCTUnwrap(s.simulatedPlace(0, at: 1.25)).y
        let plainTop = try XCTUnwrap(s.simulatedPlace(1, at: 1.25)).y
        var t = 1.25
        while t <= 2 {
            let a = try XCTUnwrap(s.simulatedPlace(0, at: t)).y - top
            let b = try XCTUnwrap(s.simulatedPlace(1, at: t)).y - plainTop
            XCTAssertEqual(a, b, accuracy: 1e-9, "t = \(t)")
            t += 1.0 / 30
        }
        XCTAssertGreaterThan(try XCTUnwrap(s.simulatedPlace(0, at: 2)).y - top, 100, "it fell")

        let stepped = refusal("\n[group.g]\nat = [540, 540]\nclock = { speed = 2 }\n"
            + disc("physics = { gravity = [0, 100], state = { h = 0 }, step = { h = \"= h + dt\" } }"))
        XCTAssertTrue(stepped.contains("`shape[0]`'s `physics.step` works in the movie's seconds, so it cannot run under `group.g`'s clock at speed 2"), stepped)
    }

    func testSpinnerLoops() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/spinner.liven")) as? Scene)
        func arm(_ use: String) throws -> Scene.Actor {
            let g = try XCTUnwrap(s.groups.firstIndex { $0.name == use }, "no use \(use)")
            return try XCTUnwrap(s.actors.first { $0.parent == g && $0.kind == "rect" }, "no arm in \(use)")
        }
        func tilt(_ a: Scene.Actor, _ t: Double) throws -> Double { try XCTUnwrap(s.framePose(a, t)).0.tilt }
        let looping = try arm("looping")
        XCTAssertEqual(try tilt(looping, 0.25), try tilt(looping, 1.25), accuracy: 1e-9)
        XCTAssertEqual(try tilt(looping, 0.25), try tilt(looping, 3.25), accuracy: 1e-9)
        XCTAssertNotEqual(try tilt(looping, 0.25), try tilt(looping, 0.75))
        // At half speed each leg takes 2 s: 1.25 is local 0.125 going out, and 4.75 the same moment coming back.
        let rocking = try arm("rocking")
        XCTAssertEqual(try tilt(rocking, 1.25), try tilt(rocking, 4.75), accuracy: 1e-9)
        XCTAssertEqual(try tilt(rocking, 0.5), try tilt(rocking, 1), accuracy: 1e-9, "it waits for its start at rest")
    }

    func testWalkerCycles() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/walk.liven")) as? Scene)
        guard case .shape(let n)? = s.named["back-leg"] else { return XCTFail("no back-leg") }
        let leg = s.actors[n]
        let early = try XCTUnwrap(s.framePose(leg, 0.1)).0, late = try XCTUnwrap(s.framePose(leg, 0.9)).0
        XCTAssertEqual(early.tilt, late.tilt, accuracy: 1e-9, "the step repeats every 0.8 s")
        XCTAssertNotEqual(early.tilt, try XCTUnwrap(s.framePose(leg, 0.5)).0.tilt)
        XCTAssertGreaterThan(late.x - early.x, 100, "while the walker crosses the frame")
    }

    /// What a canvas gesture is refused for, and where a track's guide starts, read the acts on the thing's own clock.
    func testHoldersAndTrackGuideOnTheClock() throws {
        let s = try mover("{ start = 1 }")
        func holders(_ t: Double) -> SceneLayout.Holders? {
            s.layout(at: t).items.first { $0.address == SceneFile.Address("shape[0]") }?.holders
        }
        XCTAssertNotNil(holders(0.5), "at local −0.5 the move has not begun, so the disc is still")
        XCTAssertNil(holders(1.5), "at local 0.5 the move has it in motion")
        XCTAssertNotNil(holders(2.5), "at local 1.5 the move is over")

        // A disc in a group on a clock that starts at 1, moving along a line from where it stands at 1 s of its own:
        // as that move begins (scene 2) its first move has brought it 100 px, which is where its track's guide starts.
        let s2 = try scene("\n[group.g]\nat = [540, 540]\nclock = { start = 1 }\n"
            + disc("move = [\n  { at = 0, dur = 1, to = [100, 0] },\n  { at = 1, dur = 1, along = \"M 0 0 L 200 0\" },\n]"), end: 4)
        let guide = try XCTUnwrap(s2.guides(at: 0).tracks.first { $0.address == SceneFile.Address("shape[0]") })
        let begins = try XCTUnwrap(s2.framePose(s2.actors[0], 2)).0
        XCTAssertEqual(Double(try XCTUnwrap(guide.points.first).x), begins.x, accuracy: 0.5)
    }

    func testUseCarriesClock() throws {
        let dot = "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\nmove = { at = 0, dur = 1, to = [50, 0] }\n"
        let one = try scene("\n[[shape]]\ncast-member = \"dot\"\nat = [100, 100]\nclock = { start = 1 }\n", props: ["dot": dot])
        XCTAssertEqual(try XCTUnwrap(one.groups.first { $0.castMember == "dot" }).clock?.start, 1)
        let beat = try scene("\n[beats]\ndrop = 0.5\n\n[[shape]]\ncast-member = \"dot\"\nat = [100, 100]\nclock = { start = \"drop+0.2\" }\n", props: ["dot": dot])
        XCTAssertEqual(try XCTUnwrap(beat.groups.first { $0.castMember == "dot" }).clock?.start ?? 0, 0.7, accuracy: 1e-12)
        let each = try scene("\n[[shape]]\ncast-member = \"dot\"\neach = 3\nat = \"= [100 + i * 100, 100]\"\nclock = { start = \"= i * 0.2\" }\n", props: ["dot": dot])
        let starts = each.groups.filter { $0.castMember == "dot" }.compactMap { $0.clock?.start }.sorted()
        XCTAssertEqual(starts.count, 3)
        for (got, want) in zip(starts, [0, 0.2, 0.4]) { XCTAssertEqual(got, want, accuracy: 1e-12) }
    }
}
