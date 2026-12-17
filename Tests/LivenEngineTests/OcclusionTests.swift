import XCTest
import simd
@testable import LivenEngine

/// Occlusion baked per vertex, held by numbers: the ray set, a ball alone and a ball resting in a bowl.
final class OcclusionTests: XCTestCase {
    typealias Triangle = (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)

    /// A grid of points on a sphere between two polar angles (0 at +y), with the triangles between them.
    func band(center: SIMD3<Double>, radius: Double, from: Double, to: Double, rings: Int, around: Int)
        -> (points: [SIMD3<Double>], triangles: [Triangle]) {
        func point(_ i: Int, _ j: Int) -> SIMD3<Double> {
            let polar = from + (to - from) * Double(i) / Double(rings)
            let azimuth = 2 * Double.pi * Double(j) / Double(around)
            return center + radius * SIMD3(sin(polar) * cos(azimuth), cos(polar), sin(polar) * sin(azimuth))
        }
        var points: [SIMD3<Double>] = [], triangles: [Triangle] = []
        for i in 0 ... rings { for j in 0 ..< around { points.append(point(i, j)) } }
        for i in 0 ..< rings {
            for j in 0 ..< around {
                let a = point(i, j), b = point(i + 1, j), c = point(i + 1, j + 1), d = point(i, j + 1)
                triangles.append((a, b, d))
                triangles.append((b, c, d))
            }
        }
        return (points, triangles)
    }

    func testTheRaySetIsCosineWeightedOverTheHemisphere() {
        let set = Occlusion.directions(256)
        XCTAssertEqual(set.count, 256)
        for d in set {
            XCTAssertEqual(simd_length(d), 1, accuracy: 1e-12)
            XCTAssertGreaterThan(d.z, 0)
        }
        // Cosine-weighted, the mean height of a direction is two thirds.
        XCTAssertEqual(set.map(\.z).reduce(0, +) / 256, 2.0 / 3, accuracy: 0.005)
        let mean = set.reduce(SIMD3<Double>.zero, +) / 256
        XCTAssertEqual(mean.x, 0, accuracy: 0.01)
        XCTAssertEqual(mean.y, 0, accuracy: 0.01)
        XCTAssertEqual(Occlusion.directions(16), Occlusion.directions(16))
    }

    func testABallAloneEscapesEverywhere() {
        let ball = band(center: .zero, radius: 50, from: 0, to: .pi, rings: 24, around: 48)
        let caster = MeshRays(triangles: ball.triangles)
        let open = Occlusion.open(positions: ball.points, normals: ball.points.map { $0 / 50 }, against: caster,
                                  reach: 60)
        XCTAssertEqual(open.count, ball.points.count)
        XCTAssertEqual(open.min(), 1)
    }

    func testABallInABowlIsClosedAtItsFoot() {
        let bowl = band(center: .zero, radius: 120, from: .pi / 2, to: .pi, rings: 16, around: 48)
        let center = SIMD3<Double>(0, -68, 0)
        let ball = band(center: center, radius: 50, from: 0, to: .pi, rings: 24, around: 48)
        let caster = MeshRays(triangles: bowl.triangles + ball.triangles)
        let normals = ball.points.map { ($0 - center) / 50 }
        let open = Occlusion.open(positions: ball.points, normals: normals, against: caster, reach: 60)
        func share(nearest y: Double) -> Float {
            let i = ball.points.indices.min { abs(ball.points[$0].y - y) < abs(ball.points[$1].y - y) }!
            return open[i]
        }
        let top = share(nearest: center.y + 50), foot = share(nearest: center.y - 50)
        XCTAssertEqual(top, 1)
        XCTAssertLessThan(foot, 0.25)
        // Open grows from the foot up: the mean share of each ring rises toward the crown.
        var rings: [Float] = []
        for i in 0 ... 24 {
            let row = open[i * 48 ..< (i + 1) * 48]
            rings.append(row.reduce(0, +) / Float(row.count))
        }
        XCTAssertLessThan(rings[24], rings[12])
        XCTAssertLessThan(rings[12], rings[0] + 1e-6)
        // The same cast twice gives the same floats.
        XCTAssertEqual(open, Occlusion.open(positions: ball.points, normals: normals, against: caster, reach: 60))
    }

