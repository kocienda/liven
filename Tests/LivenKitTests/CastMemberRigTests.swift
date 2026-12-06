import XCTest
@testable import LivenKit

/// A cast member's rig: its parts, groups of each use standing at their joints, with the cast member's shapes in them written in
/// the cast member's own space.
final class CastMemberRigTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-rig-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` written as a `.liven` in the scratch folder beside `props/` holding `props`, and drawn.
    func scene(_ text: String, props: [String: String], head: String = "size = [400, 300]\nfps = 30\nend = 2\n") throws -> Scene {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data((head + text).utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ props: [String: String], use: String = "[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\n", line: UInt = #line) -> String {
        do {
            _ = try scene(use, props: props)
            XCTFail("not refused", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// The bytes of the frame at `t`.
    func bytes(_ d: Drawing, at t: Double = 0) throws -> [UInt8] {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return data
    }

    /// Three shapes, the last two in parts when `rigged`, every number written in the cast member's space either way.
    func member(rigged: Bool) -> String {
        (rigged ? """
        [group.arm]
        joint = [20, 0]

        [group.hand]
        joint = [30, 30]
        in = "arm"

        """ : "") + """
        [[shape]]
        kind = "rect"
        color = "#ff0000"
        radius = 0
        shadow = false
        size = [40, 20]
        at = [-30, 0]

        [[shape]]
        kind = "disc"
        color = "#0000ff"
        shadow = false
        size = 20
        at = [30, 10]
        \(rigged ? "in = \"arm\"" : "")

        [[shape]]
        kind = "rect"
        color = "#00ff00"
        radius = 0
        shadow = false
        size = [10, 30]
        corner = [25, 30]
        \(rigged ? "in = \"hand\"" : "")

        [[shape]]
        kind = "line"
        stroke = "#ffff00"
        stroke_width = 3
        from = [0, -40]
        to = [40, -20]
        \(rigged ? "in = \"hand\"" : "")
        """
    }

    func testARiggedCastMemberAtRestDrawsAsTheSameCastMemberFlattened() throws {
        let use = """
        [group.turn]
        at = [200, 150]
        tilt = 20

        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        in = "turn"
        at = [0, 0]
        scale = 1.5
        """
        let flat = try scene(use, props: ["kid": member(rigged: false)])
        let rigged = try scene(use, props: ["kid": member(rigged: true)])
        XCTAssertNotNil(rigged.groups.first { $0.name == "kid-a/hand" })
        let a = try bytes(flat), b = try bytes(rigged)
        XCTAssertEqual(a.count, b.count)
        XCTAssertTrue(a == b, "the rigged member at rest draws as its flattened twin")
        XCTAssertTrue(a.contains { $0 != 0 }, "something is drawn")
    }

    func testAPartTurnsItsShapesAboutItsJoint() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [200, 150]
        """, props: ["kid": """
        [group.arm]
        joint = [10, 10]
        tilt = 90

        [[shape]]
        id = "pin"
        kind = "disc"
        size = 6
        at = [10, 10]
        in = "arm"

        [[shape]]
        id = "tip"
        kind = "disc"
        size = 6
        at = [30, 10]
        in = "arm"
        """])
        let pin = try XCTUnwrap(s.framePose(s.actors[0], 0)?.0)
        let tip = try XCTUnwrap(s.framePose(s.actors[1], 0)?.0)
        XCTAssertEqual(pin.x, 210, accuracy: 1e-9)
        XCTAssertEqual(pin.y, 160, accuracy: 1e-9)
        XCTAssertEqual(tip.x, 210, accuracy: 1e-9, "20 px right of the joint turns to 20 px below it")
        XCTAssertEqual(tip.y, 180, accuracy: 1e-9)
    }

    let arm = """
    [group.arm]
    joint = [0, 0]

    [[shape]]
    kind = "rect"
    size = [30, 8]
    at = [15, 0]
    in = "arm"
    """

    func testEachUseHasItsOwnPartsAndAStateTurnsOneOfThem() throws {
        let s = try scene("""
        [state.wave]
        "kid-b/arm" = { tilt = 30 }

        [[go]]
        to = "wave"
        at = 0.5
        dur = 0.5

        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [100, 150]

        [[shape]]
        cast-member = "kid"
        id = "kid-b"
        at = [300, 150]
        """, props: ["kid": arm])
        XCTAssertNotNil(s.groups.first { $0.name == "kid-a/arm" })
        XCTAssertNotNil(s.groups.first { $0.name == "kid-b/arm" })
        let b = try XCTUnwrap(s.run(of: .named("kid-b/arm"), key: "tilt"))
        let a = try XCTUnwrap(s.run(of: .named("kid-a/arm"), key: "tilt"))
        XCTAssertEqual(b.values.last ?? nil, .number(30))
        XCTAssertTrue(a.values.allSatisfy { $0 == .number(0) }, "the other use's arm is never moved")
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("  group kid-b/arm (part arm of kid, in kid-b)") }, s.summary.joined(separator: "\n"))
    }

    /// A scene's own shape held in a part, as a lolly in a hand's socket, is still the scene's: it keeps its address in
    /// the scene file, and the canvas knows it as its own rather than the use's.
    func testASceneShapeInAPartIsTheScenesOwn() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [200, 150]

        [[shape]]
        id = "lolly"
        kind = "disc"
        size = 6
        at = [0, 0]
        in = "kid-a/arm"
        """, props: ["kid": arm])
        let n = try XCTUnwrap(s.actors.firstIndex { $0.address == SceneFile.Address([.key("shape"), .index(1)]) }, "the lolly keeps its address")
        XCTAssertEqual(s.groups[try XCTUnwrap(s.actors[n].parent)].name, "kid-a/arm")
        let use = try XCTUnwrap(s.groups.firstIndex { $0.name == "kid-a" })
        let items = s.layout(at: 0).items
        XCTAssertNil(try XCTUnwrap(items.first { $0.address == s.actors[n].address }).use, "the lolly is the movie's, not the use's")
        XCTAssertEqual(items.first { if case .shape = $0.kind { return $0.address == nil } else { return false } }?.use, use, "the member's own shape is the use's")
    }

    func testAFormulaInTheCastMemberReadsAPartOfItsOwnUse() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [200, 150]
        """, props: ["kid": """
        [group.hand]
        joint = [20, 0]

        [[shape]]
        kind = "disc"
        size = 6
        at = [0, 0]
        frame = { at = "= at('hand')" }
        """])
        let disc = try XCTUnwrap(s.actors.first { $0.shape != nil && $0.frame["at"] != nil })
        let p = try XCTUnwrap(s.framePose(disc, 0)?.0)
        XCTAssertEqual(p.x, 220, accuracy: 1e-9)
        XCTAssertEqual(p.y, 150, accuracy: 1e-9)
    }

    func testRefusals() {
        let shape = "\n[[shape]]\nkind = \"disc\"\nsize = 6\nat = [0, 0]\n"
        var said = refusal(["kid": "[group.arm]\nat = [1, 2]\n" + shape])
        XCTAssertTrue(said.contains("a part stands at its `joint`"), said)
        said = refusal(["kid": "[group.arm]\nin = \"body\"\n" + shape])
        XCTAssertTrue(said.contains("`cast member kid:.group.arm.in` names `body`, which is no part of the cast member `kid` (its parts: arm)"), said)
        said = refusal(["kid": "[group.arm]\nin = \"hand\"\n[group.hand]\nin = \"arm\"\n" + shape])
        XCTAssertTrue(said.contains("is inside itself (arm → hand → arm)"), said)
        said = refusal(["kid": "[group.arm]\n" + shape + "in = \"leg\"\n"])
        XCTAssertTrue(said.contains("`cast member kid: shape[0].in` names `leg`, which is no part of the cast member `kid` (its parts: arm)"), said)
        said = refusal(["kid": shape + "in = \"leg\"\n"])
        XCTAssertTrue(said.contains("(it has none)"), said)
        said = refusal(["kid": "[group.pin]\n" + shape + "id = \"pin\"\n"])
        XCTAssertTrue(said.contains("`pin` is already a name in the cast member `kid`"), said)
        said = refusal(["kid": "[group.Arm]\n" + shape])
        XCTAssertTrue(said.contains("a part's name is lowercase letters, digits and hyphens"), said)
        said = refusal(["kid": "height = 240\n[group.arm]\n" + shape + """
        [form.small]
        height = 240
        under = 80

        [[form.small.shape]]
        kind = "disc"
        size = 6
        at = [0, 0]
        in = "arm"
        """], use: "[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\nsize = 48\n")
        XCTAssertTrue(said.contains("a form has no parts; its shapes stand in the use"), said)
    }

    func testAUseInASmallerFormStillHasItsParts() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [200, 150]
        size = 48
        """, props: ["kid": "height = 240\n" + arm + """

        [form.small]
        height = 240
        under = 80

        [[form.small.shape]]
        kind = "disc"
        size = 6
        at = [0, 0]
        """])
        let part = try XCTUnwrap(s.groups.firstIndex { $0.name == "kid-a/arm" })
        XCTAssertFalse(s.actors.contains { $0.parent == part }, "in a smaller form a part holds nothing")
    }

    /// A folder: a back, a sheet inside it and a flap over it, hinged at its top edge, with a pose `open`.
    let folder = """
    height = 240

    [group.flap]
    joint = [0, -20]

    [pose.open]
    order = ["flap", "sheet"]
    flap = { tilt = -60 }
    sheet = { at = [0, -30], d = "M -10 -10 L 10 -10 L 0 10 Z" }

    [[shape]]
    id = "back"
    kind = "rect"
    size = [60, 40]
    at = [0, 0]

    [[shape]]
    id = "sheet"
    kind = "path"
    d = "M -10 -10 L 10 -10 L 10 10 Z"
    size = [20, 20]
    at = [0, 0]

    [[shape]]
    kind = "rect"
    size = [60, 10]
    at = [0, -15]
    in = "flap"

    [form.small]
    height = 240
    under = 80

    [[form.small.shape]]
    kind = "rect"
    size = [60, 40]
    at = [0, 0]
    """

    let folders = """
    [[shape]]
    cast-member = "folder"
    id = "folder-a"
    at = [100, 150]

    [[shape]]
    cast-member = "folder"
    id = "folder-b"
    at = [300, 150]
    """

    /// The moves of the thing a scene knows by `name`, a group or a shape.
    func moves(_ s: Scene, _ name: String) throws -> [Scene.Move] {
        switch try XCTUnwrap(s.named[name], name) {
        case .group(let i): return s.groups[i].moves
        case .shape(let n): return s.actors[n].moves
        }
    }

    func testAUsesGoTakesThatUseAloneToItsPose() throws {
        let s = try scene("""
        [[go]]
        use = "folder-b"
        to = "open"
        at = 1
        dur = 0.5

        """ + folders, props: ["folder": folder])
        let b = try XCTUnwrap(s.run(of: .named("folder-b/flap"), key: "tilt"))
        let a = try XCTUnwrap(s.run(of: .named("folder-a/flap"), key: "tilt"))
        XCTAssertEqual(b.values.first ?? nil, .number(0))
        XCTAssertEqual(b.values.last ?? nil, .number(-60))
        XCTAssertTrue(a.values.allSatisfy { $0 == .number(0) }, "the other use's flap stays as written")
        XCTAssertTrue(try moves(s, "folder-a/sheet").isEmpty)
        XCTAssertEqual(s.goes, [SceneSchedule.Go(index: 0, state: "open", time: 1, use: "folder-b")])
        let made = try XCTUnwrap(moves(s, "folder-b/flap").first?.state)
        XCTAssertEqual(made.use, "folder-b")
        XCTAssertTrue(s.summary.contains { $0.contains("group folder-b/flap") && $0.contains("goes to open 1.00") }, s.summary.joined(separator: "\n"))
    }

    func testAPosesDMorphsAPathAndAPartsAtIsItsJointInTheCastMembersSpace() throws {
        let s = try scene("""
        [[go]]
        use = "kid-a"
        to = "up"
        at = 0.5

        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [200, 150]
        """, props: ["kid": """
        [group.base]
        joint = [10, 0]

        [group.flap]
        joint = [0, -20]
        in = "base"

        [pose.up]
        flap = { at = [5, -25] }
        tip = { at = [15, -25], d = "M -5 -5 L 5 -5 L 0 5 Z" }

        [[shape]]
        id = "tip"
        kind = "path"
        d = "M -5 -5 L 5 -5 L 5 5 Z"
        size = [10, 10]
        at = [0, -20]
        in = "flap"
        """])
        let flap = try XCTUnwrap(moves(s, "kid-a/flap").first)
        XCTAssertEqual(flap.to, [-5, -25], "the joint at [5, -25] in the cast member's space is [-5, -25] in the base's")
        let tip = try XCTUnwrap(moves(s, "kid-a/tip").first)
        XCTAssertEqual(tip.to, [15, -5], "a shape's pose is moved by its part's joint, as its `at` is")
        XCTAssertNotNil(tip.dTarget, "the pose's `d` morphs the path")
    }

    func testAPosesOrderLeadsAndAGoBackToRestReversesIt() throws {
        let s = try scene("""
        [[go]]
        use = "folder-a"
        to = "open"
        at = 0.5
        dur = 0.2
        stagger = 0.2

        [[go]]
        use = "folder-a"
        to = "rest"
        at = 1.2
        dur = 0.2
        stagger = 0.2

        """ + folders, props: ["folder": folder])
        let flap = try moves(s, "folder-a/flap").map(\.at), sheet = try moves(s, "folder-a/sheet").map(\.at)
        XCTAssertEqual(flap[0], 0.5, accuracy: 1e-9)
        XCTAssertEqual(sheet[0], 0.7, accuracy: 1e-9, "the flap opens first")
        XCTAssertEqual(sheet[1], 1.2, accuracy: 1e-9, "and the sheet goes back first")
        XCTAssertEqual(flap[1], 1.4, accuracy: 1e-9)
    }

    func testASceneStateAndAPoseShareWhereTheyLeftAThing() throws {
        let s = try scene("""
        [state.lean]
        "folder-a/flap" = { tilt = 30 }

        [[go]]
        to = "lean"
        at = 0.2
        dur = 0.2

        [[go]]
        use = "folder-a"
        to = "open"
        at = 0.6
        dur = 0.2

        [[go]]
        to = "lean"
        at = 1.0
        dur = 0.2

        """ + folders, props: ["folder": folder])
        let flap = try moves(s, "folder-a/flap")
        XCTAssertEqual(flap.map(\.tilt), [30, -60, 30], "each go moves the flap from where the last left it")
        XCTAssertTrue(try moves(s, "folder-a/sheet").count == 1, "a movie's go never moves a thing only a pose names")
    }

    func testPoseRefusals() {
        let go = { (g: String) in "[[go]]\n\(g)\nat = 1\n\n" + self.folders }
        var said = refusal(["folder": folder], use: go("use = \"folder-c\"\nto = \"open\""))
        XCTAssertTrue(said.contains("`go[0].use` names `folder-c`, which is no use of a cast member with poses (there are: folder-a, folder-b)"), said)
        said = refusal(["folder": folder, "plain": arm], use: go("use = \"p\"\nto = \"open\"") + "\n[[shape]]\ncast-member = \"plain\"\nid = \"p\"\nat = [0, 0]\n")
        XCTAssertTrue(said.contains("names `p`, which is no use of a cast member with poses"), said)
        said = refusal(["folder": folder], use: go("use = \"folder-a\"\nto = \"ajar\""))
        XCTAssertTrue(said.contains("names `ajar`, which is no pose of `folder-a`, a use of the cast member `folder` (there are: open, rest)"), said)
        said = refusal(["kid": arm + "\n[pose.rest]\narm = { tilt = 1 }\n"])
        XCTAssertTrue(said.contains("`rest` is the member as written, which no pose redefines"), said)
        said = refusal(["kid": arm + "\n[pose.up]\nleg = { tilt = 1 }\n"])
        XCTAssertTrue(said.contains("names `leg`, which is no part and no shape's `id` of the cast member `kid` (there are: arm)"), said)
        said = refusal(["kid": arm + "\n[pose.up]\narm = { color = \"red\" }\n"])
        XCTAssertTrue(said.contains("a group draws nothing"), said)
    }

    func testAGoAskedOfASmallerFormIsNoted() throws {
        let s = try scene("""
        [[go]]
        use = "folder-a"
        to = "open"
        at = 1

        [[shape]]
        cast-member = "folder"
        id = "folder-a"
        at = [100, 150]
        size = 48
        """, props: ["folder": folder])
        XCTAssertEqual(s.rigNotes, ["`go[0]`: `folder-a` is drawn in its `small` form, so its go to `open` moves nothing"])
        XCTAssertTrue(s.goes.isEmpty)
        XCTAssertTrue(s.summary.contains("note: poses and gestures asked of sprites drawn in a smaller form, which rests (the movie draws as it is):"), s.summary.joined(separator: "\n"))
    }

    func testACastMemberDrawnAloneStandsInAPose() throws {
        let url = scratch.appendingPathComponent("props/folder.toml")
        try Data(folder.utf8).write(to: url)
        let s = try loadDrawing(castMember: url, pose: "open")
        let flap = try XCTUnwrap(s.groups.first { $0.rig != nil })
        let run = try XCTUnwrap(s.run(of: .named(flap.name), key: "tilt"))
        XCTAssertEqual(run.values.first ?? nil, .number(-60))
        do {
            _ = try loadDrawing(castMember: url, pose: "ajar")
            XCTFail("not refused")
        } catch {
            XCTAssertTrue("\(error)".contains("no pose `ajar` to draw (there are: open, rest)"), "\(error)")
        }
    }

    /// A box: a red back, a slot `inside` drawn just after it, a blue flap over the lower half, and a part `lid`
    /// that tilts a quarter turn from 0.5 s, holding a slot `top`.
    let box = """
    height = 240

    [group.lid]
    joint = [0, -50]
    move = { at = 0.5, dur = 0.5, tilt = 90 }

    [slot.inside]
    at = [0, 0]
    size = [80, 80]
    after = "back"

    [slot.top]
    at = [0, -50]
    size = [40, 40]
    in = "lid"

    [[shape]]
    id = "back"
    kind = "rect"
    color = "#ff0000"
    radius = 0
    shadow = false
    size = [100, 100]
    at = [0, 0]

    [[shape]]
    id = "flap"
    kind = "rect"
    color = "#0000ff"
    radius = 0
    shadow = false
    size = [100, 50]
    at = [0, 25]

    [form.small]
    height = 240
    under = 80

    [[form.small.shape]]
    kind = "rect"
    size = [60, 40]
    at = [0, 0]
    """

    let card = """
    [[shape]]
    id = "green-card"
    kind = "rect"
    color = "#00ff00"
    radius = 0
    shadow = false
    size = [60, 60]
    at = [0, 0]
    in = "box-a/inside"

    """

    let boxUse = """

    [[shape]]
    cast-member = "box"
    id = "box-a"
    at = [200, 150]
    """

    /// The color at a pixel of a frame, as `(r, g, b)`.
    func pixel(_ d: Drawing, _ x: Int, _ y: Int, at t: Double = 0) throws -> (UInt8, UInt8, UInt8) {
        let b = try bytes(d, at: t), w = try d.image(at: t, panels: []).width
        let i = (y * w + x) * 4
        return (b[i], b[i + 1], b[i + 2])
    }

    func testASlotDrawsTheScenesContentBetweenTheMembersShapes() throws {
        let s = try scene(card + boxUse, props: ["box": box])
        let upper = try pixel(s, 200, 135), lower = try pixel(s, 200, 165), rim = try pixel(s, 200, 105)
        XCTAssertTrue(upper.1 > 200 && upper.0 < 50 && upper.2 < 50, "over the back, the slot's content: \(upper)")
        XCTAssertTrue(lower.2 > 200 && lower.0 < 50 && lower.1 < 50, "under the flap, the flap: \(lower)")
        XCTAssertTrue(rim.0 > 200 && rim.1 < 50, "the back where the content does not reach: \(rim)")
        let back = try XCTUnwrap(s.named["box-a/back"]), green = try XCTUnwrap(s.named["green-card"]), flap = try XCTUnwrap(s.named["box-a/flap"])
        guard case .shape(let b) = back, case .shape(let g) = green, case .shape(let f) = flap else { return XCTFail() }
        XCTAssertTrue(b < g && g < f, "the content is drawn at the slot's place: \(b), \(g), \(f)")
        XCTAssertEqual(s.actors[g].address, SceneFile.Address([.key("shape"), .index(0)]), "a moved shape keeps its address in the movie")
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("  group box-a/inside (slot inside of box, in box-a)") }, s.summary.joined(separator: "\n"))
    }

    func testASlotsClipKeepsItsContentInsideTheShape() throws {
        let laptop = """
        [slot.screen]
        at = [0, 0]
        size = [80, 50]
        clip = "glass"
        after = "glass"

        [[shape]]
        id = "glass"
        kind = "rect"
        color = "#000000"
        radius = 0
        shadow = false
        size = [80, 50]
        at = [0, 0]
        """
        let s = try scene("""
        [[shape]]
        kind = "disc"
        color = "#00ff00"
        shadow = false
        size = 200
        at = [0, 0]
        in = "laptop-a/screen"

        [[shape]]
        cast-member = "laptop"
        id = "laptop-a"
        at = [200, 150]
        """, props: ["laptop": laptop])
        let inside = try pixel(s, 200, 150), outside = try pixel(s, 260, 150)
        XCTAssertTrue(inside.1 > 200 && inside.0 < 50, "inside the glass: \(inside)")
        XCTAssertTrue(outside.1 < 50, "outside the glass the disc is cut away: \(outside)")
    }

    func testAMemberInASlotMovesWithTheSlotsPart() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "document"
        id = "doc"
        in = "box-a/top"
        at = [0, 0]
        scale = 0.1
        """ + boxUse, props: ["box": box])
        let doc = try XCTUnwrap(s.groups.firstIndex { $0.name == "doc" })
        let shape = try XCTUnwrap(s.actors.first { $0.parent == doc })
        let before = try XCTUnwrap(s.framePose(shape, 0)?.0), after = try XCTUnwrap(s.framePose(shape, 1.5)?.0)
        // The slot stands at the lid's joint, so its content turns about that point: a quarter turn of its offset.
        let (dx, dy) = (before.x - 200, before.y - 100)
        XCTAssertEqual(after.x - 200, -dy, accuracy: 1e-6)
        XCTAssertEqual(after.y - 100, dx, accuracy: 1e-6)
    }

    func testContentInASceneGroupInASlotMovesAndContentInAPartDoesNot() throws {
        let s = try scene("""
        [group.tray]
        at = [0, 0]
        in = "box-a/inside"

        [[shape]]
        id = "pin"
        kind = "disc"
        size = 6
        at = [0, 0]
        in = "box-a/lid"

        [[shape]]
        id = "tray-card"
        kind = "rect"
        size = [20, 20]
        at = [0, 0]
        in = "tray"

        [[shape]]
        id = "marker"
        kind = "disc"
        size = 4
        at = [0, 0]
        on = "tray-card"
        """ + boxUse, props: ["box": box])
        func index(_ name: String) throws -> Int {
            guard case .shape(let n) = try XCTUnwrap(s.named[name], name) else { throw LivenError("not a shape") }
            return n
        }
        XCTAssertEqual(try index("pin"), 0, "a shape in a part is drawn where the movie writes it")
        XCTAssertTrue(try index("box-a/back") < index("tray-card") && index("tray-card") < index("box-a/flap"))
        XCTAssertEqual(try index("marker"), 1, "a shape `on` a moved shape is not itself moved")
        let marker = try XCTUnwrap(s.framePose(s.actors[try index("marker")], 0)?.0)
        XCTAssertEqual(marker.x, 200, accuracy: 1e-9, "it lands on the card where the card is drawn")
        XCTAssertEqual(marker.y, 150, accuracy: 1e-9)
    }

    func testSlotRefusals() {
        let shape = "\n[[shape]]\nid = \"back\"\nkind = \"disc\"\nsize = 6\nat = [0, 0]\n"
        var said = refusal(["kid": "[slot.s]\nat = [0, 0]\nsize = [4, 4]\nafter = \"back\"\nbefore = \"back\"\n" + shape])
        XCTAssertTrue(said.contains("says both `after` and `before`"), said)
        said = refusal(["kid": "[slot.s]\nat = [0, 0]\nsize = [4, 4]\nafter = \"front\"\n" + shape])
        XCTAssertTrue(said.contains("`cast member kid:.slot.s.after` names `front`, which is no shape's `id` of the cast member `kid` (there are: back)"), said)
        said = refusal(["kid": "[slot.s]\nat = [0, 0]\n" + shape])
        XCTAssertTrue(said.contains("size"), said)
        said = refusal(["box": box], use: """
        [[shape]]
        cast-member = "box"
        id = "box-a"
        at = [100, 150]
        in = "box-b/inside"

        [[shape]]
        cast-member = "box"
        id = "box-b"
        at = [300, 150]
        in = "box-a/inside"
        """)
        XCTAssertTrue(said.contains("a slot of a member it holds itself"), said)
    }

    func testASmallFormsSlotShowsNothing() throws {
        let s = try scene(card + boxUse + "\nsize = 48\n", props: ["box": box])
        let green = try XCTUnwrap(s.named["green-card"])
        guard case .shape(let g) = green else { return XCTFail() }
        let pose = try XCTUnwrap(s.framePose(s.actors[g], 0)?.0)
        XCTAssertEqual(pose.alpha, 0, "the content of a slot of a use drawn small is not drawn")
    }

    func testAPartDrawnAloneHasItsAddressInTheCastMemberFile() throws {
        let url = scratch.appendingPathComponent("props/kid.toml")
        try Data(arm.utf8).write(to: url)
        let s = try loadDrawing(castMember: url)
        let part = try XCTUnwrap(s.groups.first { $0.rig != nil })
        XCTAssertEqual(part.address, SceneFile.Address([.key("group"), .key("arm")]))
        XCTAssertEqual(s.actors[0].address, SceneFile.Address([.key("shape"), .index(0)]))
    }

    /// A kid: a head that nods and an arm that waves, raised by the pose `wave`, with a small form.
    let kid = """
    height = 240

    [group.head]
    joint = [0, -30]

    [group.arm]
    joint = [20, 0]

    [pose.wave]
    arm = { tilt = -60 }

    [gesture.nod]
    head = { at = 0, dur = 0.5, tilt = 8 }

    [gesture.swing]
    span = 0.6
    arm = { at = 0, dur = 0.6, tilt = 10, wave = "swing" }

    [[shape]]
    kind = "rect"
    size = [30, 60]
    at = [0, 0]

    [[shape]]
    kind = "disc"
    size = 20
    at = [0, -40]
    in = "head"

    [[shape]]
    kind = "rect"
    size = [30, 8]
    at = [35, 0]
    in = "arm"

    [form.small]
    height = 240
    under = 80

    [[form.small.shape]]
    kind = "disc"
    size = 40
    at = [0, 0]
    """

    func kidUse(_ play: String, size: String = "") -> String {
        "[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\n\(size)play = \(play)\n"
    }

    func testAPlayPutsAGesturesAccentsOnTheUsesPartAtItsTime() throws {
        let s = try scene(kidUse("{ gesture = \"nod\", at = 2 }"), props: ["kid": kid], head: "size = [400, 300]\nfps = 30\nend = 4\n")
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("  group kid-a/head") && $0.contains("accents 2.00") }, s.summary.joined(separator: "\n"))
        let run = try XCTUnwrap(s.run(of: .named("kid-a/head"), key: "tilt"))
        guard case .number(let peak)? = run.value(at: 2.25) else { return XCTFail("no tilt at 2.25") }
        XCTAssertEqual(peak, 8, accuracy: 0.5)
        XCTAssertEqual(run.value(at: 1.5), .number(0))
        let arm = try XCTUnwrap(s.groups.first { $0.name == "kid-a/arm" })
        XCTAssertTrue(arm.accents.isEmpty, "a gesture moves only the things it names")
    }

    func testAPlaysCountRepeatsTheGestureASpanApart() throws {
        let s = try scene(kidUse("{ gesture = \"swing\", at = 2, count = 3 }"), props: ["kid": kid], head: "size = [400, 300]\nfps = 30\nend = 4\n")
        let arm = try XCTUnwrap(s.groups.first { $0.name == "kid-a/arm" })
        XCTAssertEqual(arm.accents.map(\.at), [2.0, 2.6, 3.2])
    }

    /// A gesture may name a shape copied by `each` by the `id` it is written with: every copy takes the accent, and its
    /// `stagger` delays each copy by its place among them, so the copies go in turn.
    func testAGestureOnAnEachShapeReachesEveryCopyInTurn() throws {
        let pad = """
        height = 240

        [gesture.tap]
        dot = { at = 0, dur = 0.2, by = [0, 4], stagger = 0.1 }

        [[shape]]
        id = "dot"
        kind = "disc"
        each = 3
        size = 10
        at = ["= -20 + i * 20", 0]
        """
        let s = try scene("[[shape]]\ncast-member = \"pad\"\nid = \"pad-a\"\nat = [200, 150]\nplay = { gesture = \"tap\", at = 1 }\n", props: ["pad": pad])
        let dots = s.actors.filter { $0.shape != nil }
        XCTAssertEqual(dots.count, 3)
        for (k, dot) in dots.enumerated() {
            XCTAssertEqual(dot.accents.map(\.at), [1 + 0.1 * Double(k)], "copy \(k + 1)")
        }
    }

    func testAPoseOnAnEachShapeReachesEveryCopy() throws {
        let pad = """
        height = 240

        [pose.dim]
        dot = { opacity = 0 }

        [[shape]]
        id = "dot"
        kind = "disc"
        each = 3
        size = 10
        at = ["= -20 + i * 20", 0]
        """
        let s = try scene("[[go]]\nuse = \"pad-a\"\nto = \"dim\"\nat = 1\ndur = 0.5\n\n[[shape]]\ncast-member = \"pad\"\nid = \"pad-a\"\nat = [200, 150]\n", props: ["pad": pad])
        for k in 1...3 {
            let run = try XCTUnwrap(s.run(of: .named("pad-a/dot-\(k)"), key: "opacity"), "copy \(k)")
            XCTAssertEqual(run.values.first ?? nil, .number(1), "copy \(k) at rest")
            XCTAssertEqual(run.values.last ?? nil, .number(0), "copy \(k) in the pose")
        }
    }

    func testAPlayOnAPosedPartSwingsAboutThePose() throws {
        let head = "size = [400, 300]\nfps = 30\nend = 3\n"
        let play = kidUse("{ gesture = \"swing\", at = 1.5 }")
        let posed = try scene("[[go]]\nuse = \"kid-a\"\nto = \"wave\"\nat = 0.5\ndur = 0.5\n\n" + play, props: ["kid": kid], head: head)
        let plain = try scene(play, props: ["kid": kid], head: head)
        let a = try XCTUnwrap(posed.run(of: .named("kid-a/arm"), key: "tilt"))
        let b = try XCTUnwrap(plain.run(of: .named("kid-a/arm"), key: "tilt"))
        var swung = false
        for k in a.values.indices where Double(k) / a.fps >= 1.0 {
            guard case .number(let x)? = a.values[k], case .number(let y)? = b.values[k] else { return XCTFail("no tilt at frame \(k)") }
            XCTAssertEqual(x - y, -60, accuracy: 1e-6, "frame \(k): the pose's tilt plus the swing")
            if abs(y) > 1 { swung = true }
        }
        XCTAssertTrue(swung, "the swing moves the arm")
    }

    func testAPlayAtABeat() throws {
        let s = try scene("[beats]\nhello = 1.5\n\n" + kidUse("{ gesture = \"nod\", at = \"hello+0.5\" }"), props: ["kid": kid], head: "size = [400, 300]\nfps = 30\nend = 4\n")
        let head = try XCTUnwrap(s.groups.first { $0.name == "kid-a/head" })
        XCTAssertEqual(head.accents.map(\.at), [2.0])
    }

    func testPlayRefusals() {
        var said = refusal(["kid": kid], use: kidUse("{ gesture = \"shrug\", at = 1 }"))
        XCTAssertTrue(said.contains("`shape[0].play.gesture` names `shrug`, which is no gesture of the cast member `kid` (there are: nod, swing)"), said)
        said = refusal(["kid": kid], use: kidUse("{ gesture = \"nod\", at = 1, count = 0 }"))
        XCTAssertTrue(said.contains("`shape[0].play.count` is a whole number from 1 to 100"), said)
        said = refusal(["kid": kid], use: kidUse("{ gesture = \"nod\", at = 1, count = 101 }"))
        XCTAssertTrue(said.contains("`shape[0].play.count` is a whole number from 1 to 100"), said)
        said = refusal(["kid": kid + "\n[gesture.kick]\nleg = { at = 0, tilt = 5 }\n"], use: kidUse("{ gesture = \"nod\", at = 1 }"))
        XCTAssertTrue(said.contains("names `leg`, which is no part and no shape's `id` of the cast member `kid` (there are: arm, head)"), said)
        said = refusal(["kid": kid + "\n[gesture.kick]\narm = { at = -1, tilt = 5 }\n"], use: kidUse("{ gesture = \"kick\", at = 1 }"))
        XCTAssertTrue(said.contains("`cast member kid:.gesture.kick.arm.at` is seconds from the gesture's start, a number 0 or above"), said)
        said = refusal(["kid": kid + "\n[gesture.kick]\narm = { at = 0, move = \"wiggle\" }\n"], use: kidUse("{ gesture = \"nod\", at = 1 }"))
        XCTAssertTrue(said.contains("a gesture holds accents alone"), said)
        // A gesture's accent is refused where the cast member file writes it, not on the thing it is copied onto.
        said = refusal(["kid": kid + "\n[gesture.kick]\narm = { at = 0, tilt = 5, wave = \"wobble\" }\n"], use: kidUse("{ gesture = \"kick\", at = 1 }"))
        XCTAssertTrue(said.contains("`cast member kid:.gesture.kick.arm.wave` is bump or swing, not `wobble`"), said)
        said = refusal(["kid": kid + "\n[gesture.kick]\narm = { at = 0, tilt = 5, stagger = 0.1 }\n"], use: kidUse("{ gesture = \"kick\", at = 1 }"))
        XCTAssertTrue(said.contains("`cast member kid:.gesture.kick.arm.stagger` is for a shape: `arm` is a part"), said)
        said = refusal(["kid": kid + "\n[gesture.kick]\narm = [{ at = 0, tilt = 5 }, { at = 0.5, dur = 0.2 }]\n"], use: kidUse("{ gesture = \"kick\", at = 1 }"))
        XCTAssertTrue(said.contains("`cast member kid:.gesture.kick.arm[1]`: an accent changes at least one of"), said)
        let many = "[" + Array(repeating: "{ gesture = \"nod\", at = 1, count = 100 }", count: 101).joined(separator: ", ") + "]"
        said = refusal(["kid": kid], use: kidUse(many))
        XCTAssertTrue(said.contains("makes more than 10,000 accents"), said)
    }

    func testAGestureStatesItsStrideAndMovesNothingByIt() throws {
        let strode = kid.replacingOccurrences(of: "[gesture.swing]\nspan = 0.6\n", with: "[gesture.swing]\nspan = 0.6\nstride = 48\n")
        XCTAssertNotEqual(strode, kid)
        XCTAssertEqual(try CastMemberFile(name: "kid", text: strode).rigLine, "rig: parts arm, head; poses wave; gestures nod, swing (stride 48)")
        XCTAssertEqual(try CastMemberFile(name: "kid", text: kid).rigLine, "rig: parts arm, head; poses wave; gestures nod, swing")
        let play = kidUse("{ gesture = \"swing\", at = 1, count = 2 }")
        let a = try scene(play, props: ["kid": strode]), b = try scene(play, props: ["kid": kid])
        XCTAssertEqual(try bytes(a, at: 1.3), try bytes(b, at: 1.3), "a stride is said, never applied")
        let arm = try XCTUnwrap(a.groups.first { $0.name == "kid-a/arm" })
        XCTAssertEqual(arm.accents.map(\.at), [1.0, 1.6])
        // A stride from a param is checked once filled.
        let param = kid.replacingOccurrences(of: "[gesture.swing]\nspan = 0.6\n", with: "[gesture.swing]\nspan = 0.6\nstride = \"$step\"\n") + "\n\n[params]\nstep = 30\n"
        XCTAssertNoThrow(try scene(play, props: ["kid": param]))
    }

    func testStrideRefusals() {
        let unplayed = kidUse("{ gesture = \"nod\", at = 1 }")
        for bad in ["0", "-12", "\"far\"", "[1, 2]"] {
            let castMember = kid.replacingOccurrences(of: "[gesture.swing]\nspan = 0.6\n", with: "[gesture.swing]\nspan = 0.6\nstride = \(bad)\n")
            let said = refusal(["kid": castMember], use: unplayed)
            XCTAssertTrue(said.contains("`cast member kid:.gesture.swing.stride` is the px one play of the gesture carries the member the way it faces, drawn 240 px tall, a number above 0"), "\(bad): \(said)")
        }
        let param = kid.replacingOccurrences(of: "[gesture.swing]\nspan = 0.6\n", with: "[gesture.swing]\nspan = 0.6\nstride = \"$step\"\n") + "\n\n[params]\nstep = 0\n"
        let said = refusal(["kid": param], use: kidUse("{ gesture = \"swing\", at = 1 }"))
        XCTAssertTrue(said.contains("stride` is the px one play of the gesture carries the member"), said)
        let part = kid + "\n[group.stride]\njoint = [0, 0]\n"
        XCTAssertTrue(refusal(["kid": part], use: unplayed).contains("`stride` is already a name in the cast member `kid`"))
    }

    func testAPlayAskedOfASmallerFormIsNoted() throws {
        let s = try scene(kidUse("{ gesture = \"nod\", at = 1 }", size: "size = 48\n"), props: ["kid": kid])
        XCTAssertEqual(s.rigNotes, ["`shape[0].play`: `kid-a` is drawn in its `small` form, so its play of `nod` moves nothing"])
        XCTAssertTrue(s.groups.filter { $0.rig != nil }.allSatisfy { $0.accents.isEmpty })
    }

    let tooled = "size = [400, 300]\nfps = 30\nend = 2\n\n[style]\nname = \"\(TooledPreset.name)\"\n\n"

    /// The amplitude the `n`th shape drawn is redrawn at, at `t`.
    func amplitude(_ s: Scene, _ n: Int, at t: Double = 0.5) throws -> Double {
        try XCTUnwrap(s.wobble(n, at: t, memo: nil)).amplitude
    }

    func testAMembersCaseStandsStillWhileItsSlotsContentMoves() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "laptop"
        id = "lap-a"
        at = [200, 150]

        [[shape]]
        kind = "disc"
        id = "ball"
        size = 20
        at = [-40, 0]
        in = "lap-a/screen"
        move = { at = 0, dur = 1, to = [40, 0], ease = "linear" }
        """, props: ["laptop": """
        [group.lid]
        joint = [0, 0]

        [slot.screen]
        at = [0, -40]
        size = [160, 100]
        in = "lid"
        clip = "glass"

        [[shape]]
        kind = "rect"
        id = "base"
        size = [180, 10]
        at = [0, 5]

        [[shape]]
        kind = "rect"
        id = "glass"
        size = [160, 100]
        at = [0, -40]
        in = "lid"
        """], head: tooled)
        // Drawn as the base, the glass, then the ball at the screen's place after the member's last shape.
        XCTAssertEqual(try amplitude(s, 0), 0, "the base")
        XCTAssertEqual(try amplitude(s, 1), 0, "the glass")
        XCTAssertGreaterThan(try amplitude(s, 2), 0, "the ball")
    }

    /// A kid whose right forearm raises: a body, and a forearm in its part.
    let armKid = """
    [group.forearm-right]
    joint = [20, 0]

    [gesture.raise]
    forearm-right = { at = 0, dur = 1, tilt = 40 }

    [[shape]]
    kind = "rect"
    id = "body"
    size = [30, 60]
    at = [0, 0]

    [[shape]]
    kind = "rect"
    id = "forearm"
    size = [30, 8]
    at = [35, 0]
    in = "forearm-right"
    """

    func testAPartWobblesByItsOwnMotionAndTheBodyDoesNot() throws {
        let s = try scene("[[shape]]\ncast-member = \"kid\"\nid = \"kid-a\"\nat = [200, 150]\nplay = { gesture = \"raise\", at = 0 }\n", props: ["kid": armKid], head: tooled)
        XCTAssertEqual(try amplitude(s, 0), 0)
        XCTAssertGreaterThan(try amplitude(s, 1), 0)
    }

    func testAWholeUseInFlightWobblesEveryPart() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "kid"
        id = "kid-a"
        at = [60, 150]
        move = { at = 0, dur = 1, to = [340, 150], ease = "linear" }
        """, props: ["kid": armKid], head: tooled)
        XCTAssertGreaterThan(try amplitude(s, 0), 0)
        XCTAssertGreaterThan(try amplitude(s, 1), 0)
    }
}

