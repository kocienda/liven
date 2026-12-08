import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// A use of a member in depth under `physics`: its skeleton, meshes and forms follow the simulated place and depth,
/// and its `floor`'s true shadow, contact patch and press read it as it stands in each simulated frame.
final class SimulatedMemberTests: XCTestCase {
    /// A lofted ball 120 across, one part at its middle.
    let ball = """
    about = "a lofted ball"
    category = "things"
    height = 120

    [group.body]
    joint = [0, 0, 0]

    [[shape]]
    in = "body"
    id = "skin"
    kind = "mesh"
    axis = [[0, -60, 0], [0, 60, 0]]
    rings = [
      { at = 0, size = [0, 0] },
      { at = 0.15, size = [86, 86] },
      { at = 0.5, size = [120, 120] },
      { at = 0.85, size = [86, 86] },
      { at = 1, size = [0, 0] },
    ]
    color = "red"
    lit = 0.55
    """

    /// `text` written as a movie in a scratch folder of its own, beside `props/ball.toml`, and read.
    func scene(_ text: String, member: String? = nil) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-member-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data((member ?? ball).utf8).write(to: folder.appendingPathComponent("props/ball.toml"))
        let at = folder.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    /// A floor 800 wide from a depth of 0 to 1000, its top at y = 800, and the ball dropped over its middle from
    /// y = 400 at a depth of 500, simulated with `physics`.
    func room(_ physics: String) -> String {
        """
        size = [1000, 1000]
        fps = 30
        end = 3

        [camera]

        [light]
        sky = "#b9dfea"

        [physics]
        gravity = [0, 980]
        planes = ["floor"]

        [group.ground]
        at = [500, 800]
        plane = "up"
        depth = 500

        [[shape]]
        in = "ground"
        kind = "rect"
        id = "floor"
        color = "#888888"
        at = [0, 0]
        size = [800, 1000]

        [[shape]]
        cast-member = "ball"
        id = "ball"
        at = [500, 400]
        size = 120
        depth = 500
        floor = "floor"
        physics = \(physics)

        """
    }

    /// The use's group and its one mesh, the ball's skin.
    func parts(_ s: Scene) throws -> (use: Int, skin: Int) {
        guard case .group(let g) = try XCTUnwrap(s.named["ball"]) else { throw LivenError("the ball is not a group") }
        let skin = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        return (g, skin)
    }

    /// Where a point `x` across, `y` down and `depth` away from the viewer stands in the world, y up.
    func world(_ s: Scene, x: Double, y: Double, depth: Double) -> SIMD3<Double> {
        SIMD3(x, s.env.height - y, -depth)
    }

    /// The skin's center in the world as it is drawn at `t`.
    func skinCenter(_ s: Scene, at t: Double) throws -> SIMD3<Double> {
        let (_, skin) = try parts(s)
        let p = try XCTUnwrap(s.framePose(s.actors[skin], t)?.0)
        let drawn = try XCTUnwrap(s.formDrawn(skin, p, at: t, lens: s.formLens(at: t)))
        return try XCTUnwrap(drawn.solid?.applied(to: Point3(0, 0, 0))).vector
    }

    /// Times across the bake, every tenth of a second.
    let times = Array(stride(from: 0.0, through: 3.0, by: 0.1))

    func testTheSkeletonAndTheMeshFollowTheSimulationFlatAndInDepth() throws {
        // In the flat: falling through the floor, its depth as written. In depth: thrown back from 300 to 600 over
        // its first half second, handed over there and bouncing on the floor.
        let flat = try scene(room("{ from = 0, body = { radius = 60 } }"))
        let deep = try scene(room("{ from = 0.5, depth = true, body = { radius = 60 }, collide = { bounce = 0.6, friction = 0.2 } }")
            .replacingOccurrences(of: "depth = 500\nfloor", with: "depth = 300\nmove = { at = 0, dur = 1, depth = 900, ease = \"linear\" }\nfloor"))
        for (s, isDeep) in [(flat, false), (deep, true)] {
            let (use, _) = try parts(s)
            for t in times where t >= 0.5 {
                let place = try XCTUnwrap(s.simulatedPlace(0, at: t))
                let depth = isDeep ? try XCTUnwrap(s.simulatedDepth(0, at: t)) : 500
                let want = world(s, x: place.x, y: place.y, depth: depth)
                let root = try XCTUnwrap(s.skeleton(of: use, at: t)?.root.applied(to: Point3(0, 0, 0))).vector
                XCTAssertLessThan(simd_distance(root, want), 1e-6, "\(isDeep ? "deep" : "flat") root at \(t)")
                XCTAssertLessThan(simd_distance(try skinCenter(s, at: t), want), 1e-6, "\(isDeep ? "deep" : "flat") mesh at \(t)")
            }
        }
        // In depth it went back past where its acts would have stopped it, and `world` of its use reads the same.
        XCTAssertGreaterThan(try XCTUnwrap(deep.simulatedDepth(0, at: 1.5)), 600)
        guard case .point3(_, _, let z) = try deep.jointValue(Bingo.Read(what: "world", name: "ball", copy: nil, offset: 0), .group(try parts(deep).use), parent: nil, at: 1.5) else {
            return XCTFail("world gives a point in depth")
        }
        XCTAssertEqual(z, -(try XCTUnwrap(deep.simulatedDepth(0, at: 1.5))), accuracy: 1e-6)
    }

