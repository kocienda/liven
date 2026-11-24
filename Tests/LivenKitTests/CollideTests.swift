import XCTest
@testable import LivenKit

/// Collisions: bodies that collide, the frame's walls, things moved by their acts that push and are not pushed, and
/// the readers `hit` and `overlaps`.
final class CollideTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-collide-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// A shape of `kind` at `at`, `size` across, with `keys` beside.
    func shape(_ kind: String, _ at: String, _ size: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\ncolor = \"blue\"\nat = \(at)\nsize = \(size)\n\(keys)\n"
    }

    let floor = "\n[[shape]]\nkind = \"rect\"\nid = \"floor\"\ncolor = \"white\"\nat = [500, 900]\nsize = [1000, 40]\nphysics = { pushed = false, collide = {} }\n"

    /// Thing `i`'s place and velocity at every step the bake kept for it.
    func steps(_ s: Scene, _ i: Int) throws -> [(x: Double, y: Double, vx: Double, vy: Double)] {
        let store = try XCTUnwrap(s.store)
        let start = try XCTUnwrap(store.start[i])
        return (start...store.frontier).map { store.state(i, step: $0) }
    }

    func testABallBouncesOnAFloor() throws {
        let s = try scene("size = [1000, 1000]\nfps = 30\nend = 10\n\n[physics]\ngravity = [0, 2000]\n" + floor
            + shape("disc", "[500, 200]", "40", "id = \"ball\"\nphysics = { from = 0, collide = { bounce = 0.8 } }"))
        let path = try steps(s, 0)
        let top = 880.0
        for (k, p) in path.enumerated() { XCTAssertLessThanOrEqual(p.y + 20, top + 2, "sunk into the floor at step \(k)") }
        var apexes: [Double] = []
        for k in 1..<(path.count - 1) where path[k].y < path[k - 1].y && path[k].y <= path[k + 1].y && path[k].y < top - 20 - 5 {
            apexes.append(path[k].y)
        }
        XCTAssertGreaterThan(apexes.count, 2, "it bounces more than twice")
        for (a, b) in zip(apexes, apexes.dropFirst()) { XCTAssertGreaterThan(b, a, "each apex lower than the last") }
        XCTAssertEqual(path.last!.y + 20, top, accuracy: 1, "at rest on the floor")
    }

    /// Two balls rolled toward each other by a move each, handed over at 0.5 s at 100 px/s.
    func headOn(_ left: String, _ right: String) -> String {
        "size = [1000, 1000]\nfps = 30\nend = 5\n"
            + shape("disc", "[200, 500]", "40", "id = \"left\"\nmove = { at = 0, dur = 1, to = [300, 500], ease = \"linear\" }\nphysics = { from = 0.5, \(left) }")
            + shape("disc", "[800, 500]", "40", "id = \"right\"\nmove = { at = 0, dur = 1, to = [700, 500], ease = \"linear\" }\nphysics = { from = 0.5, \(right) }")
    }

    func testTwoBallsExchangeMomentum() throws {
        let s = try scene(headOn("collide = { bounce = 1 }", "collide = { bounce = 1 }"))
        let a = try XCTUnwrap(s.simulatedVelocity(0, at: 1)), b = try XCTUnwrap(s.simulatedVelocity(1, at: 1))
        XCTAssertEqual(a.x, 100, accuracy: 1e-6)
        XCTAssertEqual(b.x, -100, accuracy: 1e-6)
        let after = try XCTUnwrap(s.simulatedVelocity(0, at: 4)), other = try XCTUnwrap(s.simulatedVelocity(1, at: 4))
        XCTAssertEqual(after.x, -100, accuracy: 1, "swapped")
        XCTAssertEqual(other.x, 100, accuracy: 1, "swapped")
        XCTAssertNotNil(s.store?.last.hits[BodyPair(.shape(0), .shape(1))])
    }

    func testMassSharesThePush() throws {
        let s = try scene(headOn("mass = 1, collide = { bounce = 0.5 }", "mass = 4, collide = { bounce = 0.5 }"))
        let light = try steps(s, 0), heavy = try steps(s, 1)
        let k = try XCTUnwrap((1..<light.count).first { light[$0].vx != light[$0 - 1].vx }, "the light one's speed changes at the touch")
        let dLight = light[k].vx - light[k - 1].vx, dHeavy = heavy[k].vx - heavy[k - 1].vx
        XCTAssertEqual(dLight / dHeavy, -4, accuracy: 0.04, "the light ball's speed changes four times the heavy one's")
        // Momentum is kept: 1 · 100 + 4 · (−100) before, and the same after.
        XCTAssertEqual(light[k].vx + 4 * heavy[k].vx, 100 - 400, accuracy: 1e-6)
    }

    func testWalls() throws {
        let s = try scene("size = [1000, 800]\nfps = 30\nend = 6\n\n[physics]\nwalls = true\n"
            + shape("disc", "[500, 400]", "40", "move = { at = 0, dur = 1, to = [900, 700], ease = \"linear\" }\nphysics = { from = 0.5, collide = { bounce = 0.9 } }"))
        let path = try steps(s, 0)
        var touched = 0
        for (k, p) in path.enumerated() {
            XCTAssertGreaterThanOrEqual(p.x, 20 - 1, "step \(k)")
            XCTAssertLessThanOrEqual(p.x, 980 + 1, "step \(k)")
            XCTAssertGreaterThanOrEqual(p.y, 20 - 1, "step \(k)")
            XCTAssertLessThanOrEqual(p.y, 780 + 1, "step \(k)")
            if p.x >= 979 || p.y >= 779 || p.x <= 21 || p.y <= 21 { touched += 1 }
        }
        XCTAssertGreaterThan(touched, 1, "it reached the walls")
    }

    func testAPusherPushesAndIsNotPushed() throws {
        let paddle = "\n[[shape]]\nkind = \"rect\"\nid = \"paddle\"\ncolor = \"white\"\nat = [100, 500]\nsize = [40, 200]\nmove = { at = 0, dur = 2, to = [800, 500], ease = \"linear\" }\n"
        let ball = shape("disc", "[400, 500]", "40", "id = \"ball\"\nphysics = { from = 0, collide = { bounce = 0 } }")
        let s = try scene("size = [1000, 1000]\nfps = 30\nend = 3\n" + paddle + "physics = { pushed = false, collide = { bounce = 0 } }\n" + ball)
        let alone = try scene("size = [1000, 1000]\nfps = 30\nend = 3\n" + paddle)
        for j in 0...90 {
            let t = Double(j) / 30
            let p = try XCTUnwrap(s.framePose(s.actors[0], t)?.0), q = try XCTUnwrap(alone.framePose(alone.actors[0], t)?.0)
            XCTAssertEqual(p.x, q.x, "the paddle where its acts put it at \(t)")
            XCTAssertEqual(p.y, q.y)
        }
        let paddleAt2 = try XCTUnwrap(s.framePose(s.actors[0], 2)?.0).x
        let ballAt2 = try XCTUnwrap(s.framePose(s.actors[1], 2)?.0).x
        XCTAssertEqual(ballAt2, paddleAt2 + 20 + 20, accuracy: 2, "swept along in front of the paddle")
        // A pusher's own `frame` formula is read with it, so long as it reads nothing the simulation moves.
        XCTAssertNoThrow(try scene("size = [1000, 1000]\nfps = 30\nend = 3\n" + paddle + "frame = { opacity = \"= 0.5\" }\nphysics = { pushed = false, collide = {} }\n" + ball))
        let framed = refusal("size = [1000, 1000]\nfps = 30\nend = 3\n" + paddle + "frame = { tilt = \"= x(at('ball')) * 0\" }\nphysics = { pushed = false, collide = {} }\n" + ball)
        XCTAssertTrue(framed.contains("`paddle` pushes the simulated things, whose pose is worked out from the simulation (`paddle` reads `ball`)"), framed)
    }

    func testARenameReachesBothNamesOfAPair() {
        let renamed = Bingo.renamingQuoted(in: "= hit('ball', 2, 'floor') + at('floor') + ease('floor', 0.5)") { $0 == "floor" ? "ground" : nil }
        XCTAssertEqual(renamed, "= hit('ball', 2, 'ground') + at('ground') + ease('floor', 0.5)")
    }

    func testHitAndOverlaps() throws {
        let head = "size = [1000, 1000]\nfps = 30\nend = 4\n\n[physics]\ngravity = [0, 1000]\n"
        let ball = shape("disc", "[500, 200]", "40", "id = \"ball\"\nphysics = { from = 0, collide = { bounce = 0.5 } }\nframe = { opacity = \"= if t >= hit('ball', 'floor') then 0.5 else 1\" }")
        let marker = shape("disc", "[100, 100]", "10", "id = \"marker\"\nframe = { opacity = \"= overlaps('ball', 'floor')\" }")
        let s = try scene(head + floor + ball + marker)
        let k = try XCTUnwrap(s.store?.last.hits[BodyPair(.shape(0), .shape(1))], "the bake found them touching")
        let hit = Double(k) / 120
        // The first step the ball, falling from 200, reaches the floor's top at 880.
        let store = try XCTUnwrap(s.store)
        XCTAssertGreaterThan(store.state(0, step: k - 1).y + 20 + store.state(0, step: k - 1).vy / 120, 880 - 20, "it was about to touch")
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[1], hit + 0.1)?.0).alpha, 0.5, accuracy: 1e-9, "`t - hit` reads after the touch")
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[1], hit - 0.1)?.0).alpha, 1, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[2], hit)?.0).alpha, 1, accuracy: 1e-9, "overlapping as they touch")
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[2], hit - 1)?.0).alpha, 0, accuracy: 1e-9, "apart a second before")

        let paddles = refusal(head + floor + floor.replacingOccurrences(of: "\"floor\"", with: "\"floor2\"")
            + shape("disc", "[500, 200]", "40", "physics = { from = 0, collide = {} }\nframe = { opacity = \"= hit('floor', 'floor2')\" }"))
        XCTAssertTrue(paddles.contains("neither is simulated, so the bake never brings them together"), paddles)
        let still = refusal(head + floor + shape("disc", "[500, 200]", "40", "id = \"ball\"\nphysics = { from = 0 }\nframe = { opacity = \"= hit('ball', 'floor')\" }"))
        XCTAssertTrue(still.contains("`ball` does not collide"), still)
        let own = try scene("bingo = \"\"\"\nfn hit(a, b) = a + b\n\"\"\"\n" + head + floor + shape("disc", "[500, 200]", "40", "physics = { from = 0, collide = {} }\nframe = { opacity = \"= hit(0.25, 0.25)\" }"))
        XCTAssertEqual(try XCTUnwrap(own.framePose(own.actors[1], 1)?.0).alpha, 0.5, accuracy: 1e-9, "the file's own `fn hit` wins")
    }

    func testTheOrderInTheFileChangesNothing() throws {
        let head = "size = [1000, 1000]\nfps = 30\nend = 4\n\n[physics]\ngravity = [0, 1000]\n"
        let a = shape("disc", "[300, 300]", "40", "id = \"a\"\nphysics = { from = 0, collide = { bounce = 0.6 } }")
        let b = shape("disc", "[600, 300]", "40", "id = \"b\"\nphysics = { from = 0, collide = { bounce = 0.6 } }")
        let c = shape("disc", "[610, 100]", "40", "id = \"c\"\nphysics = { from = 0, collide = { bounce = 0.6 } }")
        let one = try scene(head + floor + a + b + c), two = try scene(head + c + a + floor + b)
        for name in ["a", "b", "c"] {
            guard case .shape(let n)? = one.named[name], case .shape(let m)? = two.named[name] else { return XCTFail(name) }
            for j in 0...120 {
                let t = Double(j) / 30
                let p = try XCTUnwrap(one.framePose(one.actors[n], t)?.0), q = try XCTUnwrap(two.framePose(two.actors[m], t)?.0)
                XCTAssertEqual(p.x, q.x, accuracy: 1e-9, "\(name) at \(t)")
                XCTAssertEqual(p.y, q.y, accuracy: 1e-9, "\(name) at \(t)")
            }
        }
    }

    /// A disc handed over at 600 px/s sliding along the bottom wall, or along a floor that pushes, at `rate` steps a
    /// second.
    func slider(rate: Int, floor: Bool) throws -> Scene {
        let ground = floor ? self.floor.replacingOccurrences(of: "collide = {}", with: "collide = { friction = 0.5, bounce = 0 }") : ""
        let y = floor ? 860 : 980
        return try scene("size = [1000, 1000]\nfps = 30\nend = 2\n\n[physics]\ngravity = [0, 2000]\nrate = \(rate)\n\(floor ? "" : "walls = [\"bottom\"]\n")" + ground
            + shape("disc", "[100, \(y)]", "40", "move = { at = 0, dur = 0.5, to = [400, \(y)], ease = \"linear\" }\nphysics = { from = 0.5, collide = { friction = 0.5, bounce = 0 } }"))
    }

    /// Friction acts through the push between the bodies, so a sliding body slows by `friction × gravity` a second
    /// whatever the rate: on the bottom wall and on a floor that pushes, it goes the same way at 60 and at 240 steps
    /// a second, about v² / (2 · friction · gravity) = 180 px past its handover at 400.
    func testASlidingBodyGoesTheSameWayAtAnyRate() throws {
        for floor in [false, true] {
            let slow = try slider(rate: 60, floor: floor), fast = try slider(rate: 240, floor: floor)
            let n = floor ? 1 : 0
            let a = try XCTUnwrap(slow.framePose(slow.actors[n], 2)?.0), b = try XCTUnwrap(fast.framePose(fast.actors[n], 2)?.0)
            XCTAssertEqual(a.x, b.x, accuracy: 4, "floor: \(floor)")
            XCTAssertEqual(b.x, 580, accuracy: 10, "floor: \(floor)")
        }
    }

    /// A ball dropped onto a floor bounces, settles and then has no speed at all: a contact that only holds weight
    /// takes no bounce, so `vel` and a `step` formula read 0 across it.
    func testABallAtRestHasNoSpeed() throws {
        let s = try scene("size = [1000, 1000]\nfps = 30\nend = 6\n\n[physics]\ngravity = [0, 2000]\n" + floor
            + shape("disc", "[500, 600]", "40", "id = \"ball\"\nphysics = { from = 0, collide = { bounce = 0.5 } }"))
        let path = try steps(s, 0)
        for p in path.suffix(120) {
            XCTAssertEqual(p.vx, 0)
            XCTAssertEqual(p.vy, 0)
            XCTAssertEqual(p.y + 20, 880, accuracy: 0.5, "on the floor")
        }
        let v = try XCTUnwrap(s.simulatedVelocity(0, at: 5.5))
        XCTAssertEqual(v.y, 0, "what `vel` reads")
    }
}
