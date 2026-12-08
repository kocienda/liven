import XCTest
@testable import LivenKit

/// Physics: the scene's `[physics]` and a thing's `physics`, read and refused when the scene is read; the step
/// formulas kept for the simulation in each copy's scope; and the names a spring reads, carried through copies and
/// cast members.
final class PhysicsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-physics-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` written as `s.liven` in the scratch folder, beside `props/` holding `props`, and read.
    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, props: [String: String] = [:], line: UInt = #line) -> String {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 3\n\n[beats]\ndrop = 0.5\n"

    /// A disc at `[100, 200]`, 40 across, with `keys` beside.
    func disc(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [100, 200]\nsize = 40\n\(keys)\n"
    }

    // MARK: - The words

    func testTheWordsRead() throws {
        let s = try scene(head + """
        [physics]
        gravity = [0, 1800]
        rate = 240
        walls = ["bottom", "left"]

        [[shape]]
        kind = "rect"
        id = "anchor"
        color = "red"
        at = [500, 100]
        size = [20, 20]

        [[shape]]
        kind = "disc"
        id = "ball"
        color = "blue"
        at = [100, 200]
        size = 40
        physics = { from = "drop+0.25", mass = 2, gravity = [0, 260], drag = 0.3, spring = [{ to = "anchor", stiffness = 40, damping = 4, length = 80 }, { to = [10, 20] }], collide = { bounce = 0.7, friction = 0.1 }, body = { radius = 30 }, state = { heat = 0, aim = [1, 2] }, step = { heat = "= heat + dt" } }

        [[shape]]
        kind = "rect"
        id = "floor"
        color = "gray"
        at = [500, 900]
        size = [1000, 20]
        physics = { pushed = false, collide = true, body = { box = [1000, 30] } }

        [[shape]]
        kind = "disc"
        id = "plain"
        color = "blue"
        at = [300, 200]
        size = 10
        physics = { collide = true, flock = false }
        """)
        XCTAssertEqual(s.physics.gravity.x, 0)
        XCTAssertEqual(s.physics.gravity.y, 1800)
        XCTAssertEqual(s.physics.rate, 240)
        XCTAssertEqual(s.physics.walls, [.bottom, .left])

        let ball = try XCTUnwrap(s.actors[1].physics)
        XCTAssertTrue(ball.simulated)
        XCTAssertEqual(ball.from, 0.75, accuracy: 1e-12, "`from` is read as an act's time: a beat and an offset")
        XCTAssertEqual(ball.mass, 2)
        XCTAssertEqual(ball.gravity?.x, 0)
        XCTAssertEqual(ball.gravity?.y, 260)
        XCTAssertEqual(ball.drag, 0.3)
        XCTAssertEqual(ball.springs.count, 2)
        XCTAssertEqual(ball.springs[0].to, .name("anchor"))
        XCTAssertEqual(ball.springs[0].target, .shape(0), "a spring's name is resolved when the scene is read")
        XCTAssertEqual(ball.springs[0].stiffness, 40)
        XCTAssertEqual(ball.springs[0].damping, 4)
        XCTAssertEqual(ball.springs[0].length, 80)
        XCTAssertEqual(ball.springs[1].to, .point(10, 20))
        XCTAssertNil(ball.springs[1].target)
        XCTAssertEqual(ball.springs[1].stiffness, 50, "the defaults")
        XCTAssertEqual(ball.springs[1].damping, 5)
        XCTAssertEqual(ball.springs[1].length, 0)
        XCTAssertEqual(ball.collide, Physics.Collide(bounce: 0.7, friction: 0.1))
        XCTAssertEqual(ball.body, .radius(30))
        XCTAssertEqual(ball.state, ["heat": .number(0), "aim": .point(1, 2)])
        XCTAssertEqual(Array(ball.step.keys), ["heat"])

        let floor = try XCTUnwrap(s.actors[2].physics)
        XCTAssertFalse(floor.simulated, "`pushed = false` is moved by its acts")
        XCTAssertEqual(floor.collide, Physics.Collide(bounce: 0.5, friction: 0.2), "`collide = true` takes the defaults")
        XCTAssertEqual(floor.body, .box(1000, 30))

        let plain = try XCTUnwrap(s.actors[3].physics)
        XCTAssertEqual(plain.from, 0)
        XCTAssertEqual(plain.mass, 1)
        XCTAssertNil(plain.gravity, "a thing with no gravity of its own takes the scene's")
        XCTAssertEqual(plain.drag, 0)
        XCTAssertNil(plain.flock)
        XCTAssertNil(plain.body)

        XCTAssertNil(s.actors[0].physics)
        XCTAssertFalse(s.isStill, "a simulated thing moves")

        // With no `[physics]`, nothing falls and there are no walls.
        let bare = try scene("size = [100, 100]\nend = 1\n" + disc("physics = { drag = 1 }"))
        XCTAssertEqual(bare.physics, PhysicsSettings())
        XCTAssertEqual(bare.physics.gravity.y, 0)
        XCTAssertEqual(bare.physics.rate, 120)
        XCTAssertTrue(bare.physics.walls.isEmpty)
        XCTAssertEqual(try scene("size = [100, 100]\nend = 1\n[physics]\nwalls = true\n").physics.walls.count, 4)

        // A flock is the copies of one `each`.
        let flock = try scene(head + disc("each = 5\nphysics = { flock = { radius = 80, separation = 1.2, speed = 300 } }"))
        XCTAssertEqual(flock.actors.count, 5)
        XCTAssertEqual(flock.actors[3].physics?.flock, Physics.Flock(radius: 80, separation: 1.2, alignment: 1, cohesion: 1, speed: 300))
    }

    func testTheRefusals() {
        func refused(_ text: String, _ words: [String], line: UInt = #line) {
            let message = refusal(text, line: line)
            for w in words { XCTAssertTrue(message.contains(w), "\(message) lacks \(w)", line: line) }
        }
        // The scene's table.
        refused(head + "[physics]\nspeed = 3\n", ["`physics.speed` is not a key here"])
        refused(head + "[physics]\nrate = 5\n", ["`physics.rate`", "10 to 1,000"])
        refused(head + "[physics]\nrate = 60.5\n", ["`physics.rate`", "whole number"])
        refused(head + "[physics]\nwalls = [\"floor\"]\n", ["`physics.walls[0]`", "top, bottom, left, right"])
        refused(head + "[physics]\ngravity = 3\n", ["`physics.gravity`"])

        // A thing's table.
        refused(head + disc("physics = { mas = 2 }"), ["`shape[0].physics.mas` is not a key here"])
        refused(head + disc("physics = 3"), ["`shape[0].physics`", "a table"])
        refused(head + disc("physics = { mass = 0 }"), ["`shape[0].physics.mass` is more than 0"])
        refused(head + disc("physics = { drag = -1 }"), ["`shape[0].physics.drag`"])
        refused(head + disc("physics = { from = \"later\" }"), ["`shape[0].physics.from`", "`later`"])
        refused(head + disc("physics = { collide = { bounce = 2 } }"), ["`shape[0].physics.collide.bounce` is from 0 to 1"])
        refused(head + disc("physics = { collide = 3 }"), ["`shape[0].physics.collide`"])
        refused(head + disc("physics = { body = { radius = 0 } }"), ["`shape[0].physics.body.radius` is more than 0"])
        refused(head + disc("physics = { body = { radius = 3, box = [1, 2] } }"), ["`shape[0].physics.body.radius` beside `box`"])
        refused(head + disc("physics = { spring = { stiffness = 3 } }"), ["`shape[0].physics.spring.to` is missing"])
        refused(head + disc("physics = { spring = { to = [1, 2], stiffness = -3 } }"), ["`shape[0].physics.spring.stiffness` is 0 or more"])
        refused(head + disc("physics = { flock = { speed = 0 } }\neach = 3"), ["`shape[0].physics.flock.speed`"])

        // `pushed = false`: collide and body alone, and collide it must.
        refused(head + disc("physics = { pushed = false, collide = true, mass = 2 }"), ["`shape[0].physics.mass` beside `pushed = false`"])
        refused(head + disc("physics = { pushed = false }"), ["`shape[0].physics.pushed`", "give it `collide`"])
        refused(head + disc("physics = { pushed = false, collide = false }"), ["`shape[0].physics.pushed`", "give it `collide`"])

        // A flock is copies of one `each`.
        refused(head + disc("physics = { flock = true }"), ["`shape[0].physics.flock`", "written once"])
        refused(head + disc("each = 1\nphysics = { flock = true }"), ["`shape[0].physics.flock`", "made once"])

        // A simulated thing's place is the simulation's.
        refused(head + disc("physics = { drag = 1 }\nframe = { at = \"= pose\" }"), ["`shape[0].frame.at` beside `physics`"])
        refused(head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [1, 1]\nsize = 4\nphysics = { drag = 1 }\ntuck = { cell = [0, 0, 10, 10], at = 1 }\n", ["`shape[0].tuck` beside `physics`"])
        // …but one moved by its acts keeps its `frame.at`.
        XCTAssertNoThrow(try scene(head + disc("physics = { pushed = false, collide = true }\nframe = { at = \"= pose\" }")))

        // No simulated thing in a simulated group, at any depth.
        refused(head + """
        [group.outer]
        at = [0, 0]
        physics = { drag = 1 }

        [group.inner]
        at = [0, 0]
        in = "outer"

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [0, 0]
        size = 4
        in = "inner"
        physics = { drag = 2 }
        """, ["`shape[0].physics`", "`group.outer`", "simulated too"])
        // A thing that pushes is read by the simulation at each step, so it may not stand in a simulated group, whose
        // place the simulation is still working out; and a group that pushes, whose body is its shapes', may not hold
        // a simulated one.
        let pusher = refusal(head + "[group.g]\nat = [0, 0]\nphysics = { drag = 1 }\n\n" + disc("in = \"g\"\nphysics = { pushed = false, collide = true }"))
        XCTAssertTrue(pusher.contains("pushes the simulated things, whose pose is worked out from the simulation (`shape[0]` is in `g`)"), pusher)
        let holder = refusal(head + "[group.g]\nat = [0, 0]\nphysics = { pushed = false, collide = true }\n\n" + disc("in = \"g\"\nphysics = { drag = 1 }"))
        XCTAssertTrue(holder.contains("a group that pushes holds no simulated thing"), holder)

        // A spring names a thing, and not the one it pulls.
        refused(head + disc("id = \"ball\"\nphysics = { spring = { to = \"nowhere\" } }"), ["`shape[0].physics.spring.to` names `nowhere`", "(there are: ball)"])
        refused(head + disc("id = \"ball\"\nphysics = { spring = { to = \"ball\" } }"), ["`shape[0].physics.spring.to` names this thing itself"])

        // State names, step keys and step values.
        refused(head + disc("physics = { state = { dt = 0 } }"), ["`shape[0].physics.state.dt`", "already reads"])
        refused(head + disc("physics = { state = { place = 0 } }"), ["`shape[0].physics.state.place`"])
        refused(head + disc("physics = { state = { hit = 0 } }"), ["`shape[0].physics.state.hit`"])
        refused(head + disc("physics = { state = { pi = 0 } }"), ["`shape[0].physics.state.pi`"])
        refused(head + disc("physics = { state = { at = 0 } }"), ["`shape[0].physics.state.at`"])
        refused(head + disc("physics = { state = { heat = \"warm\" } }"), ["`shape[0].physics.state.heat`", "a number, a point or three numbers"])
        refused("bingo = \"let heat = 2\"\n" + head + disc("physics = { state = { heat = 0 } }"), ["`shape[0].physics.state.heat`", "the file's own `let`"])
        refused(head + disc("physics = { step = { spin = \"= 1\" } }"), ["`shape[0].physics.step.spin` is not a value the simulation carries", "place, velocity"])
        refused(head + disc("physics = { step = { velocity = [1, 2] } }"), ["`shape[0].physics.step.velocity`", "a formula"])
        // Through Bingo's pass (the file has a formula elsewhere) and without it, alike.
        refused(head + disc("physics = { step = { velocity = \"fast\" } }\nopacity = \"= 1\""), ["`shape[0].physics.step.velocity`", "a formula"])
        refused(head + disc("physics = { step = { velocity = \"fast\" } }"), ["`shape[0].physics.step.velocity`", "a formula"])
        refused(head + disc("physics = { step = 3 }\nopacity = \"= 1\""), ["`shape[0].physics.step`", "a table"])
    }

    func testStepFormulasAreKept() throws {
        let s = try scene(head + disc("each = 3\nphysics = { state = { heat = 0 }, step = { velocity = \"= pose * (1 - 0.2 * dt) + [i, 0]\", heat = \"= heat + dt\" } }"))
        XCTAssertEqual(s.actors.count, 3)
        for (k, a) in s.actors.enumerated() {
            let kept = try XCTUnwrap(a.physics?.step["velocity"])
            XCTAssertEqual(kept.path, "shape[0].physics.step.velocity")
            XCTAssertEqual(kept.text, "= pose * (1 - 0.2 * dt) + [i, 0]")
            XCTAssertEqual(kept.scope.each?.i, k, "each copy's formula is read in its own copy's scope")
            XCTAssertEqual(kept.scope.each?.n, 3)
            XCTAssertNil(kept.namespace)
            XCTAssertNotNil(a.physics?.step["heat"])
        }
        // A scene whose one formula is under `physics.step` enters Bingo's pass.
        let lone = try scene(head + disc("physics = { step = { velocity = \"= pose\" } }"))
        XCTAssertEqual(lone.actors[0].physics?.step["velocity"]?.text, "= pose")

        // In a cast member, a step formula reads the names of its own use.
        let castMember = """
        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        at = [0, 0]
        size = 6
        physics = { step = { velocity = "= pose * 0.9" } }
        """
        let p = try scene(head + "\n[[shape]]\ncast-member = \"pop\"\nid = \"fw\"\nat = [500, 500]\n", props: ["pop": castMember])
        let kept = try XCTUnwrap(p.actors[0].physics?.step["velocity"])
        XCTAssertEqual(kept.namespace, "fw")
        XCTAssertEqual(kept.path, "cast member pop: shape[0].physics.step.velocity", "a cast member's formula is placed in the cast member file")
    }

    func testSpringNamesFollowCopiesAndCastMembers() throws {
        // A spring naming a shape copied with its group names that copy's.
        let s = try scene(head + """
        [group.cell]
        at = [0, 0]
        each = 2

        [[shape]]
        kind = "rect"
        id = "anchor"
        color = "red"
        at = [0, 0]
        size = [10, 10]
        in = "cell"

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [0, 50]
        size = 10
        in = "cell"
        physics = { spring = { to = "anchor" } }
        """)
        let anchors = s.actors.indices.filter { s.actors[$0].physics == nil }
        let balls = s.actors.indices.filter { s.actors[$0].physics != nil }
        XCTAssertEqual(anchors.count, 2)
        XCTAssertEqual(balls.count, 2)
        let names = Dictionary(uniqueKeysWithValues: s.named.compactMap { k, v -> (Int, String)? in
            if case .shape(let n) = v { return (n, k) } else { return nil }
        })
        for b in balls {
            guard case .shape(let n)? = s.actors[b].physics?.springs[0].target else { return XCTFail("no target") }
            XCTAssertEqual(s.actors[n].parent, s.actors[b].parent, "each copy's spring pulls toward the anchor in its own copy")
            XCTAssertTrue(names[n]?.hasPrefix("anchor-") == true, "\(names[n] ?? "nil")")
        }

        // In a cast member, a spring naming the cast member's own id names it as `<use>/<id>`; a list of springs too.
        let castMember = """
        [[shape]]
        kind = "rect"
        id = "core"
        color = "red"
        at = [0, 0]
        size = [10, 10]

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [0, 50]
        size = 10
        physics = { spring = [{ to = "core" }, { to = "wall" }] }
        """
        let p = try scene(head + "\n[[shape]]\nkind = \"rect\"\nid = \"wall\"\ncolor = \"gray\"\nat = [900, 500]\nsize = [10, 10]\n\n[[shape]]\ncast-member = \"bob\"\nid = \"one\"\nat = [500, 500]\n\n[[shape]]\ncast-member = \"bob\"\nid = \"two\"\nat = [200, 500]\n", props: ["bob": castMember])
        let bobs = p.actors.indices.filter { p.actors[$0].physics != nil }
        XCTAssertEqual(bobs.count, 2)
        for (b, use) in zip(bobs, ["one", "two"]) {
            let springs = try XCTUnwrap(p.actors[b].physics?.springs)
            XCTAssertEqual(springs[0].to, .name("\(use)/core"))
            XCTAssertEqual(springs[0].target, p.named["\(use)/core"])
            XCTAssertEqual(springs[1].to, .name("wall"), "a name not the cast member's own is the scene's")
            XCTAssertEqual(springs[1].target, p.named["wall"])
        }
    }

    // MARK: - The bake

    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The scene's `n`th shape's place in the frame at `t`.
    func place(_ s: Scene, _ n: Int, _ t: Double, line: UInt = #line) throws -> (x: Double, y: Double) {
        let p = try XCTUnwrap(s.framePose(s.actors[n], t)?.0, "shape \(n) at \(t)", line: line)
        return (p.x, p.y)
    }

    /// A disc that a linear move carries 1000 px/s to the right from `[0, 500]` for one second.
    func mover(_ physics: String, head: String = "size = [4000, 1000]\nfps = 30\nend = 3\n") -> String {
        head + """

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [0, 500]
        size = 20
        move = { at = 0, dur = 1, to = [1000, 500], ease = "linear" }
        \(physics)
        """
    }

    func load(_ text: String, bake: BakeExtent = .whole) throws -> Scene {
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at, bake: bake) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func testAThingKeepsItsHandoverVelocity() throws {
        let s = try load(mover("physics = { from = 0.5 }"))
        for t in [0.75, 2.0] {
            let p = try place(s, 0, t)
            XCTAssertEqual(p.x, 1000 * t, accuracy: 1e-6, "the move's velocity, carried on past the move's end, at \(t)")
            XCTAssertEqual(p.y, 500, accuracy: 1e-9)
        }
        let v = try XCTUnwrap(s.store?.velocity(0, at: 2))
        XCTAssertEqual(v.x, 1000, accuracy: 1e-6)
        XCTAssertEqual(v.y, 0, accuracy: 1e-9)
    }

    func testBeforeFromTheActsHoldIt() throws {
        let simulated = try load(mover("physics = { from = 0.5 }"))
        let plain = try load(mover(""))
        for t in [0.0, 0.1, 0.25, 0.49] {
            let a = try place(simulated, 0, t), b = try place(plain, 0, t)
            XCTAssertEqual(a.x, b.x, "the same Doubles at \(t)")
            XCTAssertEqual(a.y, b.y)
        }
        XCTAssertNotEqual(try place(simulated, 0, 2).x, try place(plain, 0, 2).x, "after it, the simulation has it")
    }

    func testAPlaceBetweenStepsIsInterpolated() throws {
        let s = try load(mover("physics = { from = 0.5, gravity = [0, 400] }"))
        let store = try XCTUnwrap(s.store)
        let k = 150
        let a = store.state(0, step: k), b = store.state(0, step: k + 1)
        let p = try place(s, 0, (Double(k) + 0.25) / 120)
        XCTAssertEqual(p.x, a.x + 0.25 * (b.x - a.x), accuracy: 1e-9)
        XCTAssertEqual(p.y, a.y + 0.25 * (b.y - a.y), accuracy: 1e-9)
        XCTAssertNotEqual(a.y, b.y, "gravity bends it, so the line between steps is not the path")
        let on = try place(s, 0, Double(k) / 120)
        XCTAssertEqual(on.x, a.x)
        XCTAssertEqual(on.y, a.y)
    }

    func testTheBakeIsTheSameAtEveryFrameRate() throws {
        let rates = ["24", "30", "60", "29.97002997002997"]
        let scenes = try rates.map { fps in
            try load(mover("physics = { from = 0.37, gravity = [0, 400] }", head: "size = [4000, 1000]\nfps = \(fps)\nend = 3\n"))
        }
        let stores = try scenes.map { try XCTUnwrap($0.store) }
        for s in stores.dropFirst() { XCTAssertEqual(s, stores[0], "the store is the same at every frame rate") }
        let twentyFour = scenes[0], sixty = scenes[2]
        for j in 0...24 {
            let t = Double(j) / 12
            let a = try place(twentyFour, 0, t), b = try place(sixty, 0, t)
            XCTAssertEqual(a.x, b.x, "at \(t)")
            XCTAssertEqual(a.y, b.y, "at \(t)")
        }
    }

    func testBakingTwiceGivesTheSameStore() throws {
        let text = mover("physics = { from = 0.2, gravity = [30, 400] }")
        let a = try load(text), b = try load(text)
        XCTAssertEqual(a.store, b.store)
        let before = a.store
        try a.bake(through: nil, progress: nil)
        XCTAssertEqual(a.store, before, "a second bake of a scene already baked changes nothing")
    }

    func testAThingInAGroupIsSimulatedInTheFrame() throws {
        let s = try load("""
        size = [4000, 1000]
        fps = 30
        end = 3

        [group.box]
        at = [300, 200]
        scale = 2

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [0, 0]
        size = 20
        in = "box"
        move = { at = 0, dur = 1, to = [100, 0], ease = "linear" }
        physics = { from = 0.5 }
        """)
        // At the handover it is at 50 in the group, 400 in the frame, moving 200 px/s in the frame.
        let p = try place(s, 0, 2)
        XCTAssertEqual(p.x, 400 + 200 * 1.5, accuracy: 1e-6, "the group's scale is in the velocity once, not twice")
        XCTAssertEqual(p.y, 200, accuracy: 1e-9)
        let local = try XCTUnwrap(s.pose(s.actors[0], 2)?.0)
        XCTAssertEqual(local.x, 200, accuracy: 1e-6, "in the group's space, the frame place taken back through the group")
        XCTAssertEqual(local.y, 0, accuracy: 1e-9)
    }

    func testASceneWithNoPhysicsBakesNothing() throws {
        // The fireworks as they were before their sparks were simulated, held unedited beside the tests.
        for name in ["Examples/hello.toml", "Examples/beads.liven", "Tests/LivenKitTests/Fixtures/fireworks-frame/fireworks.liven"] {
            let d = try loadDrawing(scene: package.appendingPathComponent(name))
            XCTAssertFalse(d.needsBake, name)
            XCTAssertEqual(d.bakeSize, 0, name)
            XCTAssertNil((d as? Scene)?.simulation, name)
        }
        let fireworks = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/fireworks.liven")) as? Scene)
        XCTAssertNotNil(fireworks.simulation, "the example's sparks are simulated")
        XCTAssertFalse(fireworks.needsBake, "and baked whole when it is read")
    }

    func testTheExamplesBake() throws {
        func example(_ name: String) throws -> Scene {
            let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)")) as? Scene, name)
            XCTAssertNotNil(s.simulation, name)
            XCTAssertFalse(s.needsBake, "\(name) is baked whole when it is read")
            return s
        }
        _ = try example("fireworks.liven")
        _ = try example("flock.liven")
        _ = try example("behaviors-physics.liven")

        // The balls, shapes 2 to 9, never leave the frame at any step.
        let bounce = try example("bounce.liven")
        for k in 0...(6 * 120) {
            let t = Double(k) / 120
            for n in 2...9 {
                let p = try place(bounce, n, t)
                XCTAssertTrue((0...1080).contains(p.x) && (0...1080).contains(p.y), "ball \(n - 2) at \(p) at \(t) s")
            }
        }

        // The weight settles under its anchor, the spring's length and its stretch below it: 240 + 800 × 1 / 30.
        let spring = try example("spring.liven")
        let anchor = try place(spring, 0, 8), weight = try place(spring, 1, 8)
        XCTAssertEqual(weight.x, anchor.x, accuracy: 2)
        XCTAssertEqual(weight.y, anchor.y + 240 + 800.0 / 30, accuracy: 2)

        // The ball rests on the floor, its top edge at 880 less its radius, is let go at 2.5 s and carried off by
        // its exit from where it lay.
        let handback = try example("handback.liven")
        let lay = try place(handback, 1, 2.5)
        XCTAssertEqual(lay.y, 820, accuracy: 0.5)
        XCTAssertEqual(try place(handback, 1, 2.9).x, lay.x, accuracy: 1e-9, "at rest until its exit")
        let off = try place(handback, 1, 3.6)
        XCTAssertGreaterThan(off.x, lay.x + 50, "its exit carries it")
        XCTAssertEqual(off.y, lay.y, accuracy: 1e-9)
        XCTAssertEqual(handback.store?.frontier, 300, "baked only to its `until`")
    }

    func testLaterBakesNothingUntilAsked() throws {
        let text = mover("physics = { from = 0.5 }")
        let s = try load(text, bake: .later)
        XCTAssertTrue(s.needsBake)
        XCTAssertNil(s.store)
        XCTAssertEqual(s.bakeSize, 1 * (360 - 60 + 1), "one thing, steps 60 to 360")
        XCTAssertEqual(try place(s, 0, 2).x, 1000, accuracy: 1e-9, "unbaked, its acts hold it: the move ended at 1000")
        try s.bake(through: nil, progress: nil)
        XCTAssertFalse(s.needsBake)
        XCTAssertEqual(try place(s, 0, 2).x, 2000, accuracy: 1e-6)
        let store = s.store
        try s.bake(through: nil, progress: nil)
        XCTAssertEqual(s.store, store)
        XCTAssertEqual(s.store, try load(text).store, "a later bake is the bake")

        // A bake stopped by its progress publishes nothing.
        let long = try load(mover("physics = { from = 0.5 }"), bake: .later)
        XCTAssertThrowsError(try long.bake(through: nil, progress: { _ in false })) { XCTAssertTrue($0 is BakeCanceled) }
        XCTAssertNil(long.store)
        XCTAssertTrue(long.needsBake)
    }

    func testCheckpointsGiveTheDensePlaces() throws {
        let text = mover("physics = { from = 0.37, gravity = [30, 400] }", head: "size = [4000, 1000]\nfps = 30\nend = 3\n")
        let dense = try load(text)
        XCTAssertNil(try XCTUnwrap(dense.store).every)
        let limit = SimulationStore.denseLimit
        SimulationStore.denseLimit = 100
        defer { SimulationStore.denseLimit = limit }
        let checked = try load(text)
        let store = try XCTUnwrap(checked.store)
        XCTAssertEqual(store.every, 4, "1 thing × 316 steps over a limit of 100 keeps every 4th step")
        XCTAssertTrue(store.x[0].isEmpty, "a checkpointed store keeps no step between its checkpoints")
        for j in 0...90 {
            let t = Double(j) / 30
            let a = try place(dense, 0, t), b = try place(checked, 0, t)
            XCTAssertEqual(a.x, b.x, "at \(t)")
            XCTAssertEqual(a.y, b.y, "at \(t)")
            let v = checked.simulatedVelocity(0, at: t), w = dense.simulatedVelocity(0, at: t)
            XCTAssertEqual(v?.x, w?.x, "at \(t)")
            XCTAssertEqual(v?.y, w?.y, "at \(t)")
        }
        XCTAssertLessThanOrEqual(checked.segments.count, 4, "four segments are kept, the least recently read dropped")
    }

    func testAPartialBakeStopsWhereAsked() throws {
        let text = mover("physics = { from = 0.5, gravity = [0, 400] }", head: "size = [4000, 1000]\nfps = 30\nend = 10\n")
        let part = try load(text, bake: .through(6)), whole = try load(text)
        let store = try XCTUnwrap(part.store)
        XCTAssertEqual(store.frontier, 720, "ceil(6 · 120)")
        XCTAssertTrue(part.needsBake)
        for t in [0.5, 1.0, 3.33, 6.0] {
            let a = try place(part, 0, t), b = try place(whole, 0, t)
            XCTAssertEqual(a.x, b.x, "at \(t)")
            XCTAssertEqual(a.y, b.y, "at \(t)")
        }
        try part.bake(through: nil, progress: nil)
        XCTAssertEqual(part.store, whole.store, "the rest of a partial bake is the whole bake")
    }

    func testAPartialBakeSweepsOnlyItsFrames() throws {
        let text = mover("physics = { from = 0.5 }", head: "size = [4000, 1000]\nfps = 30\nend = 10\n")
            + "\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { at = \"= pose + [sqrt(8 - t), 0]\" }\n"
        XCTAssertNoThrow(try load(text, bake: .through(6)), "a formula failing after 8 s is not reached by a bake to 6 s")
        XCTAssertThrowsError(try load(text)) { e in
            XCTAssertTrue("\(e)".contains("at t = 8.03 s (frame 241)"), "\(e)")
        }
    }

    /// A ball falling onto a floor, landing near 1.48 s, and a lamp whose opacity `formula` gives.
    func lamp(_ formula: String) -> String {
        "size = [1000, 1000]\nfps = 30\nend = 3\n\n[physics]\ngravity = [0, 600]\n"
            + "\n[[shape]]\nkind = \"rect\"\nid = \"floor\"\ncolor = \"white\"\nat = [500, 900]\nsize = [1000, 40]\nphysics = { pushed = false, collide = {} }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 200]\nsize = 40\nphysics = { from = 0, collide = { bounce = 0.5 } }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"lamp\"\ncolor = \"red\"\nat = [100, 100]\nsize = 20\nframe = { opacity = \"\(formula)\" }\n"
    }

    /// A still at 1 s, which asks for the bake through its moment, gives the lamp the value the movie's frame 30
    /// gives it, for a formula that reads `hit` and for one that reads a later moment with `at_time` or a negative
    /// `ago`: such a scene bakes to its end.
    func testAStillThatReadsLaterBakesTheWholeScene() throws {
        for formula in ["= clamp(hit('ball', 'floor') - t, 0, 1)",
                        "= clamp(y(at_time(2, at('ball'))) / 1000, 0, 1)",
                        "= clamp(y(ago(-1, at('ball'))) / 1000, 0, 1)"] {
            let text = lamp(formula)
            let still = try load(text, bake: .through(1)), movie = try load(text)
            XCTAssertTrue(still.readsLater, formula)
            XCTAssertEqual(still.store?.frontier, movie.store?.frontier, "the still's bake reaches the end: \(formula)")
            let a = try XCTUnwrap(still.run(of: .named("lamp"), key: "opacity")), b = try XCTUnwrap(movie.run(of: .named("lamp"), key: "opacity"))
            XCTAssertEqual(a.values[30], b.values[30], "frame 30: \(formula)")
            XCTAssertEqual(a, b, formula)
        }
        // The command's way: a scene read with no bake, then baked through the still's moment.
        let later = try load(lamp("= clamp(hit('ball', 'floor') - t, 0, 1)"), bake: .later)
        try later.bake(through: 1, progress: nil)
        XCTAssertFalse(later.needsBake, "baked to the end")
    }

    /// A scene whose formulas read neither `hit` nor a later moment keeps the short bake.
    func testAStillThatReadsNeitherBakesOnlyThroughItsMoment() throws {
        for formula in ["= clamp(1 - t, 0, 1)", "= clamp(y(ago(0.5, at('ball'))) / 1000, 0, 1)", "= clamp(y(at('ball')) / 1000, 0, 1)"] {
            let still = try load(lamp(formula), bake: .through(1))
            XCTAssertFalse(still.readsLater, formula)
            XCTAssertEqual(still.store?.frontier, 120, "ceil(1 · 120): \(formula)")
            XCTAssertTrue(still.needsBake, formula)
        }
    }

    // MARK: - Forces

    func testGravityAndDrag() throws {
        let tall = "size = [1000, 40000]\nfps = 30\nend = 5\n"
        let free = try scene(tall + disc("physics = { from = 0, gravity = [0, 400], drag = 0 }"))
        for seconds in [0.5, 1.0, 2.0, 4.0] {
            let fall = try place(free, 0, seconds).y - 200
            XCTAssertEqual(fall, 200 * seconds * seconds, accuracy: 200 * seconds / 120 + 1e-6, "after \(seconds) s")
        }
        let dragged = try scene(tall + disc("physics = { from = 0, gravity = [0, 400], drag = 2 }"))
        let v = try XCTUnwrap(dragged.simulatedVelocity(0, at: 4))
        XCTAssertEqual(v.y, 200, accuracy: 2, "drag 2 against gravity 400 holds it near 200 px/s")
        XCTAssertEqual(v.x, 0)
    }

    func testASpringSettles() throws {
        let s = try scene("size = [1000, 1000]\nfps = 30\nend = 4\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [300, 500]\nsize = 40\nphysics = { from = 0, spring = { to = [500, 500], stiffness = 50, damping = 10 } }\n")
        let end = try place(s, 0, 3)
        XCTAssertEqual(end.x, 500, accuracy: 1)
        XCTAssertEqual(end.y, 500, accuracy: 1e-9)
        // x'' = -50 (x - 500) - 10 x', from 200 short: underdamped, ζ = 10 / (2√50), first overshoot 200 e^(-πζ/√(1-ζ²)).
        let zeta = 10 / (2 * 50.0.squareRoot())
        let peak = 200 * exp(-Double.pi * zeta / (1 - zeta * zeta).squareRoot())
        var most = 0.0
        for j in 0...360 { most = max(most, try place(s, 0, Double(j) / 120).x - 500) }
        XCTAssertGreaterThan(most, 0, "underdamped, it overshoots")
        XCTAssertLessThanOrEqual(most, peak + 1)
    }

    func testASpringToAThing() throws {
        let s = try scene("size = [2000, 1000]\nfps = 30\nend = 6\n"
            + "\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nid = \"post\"\nat = [400, 500]\nsize = 20\nmove = { at = 0, dur = 1, to = [900, 500] }\n"
            + "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [400, 800]\nsize = 20\nphysics = { from = 0, spring = { to = \"post\", length = 100, stiffness = 40, damping = 12 } }\n")
        let post = try place(s, 0, 5), bob = try place(s, 1, 5)
        XCTAssertEqual(post.x, 900, accuracy: 1e-9)
        XCTAssertEqual(hypot(bob.x - post.x, bob.y - post.y), 100, accuracy: 1, "settled at the spring's length while the post rests")
        XCTAssertNoThrow(try scene(head + disc("physics = { from = 0, spring = { to = \"mark\" } }") + disc("id = \"mark\"\nframe = { opacity = \"= 0.5\" }")),
                         "a spring may pull toward a thing whose `frame` formula reads nothing simulated")
        let framed = refusal(head + disc("id = \"bob\"\nphysics = { from = 0, spring = { to = \"mark\" } }") + disc("id = \"mark\"\nframe = { at = \"= at('bob') + [0, -40]\" }"))
        XCTAssertTrue(framed.contains("`bob` is simulated and pulled toward `mark`, whose pose is worked out from the simulation (`mark` reads `bob`)"), framed)
    }

    // MARK: - The open layer

    func testAFallWrittenAsAStepRule() throws {
        let s = try scene("size = [1000, 4000]\nfps = 30\nend = 4\n" + disc("physics = { from = 1, step = { velocity = \"= velocity + [0, 260] * dt\" } }"))
        for seconds in [0.5, 1.0, 2.0, 3.0] {
            let p = try place(s, 0, 1 + seconds)
            XCTAssertEqual(p.x, 100, accuracy: 1e-9)
            XCTAssertEqual(p.y - 200, 130 * seconds * seconds, accuracy: 130 * seconds / 120 + 1e-6, "\(seconds) s after 1")
        }
    }

    func testOwnStateIsKept() throws {
        let s = try scene(head + disc("physics = { from = 0, state = { heat = 0 }, step = { heat = \"= heat + dt\", place = \"= pose + [heat, 0] * dt\" } }"))
        // Each step moves it by the heat of the step before, so its move from one step to the next is that heat.
        let dt = 1.0 / 120
        let heat = (try place(s, 0, 1 + dt).x - place(s, 0, 1).x) / dt
        XCTAssertEqual(heat, 1, accuracy: 1e-9)
        guard case .number(let end)? = try XCTUnwrap(s.store).last.values[0]["heat"] else { return XCTFail("no heat kept") }
        XCTAssertEqual(end, 3, accuracy: 1e-9, "kept to the end: 360 steps of dt")
    }

    func testStepsReadThePreviousStep() throws {
        for order in [0, 1] {
            let dots = "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 40\nid = \"dot\"\neach = 2\nat = \"= [100 + 500 * i, 200]\"\nphysics = { from = 0, step = { place = \"= at('dot', 1 - i)\" } }\n"
            let other = disc("id = \"other\"")
            let s = try scene(head + (order == 0 ? dots + other : other + dots))
            let first = try XCTUnwrap(s.named["dot-1"]), second = try XCTUnwrap(s.named["dot-2"])
            guard case .shape(let a) = first, case .shape(let b) = second else { return XCTFail() }
            for k in 1...6 {
                let t = Double(k) / 120
                let swapped = k % 2 == 1
                XCTAssertEqual(try place(s, a, t).x, swapped ? 600 : 100, accuracy: 1e-9, "dot-1 at step \(k), file order \(order)")
                XCTAssertEqual(try place(s, b, t).x, swapped ? 100 : 600, accuracy: 1e-9, "dot-2 at step \(k), file order \(order)")
            }
        }
    }

    func testAFailingStepNamesItsStep() {
        let failed = refusal(head + disc("physics = { from = 0, step = { velocity = \"= velocity / (t - 2)\" } }"))
        XCTAssertTrue(failed.hasPrefix("`shape[0].physics.step.velocity` is `= velocity / (t - 2)`: "), failed)
        XCTAssertTrue(failed.hasSuffix("at t = 2.00 s (step 240)"), failed)
        let kind = refusal(head + disc("physics = { from = 0, step = { place = \"= 3\" } }"))
        XCTAssertTrue(kind.contains("a point for `step.place`, not a number (3)"), kind)
        XCTAssertTrue(kind.hasSuffix("at t = 0.01 s (step 1)"), kind)
        let state = refusal(head + disc("physics = { from = 0, state = { heat = 0 }, step = { heat = \"= [heat, 0]\" } }"))
        XCTAssertTrue(state.contains("a number for `step.heat`, as its starting value is, not a point"), state)
    }

    func testStateNamesAreRefused() {
        let place = refusal(head + disc("physics = { from = 0, state = { place = 0 } }"))
        XCTAssertTrue(place.contains("`place` is a name a step formula already reads"), place)
        let dt = refusal(head + disc("physics = { from = 0, state = { dt = 0 } }"))
        XCTAssertTrue(dt.contains("`dt` is a name a step formula already reads"), dt)
        let own = refusal("bingo = \"\"\"\nlet heat = 2\n\"\"\"\n" + head + disc("physics = { from = 0, state = { heat = 0 } }"))
        XCTAssertTrue(own.contains("`heat` is the file's own `let`"), own)
        let key = refusal(head + disc("physics = { from = 0, step = { heat = \"= 1\" } }"))
        XCTAssertTrue(key.contains("is not a value the simulation carries"), key)
    }

    func testAStepReadIsCheckedWhenTheSceneIsRead() {
        let unknown = refusal(head + disc("physics = { from = 0, step = { place = \"= at('nope')\" } }"))
        XCTAssertTrue(unknown.contains("`shape[0].physics.step.place`: `at('nope')`: `nope` is no thing's `id`"), unknown)
        let group = refusal(head + "\n[group.box]\nat = [0, 0]\nphysics = { from = 0 }\n" + disc("id = \"ball\"\nphysics = { from = 0, step = { place = \"= at('inner')\" } }") + disc("id = \"inner\"\nin = \"box\""))
        XCTAssertTrue(group.contains("`ball` is simulated and reads `inner`, whose pose is worked out from the simulation (`inner` is in `box`)"), group)
        XCTAssertNoThrow(try scene(head + disc("id = \"me\"\nframe = { opacity = \"= 0.5\" }\nphysics = { from = 0, step = { place = \"= at('me') + [1, 0]\" } }")),
                         "a simulated thing's place is the bake's own, whatever its frame formulas")
    }

    // MARK: - Reads across the simulation's edge

    let fall = "size = [1000, 4000]\nfps = 30\nend = 3\n\n[physics]\ngravity = [0, 600]\n"

    func testFrameFormulasReadASimulatedThing() throws {
        let s = try scene(fall + disc("id = \"ball\"\nphysics = { from = 0.5 }\nmove = { at = 0, dur = 1, to = [300, 200], ease = \"linear\" }")
            + disc("id = \"label\"\nframe = { at = \"= at('ball') + [0, -40]\" }"))
        for j in 0...90 {
            let t = Double(j) / 30
            let ball = try place(s, 0, t), label = try place(s, 1, t)
            XCTAssertEqual(label.x, ball.x, accuracy: 1e-9, "at \(t)")
            XCTAssertEqual(label.y, ball.y - 40, accuracy: 1e-9, "at \(t)")
        }
        XCTAssertGreaterThan(try place(s, 0, 3).y, 1000, "the ball the label follows is the baked one, fallen")
    }

    func testVel() throws {
        let s = try scene(fall + disc("id = \"ball\"\nphysics = { from = 0 }")
            + disc("id = \"gauge\"\nframe = { at = \"= vel('ball')\" }")
            + "\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nid = \"mover\"\nat = [100, 100]\nsize = 10\nmove = { at = 0, dur = 2, to = [700, 100], ease = \"linear\" }\n"
            + disc("id = \"meter\"\nframe = { at = \"= [100, 100] + vel('mover')\" }")
            + "\n[group.big]\nat = [0, 0]\nscale = 2\n"
            + disc("id = \"inside\"\nin = \"big\"\nframe = { at = \"= [100, 100] + vel('mover')\" }"))
        for t in [0.5, 1.0, 1.5, 2.5] {
            let v = try XCTUnwrap(s.simulatedVelocity(0, at: t))
            let gauge = try place(s, 1, t)
            XCTAssertEqual(gauge.x, v.x, accuracy: 1e-9, "the ball's vel is the bake's velocity at \(t)")
            XCTAssertEqual(gauge.y, v.y, accuracy: 1e-9)
            XCTAssertGreaterThan(gauge.y, 0)
        }
        // 600 px over 2 s by its acts: 300 px/s, and half that in a group drawn twice the size.
        let meter = try place(s, 3, 1), inside = try place(s, 4, 1)
        XCTAssertEqual(meter.x, 100 + 300, accuracy: 1e-6)
        XCTAssertEqual(meter.y, 100, accuracy: 1e-6)
        XCTAssertEqual(inside.x, 2 * (100 + 150), accuracy: 1e-6, "in the group's space, the velocity is halved")
        XCTAssertEqual(inside.y, 2 * 100, accuracy: 1e-6)
        XCTAssertEqual(try place(s, 3, 2.5).x, 100, accuracy: 1e-6, "still once its acts are done")
    }

    func testABakeReadOfAFramedReaderIsRefused() {
        let marker = disc("id = \"marker\"\nframe = { at = \"= at('ball') + [0, -40]\" }")
        let step = refusal(head + disc("id = \"ball\"\nphysics = { from = 0, step = { place = \"= at('marker')\" } }") + marker)
        XCTAssertTrue(step.contains("`ball` is simulated and reads `marker`, whose pose is worked out from the simulation (`marker` reads `ball`): a simulation reads only things moved by their acts"), step)
        let spring = refusal(head + disc("id = \"ball\"\nphysics = { from = 0, spring = { to = \"marker\" } }") + marker)
        XCTAssertTrue(spring.contains("`ball` is simulated and pulled toward `marker`, whose pose is worked out from the simulation (`marker` reads `ball`)"), spring)
        let pusher = refusal(head + disc("id = \"ball\"\nphysics = { from = 0, collide = true }")
            + disc("id = \"marker\"\nframe = { at = \"= at('ball') + [0, -40]\" }\nphysics = { pushed = false, collide = true }"))
        XCTAssertTrue(pusher.contains("`marker` pushes the simulated things, whose pose is worked out from the simulation (`marker` reads `ball`)"), pusher)
        // Through others: a thing in a group whose `frame` formula reads the ball.
        let through = refusal(head + "\n[group.box]\nat = [0, 0]\nframe = { tilt = \"= x(at('ball')) * 0\" }\n"
            + disc("id = \"ball\"\nphysics = { from = 0, step = { place = \"= at('inner')\" } }") + disc("id = \"inner\"\nin = \"box\""))
        XCTAssertTrue(through.contains("reads `inner`, whose pose is worked out from the simulation (`inner` is in `box`, which reads `ball`)"), through)
    }

    func testAFrameReadOfAnUnrelatedThingStillWorks() throws {
        let s = try scene(head + disc("id = \"ball\"\nphysics = { from = 0, step = { place = \"= at('marker')\" } }")
            + disc("id = \"post\"\nmove = { at = 0, dur = 2, to = [700, 200], ease = \"linear\" }")
            + disc("id = \"marker\"\nframe = { at = \"= at('post') + [0, 50]\" }"))
        let store = try XCTUnwrap(s.store)
        XCTAssertEqual(store.frontier, Simulation.step(atOrAfter: 3, rate: 120), "baked to the end")
        let k = 120
        let marker = try XCTUnwrap(s.framePose(s.actors[2], Double(k - 1) / 120)?.0)
        let ball = store.state(0, step: k)
        XCTAssertEqual(ball.x, marker.x, accuracy: 1e-9, "each step puts the ball where the marker was at the step before")
        XCTAssertEqual(ball.y, marker.y, accuracy: 1e-9)
    }

    func testAMatesFrameMayReadAMate() throws {
        let s = try scene(head + disc("id = \"ball-a\"\nphysics = { from = 0, collide = true }\nframe = { tilt = \"= angle(at('ball-b') - [100, 200])\" }")
            + disc("id = \"ball-b\"\nphysics = { from = 0, collide = true }"))
        XCTAssertNotNil(s.store, "loads and bakes")
        XCTAssertNoThrow(try scene(head + disc("id = \"ball\"\nphysics = { from = 0 }\nframe = { tilt = \"= angle(vel('ball'))\" }")),
                         "a thing's own vel reads the bake, not its pose")
    }

    func testABodysSizeMayNotReadTheBake() {
        let size = refusal(head + disc("id = \"ball\"\nphysics = { from = 0, collide = true }\nframe = { size = \"= pose * (1 + 0 * x(at('other')))\" }")
            + disc("id = \"other\"\nphysics = { from = 0 }"))
        XCTAssertTrue(size.contains("`ball` collides and its size reads `other`, which is simulated"), size)
    }

    // MARK: - Handed back at `until`

    func testUntilIsRefusedWhereItSaysNothing() {
        func refused(_ text: String, _ words: [String], line: UInt = #line) {
            let message = refusal(text, line: line)
            for w in words { XCTAssertTrue(message.contains(w), "\(message) lacks \(w)", line: line) }
        }
        refused(head + disc("physics = { from = 1, until = 0.5 }"), ["`shape[0].physics.until` is 0.5 s, at or before `from` (1 s)"])
        refused(head + disc("physics = { from = \"drop\", until = 0.5 }"), ["`shape[0].physics.until` is 0.5 s, at or before `from` (0.5 s)"])
        refused(head + disc("physics = { until = 0 }"), ["`shape[0].physics.until` is 0 s, at or before `from` (0 s)"])
        refused(head + disc("physics = { until = \"later\" }"), ["`shape[0].physics.until`", "`later`"])
        refused(head + disc("physics = { pushed = false, collide = true, until = 2 }"), ["`shape[0].physics.until` beside `pushed = false`"])
    }

    func testUntilIsAValueEachCopyGives() throws {
        let s = try load(head + disc("each = 3\nphysics = { from = 0, until = \"= 1 + 0.5 * i\", gravity = [0, 100] }"))
        let simulation = try XCTUnwrap(s.simulation)
        XCTAssertEqual(simulation.things.map(\.until), [120, 180, 240], "each copy let go at its own moment, on the grid")
        XCTAssertEqual(simulation.settled, 240)
        // A beat, as `from` takes one.
        let beat = try load(head + disc("physics = { from = 0, until = \"drop+1\" }"))
        XCTAssertEqual(beat.simulation?.things[0].until, 180)
    }

    func testABallLetGoIsPassedThrough() throws {
        func headOn(_ left: String) -> String {
            "size = [1000, 1000]\nfps = 30\nend = 5\n"
                + "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [200, 500]\nsize = 40\nid = \"left\"\nmove = { at = 0, dur = 1, to = [300, 500], ease = \"linear\" }\nphysics = { from = 0.5, collide = { bounce = 1 }\(left) }\n"
                + "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [800, 500]\nsize = 40\nid = \"right\"\nmove = { at = 0, dur = 1, to = [700, 500], ease = \"linear\" }\nphysics = { from = 0.5, collide = { bounce = 1 } }\n"
        }
        let bounced = try load(headOn(""))
        XCTAssertEqual(try XCTUnwrap(bounced.simulatedVelocity(1, at: 4.5)).x, 100, accuracy: 1, "with no `until` they bounce")
        let s = try load(headOn(", until = 1"))
        let store = try XCTUnwrap(s.store)
        XCTAssertEqual(store.end[0], 120)
        let lay = try XCTUnwrap(s.store?.place(0, at: 1))
        for t in [1.5, 3.0, 4.5] {
            let p = try place(s, 0, t)
            XCTAssertEqual(p.x, lay.x, "where it was let go, at \(t)")
            XCTAssertEqual(p.y, lay.y)
        }
        XCTAssertEqual(try XCTUnwrap(s.simulatedVelocity(0, at: 3)).x, 0, "at rest once let go")
        let right = try XCTUnwrap(s.simulatedVelocity(1, at: 4.5))
        XCTAssertEqual(right.x, -100, accuracy: 1e-6, "the other ball runs on through where the first lay")
        XCTAssertLessThan(try XCTUnwrap(s.simulatedPlace(1, at: 4.9)).x, lay.x + 40, "past the place they would have touched")
        XCTAssertNil(store.last.hits[BodyPair(.shape(0), .shape(1))], "no touch with a thing let go")
    }

    func testAStepStateStopsAtUntil() throws {
        let s = try load(head + disc("physics = { from = 0, until = 1, state = { heat = 0 }, step = { heat = \"= heat + dt\" } }"))
        let store = try XCTUnwrap(s.store)
        guard case .number(let at1)? = store.stateValues(0, at: 1)?["heat"],
              case .number(let later)? = store.stateValues(0, at: 2.5)?["heat"],
              case .number(let last)? = store.last.values[0]["heat"] else { return XCTFail("no heat kept") }
        XCTAssertEqual(at1, 119.0 / 120, accuracy: 1e-9, "stepped at every step before its `until`, none at it")
        XCTAssertEqual(later, at1)
        XCTAssertEqual(last, at1)
    }

    func testATouchBeforeUntilIsStillKept() throws {
        let floor = "\n[[shape]]\nkind = \"rect\"\nid = \"floor\"\ncolor = \"white\"\nat = [500, 900]\nsize = [1000, 40]\nphysics = { pushed = false, collide = { bounce = 0 } }\n"
        let ball = disc("id = \"ball\"\nphysics = { from = 0, until = 3, collide = { bounce = 0 } }")
        let s = try load("size = [1000, 1000]\nfps = 30\nend = 4\n\n[physics]\ngravity = [0, 1000]\n" + ball + floor)
        let k = try XCTUnwrap(s.store?.last.hits[BodyPair(.shape(0), .shape(1))], "the touch before its `until` is kept")
        XCTAssertLessThan(k, 360)
        let rest = try place(s, 0, 3.5)
        XCTAssertEqual(rest.y + 20, 880, accuracy: 1, "where it lay on the floor")
    }

    func testASceneLetGoEarlyBakesLess() throws {
        let things = disc("physics = { from = 0, gravity = [0, 100] }") + disc("physics = { from = 0.5, gravity = [0, 100] }")
        let always = try load(head + things)
        let early = try load(head + things.replacingOccurrences(of: "gravity = [0, 100] }", with: "gravity = [0, 100], until = 1.25 }"))
        XCTAssertEqual(always.store?.frontier, 360)
        XCTAssertEqual(early.store?.frontier, 150, "the bake stops at the last `until`")
        XCTAssertEqual(early.bakeSize, 2 * 151)
        XCTAssertLessThan(early.bakeSize, always.bakeSize)
        XCTAssertFalse(early.needsBake)
        XCTAssertEqual(early.bakedUntil, .infinity, "all of it is worked out")
        for t in [0.5, 1.0, 1.24] {
            XCTAssertEqual(early.simulatedPlace(0, at: t)?.y, always.simulatedPlace(0, at: t)?.y, "the same fall before `until`, at \(t)")
        }
        XCTAssertEqual(try place(early, 1, 2.9).y, try XCTUnwrap(early.store?.place(1, at: 1.25)).y)
        // One thing with no `until` keeps the bake going to the end.
        let one = try load(head + disc("physics = { from = 0, gravity = [0, 100], until = 1 }") + disc("physics = { from = 0, gravity = [0, 100] }"))
        XCTAssertEqual(one.store?.frontier, 360)
        XCTAssertEqual(one.store?.end[0], 120)
        XCTAssertNil(one.store?.end[1])
    }

    func testALetGoThingCheckpointedGivesTheDensePlaces() throws {
        let text = mover("physics = { from = 0.37, until = 1.7, gravity = [30, 400], state = { heat = 0 }, step = { heat = \"= heat + dt\" } }", head: "size = [4000, 1000]\nfps = 30\nend = 3\n")
            + disc("physics = { from = 0, gravity = [0, 50] }")
        let dense = try load(text)
        XCTAssertNil(try XCTUnwrap(dense.store).every)
        let limit = SimulationStore.denseLimit
        SimulationStore.denseLimit = 100
        defer { SimulationStore.denseLimit = limit }
        let checked = try load(text)
        let store = try XCTUnwrap(checked.store)
        XCTAssertNotNil(store.every)
        XCTAssertEqual(store.end[0], dense.store?.end[0])
        for j in 0...90 {
            let t = Double(j) / 30
            for i in 0...1 {
                let a = dense.simulatedPlace(i, at: t), b = checked.simulatedPlace(i, at: t)
                XCTAssertEqual(a?.x, b?.x, "thing \(i) at \(t)")
                XCTAssertEqual(a?.y, b?.y, "thing \(i) at \(t)")
                let v = dense.simulatedVelocity(i, at: t), w = checked.simulatedVelocity(i, at: t)
                XCTAssertEqual(v?.x, w?.x, "thing \(i) at \(t)")
                XCTAssertEqual(v?.y, w?.y, "thing \(i) at \(t)")
                let p = dense.framePose(dense.actors[i], t)?.0, q = checked.framePose(checked.actors[i], t)?.0
                XCTAssertEqual(p?.x, q?.x, "thing \(i) posed at \(t)")
                XCTAssertEqual(p?.y, q?.y, "thing \(i) posed at \(t)")
            }
            let h = dense.store!.stateValues(0, at: t), g = store.stateValues(0, at: t, segment: { checked.state(at: $0, in: store) })
            XCTAssertEqual(h, g, "heat at \(t)")
        }
    }

    /// A ball dropped onto a floor that holds it, let go at 2.5 s, once it lies still, with `acts` beside.
    func settled(_ acts: String, end: Double = 5) -> String {
        "size = [1000, 1000]\nfps = 30\nend = \(CastMembers.written(end))\n\n[physics]\ngravity = [0, 1000]\n"
            + disc("id = \"ball\"\nphysics = { from = 0, until = 2.5, collide = { bounce = 0 } }\n\(acts)")
            + "\n[[shape]]\nkind = \"rect\"\nid = \"floor\"\ncolor = \"white\"\nat = [500, 900]\nsize = [1000, 40]\nphysics = { pushed = false, collide = { bounce = 0 } }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [900, 100]\nsize = 10\nframe = { opacity = \"= overlaps('ball', 'floor')\" }\n"
    }

    func testALetGoBallIsCarriedOffByItsExit() throws {
        let s = try load(settled("move = { at = 0, dur = 0.2, to = [900, 200], tilt = 30 }\nexit = { at = 3, dur = 1, by = [400, 0], ease = \"linear\", fade = false }"))
        let lay = try XCTUnwrap(s.store?.place(0, at: 2.5))
        XCTAssertEqual(lay.y + 20, 880, accuracy: 1, "it settled on the floor")
        XCTAssertEqual(lay.x, 100, accuracy: 1e-9, "the move to the right gave the simulation's place nothing")
        let before = try place(s, 0, 2), sim = try XCTUnwrap(s.simulatedPlace(0, at: 2))
        XCTAssertEqual(before.x, sim.x)
        XCTAssertEqual(before.y, sim.y, "before `until` the simulation has it")
        for (t, dx) in [(2.5, 0.0), (2.9, 0.0), (3.25, 100.0), (3.5, 200.0), (3.9, 360.0)] {
            let p = try XCTUnwrap(s.framePose(s.actors[0], t)?.0)
            XCTAssertEqual(p.x, lay.x + dx, accuracy: 1e-9, "the exit's `by` from where it lay, at \(t)")
            XCTAssertEqual(p.y, lay.y, accuracy: 1e-9)
            XCTAssertEqual(p.tilt, 30, accuracy: 1e-9, "a move before `until` still gives its tilt, at \(t)")
        }
        XCTAssertNil(s.framePose(s.actors[0], 4.1), "gone once its exit ends")
        // Lying on the floor it overlaps it; let go, it is no body.
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[2], 2.4)?.0).alpha, 1, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[2], 2.6)?.0).alpha, 0, accuracy: 1e-9)
    }

    func testALetGoBallIsCarriedOffByAMove() throws {
        let s = try load(settled("move = [{ at = 0, dur = 0.2, to = [900, 200] }, { at = 3, dur = 1, to = [800, 300], ease = \"linear\" }]"))
        let lay = try XCTUnwrap(s.store?.place(0, at: 2.5))
        let mid = try place(s, 0, 3.5), end = try place(s, 0, 4.5)
        XCTAssertEqual(mid.x, (lay.x + 800) / 2, accuracy: 1e-9, "from where it lay toward the move's `to`")
        XCTAssertEqual(mid.y, (lay.y + 300) / 2, accuracy: 1e-9)
        XCTAssertEqual(end.x, 800, accuracy: 1e-9)
        XCTAssertEqual(end.y, 300, accuracy: 1e-9)
        XCTAssertEqual(try place(s, 0, 2.9).x, lay.x, accuracy: 1e-9, "at rest between its `until` and the move")
    }

    func testAStillAfterUntilIsTheMoviesFrame() throws {
        // A second thing simulated to the end keeps the whole bake going past where the still's stops.
        let text = settled("exit = { at = 3, dur = 1, by = [400, 0], fade = false }") + disc("physics = { from = 0, gravity = [0, 10] }")
        let whole = try load(text), part = try load(text, bake: .through(3.5))
        XCTAssertEqual(try XCTUnwrap(part.store).frontier, 420)
        XCTAssertEqual(try XCTUnwrap(whole.store).frontier, 600)
        for t in [2.6, 3.5] {
            let a = try whole.image(at: t, panels: []).dataProvider?.data as Data?
            let b = try part.image(at: t, panels: []).dataProvider?.data as Data?
            XCTAssertNotNil(a)
            XCTAssertEqual(a, b, "the still at \(t) is the movie's frame")
        }
    }

    func testVelAndTheTraceAcrossUntil() throws {
        let at = scratch.appendingPathComponent("s.liven")
        try Data(settled("exit = { at = 3, dur = 1, by = [400, 0], ease = \"linear\", fade = false }").utf8).write(to: at)
        let d = try loadDrawing(scene: at)
        let s = try XCTUnwrap(d as? Scene)
        let falling = s.velocity(.shape(0), at: 1)
        XCTAssertGreaterThan(falling.y, 100, "falling before it lands")
        for t in [2.5, 2.6, 3.5] {
            let v = s.velocity(.shape(0), at: t)
            XCTAssertEqual(v.x, 0, "`vel` at \(t)")
            XCTAssertEqual(v.y, 0, "`vel` at \(t)")
            XCTAssertEqual(d.run(of: .named("ball"), key: "velocity")?.value(at: t), .point(0, 0), "the run's velocity at \(t)")
        }
        let lay = try XCTUnwrap(s.store?.place(0, at: 2.5))
        XCTAssertEqual(d.run(of: .named("ball"), key: "place")?.value(at: 3.5), .point(lay.x + 200, lay.y), "the run's place follows the exit")
        let lines = try ValueText.trace(d, thing: "ball", every: 0.5)
        let row = { (t: String) in try XCTUnwrap(lines.first { $0.hasPrefix(t + "  ") }, t) }
        let resting = try row("2.50"), carried = try row("3.50")
        XCTAssertTrue(resting.hasSuffix("velocity [0, 0]"), resting)
        XCTAssertTrue(carried.contains("place \(Bingo.Value.point(lay.x + 200, lay.y))  velocity [0, 0]"), carried)
        XCTAssertTrue(lines.contains { $0.hasPrefix("hit floor at ") }, "the touch before `until` is still told")
    }

    func testHandoverOnTheGrid() throws {
        let s = try load(mover("physics = { from = 0.1 }\n", head: "size = [4000, 1000]\nfps = 30\nend = 3\n\n[physics]\nrate = 120\n"))
        XCTAssertEqual(s.store?.start[0], 12, "0.1 · 120 is 12, not 13")
        XCTAssertEqual(try place(s, 0, 0.1).x, 100, accuracy: 1e-9)
    }

    func testACastMemberStandingAloneTakesItsHostsPhysics() throws {
        let castMember = "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [0, 0]\nsize = 20\nphysics = { from = 0 }\n"
        try Data(castMember.utf8).write(to: scratch.appendingPathComponent("props/ball.toml"))
        let host = scratch.appendingPathComponent("host.liven")
        try Data("size = [1000, 1000]\nfps = 30\nend = 2\n\n[physics]\ngravity = [0, 400]\n\n[[shape]]\ncast-member = \"ball\"\nid = \"b\"\nat = [500, 100]\n".utf8).write(to: host)
        let inScene = try XCTUnwrap(try loadDrawing(scene: host) as? Scene)
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/ball.toml"), scene: host, use: SceneFile.Address([.key("shape"), .index(0)]))
        XCTAssertEqual(alone.physics, inScene.physics)
        // Drawn alone it stands at its own frame's center, so its fall is compared, not its place.
        let a = try XCTUnwrap(alone.store), b = try XCTUnwrap(inScene.store)
        XCTAssertEqual(a.vy, b.vy, "it falls alone as it falls in the scene")
        XCTAssertEqual(a.vx, b.vx)
        XCTAssertEqual(a.y[0].last! - a.y[0][0], b.y[0].last! - b.y[0][0], accuracy: 1e-9)
        let fell = try place(inScene, 0, 1).y - 100
        XCTAssertEqual(fell, 200, accuracy: 3, "under 400 px/s² it falls about 200 px in a second")
    }
}
