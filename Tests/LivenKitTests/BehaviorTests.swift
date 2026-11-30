import XCTest
@testable import LivenKit

/// `behave` in a scene and in a cast member file: each use expanded in the Bingo pass into the thing's `frame` chains, its
/// physics and its echo, with the behavior files written beside the scene in `behaviors/`.
final class BehaviorTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-behave-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        try behavior("orbit", """
            summary = "Circles a point or a thing."
            [params]
            around = { kind = "place" }
            radius = 120
            period = 4
            [frame]
            at = "= $around + polar($radius, turn(t / $period))"
            """)
        try behavior("shift", "summary = \"Moves over by `dx`.\"\n[params]\ndx = 10\n[frame]\nat = \"= pose + [$dx, 0]\"\n")
        try behavior("double", "summary = \"Doubles its place.\"\n[frame]\nat = \"= pose * 2\"\n")
        try behavior("nudge", "summary = \"Moves five to the right.\"\n[frame]\nat = \"= pose + [5, 0]\"\n")
        try behavior("track", "summary = \"Stands under a thing.\"\n[params]\nof = { kind = \"thing\" }\n[frame]\nat = \"= at($of) + [0, 50]\"\n")
        try behavior("late", "summary = \"Moves by its start.\"\n[params]\nstart = { kind = \"time\", default = 0 }\n[frame]\nat = \"= pose + [$start * 100, 0]\"\n")
        try behavior("heavy", "summary = \"Heavy and pulled home.\"\n[physics]\nmass = 3\ndrag = 0.5\nspring = { to = [0, 0], stiffness = 10 }\n")
        try behavior("trail", "summary = \"Leaves a trail.\"\n[echo]\ncount = 3\n")
        try behavior("grow", "summary = \"Grows.\"\n[frame]\nsize = \"= pose * 2\"\n")
        try behavior("bad", "summary = \"Breaks.\"\n[frame]\nat = \"= pose / 0\"\n")
        try behavior("tug", "summary = \"Pulled by a thing.\"\n[params]\nto = { kind = \"place\" }\nfrom = { kind = \"time\", default = 0 }\n[physics]\nfrom = \"$from\"\nspring = { to = \"$to\", stiffness = 5 }\n")
        try behavior("rough", "summary = \"Collides roughly.\"\n[physics]\nfrom = 0\ncollide = { bounce = 0.2, friction = 0.8 }\n")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func behavior(_ name: String, _ text: String) throws { try write(text, "behaviors/\(name).toml") }

    let head = "size = [1000, 1000]\nfps = 30\nend = 2\n"

    func scene(_ body: String) throws -> Scene {
        try write(head + body, "scene.liven")
        guard let s = try loadDrawing(scene: scratch.appendingPathComponent("scene.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ body: String, line: UInt = #line) -> String {
        do {
            _ = try scene(body)
            XCTFail("loaded", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    func disc(_ keys: String, at: String = "[100, 100]") -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = \(at)\nsize = 40\n\(keys)\n"
    }

    /// Where the `n`th shape stands in its group's space at `t`.
    func place(_ s: Scene, _ n: Int, _ t: Double = 1) -> (x: Double, y: Double) {
        let p = s.pose(s.actors[n], t)?.0 ?? s.restFrame(s.actors[n])
        return (p.x, p.y)
    }

    func assertPlace(_ s: Scene, _ n: Int, _ want: (Double, Double), at t: Double = 1, _ why: String = "", line: UInt = #line) {
        let got = place(s, n, t)
        XCTAssertEqual(got.x, want.0, accuracy: 1e-9, "x \(why)", line: line)
        XCTAssertEqual(got.y, want.1, accuracy: 1e-9, "y \(why)", line: line)
    }

    // MARK: - Chains

    func testAUseIsAOneLinkChain() throws {
        let s = try scene(disc("behave = { use = \"orbit\", around = [400, 300], radius = 100 }"))
        XCTAssertEqual(s.actors[0].frame["at"]?.map(\.path), ["shape[0].behave (orbit).frame.at"])
        // A quarter turn at 1 s of a 4 s period: 90 degrees, straight down.
        assertPlace(s, 0, (400, 400))
    }

    func testUsesRunInOrderWithTheThingsOwnLast() throws {
        let one = try scene(disc("behave = [{ use = \"shift\", dx = 10 }, \"double\"]\nframe = { at = \"= pose + [1, 0]\" }"))
        assertPlace(one, 0, (221, 200), "shifted, doubled, then its own")
        XCTAssertEqual(one.actors[0].frame["at"]?.map(\.path), ["shape[0].behave[0] (shift).frame.at", "shape[0].behave[1] (double).frame.at", "shape[0].frame.at"])
        let other = try scene(disc("behave = [\"double\", { use = \"shift\", dx = 10 }]\nframe = { at = \"= pose + [1, 0]\" }"))
        assertPlace(other, 0, (211, 200), "doubled, shifted, then its own")
        let bare = try scene(disc("behave = [{ use = \"shift\", dx = 10 }, \"double\"]"))
        assertPlace(bare, 0, (220, 200), "with no formula of its own")
    }

    func testASceneWhoseOnlyBingoIsBehaveEntersThePass() throws {
        let s = try scene(disc("behave = \"nudge\""))
        assertPlace(s, 0, (105, 100))
    }

    func testACastMemberFileWhoseOnlyBingoIsBehave() throws {
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [0, 0]\nbehave = \"nudge\"\n", "props/dot.toml")
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [5, 0]\n", "props/plain.toml")
        let s = try scene("\n[[shape]]\ncast-member = \"dot\"\nat = [400, 400]\n\n[[shape]]\ncast-member = \"plain\"\nat = [400, 400]\n")
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[0], 1)?.0).x, try XCTUnwrap(s.framePose(s.actors[1], 1)?.0).x, accuracy: 1e-9)
        // Drawn alone, it moves the same.
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/dot.toml"), scene: scratch.appendingPathComponent("scene.liven"))
        let plain = try loadDrawing(castMember: scratch.appendingPathComponent("props/plain.toml"), scene: scratch.appendingPathComponent("scene.liven"))
        XCTAssertEqual(try XCTUnwrap(alone.framePose(alone.actors[0], 1)?.0).x, try XCTUnwrap(plain.framePose(plain.actors[0], 1)?.0).x, accuracy: 1e-9)
    }

    func testABehaviorOnACastMemberUse() throws {
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [0, 0]\n", "props/dot.toml")
        let s = try scene("\n[[shape]]\ncast-member = \"dot\"\nid = \"d\"\nat = [400, 400]\nbehave = \"nudge\"\n")
        let g = try XCTUnwrap(s.groups.first { $0.name == "d" })
        XCTAssertEqual(g.frame["at"]?.count, 1)
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[0], 1)?.0).x, 405, accuracy: 1e-9)
    }

    func testEachCopyWorksItsUseOut() throws {
        let s = try scene(disc("each = 3\nbehave = { use = \"shift\", dx = \"= i * 10\" }"))
        for k in 0..<3 { assertPlace(s, k, (100 + Double(k) * 10, 100), "copy \(k)") }
    }

    func testAThingParamFollowsACopiedGroup() throws {
        let s = try scene("""

            [group.pair]
            each = 2
            at = [0, 0]

            [[shape]]
            kind = "disc"
            color = "blue"
            id = "lead"
            in = "pair"
            size = 20
            at = "= [100 + i * 100, 100]"

            [[shape]]
            kind = "disc"
            color = "red"
            in = "pair"
            size = 20
            at = [0, 0]
            behave = { use = "track", of = "lead" }
            """)
        let tails = s.actors.indices.filter { s.actors[$0].frame["at"] != nil }
        XCTAssertEqual(tails.count, 2)
        XCTAssertEqual(tails.map { place(s, $0).x }.sorted(), [100, 200])
        XCTAssertTrue(tails.allSatisfy { place(s, $0).y == 150 })
    }

    func testATimeParamReadsTheBeats() throws {
        let s = try scene("[beats]\npop = 1\n" + disc("behave = { use = \"late\", start = \"pop+0.2\" }"))
        assertPlace(s, 0, (220, 100))
        XCTAssertTrue(refusal(disc("behave = { use = \"late\", start = \"pop+0.2\" }")).contains("names the beat `pop`"))
    }

    // MARK: - Physics and echo

    func testPhysicsIsMergedWithTheThingsOwn() throws {
        let s = try scene(disc("behave = \"heavy\"\nphysics = { mass = 2, spring = { to = [100, 100], stiffness = 4 } }"))
        let p = try XCTUnwrap(s.actors[0].physics)
        XCTAssertEqual(p.mass, 2, "its own over the behavior's")
        XCTAssertEqual(p.drag, 0.5, "the behavior's where it has none")
        XCTAssertEqual(p.springs.count, 2, "springs joined")
    }

    func testAPlaceParamInPhysicsIsTheBareName() throws {
        let s = try scene(disc("id = \"anchor\"", at: "[500, 500]") + disc("behave = { use = \"tug\", to = \"anchor\" }"))
        XCTAssertEqual(s.actors[1].physics?.springs.count, 1)
        XCTAssertNotNil(s.actors[1].physics?.springs.first?.target)
    }

    func testEchoIsTakenWhereTheThingHasNone() throws {
        XCTAssertEqual(try scene(disc("behave = \"trail\"")).actors[0].echo?.count, 3)
        XCTAssertEqual(try scene(disc("behave = \"trail\"\necho = { count = 5 }")).actors[0].echo?.count, 5)
    }

    /// A thing's own `collide` is merged over its behavior's key by key: the friction the behavior gave stays under
    /// the thing's own bounce, and a later use's table is merged over an earlier one's the same way.
    func testABehaviorsCollideIsKeptUnderAThingsOwn() throws {
        let s = try scene(disc("behave = \"rough\"\nphysics = { collide = { bounce = 0.9 } }"))
        XCTAssertEqual(s.actors[0].physics?.collide, Physics.Collide(bounce: 0.9, friction: 0.8))
        try behavior("bouncy", "summary = \"Bounces.\"\n[physics]\ncollide = { bounce = 0.7 }\n")
        let two = try scene(disc("behave = [\"rough\", \"bouncy\"]"))
        XCTAssertEqual(two.actors[0].physics?.collide, Physics.Collide(bounce: 0.7, friction: 0.8))
    }

    /// A `physics` on a thing with a behavior's physics that is no table is refused, never quietly dropped.
    func testAPhysicsThatIsNoTableIsRefusedUnderABehavior() {
        let why = refusal(disc("behave = \"rough\"\nphysics = true"))
        XCTAssertTrue(why.contains("`shape[0].physics` is true: it is a table"), why)
    }

    /// A `thing` or `place` param holding a quote mark is refused at the use, naming the param.
    func testANameThatCannotBeQuotedIsRefusedAtTheUse() {
        var why = refusal(disc("behave = { use = \"track\", of = \"Ann's\" }"))
        XCTAssertTrue(why.contains("`shape[0].behave` (track): `of` is `Ann's`: a thing's name a behavior reads is quoted"), why)
        why = refusal(disc("behave = { use = \"orbit\", around = \"it's\" }"))
        XCTAssertTrue(why.contains("(orbit): `around` is `it's`"), why)
    }

    // MARK: - Refusals

    func testAUseIsRefused() {
        XCTAssertTrue(refusal(disc("behave = \"track\"")).contains("`shape[0].behave` (track) needs `of`"))
        XCTAssertTrue(refusal(disc("behave = { use = \"shift\", dx = \"far\" }")).contains("`shape[0].behave` (shift): `dx` is a number"))
        XCTAssertTrue(refusal(disc("behave = { use = \"shift\", dy = 1 }")).contains("`shape[0].behave` (shift): `dy` is not a param of the behavior (it has: dx)"))
        XCTAssertTrue(refusal(disc("behave = \"nothing\"")).contains("`shape[0].behave`: no behavior `nothing`"))
        XCTAssertTrue(refusal(disc("behave = 3")).contains("it is a behavior's name"))
    }

    func testAGroupTakesNoSizeBehavior() {
        let text = "\n[group.ring]\nat = [0, 0]\nbehave = \"grow\"\n" + disc("in = \"ring\"")
        XCTAssertTrue(refusal(text).contains("`group.ring.behave` (grow): a group is sized by `scale`, so its behaviors take no `frame.size`"))
    }

    func testAListTheFileWritesUnderFrameIsRefused() {
        XCTAssertTrue(refusal(disc("behave = \"nudge\"\nframe = { at = [\"= pose\"] }")).contains("a value under `frame` is a formula"))
    }

    func testAFailureNamesTheUseAndTheBehavior() {
        let why = refusal(disc("behave = [\"nudge\", \"bad\"]"))
        XCTAssertTrue(why.contains("`shape[0].behave[1] (bad).frame.at` is `= pose / 0`"), why)
    }

    // MARK: - What it was made from, and `--eval`

    func testABehaviorsFileIsASource() throws {
        let s = try scene(disc("behave = \"nudge\""))
        XCTAssertTrue(s.env.sources.contains { $0.lastPathComponent == "nudge.toml" })
    }

    func testEvalOnAThingWithOnlyBehaviorsUsesTheScenesNames() throws {
        let s = try scene("bingo = \"let base = 7\"\n" + disc("id = \"dot\"\nbehave = \"nudge\""))
        XCTAssertEqual(try ValueText.eval("= base", scene: s, at: 1, thing: "dot"), "7")
        XCTAssertEqual(try ValueText.eval("= place", scene: s, at: 1, thing: "dot", key: "tilt"), Bingo.Value.point(105, 100).description)
    }

    func testEvalOnAThingNamedLikeBehaveUsesItsOwnFormula() throws {
        // A group whose name begins `behave` is no behavior's link: its own formula's scope, with its copy's `i`, is used.
        let s = try scene("[group.behaves]\nat = [100, 100]\neach = 2\nframe = { at = \"= pose + [i, 0]\" }\n" + disc("in = \"behaves\""))
        XCTAssertEqual(try ValueText.eval("= i", scene: s, at: 1, thing: "behaves-2"), "1")
    }
}
