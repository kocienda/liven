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
                    let kept = try XCTUnwrap(row.poses[x], "\(name): \(x) at frame \(k)")
                    assertSamePose(kept, try s.posed(a, t, strict: false), "\(name): \(x) at frame \(k)")
                    if s.restPoses?.local(a, t) == nil { assertSamePose(s.pose(a, t), kept, "\(name): \(x) posed at frame \(k)") }
                }
            }
        }
        // The resting thing is posed once, and each row still carries its own time at rest.
        let s = try load(resting)
        let x = Scene.Target.shape(0)
        XCTAssertTrue(s.actor(x).rests)
        let at0 = try XCTUnwrap(s.sweptRow(0)?.poses[x] ?? nil), at10 = try XCTUnwrap(s.sweptRow(10 / s.env.fps)?.poses[x] ?? nil)
        XCTAssertNotEqual(at0.1, at10.1)
        XCTAssertEqual(at10.1, s.ownTime(s.actor(x), 10 / s.env.fps))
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
