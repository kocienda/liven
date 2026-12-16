@testable import LivenEngine
import simd
import XCTest

/// Rays against triangles and triangles grown square to their surface, by numbers on plain solids.
final class MeshRaysTests: XCTestCase {
    typealias Triangle = (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)

    /// The twelve triangles of the cube from `-h` to `h` on every axis.
    func cube(_ h: Double = 0.5) -> [Triangle] {
        func p(_ x: Double, _ y: Double, _ z: Double) -> SIMD3<Double> { SIMD3(x * h, y * h, z * h) }
        let faces: [[SIMD3<Double>]] = [
            [p(-1, -1, 1), p(1, -1, 1), p(1, 1, 1), p(-1, 1, 1)],
            [p(1, -1, -1), p(-1, -1, -1), p(-1, 1, -1), p(1, 1, -1)],
            [p(1, -1, 1), p(1, -1, -1), p(1, 1, -1), p(1, 1, 1)],
            [p(-1, -1, -1), p(-1, -1, 1), p(-1, 1, 1), p(-1, 1, -1)],
            [p(-1, 1, 1), p(1, 1, 1), p(1, 1, -1), p(-1, 1, -1)],
            [p(-1, -1, -1), p(1, -1, -1), p(1, -1, 1), p(-1, -1, 1)],
        ]
        return faces.flatMap { q in [(q[0], q[1], q[2]), (q[0], q[2], q[3])] }
    }

    /// A sphere of `radius` with every vertex on it: `rings` rows between the poles, `around` columns.
    func sphere(radius: Double, rings: Int, around: Int) -> [Triangle] {
        func point(_ i: Int, _ j: Int) -> SIMD3<Double> {
            let polar = Double.pi * Double(i) / Double(rings), azimuth = 2 * Double.pi * Double(j) / Double(around)
            return radius * SIMD3(sin(polar) * cos(azimuth), cos(polar), sin(polar) * sin(azimuth))
        }
        var out: [Triangle] = []
        for i in 0 ..< rings {
            for j in 0 ..< around {
                let a = point(i, j), b = point(i + 1, j), c = point(i + 1, j + 1), d = point(i, j + 1)
                if i > 0 { out.append((a, b, d)) }
                if i < rings - 1 { out.append((b, c, d)) }
            }
        }
        return out
    }

    func ray(_ o: SIMD3<Double>, _ d: SIMD3<Double>) -> Ray {
        Ray(from: Point3(o), along: Direction3(d))!
    }

