import XCTest
@testable import LivenKit

/// A cast member's `[face]`: where its style's face set sits on it. Each sprite is given the set's shapes there, at
/// rest, as shapes of its own: the group `eyes` and seven shapes, at the face's place among the member's.
final class FaceTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-face-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` written as a movie in the scratch folder beside `props/kid.toml` holding `member`, and read with a
    /// library's styles folder that holds the Tooled preset, so a member may name Tooled's set.
    func scene(_ member: String, use: String = "", more: String = "") throws -> Scene {
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/kid.toml"))
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        let text = "size = [400, 300]\nfps = 30\nend = 2\n\n[style]\nname = \"neomod\"\n\n[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\n\(use)\n\(more)"
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at, styles: TooledPreset.styles) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ member: String, line: UInt = #line) -> String {
        do {
            _ = try scene(member)
            XCTFail("not refused", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// A head with a face on it, a hat drawn over the head and a foot drawn last, with a pose and two gestures.
    func kid(face: String = "set = \"neomod\"\nat = [0, -40]\nafter = \"skull\"", more: String = "") -> String {
        """
        height = 240

        [params]
        skin = "#c0c0c0"

        [group.head]
        joint = [0, -20]

        [face]
        \(face)

        [pose.bow]
        head = { tilt = 20 }

        [gesture.blink]
        eyes = { at = 0, dur = 0.16, fade = 1 }

        [gesture.flutter]
        lids = { at = 0, dur = 0.2, by = [0, 1] }
        mouth = { at = 0, dur = 0.2, scale = 1.1 }

        [[shape]]
        id = "skull"
        in = "head"
        kind = "rect"
        color = "$skin"
        shadow = false
        at = [0, -40]
        size = [60, 60]

        [[shape]]
        id = "hat"
        in = "head"
        kind = "rect"
        color = "#000000"
        shadow = false
        at = [0, -75]
        size = [60, 10]

        [[shape]]
        id = "foot"
        kind = "rect"
        color = "#000000"
        shadow = false
        at = [0, 60]
        size = [40, 10]

        \(more)
        """
    }

    /// The names of the groups a shape is in, innermost first.
    func parents(_ s: Scene, _ a: Scene.Actor) -> [String] {
        var out: [String] = [], up = a.parent
        while let g = up { out.append(s.groups[g].name); up = s.groups[g].parent }
        return out
    }

    // MARK: The expansion

    func testAFaceExpandsToItsEightThingsAtItsPlace() throws {
        // Each shape's name is one the movie can stand a thing on, so each is a name of the sprite's.
        let on = CastMembers.faceThings.dropFirst().map { "[[shape]]\nkind = \"disc\"\ncolor = \"#ff0000\"\nsize = 2\non = \"kid-a/\($0)\"\n" }.joined(separator: "\n")
        let s = try scene(kid(), more: on)
        // The draw order: the head, then the face just after it, then the hat over the face, then the foot.
        let own = s.actors.prefix(10)
        XCTAssertEqual(own.map(\.kind), ["rect", "disc", "disc", "path", "path", "path", "path", "path", "rect", "rect"])
        XCTAssertEqual(own.map { parents(s, $0).first }, ["kid-a/head", "kid-a/eyes", "kid-a/eyes"] + Array(repeating: "kid-a/head", count: 6) + ["kid-a"])
        // The eyes are a part of the sprite, in the head, at the point between them: [0, -40] from the head's joint at [0, -20].
        let eyes = try XCTUnwrap(s.groups.first { $0.name == "kid-a/eyes" })
        XCTAssertEqual(eyes.rig?.name, "eyes")
        XCTAssertEqual(eyes.rig?.isSlot, false)
        XCTAssertEqual(eyes.parent.map { s.groups[$0].name }, "kid-a/head")
        XCTAssertEqual([eyes.x, eyes.y], [0, -20])
        // Each eye stands the set's 12 px to its side of that point, at the set's size.
        XCTAssertEqual([own[1].x, own[1].y, own[1].w], [-12, 0, 9])
        XCTAssertEqual([own[2].x, own[2].y, own[2].w], [12, 0, 9])
        // A lid, a brow and the mouth are the set's box about the same point.
        for a in own[3...7] {
            XCTAssertEqual([a.x, a.y, a.w, a.h], [0, -20, 240, 240])
            XCTAssertFalse(a.shadow, "the set's shapes cast no shadow")
        }
        XCTAssertEqual(s.expandedFaces.map(\.use), ["kid-a"])
        XCTAssertNil(own[4].address, "no file writes a face's shape")
    }

    func testAFaceAtRestIsItsSetsRest() throws {
        let s = try scene(kid())
        let face = try XCTUnwrap(s.expandedFaces.first)
        XCTAssertEqual(face.rest.parts[.lidLeft]?.state, "half")
        XCTAssertEqual(face.rest.parts[.browLeft]?.state, "level")
        XCTAssertEqual(face.rest.parts[.browRight]?.state, "cocked")
        XCTAssertEqual(face.rest.parts[.mouth]?.state, "smirk")
        XCTAssertEqual(face.rest.parts[.eyes]?.state, "open")
        // The shapes are written with those outlines: the right brow's is the set's `cocked`, mirrored.
        let shapes = CastMembers.faceShapes(face.face, setting: face.rest, use: "kid-a")
        XCTAssertEqual(shapes.map(\.thing), ["eye-left", "eye-right", "lid-left", "lid-right", "brow-left", "brow-right", "mouth"])
        XCTAssertEqual(shapes[5].values["d"] as? String, "M 139 106 L 125 109 L 125 106 L 139 103 Z")
        XCTAssertEqual(shapes[2].values["d"] as? String, "M 102.5 120 L 113.5 120 L 113.5 115 L 102.5 115 Z")
        XCTAssertEqual(shapes[2].values["color"] as? String, "$skin", "the set's `$skin` is the member's `skin` param")
        // Each side bends by the name the member's own feature had, and each eye by its rank in its group.
        XCTAssertEqual(shapes[2].values["wobble-seed"] as? String, "kid-a/lids")
        XCTAssertEqual(shapes[5].values["wobble-seed"] as? String, "kid-a/brows")
        XCTAssertEqual(shapes[6].values["wobble-seed"] as? String, "kid-a/mouth")
        XCTAssertEqual(shapes[1].values["wobble-rank"] as? Double, 2)
    }

    func testWithNoPlaceTheFaceIsDrawnLastAndBeforeDrawsItFirst() throws {
        let last = try scene(kid(face: "set = \"neomod\"\nat = [0, -40]"))
        XCTAssertEqual(last.actors.prefix(10).map(\.kind), ["rect", "rect", "rect", "disc", "disc", "path", "path", "path", "path", "path"])
        let before = try scene(kid(face: "set = \"neomod\"\nat = [0, -40]\nbefore = \"hat\""))
        XCTAssertEqual(before.actors.prefix(10).map(\.kind), ["rect", "disc", "disc", "path", "path", "path", "path", "path", "rect", "rect"])
    }

    func testAPartMayHaveAPlaceOfItsOwn() throws {
        // The eyes and what follows them after the skull, the mouth over the hat: a shape of the member's is drawn
        // between two of its features.
        let split = try scene(kid(face: "set = \"neomod\"\nat = [0, -40]\nafter = { eyes = \"skull\", mouth = \"hat\" }"))
        XCTAssertEqual(split.actors.prefix(10).map(\.kind), ["rect", "disc", "disc", "path", "path", "path", "path", "rect", "path", "rect"])
        // The parts before one placed `before` a shape are drawn with it, and what is left is drawn last.
        let before = try scene(kid(face: "set = \"neomod\"\nat = [0, -40]\nbefore = { lids = \"hat\" }"))
        XCTAssertEqual(before.actors.prefix(10).map(\.kind), ["rect", "disc", "disc", "path", "path", "rect", "rect", "path", "path", "path"])
        XCTAssertEqual(refusal(kid(face: "set = \"neomod\"\nat = [0, -40]\nafter = { nose = \"hat\" }")),
                       "`cast member kid:.face.after.nose` is not a part of the face to place (there are: eyes, lids, brows, mouth)")
        XCTAssertEqual(refusal(kid(face: "set = \"neomod\"\nat = [0, -40]\nafter = { lids = \"skull\" }\nbefore = { lids = \"hat\" }")),
                       "`cast member kid:.face.before.lids`: the face's lids are drawn `after` one shape or `before` one, not both")
        // A shape left out of a small use still gives the face its place: the face stands where the shape would.
        let shedding = kid(face: "set = \"neomod\"\nat = [0, -40]\nafter = \"hat\"").replacingOccurrences(of: "id = \"hat\"\n", with: "id = \"hat\"\nshed_below = 1000\n")
        XCTAssertEqual(try scene(shedding, use: "size = 120").actors.prefix(9).map(\.kind), ["rect", "disc", "disc", "path", "path", "path", "path", "path", "rect"])
    }

    func testScaleFlipLacksOwnAndPaint() throws {
        let s = try scene(kid(face: """
        set = "neomod"
        at = [0, -40]
        scale = 2
        flip = true
        lacks = ["mouth"]
        skin = "#112233"

        [face.own]
        brow-left = "M 101 100 L 115 100 L 115 97 L 101 97 Z"

        [face.paint]
        brows = "#ffffff"
        lids = { color = "#00ff00", stroke = "#000000" }
        """))
        let face = try XCTUnwrap(s.expandedFaces.first)
        let shapes = CastMembers.faceShapes(face.face, setting: face.rest, use: "kid-a")
        XCTAssertEqual(shapes.map(\.thing), ["eye-left", "eye-right", "lid-left", "lid-right", "brow-left", "brow-right"], "it lacks a mouth")
        // Flipped, the left eye stands to the right; scaled, twice as far out and twice as large.
        XCTAssertEqual(shapes[0].values["at"] as? [Double], [24, -40])
        XCTAssertEqual(shapes[0].values["size"] as? Double, 18)
        XCTAssertEqual(shapes[2].values["size"] as? [Double], [480, 480])
        // Its own brow is its resting one, mirrored with the face; the set's other brow is mirrored too.
        XCTAssertEqual(face.rest.parts[.browLeft]?.state, "own")
        XCTAssertEqual(face.face.states(of: .browLeft), ["cocked", "knit", "level", "own", "raised", "sad"])
        XCTAssertEqual(face.face.states(of: .browRight), ["cocked", "knit", "level", "raised", "sad"])
        XCTAssertEqual(shapes[4].values["d"] as? String, "M 139 100 L 125 100 L 125 97 L 139 97 Z")
        XCTAssertEqual(shapes[5].values["d"] as? String, "M 101 106 L 115 109 L 115 106 L 101 103 Z")
        XCTAssertEqual(shapes[4].values["color"] as? String, "#ffffff")
        XCTAssertEqual(shapes[2].values["color"] as? String, "#00ff00")
        XCTAssertEqual(shapes[2].values["stroke"] as? String, "#000000")
        XCTAssertEqual(shapes[3].values["color"] as? String, "#00ff00")
    }

    func testAMemberMayNameAnotherStylesSet() throws {
        // A Tooled-drawn member in a Neomod movie, with the Tooled preset in the library, wears Tooled's lines.
        let s = try scene(kid(face: "set = \"tooled\"\nat = [0, -40]"))
        let face = try XCTUnwrap(s.expandedFaces.first)
        XCTAssertEqual(face.face.set.name, "tooled")
        // With no `set`, the movie's style folder's.
        XCTAssertEqual(try scene(kid(face: "at = [0, -40]")).expandedFaces.first?.face.set.name, "neomod")
    }

    func testASmallerFormMakesTheEmptyEyesGroupOnly() throws {
        let s = try scene(kid(more: """
        [form.small]
        height = 240
        under = 80

        [[form.small.shape]]
        kind = "disc"
        color = "#000000"
        size = 6
        at = [0, 0]
        """), use: "size = 48")
        let eyes = try XCTUnwrap(s.groups.firstIndex { $0.name == "kid-a/eyes" })
        XCTAssertFalse(s.actors.contains { $0.parent == eyes }, "in a smaller form the eyes hold nothing")
        XCTAssertEqual(s.actors.map(\.kind), ["disc"], "and no shape of the face is made")
        XCTAssertEqual(s.expandedFaces.first?.form, "small")
    }

    // MARK: Gestures and poses

    func testBlinkStillFadesTheEyes() throws {
        let s = try scene(kid(), use: "play = [{ gesture = \"blink\", at = 1 }, { gesture = \"flutter\", at = 0.5 }]")
        let eyes = try XCTUnwrap(s.groups.first { $0.name == "kid-a/eyes" })
        XCTAssertEqual(eyes.accents.map(\.at), [1])
        // `lids` plays on both sides, and `mouth` on the mouth.
        let own = s.actors.prefix(10)
        XCTAssertEqual(own[3].accents.map(\.at), [0.5], "the left lid")
        XCTAssertEqual(own[4].accents.map(\.at), [0.5], "the right lid")
        XCTAssertEqual(own[7].accents.map(\.at), [0.5], "the mouth")
        XCTAssertTrue(own[5].accents.isEmpty, "a brow the gesture does not name")
    }

    func testAPoseLeavesTheFace() {
        for name in ["mouth", "lids", "brow-left", "eyes"] {
            XCTAssertEqual(refusal(kid(more: "").replacingOccurrences(of: "head = { tilt = 20 }", with: "head = { tilt = 20 }\n\(name) = { opacity = 0 }")),
                           "`cast member kid:.pose.bow.\(name)`: a pose leaves the face as it is; set it with `expression` or `face`")
        }
    }

    // MARK: Refusals

    func testWhatAFaceRefuses() {
        func face(_ text: String) -> String { refusal(kid(face: text)) }
        XCTAssertEqual(face("set = \"neomod\""), "`cast member kid:.face.at` is missing")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nscale = 0"), "`cast member kid:.face.scale` is the face set's px to the member's, a number above 0")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nin = \"neck\""), "`cast member kid:.face.in` names `neck`, which is no part of the cast member `kid` (its parts: head)")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nafter = \"nose\""), "`cast member kid:.face.after` names `nose`, which is no shape's `id` of the cast member `kid` (there are: foot, hat, skull)")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nbefore = \"nose\""), "`cast member kid:.face.before` names `nose`, which is no shape's `id` of the cast member `kid` (there are: foot, hat, skull)")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nafter = \"skull\"\nbefore = \"hat\""), "`cast member kid:.face` is drawn `after` one shape or `before` one, not both")
        XCTAssertEqual(face("set = \"nowhere\"\nat = [0, -40]"), "`cast member kid:.face`: no face set `nowhere`: no style folder of that name holds a `face-set.toml`")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nlacks = [\"nose\"]"), "`cast member kid:.face.lacks` lists the parts the member does not wear, of eyes, lids, brows, mouth")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\ntilt = 3"), "`cast member kid:.face.tilt` is not a key here (known: after, at, before, flip, in, lacks, own, paint, scale, set, skin)")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\n[face.own]\nnose = \"M 0 0 H 1\""), "`cast member kid:.face.own.nose` is not a part a member draws as its own (there are: lid-left, lid-right, brow-left, brow-right, mouth)")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\n[face.own]\nmouth = \"M 110 135 H 126\""), "`cast member kid:.face.own.mouth` is open where the face set `neomod`'s `flat` is closed")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\nlacks = [\"mouth\"]\n[face.own]\nmouth = \"M 110 135 H 126 Z\""), "`cast member kid:.face.own.mouth`: the member lacks that part (`lacks`), so it has none of its own")
        XCTAssertEqual(face("set = \"neomod\"\nat = [0, -40]\n[face.paint]\nnose = \"#ffffff\""), "`cast member kid:.face.paint.nose` is not a part of the face to paint (there are: eyes, lids, brows, mouth)")
    }

    func testAFaceKeepsItsNames() {
        // A shape's `id`, a part and a slot may not take a name the face gives its sprite.
        XCTAssertEqual(refusal(kid().replacingOccurrences(of: "id = \"hat\"", with: "id = \"mouth\"")),
                       "`cast member kid:.face`: the cast member `kid` has a shape's `id` named `mouth`, a name its face keeps (eyes, eye-left, eye-right, lid-left, lid-right, brow-left, brow-right, mouth, lids, brows)")
        XCTAssertEqual(refusal(kid(more: "[group.eyes]\njoint = [0, -40]\nin = \"head\"\n")),
                       "`cast member kid:.face`: the cast member `kid` has a part named `eyes`, a name its face keeps (eyes, eye-left, eye-right, lid-left, lid-right, brow-left, brow-right, mouth, lids, brows)")
        XCTAssertEqual(refusal(kid(more: "[slot.brows]\nat = [0, 0]\nsize = [10, 10]\n")),
                       "`cast member kid:.face`: the cast member `kid` has a slot named `brows`, a name its face keeps (eyes, eye-left, eye-right, lid-left, lid-right, brow-left, brow-right, mouth, lids, brows)")
    }

    func testTheSetsSkinNeedsAGiver() {
        XCTAssertEqual(refusal(kid().replacingOccurrences(of: "[params]\nskin = \"#c0c0c0\"", with: "[params]\ntone = \"#c0c0c0\"").replacingOccurrences(of: "color = \"$skin\"", with: "color = \"$tone\"")),
                       "`cast member kid:.face.skin` is missing: the face set `neomod` paints with the wearer's skin, and the cast member `kid` has no `skin` param to give it")
    }

    func testNoFileWritesAFacesOwnKeys() {
        XCTAssertEqual(refusal(kid(more: "[[shape]]\nkind = \"disc\"\ncolor = \"#000000\"\nsize = 4\nat = [0, 0]\nwobble-seed = \"x\"\n")),
                       "`cast member kid: shape[3].wobble-seed` is not a key here")
        XCTAssertThrowsError(try scene(kid(), more: "[[shape]]\nkind = \"disc\"\ncolor = \"#000000\"\nsize = 4\nat = [0, 0]\nwobble-rank = 1\n")) {
            XCTAssertEqual("\($0)", "`shape[1].wobble-rank` is not a key here")
        }
    }

    // MARK: The member's file

    func testAMemberWithAFaceHasThePartEyes() throws {
        let file = try CastMemberFile(name: "kid", text: kid())
        XCTAssertEqual(file.parts, ["eyes", "head"])
        // The converted adults read as they did while they wrote the group.
        for folder in [try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" }), try TooledPreset.folder] {
            let adult = try CastMemberFile(contentsOf: try XCTUnwrap(folder.member("adult")))
            XCTAssertTrue(adult.parts.contains("eyes"), folder.name)
        }
    }

    // MARK: The bend

    /// A face's lid bends by the seed the member's own `lids` had, and its eyes by their group and rank, so a
    /// person moving in a style that wobbles is redrawn as it was.
    func testAFaceBendsAsTheMembersOwnFeaturesDid() throws {
        func seeds(_ member: String) throws -> [Double] {
            try Data(member.utf8).write(to: scratch.appendingPathComponent("props/kid.toml"))
            let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
            try Data("size = [400, 300]\nfps = 30\nend = 2\n\n[style]\nname = \"tooled\"\n\n[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\n".utf8).write(to: at)
            guard let s = try loadDrawing(scene: at, styles: TooledPreset.styles) as? Scene else { throw LivenError("not a movie") }
            return s.actors.indices.filter { s.actors[$0].kind != "rect" }.map { s.wobbleSeed[$0] ?? -1 }
        }
        // The same head with its features written as a member wrote them before: two eyes with no `id` in a part
        // `eyes`, and `lids`, `brows` and `mouth` each one path.
        let old = kid(face: "", more: """
        [group.eyes]
        joint = [0, -40]
        in = "head"

        [[shape]]
        kind = "disc"
        each = 2
        in = "eyes"
        color = "#000000"
        at = ["= -20 + i * 40", -40]
        size = 7

        [[shape]]
        id = "lids"
        in = "head"
        kind = "path"
        box = [240, 240]
        size = [240, 240]
        at = [0, -40]
        d = "M 89 115 H 110 M 130 115 H 151"

        [[shape]]
        id = "brows"
        in = "head"
        kind = "path"
        box = [240, 240]
        size = [240, 240]
        at = [0, -40]
        d = "M 87 105 L 109 103 M 129 99 L 153 95"

        [[shape]]
        id = "mouth"
        in = "head"
        kind = "path"
        box = [240, 240]
        size = [240, 240]
        at = [0, -40]
        d = "M 103 154 H 125 Q 134 154 138 145"
        """).replacingOccurrences(of: "[face]\n", with: "").replacingOccurrences(of: "lids = { at = 0, dur = 0.2, by = [0, 1] }\n", with: "")
        let before = try seeds(old)
        let after = try seeds(kid(face: "set = \"tooled\"\nat = [0, -40]"))
        XCTAssertEqual(before.count, 5)
        // Two eyes, then lids, brows and mouth; after, two eyes, each lid, each brow and the mouth.
        XCTAssertEqual(after, [before[0], before[1], before[2], before[2], before[3], before[3], before[4]])
        XCTAssertFalse(after.contains(-1))
    }
}
