import XCTest
@testable import LivenKit

/// A `[[go]]` that sets a sprite's face and its head: `expression`, `face` and `head` beside `to` or with none. The
/// face's things move and nothing else does, a go to a pose moves no thing of a face, and the head's setting is added
/// to whatever its pose gives the part `head`.
final class FaceGoTests: XCTestCase {
    var scratch: URL!
    static let set = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/faces/set")
    static let faceNames = ["eyes", "eye-left", "eye-right", "lid-left", "lid-right", "brow-left", "brow-right", "mouth"]

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-face-go-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A kid wearing the tests' set on a head that rests turned by −5, with an arm, two poses, one of which turns the
    /// head, a blink, and a small form under 80 px.
    func kid(face: Bool = true, poses: Bool = true) -> String {
        """
        height = 240

        [params]
        skin = "#c0c0c0"

        [group.head]
        joint = [0, -20]
        tilt = -5

        [group.arm]
        joint = [20, 0]

        \(face ? "[face]\nset = \"testface\"\nat = [0, -40]\nafter = \"skull\"\n\n[gesture.blink]\neyes = { at = 0, dur = 0.16, fade = 1 }" : "")

        \(poses ? "[pose.wave]\narm = { tilt = 40 }\nhead = { tilt = 10 }\n\n[pose.lean]\narm = { tilt = 20 }" : "")

        [form.small]
        height = 240
        under = 80

        [[form.small.shape]]
        kind = "disc"
        color = "#000000"
        size = 6
        at = [0, 0]

        [[shape]]
        id = "skull"
        in = "head"
        kind = "rect"
        color = "$skin"
        shadow = false
        at = [0, -40]
        size = [60, 60]

        [[shape]]
        id = "sleeve"
        in = "arm"
        kind = "rect"
        color = "#404040"
        shadow = false
        at = [30, 0]
        size = [40, 10]
        """
    }

    /// A movie in the scratch folder holding one sprite of `member`, `kid-a`, with `use` written on it, and `more`
    /// after it, read with the tests' set among its styles.
    func scene(_ member: String? = nil, use: String = "", more: String = "") throws -> Scene {
        try Data((member ?? kid()).utf8).write(to: scratch.appendingPathComponent("props/kid.toml"))
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        let text = "size = [400, 300]\nfps = 30\nend = 4\n\n[style]\nname = \"neomod\"\n\n[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\n\(use)\n\n\(more)"
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at, styles: Self.set) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ member: String? = nil, use: String = "", more: String = "", line: UInt = #line) -> String {
        do {
            _ = try scene(member, use: use, more: more)
            XCTFail("not refused", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// The sprite's things by the name it gives them: its parts' groups and the eyes' group, then its face's shapes
    /// and its own by `id`.
    func things(_ s: Scene) -> [String: Scene.Actor] {
        var out: [String: Scene.Actor] = [:]
        for g in s.groups where g.name.hasPrefix("kid-a/") { out[String(g.name.dropFirst(6))] = g }
        let face = s.actors.indices.filter { s.isFaceShape($0) }
        for (name, n) in zip(Self.faceNames.dropFirst(), face) { out[name] = s.actors[n] }
        return out
    }

    /// The names of the things a go made a move of, sorted.
    func moved(_ s: Scene) -> [String] {
        things(s).filter { $0.value.moves.contains { $0.state != nil } }.keys.sorted()
    }

    func made(_ s: Scene, _ name: String) throws -> [Scene.Move] {
        try XCTUnwrap(things(s)[name], name).moves.filter { $0.state != nil }
    }

    /// Each segment's end point of an outline, in the set's box.
    func ends(_ d: PathData?) throws -> [[Double]] {
        try XCTUnwrap(d).subpaths.flatMap { s in [s.start] + s.segments.map(\.end) }.map { [Double($0.x), Double($0.y)] }
    }

    // MARK: What a go moves

    func testAnExpressionAloneMovesOnlyTheFace() throws {
        // `grin` over the tests' `rest`: the lids open from half, the left brow rises half way, the right comes half
        // way down from raised, and the mouth stays a smile.
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nexpression = \"grin\"\nat = 1\ndur = 0.5")
        XCTAssertEqual(moved(s), ["brow-left", "brow-right", "lid-left", "lid-right"])
        for name in ["head", "arm"] { XCTAssertTrue(try made(s, name).isEmpty, "\(name) is no thing of the face") }
        // Each morphs to its part's outline: the left brow half way to raised, 5 px up.
        let brow = try XCTUnwrap(try made(s, "brow-left").first)
        XCTAssertEqual(try ends(brow.outline?.to), [[101, 108], [115, 107], [115, 104], [101, 105], [101, 108]])
        XCTAssertEqual([brow.at, brow.dur], [1, 0.5])
        // The go is on the ruler by its expression, the sprite still in the pose it was in.
        XCTAssertEqual(s.goes, [SceneSchedule.Go(index: 0, state: "rest", time: 1, use: "kid-a", face: "grin")])
        XCTAssertEqual(brow.state?.face, "grin")
        XCTAssertEqual(brow.state?.state, "rest")
    }

    func testAGoToAPoseAloneMovesNoThingOfTheFace() throws {
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nto = \"wave\"\nat = 1")
        XCTAssertEqual(moved(s), ["arm", "head"])
        for name in Self.faceNames { XCTAssertTrue(try made(s, name).isEmpty, "\(name) is the face's") }
        XCTAssertEqual(s.goes, [SceneSchedule.Go(index: 0, state: "wave", time: 1, use: "kid-a")])
        XCTAssertNil(try made(s, "arm").first?.state?.face)
    }