    /// A fixed sequence of numbers in 0 ..< 1 (SplitMix64).
    struct Seeded {
        var state: UInt64
        mutating func next() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z ^= z >> 31
            return Double(z >> 11) / Double(1 << 53)
        }
    }

    // MARK: Bare

    /// The any-hit query: a ray is blocked by what it meets ahead of it within its reach and by nothing behind it,
    /// nothing past the reach and nothing nearer than `from`, and it answers as the farthest exit does wherever a
    /// sphere's rays are cast from points in and around it, in every way.
    func testBlockedIsWhatARayMeetsWithinItsReach() {
        let rays = MeshRays(triangles: cube())
        XCTAssertTrue(rays.blocked(ray(SIMD3(0, 0, 2), SIMD3(0, 0, -1)), within: 1.6))
        XCTAssertFalse(rays.blocked(ray(SIMD3(0, 0, 2), SIMD3(0, 0, -1)), within: 1.4))
        XCTAssertFalse(rays.blocked(ray(SIMD3(0, 0, 2), SIMD3(0, 0, 1)), within: 10))
        XCTAssertFalse(rays.blocked(ray(SIMD3(0, 0, 2), SIMD3(0, 0, -1)), from: 2.6, within: 10))
        XCTAssertTrue(rays.blocked(ray(SIMD3(0, 0, 2), SIMD3(0, 0, -1)), from: 2, within: 10))
        XCTAssertTrue(rays.blocked(ray(.zero, SIMD3(0.3, 1, 0.2)), within: 0.6))

        let ball = MeshRays(triangles: sphere(radius: 3, rings: 24, around: 48))
        var seeded = Seeded(state: 7)
        for _ in 0 ..< 2_000 {
            let o = SIMD3(seeded.next() - 0.5, seeded.next() - 0.5, seeded.next() - 0.5) * 9
            let d = SIMD3(seeded.next() - 0.5, seeded.next() - 0.5, seeded.next() - 0.5)
            guard simd_length(d) > 0.01 else { continue }
            let r = ray(o, d), reach = seeded.next() * 8
            let blocked = ball.blocked(r, within: reach), far = ball.farthest(r)
            if blocked { XCTAssertNotNil(far) }
            if let far, far <= reach { XCTAssertTrue(blocked) }
        }
    }

    func testRaysFromACubesMiddleLeaveByItsFaces() {
        let rays = MeshRays(triangles: cube())
        for axis in [SIMD3<Double>(1, 0, 0), SIMD3(-1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, -1, 0), SIMD3(0, 0, 1), SIMD3(0, 0, -1)] {
            XCTAssertEqual(rays.farthest(ray(.zero, axis)) ?? -1, 0.5, accuracy: 1e-12, "\(axis)")
        }
        let diagonal = simd_normalize(SIMD3<Double>(1, 1, 1))
        XCTAssertEqual(rays.farthest(ray(.zero, diagonal)) ?? -1, 0.5 * 3.squareRoot(), accuracy: 1e-12)
        // From outside, through it: the far face.
        XCTAssertEqual(rays.farthest(ray(SIMD3(-3, 0.1, 0.2), SIMD3(1, 0, 0))) ?? -1, 3.5, accuracy: 1e-12)
        XCTAssertNil(rays.farthest(ray(SIMD3(-3, 2, 0), SIMD3(1, 0, 0))), "a ray past the cube meets nothing")
        XCTAssertNil(rays.farthest(ray(SIMD3(3, 0, 0), SIMD3(1, 0, 0))), "nor one leaving it behind")
    }

    func testARayThroughASharedEdgeOrCornerLeavesOnce() {
        let rays = MeshRays(triangles: cube())
        // Through the middle of the edge at x = 0.5, y = 0.5: shared by two faces' triangles.
        let edge = simd_normalize(SIMD3<Double>(1, 1, 0))
        XCTAssertEqual(rays.farthest(ray(.zero, edge)) ?? -1, 0.5 * 2.squareRoot(), accuracy: 1e-12)
        // Along a face's own diagonal, the seam between its two triangles.
        XCTAssertEqual(rays.farthest(ray(SIMD3(-0.2, -0.2, -3), SIMD3(0, 0, 1))) ?? -1, 3.5, accuracy: 1e-12)
        // Through a corner, shared by six triangles.
        let corner = simd_normalize(SIMD3<Double>(-1, 1, -1))
        XCTAssertEqual(rays.farthest(ray(.zero, corner)) ?? -1, 0.5 * 3.squareRoot(), accuracy: 1e-12)
    }

    // MARK: Grown

    func testAGrownCubeIsItsTrueOffset() {
        let rays = MeshRays(triangles: cube(), grown: 0.5)
        XCTAssertEqual(rays.farthest(ray(.zero, SIMD3(1, 0, 0))) ?? -1, 1.0, accuracy: 1e-12, "a face moved out")
        let corner = simd_normalize(SIMD3<Double>(1, 1, 1))
        XCTAssertEqual(rays.farthest(ray(.zero, corner)) ?? -1, 3.squareRoot() / 2 + 0.5, accuracy: 1e-12, "a ball on the corner")
        let edge = simd_normalize(SIMD3<Double>(1, 0, 1))
        XCTAssertEqual(rays.farthest(ray(.zero, edge)) ?? -1, 2.squareRoot() / 2 + 0.5, accuracy: 1e-12, "a cylinder on the edge")
        // Off center, toward an edge but not through its middle: still on the cylinder.
        let toward = SIMD3<Double>(0.5, 0.2, 0.5)
        let t = rays.farthest(ray(.zero, simd_normalize(toward))) ?? -1
        let point = simd_normalize(toward) * t
        XCTAssertEqual(simd_length(SIMD2(point.x - 0.5, point.z - 0.5)), 0.5, accuracy: 1e-9)
    }

    func testRaysFromASpheresMiddleStandWithinItsSag() {
        let radius = 50.0, around = 128
        let triangles = sphere(radius: radius, rings: around / 2, around: around)
        // The most a point of a flat triangle stands inside the sphere: its circumscribed circle's sag, bounded by a
        // chord of the longest edge.
        let step = Double.pi / Double(around / 2)
        for (grown, outer) in [(0.0, radius), (4.0, radius + 4)] {
            let rays = MeshRays(triangles: triangles, grown: grown)
            let sag = outer * (1 - cos(step))
            var seeded = Seeded(state: 7)
            for _ in 0 ..< 2000 {
                let d = simd_normalize(SIMD3(seeded.next() - 0.5, seeded.next() - 0.5, seeded.next() - 0.5))
                guard let t = rays.farthest(ray(.zero, d)) else { return XCTFail("missed along \(d)") }
                XCTAssertLessThanOrEqual(t, outer + 1e-9, "grown \(grown)")
                XCTAssertGreaterThanOrEqual(t, outer - sag, "grown \(grown)")
            }
        }
    }

    func testWithinIgnoresExitsPastIt() {
        let rays = MeshRays(triangles: cube())
        XCTAssertEqual(rays.farthest(ray(SIMD3(-3, 0, 0), SIMD3(1, 0, 0)), within: 3) ?? -1, 2.5, accuracy: 1e-12)
        XCTAssertNil(rays.farthest(ray(SIMD3(-3, 0, 0), SIMD3(1, 0, 0)), within: 2))
    }

    func testPerTriangleDepthsGrowEachByItsOwn() {
        let low = cube().map { ($0.0 - SIMD3(0, 5, 0), $0.1 - SIMD3(0, 5, 0), $0.2 - SIMD3(0, 5, 0)) }
        let all = cube() + low
        let depths = Array(repeating: 0.25, count: 12) + Array(repeating: 1.0, count: 12)
        let rays = MeshRays(triangles: all, depths: depths)
        XCTAssertEqual(rays.farthest(ray(.zero, SIMD3(1, 0, 0))) ?? -1, 0.75, accuracy: 1e-12)
        XCTAssertEqual(rays.farthest(ray(SIMD3(0, -5, 0), SIMD3(1, 0, 0))) ?? -1, 1.5, accuracy: 1e-12)
    }

    // MARK: Nearness

    func testNearestDistanceMatchesBruteForce() {
        let triangles = sphere(radius: 30, rings: 12, around: 24) + cube(10)
        for grown in [0.0, 3.0] {
            let rays = MeshRays(triangles: triangles, grown: grown)
            var seeded = Seeded(state: 42)
            for _ in 0 ..< 1000 {
                let p = SIMD3(seeded.next() - 0.5, seeded.next() - 0.5, seeded.next() - 0.5) * 100
                let brute = triangles.map { simd_distance(p, MeshRays.closest(to: p, $0.0, $0.1, $0.2)) }.min()!
                let r = seeded.next() * 40
                let found = rays.nearestDistance(to: p, within: r)
                if brute <= r {
                    XCTAssertEqual(found ?? -1, brute, accuracy: 1e-9, "\(p) within \(r)")
                } else {
                    XCTAssertNil(found, "\(p): \(brute) is past \(r)")
                }
                XCTAssertEqual(rays.nearestDistance(to: p, within: .infinity) ?? -1, brute, accuracy: 1e-9)
            }
        }
    }

    // MARK: Cost

    func testManyRaysAgainstAFineSphereAreCheap() {
        let triangles = sphere(radius: 50, rings: 158, around: 160)
        XCTAssertGreaterThanOrEqual(triangles.count, 50_000)
        let (hits, seconds) = cpuSeconds { () -> Int in
            let rays = MeshRays(triangles: triangles, grown: 2)
            var seeded = Seeded(state: 3), hits = 0
            for _ in 0 ..< 100_000 {
                let d = simd_normalize(SIMD3(seeded.next() - 0.5, seeded.next() - 0.5, seeded.next() - 0.5))
                if rays.farthest(ray(SIMD3(1, 2, 3), d)) != nil { hits += 1 }
            }
            return hits
        }
        XCTAssertEqual(hits, 100_000)
        // About 0.4 s alone; the bound guards against a cost that grows by its order.
        XCTAssertLessThan(seconds, 4,"building and casting took \(seconds) s of processor time")
    }
}
