import XCTest
@testable import LivenKit

/// A cast member's param a use moves in time: read by a formula as the hole `$name`, whose value the frame gives,
/// and refused where it is read once, when the movie is read.
final class ParamsInTimeTests: XCTestCase {
    var scratch: URL!
    let head = "size = [400, 400]\nfps = 30\nend = 3\n"

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-params-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` written as `<name>.liven` beside `props/` holding `props`, and drawn.
    func scene(_ text: String, props: [String: String], name: String = "s") throws -> Scene {
        let at = try write(text, props: props, name: name)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func write(_ text: String, props: [String: String], name: String = "s") throws -> URL {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("\(name).liven")
        try Data(text.utf8).write(to: at)
        return at
    }

    func refusal(_ body: () throws -> Any, line: UInt = #line) -> String {
        do {
            _ = try body()
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// Every thing's pose in the frame at `t`, in order, bit for bit.
    func poses(_ s: Scene, at t: Double) -> [String] {
        s.groups.map { FrameKeepingTests.fingerprint(s.framePose($0, t)) } + s.actors.map { FrameKeepingTests.fingerprint(s.framePose($0, t)) }
    }

    /// An arm: a limb whose end follows `yaw`, a bar turned by a block `let` of it, and a dot that does not read it.
    let arm = """
    bingo = \"\"\"
    let half = $yaw / 2
    \"\"\"

    [params]
    yaw = 0
    curl = 0
    reach = [0, 0]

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

    [[shape]]
    kind = "disc"
    at = [10, 0]
    size = [8, 8]
    """

    func use(_ with: String, id: String = "a", at: String = "[200, 200]") -> String {
        "\n[[shape]]\ncast-member = \"arm\"\nid = \"\(id)\"\nat = \(at)\nwith = { \(with) }\n"
    }

    /// A resolver giving each named param a number, as the scene gives a use's moving params.
    func resolver(_ values: [String: Double]) -> (Bingo.Symbol) throws -> Bingo.Value {
        { symbol in
            guard let v = values[String(symbol.text.dropFirst())] else { throw LivenError("no \(symbol.text)") }
            return .number(v)
        }
    }

    func number(_ v: Bingo.Value, line: UInt = #line) -> Double {
        guard case .number(let d) = v else {
            XCTFail("\(v) is not a number", line: line)
            return .nan
        }
        return d
    }

    func noRead(_ r: Bingo.Read) throws -> Bingo.Value { throw LivenError("no read") }

    func testADollarNameIsReadThroughTheResolver() throws {
        var scope = Bingo.Scope()
        scope.liveParams = ["yaw"]
        let kept = try Bingo.Kept(text: "= $yaw * 2", scope: scope, path: "shape[0].frame.tilt")
        XCTAssertFalse(kept.still)
        XCTAssertFalse(kept.readsTime)
        XCTAssertEqual(kept.params, ["yaw"])
        let v = try kept.evaluate(t: 1, pose: nil, read: noRead, strict: true, param: resolver(["yaw": 3]))
        XCTAssertEqual(number(v), 6)
    }

    func testADollarNameReadThroughALetIsCounted() throws {
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: "let w = $yaw + t", reserved: [], source: nil, template: true))
        scope.liveParams = ["yaw"]
        let kept = try Bingo.Kept(text: "= w", scope: scope, path: "p")
        XCTAssertTrue(kept.readsTime)
        XCTAssertEqual(kept.params, ["yaw"])
    }

    func testADollarNameReadOnceIsRefused() throws {
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: "let w = $yaw", reserved: [], source: nil, template: true))
        scope.liveParams = ["yaw"]
        XCTAssertThrowsError(try Bingo.evaluate("= w", in: scope)) { error in
            XCTAssertTrue("\(error)".contains("`$yaw` is a param this use moves in time"), "\(error)")
            XCTAssertTrue("\(error)".contains("read here once"), "\(error)")
        }
    }

    func testADollarNameInAFrameWithNoResolverIsRefused() throws {
        var scope = Bingo.Scope()
        scope.liveParams = ["yaw"]
        let kept = try Bingo.Kept(text: "= $yaw", scope: scope, path: "shape[0].physics.step.place")
        XCTAssertThrowsError(try kept.evaluate(t: 1, pose: nil, read: noRead, strict: true)) { error in
            XCTAssertTrue("\(error)".contains("a `step` or `clock` formula does not read one"), "\(error)")
        }
    }

    func testAMovieLetReadingADollarNameIsNotKept() throws {
        let program = try Bingo.Program(parsing: "let w = $yaw * 2\nlet c = 4", reserved: [], source: nil, template: true)
        XCTAssertEqual(program.keepable(beats: [], frame: false), ["c"])
        XCTAssertEqual(program.frameKeepable(beats: [], frame: false), ["w"])
    }

    func testAFrameLetReadingADollarNameIsKeptPerUse() throws {
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: "let w = $yaw * t", reserved: [], source: nil, template: true))
        scope.liveParams = ["yaw"]
        scope = scope.keepingLets()
        XCTAssertNotNil(scope.frameLets)
        let kept = try Bingo.Kept(text: "= w", scope: scope, path: "p")
        let (one, two, entries) = try FrameLetMemo.during(true) { () throws -> (Double, Double, Int) in
            let one = try kept.evaluate(t: 2, pose: nil, read: noRead, strict: false, param: resolver(["yaw": 3]), use: 1)
            let two = try kept.evaluate(t: 2, pose: nil, read: noRead, strict: false, param: resolver(["yaw": 5]), use: 2)
            return (number(one), number(two), try XCTUnwrap(FrameLetMemo.current).values.count)
        }
        XCTAssertEqual(one, 6)
        XCTAssertEqual(two, 10)
        XCTAssertEqual(entries, 2)
    }

    // MARK: - A `with` formula moves a param

    func testAFormulaParamMatchesItsConstantTwin() throws {
        let moving = try scene(head + use("yaw = \"= t * 30\""), props: ["arm": arm], name: "moving")
        XCTAssertFalse(moving.paramTracks.isEmpty)
        for t in [0.5, 1.3, 2.0] {
            let twin = try scene(head + use("yaw = \(t * 30)"), props: ["arm": arm], name: "twin")
            XCTAssertTrue(twin.paramTracks.isEmpty)
            XCTAssertEqual(poses(moving, at: t), poses(twin, at: t), "at \(t)")
        }
        // It moves: two times give two pictures.
        XCTAssertNotEqual(poses(moving, at: 0.5), poses(moving, at: 2.0))
    }

    func testAPointParamMoves() throws {
        let moving = try scene(head + use("reach = \"= [t * 10, 0]\""), props: ["arm": arm], name: "moving")
        for t in [0.5, 2.0] {
            let twin = try scene(head + use("reach = [\(t * 10), 0]"), props: ["arm": arm], name: "twin")
            XCTAssertEqual(poses(moving, at: t), poses(twin, at: t), "at \(t)")
        }
    }

    func testAFormulaThatReadsNoTimeIsWorkedOutOnce() throws {
        let s = try scene(head + use("yaw = \"= 3 * 5\""), props: ["arm": arm])
        XCTAssertTrue(s.paramTracks.isEmpty)
        let twin = try scene(head + use("yaw = 15"), props: ["arm": arm], name: "twin")
        XCTAssertEqual(poses(s, at: 1), poses(twin, at: 1))
    }

    /// `arm` with `line` put in as its last shape, or the block's `let` replaced.
    func armWith(_ line: String) -> String { arm + "\n\n" + line + "\n" }

    func assertRefused(_ member: String, with: String = "yaw = \"= t * 30\"", _ words: [String], line: UInt = #line) {
        let said = refusal({ try self.scene(self.head + self.use(with), props: ["arm": member]) }, line: line)
        for w in words { XCTAssertTrue(said.contains(w), "`\(w)` not in: \(said)", line: line) }
    }

    func testAMovingParamReadOnceIsRefusedWithItsPlace() {
        let once = "the cast member reads"
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [\"= $yaw\", 10]"), ["$yaw", "shape[3].size", once])
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [8, 8]\neach = \"= $yaw\""), ["$yaw", "each", once])
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [8, 8]\nhide = \"= $yaw > 1\""), ["$yaw", "hide", once])
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [8, 8]\nz = \"= $yaw\""), ["$yaw", "z", once])
        assertRefused(armWith("[[shape]]\nkind = \"text\"\nat = [0, 0]\ntext = \"turned $yaw\""), ["$yaw", "text", once])
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [8, 8]\nframe = { at = \"= at('$yaw')\" }"), ["$yaw", "frame.at", once])
        assertRefused(armWith("[group.hand]\njoint = [\"= $yaw\", 0]"), ["$yaw", "joint", once])
        // A part named `frame` is a part, not a `frame` table: its joint is still read once.
        assertRefused(armWith("[group.frame]\njoint = [\"= $yaw\", 0]"), ["$yaw", "joint", once])
    }

    func testABlockLetOfAMovingParamReadOnceIsRefused() {
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [\"= half\", 10]"), ["`$yaw` is a param this use moves in time", "read here once", "shape[3].size"])
    }

    func testAStepFormulaReadingAMovingParamIsRefusedWhenRead() {
        assertRefused(armWith("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [8, 8]\nphysics = { from = 0, step = { place = \"= place + [half, 0]\" } }"),
                      ["physics.step.place", "`$yaw` is a param this use moves in time", "a `step` or `clock` formula does not read one"])
    }

    func testOnlyANumberOrAPointParamMoves() {
        assertRefused(arm.replacingOccurrences(of: "curl = 0", with: "curl = 0\nside = \"left\""), with: "side = \"= t\"", ["with", "`side` is a word", "only a number or a point param moves"])
        assertRefused(arm.replacingOccurrences(of: "curl = 0", with: "curl = 0\nsteps = [1, 2, 3]"), with: "steps = \"= t\"", ["`steps` is a list"])
    }

    func testAWithFormulaReadsNoPoseOrMomentOrBody() {
        for (text, name) in [("= pose * t", "pose"), ("= place[0] * t", "place"), ("= ago(1, t)", "ago"), ("= vel('b')[0] * t", "vel")] {
            assertRefused(arm, with: "yaw = \"\(text)\"", ["with.yaw", "not `\(name)`"])
        }
    }

    func testUsesThatMoveDifferentParamsDoNotShare() throws {
        let moving = try scene(head + use("yaw = \"= t * 30\"") + use("curl = \"= t * 4\"", id: "b", at: "[100, 100]"), props: ["arm": arm], name: "moving")
        let twin = try scene(head + use("yaw = 30") + use("curl = 4", id: "b", at: "[100, 100]"), props: ["arm": arm], name: "twin")
        XCTAssertEqual(poses(moving, at: 1), poses(twin, at: 1))
    }

    func testUsesThatMoveTheSameParamShareWork() throws {
        let moving = try scene(head + use("yaw = \"= t * 30\"") + use("yaw = \"= t * 10\"", id: "b", at: "[100, 100]"), props: ["arm": arm], name: "moving")
        let limbs = moving.actors.filter { $0.kind == "limb" }
        XCTAssertEqual(limbs.count, 2)
        XCTAssertEqual(limbs[0].frame["to"]?.last?.id, limbs[1].frame["to"]?.last?.id)
        let twin = try scene(head + use("yaw = 30") + use("yaw = 10", id: "b", at: "[100, 100]"), props: ["arm": arm], name: "twin")
        XCTAssertEqual(poses(moving, at: 1), poses(twin, at: 1))
    }

    func testAMemberDrawnAloneLeavesAFormulaParamOut() throws {
        let member = scratch.appendingPathComponent("props/arm.toml")
        let plain = try write(head + use("yaw = \"= t * 30\""), props: ["arm": arm], name: "plain")
        let copied = try write(head + use("yaw = \"= t * 30 + i\"") + "each = 2\n", props: ["arm": arm], name: "copied")
        let none = try write(head + use(""), props: ["arm": arm], name: "none")
        let rest = poses(try loadDrawing(castMember: member, scene: none), at: 1)
        XCTAssertEqual(poses(try loadDrawing(castMember: member, scene: plain), at: 1), rest)
        XCTAssertEqual(poses(try loadDrawing(castMember: member, scene: copied), at: 1), rest)
    }

    func testAUseInAShotMovesByTheShotsTime() throws {
        func shots(_ with: String) -> String {
            head + "\n[shots]\nshoot = \"camera\"\n\n[shot.open]\nkind = \"graphic\"\nlength = 2\n\n[shot.two]\nkind = \"graphic\"\nlength = 3\n\n[[shot.two.shape]]\ncast-member = \"arm\"\nid = \"a\"\nat = [200, 200]\nwith = { \(with) }\n"
        }
        let moving = try scene(shots("yaw = \"= t * 30\""), props: ["arm": arm], name: "moving")
        let twin = try scene(shots("yaw = 15"), props: ["arm": arm], name: "twin")
        // Half a second into the second shot, its own time is 0.5.
        XCTAssertEqual(poses(moving, at: 2.5), poses(twin, at: 2.5))
    }

    func testOneWorkerAndManyGiveTheSameSweep() throws {
        var text = head
        for k in 0..<40 { text += use("yaw = \"= t * \(k + 1)\"", id: "a\(k)", at: "[\(10 * k), 200]") }
        let url = try write(text, props: ["arm": arm])
        func sweep(_ workers: Int) throws -> [String: [String]] {
            let s = try Cores.splitting(workers: workers, ignoringFloors: workers > 1) { try loadDrawing(scene: url) as! Scene }
            return Dictionary(uniqueKeysWithValues: s.sweptPoseView().map { ("\($0.key)", $0.value.map { "\(String(describing: $0))" }) })
        }
        let one = try sweep(1)
        XCTAssertFalse(one.isEmpty)
        XCTAssertEqual(one, try sweep(8))
    }

    func testAMovieWithNoMovingParamIsUnchanged() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
        for name in ["rig.liven", "expressions.liven"] {
            let s = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent(name)) as? Scene)
            XCTAssertTrue(s.paramTracks.isEmpty, name)
            XCTAssertTrue(s.actors.allSatisfy { $0.paramUse == nil }, name)
        }
    }

    /// A moving param's formula is worked out once a frame for its use, however many formulas read it, in a movie
    /// that reads no other moment as well as in one that does. Its `fn` takes a word, so nothing else keeps it.
    func testAFormulaParamIsWorkedOutOnceAFrame() throws {
        let reader = "\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [4, 4]\nframe = { at = \"= [$yaw, $yaw]\" }\n"
        let member = "[params]\nyaw = 0\n" + String(repeating: reader, count: 12)
        let movie = head + "bingo = \"\"\"\nfn slow(w, x) = if w == 'a' then x * 2 else x\n\"\"\"\n"
            + "\n[[shape]]\ncast-member = \"many\"\nid = \"a\"\nat = [200, 200]\nwith = { yaw = \"= slow('a', t)\" }\n"
        let at = try write(movie, props: ["many": member])
        let (_, rows) = try BingoProfile.during { try loadDrawing(scene: at) }
        let calls = try XCTUnwrap(rows.first { $0.name == "fn slow" || $0.name == "slow" }).calls
        // 91 frames and twelve shapes that each read it twice: once a frame is about 91, once a read 2,184.
        XCTAssertGreaterThanOrEqual(calls, 91)
        XCTAssertLessThan(calls, 91 * 3, "the param's formula was worked out \(calls) times over 91 frames")
    }
}
