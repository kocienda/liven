@testable import LivenEngine
import simd
import XCTest

/// Points landed on the cover of surfaces, by numbers on plain solids: a depth off one source, through its smooth
/// surface and through its triangles alone, on the line where two covers meet, and refused where there is no place.
final class LandingTests: XCTestCase {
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
        mutating func signed() -> Double { 2 * next() - 1 }
    }

    /// A ball lofted along x about `center`, 65 rings closest at its two poles, cut within `tolerance` px of its
    /// smooth surface.
    func ball(center: SIMD3<Double> = .zero, radius: Double, within tolerance: Double = Wrap.tolerance) throws -> (loft: Loft, mesh: SurfaceMesh) {
        let n = 65
        let stations = (0 ..< n).map { k -> LoftSpec.Station in
            let share = k == 0 ? 0 : k == n - 1 ? 1 : (1 - cos(Double.pi * Double(k) / Double(n - 1))) / 2
            let x = radius * (2 * share - 1), across = 2 * max(0, radius * radius - x * x).squareRoot()
            return LoftSpec.Station(at: share, ring: .ellipse(w: k == 0 || k == n - 1 ? 0 : across, d: k == 0 || k == n - 1 ? 0 : across))
        }
        var spec = LoftSpec(axis: [Point3(center + SIMD3(-radius, 0, 0)), Point3(center + SIMD3(radius, 0, 0))], stations: stations)
        let sampling = try Loft(spec).sampling(within: tolerance)
        spec.around = sampling.around
        spec.steps = sampling.steps
        spec.stepsEach = sampling.each.allSatisfy { $0 == sampling.steps } ? [] : sampling.each
        let loft = try Loft(spec)
        return (loft, loft.mesh())
    }

    /// How far `x` stands out of a loft's smooth surface, and how far to the side of the normal at its nearest place.
    func off(_ made: (loft: Loft, mesh: SurfaceMesh), _ x: SIMD3<Double>) -> (height: Double, aside: Double) {
        let loft = made.loft, mesh = made.mesh
        // From the address of the cut's vertex nearest the place, found by a walk of them all.
        let near = mesh.positions.indices.min { simd_distance(SIMD3<Double>(mesh.positions[$0]), x) < simd_distance(SIMD3<Double>(mesh.positions[$1]), x) }!
        var address = SurfaceAddress(Double(mesh.addresses[near].x), Double(mesh.addresses[near].y))
        for _ in 0 ..< 8 { address = loft.nearestAddress(to: x, from: address) }
        let (q, n) = loft.pointAndNormal(at: address)
        let height = simd_dot(x - q, n)
        return (height, simd_length(x - q - n * height))
    }

    /// Points within `spread` px of a sphere, none within 37° of its poles on x.
    func scattered(_ count: Int, center: SIMD3<Double> = .zero, radius: Double, spread: Double, seed: UInt64) -> [SIMD3<Double>] {
        var seeded = Seeded(state: seed), out: [SIMD3<Double>] = []
        while out.count < count {
            let d = SIMD3(seeded.signed(), seeded.signed(), seeded.signed())
            let length = simd_length(d)
            guard length > 0.1, length <= 1, abs(d.x / length) < 0.8 else { continue }
            out.append(center + d / length * (radius + spread * seeded.signed()))
        }
        return out
    }

    // MARK: One source

    func testPointsLandTheDepthOffASmoothSource() throws {
        let made = try ball(radius: 60)
        let equator = made.loft.point(at: SurfaceAddress(0.5, 0)).vector
        XCTAssertEqual(simd_length(equator), 60, accuracy: 1e-6, "the ball is the size it was written")
        let source = WrapSource(mesh: made.mesh, depth: 4, loft: made.loft)
        let points = scattered(200, radius: 60, spread: 10, seed: 1)
        let landed = try Landing.landed(points, on: [source])
        XCTAssertEqual(landed.count, 200)
        for (p, x) in zip(points, landed) {
            let at = off(made, x)
            XCTAssertEqual(at.height, 4, accuracy: 1e-3)
            XCTAssertLessThan(at.aside, 1e-3)
            // The ball's own rings stand a little off a true sphere between its stations.
            XCTAssertEqual(simd_length(x), 64, accuracy: 0.3)
            // The nearest place: straight in or out from where the point was.
            XCTAssertLessThan(simd_distance(simd_normalize(x), simd_normalize(p)), 0.03)
        }
    }

    func testPointsLandTheDepthOffTrianglesAlone() throws {
        let made = try ball(radius: 60)
        let landed = try Landing.landed(scattered(200, radius: 60, spread: 10, seed: 2), on: [WrapSource(mesh: made.mesh, depth: 4)])
        for x in landed { XCTAssertEqual(simd_length(x), 64, accuracy: 0.3) }
    }

    func testAPointInsideASourceLandsOutsideIt() throws {
        let made = try ball(radius: 60)
        let inside: [SIMD3<Double>] = [SIMD3(0, 30, 20), SIMD3(10, -25, 0), SIMD3(-20, 0, 40)]
        for source in [WrapSource(mesh: made.mesh, depth: 4, loft: made.loft), WrapSource(mesh: made.mesh, depth: 4)] {
            for (p, x) in zip(inside, try Landing.landed(inside, on: [source])) {
                XCTAssertEqual(simd_length(x), 64, accuracy: 0.3)
                XCTAssertGreaterThan(simd_dot(simd_normalize(x), simd_normalize(p)), 0.99, "out the way it was nearest")
            }
        }
    }

    func testADepthOfNoneLandsOnTheSurface() throws {
        let made = try ball(radius: 60)
        let landed = try Landing.landed(scattered(64, radius: 60, spread: 6, seed: 3), on: [WrapSource(mesh: made.mesh, depth: 0, loft: made.loft)])
        for x in landed {
            XCTAssertEqual(off(made, x).height, 0, accuracy: 1e-3)
        }
    }

    // MARK: Two sources

    /// Points within `spread` px of the circle two balls on x cross in, `depth` off both.
    func overCrease(_ count: Int, radius: Double, apart: Double, depth: Double, spread: Double, seed: UInt64) -> [SIMD3<Double>] {
        var seeded = Seeded(state: seed)
        let grown = radius + depth
        let ring = (grown * grown - apart * apart / 4).squareRoot()
        return (0 ..< count).map { k in
            let turn = 2 * Double.pi * Double(k) / Double(count)
            return SIMD3(apart / 2, ring * cos(turn), ring * sin(turn))
                + SIMD3(seeded.signed(), seeded.signed(), seeded.signed()) * spread / 3.0.squareRoot()
        }
    }

    /// Two balls on x that cross, and points over their crease: each lands `depth` off both.
    func landOverCrease(radius: Double, apart: Double, depth: Double, spread: Double, count: Int) throws {
        let a = try ball(radius: radius), b = try ball(center: SIMD3(apart, 0, 0), radius: radius)
        let sources = [WrapSource(mesh: a.mesh, depth: depth, loft: a.loft), WrapSource(mesh: b.mesh, depth: depth, loft: b.loft)]
        let points = overCrease(count, radius: radius, apart: apart, depth: depth, spread: spread, seed: 4)
        let landed = try Landing.landed(points, on: sources)
        var onBoth = 0
        for (p, x) in zip(points, landed) {
            let fromA = off(a, x).height
            let fromB = off(b, x).height
            // On one cover and outside the other, or on the line where they meet.
            XCTAssertGreaterThan(fromA, depth - 1e-2)
            XCTAssertGreaterThan(fromB, depth - 1e-2)
            XCTAssertEqual(min(fromA, fromB), depth, accuracy: 1e-2)
            XCTAssertLessThan(simd_distance(p, x), 2 * spread + 0.1, "it lands near where it was")
            if abs(fromA - depth) < 1e-2, abs(fromB - depth) < 1e-2 { onBoth += 1 }
        }
        XCTAssertGreaterThan(onBoth, count / 16, "some of them stood over the crease itself")
        // A point on the crease's own side of both covers lands the depth off both.
        let grown = radius + depth
        let deep = SIMD3(apart / 2, 0, (grown * grown - apart * apart / 4).squareRoot() - 1)
        let x = try Landing.landed([deep], on: sources)[0]
        XCTAssertEqual(off(a, x).height, depth, accuracy: 1e-2)
        XCTAssertEqual(off(b, x).height, depth, accuracy: 1e-2)
    }

    func testAPointOverACreaseLandsTheDepthOffBoth() throws {
        try landOverCrease(radius: 60, apart: 70, depth: 5, spread: 3, count: 48)
    }

    /// Two balls of radius 100 whose centers stand 35 apart meet at about 20°, where hopping from one cover to the
    /// other closes too slowly to land a point in sixteen moves.
    func testAShallowCreaseRefusesNothing() throws {
        try landOverCrease(radius: 100, apart: 35, depth: 5, spread: 4, count: 64)
    }

    /// Two sheets back to back: no place is outside both, so a point between them has nowhere to land.
    func testAPointThatClearsNoSourceIsRefused() throws {
        func sheet(z: Double, facingNear: Bool) -> WrapSource {
            let corners: [SIMD3<Double>] = [SIMD3(-50, -50, z), SIMD3(50, -50, z), SIMD3(50, 50, z), SIMD3(-50, 50, z)]
            return WrapSource(positions: corners, indices: facingNear ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2], depth: 0)
        }
        let sources = [sheet(z: 0, facingNear: false), sheet(z: 10, facingNear: true)]
        XCTAssertEqual(try Landing.landed([SIMD3(0, 0, -3)], on: [sources[0]])[0].z, 0, accuracy: 1e-9, "on one sheet alone it lands")
        XCTAssertThrowsError(try Landing.landed([SIMD3(5, 5, 4), SIMD3(0, 0, 20)], on: sources)) { error in
            guard let refusal = error as? Landing.Refusal else { return XCTFail("\(error)") }
            XCTAssertEqual(refusal.point, 0, "the first of the points refused")
            XCTAssertEqual(refusal.first, 0)
            XCTAssertEqual(refusal.second, 1)
            XCTAssertEqual(refusal.inside, 10, accuracy: 1e-9)
            XCTAssertTrue(refusal.description.contains("sources 0 and 1"), refusal.description)
        }
        XCTAssertThrowsError(try Landing.landed([.zero], on: []))
        XCTAssertThrowsError(try Landing.landed([.zero], on: [WrapSource(positions: [], indices: [], depth: 0)]))
    }

    // MARK: Nearest

    func testNearestEqualsAWalkOfEveryTriangle() throws {
        let mesh = try ball(radius: 40, within: 1).mesh
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            func p(_ k: Int) -> SIMD3<Double> { SIMD3<Double>(mesh.positions[Int(mesh.indices[t + k])]) }
            triangles.append((p(0), p(1), p(2)))
        }
        XCTAssertGreaterThan(triangles.count, 500)
        XCTAssertNil(MeshRays(triangles: []).nearest(to: .zero))
        var seeded = Seeded(state: 5)
        for rays in [MeshRays(triangles: triangles), MeshRays(triangles: triangles, grown: 3)] {
            for k in 0 ..< 200 {
                // Inside, near and far outside the grid.
                let reach: Double = k % 3 == 0 ? 30 : k % 3 == 1 ? 60 : 400
                let p = SIMD3(seeded.signed(), seeded.signed(), seeded.signed()) * reach
                var brute = Double.infinity, owner = -1
                for (i, t) in triangles.enumerated() {
                    let d = simd_distance(p, MeshRays.closest(to: p, t.0, t.1, t.2))
                    if d < brute { brute = d; owner = i }
                }
                let found = try XCTUnwrap(rays.nearest(to: p))
                XCTAssertEqual(found.distance, brute)
                XCTAssertEqual(found.triangle, owner)
                XCTAssertEqual(simd_distance(found.point, p), brute, accuracy: 1e-12)
            }
        }
    }

    // MARK: Cost and the cache

    func testLandingOnAFineSourceIsCheap() throws {
        // A sphere of 100,000 triangles and more, wound to face out.
        let rings = 225, around = 450, radius = 80.0
        var positions: [SIMD3<Double>] = [], indices: [UInt32] = []
        for i in 0 ... rings {
            let polar = Double.pi * Double(i) / Double(rings)
            for j in 0 ..< around {
                let azimuth = 2 * Double.pi * Double(j) / Double(around)
                positions.append(radius * SIMD3(sin(polar) * cos(azimuth), cos(polar), sin(polar) * sin(azimuth)))
            }
        }
        func v(_ i: Int, _ j: Int) -> UInt32 { UInt32(i * around + j % around) }
        for i in 0 ..< rings {
            for j in 0 ..< around {
                if i > 0 { indices += [v(i, j), v(i, j + 1), v(i + 1, j)] }
                if i < rings - 1 { indices += [v(i + 1, j), v(i, j + 1), v(i + 1, j + 1)] }
            }
        }
        XCTAssertGreaterThanOrEqual(indices.count / 3, 100_000)
        let points = scattered(256, radius: radius, spread: 6, seed: 6)
        let (landed, seconds) = try cpuSeconds { try Landing.landed(points, on: [WrapSource(positions: positions, indices: indices, depth: 2)]) }
        for x in landed { XCTAssertEqual(simd_length(x), radius + 2, accuracy: 0.02) }
        // A few hundredths of a second alone; the bound guards against a cost that grows by its order.
        XCTAssertLessThan(seconds, 1, "building and landing took \(seconds) s of processor time")
    }

    func testOneKeyIsLandedOnce() throws {
        let cache = SurfaceCache()
        let made = try ball(radius: 30)
        let sources = [WrapSource(mesh: made.mesh, depth: 2, loft: made.loft)]
        let points = scattered(32, radius: 30, spread: 4, seed: 7)
        let key = LandingKey(points: points, sources: sources)
        let first = try cache.landing(for: key) { sources }
        let second = try cache.landing(for: LandingKey(points: points, sources: sources)) { XCTFail("a kept landing reads no sources"); return sources }
        XCTAssertEqual(first, second)
        XCTAssertEqual(cache.made, 1)
        var moved = points
        moved[5].x += 0.5
        XCTAssertNotEqual(key, LandingKey(points: moved, sources: sources))
        XCTAssertNotEqual(key, LandingKey(points: points, sources: [WrapSource(mesh: made.mesh, depth: 3, loft: made.loft)]))
        XCTAssertNotEqual(key, LandingKey(points: points, sources: [WrapSource(mesh: made.mesh, depth: 2)]), "read by its triangles, it is another landing")
        _ = try cache.landing(for: LandingKey(points: moved, sources: sources)) { sources }
        XCTAssertEqual(cache.made, 2)
    }
}
