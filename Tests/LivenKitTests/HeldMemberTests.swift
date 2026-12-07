import XCTest
@testable import LivenKit

/// A cast member that holds another: a `[[shape]]` of the holder that says `cast-member`, a held use, expanded as a
/// movie's use is in the round after its holder's, its names scoped through both members, drawn where its entry
/// stands in the holder, and refused where it would hold itself.
final class HeldMemberTests: XCTestCase {
    var package: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    var held: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/held") }
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-held-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func fixture(_ name: String) throws -> Scene {
        let drawing = try loadDrawing(scene: held.appendingPathComponent(name))
        return try XCTUnwrap(drawing as? Scene)
    }

    /// The place among the scene's shapes, which is their draw order at rest, of the shape whose `id` is `name`.
    func shape(_ s: Scene, _ name: String, line: UInt = #line) throws -> Int {
        guard case .shape(let n)? = s.named[name] else {
            XCTFail("no shape `\(name)`", line: line)
            throw LivenError("no shape `\(name)`")
        }
        return n
    }

    /// A movie in the scratch folder, with the members given beside it.
    func scene(_ text: String, props: [String: String]) throws -> Scene {
        for (member, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(member).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func refusal(_ text: String, props: [String: String], line: UInt = #line) -> String {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    let movie = "size = [400, 400]\nfps = 24\nend = 1\n\n[[shape]]\ncast-member = \"holder\"\nid = \"h\"\nat = [200, 200]\n"

    /// A member with a param `lift` and one part, holding `inner` by the entry given.
    func holder(_ entry: String) -> String {
        "height = 100\n\n[params]\nlift = 0\n\n[group.arm]\njoint = [0, 0]\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [20, 20]\n\n[[shape]]\ncast-member = \"inner\"\n" + entry
    }

    let inner = "height = 100\n\n[params]\nside = 1\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"

    func testHeldUseExpands() throws {
        let s = try fixture("held.liven")
        let groups = s.groups.map(\.name)
        for name in ["fig/hand-left", "fig/hand-left/fingers", "fig/hand-left/grip", "fig/hand-right", "fig/hand-right/fingers", "fig/hand-right/grip"] {
            XCTAssertTrue(groups.contains(name), name)
        }
        let hand = try XCTUnwrap(s.groups.first { $0.name == "fig/hand-left" })
        XCTAssertEqual(hand.parent.map { s.groups[$0].name }, "fig/arm-left")
        XCTAssertEqual(hand.castMember, "held-hand")
        // The figure hands its skin down: the right hand's palm is painted in the figure's yellow.
        let palm = s.actors[try shape(s, "fig/hand-right/palm")]
        guard case .color(let painted)? = (palm.shape as? Block)?.paint.fill else { return XCTFail("the palm has no color") }
        XCTAssertEqual(painted, try s.env.style.color("skin-yellow"))
    }

    func testDrawnWhereWritten() throws {
        let s = try fixture("held.liven")
        let hand = try ["palm", "thumb", "finger-1", "finger-2", "finger-3"].map { try shape(s, "fig/hand-left/\($0)") }
        let arms = try ["fig/arm-left-limb", "fig/arm-right-limb"].map { try shape(s, $0) }
        let sleeve = try shape(s, "fig/sleeve")
        XCTAssertTrue(hand.allSatisfy { $0 > arms.max()! && $0 < sleeve }, "\(hand) \(arms) \(sleeve)")
        // The ball in the right hand's grip is drawn just after its last finger.
        let ball = try shape(s, "ball")
        XCTAssertEqual(ball - 1, try shape(s, "fig/hand-right/finger-3"))
        XCTAssertLessThan(ball, sleeve)
    }

    func testRefusals() {
        let props = ["inner": inner]
        func said(_ entry: String, movie: String? = nil, members: [String: String] = [:]) -> String {
            refusal(movie ?? self.movie, props: props.merging(["holder": holder(entry)]) { $1 }.merging(members) { $1 })
        }
        let none = said("at = [0, 0]\n")
        XCTAssertTrue(none.contains("`cast member holder: shape[1]` holds the cast member `inner` and needs an `id`"), none)
        let slash = said("id = \"a/b\"\nat = [0, 0]\n")
        XCTAssertTrue(slash.contains("`cast member holder: shape[1].id` is `a/b`: a held use's `id` has no slash and no dot"), slash)
        let param = said("id = \"lift\"\nat = [0, 0]\n")
        XCTAssertTrue(param.contains("is `lift`, a param of the cast member `holder`"), param)
        let on = said("id = \"i\"\non = \"arm\"\n")
        XCTAssertTrue(on.contains("`cast member holder: shape[1].on` is not a key here: a cast member's shape cannot have `on` or `tuck`"), on)
        let moving = said("id = \"i\"\nat = [0, 0]\nwith = { side = \"$lift\" }\n", movie: movie + "with = { lift = \"= t\" }\n")
        XCTAssertTrue(moving.contains("`cast member holder: shape[1].with.side` hands `$lift` down to `i`, but `h` moves `lift` in time"), moving)
        let set = said("id = \"i\"\nat = [0, 0]\n", members: ["inner": inner + "\n[mark.a]\nat = [0, 0, 0]\n"])
        XCTAssertTrue(set.contains("`inner` is a set, which a movie places; a member cannot hold one"), set)
    }

    func testLoopRefused() {
        for (movie, chain) in [("held-loop.liven", "held-loop-a → held-loop-b → held-loop-a"), ("held-self.liven", "held-self → held-self")] {
            do {
                _ = try fixture(movie)
                XCTFail("\(movie) not refused")
            } catch {
                XCTAssertTrue("\(error)".contains("a member cannot hold itself (\(chain))"), "\(error)")
            }
        }
    }

    func testHeldInsidesHaveNoAddress() throws {
        // In a movie, only the movie's own entries are addressed: the figure's use and the ball.
        let layout = try fixture("held.liven").layout(at: 0)
        XCTAssertEqual(layout.items.compactMap { $0.address?.description }.sorted(), ["shape[0]", "shape[1]"])
        // Drawn alone, the figure's held use is its entry, and what it holds is the hand's, addressed nowhere.
        let drawing = try loadDrawing(castMember: held.appendingPathComponent("props/held-figure.toml"))
        let alone = try XCTUnwrap(drawing as? Scene)
        let hand = try XCTUnwrap(alone.groups.first { $0.name.hasSuffix("/hand-left") })
        XCTAssertEqual(hand.address?.description, "shape[3]")
        let insides = alone.groups.filter { $0.name.hasPrefix(hand.name + "/") }
        XCTAssertEqual(insides.count, 2, "its fingers and its grip")
        XCTAssertTrue(insides.allSatisfy { $0.address == nil })
        XCTAssertEqual(alone.groups.first { $0.name.hasSuffix("/arm-left") }?.address?.description, "group.arm-left", "the figure's part is its own")
        // Its shapes: the figure's four addressed as the figure's file writes them, the hands' ten addressed nowhere.
        let addresses = alone.layout(at: 0).items.map { $0.address?.description }
        XCTAssertEqual(addresses.compactMap { $0 }, ["shape[0]", "shape[1]", "shape[2]", "shape[5]"])
        XCTAssertEqual(addresses.filter { $0 == nil }.count, 10)
    }

    func testRigLine() throws {
        let figure = try CastMemberFile(contentsOf: held.appendingPathComponent("props/held-figure.toml"))
        XCTAssertEqual(figure.holds.map(\.id), ["hand-left", "hand-right"])
        XCTAssertEqual(figure.holds.map(\.member), ["held-hand", "held-hand"])
        XCTAssertTrue(figure.rigLine?.contains("holds hand-left (held-hand), hand-right (held-hand)") ?? false, figure.rigLine ?? "")
    }

    // MARK: Poses, gestures and gos reach a held use

    /// The figure of `held.liven` used as `fig` in a movie in the scratch folder, with its members beside it, and the
    /// lines given after the use; `use` holds any keys added to the use.
    func figure(_ after: String, use: String = "", size: Int = 240, figure edit: (String) -> String = { $0 }, hand handEdit: (String) -> String = { $0 }) throws -> Scene {
        let hand = handEdit(try String(contentsOf: held.appendingPathComponent("props/held-hand.toml"), encoding: .utf8))
        let figure = edit(try String(contentsOf: held.appendingPathComponent("props/held-figure.toml"), encoding: .utf8))
        let text = "size = [480, 480]\nfps = 24\nend = 3\n\n[style]\nname = \"neomod\"\n\n[[shape]]\ncast-member = \"held-figure\"\nid = \"fig\"\nat = [240, 240]\nsize = \(size)\n\(use)\n\(after)"
        return try scene(text, props: ["held-hand": hand, "held-figure": figure])
    }

    func figureRefusal(_ after: String, figure edit: @escaping (String) -> String = { $0 }, hand handEdit: @escaping (String) -> String = { $0 }, line: UInt = #line) -> String {
        do {
            _ = try figure(after, figure: edit, hand: handEdit)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// A param's value at a time: what the use's track gives, or for a param no go or formula moves, nil.
    func closed(_ s: Scene, _ use: String, at t: Double) -> Double? { s.paramReading("closed", of: use, at: t)?.first }

    func testPoseClosesHeldHand() throws {
        let s = try fixture("held.liven")
        XCTAssertEqual(try XCTUnwrap(closed(s, "fig/hand-left", at: 0.5)), 0, accuracy: 1e-9)
        let mid = try XCTUnwrap(closed(s, "fig/hand-left", at: 1.5))
        XCTAssertGreaterThan(mid, 0)
        XCTAssertLessThan(mid, 1)
        XCTAssertEqual(try XCTUnwrap(closed(s, "fig/hand-left", at: 2.5)), 1, accuracy: 1e-9)
        // The right hand is in no pose of the figure's, so nothing moves its `closed`, which rests at 0.
        for t in [0.5, 1.5, 2.5] { XCTAssertEqual(closed(s, "fig/hand-right", at: t) ?? 0, 0, accuracy: 1e-9) }
        // The fingers turn by the param the go moves.
        let fingers = try XCTUnwrap(s.run(of: .named("fig/hand-left/fingers"), key: "tilt"))
        guard case .number(let shut)? = fingers.value(at: 2.5) else { return XCTFail("no tilt at 2.5") }
        XCTAssertEqual(shut, 70, accuracy: 1e-6)
    }

    func testGoTableReachesHeld() throws {
        let s = try figure("[[go]]\nuse = \"fig\"\nat = 1\ndur = 1\nparams = { hand-right = { closed = 0.5 } }\n")
        XCTAssertEqual(try XCTUnwrap(closed(s, "fig/hand-right", at: 3)), 0.5, accuracy: 1e-9)
        XCTAssertEqual(closed(s, "fig/hand-left", at: 3) ?? 0, 0, accuracy: 1e-9)
        let nobody = figureRefusal("[[go]]\nuse = \"fig\"\nat = 1\nparams = { nobody = { closed = 1 } }\n")
        XCTAssertTrue(nobody.contains("`go[0].params.nobody` is a table, which names a held use, and `fig` holds none called `nobody` (it holds: hand-left, hand-right)"), nobody)
        let word = figureRefusal("[[go]]\nuse = \"fig\"\nat = 1\nparams = { hand-right = { closed = \"shut\" } }\n")
        XCTAssertTrue(word.contains("`go[0].params.hand-right.closed`"), word)
    }

    func testGoByScopedName() throws {
        let s = try figure("[[go]]\nuse = \"fig/hand-right\"\nto = \"fist\"\nat = 1\ndur = 1\n")
        XCTAssertEqual(try XCTUnwrap(closed(s, "fig/hand-right", at: 2.5)), 1, accuracy: 1e-9)
        XCTAssertEqual(closed(s, "fig/hand-left", at: 2.5) ?? 0, 0, accuracy: 1e-9)
    }

    func testGoToRestOpensHeld() throws {
        let s = try figure("[[go]]\nuse = \"fig\"\nto = \"fist\"\nat = 0.5\ndur = 0.5\n\n[[go]]\nuse = \"fig\"\nto = \"rest\"\nat = 1.5\ndur = 0.5\n")
        XCTAssertEqual(try XCTUnwrap(closed(s, "fig/hand-left", at: 1.2)), 1, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(closed(s, "fig/hand-left", at: 2.5)), 0, accuracy: 1e-9)
    }

    func testGestureAccentsHeld() throws {
        let s = try figure("", use: "play = { gesture = \"wave\", at = 0 }")
        let hand = try XCTUnwrap(s.groups.first { $0.name == "fig/hand-left" })
        XCTAssertFalse(hand.accents.isEmpty, "the figure's gesture moves its held hand")
        let run = try XCTUnwrap(s.run(of: .named("fig/hand-left"), key: "tilt"))
        guard case .number(let rest)? = run.value(at: 2), case .number(let mid)? = run.value(at: 0.5) else { return XCTFail("no tilt") }
        XCTAssertNotEqual(mid, rest, accuracy: 1)
        let right = try XCTUnwrap(s.groups.first { $0.name == "fig/hand-right" })
        XCTAssertTrue(right.accents.isEmpty, "a gesture moves only the things it names")
    }

    func testPoseParamRefusals() throws {
        let unknown = figureRefusal("", figure: { $0.replacingOccurrences(of: "params = { closed = 1 }", with: "params = { grip = 1 }") })
        XCTAssertTrue(unknown.contains("`cast member held-figure: pose.fist.hand-left.params.grip` is not a param of the cast member `held-hand`"), unknown)
        let point = figureRefusal("", figure: { $0.replacingOccurrences(of: "params = { closed = 1 }", with: "params = { closed = [1, 2] }") })
        XCTAssertTrue(point.contains("`cast member held-figure: pose.fist.hand-left.params.closed`: the cast member's `closed` is a number, and this gives a point"), point)
    }

    // MARK: Forms, order, slots, faces and hide across the nesting

    /// The places among the scene's shapes, in draw order at rest, of every shape inside the group `group`.
    func run(_ s: Scene, of group: String) -> [Int] {
        s.actors.indices.filter { n in
            var g = s.actors[n].parent
            while let i = g {
                if s.groups[i].name == group { return true }
                g = s.groups[i].parent
            }
            return false
        }
    }

    func testFormBySizeThroughHolder() throws {
        // The figure at 120 px draws each 40 px hand at 20 px, under its `small` form's 30: the hand is its one disc.
        let small = try figure("", size: 120)
        XCTAssertNil(small.named["fig/hand-left/palm"], "a hand drawn at 20 px is its small form")
        XCTAssertEqual(run(small, of: "fig/hand-left").count, 1)
        // At 240 px each hand is drawn at 40 px, in its full form.
        let full = try figure("", size: 240)
        XCTAssertNotNil(full.named["fig/hand-left/palm"])
        XCTAssertEqual(run(full, of: "fig/hand-left").count, 5)
    }

    func testZPlacesHeldStack() throws {
        let plain = try figure("")
        let hand = run(plain, of: "fig/hand-left")
        XCTAssertLessThan(hand.max()!, try shape(plain, "fig/sleeve"), "as written, the hand is drawn under the sleeve")
        // A `z` on the held entry places the hand's whole run as one thing, in front of the sleeve.
        let raised = try figure("", figure: { $0.replacingOccurrences(of: "id = \"hand-left\"\n", with: "id = \"hand-left\"\nz = 5\n") })
        let after = run(raised, of: "fig/hand-left")
        XCTAssertEqual(after.count, hand.count)
        XCTAssertGreaterThan(after.min()!, try shape(raised, "fig/sleeve"))
        XCTAssertEqual(after.max()! - after.min()! + 1, after.count, "the hand's shapes stay together")
        // A `z` inside the hand moves its finger within the hand's run alone.
        let sunk = try figure("", hand: { $0.replacingOccurrences(of: "id = \"finger-1\"\n", with: "id = \"finger-1\"\nz = -1\n") })
        let within = run(sunk, of: "fig/hand-left")
        XCTAssertEqual(within, hand, "the hand's run holds the same places")
        XCTAssertEqual(try shape(sunk, "fig/hand-left/finger-1"), within.min()!, "the sunk finger is drawn first in the hand")
        XCTAssertLessThan(within.max()!, try shape(sunk, "fig/sleeve"))
    }

    func testSlotOfHeld() throws {
        let s = try fixture("held.liven")
        let ball = try shape(s, "ball")
        XCTAssertEqual(ball, try shape(s, "fig/hand-right/finger-3") + 1, "the ball is drawn right after the hand's last finger")
        XCTAssertLessThan(ball, try shape(s, "fig/sleeve"))
        // Closing the right hand turns its fingers, and the ball in their grip goes with them.
        let closing = try figure("[[go]]\nuse = \"fig\"\nat = 1\ndur = 1\nparams = { hand-right = { closed = 1 } }\n\n[[shape]]\nid = \"ball\"\nkind = \"disc\"\nin = \"fig/hand-right/grip\"\nat = [0, 0]\nsize = 10\ncolor = \"red\"\n")
        let b = closing.actors[try shape(closing, "ball")]
        let tip = closing.actors[try shape(closing, "fig/hand-right/finger-2")]
        let open = try XCTUnwrap(closing.framePose(b, 0.5)?.0), shut = try XCTUnwrap(closing.framePose(b, 2.5)?.0)
        XCTAssertGreaterThan(hypot(shut.x - open.x, shut.y - open.y), 2, "the ball moves as the fingers close")
        let tipOpen = try XCTUnwrap(closing.framePose(tip, 0.5)?.0), tipShut = try XCTUnwrap(closing.framePose(tip, 2.5)?.0)
        XCTAssertEqual(shut.x - open.x > 0, tipShut.x - tipOpen.x > 0, "the ball goes the way the fingers go")
    }

    func testHeldFace() throws {
        let holder = "height = 100\n\n[[shape]]\nkind = \"rect\"\nat = [0, 40]\nsize = [80, 20]\n\n[[shape]]\ncast-member = \"bust\"\nid = \"head\"\nat = [0, 0]\nsize = 100\nexpression = \"smile\"\n"
        let text = "size = [400, 400]\nfps = 24\nend = 2\n\n[style]\nname = \"neomod\"\n\n[[shape]]\ncast-member = \"holder\"\nid = \"h\"\nat = [200, 200]\nsize = 200\n\n[[go]]\nuse = \"h/head\"\nexpression = \"wink\"\nat = 0.5\ndur = 0.5\n"
        let s = try scene(text, props: ["holder": holder])
        let face = try XCTUnwrap(s.faces.first { $0.sprite == "h/head" }, "the held bust wears its face")
        XCTAssertNil(face.form)
        let lids = ["h/head/lid-left", "h/head/lid-right"].compactMap { name -> Int? in
            if case .shape(let n)? = s.named[name] { return n }
            return nil
        }
        XCTAssertEqual(lids.count, 2)
        let changed = lids.contains { n in
            guard let a = s.frameOutline(n, 0)?.path.boundingBoxOfPath, let b = s.frameOutline(n, 1.5)?.path.boundingBoxOfPath else { return false }
            return abs(a.height - b.height) > 0.5 || abs(a.minY - b.minY) > 0.5
        }
        XCTAssertTrue(changed, "the wink moves a lid")
    }

    func testHideThroughHolder() throws {
        let part = try figure("", figure: { $0.replacingOccurrences(of: "joint = [-40, -60]\n", with: "joint = [-40, -60]\nhide = \"= 1\"\n") })
        XCTAssertNotNil(part.leftOut["fig/hand-left"], "\(part.leftOut.keys.sorted())")
        XCTAssertNotNil(part.leftOut["fig/hand-left/fingers"], "\(part.leftOut.keys.sorted())")
        XCTAssertNil(part.named["fig/hand-left/palm"])
        XCTAssertNotNil(part.named["fig/hand-right/palm"])
        // A movie's thing in the hidden hand's grip goes with it.
        let ball = "[[shape]]\nid = \"ball\"\nkind = \"disc\"\nin = \"fig/hand-left/grip\"\nat = [0, 0]\nsize = 10\ncolor = \"red\"\n"
        let entry = try figure(ball, figure: { $0.replacingOccurrences(of: "id = \"hand-left\"\n", with: "id = \"hand-left\"\nhide = \"= 1\"\n") })
        XCTAssertNotNil(entry.leftOut["fig/hand-left"], "\(entry.leftOut.keys.sorted())")
        XCTAssertNotNil(entry.leftOut["fig/hand-left/fingers"], "\(entry.leftOut.keys.sorted())")
        XCTAssertNotNil(entry.leftOut["ball"], "\(entry.leftOut.keys.sorted())")
        XCTAssertNil(entry.named["fig/hand-left/palm"])
        XCTAssertNotNil(entry.named["fig/arm-left-limb"], "the arm stays")
    }

    func testReadUpward() throws {
        // A holder's formula reads its held member's things by `<id>/<name>`.
        let marker = "\n[[shape]]\nid = \"marker\"\nkind = \"disc\"\nat = [0, 0]\nsize = 4\ncolor = \"red\"\nframe = { at = '= at(\"hand-left/finger-2\")' }\n"
        let s = try figure("", figure: { $0 + marker })
        let m = try XCTUnwrap(s.framePose(s.actors[try shape(s, "fig/marker")], 0)?.0)
        let finger = try XCTUnwrap(s.framePose(s.actors[try shape(s, "fig/hand-left/finger-2")], 0)?.0)
        XCTAssertEqual(m.x, finger.x, accuracy: 0.5)
        XCTAssertEqual(m.y, finger.y, accuracy: 0.5)
        _ = try figure("", figure: { $0 + marker.replacingOccurrences(of: "hand-left/finger-2", with: "hand-left/fingers") })
        // A held member reads nothing of its holder's.
        let up = "\n[[shape]]\nid = \"marker\"\nkind = \"disc\"\nat = [0, 0]\nsize = 4\ncolor = \"red\"\nframe = { at = '= at(\"arm-left\")' }\n"
        let refused = figureRefusal("", hand: { $0.replacingOccurrences(of: "\n[form.small]", with: up + "\n[form.small]") })
        XCTAssertTrue(refused.contains("arm-left"), refused)
    }

    func testThreeDeep() throws {
        let s = try fixture("held-three.liven")
        let groups = s.groups.map(\.name)
        XCTAssertTrue(groups.contains("t/hand/ring"), "\(groups)")
        let ring = run(s, of: "t/hand/ring")
        XCTAssertEqual(ring.count, 1)
        let hand = run(s, of: "t/hand")
        XCTAssertEqual(hand.max()! - hand.min()! + 1, hand.count, "the hand's shapes stay together")
        XCTAssertTrue(hand.contains(ring[0]))
        XCTAssertEqual(ring[0], try shape(s, "t/hand/finger") + 1, "the ring is drawn where its entry stands, after the finger")
        XCTAssertEqual(ring[0] + 1, try shape(s, "t/hand/nail"))
    }

    // MARK: Sharing, memory and workers

    /// The fixture folder copied into the scratch folder, so a test may edit its members.
    func copyFixture() throws {
        for name in try FileManager.default.contentsOfDirectory(atPath: held.appendingPathComponent("props").path) {
            let from = held.appendingPathComponent("props/\(name)"), to = scratch.appendingPathComponent("props/\(name)")
            try FileManager.default.copyItem(at: from, to: to)
        }
        try FileManager.default.copyItem(at: held.appendingPathComponent("held.liven"), to: scratch.appendingPathComponent("held.liven"))
    }

    func testTwoHandsShareWork() throws {
        let memory = LoadMemory()
        _ = try loadDrawing(scene: held.appendingPathComponent("held.liven"), memory: memory)
        let entries = try XCTUnwrap(memory.memos).entries
        // Each of the hand's five shapes reads `$skin` alone, which both hands are given alike: one key each.
        let handShapes = entries.made.filter { $0.hasPrefix("held-hand@") }
        XCTAssertEqual(handShapes.count, 5, "\(entries.made)")
        XCTAssertEqual(Set(handShapes).count, 5, "\(entries.made)")
        // The fingers turn by `$side` and `$closed`, which differ between the hands: two keys.
        XCTAssertEqual(entries.parts.filter { $0.hasPrefix("held-hand@") && $0.hasSuffix("|part|fingers") }.count, 2, "\(entries.parts)")
    }

    func testMemoryKeepsHolderWork() throws {
        try copyFixture()
        let movie = scratch.appendingPathComponent("held.liven")
        let text = try String(contentsOf: movie, encoding: .utf8)
        let memory = LoadMemory()
        _ = try loadDrawing(text: text, at: movie, memory: memory)
        _ = try loadDrawing(text: text, at: movie, memory: memory)
        let all = memory.carried
        XCTAssertGreaterThan(all, 0)
        let hand = scratch.appendingPathComponent("props/held-hand.toml")
        let edited = try String(contentsOf: hand, encoding: .utf8).replacingOccurrences(of: "width = [9, 7]", with: "width = [11, 7]")
        try Data(edited.utf8).write(to: hand)
        let warm = try XCTUnwrap(try loadDrawing(text: text, at: movie, memory: memory) as? Scene)
        XCTAssertGreaterThan(memory.carried, 0, "the figure's own work is carried")
        XCTAssertLessThan(memory.carried, all, "the hand's is made again")
        let cold = try XCTUnwrap(try loadDrawing(text: text, at: movie) as? Scene)
        try assertSame(warm, cold, "held")
    }

    func testOneWorkerEqualsMany() throws {
        let one = try Cores.splitting(workers: 1) { try fixture("held.liven") }
        let many = try Cores.splitting(workers: 8, ignoringFloors: true) { try fixture("held.liven") }
        try assertSame(one, many, "held")
        func refusal() -> String {
            do { _ = try fixture("held-loop.liven") } catch { return "\(error)" }
            return "not refused"
        }
        let oneRefusal = Cores.splitting(workers: 1) { refusal() }
        let manyRefusal = Cores.splitting(workers: 8, ignoringFloors: true) { refusal() }
        XCTAssertEqual(oneRefusal, manyRefusal)
        XCTAssertTrue(oneRefusal.contains("a member cannot hold itself"), oneRefusal)
    }

    // MARK: The one-file twin

    func testHeldEqualsOneFile() throws {
        let heldScene = try fixture("held.liven"), flat = try fixture("held-flat.liven")
        for t in [0, 0.5, 1.25, 1.5, 2, 2.5] {
            let a = try LookBitmap(heldScene.image(at: t, panels: []))
            let b = try LookBitmap(flat.image(at: t, panels: []))
            let result = LookComparison.compare(b, a, tolerance: .standard)
            XCTAssertTrue(result.passes, "at \(t) s: \(result)")
        }
    }

    func testHeldMemberAlone() throws {
        for member in ["held-hand", "held-figure"] {
            let alone = try loadDrawing(castMember: held.appendingPathComponent("props/\(member).toml"))
            let image = try alone.image(at: 0, panels: [])
            XCTAssertGreaterThan(image.width, 0, member)
            XCTAssertGreaterThan(image.height, 0, member)
            XCTAssertFalse(alone.layout(at: 0).items.isEmpty, member)
        }
    }
}
