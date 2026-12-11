import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// Art lifted onto a surface with relief (`SurfaceArt.lift` through `SurfaceArt.Relieved`): it stands where the loft's
/// own point and normal put it, read from a lattice of the rings and each relief's height, and its cut costs what its
/// triangles do at any size. Before, a place over relief cost twenty-five places of the rings: over a round pit near
/// a loft's closed end a disc took over six seconds to lift at three sizes, and at the skull's close-up never
/// finished.
final class ArtOverReliefTests: XCTestCase {
    /// A blunt form closed to a point at its far end, 180 px long, with the reliefs given.
    func nose(_ reliefs: [ReliefSpec] = []) throws -> Loft {
        let rings: [(Double, Double, Double)] = [(0, 36, 30), (0.3, 50, 44), (0.6, 78, 70), (0.82, 96, 84), (0.93, 80, 66), (0.98, 44, 36), (1, 0, 0)]
        return try Loft(LoftSpec(axis: [Point3(0, 90, -30), Point3(0, 10, 10), Point3(0, -70, 50)],
                                 stations: rings.map { LoftSpec.Station(at: $0.0, ring: .ellipse(w: $0.1, d: $0.2)) },
                                 around: 32, steps: 8, reliefs: reliefs))
    }

    func ellipse(_ w: Double, _ h: Double) -> CGPath { CGPath(ellipseIn: CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h), transform: nil) }

    /// A disc `w` by `h` px across its halves, as a fan of 48 triangles about its middle.
    func disc(_ w: Float, _ h: Float) -> [SIMD2<Float>] {
        var out: [SIMD2<Float>] = []
        for k in 0 ..< 48 {
            let a = Float(k) / 48 * 2 * .pi, b = Float(k + 1) / 48 * 2 * .pi
            out += [SIMD2(0, 0), SIMD2(w * cos(a), h * sin(a)), SIMD2(w * cos(b), h * sin(b))]
        }
        return out
    }

    /// How `art`'s corners stand by `loft`'s own point and normal at their addresses: how far the worst is from
    /// standing a lift off the surface's point, and the share that stand off it within 25° of the loft's normal
    /// there.
    func standing(_ art: SurfaceMesh, on loft: Loft) -> (off: Double, along: Double) {
        var off = 0.0, along = 0
        for (i, p) in art.positions.enumerated() {
            let (point, normal) = loft.pointAndNormal(at: SurfaceAddress(Double(art.addresses[i].x), Double(art.addresses[i].y)))
            let out = SIMD3<Double>(p) - point
            off = max(off, abs(simd_length(out) - SurfaceArt.lift))
            if simd_dot(simd_normalize(out), normal) > cos(25 * Double.pi / 180) { along += 1 }
        }
        return (off, Double(along) / Double(max(art.positions.count, 1)))
    }

    func testArtOverATaperedPlateauStandsWhereTheLoftPutsIt() throws {
        // Mid-form, clear of both ends, so the rings are read from the lattice.
        let home = SurfaceAddress(0.6, 40)
        let loft = try nose([ReliefSpec(address: home, region: ReliefSpec.area(ellipse(10, 14)), rise: 5, edge: .taper, lip: 6, tolerance: 0.25)])
        let art = SurfaceArt.lift(triangles: disc(14, 18), loft: loft, at: home, tolerance: 1.0 / 16)
        XCTAssertGreaterThan(art.positions.count, 200)
        // The surface under a corner is a blend of the rings sixteen px of the picture apart, a hundredth of a px off.
        let stands = standing(art, on: loft)
        XCTAssertLessThan(stands.off, 0.01)
        XCTAssertGreaterThan(stands.along, 0.95)
    }

    func testArtOverAPitAtTheClosedEndStandsWhereTheLoftPutsIt() throws {
        // By the form's blunt point the rings turn in a few px, so a lattice is laid closer or not read at all.
        let home = SurfaceAddress(0.95, 126)
        let loft = try nose([ReliefSpec(address: home, region: ReliefSpec.area(ellipse(6, 9)), rise: -6, edge: .taper, lip: 3.6, tolerance: 0.25)])
        let art = SurfaceArt.lift(triangles: disc(7.25, 10.9), loft: loft, at: home, tolerance: 1.0 / 16)
        XCTAssertGreaterThan(art.positions.count, 200)
        let stands = standing(art, on: loft)
        XCTAssertLessThan(stands.off, 0.01)
        XCTAssertGreaterThan(stands.along, 0.9)
    }

    func testACutOverARoundPitComesToRestAtAnySize() throws {
        let home = SurfaceAddress(0.95, 126)
        let loft = try nose([ReliefSpec(address: home, region: ReliefSpec.area(ellipse(6, 9)), rise: -6, edge: .round, lip: 3.6, tolerance: 0.25)])
        let triangles = disc(7.25, 10.9)
        var counts: [Int] = []
        let (_, seconds) = cpuSeconds {
            for step in [4.0, 8, 16] { counts.append(SurfaceArt.lift(triangles: triangles, loft: loft, at: home, tolerance: 0.25 / step).indices.count / 3) }
        }
        // A round fall leaves its free edge upright, which no piece holds but the shortest, so the cut goes as fine as
        // it goes along that edge and as its curve needs elsewhere: about three times the triangles each time the size
        // doubles, 193,000 at sixteen.
        XCTAssertLessThan(Double(counts[1]), 3.6 * Double(counts[0]), "\(counts)")
        XCTAssertLessThan(Double(counts[2]), 3.6 * Double(counts[1]), "\(counts)")
        XCTAssertLessThan(counts[2], 300_000, "\(counts)")
        // The three lifts take about 1.2 s of processor time alone in the tests' build and took over 6 s; the bound is
        // several times today's, so only a cost of a worse order fails it.
        XCTAssertLessThan(seconds, 4.5)
    }

    func testTheLatticeReadsTheSurfaceTheLoftGives() throws {
        let home = SurfaceAddress(0.6, 40)
        let loft = try nose([ReliefSpec(address: home, region: ReliefSpec.area(ellipse(10, 14)), rise: 5, edge: .round, lip: 6, tolerance: 0.25)])
        let ways = loft.flatWays(at: home)
        let relieved = SurfaceArt.Relieved(loft: loft, address: home, perDegree: ways.perDegree, perShare: ways.perShare,
                                           low: SIMD2(-20, -24), high: SIMD2(20, 24), spacing: 2, within: 1.0 / 16)
        XCTAssertFalse(relieved.points.isEmpty, "clear of both ends, the rings are read from a lattice")
        var worst = 0.0
        for j in 0 ..< 40 {
            for i in 0 ..< 40 {
                let q = SIMD2(-18 + 36 * Double(i) / 39, -22 + 44 * Double(j) / 39)
                worst = max(worst, simd_distance(relieved.point(q), loft.point(at: relieved.address(of: q)).vector))
            }
        }
        XCTAssertLessThan(worst, 0.01)
    }
}