extension CastMemberRigTests {
    var package: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    var rigFixtures: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/rig") }

    func fixture(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: rigFixtures.appendingPathComponent(name)) as? Scene)
    }

    /// The spike's three members, ported: each cast member reports the rig the standard names give its class.
    func testThePortedMembersReportTheirRigs() throws {
        let props = rigFixtures.appendingPathComponent("props")
        let kid = try CastMemberFile(contentsOf: props.appendingPathComponent("kid.toml"))
        XCTAssertEqual(kid.parts, ["arm-left", "arm-right", "eyes", "forearm-left", "forearm-right", "hand-left", "hand-right", "head", "leg-left", "leg-right"])
        XCTAssertEqual(kid.poses, ["hips", "wave"])
        XCTAssertEqual(kid.gestures, ["blink", "nod", "walk", "wave"])
        XCTAssertEqual(kid.slots, [])
        let laptop = try CastMemberFile(contentsOf: props.appendingPathComponent("laptop.toml"))
        XCTAssertEqual(laptop.rigLine, "rig: parts keys, lid; poses closed; gestures type; slots screen (164 × 98)")
        let folder = try CastMemberFile(contentsOf: props.appendingPathComponent("folder.toml"))
        XCTAssertEqual(folder.rigLine, "rig: parts flap; poses open; gestures take; slots inside (200 × 140)")
        XCTAssertNil(try CastMemberFile(name: "plain", text: "[[shape]]\nkind = \"disc\"\nsize = 4\n").rigLine)
        for name in ["kid.toml", "laptop.toml", "folder.toml"] {
            XCTAssertNoThrow(try loadDrawing(castMember: props.appendingPathComponent(name)), name)
        }
    }

    /// Two folders in their own poses at once, with no scene state for the pair.
    func testTwoFoldersStandInTheirOwnPosesAtOnce() throws {
        let s = try fixture("folder.liven")
        let a = try XCTUnwrap(s.run(of: .named("folder-a/flap"), key: "scale"))
        let b = try XCTUnwrap(s.run(of: .named("folder-b/flap"), key: "scale"))
        XCTAssertNotEqual(a.value(at: 2.0), b.value(at: 2.0), "a open, b shut")
        XCTAssertEqual(a.value(at: 3.3), b.value(at: 3.3), "both open")
        XCTAssertNotEqual(a.value(at: 4.6), b.value(at: 4.6), "a shut, b open")
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("  group folder-a/inside (slot inside of folder") }, s.summary.joined(separator: "\n"))
    }

    /// The lolly stands at kid-a's right hand, which the pose `wave` raises.
    func testTheLollyFollowsTheHandThroughAPose() throws {
        let s = try fixture("kid.liven")
        let lolly = try XCTUnwrap(s.run(of: .named("lolly"), key: "at"))
        guard case .point(_, let before)? = lolly.value(at: 1.9), case .point(_, let raised)? = lolly.value(at: 2.7) else {
            return XCTFail("no place for the lolly")
        }
        XCTAssertLessThan(raised, before - 60, "the hand, and the lolly with it, rose")
        XCTAssertNoThrow(try fixture("laptop.liven"))
    }

    /// `Examples/rig.liven`: two kids in their own poses, one nodding and one walking, a lolly, and a folder.
    func testTheRigExample() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/rig.liven")) as? Scene)
        let lines = s.summary
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group kid-a/head (part head of rig-kid, in kid-a)") && $0.contains("accents 1.00") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group kid-b/leg-left") && $0.contains("accents 4.00, accents 4.80, accents 5.60, accents 6.40") })
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group folder/inside (slot inside of rig-folder") })
        XCTAssertTrue(s.rigNotes.isEmpty)
    }

    /// `Examples/animals.liven`: a crow that takes off from its post, flies across and lands, and a horse that walks
    /// in under it, carried at its walk's stride so its planted hooves do not slide.
    func testTheAnimalsExample() throws {
        let url = package.appendingPathComponent("Examples/animals.liven")
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let lines = s.summary
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group crow/body (part body of crow, in crow)") && $0.contains("goes to flight 0.90") && $0.contains("goes to perch 4.70") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group crow/wing (part wing of crow") && $0.contains("accents 1.30, accents 1.90") })
        XCTAssertTrue(s.rigNotes.isEmpty)

        // The horse's move carries it the walk's stride, scaled to its drawn height, every span.
        let horse = try CastMemberFile(contentsOf: BuiltInCastMembers.file(named: "horse"))
        let stride = try XCTUnwrap(horse.strides["walk"])
        let walk = try XCTUnwrap((try SceneFile(contentsOf: BuiltInCastMembers.file(named: "horse")).values["gesture"] as? [String: Any])?["walk"] as? [String: Any])
        let span = try XCTUnwrap((walk["span"] as? NSNumber)?.doubleValue)
        let scene = try SceneFile(contentsOf: url)
        let use = try XCTUnwrap((scene.values["shape"] as? [[String: Any]])?.first { ($0["id"] as? String) == "horse" })
        let size = try XCTUnwrap((use["size"] as? NSNumber)?.doubleValue)
        let from = try XCTUnwrap(use["at"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
        let move = try XCTUnwrap(use["move"] as? [String: Any])
        let to = try XCTUnwrap(move["to"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
        let dur = try XCTUnwrap((move["dur"] as? NSNumber)?.doubleValue)
        XCTAssertEqual(move["ease"] as? String, "linear")
        XCTAssertEqual((to[0] - from[0]) / dur * span, stride * size / 240, accuracy: 1e-9, "carried at the walk's stride every span")
        let play = try XCTUnwrap(use["play"] as? [String: Any])
        XCTAssertEqual((play["count"] as? NSNumber)?.doubleValue ?? 1, dur / span, accuracy: 1e-9, "the walk plays the whole way across")
    }

    /// `Examples/flora.liven`: the seven plants on one ground line by one number, each standing at its foot, the tree
    /// growing, turning to autumn and shedding, and a crow that flies in and lands on the tree's `perch`, following it
    /// as the tree sways.
    func testTheFloraExample() throws {
        let url = package.appendingPathComponent("Examples/flora.liven")
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let lines = s.summary
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group tree/perch (part perch of tree, in tree/branch-2)") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group tree/stem (part stem of tree, in tree)") && $0.contains("accents 0.20, accents 3.00, accents 6.00") })
        // The tree comes up from nothing: it appears as its `grow`, played at 0.2, reaches its low point.
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group tree (sprite of tree): appears 1.00") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group crow/body (part body of crow, in crow)") && $0.contains("goes to flight 0.00") && $0.contains("goes to perch 4.70") })
        XCTAssertTrue(lines.contains { $0.contains("(in tree/leaf): there from 0, goes to autumn 6.00, accents 7.20") })
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group seaweed#1/stem-1") && $0.contains("accents 0.00, accents 5.00") }, "the seaweed's sway is the water's, 5 s a swing")
        XCTAssertTrue(s.rigNotes.isEmpty)

        // The seven stand on one ground line: every plant's use at one size and one `at.y`, and the ground's top
        // 95 px under it, the foot of a 240 px member drawn at 200.
        let scene = try SceneFile(contentsOf: url)
        let shapes = try XCTUnwrap(scene.values["shape"] as? [[String: Any]])
        let plants = shapes.filter { ["sunflower", "tree", "pine", "palm", "bush", "cactus", "seaweed"].contains($0["cast-member"] as? String ?? "") }
        XCTAssertEqual(plants.count, 7)
        for plant in plants {
            XCTAssertEqual((plant["size"] as? NSNumber)?.doubleValue, 200, "\(plant["cast-member"] ?? "")")
            XCTAssertEqual((plant["at"] as? [Any])?.last.flatMap { ($0 as? NSNumber)?.doubleValue }, 520, "\(plant["cast-member"] ?? "")")
        }
        let ground = try XCTUnwrap(shapes.first { ($0["kind"] as? String) == "rect" })
        let groundAt = try XCTUnwrap(ground["at"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
        let groundSize = try XCTUnwrap(ground["size"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
        XCTAssertEqual(groundAt[1] - groundSize[1] / 2, 520 + 114 * 200 / 240, accuracy: 1e-9, "the ground starts at the plants' foot")

        // Once landed, the crow stands on the perch wherever the swaying tree carries it: the crow's `at` each frame
        // is the perch's place then, 41 px up, and before the hand-over it is the move's own pose.
        for t in [5.0, 6.0, 8.0, 9.5] {
            XCTAssertEqual(try ValueText.eval("at('crow') - at('tree/perch')", scene: s, at: t), "[0, -41]", "at \(t) s")
        }
        XCTAssertEqual(try ValueText.eval("at('crow') - pose", scene: s, at: 3, thing: "crow"), "[0, 0]", "on its move at 3 s")
        XCTAssertNotEqual(try ValueText.eval("at('tree/perch')", scene: s, at: 5), try ValueText.eval("at('tree/perch')", scene: s, at: 6), "the perch moves with the sway")
    }

    /// `Examples/garden.liven`: the nine flowers and small plants on the ground line `flora.liven`'s trees stand on,
    /// the flower going from `bud` to open to `wilt`, the leaf turning to `autumn` and the sprout coming up.
    func testTheGardenExample() throws {
        let url = package.appendingPathComponent("Examples/garden.liven")
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let lines = s.summary
        // Neomod's flower closes its petals for `bud` and droops the whole bloom for `wilt`.
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group flower/bloom (part bloom of flower, in flower/stem)") && $0.contains("goes to wilt 6.50") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.contains("(in flower/bloom") && $0.contains("goes to bud 0.00, goes to rest 2.00") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group leaf/leaf (part leaf of leaf, in leaf/stem)") && $0.contains("goes to autumn 5.00") })
        XCTAssertTrue(lines.contains { $0.hasPrefix("  group sprout (sprite of sprout): appears 1.20") })
        XCTAssertTrue(s.rigNotes.isEmpty)

        // The nine stand on the trees' ground line: every plant's use at one size and one `at.y`, its foot 76 px
        // under it, which is where the ground starts and where `flora.liven`'s ground starts.
        let scene = try SceneFile(contentsOf: url)
        let shapes = try XCTUnwrap(scene.values["shape"] as? [[String: Any]])
        let nine = ["flower", "tulip", "rose", "grass", "fern", "leaf", "sprout", "potted-plant", "mushroom"]
        let plants = shapes.filter { nine.contains($0["cast-member"] as? String ?? "") }
        XCTAssertEqual(Set(plants.compactMap { $0["cast-member"] as? String }), Set(nine))
        for plant in plants {
            XCTAssertEqual((plant["size"] as? NSNumber)?.doubleValue, 160, "\(plant["cast-member"] ?? "")")
            XCTAssertEqual((plant["at"] as? [Any])?.last.flatMap { ($0 as? NSNumber)?.doubleValue }, 539, "\(plant["cast-member"] ?? "")")
        }
        let ground = try XCTUnwrap(shapes.first { ($0["kind"] as? String) == "rect" })
        let groundAt = try XCTUnwrap(ground["at"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
        let groundSize = try XCTUnwrap(ground["size"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
        XCTAssertEqual(groundAt[1] - groundSize[1] / 2, 539 + 114 * 160 / 240, accuracy: 1e-9, "the ground starts at the plants' foot")
        XCTAssertEqual(groundAt[1] - groundSize[1] / 2, 520 + 114 * 200 / 240, accuracy: 1e-9, "the trees' ground line in flora.liven")
    }
}