    func testARayCrossesAClosedBallTwiceFromOutsideAndOnceFromInside() {
        let ball = band(center: .zero, radius: 50, from: 0, to: .pi, rings: 24, around: 48)
        let caster = MeshRays(triangles: ball.triangles)
        for way in Occlusion.probes {
            let inside = caster.crossings(Ray(from: Point3(SIMD3(3, -2, 1)), along: Direction3(way))!)
            XCTAssertEqual(inside.count, 1, "from inside, \(way)")
            let outside = caster.crossings(Ray(from: Point3(-way * 200), along: Direction3(way))!)
            XCTAssertEqual(outside.count, 2, "from outside, \(way)")
            XCTAssertEqual(caster.crossings(Ray(from: Point3(way * 200), along: Direction3(way))!).count, 0, "beyond, \(way)")
        }
    }

    /// A small ball pushed half into a large one: its vertices inside the large ball are buried and read open, where
    /// cast alone they read wholly closed; those outside are cast as before. An open bowl buries nothing.
    func testAVertexBuriedInAnotherClosedSourceIsOpen() {
        let large = band(center: .zero, radius: 60, from: 0, to: .pi, rings: 24, around: 48)
        let bead = band(center: SIMD3(0, 0, 60), radius: 20, from: 0, to: .pi, rings: 16, around: 32)
        let caster = MeshRays(triangles: bead.triangles + large.triangles)
        let sourceOf = [Int32](repeating: 0, count: bead.triangles.count) + [Int32](repeating: 1, count: large.triangles.count)
        let normals = bead.points.map { ($0 - SIMD3(0, 0, 60)) / 20 }
        let plain = Occlusion.open(positions: bead.points, normals: normals, against: caster, reach: 30)
        let sourced = Occlusion.open(positions: bead.points, normals: normals, against: caster, reach: 30, sourceOf: sourceOf, own: 0)
        var buried: [Float] = []
        for (i, p) in bead.points.enumerated() {
            if simd_length(p) < 57 {
                buried.append(plain[i])
                XCTAssertEqual(sourced[i], 1, "vertex \(i) inside, read buried, is open")
            } else if simd_length(p) > 63 {
                XCTAssertEqual(sourced[i], plain[i], "vertex \(i) outside is cast as before")
            }
        }
        XCTAssertGreaterThan(buried.count, 50)
        XCTAssertLessThan(buried.reduce(0, +) / Float(buried.count), 0.9, "cast alone, the inside reads closed in part")

        // The ball in the open bowl: nothing of the bowl holds the ball's foot in every way, so it stays closed.
        let bowl = band(center: .zero, radius: 120, from: .pi / 2, to: .pi, rings: 16, around: 48)
        let center = SIMD3<Double>(0, -68, 0)
        let ball = band(center: center, radius: 50, from: 0, to: .pi, rings: 24, around: 48)
        let inBowl = MeshRays(triangles: bowl.triangles + ball.triangles)
        let owners = [Int32](repeating: 0, count: bowl.triangles.count) + [Int32](repeating: 1, count: ball.triangles.count)
        let ballNormals = ball.points.map { ($0 - center) / 50 }
        XCTAssertEqual(Occlusion.open(positions: ball.points, normals: ballNormals, against: inBowl, reach: 60, sourceOf: owners, own: 1),
                       Occlusion.open(positions: ball.points, normals: ballNormals, against: inBowl, reach: 60))
    }

