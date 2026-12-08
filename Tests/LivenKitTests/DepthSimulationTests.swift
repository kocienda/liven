import XCTest
@testable import LivenKit

/// Physics in depth: a simulated thing's third number, its depth and its speed in depth, carried by the state and
/// the store beside its place and velocity.
final class DepthSimulationTests: XCTestCase {
    /// States of two things over `steps` steps from step 0, thing 0 flat and thing 1 moving in depth at 90 px a
    /// second from a depth of 40, stepped by the rule a step moves depth by.
    func states(_ steps: Int, rate: Double) -> [SimulationState] {
        var s = SimulationState(things: 2)
        s.on = [true, true]
        s.depth[1] = 40; s.vdepth[1] = 90
        s.vx = [10, 20]
        var out = [s]
        for _ in 1..<steps {
            s = stepped(s, rate: rate)
            out.append(s)
        }
        return out
    }

    func stepped(_ p: SimulationState, rate: Double) -> SimulationState {
        var s = p
        for i in 0..<2 {
            s.x[i] = p.x[i] + p.vx[i] / rate
            if p.vdepth[i] != 0 { s.depth[i] = p.depth[i] + p.vdepth[i] / rate }
        }
        return s
    }

    func testTheStoreKeepsADeepThingsDepthDenseAndCheckpointed() throws {
        let rate = 120.0, steps = 200
        let all = states(steps, rate: rate)
        var dense = SimulationStore(rate: rate, first: 0, things: 2, steps: steps, deep: [false, true])
        XCTAssertNil(dense.every)
        let limit = SimulationStore.denseLimit
        SimulationStore.denseLimit = 50
        defer { SimulationStore.denseLimit = limit }
        var checked = SimulationStore(rate: rate, first: 0, things: 2, steps: steps, deep: [false, true])
        let every = try XCTUnwrap(checked.every)
        for (k, s) in all.enumerated() { dense.append(k, s); checked.append(k, s) }
        XCTAssertTrue(dense.depth[0].isEmpty, "a flat thing's depth is not kept")
        XCTAssertEqual(dense.depth[1].count, steps)
        XCTAssertTrue(checked.depth[1].isEmpty, "a checkpointed store keeps no step between its checkpoints")

        // A checkpointed store's segment re-stepped from the checkpoint before it, as the bake re-steps one.
        let segment: (Int) -> SimulationState = { k in
            let from = (k / every) * every
            var s = checked.checkpoints[k / every]
            for _ in from..<k { s = self.stepped(s, rate: rate) }
            return s
        }
        for k in stride(from: 0, to: steps, by: 7) {
            let t = (Double(k) + 0.25) / rate
            XCTAssertEqual(dense.depth(1, at: t), checked.depth(1, at: t, segment: segment), "at step \(k)")
            XCTAssertEqual(dense.depth(1, at: t, velocity: true), 90)
            XCTAssertEqual(checked.depth(1, at: t, velocity: true, segment: segment), 90)
            XCTAssertEqual(dense.depth(0, at: t), 0, "a flat thing stands at depth 0")
            XCTAssertEqual(dense.state(at: k, segment: segment).depth[1], all[k].depth[1], "the dense store rebuilds a step's depth")
            XCTAssertEqual(checked.state(at: k, segment: segment).depth[1], all[k].depth[1])
        }
        XCTAssertEqual(dense.depth(1, at: 0.5)!, 40 + 90 * 0.5, accuracy: 1e-9)
        XCTAssertNil(SimulationStore(rate: rate, first: 0, things: 2, steps: steps).depth(1, at: 0), "nothing before the handover")
    }

