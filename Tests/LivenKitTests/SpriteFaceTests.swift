import XCTest
@testable import LivenKit

/// What a sprite says of its face and its head: `expression`, `face` and `head` on the sprite, and a movie's own
/// `[expression.<name>]`. The sprite's resting values are written into its face's shapes and its head's group.
final class SpriteFaceTests: XCTestCase {
    var scratch: URL!
    static let set = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/faces/set")

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-sprite-face-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A kid wearing the tests' set on a head that rests turned by `tilt`, with a small form under 80 px.
    func kid(tilt: Double = -5, face: String = "set = \"testface\"\nat = [0, -40]\nafter = \"skull\"") -> String {
        """
        height = 240

        [params]
        skin = "#c0c0c0"

        [group.head]
        joint = [0, -20]
        tilt = \(tilt)

        [face]
        \(face)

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
        """
    }

    /// A movie in the scratch folder holding one sprite of `member` with `use` written on it, and `more` after it,
    /// read with the tests' set among its styles.
    func scene(_ member: String? = nil, use: String = "", more: String = "") throws -> Scene {
        try Data((member ?? kid()).utf8).write(to: scratch.appendingPathComponent("props/kid.toml"))
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        let text = "size = [400, 300]\nfps = 30\nend = 2\n\n[style]\nname = \"neomod\"\n\n[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\n\(use)\n\n\(more)"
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

    /// The sprite's face shapes by name: lid-left, brow-right and so on.
    func shapes(_ s: Scene) -> [String: Scene.Actor] {
        let names = ["eye-left", "eye-right", "lid-left", "lid-right", "brow-left", "brow-right", "mouth"]
        let face = s.actors.indices.filter { s.isFaceShape($0) }
        return Dictionary(uniqueKeysWithValues: zip(names, face.map { s.actors[$0] }))
    }

    /// Each segment's end point of the shape's outline, in the set's box.
    func ends(_ a: Scene.Actor) throws -> [[Double]] {
        let d = try XCTUnwrap((a.shape as? PathShape)?.data)
        return d.subpaths.flatMap { s in [s.start] + s.segments.map(\.end) }.map { [Double($0.x), Double($0.y)] }
    }

    func setting(_ s: Scene) throws -> FaceSetting { try XCTUnwrap(s.expandedFaces.first).rest }

    // MARK: The setting

    func testWithNothingWrittenTheSpriteRests() throws {
        let rest = try setting(try scene())
        XCTAssertEqual(rest.parts[.lidLeft]?.state, "half")
        XCTAssertEqual(rest.parts[.browRight]?.state, "raised")
        XCTAssertEqual(rest.parts[.browLeft]?.state, "level")
        XCTAssertEqual(rest.parts[.mouth]?.state, "smile")
    }

    func testAnExpressionReplacesTheWholeFace() throws {
        let s = try scene(use: "expression = \"grin\"")
        let grin = try setting(s)
        // What `grin` does not name is at its neutral: the lids open, though the kid rests with them half down.
        XCTAssertEqual(grin.parts[.lidLeft]?.state, "open")
        XCTAssertEqual(grin.parts[.lidRight]?.state, "open")
        XCTAssertEqual(grin.parts[.browLeft]?.state, "raised")
        XCTAssertEqual(grin.parts[.browLeft]?.amount, 0.5)
        XCTAssertEqual(grin.parts[.mouth]?.state, "smile")
        // At an amount between, the brow is the blend, written out: the level brow 5 px higher.
        let face = shapes(s)
        XCTAssertEqual(try ends(face["brow-left"]!), [[101, 108], [115, 107], [115, 104], [101, 105], [101, 108]])
        XCTAssertEqual(try ends(face["brow-right"]!), [[139, 108], [125, 107], [125, 104], [139, 105], [139, 108]], "the right is the left mirrored")
        // At amount 1 the state is its outline as written.
        XCTAssertEqual(face["mouth"]!.shape.flatMap { ($0 as? PathShape)?.data.text },
                       "M 110 135 L 126 135 Q 130 135 132 131 L 134 132 Q 132 138 126 138 L 110 138 Z")
        // `rest` is the member's own resting face.
        XCTAssertEqual(try setting(try scene(use: "expression = \"rest\"")).parts[.lidLeft]?.state, "half")
    }

    func testFaceChangesWhatItNamesOverTheExpression() throws {
        let s = try scene(use: "expression = \"grin\"\nface = { mouth = \"flat\", lid-left = \"shut\" }")
        let f = try setting(s)
        XCTAssertEqual(f.parts[.mouth]?.state, "flat")
        XCTAssertEqual(f.parts[.lidLeft]?.state, "shut")
        XCTAssertEqual(f.parts[.lidRight]?.state, "open")
        XCTAssertEqual(f.parts[.browLeft]?.state, "raised", "what `face` does not name is the expression's")
        // A shut lid hides its eye: the left eye is drawn at the lid's `eye`, 0.
        XCTAssertEqual(shapes(s)["eye-left"]?.opacity, 0)
        XCTAssertEqual(shapes(s)["eye-right"]?.opacity, 1)
        // With no expression, `face` changes the member's rest.
        let over = try setting(try scene(use: "face = { brows = \"raised\" }"))
        XCTAssertEqual(over.parts[.browLeft]?.state, "raised")
        XCTAssertEqual(over.parts[.lidLeft]?.state, "half")
    }

    func testASidesKeyWinsOverBothWhateverTheOrder() throws {
        for written in ["{ lid-right = \"shut\", lids = \"half\" }", "{ lids = \"half\", lid-right = \"shut\" }"] {
            let f = try setting(try scene(use: "face = \(written)"))
            XCTAssertEqual(f.parts[.lidLeft]?.state, "half", written)
            XCTAssertEqual(f.parts[.lidRight]?.state, "shut", written)
        }
    }

    func testAnAmountBlendsFromTheNeutral() throws {
        let s = try scene(use: "face = { lids = { to = \"shut\", amount = 0.5 } }")
        let face = shapes(s)
        // An open lid's lower edge is at 115.5 and a shut one's at 125.5: halfway is 120.5.
        XCTAssertEqual(try ends(face["lid-left"]!).map { $0[1] }, [120.5, 120.5, 115, 115, 120.5])
        XCTAssertEqual(face["eye-left"]?.opacity, 0.5, "the eye fades as far as the lid comes down")
    }

    func testGazeMovesTheEyesAndAStateScalesThem() throws {
        let s = try scene(use: "expression = \"look\"")
        let eyes = try XCTUnwrap(s.groups.first { $0.name == "kid-a/eyes" })
        // The point between the eyes, [0, -40], from the head's joint at [0, -20], moved the set's reach of 3 px right.
        XCTAssertEqual([eyes.x, eyes.y], [3, -20])
        XCTAssertEqual(shapes(s)["eye-left"]?.w, 13.5, "the set's 9 px eye at `wide`'s 1.5")
        // A gaze is held to a length of 1.
        let far = try scene(use: "face = { gaze = [0, 2] }")
        let moved = try XCTUnwrap(far.groups.first { $0.name == "kid-a/eyes" })
        XCTAssertEqual([moved.x, moved.y], [0, -17])
    }

    // MARK: The head

    func testHeadIsAddedToThePartsOwnTiltAndPlace() throws {
        let s = try scene(use: "head = { tilt = -6, by = [2, 3] }")
        let head = try XCTUnwrap(s.groups.first { $0.name == "kid-a/head" })
        XCTAssertEqual(head.tilt, -11, accuracy: 1e-9)
        XCTAssertEqual([head.x, head.y], [2, -17])
        XCTAssertEqual(s.expandedFaces.first?.head, HeadSetting(tilt: -6, by: [2, 3]))
        // Either key may be left out.
        let still = try XCTUnwrap(try scene(use: "head = { by = [1, 0] }").groups.first { $0.name == "kid-a/head" })
        XCTAssertEqual(still.tilt, -5, accuracy: 1e-9)
    }

    // MARK: The movie's expressions

    func testAMoviesExpressionIsUsedByNameAndWins() throws {
        let own = try setting(try scene(use: "expression = \"pout\"", more: "[expression.pout]\nmouth = \"flat\"\nlids = \"shut\""))
        XCTAssertEqual(own.parts[.lidLeft]?.state, "shut")
        XCTAssertEqual(own.parts[.mouth]?.state, "flat")
        XCTAssertEqual(own.parts[.browRight]?.state, "level")
        // The movie's `grin` is used in the place of the set's.
        let grin = try setting(try scene(use: "expression = \"grin\"", more: "[expression.grin]\nmouth = \"flat\""))
        XCTAssertEqual(grin.parts[.mouth]?.state, "flat")
        XCTAssertEqual(grin.parts[.browLeft]?.state, "level")
        // An expression is checked against the set of the sprite that names it, and only there.
        XCTAssertNoThrow(try scene(more: "[expression.odd]\nmouth = \"nothing\""))
        XCTAssertEqual(refusal(use: "expression = \"odd\"", more: "[expression.odd]\nmouth = \"nothing\""),
                       "`expression.odd.mouth` names `nothing`, which is no state of the mouth in the face set `testface` (there are: flat, smile)")
        XCTAssertEqual(refusal(more: "[expression.rest]\nmouth = \"flat\""),
                       "`expression.rest`: a movie may not define `rest`, each person's own resting face")
        XCTAssertEqual(try scene(use: "expression = \"pout\"", more: "[expression.pout]\nmouth = \"flat\"").faces.first?.expressions,
                       ["grin", "look", "pout", "rest"])
    }

    // MARK: Refusals

    func testWhatASpriteRefuses() {
        XCTAssertEqual(refusal(use: "expression = \"grn\""),
                       "`shape[0].expression` names `grn`, which is no expression of the movie or of the face set `testface` (there are: grin, look, rest)")
        XCTAssertEqual(refusal(use: "face = { mouth = \"smle\" }"),
                       "`shape[0].face.mouth` names `smle`, which is no state of the mouth in the face set `testface` (there are: flat, smile)")
        XCTAssertEqual(refusal(use: "face = { brows = { to = \"raised\", amount = 2 } }"),
                       "`shape[0].face.brows.amount` is how far toward the state the part goes, from 0 to 1")
        XCTAssertEqual(refusal(use: "face = { gaze = [1] }"),
                       "`shape[0].face.gaze` is the way the eyes look, two numbers `[x, y]`: `[0, 0]` straight ahead, a length of 1 as far as they go")
        XCTAssertEqual(refusal(use: "face = { nose = \"flat\" }"),
                       "`shape[0].face.nose` is not a part of a face (there are: eyes, gaze, lids, lid-left, lid-right, brows, brow-left, brow-right, mouth)")
        XCTAssertEqual(refusal(use: "head = { turn = 3 }"),
                       "`shape[0].head.turn` is not a key of a head's setting (there are: by, tilt)")
        // A member with no face, and one with no head.
        let plain = "height = 240\n\n[[shape]]\nkind = \"rect\"\ncolor = \"#000000\"\nsize = [10, 10]"
        XCTAssertEqual(refusal(plain, use: "expression = \"grin\""), "`shape[0].expression`: the cast member `kid` has no `[face]`")
        XCTAssertEqual(refusal(plain, use: "face = { mouth = \"flat\" }"), "`shape[0].face`: the cast member `kid` has no `[face]`")
        XCTAssertEqual(refusal(plain, use: "head = { tilt = 3 }"), "`shape[0].head`: the cast member `kid` has no part `head`")
    }

    func testAPartTheMemberLacks() throws {
        let lacking = kid(face: "set = \"testface\"\nat = [0, -40]\nlacks = [\"mouth\"]")
        XCTAssertEqual(refusal(lacking, use: "face = { mouth = \"flat\" }"),
                       "`shape[0].face.mouth`: the cast member `kid` lacks its mouth (`lacks` in its `[face]`)")
        // An expression that names it is taken without it.
        let s = try scene(lacking, use: "expression = \"grin\"")
        XCTAssertNil(shapes(s)["mouth"])
        XCTAssertEqual(try setting(s).parts[.browLeft]?.state, "raised")
    }

    func testAMembersOwnStateMayBeNamed() throws {
        let own = kid(face: "set = \"testface\"\nat = [0, -40]\n\n[face.own]\nmouth = \"M 110 136 H 126 Q 130 136 132 136 L 132 139 Q 130 139 126 139 H 110 Z\"")
        XCTAssertEqual(try setting(try scene(own, use: "expression = \"grin\"\nface = { mouth = \"own\" }")).parts[.mouth]?.state, "own")
        XCTAssertEqual(refusal(use: "face = { mouth = \"own\" }"),
                       "`shape[0].face.mouth` names `own`, which is no state of the mouth in the face set `testface` (there are: flat, smile)")
    }

    // MARK: A smaller form

    func testASmallFormSpriteNotesAndRests() throws {
        let s = try scene(use: "size = 48\nexpression = \"grin\"\nface = { mouth = \"flat\" }\nhead = { tilt = 4 }")
        XCTAssertEqual(s.rigNotes, [
            "`shape[0]`: `kid-a` is drawn in its `small` form, so its expression `grin` is not shown",
            "`shape[0]`: `kid-a` is drawn in its `small` form, so its `face` is not shown",
            "`shape[0]`: `kid-a` is drawn in its `small` form, so its `head` is not shown",
        ])
        XCTAssertEqual(s.actors.map(\.kind), ["disc"])
        let head = try XCTUnwrap(s.groups.first { $0.name == "kid-a/head" })
        XCTAssertEqual(head.tilt, -5, accuracy: 1e-9, "the head rests")
        // A wrong name is refused all the same.
        XCTAssertEqual(refusal(use: "size = 48\nexpression = \"grn\""),
                       "`shape[0].expression` names `grn`, which is no expression of the movie or of the face set `testface` (there are: grin, look, rest)")
    }

    // MARK: Listing

    func testTheFaceLine() throws {
        let own = kid(face: "set = \"testface\"\nat = [0, -40]\n\n[face.own]\nbrow-left = \"M 101 112 L 115 111 L 115 108 L 101 109 Z\"")
        let listing = try XCTUnwrap(try scene(own).faces.first)
        XCTAssertEqual(listing.line, "face: eyes open, wide; lids half, open, shut; brows level, own, raised; mouth flat, smile; expressions grin, look, rest")
        XCTAssertEqual(listing.set, "testface")
        XCTAssertNil(listing.expression)
        let written = try XCTUnwrap(try scene(use: "expression = \"grin\"\nhead = { tilt = 2 }").faces.first)
        XCTAssertEqual(written.expression, "grin")
        XCTAssertEqual(written.head?.tilt, 2)
    }

    func testAMemberDrawnAloneTakesAnExpression() throws {
        let url = scratch.appendingPathComponent("props/kid.toml")
        try Data(kid().utf8).write(to: url)
        let s = try loadDrawing(castMember: url, styles: Self.set, expression: "grin")
        XCTAssertEqual(s.expandedFaces.first?.rest.parts[.mouth]?.state, "smile")
        XCTAssertEqual(s.expandedFaces.first?.rest.parts[.lidLeft]?.state, "open")
        XCTAssertThrowsError(try loadDrawing(castMember: url, styles: Self.set, expression: "grn"))
    }
}
