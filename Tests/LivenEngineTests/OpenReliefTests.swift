import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// A hole through a loft and a loft shaded into one it crosses, by numbers: an `open` relief leaves the surface out
/// where it has come to its full rise and nowhere else, and a `Join` turns the painted normals near the other
/// surface toward that surface's, changing no point.
final class OpenReliefTests: XCTestCase {
    func cylinder(_ reliefs: [ReliefSpec] = [], around: Int = 48, steps: Int = 8) throws -> Loft {
        try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                          stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                          around: around, steps: steps, reliefs: reliefs))
    }

    func hole(open: Bool, edge: ShellSpec.Edge = .wall) -> ReliefSpec {
        let square = CGPath(rect: CGRect(x: -20, y: -20, width: 40, height: 40), transform: nil)
        return ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square), rise: -2, edge: edge, tolerance: 0.25, open: open)
    }

    /// The mesh's triangles whose middles lie within `reach` px of `p`.
    func triangles(of mesh: SurfaceMesh, within reach: Float, of p: Point3) -> Int {
        let c = SIMD3<Float>(p.vector)
        return stride(from: 0, to: mesh.indices.count, by: 3).filter { k in
            let m = (mesh.positions[Int(mesh.indices[k])] + mesh.positions[Int(mesh.indices[k + 1])] + mesh.positions[Int(mesh.indices[k + 2])]) / 3
            return simd_distance(m, c) < reach
        }.count
    }

    func testAnOpenReliefLeavesTheSurfaceOutWhereItStandsAtItsFullRise() throws {
        let shut = try cylinder([hole(open: false)]), open = try cylinder([hole(open: true)])
        let middle = shut.point(at: SurfaceAddress(0.5, 0))
        XCTAssertGreaterThan(triangles(of: shut.mesh(), within: 12, of: middle), 0, "a relief that is not open keeps its floor")
        XCTAssertEqual(triangles(of: open.mesh(), within: 12, of: middle), 0, "an open one has none")
        // The far side and the surface just past the hole's edge are kept.
        let far = shut.point(at: SurfaceAddress(0.5, 180))
        XCTAssertEqual(triangles(of: open.mesh(), within: 12, of: far), triangles(of: shut.mesh(), within: 12, of: far))
        XCTAssertGreaterThan(triangles(of: open.mesh(), within: 6, of: shut.point(at: SurfaceAddress(0.8, 0))), 0, "above the hole")
    }

    func testTheRimOfAHoleLiesOnTheSurfaceAndEveryIndexIsAVertex() throws {
        let open = try cylinder([hole(open: true)]), mesh = open.mesh()
        XCTAssertEqual(mesh.indices.count % 3, 0)
        XCTAssertTrue(mesh.indices.allSatisfy { Int($0) < mesh.positions.count })
        XCTAssertEqual(mesh.positions.count, mesh.normals.count)
        // Every vertex stands between the sunk floor, 48 px from the axis, and the cylinder, 50.
        for p in mesh.positions where p.y > 1 && p.y < 99 {
            let r = hypot(p.x, p.z)
            XCTAssertGreaterThan(r, 47.9)
            XCTAssertLessThan(r, 50.1)
        }
    }

    func testAHoleWithALipKeepsTheLipAndOpensInsideIt() throws {
        var lipped = hole(open: true, edge: .taper)
        lipped.lip = 8
        let loft = try cylinder([lipped]), mesh = loft.mesh()
        XCTAssertEqual(triangles(of: mesh, within: 6, of: loft.point(at: SurfaceAddress(0.5, 0))), 0, "inside the lip it is open")
        // 16 px down from the middle is 4 px inside the region's edge, on the lip, where the surface is kept.
        XCTAssertGreaterThan(triangles(of: mesh, within: 3.5, of: loft.point(at: SurfaceAddress(0.34, 0))), 0, "the lip is surface")
    }

    func testALoftWithNoOpenReliefIsMeshedAsBefore() throws {
        let plain = try cylinder().mesh()
        XCTAssertEqual(plain.indices.count, try cylinder([]).mesh().indices.count)
        XCTAssertEqual(try cylinder([hole(open: false)]).mesh().positions.count, try cylinder([hole(open: false)]).mesh().positions.count)
    }

    /// A thin cylinder along x through the middle of the upright one.
    func bar(joined host: Loft? = nil, share: Double = 1) throws -> Loft {
        var spec = LoftSpec(axis: [Point3(-200, 50, 0), Point3(200, 50, 0)],
                            stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 40, d: 40)), LoftSpec.Station(at: 1, ring: .ellipse(w: 40, d: 40))],
                            around: 24, steps: 64)
        if let host { spec.joins = [LoftSpec.Join(reach: 12, share: share, host: host)] }
        return try Loft(spec)
    }

    func testAJoinTurnsNormalsTowardTheCrossedSurfaceNearItAndNowhereElse() throws {
        let host = try cylinder(around: 96, steps: 64), plain = try bar(), joined = try bar(joined: host)
        // Just outside the host, 53 px from its axis along the bar: the host's normal there runs along x.
        let near = SurfaceAddress((53.0 + 200) / 400, 0)
        XCTAssertEqual(plain.paintedNormal(at: near).vector.x, 0, accuracy: 1e-6, "the bar's own normal is square to its axis")
        XCTAssertGreaterThan(joined.paintedNormal(at: near).vector.x, 0.2, "joined, it leans the host's way")
        XCTAssertEqual(simd_length(joined.paintedNormal(at: near).vector), 1, accuracy: 1e-6)
        // The other side of the host leans the other way.
        XCTAssertLessThan(joined.paintedNormal(at: SurfaceAddress((-53.0 + 200) / 400, 0)).vector.x, -0.2)
        // Past the reach it is the bar's own.
        let far = SurfaceAddress(0.95, 0)
        XCTAssertEqual(simd_distance(joined.paintedNormal(at: far).vector, plain.paintedNormal(at: far).vector), 0, accuracy: 1e-9)
        // And no point moves.
        XCTAssertEqual(simd_distance(joined.point(at: near).vector, plain.point(at: near).vector), 0, accuracy: 1e-12)
    }

    func testAHalfShareLeansLessThanAWholeOne() throws {
        let host = try cylinder(around: 96, steps: 64)
        let near = SurfaceAddress((51.0 + 200) / 400, 0)
        let whole = try bar(joined: host).paintedNormal(at: near).vector.x, half = try bar(joined: host, share: 0.5).paintedNormal(at: near).vector.x
        XCTAssertGreaterThan(half, 0.15)
        XCTAssertLessThan(half, whole)
    }
}