    func testItsShadowAndPatchReadItAsItStandsInEachSimulatedFrame() throws {
        let s = try scene(room("{ from = 0, depth = true, body = { radius = 60 }, collide = { bounce = 0.6, friction = 0.2 } }"))
        let (use, _) = try parts(s)
        let owner = Scene.Target.group(use)
        // Nothing of it is kept by a settle while the simulation moves it.
        XCTAssertNil(s.contactSettle(owner))
        var landed = 0, rose = 0, wasNear = false
        for t in stride(from: 0.0, through: 3.0, by: 1.0 / 120) {
            let place = try XCTUnwrap(s.simulatedPlace(0, at: t))
            // Its lowest point over the floor's top, at y = 800.
            let clear = 800 - (place.y + 60)
            let patch = s.meshPatches(owner, at: t)
            if clear > ContactShadow.patchReach + 1 { XCTAssertNil(patch, "no patch \(clear) px clear at \(t)") }
            if clear < ContactShadow.patchReach - 1 { XCTAssertNotNil(patch, "a patch \(clear) px clear at \(t)") }
            let near = patch != nil
            if near, !wasNear { landed += 1 }
            if !near, wasNear { rose += 1 }
            wasNear = near
            // Its cast shadow is the mesh slid onto the floor from where the mesh stands now.
            let shadow = try XCTUnwrap(s.meshShadows(owner, at: t), "a shadow at \(t)")
            let center = try XCTUnwrap(shadow.shadows.first?.world.applied(to: Point3(0, 0, 0))).vector
            XCTAssertEqual(center.y, s.env.height - 800, accuracy: 1, "on the floor at \(t)")
            let drawn = try skinCenter(s, at: t)
            // Slid along the light from the mesh's center: across the light's way it stands where the mesh does.
            let lens = try XCTUnwrap(s.shadowLens(onto: shadow.floor, light: s.groups[use].light?.from ?? SceneLight.defaultFrom, at: t))
            let along = try XCTUnwrap(lens.onto).light.vector
            let off = (center - drawn) - simd_dot(center - drawn, along) / simd_dot(along, along) * along
            XCTAssertLessThan(simd_length(off), 1, "under the mesh along the light at \(t)")
        }
        XCTAssertGreaterThan(landed, 1, "a patch at more than one landing")
        XCTAssertGreaterThan(rose, 0, "and gone as it rose")
    }

    // MARK: - Squash

    /// The ball dropped in depth on a `wood` floor, made of `material`, in a movie of 6 s so it comes to rest.
    func dropped(_ material: String, member: String? = nil) throws -> Scene {
        try scene(room("{ from = 0, depth = true, body = { radius = 60 }, collide = true }")
            .replacingOccurrences(of: "end = 3\n", with: "end = 6\n")
            .replacingOccurrences(of: "floor = \"floor\"\n", with: "floor = \"floor\"\nmaterial = \"\(material)\"\n")
            .replacingOccurrences(of: "planes = [\"floor\"]", with: "planes = [{ shape = \"floor\", material = \"wood\" }]"), member: member)
    }

    /// The times of the use's strikes, as the bake recorded them.
    func strikes(_ s: Scene) throws -> [(t: Double, speed: Double)] {
        let (use, _) = try parts(s)
        let i = try XCTUnwrap(s.groups[use].simulation)
        let rate = Double(s.physics.rate)
        return try XCTUnwrap(s.store?.last.impacts[i]).map { (Double($0.step) / rate, $0.speed) }
    }