    /// The mesh fixture's lofted egg, a member in depth, as its file's text by name.
    var egg: [String: String] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/mesh/props/egg.toml")
        return ["egg": (try? String(contentsOf: file, encoding: .utf8)) ?? ""]
    }

    /// `text` written as a movie in a scratch folder of its own, beside `props/` holding `props`, and read.
    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-depth-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        for (name, body) in props { try Data(body.utf8).write(to: folder.appendingPathComponent("props/\(name).toml")) }
        let at = folder.appendingPathComponent("s.liven")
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

    let head = "size = [1000, 1000]\nfps = 30\nend = 3\n\n[camera]\n\n"

    /// A ball `ball` at [500, 500], set back from a depth of 100 to 400 over the first second, its physics `physics`.
    func ball(_ physics: String, _ more: String = "") -> String {
        "[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"red\"\nat = [500, 500]\nsize = 40\ndepth = 100\nmove = { at = 0, dur = 1, depth = 400, ease = \"linear\" }\nphysics = \(physics)\n\(more)"
    }

    func testADeepThingThrownInDepthHoldsItsSpeedAndItsPoseFollows() throws {
        let s = try scene(head + ball("{ from = 0.5, depth = true, gravity = [0, 0] }"))
        let store = try XCTUnwrap(s.store)
        XCTAssertEqual(store.deep, [true])
        // Handed over halfway through its move: at a depth of 250, set back at 300 px a second.
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 0.5)), 250, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(store.depth(0, at: 0.5, velocity: true)), 300, accuracy: 1e-6)
        for t in [1.0, 2.0, 3.0] {
            let d = 250 + 300 * (t - 0.5)
            XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: t)), d, accuracy: 1e-6, "at \(t)")
            let pose = try XCTUnwrap(try s.posed(s.actors[0], t, strict: true)).0
            XCTAssertEqual(pose.depth, d, accuracy: 1e-6, "the pose's depth is the simulation's at \(t)")
            XCTAssertEqual(pose.x, 500, accuracy: 1e-9)
            // `world` reads where it stands in depth: z toward the viewer, so the depth turned over.
            let x = try XCTUnwrap(s.named["ball"])
            guard case .point3(_, _, let z) = try s.jointValue(Bingo.Read(what: "world", name: "ball", copy: nil, offset: 0), x, parent: nil, at: t) else {
                return XCTFail("`world('ball')` is no point in depth")
            }
            XCTAssertEqual(z, -d, accuracy: 1e-6, "world('ball') at \(t)")
        }
        // Before its handover its acts hold it.
        XCTAssertNil(s.simulatedDepth(0, at: 0.25))
        XCTAssertEqual(try XCTUnwrap(try s.posed(s.actors[0], 0.25, strict: true)).0.depth, 175, accuracy: 1e-9)
    }

    func testDragSlowsADeepThingInDepthAndGravityPullsNothingThere() throws {
        let s = try scene(head + ball("{ from = 0.5, depth = true, drag = 1, gravity = [0, 300] }"))
        let a = try XCTUnwrap(s.simulatedDepth(0, at: 1)), b = try XCTUnwrap(s.simulatedDepth(0, at: 3))
        XCTAssertLessThan(b - a, 300 * 2 * 0.5, "drag slows it in depth")
        XCTAssertGreaterThan(b, a)
        let v = try XCTUnwrap(s.store?.depth(0, at: 3, velocity: true))
        XCTAssertEqual(v, 300 * pow(1 - 1.0 / 120, 300), accuracy: 1e-6, "slowed by its drag alone, step by step")
        let fall = try XCTUnwrap(s.simulatedPlace(0, at: 3)).y
        XCTAssertGreaterThan(fall, 500, "gravity still pulls it down the picture")
    }

    func testADeepThingHandedBackRestsAtItsDepth() throws {
        let s = try scene(head + ball("{ from = 0.5, until = 1.5, depth = true, gravity = [0, 0] }"))
        let laid = try XCTUnwrap(s.simulatedDepth(0, at: 1.5 - 1.0 / 120))
        XCTAssertNil(s.simulatedDepth(0, at: 2))
        for t in [1.5, 2.0, 3.0] {
            let pose = try XCTUnwrap(try s.posed(s.actors[0], t, strict: true)).0
            XCTAssertEqual(pose.depth, laid, accuracy: 1e-6, "handed back where it lay in depth at \(t), its move ended long before")
        }
        // A flat thing let go keeps the depth its acts give it.
        let flat = try scene(head + ball("{ from = 0.5, until = 1.5, gravity = [0, 0] }"))
        XCTAssertEqual(try XCTUnwrap(try flat.posed(flat.actors[0], 2, strict: true)).0.depth, 400, accuracy: 1e-9)
    }

    func testAFlatThingIsSimulatedInTheFlat() throws {
        let s = try scene(head + ball("{ from = 0.5, gravity = [0, 0] }"))
        XCTAssertEqual(s.store?.deep, [false])
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 2)), 0)
        XCTAssertEqual(try XCTUnwrap(try s.posed(s.actors[0], 2, strict: true)).0.depth, 400, accuracy: 1e-9, "its depth its acts'")
    }

    func testWhatADeepThingIsRefused() {
        XCTAssertTrue(refusal(head + ball("{ depth = true, body = { box = [10, 10] } }")).contains("beside `depth = true`: a thing simulated in depth is a sphere"))
        XCTAssertTrue(refusal(head + ball("{ depth = true, flock = true }")).contains("flock` beside `depth = true`: a flock moves in the picture's plane alone"))
        XCTAssertTrue(refusal(head + ball("{ depth = true }", "frame = { depth = \"= 100\" }")).contains("frame.depth` beside `physics.depth = true`"))
        let set = "[group.room]\nat = [500, 500]\ndepth = 200\n\n" + ball("{ depth = true }", "in = \"room\"")
        let said = refusal(head + set)
        XCTAssertTrue(said.contains("is inside `room`, which stands in the world"), said)
        // A group standing on the picture plane holds one.
        XCTAssertNoThrow(try scene(head + "[group.box]\nat = [500, 500]\n\n" + ball("{ depth = true }", "in = \"box\"")))
        // A pusher may stand in depth.
        XCTAssertNoThrow(try scene(head + ball("{ pushed = false, collide = true, depth = true }")))
    }

    func testAUseOfAMemberInDepthWritesItsRadius() throws {
        let figure = "[[shape]]\ncast-member = \"egg\"\nid = \"f\"\nat = [500, 600]\nsize = 240\n"
        let said = refusal(head + figure + "physics = { depth = true }\n", props: egg)
        XCTAssertTrue(said.contains("a use of a member in depth has no flat outline to find its body from"), said)
        XCTAssertNoThrow(try scene(head + figure + "physics = { depth = true, body = { radius = 60 } }\n", props: egg))
    }

    /// A bake of flat things moves nothing in depth, in a dense store and a checkpointed one alike.
    func testAFlatBakeStandsAtDepthZero() throws {
        let text = """
        size = [1000, 1000]
        fps = 30
        end = 2

        [[shape]]
        id = "ball"
        kind = "disc"
        at = [500, 100]
        size = [40, 40]
        physics = { from = 0.2, gravity = [30, 400] }
        """
        let at = FileManager.default.temporaryDirectory.appendingPathComponent("liven-depth-\(UUID().uuidString).liven")
        defer { try? FileManager.default.removeItem(at: at) }
        try Data(text.utf8).write(to: at)
        let dense = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        let limit = SimulationStore.denseLimit
        SimulationStore.denseLimit = 20
        defer { SimulationStore.denseLimit = limit }
        let checked = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        let a = try XCTUnwrap(dense.store), b = try XCTUnwrap(checked.store)
        XCTAssertNotNil(b.every)
        XCTAssertEqual(a.deep, [false])
        for k in a.first...a.frontier {
            XCTAssertEqual(checked.state(at: max(k, b.first), in: b).depth, [0])
            XCTAssertEqual(a.state(at: k, segment: { _ in fatalError() }).vdepth, [0])
        }
    }

    // MARK: Sphere against sphere

    /// A disc 40 across named `id` at [`x`, 500] and a depth of `depth`, moved linearly over the first second to `x2`
    /// and `depth2` where given, simulated from halfway through that move with no gravity, colliding by `collide`,
    /// with `physics` besides and the lines `more`.
    func sphere(_ id: String, x: Double = 500, depth: Double, x2: Double? = nil, depth2: Double? = nil, _ physics: String,
                collide: String = "{ bounce = 1, friction = 0 }", _ more: String = "") -> String {
        var text = "[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"red\"\nat = [\(x), 500]\nsize = 40\ndepth = \(depth)\n"
        if x2 != nil || depth2 != nil {
            text += "move = { at = 0, dur = 1" + (x2.map { ", to = [\($0), 500]" } ?? "") + (depth2.map { ", depth = \($0)" } ?? "") + ", ease = \"linear\" }\n"
        }
        return text + "physics = { from = 0.5, gravity = [0, 0], collide = \(collide)\(physics) }\n\(more)\n"
    }

    func testTwoDeepSpheresClosingInDepthBounceApartSharingMomentumByWeight() throws {
        // Handed over at depths 250 and 600, closing at 300 px a second each, the second three times the first's mass.
        let s = try scene(head + sphere("a", depth: 100, depth2: 400, ", depth = true") + sphere("b", depth: 750, depth2: 450, ", depth = true, mass = 3"))
        let store = try XCTUnwrap(s.store)
        let va = try XCTUnwrap(store.depth(0, at: 3, velocity: true)), vb = try XCTUnwrap(store.depth(1, at: 3, velocity: true))
        XCTAssertEqual(va, -600, accuracy: 1e-6, "a wholly elastic strike: (1 − 3)·300 + 2·3·(−300) over 4")
        XCTAssertEqual(vb, 0, accuracy: 1e-6)
        XCTAssertEqual(va + 3 * vb, 300 - 3 * 300, accuracy: 1e-6, "momentum kept")
        // Nothing moved across the picture, and the strike is recorded for `hit`.
        XCTAssertEqual(try XCTUnwrap(s.simulatedPlace(0, at: 3)).x, 500, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.simulatedPlace(1, at: 3)).y, 500, accuracy: 1e-9)
        let hit = try XCTUnwrap(store.last.hits[BodyPair(.shape(0), .shape(1))])
        // They meet once 310 px apart closes at 600 px a second: 0.5 + 310 / 600 s, within a step.
        XCTAssertEqual(Double(hit) / 120, 0.5 + 310.0 / 600, accuracy: 1.0 / 120)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(s.simulatedDepth(1, at: 3)) - (try XCTUnwrap(s.simulatedDepth(0, at: 3))), 40 - 1e-6)
    }

    func testTwoDeepSpheresOverlappingInThePictureButApartInDepthDoNotTouch() throws {
        let s = try scene(head + sphere("a", depth: 100, ", depth = true") + sphere("b", depth: 300, ", depth = true"))
        let store = try XCTUnwrap(s.store)
        XCTAssertTrue(store.last.hits.isEmpty)
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 3)), 100, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(1, at: 3)), 300, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.simulatedPlace(0, at: 3)).x, 500, accuracy: 1e-9)
    }

    func testADeepThingAndAFlatThingAtOnePlacePassThroughEachOther() throws {
        let s = try scene(head + sphere("deep", depth: 0, ", depth = true") + sphere("flat", depth: 0, ""))
        let store = try XCTUnwrap(s.store)
        XCTAssertTrue(store.last.hits.isEmpty)
        for i in 0..<2 {
            let p = try XCTUnwrap(s.simulatedPlace(i, at: 3))
            XCTAssertEqual(p.x, 500, accuracy: 1e-9); XCTAssertEqual(p.y, 500, accuracy: 1e-9)
        }
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 3)), 0, accuracy: 1e-9)
    }

    func testTwoMaterialsCombineInDepthAsAFlatPairsDo() throws {
        // Rubber of weight 1 meets metal of weight 4, each bounce theirs: 0.85 × 0.9 together.
        let rubber = "material = \"rubber\"", metal = "material = \"metal\""
        let deep = try scene(head + sphere("a", depth: 100, depth2: 400, ", depth = true", collide: "true", rubber)
            + sphere("b", depth: 750, depth2: 450, ", depth = true", collide: "true", metal))
        let flat = try scene(head + sphere("a", x: 100, depth: 0, x2: 400, "", collide: "true", rubber)
            + sphere("b", x: 750, depth: 0, x2: 450, "", collide: "true", metal))
        // The same strike along depth and along `x`: each speed after it the same.
        for i in 0..<2 {
            let d = try XCTUnwrap(deep.store?.depth(i, at: 3, velocity: true))
            let x = try XCTUnwrap(flat.simulatedVelocity(i, at: 3)).x
            XCTAssertEqual(d, x, accuracy: 1e-9, "thing \(i)")
        }
        let va = try XCTUnwrap(deep.store?.depth(0, at: 3, velocity: true)), vb = try XCTUnwrap(deep.store?.depth(1, at: 3, velocity: true))
        XCTAssertEqual(vb - va, 0.85 * 0.9 * 600, accuracy: 1e-6, "they part at the closing speed times the pair's bounce")
        XCTAssertEqual(va + 4 * vb, 300 - 4 * 300, accuracy: 1e-6, "momentum kept, metal four times rubber's mass")
    }

    func testADeepPusherMovedInDepthPushesABall() throws {
        let ball = sphere("ball", depth: 50, ", depth = true")
        let pusher = "[[shape]]\nkind = \"disc\"\nid = \"pusher\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 40\ndepth = 400\n"
            + "move = { at = 0, dur = 1, depth = 0, ease = \"linear\" }\nphysics = { pushed = false, collide = true, depth = true }\n"
        let s = try scene(head + ball + pusher)
        let v = try XCTUnwrap(s.store?.depth(0, at: 3, velocity: true))
        XCTAssertLessThanOrEqual(v, -400 + 1e-6, "struck toward the viewer at least as fast as the pusher came")
        XCTAssertLessThan(try XCTUnwrap(s.simulatedDepth(0, at: 3)), -400)
        XCTAssertEqual(try XCTUnwrap(s.simulatedPlace(0, at: 3)).x, 500, accuracy: 1e-9)
        // A flat pusher on the same course passes through it.
        let flat = try scene(head + ball + pusher.replacingOccurrences(of: ", depth = true }", with: " }"))
        XCTAssertEqual(try XCTUnwrap(flat.simulatedDepth(0, at: 3)), 50, accuracy: 1e-9)
    }

    // MARK: Planes

    /// A floor 800 wide running from a depth of 0 to 1000, its top at y = 800, and a back wall 800 square facing the
    /// viewer at a depth of 900, each named by `[physics] planes` as `planes` writes them, under `gravity`.
    func room(planes: String = "[\"floor\", \"back\"]", gravity: String = "[0, 980]") -> String {
        head.replacingOccurrences(of: "[camera]\n", with: "[camera]\n\n[physics]\ngravity = \(gravity)\nplanes = \(planes)\n")
            + "[group.ground]\nat = [500, 800]\nplane = \"up\"\ndepth = 500\n\n[group.wall]\nat = [500, 500]\nplane = \"front\"\ndepth = 900\n\n"
            + "[[shape]]\nin = \"ground\"\nkind = \"rect\"\nid = \"floor\"\ncolor = \"#888888\"\nat = [0, 0]\nsize = [800, 1000]\n\n"
            + "[[shape]]\nin = \"wall\"\nkind = \"rect\"\nid = \"back\"\ncolor = \"#666666\"\nat = [0, 0]\nsize = [800, 800]\n\n"
    }

    /// A disc `size` across at [`x`, `y`] and a depth of `depth`, moved linearly over the first second by `move` where
    /// given, simulated from `from` with `physics` besides, and the lines `more`.
    func dropped(y: Double, depth: Double = 500, size: Double = 40, move: String? = nil, from: Double = 0, _ physics: String = "", _ more: String = "") -> String {
        "[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"red\"\nat = [500, \(y)]\nsize = \(size)\ndepth = \(depth)\n"
            + (move.map { "move = { at = 0, dur = 1, \($0), ease = \"linear\" }\n" } ?? "")
            + "physics = { from = \(from), depth = true, collide = { bounce = 0.5, friction = 0.2 }\(physics) }\n\(more)\n"
    }

    /// The ball's center's y at `t`, down the picture: 780 resting on the floor.
    func y(_ s: Scene, _ t: Double) throws -> Double { try XCTUnwrap(s.simulatedPlace(0, at: t)).y }

    func testABallDroppedOnAFloorComesToRestOnIt() throws {
        let s = try scene(room() + dropped(y: 600))
        XCTAssertEqual(try y(s, 3), 780, accuracy: 0.5, "resting with its center a radius over the floor's top")
        XCTAssertEqual(try XCTUnwrap(s.simulatedVelocity(0, at: 3)).y, 0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 3)), 500, accuracy: 1e-9, "a straight drop moves nothing in depth")
    }

    func testABallThrownAtTheBackWallComesBack() throws {
        // Handed over at a depth of 250 going back at 300 px a second, with nothing pulling it down.
        let s = try scene(room(gravity: "[0, 0]") + dropped(y: 500, depth: 100, move: "depth = 400", from: 0.5, "", "").replacingOccurrences(of: "bounce = 0.5, friction = 0.2", with: "bounce = 1, friction = 0"))
        let v = try XCTUnwrap(s.store?.depth(0, at: 3, velocity: true))
        XCTAssertEqual(v, -300, accuracy: 1e-6, "turned back whole off the wall")
        // It met the wall's face, 900 less its radius, about 630 / 300 s after the handover, and is on its way back.
        let at = 0.5 + 630.0 / 300
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 3)), 880 - 300 * (3 - at), accuracy: 3)
    }

    func testABallRolledOffTheFloorsFrontEdgeFalls() throws {
        // Handed over standing on the floor at a depth of 250, moving toward the viewer at 300 px a second: the
        // floor's front edge is at a depth of 0, which its center passes a radius beyond at 1.4 s.
        let s = try scene(room() + dropped(y: 779.9, depth: 400, move: "depth = 100", from: 0.5, "", "").replacingOccurrences(of: "friction = 0.2", with: "friction = 0"))
        XCTAssertEqual(try y(s, 1.2), 780, accuracy: 0.5, "on the floor while over it")
        XCTAssertGreaterThan(try y(s, 3), 1500, "off the edge it falls")
        XCTAssertLessThan(try XCTUnwrap(s.simulatedDepth(0, at: 3)), -20)
    }

    func testASmallFastBallDoesNotPassThroughTheFloor() throws {
        // A ball 4 across falling at 6,000 px a second moves 50 px a step, far more than its size.
        let s = try scene(room(gravity: "[0, 0]") + dropped(y: 200, size: 4, move: "to = [500, 6200]", from: 0.05))
        for t in stride(from: 0.1, through: 3, by: 0.05) {
            XCTAssertLessThan(try y(s, t), 800, "above the floor at \(t)")
        }
        XCTAssertLessThan(try XCTUnwrap(s.simulatedVelocity(0, at: 1)).y, 0, "it came back up")
    }

    /// The highest the ball rises after it first lands, as its least y from `after` on.
    func rebound(_ s: Scene, after: Double) throws -> Double {
        try stride(from: after, through: 3, by: 1.0 / 120).map { try y(s, $0) }.min()!
    }

    func testTheSameBallRisesLessFromClothThanFromWood() throws {
        let ball = dropped(y: 400, "", "material = \"rubber\"").replacingOccurrences(of: "collide = { bounce = 0.5, friction = 0.2 }", with: "collide = true")
        let wood = try scene(room(planes: "[{ shape = \"floor\", material = \"wood\" }]") + ball)
        let cloth = try scene(room(planes: "[{ shape = \"floor\", material = \"cloth\" }]") + ball)
        // Falling 360 px under 980 it lands at about 0.86 s.
        let woodTop = try rebound(wood, after: 0.9), clothTop = try rebound(cloth, after: 0.9)
        XCTAssertLessThan(woodTop, 760, "off wood it rises well clear")
        XCTAssertGreaterThan(clothTop, woodTop, "off cloth it rises less")
        // The floor's own material, where the entry names none, is the shape's.
        let own = try scene(room(planes: "[\"floor\"]").replacingOccurrences(of: "id = \"floor\"\n", with: "id = \"floor\"\nmaterial = \"wood\"\n") + ball)
        XCTAssertEqual(try rebound(own, after: 0.9), woodTop, accuracy: 1e-9)
    }

    func testABounceWrittenOnAPlanesEntryWins() throws {
        let ball = dropped(y: 400, "", "material = \"rubber\"").replacingOccurrences(of: "collide = { bounce = 0.5, friction = 0.2 }", with: "collide = true")
        let dead = try scene(room(planes: "[{ shape = \"floor\", material = \"wood\", bounce = 0 }]") + ball)
        XCTAssertEqual(try rebound(dead, after: 0.9), 780, accuracy: 0.5, "it does not rise at all")
    }

    func testAFlatThingIgnoresPlanesAndADeepOneTheFramesEdges() throws {
        let flat = try scene(room() + dropped(y: 600).replacingOccurrences(of: "depth = true, ", with: ""))
        XCTAssertGreaterThan(try y(flat, 3), 2000, "a flat thing falls through the floor")
        let edges = room().replacingOccurrences(of: "gravity = [0, 980]\n", with: "gravity = [0, 980]\nwalls = true\n")
        let deep = try scene(edges.replacingOccurrences(of: "planes = [\"floor\", \"back\"]\n", with: "planes = []\n") + dropped(y: 600))
        XCTAssertGreaterThan(try y(deep, 3), 2000, "a deep thing falls past the frame's edge")
    }

    func testAPlaneNamingNoShapeIsRefused() {
        let said = refusal(room(planes: "[\"floor\", \"nope\"]") + dropped(y: 600))
        XCTAssertTrue(said.contains("`physics.planes[1]` names `nope`, which no shape's `id` is (there are: back, ball, floor)"), said)
        XCTAssertTrue(refusal(room(planes: "[{ shape = \"floor\", material = \"plush\" }]") + dropped(y: 600)).contains("no material `plush`"))
    }

    // MARK: - The readers

    /// A small disc `marker` whose `opacity` formula is `opacity`, which a test reads through.
    func marker(_ opacity: String = "= 1") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"blue\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"\(opacity)\" }\n"
    }

    /// The reader `r` as the marker's formula reads it at `t`.
    func read(_ s: Scene, _ r: Bingo.Read, at t: Double) throws -> Bingo.Value {
        let kept = try XCTUnwrap(s.actor(try XCTUnwrap(s.named["marker"])).frame["opacity"]?.last)
        return try s.read(r, for: kept, parent: nil, at: t)
    }

    func testWorldVelReadsADeepThingsSpeedInTheWorldAndVelStaysAPair() throws {
        let s = try scene(head + ball("{ from = 0.5, depth = true, gravity = [0, 300] }") + marker())
        guard case .point3(let x, let y, let z) = try read(s, Bingo.Read(what: "world_vel", name: "ball", copy: nil, offset: 0), at: 1.5) else {
            return XCTFail("`world_vel` is no point in depth")
        }
        // Falling down the picture at 300 px a second is down the world, and set back at 300 is away from the viewer.
        XCTAssertEqual(x, 0, accuracy: 1e-9)
        XCTAssertEqual(y, -300, accuracy: 1e-6)
        XCTAssertEqual(z, -300, accuracy: 1e-6)
        let v = try XCTUnwrap(s.simulatedVelocity(0, at: 1.5))
        XCTAssertEqual(try read(s, Bingo.Read(what: "vel", name: "ball", copy: nil, offset: 0), at: 1.5), .point(v.x, v.y), "`vel` is the pair it was")
        // Before the handover its acts move it, set back at 300 px a second.
        guard case .point3(_, _, let before) = try read(s, Bingo.Read(what: "world_vel", name: "ball", copy: nil, offset: 0), at: 0.25) else {
            return XCTFail("`world_vel` is no point in depth")
        }
        XCTAssertEqual(before, -300, accuracy: 1e-6)
    }

    func testWorldVelOfAFlatThingIsRefused() {
        let flat = ball("{ from = 0.5, gravity = [0, 300] }") + marker("= world_vel('ball')[0]")
        let said = refusal(head + flat)
        XCTAssertTrue(said.contains("`world_vel('ball')`: `ball` is not simulated in depth, so it has no speed in the world"), said)
    }

    /// Two discs simulated in depth with no collisions, both at [500, 500], at depths `a` and `b`.
    func twoStill(_ a: Double, _ b: Double, flat: Bool = false, collide: Bool = false) -> String {
        let c = collide ? ", collide = true" : ""
        return ["a", "b"].enumerated().map { n, id in
            "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"red\"\nat = [500, 500]\nsize = 40\ndepth = \(n == 0 ? a : b)\nphysics = { gravity = [0, 0]\(n == 1 && flat ? "" : ", depth = true")\(c) }\n"
        }.joined()
    }

    func testOverlapsBetweenTwoDeepThingsReadsTheirSpheres() throws {
        let pair = Bingo.Read(what: "overlaps", name: "a", copy: nil, offset: 0, second: "b")
        let near = try scene(head + twoStill(100, 130) + marker())
        XCTAssertEqual(try read(near, pair, at: 1), .number(1), "30 px apart in depth, two spheres of 20 overlap")
        let far = try scene(head + twoStill(100, 300) + marker())
        XCTAssertEqual(try read(far, pair, at: 1), .number(0), "one place in the picture, 200 px apart in depth")
    }

    func testAHitOrOverlapsAcrossADeepAndAFlatThingIsRefused() {
        for reader in ["hit", "overlaps"] {
            let said = refusal(head + twoStill(100, 100, flat: true, collide: true) + marker("= \(reader)('a', 'b')"))
            XCTAssertTrue(said.contains("`\(reader)('a', 'b')`: `a` is simulated in depth and `b` in the flat, and the two never touch"), said)
        }
    }

    func testADeepThingsStepFormulasReadAndGiveThreeNumbers() throws {
        let s = try scene(head + ball("{ from = 0.5, depth = true, gravity = [0, 0], state = { seen = [0, 0, 0] }, step = { place = \"= [pose[0], pose[1], 600]\", seen = \"= velocity\" } }"))
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: 2)), 600, accuracy: 1e-9, "the step formula sets its depth")
        let run = try XCTUnwrap(s.run(of: .named("ball"), key: "seen"))
        guard case .point3(_, _, let d)? = run.values[30] else { return XCTFail("a state value of three numbers") }
        XCTAssertEqual(d, 300, accuracy: 1e-6, "`velocity` reads its speed in depth third, as it was handed over")
        let two = refusal(head + ball("{ from = 0.5, depth = true, gravity = [0, 0], step = { velocity = \"= [0, 0]\" } }"))
        XCTAssertTrue(two.contains("three numbers, `[x, y, depth]`, for `step.velocity` of a thing simulated in depth, not a point"), two)
    }

    /// A ball resting at [500, 500] and a depth of 100 from the start, its physics `physics`.
    func still(_ physics: String) -> String {
        "[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"red\"\nat = [500, 500]\nsize = 40\ndepth = 100\nphysics = \(physics)\n"
    }

    func testASpringOnADeepThingPullsInDepthAtItsPeriod() throws {
        // Stiffness 40 on a mass of 1 rings with a period of 2π / √40 about the anchor's depth of 400.
        let s = try scene(head + still("{ depth = true, gravity = [0, 0], spring = { to = [500, 500, 400], stiffness = 40, damping = 0 } }"))
        let period = 2 * Double.pi / 40.0.squareRoot()
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: period / 2)), 700, accuracy: 3, "half a period on, as far past the anchor")
        XCTAssertEqual(try XCTUnwrap(s.simulatedDepth(0, at: period)), 100, accuracy: 3, "a whole period on, back where it began")
        XCTAssertEqual(try XCTUnwrap(s.simulatedPlace(0, at: period / 2)).x, 500, accuracy: 1e-9, "it moves in depth alone")
        // A spring to a thing pulls toward its depth too.
        let post = "\n[[shape]]\nkind = \"disc\"\nid = \"post\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 10\ndepth = 400\n"
        let damped = try scene(head + still("{ depth = true, gravity = [0, 0], spring = { to = \"post\", stiffness = 40, damping = 12 } }") + post)
        XCTAssertEqual(try XCTUnwrap(damped.simulatedDepth(0, at: 3)), 400, accuracy: 1, "settled at the post's depth")
    }

    func testWhatASpringInDepthIsRefused() {
        let flat = refusal(head + still("{ gravity = [0, 0], spring = { to = [500, 500, 400] } }"))
        XCTAssertTrue(flat.contains("to has three numbers, and the third is a depth: only a thing whose `physics` says `depth = true` is pulled in depth"), flat)
        let stiff = refusal(head + still("{ depth = true, gravity = [0, 0], spring = { to = [500, 500, 400], stiffness = 1000000 } }"))
        XCTAssertTrue(stiff.contains("its spring is too strong to be worked out stably at 120 steps a second"), stiff)
    }

    func testADeepThingsRunTraceAndCourseCarryItsDepth() throws {
        let s = try scene(head + ball("{ from = 0.5, depth = true, gravity = [0, 0] }"))
        let x = try XCTUnwrap(s.named["ball"])
        XCTAssertEqual(s.runKeys(x).keys, ["place", "depth", "velocity"])
        let run = try XCTUnwrap(s.run(of: .named("ball"), key: "depth"))
        XCTAssertEqual(run.values[30], .number(400), "a second in: 250 at its handover and 300 px a second since")
        XCTAssertEqual(try ValueText.trace(s, thing: "ball", every: 1), [
            "ball, simulated: place, depth, velocity every 1 s to 3 s",
            "0.00  place —  depth 100  velocity —",
            "1.00  place [500, 500]  depth 400  velocity [0, 0]",
            "2.00  place [500, 500]  depth 700  velocity [0, 0]",
            "3.00  place [500, 500]  depth 1000  velocity [0, 0]",
        ])
        // Off the picture's middle, its course closes on the middle as it is set back from the camera.
        let aside = try scene(head + ball("{ from = 0.5, depth = true, gravity = [0, 0] }").replacingOccurrences(of: "at = [500, 500]", with: "at = [200, 500]"))
        let course = try XCTUnwrap(aside.course(try XCTUnwrap(aside.named["ball"]), now: 0))
        let early = try XCTUnwrap(course.points[15]), late = try XCTUnwrap(course.points[90])
        XCTAssertLessThan(early.x, late.x, "farther back, nearer the middle")
        XCTAssertLessThan(late.x, 500)
        XCTAssertEqual(late.y, 500, accuracy: 1e-6)
    }

    // MARK: - Strikes

    func testADeepBallDroppedOnAPlaneRecordsOneImpactABounceAndSquashesAfterEach() throws {
        // A rubber ball dropped on a wood floor: it bounces, each bounce lower, and comes to rest.
        let ball = dropped(y: 400, "", "material = \"rubber\"").replacingOccurrences(of: "collide = { bounce = 0.5, friction = 0.2 }", with: "collide = true")
        let s = try scene(room(planes: "[{ shape = \"floor\", material = \"wood\" }]") + ball + marker())
        let store = try XCTUnwrap(s.store)
        let impacts = store.last.impacts[0]
        let start = try XCTUnwrap(store.start[0])
        // Every step its fall is turned back up the picture is a bounce.
        let bounces = (start + 1...store.frontier).filter { store.state(0, step: $0 - 1).vy > 0 && store.state(0, step: $0).vy < 0 }
        XCTAssertGreaterThan(bounces.count, 1)
        XCTAssertEqual(impacts.map(\.step), bounces, "one impact a bounce, at its step")
        for strike in impacts {
            // The speed it was turned by: the change in its speed down the picture, less what gravity added that step.
            let change = store.state(0, step: strike.step).vy - store.state(0, step: strike.step - 1).vy - 980 / store.rate
            XCTAssertEqual(strike.speed, abs(change), accuracy: 1e-6, "at step \(strike.step)")
        }
        // Once it rests, nothing more is recorded.
        XCTAssertEqual(try y(s, 3), 780, accuracy: 0.5)
        let last = try XCTUnwrap(impacts.last)
        XCTAssertLessThan(last.step, store.frontier - 12, "the last strike is well before the end")
        // From a little after it, the ball only rests on the floor: its speed stays under what gravity adds in two steps.
        for k in (last.step + 12)...store.frontier {
            XCTAssertLessThan(abs(store.state(0, step: k).vy), 2 * 980 / store.rate + 1e-6, "resting at step \(k)")
        }
        // `impact` reads the latest strike, and `squash` rises at it and returns.
        let first = try XCTUnwrap(impacts.first)
        let when = Double(first.step) / store.rate
        let read = { (what: String, t: Double) in try self.read(s, Bingo.Read(what: what, name: "ball", copy: nil, offset: 0), at: t) }
        guard case .list(let struck) = try read("impact", when) else { return XCTFail("impact is a list") }
        XCTAssertEqual(Array(struck.prefix(2)), [.number(when), .number(first.speed)])
        XCTAssertEqual(struck.count, 3, "and the line it was struck along")
        XCTAssertEqual(try read("squash", when / 2), .number(0), "nothing before it lands")
        guard case .number(let squashed) = try read("squash", when) else { return XCTFail("squash is a number") }
        XCTAssertEqual(squashed, min(0.06 * first.speed / Squash.referenceSpeed, Squash.cap), accuracy: 1e-9, "rubber's give at the speed it struck")
        XCTAssertGreaterThan(squashed, 0)
        XCTAssertEqual(try read("squash", Double(last.step) / store.rate + Squash.time + 0.01), .number(0), "and true once it has eased away after the last")
    }

    func testAStrikeBetweenTwoDeepSpheresIsRecordedOnBoth() throws {
        // The two of the elastic strike in depth: `a` turned from 300 to −600, `b` from −300 to 0.
        let s = try scene(head + sphere("a", depth: 100, depth2: 400, ", depth = true") + sphere("b", depth: 750, depth2: 450, ", depth = true, mass = 3"))
        let store = try XCTUnwrap(s.store)
        let a = store.last.impacts[0], b = store.last.impacts[1]
        XCTAssertEqual(a.count, 1); XCTAssertEqual(b.count, 1)
        XCTAssertEqual(a.first?.step, b.first?.step, "struck at one step")
        XCTAssertEqual(try XCTUnwrap(a.first).speed, 900, accuracy: 1e-6, "each by the speed it was turned by, shared by weight")
        XCTAssertEqual(try XCTUnwrap(b.first).speed, 300, accuracy: 1e-6)
    }

    func testADeepBallThrownAtTheBackWallRecordsItsStrikeInDepth() throws {
        // Turned back whole off the wall in depth alone: from 300 px a second away to 300 toward, a change of 600.
        let s = try scene(room(gravity: "[0, 0]") + dropped(y: 500, depth: 100, move: "depth = 400", from: 0.5, "", "").replacingOccurrences(of: "bounce = 0.5, friction = 0.2", with: "bounce = 1, friction = 0"))
        let impacts = try XCTUnwrap(s.store).last.impacts[0]
        XCTAssertEqual(impacts.count, 1)
        XCTAssertEqual(try XCTUnwrap(impacts.first).speed, 600, accuracy: 1e-6)
    }
}