    /// A gap closed by a surface gives back that surface's bounce: a vertex 2 px under a wide plate, nearly wholly
    /// closed, keeps a share of its light near the plate's albedo times `bounce` where the plate is bright, as a lid's
    /// margin does against its eyeball, and stays dark where the plate is dark; with no albedos it is cast as before.
    /// A recess half open, its walls bright, is lifted but still darker than open.
    func testAGapClosedByABrightSurfaceIsLitByItsBounce() {
        func plate(_ z: Double, _ size: Double) -> [Triangle] {
            let a = SIMD3(-size, -size, z), b = SIMD3(size, -size, z), c = SIMD3(size, size, z), d = SIMD3(-size, size, z)
            return [(a, b, c), (a, c, d)]
        }
        let floor = plate(0, 200), cap = plate(2, 200)
        let caster = MeshRays(triangles: floor + cap)
        let owners: [Int32] = [0, 0, 1, 1]
        func share(_ albedo: Double?) -> Float {
            Occlusion.open(positions: [.zero], normals: [SIMD3(0, 0, 1)], against: caster, reach: 16,
                           sourceOf: owners, own: 0, albedos: albedo.map { [0.5, $0] })[0]
        }
        XCTAssertEqual(share(nil), 0, "cast bare, the gap is wholly closed")
        let bright = share(0.8), dark = share(0.04)
        XCTAssertGreaterThan(bright, 0.4, "a gap closed by a bright surface is lit by its bounce")
        XCTAssertEqual(Double(bright), 0.8 * Occlusion.bounce, accuracy: 0.01)
        XCTAssertLessThan(dark, 0.05, "a gap closed by a dark surface stays dark")

        // A ball in a bowl: its foot is lifted by the bowl's bounce, and still darker than its open crown.
        let bowl = band(center: .zero, radius: 120, from: .pi / 2, to: .pi, rings: 16, around: 48)
        let center = SIMD3<Double>(0, -68, 0)
        let ball = band(center: center, radius: 50, from: 0, to: .pi, rings: 24, around: 48)
        let inBowl = MeshRays(triangles: bowl.triangles + ball.triangles)
        let sources = [Int32](repeating: 0, count: bowl.triangles.count) + [Int32](repeating: 1, count: ball.triangles.count)
        let normals = ball.points.map { ($0 - center) / 50 }
        let plain = Occlusion.open(positions: ball.points, normals: normals, against: inBowl, reach: 60, sourceOf: sources, own: 1)
        let lifted = Occlusion.open(positions: ball.points, normals: normals, against: inBowl, reach: 60, sourceOf: sources,
                                    own: 1, albedos: [0.8, 0.8])
        let foot = ball.points.indices.min { ball.points[$0].y < ball.points[$1].y }!
        XCTAssertGreaterThan(lifted[foot], plain[foot], "the foot is lifted by the bowl's bounce")
        XCTAssertLessThan(lifted[foot], 0.75, "and still darkened")
        for i in ball.points.indices { XCTAssertGreaterThanOrEqual(lifted[i], plain[i], "vertex \(i): a bounce darkens nothing") }
    }

    func testNoReachOrNoNormalIsOpen() {
        let ball = band(center: .zero, radius: 50, from: 0, to: .pi, rings: 8, around: 16)
        let caster = MeshRays(triangles: ball.triangles)
        XCTAssertEqual(Occlusion.open(positions: [.zero], normals: [SIMD3(0, 1, 0)], against: caster, reach: 0), [1])
        XCTAssertEqual(Occlusion.open(positions: [.zero], normals: [.zero], against: caster, reach: 60), [1])
        // From the middle of the ball every ray meets its inside.
        XCTAssertEqual(Occlusion.open(positions: [.zero], normals: [SIMD3(0, 1, 0)], against: caster, reach: 60), [0])
    }

    /// Art a quarter px over a host takes the host's open share at the point under each of its vertices, blended across
    /// the host's triangle there; art over a host with none is left as it is.
    func testArtTakesItsHostsShares() throws {
        let up = SIMD3<Float>(0, 0, 1)
        let corners: [SIMD3<Float>] = [SIMD3(0, 0, 0), SIMD3(100, 0, 0), SIMD3(100, 100, 0), SIMD3(0, 100, 0)]
        let host = SurfaceMesh(positions: corners, normals: Array(repeating: up, count: 4), indices: [0, 1, 2, 0, 2, 3],
                               openShare: [0, 1, 1, 0])
        let art = SurfaceMesh(positions: [SIMD3(0, 50, 0.25), SIMD3(50, 50, 0.25), SIMD3(100, 50, 0.25), SIMD3(25, 75, 0.25)],
                              normals: Array(repeating: up, count: 4), indices: [0, 1, 3, 1, 2, 3])
        let carried = Occlusion.carried(onto: art, from: host)
        let shares = try XCTUnwrap(carried.openShare)
        XCTAssertEqual(shares[0], 0, accuracy: 1e-5)
        XCTAssertEqual(shares[1], 0.5, accuracy: 1e-5)
        XCTAssertEqual(shares[2], 1, accuracy: 1e-5)
        XCTAssertEqual(shares[3], 0.25, accuracy: 1e-5)
        XCTAssertTrue(Occlusion.carried(onto: art, from: host) === carried, "made once for an art and its host")
        let bare = SurfaceMesh(positions: corners, normals: Array(repeating: up, count: 4), indices: [0, 1, 2, 0, 2, 3])
        XCTAssertTrue(Occlusion.carried(onto: art, from: bare) === art)
    }
}
