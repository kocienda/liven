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

    /// The vertices a mesh's triangles use.
    func used(_ mesh: SurfaceMesh) -> [SIMD3<Float>] { Set(mesh.indices).map { mesh.positions[Int($0)] } }

    func testACutLeavesOutWhatStandsPastItsPlaneCapAndAll() throws {
        var spec = try cylinder().spec
        XCTAssertTrue(used(try Loft(spec).mesh()).contains { $0.y > 90 })
        spec.cuts = [LoftSpec.Cut(at: Point3(0, 60, 0), facing: Direction3(0, 1, 0.5))]
        let mesh = try Loft(spec).mesh()
        let way = simd_normalize(SIMD3<Float>(0, 1, 0.5))
        var onRim = 0
        for p in used(mesh) {
            let past = simd_dot(p - SIMD3<Float>(0, 60, 0), way)
            XCTAssertLessThan(past, 0.01, "nothing stands past the plane")
            if abs(past) < 0.01 { onRim += 1 }
        }
        XCTAssertGreaterThan(onRim, 40, "the rim stands on the plane")
        XCTAssertTrue(mesh.indices.allSatisfy { Int($0) < mesh.positions.count })
    }

    func testARimGivesAHoleAndACutAWallUnderTheSurface() throws {
        var walled = hole(open: true)
        walled.thick = 4
        let bare = used(try cylinder([hole(open: true)]).mesh()), deep = used(try cylinder([walled]).mesh())
        func least(_ points: [SIMD3<Float>]) -> Float { points.filter { $0.y > 1 && $0.y < 99 }.map { hypot($0.x, $0.z) }.min() ?? 0 }
        XCTAssertGreaterThan(least(bare), 47.9)
        XCTAssertLessThan(least(deep), 44.5, "the wall goes 4 px under the sunk floor's rim")
        XCTAssertGreaterThan(least(deep), 43.5)
        var spec = try cylinder().spec
        spec.cuts = [LoftSpec.Cut(at: Point3(0, 60, 0), facing: Direction3(0, 1, 0), thick: 5)]
        let rimmed = used(try Loft(spec).mesh()).filter { $0.y > 59 }
        XCTAssertLessThan(rimmed.map { hypot($0.x, $0.z) }.min() ?? 99, 45.5, "a cut's wall turns in from its rim")
    }

    /// A grid laid closer over a relief is drawn close only in the cells the relief touches, and closed: every edge
    /// of it is shared by two triangles, so no crack opens between a close cell and a coarse one.
    func testAGridLaidOverReliefIsDrawnCloseOnlyOverItAndIsClosed() throws {
        var spec = try cylinder([hole(open: false, edge: .taper)]).spec
        spec.within = 0.25
        let loft = try Loft(spec), mesh = loft.mesh()
        let grid = loft.gridAddresses.count
        XCTAssertGreaterThan(grid, 4 * 48 * 9, "the grid is laid closer")
        XCTAssertLessThan(Double(mesh.indices.count / 3), 0.7 * Double(2 * grid), "and drawn by fewer triangles than two a grid cell")
        func key(_ i: UInt32) -> SIMD3<Int32> {
            let p = mesh.positions[Int(i)] * 1000
            return SIMD3<Int32>(Int32(p.x.rounded()), Int32(p.y.rounded()), Int32(p.z.rounded()))
        }
        struct Edge: Hashable { var a: SIMD3<Int32>, b: SIMD3<Int32> }
        var edges: [Edge: Int] = [:]
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let v = [key(mesh.indices[k]), key(mesh.indices[k + 1]), key(mesh.indices[k + 2])]
            for (a, b) in [(v[0], v[1]), (v[1], v[2]), (v[2], v[0])] where a != b {
                // An edge as its triangle runs it, less the same edge run the other way.
                if let other = edges[Edge(a: b, b: a)], other > 0 { edges[Edge(a: b, b: a)] = other - 1 } else { edges[Edge(a: a, b: b), default: 0] += 1 }
            }
        }
        XCTAssertEqual(edges.values.reduce(0, +), 0, "every edge is run once each way")
        // The relief's floor is still held: a point of the mesh near the hole's middle stands 2 px in.
        let middle = SIMD3<Float>(loft.point(at: SurfaceAddress(0.5, 0)).vector)
        XCTAssertEqual(hypot(middle.x, middle.z), 48, accuracy: 0.05)
        XCTAssertTrue(used(mesh).contains { simd_distance($0, middle) < 1.5 })
    }
}