    /// How far the skin is pressed as it is drawn at `t`, in the world's px; nil where it is not pressed.
    func drawnPress(_ s: Scene, at t: Double) throws -> Double? {
        let (_, skin) = try parts(s)
        let lens = s.formLens(at: t)
        let p = try XCTUnwrap(s.framePose(s.actors[skin], t)?.0)
        let drawn = try XCTUnwrap(s.formDrawn(skin, p, at: t, lens: lens))
        let solid = try XCTUnwrap(drawn.solid), surface = try XCTUnwrap(drawn.surface)
        return s.meshPress(skin, p, mesh: surface.mesh, bones: surface.bones, solid: solid, at: t, lens: lens)?.give
    }

    func testAMetalBallIsNeverPressed() throws {
        let s = try dropped("metal")
        let (_, skin) = try parts(s)
        XCTAssertFalse(try strikes(s).isEmpty, "it lands")
        XCTAssertFalse(s.presses(skin))
        for t in times { XCTAssertNil(s.materialPress(skin, at: t)) }
        for strike in try strikes(s) { XCTAssertNil(try drawnPress(s, at: strike.t)) }
    }

    func testARubberBallFlattensAtALandingAndReturnsToItsRestingGive() throws {
        let s = try dropped("rubber")
        let (_, skin) = try parts(s)
        let resting = try XCTUnwrap(s.restingPress(skin))
        XCTAssertEqual(resting, 0.06 * 120, accuracy: 1e-9)
        let first = try XCTUnwrap(try strikes(s).first)
        // Before it lands, its resting give; at the strike, that and its squash, by Materials' curve.
        XCTAssertEqual(try XCTUnwrap(s.materialPress(skin, at: first.t - 0.1)), resting, accuracy: 1e-9)
        let struck = try XCTUnwrap(s.materialPress(skin, at: first.t))
        XCTAssertEqual(struck, resting + min(0.06 * first.speed / 1000, 0.5) * 120, accuracy: 1e-9)
        XCTAssertGreaterThan(struck, resting + 1)
        // As drawn, it gives more at the landing than once it rests.
        let last = try XCTUnwrap(try strikes(s).last)
        let end = last.t + Squash.time + 0.05
        XCTAssertLessThan(end, 6, "it comes to rest before the movie ends")
        XCTAssertEqual(try XCTUnwrap(s.materialPress(skin, at: end)), resting, accuracy: 1e-9)
        let atLanding = try XCTUnwrap(try drawnPress(s, at: first.t))
        let atRest = try XCTUnwrap(try drawnPress(s, at: end))
        XCTAssertGreaterThan(atLanding, atRest + 1)
        XCTAssertEqual(atRest, resting, accuracy: 0.5)
    }

    func testAJellyBallQuiversAboutItsRest() throws {
        let s = try dropped("jelly")
        let (_, skin) = try parts(s)
        let resting = try XCTUnwrap(s.restingPress(skin))
        let first = try XCTUnwrap(try strikes(s).first)
        let next = try strikes(s).dropFirst().first?.t ?? .infinity
        let rate = Double(s.physics.rate)
        var signs: [Bool] = []
        for k in 0..<Int(Squash.time * rate) {
            let t = first.t + Double(k) / rate
            guard t < next else { break }
            let d = try XCTUnwrap(s.materialPress(skin, at: t)) - resting
            if abs(d) > 1e-6 { signs.append(d > 0) }
        }
        let crossings = zip(signs, signs.dropFirst()).filter { $0 != $1 }.count
        XCTAssertGreaterThan(crossings, 1, "it crosses its rest more than once before it next lands")
    }

    func testAWrittenPressWinsAndNothingIsAdded() throws {
        let s = try dropped("rubber", member: ball.replacingOccurrences(of: "lit = 0.55", with: "lit = 0.55\npress = 5"))
        let (_, skin) = try parts(s)
        XCTAssertTrue(s.presses(skin))
        XCTAssertNil(s.restingPress(skin))
        XCTAssertNil(s.materialPress(skin, at: 1))
        let first = try XCTUnwrap(try strikes(s).first)
        let last = try XCTUnwrap(try strikes(s).last)
        let atLanding = try XCTUnwrap(try drawnPress(s, at: first.t))
        let atRest = try XCTUnwrap(try drawnPress(s, at: last.t + Squash.time + 0.05))
        XCTAssertLessThanOrEqual(atLanding, atRest + 1e-6, "the landing adds nothing to a written press")
    }

    func testANoMaterialBallIsNotPressed() throws {
        let s = try scene(room("{ from = 0, depth = true, body = { radius = 60 } }"))
        let (_, skin) = try parts(s)
        XCTAssertFalse(s.presses(skin))
        XCTAssertNil(s.materialPress(skin, at: 1))
    }
}
