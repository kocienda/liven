@testable import LivenEngine
import simd
import XCTest

/// A surface written as rings in space, by numbers: a grid of points the loft passes through, with no axis.
final class FreeLoftTests: XCTestCase {
    /// A band of a sphere about the origin whose poles are on the y axis, its rings from one latitude to another,
    /// each wound so that the way round crossed with the way to the next ring points out. `reversed` winds them
    /// the other way.
    static func band(rows: Int, around: Int, radius: Double, from: Double = -50, to: Double = 50, reversed: Bool = false) -> [SIMD3<Double>] {
        var points: [SIMD3<Double>] = []
        for r in 0 ..< rows {
            let latitude = (from + (to - from) * Double(r) / Double(rows - 1)) * .pi / 180
            for c in 0 ..< around {
                let theta = (reversed ? -1 : 1) * 2 * Double.pi * Double(c) / Double(around)
                points.append(SIMD3(radius * cos(latitude) * sin(theta), radius * sin(latitude), radius * cos(latitude) * cos(theta)))
            }
        }
        return points
    }

    /// Rings about the y axis whose height turns back on itself: it rises, falls and rises again while each ring
    /// stands farther out than the one before, so the surface tucks under itself. No ring is flat or round.
    static func fold(around: Int = 48) -> (rows: Int, points: [SIMD3<Double>]) {
        let far: [Double] = [20, 24, 28, 32, 36, 40, 44, 48], high: [Double] = [0, 10, 20, 14, 8, 14, 24, 34]
        var points: [SIMD3<Double>] = []
        for r in 0 ..< far.count {
            for c in 0 ..< around {
                let theta = 2 * Double.pi * Double(c) / Double(around)
                let out = far[r] * (1 + 0.1 * cos(3 * theta))
                points.append(SIMD3(1.2 * out * sin(theta), high[r] + 1.5 * sin(2 * theta), out * cos(theta)))
            }
        }
        return (far.count, points)
    }

    static func spec(rows: Int, around: Int, _ points: [SIMD3<Double>], steps: Int = 2, rim: Double = 0) -> LoftSpec {
        LoftSpec(free: LoftSpec.Free(rows: rows, around: around, points: FreePoints(points), rim: rim), steps: steps)
    }

