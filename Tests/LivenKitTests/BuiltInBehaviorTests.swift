import XCTest
@testable import LivenKit

/// Each built-in behavior read for a number that says it does what its summary says, and the two examples that use them.
final class BuiltInBehaviorTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/built-in-behaviors.toml")
    let head = "size = [1000, 1000]\nfps = 30\nend = 4\n"
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: text, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func disc(_ id: String, at: String = "[300, 300]", _ keys: String = "") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"blue\"\nat = \(at)\nsize = 40\n\(keys)\n"
    }

    /// The points of a thing's run of `key`, one a frame, from frame `first` on.
    func points(_ s: Scene, _ name: String, _ key: String = "at", from first: Int = 0) throws -> [(x: Double, y: Double)] {
        let run = try XCTUnwrap(s.run(of: .named(name), key: key), "\(name).\(key)")
        return try run.values.enumerated().dropFirst(first).map { k, v in
            guard case .point(let x, let y)? = v else { throw LivenError("\(name).\(key) has no point at frame \(k)") }
            return (x, y)
        }
    }

    func numbers(_ s: Scene, _ name: String, _ key: String) throws -> [Double] {
        let run = try XCTUnwrap(s.run(of: .named(name), key: key), "\(name).\(key)")
        return try run.values.enumerated().map { k, v in
            guard case .number(let n)? = v else { throw LivenError("\(name).\(key) has no number at frame \(k)") }
            return n
        }
    }

    func angle(_ dx: Double, _ dy: Double) throws -> Double {
        guard case .number(let a) = try Bingo.evaluate("= angle([\(dx), \(dy)])", in: Bingo.Scope()) else { throw LivenError("angle is a number") }
        return a
    }

    func testEveryBuiltInReads() {
        XCTAssertEqual(BehaviorCatalog.builtIn.map(\.name), ["lean", "stretch", "settle", "trail", "roll", "face", "breathe", "sway", "bob", "hover", "drift", "jitter", "spin", "tick", "flicker", "follow", "look-at", "orbit", "ride", "ripple", "fall", "bounce", "toss", "swing", "spring-to", "float", "flock"])
    }

    func testOrbitKeepsItsRadius() throws {
        let around = try scene(head + disc("moon", "behave = { use = \"orbit\", around = [500, 500], radius = 150, period = 2 }"))
        for p in try points(around, "moon") {
            XCTAssertEqual(hypot(p.x - 500, p.y - 500), 150, accuracy: 1e-6)
        }
        let sun = disc("sun", "move = { at = 0, dur = 3, to = [700, 600] }")
        let moon = disc("moon", "behave = { use = \"orbit\", around = \"sun\", radius = 90, period = 1.5, phase = 30 }")
        let s = try scene(head + sun + moon)
        let suns = try points(s, "sun"), moons = try points(s, "moon")
        for (a, b) in zip(suns, moons) {
            XCTAssertEqual(hypot(b.x - a.x, b.y - a.y), 90, accuracy: 1e-6)
        }
        XCTAssertNotEqual(suns.first!.x, suns.last!.x, "the sun moves")
    }

    func testFollowGoesWhereTheLeaderWas() throws {
        let leader = disc("leader", "move = { at = 0, dur = 3, to = [800, 700] }")
        let follower = disc("tail", "behave = { use = \"follow\", of = \"leader\", lag = 0.2, offset = [10, 0] }")
        let s = try scene(head + leader + follower)
        let leads = try points(s, "leader"), tails = try points(s, "tail")
        // 0.2 s is six frames at 30 a second.
        for k in 6..<tails.count {
            XCTAssertEqual(tails[k].x, leads[k - 6].x + 10, accuracy: 1e-6)
            XCTAssertEqual(tails[k].y, leads[k - 6].y, accuracy: 1e-6)
        }
    }

    func testLookAtFacesItsTarget() throws {
        let arrow = disc("arrow", "move = { at = 0, dur = 3, to = [100, 800] }\nbehave = { use = \"look-at\", target = [800, 500], offset = 0 }")
        let s = try scene(head + arrow)
        let places = try points(s, "arrow"), tilts = try numbers(s, "arrow", "tilt")
        for (p, tilt) in zip(places, tilts) {
            XCTAssertEqual(tilt, try angle(800 - p.x, 500 - p.y), accuracy: 1e-6)
        }
    }

    func testWiggleAndDriftStayNearWhereTheyStand() throws {
        let s = try scene(head + disc("w", "behave = { use = \"jitter\", amount = 12 }") + disc("d", at: "[600, 600]", "behave = { use = \"drift\", distance = 60, turn = 8 }"))
        let w = try points(s, "w"), d = try points(s, "d"), turns = try numbers(s, "d", "tilt")
        for p in w { XCTAssertLessThanOrEqual(max(abs(p.x - 300), abs(p.y - 300)), 12 + 1e-9) }
        for p in d { XCTAssertLessThanOrEqual(max(abs(p.x - 600), abs(p.y - 600)), 60 + 1e-9) }
        for a in turns { XCTAssertLessThanOrEqual(abs(a), 8 + 1e-9) }
        XCTAssertGreaterThan(Set(w.map(\.x)).count, 10, "jitter moves")
        XCTAssertGreaterThan(Set(d.map(\.y)).count, 10, "drift moves")
        XCTAssertGreaterThan(Set(turns).count, 10, "drift turns")
    }

    func testBobRisesAndFalls() throws {
        let s = try scene(head + disc("b", "behave = { use = \"bob\", height = 20, period = 1.5, phase = 30 }"))
        for (k, p) in try points(s, "b").enumerated() {
            let t = Double(k) / 30
            XCTAssertEqual(p.y - 300, 20 * sin((360 * t / 1.5 + 30) * .pi / 180), accuracy: 1e-6)
            XCTAssertEqual(p.x, 300, accuracy: 1e-9)
        }
    }

    func testRippleWaitsForItsWave() throws {
        let stone = disc("stone", at: "[600, 300]", "fly = { land = 1, flight = 0.5, from = [0, -400] }")
        let pebble = disc("pebble", "behave = { use = \"ripple\", of = \"stone\", speed = 600 }")
        let s = try scene(head + stone + pebble)
        // The stone lands 300 px off at 1 s, so the wave reaches the pebble at 1.5 s.
        let ys = try points(s, "pebble").map(\.y)
        for k in 0...45 { XCTAssertEqual(ys[k], 300, accuracy: 1e-9, "still at frame \(k)") }
        XCTAssertGreaterThan(ys[46...].map { abs($0 - 300) }.max()!, 5, "moves once the wave arrives")
    }

    /// A ring of radius 200 about (500, 500), whose outline starts at its right and runs down first, and a line from
    /// (100, 900) to (900, 900).
    let tracks = """

        [[shape]]
        kind = "disc"
        id = "ring"
        at = [500, 500]
        size = 400

        [[shape]]
        kind = "line"
        id = "rail"
        from = [100, 900]
        to = [900, 900]
        stroke = "ink"

        """

    func testRideGoesRoundAClosedTrackAtItsTurns() throws {
        let s = try scene(head + tracks + disc("car", "behave = { use = \"ride\", thing = \"ring\", turns = 0.5 }"))
        let cars = try points(s, "car")
        for p in cars { XCTAssertEqual(hypot(p.x - 500, p.y - 500), 200, accuracy: 0.1, "on the ring") }
        // Half a turn a second: at its start, the right; a second on, the left; two seconds on, the right again.
        XCTAssertEqual(cars[0].x, 700, accuracy: 0.01)
        XCTAssertEqual(cars[30].x, 300, accuracy: 0.1)
        XCTAssertEqual(cars[60].x, 700, accuracy: 0.1, "a closed track wraps")
        XCTAssertEqual(cars[15].y, 700, accuracy: 0.1, "a quarter turn on, at the bottom")
        XCTAssertEqual(try numbers(s, "car", "tilt").first, 0, "it does not turn unless asked")
    }

    func testRideRunsAnOpenTrackAtItsSpeedAndStopsAtItsEnd() throws {
        let s = try scene(head + tracks + disc("car", "behave = { use = \"ride\", thing = \"rail\", speed = 400, start = 0.25 }"))
        let cars = try points(s, "car")
        XCTAssertEqual(cars[0].x, 300, accuracy: 1e-6, "starting a quarter of the way along")
        XCTAssertEqual(cars[30].x, 700, accuracy: 1e-6, "400 px a second")
        XCTAssertEqual(cars[45].x, 900, accuracy: 1e-6, "held at the end")
        XCTAssertEqual(cars[120].x, 900, accuracy: 1e-6)
        XCTAssertTrue(cars.allSatisfy { abs($0.y - 900) < 1e-6 })
    }

    func testRideFacesAlongItsTrackWhenAsked() throws {
        let s = try scene(head + tracks + disc("car", "behave = { use = \"ride\", thing = \"ring\", turns = 0.25, face = \"yes\" }"))
        let tilts = try numbers(s, "car", "tilt")
        XCTAssertEqual(tilts[0], 90, accuracy: 0.5, "heading down at the ring's right")
        XCTAssertEqual(tilts[60], -90, accuracy: 0.5, "and up at its left")
        let rail = try scene(head + tracks + disc("car", "behave = { use = \"ride\", thing = \"rail\", speed = 100, face = \"yes\" }"))
        XCTAssertTrue(try numbers(rail, "car", "tilt").allSatisfy { abs($0) < 1e-9 }, "a line to the right faces right")
    }

    func testFallDropsFromItsMoment() throws {
        let s = try scene(head + disc("drop", "behave = { use = \"fall\", from = 1 }"))
        let ys = try points(s, "drop").map(\.y)
        for k in 0...30 { XCTAssertEqual(ys[k], 300, accuracy: 1e-9, "held at frame \(k)") }
        XCTAssertGreaterThan(ys[45], ys[31])
        XCTAssertGreaterThan(ys[60], ys[45])
    }

    func testBounceTurnsBackAtAWall() throws {
        let s = try scene(head + "[physics]\nwalls = true\n" + disc("ball", "behave = { use = \"bounce\", bounce = 0.8 }"))
        let vy = try points(s, "ball", "velocity").map(\.y)
        let down = try XCTUnwrap(vy.firstIndex { $0 > 300 }, "it falls")
        XCTAssertNotNil(vy[down...].first { $0 < -100 }, "it comes back up off the floor")
    }

    func testSpringToSettlesAtItsPoint() throws {
        let s = try scene(head.replacingOccurrences(of: "end = 4", with: "end = 8") + disc("weight", "behave = { use = \"spring-to\", to = [600, 500], stiffness = 40, damping = 6 }"))
        let p = try XCTUnwrap(try points(s, "weight").last)
        XCTAssertEqual(hypot(p.x - 600, p.y - 500), 0, accuracy: 2)
    }

    func testFlockAlignsItsCopies() throws {
        let boids = """

            [[shape]]
            kind = "disc"
            id = "boid"
            each = 12
            color = "blue"
            at = "= [500 + 40 * cos(i * 97), 500 + 40 * sin(i * 97)]"
            size = 12
            move = { at = 0, dur = 1, to = "= [560 + 40 * cos(i * 97) + 100 * cos(i * 53), 500 + 40 * sin(i * 97) + 100 * sin(i * 53)]", ease = "linear" }
            behave = { use = "flock", from = 0.5, radius = 400, alignment = 3, speed = 200 }

            """
        let s = try scene(head + boids)
        let runs = try (1...12).map { try points(s, "boid-\($0)", "velocity", from: 16) }
        /// How alike the copies' directions are: the length of the mean of their unit velocities, 1 when all agree.
        func alignment(_ k: Int) -> Double {
            var x = 0.0, y = 0.0
            for r in runs {
                let v = r[k], n = hypot(v.x, v.y)
                guard n > 0 else { continue }
                x += v.x / n
                y += v.y / n
            }
            return hypot(x, y) / Double(runs.count)
        }
        // Set off a little to the right and each a different way besides, they leave the handover pointing many ways
        // and end flying one way, which alignment steers each toward: their mean velocity.
        XCTAssertLessThan(alignment(0), 0.8)
        XCTAssertGreaterThan(alignment(runs[0].count - 1), max(0.9, alignment(0) + 0.2))
    }

    func testTheExamplesLoadStrictly() throws {
        for name in ["behaviors.liven", "behaviors-physics.liven"] {
            let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)"), lenient: true) as? Scene, name)
            XCTAssertNotNil(s.run(of: .address("shape[1]", copy: nil), key: "at"), name)
        }
    }

    /// Each carriage behavior's default `amount` as Neomod's jaunt spike settled it, below each law's full number, which
    /// is `amount = 1`, but `roll`'s: a wheel that turns less than it rolls slips. `lean` is the lowest, since at 0.5 a
    /// metal thing leaned a dozen degrees as it pulled away, which is seen rather than felt.
    func testEachCarriageBehaviorsDefaultAmountIsTheSettledOne() throws {
        let want: [String: Double] = ["lean": 0.25, "stretch": 0.5, "settle": 0.5, "trail": 0.5, "roll": 1, "face": 0.5]
        var found: [String: Double] = [:]
        for b in BehaviorCatalog.builtIn where b.family == "carriage" {
            found[b.name] = try XCTUnwrap(Table.double(try XCTUnwrap(b.params["amount"], b.name).default), b.name)
        }
        XCTAssertEqual(found, want)
    }
}
