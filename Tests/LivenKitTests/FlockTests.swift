import XCTest
@testable import LivenKit

/// Flocks: the copies of one `each` that carry `flock`, kept apart by separation, turned together by alignment,
/// drawn in by cohesion and held under their `speed`, each run of copies a flock of its own.
final class FlockTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-flock-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    let head = "size = [4000, 4000]\nfps = 30\nend = 3\n"

    /// 40 discs, 8 to a row, `gap` px apart about the frame's middle, with `keys` beside.
    func birds(gap: Double, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 6\neach = 40\n"
            + "at = \"= [2000 + \(gap) * (mod(i, 8) - 3.5), 2000 + \(gap) * (floor(i / 8) - 2)]\"\n\(keys)\n"
    }

    /// Thing `i`'s place and velocity at step `k`.
    func state(_ s: Scene, _ i: Int, _ k: Int) throws -> (x: Double, y: Double, vx: Double, vy: Double) {
        let store = try XCTUnwrap(s.store)
        return store.state(i, step: k)
    }

    func frontier(_ s: Scene) throws -> Int { try XCTUnwrap(s.store).frontier }

    func testSeparationKeepsMatesApart() throws {
        let s = try scene(head + birds(gap: 10, "physics = { flock = { separation = 1, alignment = 0, cohesion = 0 } }"))
        let k = 240
        XCTAssertGreaterThanOrEqual(try frontier(s), k)
        let at = try (0..<40).map { try state(s, $0, k) }
        for (a, p) in at.enumerated() {
            let nearest = at.enumerated().filter { $0.offset != a }.map { hypot($0.element.x - p.x, $0.element.y - p.y) }.min()!
            XCTAssertGreaterThanOrEqual(nearest, 0.5 * 120, "copy \(a) is \(nearest) px from its nearest mate at 2 s")
        }
    }

    /// One minus the length of the mean of the unit headings: 0 when all fly one way, near 1 when scattered.
    func spread(_ v: [(Double, Double)]) -> Double {
        var x = 0.0, y = 0.0
        for (vx, vy) in v {
            let l = hypot(vx, vy)
            x += vx / l; y += vy / l
        }
        return 1 - hypot(x, y) / Double(v.count)
    }

    func testAlignmentTurnsThemTogether() throws {
        // Each copy is thrown on its own heading by a move that ends as the flock takes it over.
        let s = try scene(head + birds(gap: 20, """
        move = { at = -0.1, dur = 0.1, to = "= [2000 + 20 * (mod(i, 8) - 3.5), 2000 + 20 * (floor(i / 8) - 2)] + polar(10, turn(rand(i)))", ease = "linear" }
        physics = { flock = { separation = 0, alignment = 1, cohesion = 0, radius = 400 } }
        """))
        let start = try (0..<40).map { try state(s, $0, 0) }
        for p in start { XCTAssertEqual(hypot(p.vx, p.vy), 100, accuracy: 1e-6, "handed over at the move's speed") }
        let before = spread(start.map { ($0.vx, $0.vy) })
        XCTAssertGreaterThan(before, 0.5, "the headings start scattered")
        let after = spread(try (0..<40).map { try state(s, $0, 360) }.map { ($0.vx, $0.vy) })
        XCTAssertLessThan(after, before / 2, "the spread of headings at 3 s is under half the spread at the start")
    }

    func testCohesionDrawsThemIn() throws {
        func meanDistance(_ k: Int, _ s: Scene) throws -> Double {
            let at = try (0..<40).map { try state(s, $0, k) }
            let cx = at.map(\.x).reduce(0, +) / 40, cy = at.map(\.y).reduce(0, +) / 40
            return at.map { hypot($0.x - cx, $0.y - cy) }.reduce(0, +) / 40
        }
        let s = try scene(head + birds(gap: 60, "physics = { drag = 2, flock = { separation = 0, alignment = 0, cohesion = 1, radius = 1000 } }"))
        let start = try meanDistance(0, s), end = try meanDistance(360, s)
        XCTAssertLessThan(end, start * 0.8, "the mean distance to the centroid shrinks over 3 s: \(start) to \(end)")
    }

    func testSpeedIsCapped() throws {
        let s = try scene(head + birds(gap: 5, "physics = { flock = { speed = 50 } }"))
        var fastest = 0.0
        for k in 0...(try frontier(s)) {
            for i in 0..<40 {
                let p = try state(s, i, k)
                fastest = max(fastest, hypot(p.vx, p.vy))
            }
        }
        XCTAssertLessThanOrEqual(fastest, 50 + 1e-9, "no copy's speed exceeds `speed` at any step")
        XCTAssertGreaterThan(fastest, 49, "they are pushed apart hard enough to reach the cap")
    }

    /// The flocks of `s`, each as the actor indices of its mates.
    func flocks(_ s: Scene) throws -> [[Int]] {
        let sim = try XCTUnwrap(s.simulation)
        return sim.flocks.map { $0.map { n -> Int in
            guard case .shape(let a) = sim.things[n].target else { return -1 }
            return a
        } }
    }

    func testTwoFlocksDoNotMix() throws {
        // Two entries, side by side in the file: two flocks.
        let two = try scene(head + birds(gap: 20, "physics = { flock = true }") + birds(gap: 30, "physics = { flock = true }"))
        XCTAssertEqual(try flocks(two), [Array(0..<40), Array(40..<80)])

        // Copies of one entry inside copies of a group flock within their own group copy.
        let grouped = try scene(head + """
        [group.cage]
        at = [0, 0]
        each = 2

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 6
        in = "cage"
        each = 3
        at = "= [1000 + 20 * i, 1000]"
        physics = { flock = true }
        """)
        let cages = try flocks(grouped)
        XCTAssertEqual(cages.count, 2)
        for cage in cages {
            XCTAssertEqual(cage.count, 3)
            XCTAssertEqual(Set(cage.map { grouped.actors[$0].parent }).count, 1, "a flock lies within one group copy")
        }
        XCTAssertNotEqual(grouped.actors[cages[0][0]].parent, grouped.actors[cages[1][0]].parent)

        // Two flocking entries of one cast member, used once: the cast member's shapes have no address, and still flock apart.
        let castMember = """
        [[shape]]
        kind = "disc"
        color = "blue"
        size = 6
        each = 4
        at = "= [20 * i, 0]"
        physics = { flock = true }

        [[shape]]
        kind = "disc"
        color = "red"
        size = 6
        each = 4
        at = "= [20 * i, 40]"
        physics = { flock = true }
        """
        let used = try scene(head + "\n[[shape]]\ncast-member = \"swarm\"\nid = \"one\"\nat = [1000, 1000]\n", props: ["swarm": castMember])
        let swarms = try flocks(used)
        XCTAssertEqual(swarms.count, 2)
        XCTAssertEqual(swarms.map(\.count), [4, 4])
        XCTAssertEqual(Set(swarms[0]).intersection(swarms[1]), [])

        // And mates read only their own: one flock's cohesion does not draw the other in.
        let apart = try scene(head + birds(gap: 10, "physics = { flock = { separation = 0, alignment = 0, cohesion = 1, radius = 4000 } }")
            .replacingOccurrences(of: "2000 + 10", with: "1000 + 10")
            + birds(gap: 10, "physics = { flock = { separation = 0, alignment = 0, cohesion = 1, radius = 4000 } }")
            .replacingOccurrences(of: "2000 + 10", with: "3000 + 10"))
        // A flock's own cohesion leaves its center where it is, so each center stays put unless the other pulls it.
        for flock in [0..<40, 40..<80] {
            let c0 = try flock.map { try state(apart, $0, 0) }, c1 = try flock.map { try state(apart, $0, 360) }
            XCTAssertEqual(c1.map(\.x).reduce(0, +) / 40, c0.map(\.x).reduce(0, +) / 40, accuracy: 1e-6, "a flock's center is not drawn to the other's")
            XCTAssertLessThan(c1.map { hypot($0.x - c1[0].x, $0.y - c1[0].y) }.max()!, 200, "and its mates stay together")
        }
    }
}
