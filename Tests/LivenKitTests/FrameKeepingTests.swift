import XCTest
@testable import LivenKit

/// What a frame has worked out is kept for that frame, and keeping it changes no value: each movie here is loaded
/// with the keeping on and with it withheld (`FrameKeeping.withheld`), and the two compared bit for bit.
final class FrameKeepingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-frame-keeping-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A cast member whose skeleton is two `let`s that read the time, one through the other and a param, read by
    /// twelve shapes' `frame.at`.
    static let ladderMember = """
    bingo = \"\"\"
    let a = t * 3 * $reach
    let b = a + sin(90 * t)
    \"\"\"

    [params]
    reach = 1

    """ + (1...12).map { k in
        """

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = [0, 0]
        frame = { at = "= [a * \(k) + b, b * \(k) - a]" }

        """
    }.joined()

    /// Two uses of `ladderMember` with their own params.
    static let ladderMovie = """
    size = [400, 400]
    fps = 30
    end = 2

    [[shape]]
    cast-member = "ladder"
    at = [100, 100]

    [[shape]]
    cast-member = "ladder"
    at = [200, 200]
    with = { reach = 2 }
    """

    /// `ladderMovie` written into `folder`, with its member beside it.
    static func writeLadder(into folder: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data(ladderMember.utf8).write(to: folder.appendingPathComponent("props/ladder.toml"))
        let url = folder.appendingPathComponent("ladder.liven")
        try Data(ladderMovie.utf8).write(to: url)
        return url
    }

    func load(_ url: URL) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    /// Every swept pose of `kept` equals `worked`'s bit for bit: the six numbers and what the formulas gave.
    func assertSameSweep(_ kept: Scene, _ worked: Scene, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let (keptView, workedView) = (kept.sweptPoseView(), worked.sweptPoseView())
        XCTAssertFalse(keptView.isEmpty, name, file: file, line: line)
        XCTAssertEqual(Set(keptView.keys), Set(workedView.keys), name, file: file, line: line)
        for (x, a) in keptView {
            let b = workedView[x] ?? []
            XCTAssertEqual(a.count, b.count, "\(name): \(x)", file: file, line: line)
            for (k, (p, q)) in zip(a, b).enumerated() {
                XCTAssertEqual(p.map { [$0.x, $0.y, $0.w, $0.h, $0.tilt, $0.alpha].map(\.bitPattern) },
                               q.map { [$0.x, $0.y, $0.w, $0.h, $0.tilt, $0.alpha].map(\.bitPattern) },
                               "\(name): \(x) at frame \(k)", file: file, line: line)
                XCTAssertEqual(p.map { "\($0.framed.sorted { $0.key < $1.key })" }, q.map { "\($0.framed.sorted { $0.key < $1.key })" },
                               "\(name): \(x) at frame \(k)", file: file, line: line)
            }
        }
    }

    func testAFrameLetIsTheSameKeptOrNot() throws {
        let url = try Self.writeLadder(into: scratch)
        let kept = try load(url)
        let worked = try FrameKeeping.withheld { try load(url) }
        XCTAssertTrue(kept.keepsFrames)
        XCTAssertFalse(worked.keepsFrames)
        assertSameSweep(kept, worked, "ladder")
    }

    func testAPassWorksEachFrameLetOutOnce() throws {
        let s = try load(try Self.writeLadder(into: scratch))
        let n0 = try XCTUnwrap(s.actors.indices.first { s.actors[$0].frame["at"] != nil })
        let lets = try XCTUnwrap(s.actors[n0].frame["at"]?.last?.scope.frameLets)
        XCTAssertEqual(lets.names, ["a", "b"])
        // Every shape of both uses posed at one moment in one pass: each use works each of its two `let`s out once.
        let entries = try FrameLetMemo.during(true) { () throws -> Int in
            for a in s.actors where !a.frame.isEmpty { _ = try s.posed(a, 0.5, strict: false) }
            return try XCTUnwrap(FrameLetMemo.current).values.count
        }
        XCTAssertEqual(entries, 4)
    }

    func example(_ name: String) -> URL {
        package.appendingPathComponent("Examples").appendingPathComponent(name)
    }

    /// A pose and its time at rest as text that holds every field bit for bit, all but the boolean path's outline,
    /// which `assertSamePose` compares as a path.
    static func fingerprint(_ q: (Scene.Pose, Double?)?) -> String {
        guard let (p, since) = q else { return "none" }
        func bits(_ v: Double?) -> String { v.map { String($0.bitPattern, radix: 16) } ?? "-" }
        func bits(_ m: CGAffineTransform?) -> String { m.map { [$0.a, $0.b, $0.c, $0.d, $0.tx, $0.ty].map { bits($0) }.joined(separator: ",") } ?? "-" }
        let numbers = [p.x, p.y, p.w, p.h, p.tilt, p.alpha, p.morph, p.opacity, p.sx, p.sy, p.skewX, p.skewY, p.px, p.py].map { bits($0) }
        return numbers.joined(separator: ",")
            + " outline \(p.outline.map { "\($0)" } ?? "-") tint \(p.tint.map { "\($0)".replacingOccurrences(of: "0x[0-9a-f]+", with: "@", options: .regularExpression) } ?? "-")"
            + " matrix \(bits(p.matrix)) own \(bits(p.own))"
            + " framed \(p.framed.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" })"
            + " radius \(bits(p.radius)) draw \(bits(p.draw)) text \(p.text ?? "-") since \(bits(since))"
    }

    func assertSamePose(_ a: (Scene.Pose, Double?)?, _ b: (Scene.Pose, Double?)?, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Self.fingerprint(a), Self.fingerprint(b), name, file: file, line: line)
        XCTAssertTrue(a?.0.path == b?.0.path, "\(name): the boolean path's outline", file: file, line: line)
    }

    /// A shape with a `frame` formula that reads no time and no act, so it rests throughout.
    static let restingMovie = """
    size = [400, 400]
    fps = 30
    end = 1

    [[shape]]
    kind = "rect"
    color = "blue"
    size = [40, 20]
    at = [200, 200]
    frame = { tilt = "= 15" }
    """

    /// A shape with a formula of the time under a group whose clock loops and runs at half speed, so the formula's `t`
    /// is not the movie's.
    static let clockedMovie = """
    size = [400, 400]
    fps = 30
    end = 2

    [group.loop]
    at = [200, 200]
    clock = { mode = "loop", speed = 0.5, span = 0.8 }
    move = { at = 0, dur = 0.6, to = [220, 210] }

    [[shape]]
    kind = "disc"
    in = "loop"
    color = "blue"
    size = 20
    at = [0, 0]
    frame = { at = "= pose + [40 * t, 10 * sin(360 * t)]" }
    """

    func testAKeptPoseIsTheWorkedPose() throws {
        let resting = scratch.appendingPathComponent("resting.liven")
        try Data(Self.restingMovie.utf8).write(to: resting)
        let clocked = scratch.appendingPathComponent("clocked.liven")
        try Data(Self.clockedMovie.utf8).write(to: clocked)
        let movies = ["nudge.liven", "ride.liven", "frame-keys.liven", "behaviors.liven", "beads.liven", "flora.liven"].map { ($0, example($0)) }
            + [("a resting framed thing", resting), ("a formula under a clock", clocked)]
        for (name, url) in movies {
            let s = try load(url)
            let framed = s.groups.indices.filter { !s.groups[$0].frame.isEmpty }.map { Scene.Target.group($0) }
                + s.actors.indices.filter { !s.actors[$0].frame.isEmpty }.map { Scene.Target.shape($0) }
            XCTAssertFalse(framed.isEmpty, name)
            XCTAssertEqual(s.sweptFrames.count, s.swept, name)
            for k in 0..<s.swept {
                let t = Double(k) / s.env.fps
                let row = try XCTUnwrap(s.sweptRow(t), "\(name) at frame \(k)")
                for x in framed {
                    let a = s.actor(x)
                    let kept = try XCTUnwrap(s.sweptPose(row, x, at: t), "\(name): \(x) at frame \(k)")
                    assertSamePose(kept, try s.posed(a, t, strict: false), "\(name): \(x) at frame \(k)")
                    if s.restPoses?.local(a, t) == nil { assertSamePose(s.pose(a, t), kept, "\(name): \(x) posed at frame \(k)") }
                }
            }
        }
        // The resting thing is posed once, and each row still carries its own time at rest.
        let s = try load(resting)
        let x = Scene.Target.shape(0)
        XCTAssertTrue(s.actor(x).rests)
        let at0 = try XCTUnwrap(s.sweptPose(try XCTUnwrap(s.sweptRow(0)), x, at: 0) ?? nil)
        let at10 = try XCTUnwrap(s.sweptPose(try XCTUnwrap(s.sweptRow(10 / s.env.fps)), x, at: 10 / s.env.fps) ?? nil)
        XCTAssertNotEqual(at0.1, at10.1)
        XCTAssertEqual(at10.1, s.ownTime(s.actor(x), 10 / s.env.fps))
    }

    /// A segment built by hand: a thing posed at frames 0 and 5 answers frame 3 with frame 0's pose and its time at
    /// rest from its landing, frame 5 with its own as posed; a thing not in the frame answers an inner nil; a thing
    /// with no run answers nil.
    func testASweptPoseReadsTheLastPoseAtOrBeforeItsFrame() throws {
        let url = scratch.appendingPathComponent("resting.liven")
        try Data(Self.restingMovie.utf8).write(to: url)
        let s = try load(url)
        let fps = s.env.fps
        var p0 = Scene.Pose(x: 1, y: 2, w: 3, h: 4, tilt: 5, opacity: 1, skewX: 0, skewY: 0)
        p0.alpha = 1
        var p5 = p0
        p5.x = 10
        var moving = SweptRun()
        moving.append(0, ((p0, 0.25), 0 - 0.25))
        moving.append(5, ((p5, 0.5), 5 / fps - 0.5))
        var gone = SweptRun()
        gone.append(0, (nil, nil))
        let (x, y) = (Scene.Target.shape(0), Scene.Target.group(7))
        let segment = SweptSegment(first: 0, runs: [x: moving, y: gone])
        func row(_ k: Int) -> SweptFrame { SweptFrame(frame: k, order: nil, segment: segment) }
        let at3 = try XCTUnwrap(s.sweptPose(row(3), x, at: 3 / fps) ?? nil)
        XCTAssertEqual(at3.0.x, 1)
        XCTAssertEqual(at3.1, s.ownTime(s.actor(x), 3 / fps) - (0 - 0.25))
        let at5 = try XCTUnwrap(s.sweptPose(row(5), x, at: 5 / fps) ?? nil)
        XCTAssertEqual(at5.0.x, 10)
        XCTAssertEqual(at5.1, 0.5)
        let at8 = try XCTUnwrap(s.sweptPose(row(8), x, at: 8 / fps) ?? nil)
        XCTAssertEqual(at8.0.x, 10)
        XCTAssertEqual(at8.1, s.ownTime(s.actor(x), 8 / fps) - (5 / fps - 0.5))
        let away = try XCTUnwrap(s.sweptPose(row(3), y, at: 3 / fps))
        XCTAssertNil(away)
        XCTAssertNil(s.sweptPose(row(3), .shape(9), at: 3 / fps) as Any?)
    }

    /// Six discs whose `frame.tilt` reads a resting rect's: each rests where what it reads does, so the load's sweep
    /// works each disc's formula out once, not once a frame. The bound is two, since the rest poses may pose a thing
    /// once more off the frame grid; before a read of a resting thing rested it was 61, one a frame.
    func testAReaderOfARestingThingIsWorkedOutOnce() throws {
        let discs = (1...6).map { k in
            "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [\(k * 40), 100]\nframe = { tilt = \"= tilt('plate') + \(k)\" }\n"
        }.joined()
        let text = "size = [400, 300]\nfps = 30\nend = 2\n\n[[shape]]\nkind = \"rect\"\nid = \"plate\"\ncolor = \"red\"\nat = [200, 200]\nsize = [40, 40]\ntilt = 15\n" + discs
        var scene: Scene?
        let count = try FormulaCount.counting {
            scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        }
        let s = try XCTUnwrap(scene)
        XCTAssertEqual(s.frames, 61)
        for n in s.actors.indices where s.actors[n].kind == "disc" { XCTAssertTrue(s.rests(.shape(n)), "disc \(n)") }
        XCTAssertLessThanOrEqual(count, 6 * 2, "each disc's formula worked out at most twice")
        XCTAssertGreaterThan(count, 0)
    }

    /// A use whose twelve shapes' `frame.tilt` reads a param a pose sets, taken to that pose by a go at 0 over 0.1 s:
    /// the load's sweep works the formulas out only in the frames whose stretch from the frame before meets the go,
    /// not once a frame, and each frame's kept pose is the one worked out alone at its time, time at rest included.
    func testAParamThatStopsMovingIsSweptOnlyWhileItMoves() throws {
        let member = "[params]\nlift = 0\n\n[pose.raised]\nparams = { lift = 30 }\n" + (1...12).map { k in
            "\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nsize = [10, 4]\nat = [\(k * 10), 0]\nframe = { tilt = \"= $lift * \(k)\" }\n"
        }.joined()
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/lifter.toml"))
        let movie = "size = [400, 300]\nfps = 30\nend = 2\n\n[[shape]]\ncast-member = \"lifter\"\nid = \"l\"\nat = [100, 100]\n"
            + "\n[[go]]\nuse = \"l\"\nto = \"raised\"\nat = 0\ndur = 0.1\n"
        let url = scratch.appendingPathComponent("lifter.liven")
        try Data(movie.utf8).write(to: url)
        var scene: Scene?
        let count = try FormulaCount.counting { scene = try load(url) }
        let s = try XCTUnwrap(scene)
        XCTAssertEqual(s.frames, 61)
        let framed = s.actors.indices.filter { !s.actors[$0].frame.isEmpty }.map { Scene.Target.shape($0) }
        XCTAssertEqual(framed.count, 12)
        // The go's stretch, 0 to 0.1 s, meets frames 0 to 3; frame 4's stretch from frame 3 meets it at its end. The
        // rest poses work each formula out twice more, in the group's space and in the frame, just past the settle,
        // which is off the frame grid. Swept once a frame, it was 61 · 12 and those 24.
        XCTAssertLessThanOrEqual(count, (4 + 1) * 12 + 2 * 12, "each formula worked out only while the go runs")
        XCTAssertGreaterThan(count, 0)
        for k in [0, 2, 3, 4, 30, 60] {
            let t = Double(k) / s.env.fps
            let row = try XCTUnwrap(s.sweptRow(t), "frame \(k)")
            for x in framed {
                let kept = try XCTUnwrap(s.sweptPose(row, x, at: t), "\(x) at frame \(k)")
                assertSamePose(kept, try s.posed(s.actor(x), t, strict: false), "\(x) at frame \(k)")
            }
        }
        let x = try XCTUnwrap(framed.last)
        let end = 60 / s.env.fps
        XCTAssertNotEqual(Self.fingerprint(s.sweptPose(try XCTUnwrap(s.sweptRow(0)), x, at: 0) ?? nil),
                          Self.fingerprint(s.sweptPose(try XCTUnwrap(s.sweptRow(end)), x, at: end) ?? nil))
    }

    /// Eight uses of one member whose shape's `frame.tilt` reads `t` alone, and whose second shape's reads `pose` too:
    /// the first formula is worked out once a frame and shared by every use, the second once a frame for each, and
    /// every swept pose is the one a load that keeps nothing works out.
    func testAFormulaOfTheTimeAloneIsWorkedOutOnceAFrame() throws {
        let member = "[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nsize = [10, 4]\nat = [0, 0]\nframe = { tilt = \"= 30 * sin(t * 3)\" }\n"
            + "\n[[shape]]\nkind = \"rect\"\ncolor = \"red\"\nsize = [10, 4]\nat = [0, 20]\nframe = { tilt = \"= pose + t\" }\n"
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/swinger.toml"))
        let movie = "size = [400, 300]\nfps = 30\nend = 2\n" + (1...8).map { k in
            "\n[[shape]]\ncast-member = \"swinger\"\nid = \"s\(k)\"\nat = [\(k * 40), 100]\n"
        }.joined()
        let url = scratch.appendingPathComponent("swingers.liven")
        try Data(movie.utf8).write(to: url)
        var scene: Scene?
        let count = try FormulaCount.counting { scene = try load(url) }
        let s = try XCTUnwrap(scene)
        XCTAssertEqual(s.frames, 61)
        let alone = s.actors.filter { $0.frame["tilt"]?.last?.timeAlone == true }
        let posed = s.actors.filter { $0.frame["tilt"]?.last?.timeAlone == false }
        XCTAssertEqual(alone.count, 8)
        XCTAssertEqual(posed.count, 8)
        XCTAssertEqual(Set(alone.compactMap { $0.frame["tilt"]?.last?.id }).count, 1, "the uses hold one formula")
        // Once a frame for the shared formula and once a frame a use for the one that reads `pose`; shared by none,
        // it was 2 · 8 · 61. The rest poses may work each thing's formula out twice more off the frame grid.
        XCTAssertLessThanOrEqual(count, (1 + 8) * 61 + 2 * 16, "the formula of the time alone shared by the uses")
        XCTAssertGreaterThan(count, 0)
        let worked = try FrameKeeping.withheld { try load(url) }
        assertSameSweep(s, worked, "swingers")
    }

    /// A formula that reads nothing, a member's param filled in or not, is worked out once where it is read and
    /// never in a frame, on a thing at rest and on one a formula of the time moves; one that reads `pose` is not.
    func testAFormulaThatReadsNothingIsWorkedOutWhereItIsRead() throws {
        let member = "[params]\nlean = 5\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nsize = [10, 4]\nat = [0, 0]\nframe = { tilt = \"= 15 + $lean * 2\" }\n"
            + "\n[[shape]]\nkind = \"rect\"\ncolor = \"red\"\nsize = [10, 4]\nat = [0, 20]\nframe = { opacity = \"= 0.25 * 2\", at = \"= pose + [t * 10, 0]\" }\n"
            + "\n[[shape]]\nkind = \"rect\"\ncolor = \"red\"\nsize = [10, 4]\nat = [0, 40]\nframe = { tilt = \"= pose + 10\" }\n"
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/still-one.toml"))
        let movie = "size = [400, 300]\nfps = 30\nend = 2\n" + (1...8).map { k in
            "\n[[shape]]\ncast-member = \"still-one\"\nid = \"s\(k)\"\nat = [\(k * 40), 100]\nwith = { lean = \(k) }\n"
        }.joined()
        let url = scratch.appendingPathComponent("still-ones.liven")
        try Data(movie.utf8).write(to: url)
        var scene: Scene?
        let count = try FormulaCount.counting { scene = try load(url) }
        let s = try XCTUnwrap(scene)
        let links = s.actors.flatMap { $0.frame.values.flatMap { $0 } }
        let nothing = links.filter(\.readsNothing)
        XCTAssertEqual(nothing.count, 16, "each use's tilt and opacity read nothing")
        XCTAssertTrue(nothing.allSatisfy { $0.folded != nil }, "each worked out where it was read")
        XCTAssertEqual(Set(nothing.compactMap(\.folded).map { "\($0)" }), ["17", "19", "21", "23", "25", "27", "29", "31", "0.5"])
        XCTAssertTrue(links.filter { !$0.readsNothing }.allSatisfy { $0.folded == nil }, "a formula that reads `pose` or `t` is not")
        var withheld: Scene?
        let worked = try FrameKeeping.withheld { try FormulaCount.counting { withheld = try load(url) } }
        // Withheld, each of the sixteen is worked out at least once in the load; kept, none is.
        XCTAssertGreaterThanOrEqual(worked - count, 16)
        assertSameSweep(s, try XCTUnwrap(withheld), "still-ones")
    }

    func testASweptFrameIsPaintedWithNoFormula() throws {
        let s = try load(example("nudge.liven"))
        let fps = s.env.fps
        for k in [0, 12, 45, 100] {
            let swept = try FormulaCount.counting { _ = try s.image(at: Double(k) / fps, panels: []) }
            XCTAssertEqual(swept, 0, "frame \(k)")
            let between = try FormulaCount.counting { _ = try s.image(at: (Double(k) + 0.5) / fps, panels: []) }
            XCTAssertGreaterThan(between, 0, "between frame \(k) and the next")
        }
    }

    func testAFrameIsTheSameKeptOrNot() throws {
        for name in ["nudge.liven", "frame-keys.liven"] {
            let url = example(name)
            let kept = try load(url)
            let worked = try FrameKeeping.withheld { try load(url) }
            XCTAssertFalse(worked.keepsFrames)
            for k in [0, 30, 60] {
                let t = Double(k) / kept.env.fps
                let a = try XCTUnwrap(try kept.image(at: t, panels: []).dataProvider?.data) as Data
                let b = try XCTUnwrap(try worked.image(at: t, panels: []).dataProvider?.data) as Data
                XCTAssertTrue(a == b, "\(name) at frame \(k)")
            }
        }
    }

    /// Twenty unseen discs placed by `frame.at` from the time, forty shapes reading their place, size and tilt, and a
    /// disc riding a path by `along`, `heading` and `length`, all under a group with a tilt and a scale.
    static let readersMovie: String = {
        var text = """
        size = [600, 600]
        fps = 30
        end = 2

        [group.g]
        at = [300, 300]
        tilt = 10
        scale = 1.5

        [[shape]]
        kind = "path"
        id = "track"
        in = "g"
        color = "gray"
        d = "M 0 0 C 50 -80 150 80 200 0"
        box = [200, 80]
        size = [200, 80]
        at = [0, 100]

        [[shape]]
        kind = "disc"
        id = "rider"
        in = "g"
        color = "red"
        size = 10
        at = [0, 0]
        frame = { at = "= along('track', t / 2)", tilt = "= heading('track', t / 2)", size = "= [length('track') / 20, 10]" }

        """
        for k in 0..<20 {
            text += """

            [[shape]]
            kind = "disc"
            id = "src-\(k)"
            in = "g"
            color = "blue"
            opacity = 0
            size = 10
            at = [0, 0]
            frame = { at = "= [\(k * 10) + 50 * t, 20 * sin(180 * t + \(k * 18))]", tilt = "= 30 * t + \(k)" }

            """
        }
        for j in 0..<40 {
            text += """

            [[shape]]
            kind = "rect"
            id = "reader-\(j)"
            in = "g"
            color = "teal"
            size = [6, 6]
            at = [0, 0]
            frame = { at = "= at('src-\(j % 20)') + [0, 30]", tilt = "= tilt('src-\(j % 20)') + 5", size = "= size('src-\(j % 20)') / 2" }

            """
        }
        return text
    }()

    func writeReaders() throws -> URL {
        let url = scratch.appendingPathComponent("readers.liven")
        try Data(Self.readersMovie.utf8).write(to: url)
        return url
    }

    func testReadsAreTheSameKeptOrNot() throws {
        for (name, url) in [("readers", try writeReaders()), ("ride.liven", example("ride.liven")), ("beads.liven", example("beads.liven"))] {
            let kept = try load(url)
            let worked = try FrameKeeping.withheld { try load(url) }
            assertSameSweep(kept, worked, name)
        }
    }

    func testAPassReadsEachThingOnce() throws {
        let s = try load(try writeReaders())
        let readers = try (["rider"] + (0..<40).map { "reader-\($0)" }).map { try XCTUnwrap(s.named[$0], $0) }
        let sources = try Set((0..<20).map { try XCTUnwrap(s.named["src-\($0)"]) })
        let group = try XCTUnwrap(s.named["g"])
        let memo = try PoseMemo.fresh { () throws -> PoseMemo in
            for x in readers { _ = try s.posed(s.actor(x), 0.5, strict: false) }
            return try XCTUnwrap(PoseMemo.current)
        }
        // Each source's place, tilt and size once, and the rider's three reads of the track.
        XCTAssertEqual(memo.reads.count, 20 * 3 + 3)
        let posed = memo.frame.keys.map(\.thing)
        XCTAssertEqual(posed.count, Set(posed).count)
        XCTAssertTrue(sources.isSubset(of: Set(posed)))
        XCTAssertTrue(posed.contains(group))
        XCTAssertEqual(memo.measures.count, 1)
    }

    func testTheDrawTimeIsTheSweptTime() {
        let fps = 30000.0 / 1001.0
        // Every frame of an hour.
        let missed = (0..<(60 * 60 * 30)).filter { Scene.sweptIndex(of: Double($0) / fps, fps: fps) != $0 }
        XCTAssertEqual(missed, [])
        XCTAssertNil(Scene.sweptIndex(of: 0.5 / fps, fps: fps))
        XCTAssertNil(Scene.sweptIndex(of: (Double(7) / fps).nextUp, fps: fps))
        XCTAssertNil(Scene.sweptIndex(of: -1 / fps, fps: fps))
    }
}