    /// Numbers from 0 up to 1, the same every run.
    struct Dice {
        var state: UInt64 = 0x2545_f491_4f6c_dd1d
        mutating func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 11) / Double(1 << 53)
        }
    }

    func angle(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        atan2(simd_length(simd_cross(a, b)), simd_dot(a, b)) * 180 / .pi
    }

    func testTheSurfacePassesThroughEveryWrittenPoint() throws {
        let around = 48, folded = Self.fold(around: around)
        let loft = try Loft(Self.spec(rows: folded.rows, around: around, folded.points))
        for r in 0 ..< folded.rows {
            for c in 0 ..< around {
                let at = SurfaceAddress(Double(r) / Double(folded.rows - 1), 360 * Double(c) / Double(around))
                let off = simd_distance(loft.point(at: at).vector, folded.points[r * around + c])
                XCTAssertLessThanOrEqual(off, 1e-9, "ring \(r + 1), point \(c + 1)")
            }
        }
        // Two rings are joined by straight lines, and still pass through their points.
        let two = Array(folded.points[0 ..< 2 * around])
        let short = try Loft(Self.spec(rows: 2, around: around, two))
        XCTAssertLessThanOrEqual(simd_distance(short.point(at: SurfaceAddress(1, 90)).vector, two[around + around / 4]), 1e-9)
        let middle = short.point(at: SurfaceAddress(0.5, 0)).vector
        XCTAssertLessThanOrEqual(simd_distance(middle, (two[0] + two[around]) / 2), 1e-9)
    }

    func testABandOfASphereStandsOnTheSphereWithItsNormalsOut() throws {
        let radius = 40.0, rows = 12, around = 64
        let loft = try Loft(Self.spec(rows: rows, around: around, Self.band(rows: rows, around: around, radius: radius)))
        var dice = Dice(), farthest = 0.0, widest = 0.0
        for _ in 0 ..< 500 {
            let at = SurfaceAddress(dice.next(), 360 * dice.next())
            let p = loft.point(at: at).vector
            farthest = max(farthest, abs(simd_length(p) - radius))
            widest = max(widest, angle(loft.normal(at: at).vector, simd_normalize(p)))
        }
        XCTAssertLessThanOrEqual(farthest, 0.05, "px off the sphere")
        XCTAssertLessThanOrEqual(widest, 1, "degrees off the sphere's normal")
    }

    func testRingsWoundTheOtherWayFaceIn() throws {
        let rows = 12, around = 64
        let loft = try Loft(Self.spec(rows: rows, around: around, Self.band(rows: rows, around: around, radius: 40, reversed: true)))
        var dice = Dice()
        for _ in 0 ..< 50 {
            let at = SurfaceAddress(dice.next(), 360 * dice.next())
            XCTAssertLessThan(simd_dot(loft.normal(at: at).vector, simd_normalize(loft.point(at: at).vector)), -0.99)
        }
    }

    /// What rings on an axis cannot give: at one place round, a level the surface meets three times on its way out.
    func testAFoldOverhangs() throws {
        let around = 48, folded = Self.fold(around: around)
        let loft = try Loft(Self.spec(rows: folded.rows, around: around, folded.points))
        for degrees in [0.0, 100, 215] {
            let level = loft.point(at: SurfaceAddress(2.0 / 7, degrees)).vector.y - 4
            var crossings: [Double] = [], before = loft.point(at: SurfaceAddress(0, degrees)).vector.y - level
            for k in 1 ... 2000 {
                let p = loft.point(at: SurfaceAddress(Double(k) / 2000, degrees)).vector
                if (p.y - level) * before < 0 { crossings.append(simd_length(SIMD2(p.x, p.z))) }
                before = p.y - level
            }
            XCTAssertEqual(crossings.count, 3, "at \(degrees)°")
            guard crossings.count == 3 else { continue }
            XCTAssertGreaterThan(crossings[1] - crossings[0], 2, "the fold stands out past the rise under it")
            XCTAssertGreaterThan(crossings[2] - crossings[1], 2)
        }
    }

    func testTheMeshIsTheGridWithNoCap() throws {
        let around = 48, folded = Self.fold(around: around), steps = 3
        let loft = try Loft(Self.spec(rows: folded.rows, around: around, folded.points, steps: steps))
        let mesh = loft.mesh()
        let rows = (folded.rows - 1) * steps + 1
        XCTAssertEqual(mesh.indices.count / 3, 2 * around * (folded.rows - 1) * steps)
        XCTAssertEqual(mesh.positions.count, rows * around + rows, "the grid and its seam, and nothing past them")
        XCTAssertEqual(loft.gridSize.around, around)
        XCTAssertEqual(loft.gridSize.along, rows)
        XCTAssertNil(mesh.sunk)
        // Every triangle faces the way its corners' normals do.
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = Int(mesh.indices[k]), b = Int(mesh.indices[k + 1]), c = Int(mesh.indices[k + 2])
            let face = simd_cross(mesh.positions[b] - mesh.positions[a], mesh.positions[c] - mesh.positions[a])
            XCTAssertGreaterThan(simd_dot(face, mesh.normals[a] + mesh.normals[b] + mesh.normals[c]), 0, "triangle \(k / 3)")
        }
    }

    func testEqualGridsMakeEqualSpecs() throws {
        let around = 48, folded = Self.fold(around: around)
        let a = Self.spec(rows: folded.rows, around: around, folded.points), b = Self.spec(rows: folded.rows, around: around, folded.points)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.hashValue, b.hashValue)
        var moved = folded.points
        moved[100].z += 1e-6
        let c = Self.spec(rows: folded.rows, around: around, moved)
        XCTAssertNotEqual(a, c)
        XCTAssertNotEqual(a, Self.spec(rows: folded.rows, around: around, folded.points, rim: 2))
        // One cache lofts equal specs once.
        let cache = SurfaceCache()
        XCTAssertTrue(try cache.mesh(for: a).1 === cache.mesh(for: b).1)
        XCTAssertFalse(try cache.mesh(for: a).1 === cache.mesh(for: c).1)
    }

    func testWhatIsRefused() throws {
        let around = 16, good = Self.band(rows: 4, around: around, radius: 20)
        func free(rows: Int = 4, around: Int = 16, _ points: [SIMD3<Double>], rim: Double = 0, drawn: Int? = nil, steps: Int = 2) -> LoftSpec {
            LoftSpec(free: LoftSpec.Free(rows: rows, around: around, points: FreePoints(points), rim: rim), around: drawn, steps: steps)
        }
        var broken = good
        broken[around + 3].y = .nan
        var pinched = good
        for c in 0 ..< around { pinched[2 * around + c] = SIMD3(1, 2, 3) }
        let large = Self.band(rows: 128, around: 256, radius: 200)
        let cases: [(LoftSpec, String)] = [
            (free(rows: 1, Array(good[0 ..< around])), "needs 2 to 128 rings, and has 1"),
            (free(rows: 129, good), "needs 2 to 128 rings"),
            (free(rows: 4, around: 7, Array(good[0 ..< 28])), "needs 8 to 256 points round each ring, and has 7"),
            (free(rows: 5, good), "needs 80 points, and has 64"),
            (free(broken), "point 4 of ring 2"),
            (free(pinched), "ring 3 is a single point"),
            (free(good, rim: -1), "rim of 0 or more"),
            (free(good, rim: .infinity), "rim of 0 or more"),
            (free(good, drawn: 4), "around must be from 8 to 256"),
            (free(good, steps: 0), "steps must be from 1 to 64"),
            (free(rows: 128, around: 256, large, steps: 3), "more than 65536"),
        ]
        for (spec, words) in cases {
            XCTAssertThrowsError(try Loft(spec), words) { error in
                XCTAssertTrue("\(error)".contains(words), "\(error) should say \(words)")
            }
        }
        XCTAssertNoThrow(try Loft(free(rows: 128, around: 256, large, steps: 2)))
    }

    /// Every reader of a loft's axis answers for a surface that has none.
    func testEveryReaderAnswers() throws {
        let around = 48, folded = Self.fold(around: around)
        let loft = try Loft(Self.spec(rows: folded.rows, around: around, folded.points))
        var dice = Dice()
        func finite(_ v: SIMD3<Double>) -> Bool { v.x.isFinite && v.y.isFinite && v.z.isFinite }
        var places = [SurfaceAddress(0, 0), SurfaceAddress(1, 0), SurfaceAddress(0, 359.9), SurfaceAddress(1, 720), SurfaceAddress(-1, -30), SurfaceAddress(2, 45)]
        for _ in 0 ..< 60 { places.append(SurfaceAddress(dice.next(), 360 * dice.next())) }
        for at in places {
            let p = loft.point(at: at).vector, n = loft.normal(at: at).vector
            XCTAssertTrue(finite(p) && finite(n), "\(at)")
            XCTAssertEqual(simd_length(n), 1, accuracy: 1e-9)
            let both = loft.pointAndNormal(at: at)
            XCTAssertLessThanOrEqual(simd_distance(both.point, p), 1e-9)
            XCTAssertLessThanOrEqual(simd_distance(both.normal, n), 1e-9)
            XCTAssertEqual(simd_length(loft.paintedNormal(at: at).vector), 1, accuracy: 1e-9)
            XCTAssertLessThan(angle(loft.ringedNormal(at: at), n), 1e-6)
            let ways = loft.tangents(at: at)
            XCTAssertGreaterThan(ways.perDegree, 0)
            XCTAssertGreaterThan(ways.perShare, 0)
            XCTAssertEqual(simd_dot(ways.around.vector, n), 0, accuracy: 1e-6)
            XCTAssertEqual(simd_dot(ways.along.vector, n), 0, accuracy: 1e-6)
            let flat = loft.flatWays(at: at)
            XCTAssertEqual(flat.perDegree, ways.perDegree, accuracy: 1e-9)
            XCTAssertEqual(flat.perShare, ways.perShare, accuracy: 1e-9)
            XCTAssertGreaterThan(loft.gridStep(at: at), 0)
            let frame = loft.frame(at: at)
            XCTAssertLessThanOrEqual(simd_distance(frame.moved(Point3(0, 0, 0)).vector, p), 1e-9)
            XCTAssertLessThanOrEqual(simd_distance(frame.applied(to: Direction3(0, 0, 1)).vector, n), 1e-9)
        }
        // The painted normal is the grid's, so at a vertex of the grid it is the surface's own.
        for (k, at) in loft.gridAddresses.enumerated() where k % 7 == 0 {
            XCTAssertLessThan(angle(loft.paintedNormal(at: at).vector, loft.normal(at: at).vector), 1e-4, "\(at)")
        }
        // A point lifted off the surface is found again from an address a few px from it.
        for _ in 0 ..< 20 {
            let at = SurfaceAddress(0.1 + 0.8 * dice.next(), 360 * dice.next())
            let off = loft.point(at: at).vector + 0.5 * loft.normal(at: at).vector
            let found = loft.nearestAddress(to: off, from: SurfaceAddress(at.along + 0.01, at.around + 2))
            XCTAssertLessThanOrEqual(simd_distance(loft.point(at: found).vector, loft.point(at: at).vector), 0.25)
        }
        XCTAssertEqual(loft.share(atAxisPoint: 0), 0)
        XCTAssertEqual(loft.share(atAxisPoint: 7), 1)
        XCTAssertEqual(loft.share(atAxisPoint: 99), 1)
        XCTAssertEqual(loft.share(atAxisPoint: 2), 2.0 / 7, accuracy: 1e-12)
        let own = loft.sampling(within: 0)
        XCTAssertEqual(own.around, around)
        XCTAssertEqual(own.steps, 2)
        XCTAssertEqual(own.each, [Int](repeating: 2, count: folded.rows - 1))
        let sized = loft.sampling(within: 0.25)
        XCTAssertEqual(sized.each.count, folded.rows - 1)
        XCTAssertGreaterThanOrEqual(sized.around, around)
        XCTAssertTrue(loft.bounds.max.vector.y > 30 && loft.bounds.min.vector.y < 1)
        XCTAssertGreaterThan(loft.finestStep, 0)
        XCTAssertGreaterThan(loft.heldBytes, 0)
        XCTAssertGreaterThan(SurfaceCache.bytes(of: loft.spec), folded.points.count * MemoryLayout<SIMD3<Double>>.stride)
    }

    /// A surface shaded into another reads the other by its grid, and a surface of rings in space buries none of it.
    func testAFreeSurfaceIsShadedIntoAnother() throws {
        let rows = 12, around = 64
        let ball = try Loft(Self.spec(rows: rows, around: around, Self.band(rows: rows, around: around, radius: 40)))
        var other = Self.spec(rows: rows, around: around, Self.band(rows: rows, around: around, radius: 40).map { $0 + SIMD3(30, 0, 0) })
        let plain = try Loft(other).mesh()
        other.joins = [LoftSpec.Join(reach: 6, share: 1, host: ball)]
        let joined = try Loft(other).mesh()
        XCTAssertEqual(plain.positions, joined.positions)
        XCTAssertNotEqual(plain.normals, joined.normals)
    }
}