    func testAFaceTableChangesOnlyWhatItNames() throws {
        // The tests' shut lid hides its eye, so the right eye fades with it.
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nface = { lid-right = \"shut\" }\nat = 1")
        XCTAssertEqual(moved(s), ["eye-right", "lid-right"])
        XCTAssertEqual(try made(s, "eye-right").first?.opacity, 0)
        XCTAssertEqual(s.goes.first?.face, "face")
        // A lid that hides nothing moves alone.
        let half = try scene(use: "face = { lids = \"open\" }", more: "[[go]]\nuse = \"kid-a\"\nface = { lid-right = \"half\" }\nat = 1")
        XCTAssertEqual(moved(half), ["lid-right"])
    }

    func testTheEyesTakeTheirScaleAndTheirGaze() throws {
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nexpression = \"look\"\nat = 1")
        // `look` opens the eyes wide, 9 px by the set's 1.5, and turns them the set's reach of 3 px right of [0, -20].
        XCTAssertEqual(try made(s, "eye-left").first?.size, [13.5, 13.5])
        XCTAssertEqual(try made(s, "eye-right").first?.size, [13.5, 13.5])
        XCTAssertEqual(try made(s, "eyes").first?.to, [3, -20])
        // Going back to `rest` puts each where the sprite is written.
        let back = try scene(more: "[[go]]\nuse = \"kid-a\"\nexpression = \"look\"\nat = 1\n\n[[go]]\nuse = \"kid-a\"\nexpression = \"rest\"\nat = 2")
        XCTAssertEqual(try made(back, "eye-left").map(\.size), [[13.5, 13.5], [9, 9]])
        XCTAssertEqual(try made(back, "eyes").map(\.to), [[3, -20], [0, -20]])
    }

    func testAPoseAndAnExpressionMoveTogether() throws {
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nto = \"wave\"\nexpression = \"grin\"\nat = 1")
        XCTAssertEqual(moved(s), ["arm", "brow-left", "brow-right", "head", "lid-left", "lid-right"])
        for name in moved(s) { XCTAssertEqual(try made(s, name).map(\.at), [1], name) }
        XCTAssertEqual(s.goes, [SceneSchedule.Go(index: 0, state: "wave", time: 1, use: "kid-a", face: "grin")])
    }

    func testStaggerMovesBrowsLidsEyesAndMouthInTheSetsOrder() throws {
        // From the tests' `rest` to `blank`-like: every family changes.
        let face = "face = { brows = \"raised\", lids = \"shut\", eyes = \"wide\", mouth = \"flat\" }"
        let s = try scene(use: "face = { brow-right = \"level\" }", more: "[[go]]\nuse = \"kid-a\"\n\(face)\nat = 1\nstagger = 0.1")
        let starts = try ["brow-left", "brow-right", "lid-left", "lid-right", "eye-left", "eye-right", "mouth"].map { try XCTUnwrap(try made(s, $0).first?.at, $0) }
        for (k, at) in starts.enumerated() { XCTAssertEqual(at, 1 + 0.1 * Double(k), accuracy: 1e-9) }
        XCTAssertTrue(try made(s, "eyes").isEmpty, "the eyes look where they did")
    }

    func testASecondGoStartsWhereTheFirstLeftEachThing() throws {
        let gos = """
        [[go]]
        use = "kid-a"
        face = { brow-left = "raised" }
        at = 1

        [[go]]
        use = "kid-a"
        face = { mouth = "flat" }
        at = 2

        [[go]]
        use = "kid-a"
        expression = "rest"
        at = 3
        """
        let s = try scene(more: gos)
        // The second names the mouth alone, so the brow stays raised and is not moved again until `rest`.
        XCTAssertEqual(try made(s, "brow-left").map(\.at), [1, 3])
        XCTAssertEqual(try made(s, "mouth").map(\.at), [2, 3])
        XCTAssertTrue(try made(s, "brow-right").isEmpty, "it rests raised and no go changes it")
        // Back at `rest` the brow morphs from raised to level.
        let back = try XCTUnwrap(try made(s, "brow-left").last?.outline)
        XCTAssertEqual(try ends(back.from).first, [101, 103])
        XCTAssertEqual(try ends(back.to).first, [101, 113])
        // A go that asks for what the face already shows moves nothing.
        let same = try scene(more: "[[go]]\nuse = \"kid-a\"\nexpression = \"rest\"\nat = 1")
        XCTAssertEqual(moved(same), [])
    }

    // MARK: The head

    func testAHeadGoAddsToThePosesTilt() throws {
        let gos = """
        [[go]]
        use = "kid-a"
        to = "wave"
        at = 1

        [[go]]
        use = "kid-a"
        head = { tilt = -6, by = [2, 3] }
        at = 2

        [[go]]
        use = "kid-a"
        to = "lean"
        at = 3

        [[go]]
        use = "kid-a"
        head = {}
        at = 3.5
        """
        let s = try scene(more: gos)
        let head = try made(s, "head")
        // `wave` turns the head to 10; the head go adds −6 and moves it; `lean` gives the head nothing, so it goes
        // back to its written −5, keeping the setting; and an empty `head` puts the setting down.
        XCTAssertEqual(head.map(\.at), [1, 2, 3, 3.5])
        XCTAssertEqual(head.map(\.tilt), [10, 4, -11, -5])
        XCTAssertEqual(head.map(\.to), [[0, -20], [2, -17], [2, -17], [0, -20]])
        // The head go moves the head alone, and is on the ruler in the pose the sprite is in.
        XCTAssertEqual(try made(s, "arm").map(\.at), [1, 3])
        XCTAssertEqual(s.goes.map(\.state), ["wave", "wave", "lean", "lean"])
        XCTAssertEqual(s.goes.map(\.face), [nil, "face", nil, "face"])
    }

    func testASpritesOwnHeadIsKeptThroughAPose() throws {
        // The sprite writes its head 6 further over: at rest −11, and in `wave`, whose head is 10, at 4.
        let s = try scene(use: "head = { tilt = -6 }", more: "[[go]]\nuse = \"kid-a\"\nto = \"wave\"\nat = 1\n\n[[go]]\nuse = \"kid-a\"\nto = \"rest\"\nat = 2")
        XCTAssertEqual(try made(s, "head").map(\.tilt), [4, -11])
    }

    func testAPoseAndAHeadInOneGo() throws {
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nto = \"lean\"\nhead = { tilt = 8 }\nat = 1")
        XCTAssertEqual(moved(s), ["arm", "head"])
        XCTAssertEqual(try made(s, "head").map(\.tilt), [3])
    }

    // MARK: With the rest of a sprite

    func testABlinkStillFadesTheEyesDuringAFaceGo() throws {
        let s = try scene(use: "play = { gesture = \"blink\", at = 1.1 }", more: "[[go]]\nuse = \"kid-a\"\nexpression = \"look\"\nat = 1\ndur = 0.5")
        let eyes = try XCTUnwrap(things(s)["eyes"])
        XCTAssertEqual(eyes.accents.map(\.at), [1.1])
        XCTAssertEqual(eyes.moves.filter { $0.state != nil }.map(\.at), [1])
    }

    func testAMemberWithAFaceAndNoPosesTakesAFaceGo() throws {
        let s = try scene(kid(poses: false), more: "[[go]]\nuse = \"kid-a\"\nexpression = \"grin\"\nat = 1")
        XCTAssertEqual(moved(s), ["brow-left", "brow-right", "lid-left", "lid-right"])
        XCTAssertTrue(refusal(kid(poses: false), more: "[[go]]\nuse = \"kid-a\"\nto = \"wave\"\nat = 1").contains("`go[0].use` names `kid-a`, which is no use of a cast member with poses"))
    }

    func testAMovieOwnExpressionIsGoneTo() throws {
        let s = try scene(more: "[expression.perk]\nbrow-left = \"raised\"\n\n[[go]]\nuse = \"kid-a\"\nexpression = \"perk\"\nat = 1")
        // Every part `perk` does not name goes to its neutral: the lids open, the right brow level, the mouth flat.
        XCTAssertEqual(moved(s), ["brow-left", "brow-right", "lid-left", "lid-right", "mouth"])
        XCTAssertEqual(s.goes.first?.face, "perk")
    }

    func testASmallerFormRestsAndSaysSo() throws {
        let gos = "[[go]]\nuse = \"kid-a\"\nexpression = \"grin\"\nat = 1\n\n[[go]]\nuse = \"kid-a\"\nto = \"wave\"\nhead = { tilt = 3 }\nat = 2"
        let s = try scene(use: "size = 60", more: gos)
        XCTAssertEqual(moved(s), [])
        XCTAssertTrue(s.goes.isEmpty)
        XCTAssertEqual(s.rigNotes, ["`go[0]`: `kid-a` is drawn in its `small` form, so its go to `grin` moves nothing",
                                    "`go[1]`: `kid-a` is drawn in its `small` form, so its go to `wave` and of its head moves nothing"])
    }

    func testAnOverlapNamesAFaceGoByItsExpression() throws {
        let s = try scene(more: "[[go]]\nuse = \"kid-a\"\nexpression = \"grin\"\nat = 1\ndur = 1\n\n[[go]]\nuse = \"kid-a\"\nexpression = \"rest\"\nat = 1.5")
        XCTAssertTrue(s.goNotes.contains { $0.hasPrefix("`kid-a/brow-left`: `kid-a`'s go to `rest` starts at 1.50 while `kid-a`'s go to `grin` runs from 1.00 to 2.00") }, "\(s.goNotes)")
    }

    func testAFaceThingUnderAClockIsRefused() {
        let message = refusal(use: "clock = { mode = \"loop\", span = 2 }", more: "[[go]]\nuse = \"kid-a\"\nexpression = \"grin\"\nat = 1")
        XCTAssertTrue(message.contains("clock: a state's change is on the movie's time"), message)
    }

    func testAFaceUnderAForwardOnceChangesAtTheMoviesTime() throws {
        let s = try scene(use: "clock = { start = 1 }", more: "[[go]]\nuse = \"kid-a\"\nexpression = \"grin\"\nat = 3")
        let all = things(s).values.flatMap { $0.moves.filter { $0.state != nil } }
        XCTAssertFalse(all.isEmpty, "\(moved(s))")
        XCTAssertEqual(Set(all.map(\.at)), [2])
    }

    // MARK: Refusals

    func testWhatAGoRefuses() {
        func go(_ text: String, member: String? = nil) -> String { refusal(member, more: "[[go]]\nuse = \"kid-a\"\nat = 1\n\(text)") }
        XCTAssertTrue(go("expression = \"smg\"").contains("`go[0].expression` names `smg`, which is no expression of the movie or of the face set `testface` (there are: grin, look, rest)"))
        XCTAssertTrue(go("face = { mouth = \"smle\" }").contains("`go[0].face.mouth` names `smle`, which is no state of the mouth in the face set `testface` (there are: flat, smile)"))
        XCTAssertTrue(go("face = { lips = \"flat\" }").contains("`go[0].face.lips` is not a part of a face"))
        XCTAssertTrue(go("face = { mouth = { to = \"smile\", amount = 2 } }").contains("`go[0].face.mouth.amount` is how far toward the state the part goes, from 0 to 1"))
        XCTAssertTrue(go("head = { turn = 3 }").contains("`go[0].head.turn` is not a key of a head's setting"))
        XCTAssertTrue(go("expression = \"grin\"", member: kid(face: false)).contains("`go[0].expression`: the cast member `kid` has no `[face]`"))
        XCTAssertTrue(go("").contains("`go[0]` needs `to`, the pose it goes to (there are: lean, wave, rest)"))
        XCTAssertTrue(go("", member: kid(poses: false)).contains("`go[0]` needs `expression`, `face` or `head`: what it sets of `kid-a`"))
        // With no `use` there is no sprite whose face it would be.
        XCTAssertTrue(refusal(more: "[[go]]\nat = 1\nexpression = \"grin\"").contains("`go[0].expression`: a go sets a face and a head with `use`, the sprite whose they are"))
    }

    // MARK: A member drawn alone

    func testAPoseAndAnExpressionAreDrawnTogether() throws {
        try Data(kid().utf8).write(to: scratch.appendingPathComponent("props/kid.toml"))
        let url = scratch.appendingPathComponent("props/kid.toml")
        let s = try loadDrawing(castMember: url, style: "neomod", styles: Self.set, pose: "wave", expression: "grin")
        // The pose is gone to, and the face is written in the expression: the lids open, where the kid rests them half down.
        let arm = try XCTUnwrap(s.groups.first { $0.name.hasSuffix("/arm") })
        XCTAssertEqual(arm.moves.map(\.tilt), [40])
        let face = s.actors.indices.filter { s.isFaceShape($0) }.map { s.actors[$0] }
        XCTAssertEqual(try ends((face[2].shape as? PathShape)?.data).first, [102.5, 115.5])
        XCTAssertTrue(face.allSatisfy { $0.moves.isEmpty }, "the pose moves no thing of the face")
        // The pose alone still draws.
        XCTAssertNoThrow(try loadDrawing(castMember: url, style: "neomod", styles: Self.set, pose: "wave"))
    }

    /// `Examples/expressions.liven`: two people of the built-in cast in `neomod`. The lady goes to `surprised` with
    /// her brows leading by the go's stagger, to `smug` with her head tilted, to the movie's own `doubtful` and back
    /// to rest; the gent waves with a smile in one go and winks by one lid.
    func testTheExpressionsExample() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/expressions.liven")) as? Scene)
        let lines = s.summary
        let all = lines.joined(separator: "\n")
        XCTAssertTrue(s.rigNotes.isEmpty)
        XCTAssertTrue(s.namingNotes.isEmpty)
        // The set's order is brows, lids, eyes, mouth, each 0.08 s after the last: the first brow at the go's time
        // and the mouth last.
        let lady = lines.filter { $0.contains("(in lady/head): there from 0, goes to surprised") }
        let starts = lady.compactMap { line -> Double? in
            line.components(separatedBy: "goes to surprised ").last.flatMap { Double($0.prefix(4)) }
        }
        XCTAssertEqual(starts.sorted(), [1.2, 1.28, 1.36, 1.44, 1.68], all)
        XCTAssertTrue(lady.allSatisfy { $0.contains("goes to smug 3.20, goes to doubtful 5.60, goes to rest 7.60") }, all)
        // Her head moves at the two gos that set it, and at no other.
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group lady/head (part head of lady, in lady)") && $0.contains("3.20") && $0.contains("5.60") && !$0.contains("1.20") && !$0.contains("7.60") }, all)
        // The gent's pose and smile go together, and the wink changes one lid twice and nothing else.
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group gent/arm-right (part arm-right of gent, in gent): there from 0, goes to wave 2.00, goes to rest 6.40") }, all)
        XCTAssertEqual(lines.filter { $0.contains("(in gent/head)") && $0.contains("changes face 4.40, changes face 4.80") }.count, 1, all)
        XCTAssertEqual(lines.filter { $0.contains("changes face") }.count, 1, all)
        XCTAssertTrue(lines.contains { $0.contains("(in gent/head): there from 0, goes to smile 2.00") }, all)
        // The wink shuts one eye and leaves the smile: the picture at its middle is neither the smile's nor rest's.
        let smile = try XCTUnwrap(s.image(at: 4.0, panels: []).dataProvider?.data as Data?)
        let wink = try XCTUnwrap(s.image(at: 4.6, panels: []).dataProvider?.data as Data?)
        XCTAssertNotEqual(smile, wink)
    }
}
