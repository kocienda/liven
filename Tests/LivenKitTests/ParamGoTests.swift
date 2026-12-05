import XCTest
@testable import LivenKit

/// A `[[go]]` that eases a cast member use's params: each from the value it has at the go's start to the go's value,
/// over its `dur` by its `ease`, in the use's own time, and held after.
final class ParamGoTests: XCTestCase {
    var scratch: URL!
    let head = "size = [400, 400]\nfps = 30\nend = 3\n"

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-param-go-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, props: [String: String] = [:], name: String = "s") throws -> Scene {
        for (castMember, body) in (props.isEmpty ? ["arm": arm] : props) {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("\(name).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String, props: [String: String] = [:], line: UInt = #line) -> String {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func poses(_ s: Scene, at t: Double) -> [String] {
        s.groups.map { FrameKeepingTests.fingerprint(s.framePose($0, t)) } + s.actors.map { FrameKeepingTests.fingerprint(s.framePose($0, t)) }
    }

    /// An arm with no poses: a limb whose end follows `yaw` and `curl`, a bar turned by a block `let` of `yaw`.
    let arm = """
    bingo = \"\"\"
    let half = $yaw / 2
    \"\"\"

    [params]
    yaw = 0
    curl = 0
    reach = [0, 0]
    label = "hi"

    [[shape]]
    kind = "limb"
    from = [0, 0]
    to = [0, -40]
    width = [10, 6]
    frame = { to = "= [$yaw, -40 + $curl]" }

    [[shape]]
    kind = "rect"
    at = [0, 0]
    size = [20, 10]
    frame = { tilt = "= half", at = "= $reach" }
    """

    func use(_ with: String = "", id: String = "a", in group: String? = nil) -> String {
        "\n[[shape]]\ncast-member = \"arm\"\nid = \"\(id)\"\nat = [200, 200]\n" + (group.map { "in = \"\($0)\"\n" } ?? "") + (with.isEmpty ? "" : "with = { \(with) }\n")
    }

    func go(_ params: String, at: Double, dur: Double = 1, ease: String? = nil, use: String = "a") -> String {
        "\n[[go]]\nuse = \"\(use)\"\nat = \(at)\ndur = \(dur)\n" + (ease.map { "ease = \"\($0)\"\n" } ?? "") + "params = { \(params) }\n"
    }

    func testAGoEasesAParamAsTheSameMotionWritten() throws {
        let moving = try scene(head + use() + go("yaw = 90", at: 1, ease: "out-cubic"))
        XCTAssertFalse(moving.paramTracks.isEmpty)
        let out = try XCTUnwrap(Curve.named("out-cubic"))
        for t in [0.5, 1.25, 1.5, 1.75, 2.5] {
            let raw = min(max(t - 1, 0), 1)
            let yaw = t < 1 ? 0 : t >= 2 ? 90 : 90 * out.value(raw)
            let twin = try scene(head + use("yaw = \(yaw)"), name: "twin")
            XCTAssertEqual(poses(moving, at: t), poses(twin, at: t), "at \(t)")
        }
        XCTAssertNotEqual(poses(moving, at: 0.5), poses(moving, at: 2.5))
    }

    func testTwoGosInARow() throws {
        let moving = try scene(head + use() + go("yaw = 90", at: 1) + go("yaw = 0", at: 1.5))
        let from = 90 * inOutCubic(0.5)
        let expected: [(Double, Double)] = [(1.25, 90 * inOutCubic(0.25)), (1.5, from), (2.0, from + (0 - from) * inOutCubic(0.5)), (2.75, 0)]
        for (t, yaw) in expected {
            let twin = try scene(head + use("yaw = \(yaw)"), name: "twin")
            XCTAssertEqual(poses(moving, at: t), poses(twin, at: t), "at \(t)")
        }
    }

    func testAPointParamIsEasedCoordinateByCoordinate() throws {
        let moving = try scene(head + use() + go("reach = [20, -10]", at: 0.5))
        let k = inOutCubic(0.5)
        let twin = try scene(head + use("reach = [\(20 * k), \(-10 * k)]"), name: "twin")
        XCTAssertEqual(poses(moving, at: 1), poses(twin, at: 1))
    }

    func testAGoUnderALoopClockIsRefused() {
        let said = refusal(head + "\n[group.g]\nat = [0, 0]\nclock = { mode = \"loop\", span = 2 }\n" + use(in: "g") + go("yaw = 90", at: 1))
        XCTAssertTrue(said.contains("eases `a`'s `yaw`"), said)
        XCTAssertTrue(said.contains("clock: a go is on the movie's time"), said)
        XCTAssertTrue(said.contains("go"), said)
    }

    func testAGoUnderAForwardOnceIsTimedInIt() throws {
        let clocked = head + "\n[group.g]\nat = [0, 0]\nclock = { start = 2 }\n"
        let moving = try scene(clocked + use(in: "g") + go("yaw = 90", at: 2.5))
        // The go starts half a second into the clock's time and runs a second of it.
        for t in [2.75, 3.0] {
            let yaw = 90 * inOutCubic(t - 2.5)
            let twin = try scene(clocked + use("yaw = \(yaw)", in: "g"), name: "twin")
            XCTAssertEqual(poses(moving, at: t), poses(twin, at: t), "at \(t)")
        }
    }

    func testAFormulaAndAGoOnOneParamAreRefused() {
        let said = refusal(head + use("yaw = \"= t * 30\"") + go("yaw = 90", at: 1))
        XCTAssertTrue(said.contains("params.yaw"), said)
        XCTAssertTrue(said.contains("is given a formula by `with.yaw`, so no go eases it"), said)
    }

    func testAGoParamTheMemberLacksOrCannotMoveIsRefused() {
        XCTAssertTrue(refusal(head + use() + go("bend = 1", at: 1)).contains("params.bend` is not a param of the cast member `arm`"))
        XCTAssertTrue(refusal(head + use() + go("label = 1", at: 1)).contains("the cast member's `label` is a word, and only a number or a point param moves in time"))
        XCTAssertTrue(refusal(head + use() + go("yaw = [1, 2]", at: 1)).contains("the cast member's `yaw` is a number, and this gives a point"))
        XCTAssertTrue(refusal(head + use() + "\n[[go]]\nat = 1\nparams = { yaw = 1 }\n").contains("a go eases a sprite's params with `use`"))
        XCTAssertTrue(refusal(head + use() + go("yaw = 1", at: 1, use: "b")).contains("names `b`, which is no use of a cast member"))
    }

    func testAParamsOnlyGoNamesAMemberWithNoPoses() throws {
        let hand = "[params]\ncurl = 0\n\n[[shape]]\nkind = \"line\"\nfrom = [0, 0]\nto = [0, -20]\nframe = { to = \"= [$curl * 10, -20]\" }\n"
        let text = head + "\n[[shape]]\ncast-member = \"hand\"\nid = \"h\"\nat = [100, 100]\n" + go("curl = 1", at: 0, use: "h")
        let s = try scene(text, props: ["hand": hand])
        XCTAssertEqual(s.goes.map(\.params), [["curl"]])
        XCTAssertNotEqual(poses(s, at: 0), poses(s, at: 1))
        let twin = try scene(head + "\n[[shape]]\ncast-member = \"hand\"\nid = \"h\"\nat = [100, 100]\nwith = { curl = 1 }\n", props: ["hand": hand], name: "twin")
        XCTAssertEqual(poses(s, at: 1.5), poses(twin, at: 1.5))
    }

    func testAGoOnlyParamStirsOnlyDuringItsGo() throws {
        let s = try scene(head + use() + go("yaw = 90", at: 1))
        XCTAssertFalse(s.changeSpans.whole)
        XCTAssertEqual(s.changeSpans.stirs.count, 1)
        let stir = try XCTUnwrap(s.changeSpans.stirs.first)
        XCTAssertEqual(stir.lowerBound, 1)
        XCTAssertTrue(stir.upperBound >= 2 && stir.upperBound < 2.1, "\(stir)")
        // One picture before the go and one after it.
        XCTAssertEqual(s.frameKeys[0], s.frameKeys[29])
        XCTAssertEqual(s.frameKeys[65], s.frameKeys[89])
        XCTAssertNotEqual(s.frameKeys[29], s.frameKeys[65])
        // What the go moves settles after it, and is posed once there.
        let rest = try XCTUnwrap(s.restPoses)
        XCTAssertTrue(rest.shapeOwn.allSatisfy { $0 < 2.1 }, "\(rest.shapeOwn)")
        let twin = try scene(head + use("yaw = 90"), name: "twin")
        XCTAssertEqual(poses(s, at: 2.5), poses(twin, at: 2.5))
    }

    // MARK: - A pose sets params

    /// A hand: a finger part, a line whose end follows `curl`, and a pose `fist` that sets `curl` and tilts the finger.
    let hand = """
    [params]
    curl = 0
    spread = 0
    label = "hi"

    [group.finger]
    joint = [0, 0]

    [[shape]]
    kind = "line"
    in = "finger"
    from = [0, 0]
    to = [0, -20]
    frame = { to = "= [$curl * 60 + $spread, -20]" }

    [pose.fist]
    params = { curl = 1 }
    finger = { tilt = 10 }

    [pose.open]
    params = { spread = 5 }
    """

    func handUse(_ with: String = "") -> String {
        "\n[[shape]]\ncast-member = \"hand\"\nid = \"h\"\nat = [100, 100]\n" + (with.isEmpty ? "" : "with = { \(with) }\n")
    }

    func handGo(to pose: String, at: Double, params: String? = nil) -> String {
        "\n[[go]]\nuse = \"h\"\nto = \"\(pose)\"\nat = \(at)\ndur = 1\n" + (params.map { "params = { \($0) }\n" } ?? "")
    }

    /// The line's pose alone: a go to a pose also turns the finger, which a constant twin does not.
    func line(_ s: Scene, at t: Double) -> String {
        FrameKeepingTests.fingerprint(s.pose(s.actors[s.actors.count - 1], t))
    }

    func testAGoToAPoseEasesItsParams() throws {
        let s = try scene(head + handUse() + handGo(to: "fist", at: 0.5) + handGo(to: "rest", at: 2), props: ["hand": hand])
        let checks: [(Double, Double)] = [(0.25, 0), (1.0, inOutCubic(0.5)), (1.75, 1), (2.5, 1 - inOutCubic(0.5)), (3.0, 0)]
        for (t, curl) in checks {
            let twin = try scene(head + handUse("curl = \(curl)"), props: ["hand": hand], name: "twin")
            XCTAssertEqual(line(s, at: t), line(twin, at: t), "at \(t)")
        }
        XCTAssertEqual(s.goes.map(\.params), [[], []])
    }

    func testAGoOwnParamsWinOverItsPose() throws {
        let s = try scene(head + handUse() + handGo(to: "fist", at: 0, params: "curl = 0.5"), props: ["hand": hand])
        let twin = try scene(head + handUse("curl = 0.5"), props: ["hand": hand], name: "twin")
        XCTAssertEqual(line(s, at: 2), line(twin, at: 2))
        XCTAssertEqual(s.goes.map(\.params), [["curl"]])
    }

    func testAGoToRestTakesEveryPosedParamBack() throws {
        let s = try scene(head + handUse("spread = 2") + handGo(to: "open", at: 0) + handGo(to: "rest", at: 1.5), props: ["hand": hand])
        let opened = try scene(head + handUse("spread = 5"), props: ["hand": hand], name: "opened")
        let rested = try scene(head + handUse("spread = 2"), props: ["hand": hand], name: "rested")
        XCTAssertEqual(line(s, at: 1.25), line(opened, at: 1.25))
        XCTAssertEqual(line(s, at: 2.75), line(rested, at: 2.75))
    }

    func testAPoseParamTheMemberLacksIsRefused() {
        let member = hand + "\n\n[pose.bad]\nparams = { bend = 1 }\n"
        let said = refusal(head + handUse(), props: ["hand": member])
        XCTAssertTrue(said.contains("pose.bad.params.bend` is not a param of the cast member `hand`"), said)
    }

    func testAPoseSettingAWordParamIsRefused() {
        let member = hand + "\n\n[pose.bad]\nparams = { label = 1 }\n"
        let said = refusal(head + handUse(), props: ["hand": member])
        XCTAssertTrue(said.contains("pose.bad.params.label`: the cast member's `label` is a word, and only a number or a point param moves in time"), said)
        let point = hand + "\n\n[pose.bad]\nparams = { curl = [1, 2] }\n"
        XCTAssertTrue(refusal(head + handUse(), props: ["hand": point]).contains("the cast member's `curl` is a number, and this gives a point"))
    }

    func testAGoToAPoseOfAFormulaParamIsRefused() {
        let said = refusal(head + handUse("curl = \"= t\"") + handGo(to: "fist", at: 1), props: ["hand": hand])
        XCTAssertTrue(said.contains("so no go to the pose `fist`, which sets it, eases it"), said)
    }

    func testAPartNamedParamsIsRefused() {
        let member = "[params]\ncurl = 0\n\n[group.params]\njoint = [0, 0]\n\n[[shape]]\nkind = \"disc\"\nin = \"params\"\nat = [0, 0]\nsize = [4, 4]\n"
        let said = refusal(head + "\n[[shape]]\ncast-member = \"bad\"\nat = [100, 100]\n", props: ["bad": member])
        XCTAssertTrue(said.contains("params"), said)
    }

    func testAMemberDrawnAloneInAPoseSetsItsParams() throws {
        let url = scratch.appendingPathComponent("props/hand.toml")
        try Data(hand.utf8).write(to: url)
        let fist = try loadDrawing(castMember: url, style: "neomod", pose: "fist")
        XCTAssertFalse(fist.paramTracks.isEmpty)
        let twin = try loadDrawing(castMember: url, style: "neomod", with: ["curl": 1], pose: "fist")
        XCTAssertEqual(line(fist, at: 0), line(twin, at: 0))
        XCTAssertNotEqual(line(fist, at: 0), line(try loadDrawing(castMember: url, style: "neomod"), at: 0))
        // In its steady frame the fist is held whole.
        let steady = try loadDrawing(castMember: url, style: "neomod", pose: "fist", steady: true)
        let l = steady.layout(at: 0)
        for n in steady.actors.indices {
            guard let box = steady.frameOutline(n, 0)?.path.boundingBoxOfPath, !box.isNull, !box.isEmpty else { continue }
            XCTAssertTrue(box.minX >= 0 && box.minY >= 0 && box.maxX <= l.width && box.maxY <= l.height, "\(box) leaves \(l.width)×\(l.height)")
        }
        XCTAssertEqual(line(steady, at: 0), line(try loadDrawing(castMember: url, style: "neomod", with: ["curl": 1], pose: "fist", steady: true), at: 0))
    }
}
