import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// A relief by numbers: a region or a line of a loft's own surface stood out or in along the rings' normal, its
/// heights adding, what lies on the surface following it, and the surface outside every relief the rings' exactly.
final class ReliefTests: XCTestCase {
    /// A cylinder of radius 50 up the y axis, 100 long, open at both ends, with the reliefs given.
    func cylinder(_ reliefs: [ReliefSpec] = []) throws -> Loft {
        try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                          stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                          around: 48, steps: 8, reliefs: reliefs))
    }

    func square(_ half: Double) -> CGPath { CGPath(rect: CGRect(x: -half, y: -half, width: 2 * half, height: 2 * half), transform: nil) }

    func area(_ path: CGPath, rise: Double, edge: ShellSpec.Edge = .wall, at address: SurfaceAddress = SurfaceAddress(0.5, 0)) -> ReliefSpec {
        ReliefSpec(address: address, region: ReliefSpec.area(path), rise: rise, edge: edge, tolerance: 0.25)
    }

    func fromAxis(_ p: Point3) -> Double { hypot(p.vector.x, p.vector.z) }

    /// A taper fall is cut into its host's grid along its free edge and the line where it comes to its full rise, so no
    /// triangle has a corner on either side of either: a crossing is placed by the level interpolated along its edge,
    /// so it stands within a hair of its line. A round fall is laid as it was, with no vertex past the grid's own.
    func testATaperFallIsCreasedAtItsFreeEdgeAndFullRise() throws {
        let disc = CGPath(ellipseIn: CGRect(x: -30, y: -30, width: 60, height: 60), transform: nil)
        let taper = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(disc), rise: 3, edge: .taper, lip: 4, tolerance: 0.05)
        func fine(_ reliefs: [ReliefSpec]) throws -> Loft {
            try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                              stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                              around: 192, steps: 64, reliefs: reliefs))
        }
        let loft = try fine([taper]), bare = try fine([])
        let height = try SurfaceHeight(relief: taper, on: bare)
        let mesh = loft.mesh()
        XCTAssertFalse(try XCTUnwrap(loft.laid()?.crease).range.isEmpty)
        func distance(_ v: UInt32) -> Double {
            let a = mesh.addresses[Int(v)]
            return height.edgeDistance(at: SurfaceAddress(Double(a.x), Double(a.y)), near: .infinity).distance
        }
        var straddling = [0, 0], worst = 0.0
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let d = (0 ..< 3).map { distance(mesh.indices[k + $0]) }
            for (j, level) in [0.0, taper.lip].enumerated() {
                let above = d.max()! - level, below = level - d.min()!
                if above > 0, below > 0 { worst = max(worst, min(above, below)) }
                if above > 0.01, below > 0.01 { straddling[j] += 1 }
            }
        }
        XCTAssertEqual(straddling, [0, 0], "triangles with corners on both sides of the free edge, and of the full-rise line")
        var round = taper
        round.edge = .round
        let rounded = try fine([round])
        XCTAssertEqual(rounded.mesh().positions.count, bare.mesh().positions.count, "a round fall adds no vertex")
        XCTAssertNil(rounded.laid()?.crease)
    }

    func testAPlateauStandsItsRiseOutAndTheRestIsTheCylinder() throws {
        let loft = try cylinder([area(square(20), rise: 3)])
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.5, 0))), 53, accuracy: 1e-6, "the middle of the plateau")
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.6, 10))), 53, accuracy: 1e-6, "inside it, 10 px down and 8.7 px round")
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.5, 180))), 50, accuracy: 1e-9, "the far side")
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.9, 0))), 50, accuracy: 1e-9, "past its top")
    }

    func testASunkRegionStandsInsideTheCylinder() throws {
        let loft = try cylinder([area(square(20), rise: -2)])
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.5, 0))), 48, accuracy: 1e-6)
    }

    func testTheHeightsOfReliefsAdd() throws {
        let loft = try cylinder([area(square(20), rise: 2), area(square(10), rise: 3)])
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.5, 0))), 55, accuracy: 1e-6, "inside both")
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.35, 0))), 52, accuracy: 1e-6, "inside the larger alone")
    }

    func testARidgeRisesOverItsLineAndFallsToNothingAtHalfItsWidth() throws {
        let line = CGMutablePath()
        line.move(to: CGPoint(x: -20, y: 0))
        line.addLine(to: CGPoint(x: 20, y: 0))
        let ridge = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.line(line, width: 6), rise: 2, edge: .round, tolerance: 0.25)
        XCTAssertEqual(ridge.lip, 3, "a line's lip is half its width unless written")
        let loft = try cylinder([ridge])
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.5, 0))), 52, accuracy: 1e-6, "on the line")
        // 1.5 px off the line, halfway down its lip: a quarter circle there stands at the root of 3/4 of the rise.
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.485, 0))), 50 + 2 * (0.75).squareRoot(), accuracy: 1e-6, "half the lip off it")
        XCTAssertEqual(fromAxis(loft.point(at: SurfaceAddress(0.46, 0))), 50, accuracy: 1e-9, "past half its width")
        // A furrow is the same line sunk.
        var furrow = ridge
        furrow.rise = -2
        XCTAssertEqual(fromAxis(try cylinder([furrow]).point(at: SurfaceAddress(0.5, 0))), 48, accuracy: 1e-6)
    }

    func testTheGridOutsideEveryReliefIsTheRingsExactly() throws {
        let bare = try cylinder()
        let relief = area(square(20), rise: 3, edge: .taper)
        let raised = try cylinder([relief])
        let height = try SurfaceHeight(relief: relief, on: bare)
        let a = bare.mesh(), b = raised.mesh()
        // A taper fall's crease lies past the grid and its seam, before the caps, and adds no other vertex.
        let crease = try XCTUnwrap(raised.laid()?.crease).range
        XCTAssertEqual(b.positions.count, a.positions.count + crease.count)
        var outside = 0, inside = 0
        for i in a.positions.indices {
            let j = i < crease.lowerBound ? i : i + crease.count
            XCTAssertEqual(a.addresses[i], b.addresses[j], "vertex \(i) is laid where it was")
            let address = SurfaceAddress(Double(a.addresses[i].x), Double(a.addresses[i].y))
            if height.height(at: address) == 0 {
                outside += 1
                XCTAssertEqual(a.positions[i], b.positions[j], "vertex \(i), outside the relief")
            } else {
                inside += 1
            }
        }
        XCTAssertGreaterThan(outside, 300)
        XCTAssertGreaterThan(inside, 4)
    }

    /// The cylinder sampled as `cylinder` samples it, its grid laid within `within` over its reliefs.
    func laid(_ reliefs: [ReliefSpec], within: Double) throws -> Loft {
        try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                          stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                          around: 48, steps: 8, reliefs: reliefs, within: within))
    }

    /// The most the loft's flat triangles stand from its smooth surface over a box of addresses, px.
    func facets(_ loft: Loft, along: ClosedRange<Double>, around: ClosedRange<Double>) -> Double {
        let mesh = loft.mesh(), grid = loft.gridAddresses
        let columns = grid.prefix { $0.along == grid[0].along }.map(\.around), count = columns.count
        let rows = stride(from: 0, to: grid.count, by: count).map { grid[$0].along }
        var worst = 0.0
        for i in 0 ... 80 {
            for j in 0 ... 80 {
                let a = SurfaceAddress(along.lowerBound + (along.upperBound - along.lowerBound) * Double(j) / 80,
                                       around.lowerBound + (around.upperBound - around.lowerBound) * Double(i) / 80)
                let turned = a.around < 0 ? a.around + 360 : a.around
                let r = min(rows.count - 2, rows.lastIndex { $0 <= a.along } ?? 0), c = columns.lastIndex { $0 <= turned } ?? 0
                let v = (a.along - rows[r]) / (rows[r + 1] - rows[r])
                let u = (turned - columns[c]) / ((c + 1 < count ? columns[c + 1] : 360) - columns[c])
                func p(_ row: Int, _ column: Int) -> SIMD3<Double> { SIMD3<Double>(mesh.positions[row * count + column % count]) }
                let a0 = p(r, c), b = p(r, c + 1), d = p(r + 1, c), e = p(r + 1, c + 1)
                let q = u >= v ? (1 - u) * a0 + (u - v) * b + v * e : (1 - v) * a0 + u * e + (v - u) * d
                worst = max(worst, simd_distance(q, loft.point(at: a).vector))
            }
        }
        return worst
    }

    func testAGridLaidWithinATolerancePlacesItsColumnsAndRowsCloserOverTheReliefAlone() throws {
        let relief = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(10)), rise: 4, edge: .taper, lip: 4, tolerance: 0.05)
        let even = try cylinder([relief]), fine = try laid([relief], within: 0.05)
        // The plateau spans about ±11.5° and 0.4 to 0.6 of the axis. Its columns run the axis's whole length and its rows
        // the whole way round, so the grid is the even one's where it crosses neither.
        XCTAssertLessThan(fine.gridStep(at: SurfaceAddress(0.5, 0)), 1, "laid close over the relief")
        XCTAssertGreaterThan(even.gridStep(at: SurfaceAddress(0.5, 0)), 6)
        XCTAssertEqual(fine.gridStep(at: SurfaceAddress(0.9, 90)), even.gridStep(at: SurfaceAddress(0.9, 90)), accuracy: 1e-9, "even above it and to its side")
        XCTAssertEqual(fine.gridStep(at: SurfaceAddress(0.05, 180)), even.gridStep(at: SurfaceAddress(0.05, 180)), accuracy: 1e-9, "even below it across the back")
        XCTAssertLessThan(fine.gridStep(at: SurfaceAddress(0.5, 180)), 1, "its rows run the whole way round")
        // The even grid leaves the plateau's taper a px and more off; the laid one holds it within three times the
        // tolerance, the excess on the creases where the falls from two of the square's sides meet, which bend nowhere
        // for a step to be measured by.
        let over = (along: 0.36 ... 0.64, around: -16.0 ... 16.0)
        XCTAssertGreaterThan(facets(even, along: over.along, around: over.around), 1)
        XCTAssertLessThan(facets(fine, along: over.along, around: over.around), 0.15)
        XCTAssertLessThan(fine.mesh().positions.count, 20 * even.mesh().positions.count, "closer where the relief is, not everywhere")
    }

    func testWithinLaysNothingOnABareLoftAndTheEvenGridStaysAsItWas() throws {
        let bare = try cylinder(), within = try laid([], within: 0.05)
        XCTAssertEqual(within.gridAddresses, bare.gridAddresses)
        XCTAssertEqual(within.mesh().positions, bare.mesh().positions)
        XCTAssertEqual(within.mesh().addresses, bare.mesh().addresses)
    }

    func testAGridLaidTooFineIsCoarsenedToTheCap() throws {
        let relief = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(40)), rise: 4, edge: .taper, lip: 4, tolerance: 0.05)
        let loft = try laid([relief], within: 1e-4)
        XCTAssertLessThanOrEqual(loft.gridAddresses.count, Loft.reliefVertexCap)
        XCTAssertGreaterThan(loft.gridAddresses.count, 100_000, "and laid as close as the cap lets it")
    }

    func testAnEdgesFlatStepIsWhatItsFallNeeds() throws {
        let bare = try cylinder()
        func step(_ edge: ShellSpec.Edge, _ tolerance: Double) throws -> Double {
            try SurfaceHeight(relief: area(square(10), rise: 4, edge: edge), on: bare).flatStep(within: tolerance)
        }
        XCTAssertGreaterThan(try step(.taper, 0.25), try step(.taper, 0.05), "a finer tolerance a finer step")
        XCTAssertGreaterThan(try step(.taper, 0.05), 0.2, "a taper is held by a step of its own")
        XCTAssertEqual(try step(.round, 0.05), 0.05, accuracy: 1e-12, "a round edge's foot stands upright, which no step holds")
        XCTAssertEqual(try step(.wall, 0.05), 0.05, accuracy: 1e-12, "nor a wall's")
        XCTAssertEqual(ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(10)), rise: 4, tolerance: 0.25).edge, .taper, "a relief tapers unless written")
    }

    func testWhatLiesOnTheSurfaceFollowsTheRelief() throws {
        let loft = try cylinder([area(square(20), rise: 3)])
        let middle = SurfaceAddress(0.5, 0)
        let (point, normal) = loft.pointAndNormal(at: middle)
        XCTAssertEqual(simd_distance(point, loft.point(at: middle).vector), 0, accuracy: 1e-12, "art's point is the surface's")
        XCTAssertEqual(normal.z, 1, accuracy: 1e-6, "out of the plateau's flat middle, toward the front")
        let frame = loft.frame(at: middle)
        XCTAssertEqual(fromAxis(Point3(frame.moved(Point3(0, 0, 0)).vector)), 53, accuracy: 1e-6, "a lock is rooted on the plateau")
    }

    func testEqualSpecsWithEqualReliefsAreOneKey() {
        let path = square(20)
        let one = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 1, 0)], stations: [], reliefs: [area(path, rise: 1)])
        let two = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 1, 0)], stations: [], reliefs: [area(path, rise: 1)])
        XCTAssertEqual(one, two)
        XCTAssertNotEqual(one, LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 1, 0)], stations: []))
    }

    func testAReliefIsRefusedWhatItCannotStand() throws {
        XCTAssertThrowsError(try cylinder([area(square(20), rise: 0)])) { XCTAssertTrue("\($0)".contains("rise"), "\($0)") }
        XCTAssertThrowsError(try cylinder([area(CGPath(rect: CGRect(x: -20, y: 480, width: 40, height: 40), transform: nil), rise: 1)])) {
            XCTAssertTrue("\($0)".contains("fills nothing"), "\($0)")
        }
        let line = CGMutablePath()
        line.move(to: .zero)
        line.addLine(to: CGPoint(x: 10, y: 0))
        let flat = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.line(line, width: 0), rise: 1, tolerance: 0.25)
        XCTAssertThrowsError(try cylinder([flat])) { XCTAssertTrue("\($0)".contains("width"), "\($0)") }
    }

    // MARK: A rise in a frame

    /// A relief stood at another rise for a frame is the surface lofted with that rise: the vertices it reaches stand
    /// where that loft's do, their normals with them, and every other vertex is the written one's.
    func testARisenSurfaceIsTheSurfaceLoftedAtThatRise() throws {
        let tapered = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(12)), rise: -2, edge: .taper, lip: 4, tolerance: 0.05)
        var deeper = tapered
        deeper.rise = -9
        let plateau = area(square(8), rise: 3, edge: .taper, at: SurfaceAddress(0.5, 120))
        // An even grid for both, fine enough to hold the pocket, since a grid laid over a relief is laid by its rise.
        func fine(_ reliefs: [ReliefSpec]) throws -> Loft {
            try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                              stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                              around: 192, steps: 64, reliefs: reliefs))
        }
        let written = try fine([tapered, plateau]), lofted = try fine([deeper, plateau])
        let base = written.mesh()
        XCTAssertFalse(try XCTUnwrap(written.laid()?.crease).range.isEmpty, "the taper falls are creased, so the rise stands the crease too")
        XCTAssertNil(written.risen([-2, 3], mesh: base), "nothing changes")
        let (risen, mesh) = try XCTUnwrap(written.risen([-9, 3], mesh: base))
        let wanted = lofted.mesh()
        XCTAssertEqual(mesh.positions.count, wanted.positions.count)
        XCTAssertEqual(mesh.indices, wanted.indices)
        XCTAssertEqual(risen.spec.reliefs[0].rise, -9)
        XCTAssertEqual(risen.point(at: SurfaceAddress(0.5, 0)).vector, lofted.point(at: SurfaceAddress(0.5, 0)).vector, "its smooth functions read the new rise")
        var moved = 0, worstNormal = 1.0
        for i in mesh.positions.indices {
            XCTAssertLessThan(simd_distance(mesh.positions[i], wanted.positions[i]), 1e-3, "vertex \(i)")
            if mesh.positions[i] != base.positions[i] { moved += 1 }
            worstNormal = min(worstNormal, Double(simd_dot(mesh.normals[i], wanted.normals[i])))
        }
        XCTAssertGreaterThan(moved, 50)
        XCTAssertLessThan(moved, mesh.positions.count / 4)
        XCTAssertGreaterThan(worstNormal, 0.9999, "normals worked again as the loft works them")
        // The plateau, which did not change, is where it was.
        XCTAssertEqual(risen.point(at: SurfaceAddress(0.5, 120)).vector, written.point(at: SurfaceAddress(0.5, 120)).vector)
    }
}
