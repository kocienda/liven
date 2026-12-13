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

    /// A join is measured to the other's surface, not to its vertices: a host whose grid is laid wider than the
    /// reach still shades the bar where the bar meets it between its vertices.
    func testAJoinMeetsAWideGridBetweenItsVertices() throws {
        // Twelve columns round a radius of 50 and rows 25 apart: vertices about 26 px apart, a reach of 6.
        let host = try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                                     stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                                     around: 12, steps: 4))
        func bar(reach: Double) throws -> SurfaceMesh {
            var spec = LoftSpec(axis: [Point3(-70, 62, 0), Point3(70, 62, 0)],
                                stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 40, d: 40)), LoftSpec.Station(at: 1, ring: .ellipse(w: 40, d: 40))],
                                around: 24, steps: 64)
            spec.joins = [LoftSpec.Join(reach: reach, share: 1, host: host)]
            return try Loft(spec).mesh()
        }
        let joined = try bar(reach: 6), plain = try bar(reach: 0), corners = host.mesh().positions
        var between = 0
        for k in joined.normals.indices where simd_distance(joined.normals[k], plain.normals[k]) > 0.05 {
            let nearest = corners.map { simd_distance($0, joined.positions[k]) }.min() ?? 0
            if nearest > 6 { between += 1 }
        }
        XCTAssertGreaterThan(between, 20, "normals turn where the bar stands farther than the reach from every vertex of the host")
    }

    /// A join through a placement is the join with the other surface written where the placement puts it: a host
    /// lofted about the origin and placed by a move and a turn shades the bar as the same host written moved and
    /// turned does.
    func testAJoinThroughAPlacementIsTheJoinWithItsHostWrittenMoved() throws {
        func host(axis: [Point3]) throws -> Loft {
            try Loft(LoftSpec(axis: axis,
                              stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                              around: 96, steps: 64))
        }
        func bar(_ join: LoftSpec.Join) throws -> SurfaceMesh {
            var spec = LoftSpec(axis: [Point3(-200, 50, 0), Point3(200, 50, 0)],
                                stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 40, d: 40)), LoftSpec.Station(at: 1, ring: .ellipse(w: 40, d: 40))],
                                around: 24, steps: 64)
            spec.joins = [join]
            return try Loft(spec).mesh()
        }
        // Moved alone: the host written 30 right, 20 down and 10 nearer, and the host at the origin placed there.
        let move = Transform3.move(Direction3(30, -20, 10))
        let written = try bar(LoftSpec.Join(reach: 12, share: 1, host: try host(axis: [Point3(30, -20, 10), Point3(30, 80, 10)])))
        let placed = try bar(LoftSpec.Join(reach: 12, share: 1, host: try host(axis: [Point3(0, 0, 0), Point3(0, 100, 0)]), place: move))
        let plain = try bar(LoftSpec.Join(reach: 0, share: 1, host: try host(axis: [Point3(0, 0, 0), Point3(0, 100, 0)])))
        XCTAssertEqual(written.normals.count, placed.normals.count)
        var most: Float = 0, turned = 0
        for k in written.normals.indices {
            most = max(most, simd_distance(written.normals[k], placed.normals[k]))
            if simd_distance(placed.normals[k], plain.normals[k]) > 0.05 { turned += 1 }
        }
        XCTAssertLessThan(most, 1e-5, "placed, the host shades the bar as it does written there")
        XCTAssertGreaterThan(turned, 0, "and the join does turn normals")
        // No point moves, and the identity is the join it was.
        XCTAssertEqual(placed.positions, plain.positions)
        let host0 = try host(axis: [Point3(0, 0, 0), Point3(0, 100, 0)])
        XCTAssertEqual(LoftSpec.Join(reach: 12, share: 1, host: host0), LoftSpec.Join(reach: 12, share: 1, host: host0, place: .identity))
        XCTAssertEqual(LoftSpec.Join(reach: 12, share: 1, host: host0).hashValue, LoftSpec.Join(reach: 12, share: 1, host: host0, place: .identity).hashValue)
        XCTAssertNotEqual(LoftSpec.Join(reach: 12, share: 1, host: host0), LoftSpec.Join(reach: 12, share: 1, host: host0, place: move))
        // Turned a quarter about x and moved, the host runs along z through the bar, as one written along z does.
        // The two grids start their rings at different places round, so the blend agrees within the grid's step.
        let quarter = Transform3(turn: Turn3(about: Direction3(1, 0, 0), by: .pi / 2), move: Direction3(0, 50, -50))
        let lying = try bar(LoftSpec.Join(reach: 12, share: 1, host: host0, place: quarter))
        let along = try bar(LoftSpec.Join(reach: 12, share: 1, host: try host(axis: [Point3(0, 50, -50), Point3(0, 50, 50)])))
        var apart: Float = 0, leaned = 0
        for k in lying.normals.indices {
            apart = max(apart, simd_distance(lying.normals[k], along.normals[k]))
            if simd_distance(lying.normals[k], plain.normals[k]) > 0.05 { leaned += 1 }
        }
        XCTAssertLessThan(apart, 0.05, "turned, its normals turn with it")
        XCTAssertGreaterThan(leaned, 0)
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

    func testACutByTwoPlanesLeavesOutOnlyWhatStandsPastBoth() throws {
        // A notch: past y = 60 and past z = 0, so the far half of the cylinder runs to its end.
        var spec = try cylinder().spec
        spec.cuts = [LoftSpec.Cut(at: Point3(0, 60, 0), facing: Direction3(0, 1, 0), alsoAt: Point3(0, 0, 0), alsoFacing: Direction3(0, 0, 1))]
        let mesh = try Loft(spec).mesh()
        var kept = 0
        for p in used(mesh) {
            XCTAssertFalse(p.y > 60.01 && p.z > 0.01, "nothing stands past both planes")
            if p.y > 90, p.z < -10 { kept += 1 }
        }
        XCTAssertGreaterThan(kept, 10, "what is past one plane alone is kept")
        XCTAssertTrue(used(mesh).contains { abs($0.y - 60) < 0.01 && $0.z > 10 }, "a rim on the first plane")
        XCTAssertTrue(used(mesh).contains { abs($0.z) < 0.01 && $0.y > 70 }, "and one on the second")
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

    /// A hole's wall runs the whole of its rim: every stretch of the rim has a wall at each end and a strip of two
    /// triangles between them that faces the hole, and every wall has a rim vertex to either side, so the rim is one
    /// closed run, across the grid's seam at 0° too, which these holes lie on.
    func testAHolesWallRunsItsWholeRim() throws {
        let ellipse = CGPath(ellipseIn: CGRect(x: -22, y: -9, width: 44, height: 18), transform: nil)
        var lens = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(ellipse), rise: -2, edge: .round, lip: 3, tolerance: 0.05, open: true)
        lens.thick = 4
        var square = hole(open: true)
        square.thick = 4
        for (name, relief) in [("a lens", lens), ("a square", square)] {
            let loft = try cylinder([relief], around: 96, steps: 32)
            let mesh = loft.mesh()
            let opening = try XCTUnwrap(loft.laid()?.opening)
            XCTAssertGreaterThan(opening.stretches.count, 20, name)
            let walls = Dictionary(uniqueKeysWithValues: opening.walls.map { ($0.rim, $0) })
            for wall in opening.walls {
                XCTAssertEqual(Set(wall.beside).count, 2, "\(name): a wall with no rim vertex to one side, at \(mesh.addresses[Int(wall.rim)])")
            }
            // Each strip: the two triangles that join one stretch's walls.
            var strips: [Set<UInt32>: Int] = [:]
            for k in stride(from: 0, to: mesh.indices.count, by: 3) {
                let corners = [mesh.indices[k], mesh.indices[k + 1], mesh.indices[k + 2]]
                guard corners.allSatisfy({ Int($0) >= opening.rim.upperBound && Int($0) < opening.rim.upperBound + 2 * opening.walls.count }) else { continue }
                let tops = Set(corners.map { ($0 - UInt32(opening.rim.upperBound)) / 2 * 2 + UInt32(opening.rim.upperBound) })
                guard tops.count == 2 else { continue }
                strips[tops, default: 0] += 1
                let a = mesh.positions[Int(corners[0])], b = mesh.positions[Int(corners[1])], c = mesh.positions[Int(corners[2])]
                let face = simd_cross(b - a, c - a)
                XCTAssertGreaterThanOrEqual(simd_dot(face, corners.map { mesh.normals[Int($0)] }.reduce(.zero, +)), 0, "\(name): a strip wound from the hole")
            }
            // A rim vertex at 360° stands over the wall of its twin at 0°.
            func wall(of v: UInt32) -> Loft.Laid.Wall? {
                if let own = walls[v] { return own }
                let a = mesh.addresses[Int(v)]
                guard a.y == 360 else { return nil }
                return opening.walls.first { mesh.addresses[Int($0.rim)].y == 0 && abs(mesh.addresses[Int($0.rim)].x - a.x) < 1e-5 }
            }
            for stretch in opening.stretches {
                let a = try XCTUnwrap(wall(of: stretch.a), "\(name): a stretch with no wall at one end"), b = try XCTUnwrap(wall(of: stretch.b), "\(name): a stretch with no wall at the other")
                XCTAssertEqual(strips[[a.top, b.top]], 2, "\(name): a stretch with no strip")
            }
            // Each wall faces into the hole: toward the hole's middle on the cylinder's axis side.
            let middle = SIMD3<Float>(loft.point(at: SurfaceAddress(0.5, 0)).vector)
            for wall in opening.walls {
                XCTAssertGreaterThan(simd_dot(mesh.normals[Int(wall.top)], middle - mesh.positions[Int(wall.rim)]), 0, "\(name): a wall that faces from the hole")
            }
        }
    }

    /// A grid laid closer over a relief is drawn close only in the cells the relief touches, and closed: every edge
    /// of it is shared by two triangles, so no crack opens between a close cell and a coarse one.
    func testAGridLaidOverReliefIsDrawnCloseOnlyOverItAndIsClosed() throws {
        var spec = try cylinder([hole(open: false, edge: .taper)]).spec
        spec.within = 0.25
        let loft = try Loft(spec), mesh = loft.mesh()
        let grid = loft.gridAddresses.count
        XCTAssertGreaterThan(grid, 4 * 48 * 9, "the grid is laid closer")
        // The taper fall's crease cuts each triangle it crosses, adding at most two triangles a crease vertex; the
        // grid's own are what is left.
        let crease = loft.laid()?.crease?.range.count ?? 0
        XCTAssertLessThan(Double(mesh.indices.count / 3 - 2 * crease), 0.7 * Double(2 * grid), "and drawn by fewer triangles than two a grid cell")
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

    /// The mesh's edges, each as its triangle runs it less the same edge run the other way: none left for a closed
    /// surface.
    func openEdges(_ mesh: SurfaceMesh) -> Int {
        func key(_ i: UInt32) -> SIMD3<Int32> {
            let p = mesh.positions[Int(i)] * 1000
            return SIMD3<Int32>(Int32(p.x.rounded()), Int32(p.y.rounded()), Int32(p.z.rounded()))
        }
        struct Edge: Hashable { var a: SIMD3<Int32>, b: SIMD3<Int32> }
        var edges: [Edge: Int] = [:]
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let v = [key(mesh.indices[k]), key(mesh.indices[k + 1]), key(mesh.indices[k + 2])]
            for (a, b) in [(v[0], v[1]), (v[1], v[2]), (v[2], v[0])] where a != b {
                if let other = edges[Edge(a: b, b: a)], other > 0 { edges[Edge(a: b, b: a)] = other - 1 } else { edges[Edge(a: a, b: b), default: 0] += 1 }
            }
        }
        return edges.values.reduce(0, +)
    }

    func testACellIsDrawnByItsOwnReliefsLinesAndNotAnothers() throws {
        // Two reliefs at one height on opposite sides: a gentle one, and one with a short lip that wants a far
        // closer grid. The close one's rows run all the way round, through the gentle one's cells.
        let square = CGPath(rect: CGRect(x: -20, y: -20, width: 40, height: 40), transform: nil)
        var gentle = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square), rise: -2, edge: .taper, tolerance: 0.25)
        gentle.lip = 16
        var sharp = ReliefSpec(address: SurfaceAddress(0.5, 180), region: ReliefSpec.area(square), rise: -2, edge: .taper, tolerance: 0.25)
        sharp.lip = 2
        func loft(_ reliefs: [ReliefSpec]) throws -> Loft {
            var spec = try cylinder(reliefs).spec
            spec.within = 0.05
            return try Loft(spec)
        }
        let alone = try loft([gentle]), both = try loft([gentle, sharp]), other = try loft([sharp])
        XCTAssertGreaterThan(both.gridSize.along, alone.gridSize.along + 20, "the sharp relief lays closer rows")
        // About the gentle relief, the surface is drawn by as many triangles with the sharp one there as without.
        let middle = alone.point(at: SurfaceAddress(0.5, 0))
        let before = triangles(of: alone.mesh(), within: 30, of: middle), after = triangles(of: both.mesh(), within: 30, of: middle)
        XCTAssertGreaterThan(before, 100)
        XCTAssertLessThan(Double(after), 1.15 * Double(before), "\(after) triangles about the gentle relief, \(before) alone")
        // And together they take little more than the two apart, less the plain cylinder counted twice.
        let plain = try cylinder().mesh().indices.count / 3
        XCTAssertLessThan(Double(both.mesh().indices.count / 3), 1.15 * Double(alone.mesh().indices.count / 3 + other.mesh().indices.count / 3 - plain))
        XCTAssertEqual(openEdges(both.mesh()), 0, "every edge is run once each way")
        // Both floors are held, 2 px in.
        for around in [0.0, 180.0] {
            let p = both.point(at: SurfaceAddress(0.5, around))
            XCTAssertEqual(hypot(p.x, p.z), 48, accuracy: 0.05)
            XCTAssertTrue(used(both.mesh()).contains { simd_distance($0, SIMD3<Float>(p.vector)) < 1.5 })
        }
    }

    func testAHollowLoftSaysHowFarEachVertexIsSunkAndAPlainOneSaysNothing() throws {
        let square = CGPath(rect: CGRect(x: -20, y: -20, width: 40, height: 40), transform: nil)
        var sunk = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square), rise: -4, edge: .taper, tolerance: 0.25)
        sunk.lip = 4
        var raised = ReliefSpec(address: SurfaceAddress(0.5, 180), region: ReliefSpec.area(square), rise: 4, edge: .taper, tolerance: 0.25)
        raised.lip = 4
        // With no `hollow` the mesh carries nothing, and is the mesh it was.
        let plain = try cylinder([sunk, raised])
        XCTAssertNil(plain.mesh().sunk)
        var spec = plain.spec
        spec.hollow = 2
        let hollow = try Loft(spec).mesh()
        XCTAssertEqual(hollow.positions, plain.mesh().positions)
        XCTAssertEqual(hollow.indices, plain.mesh().indices)
        let depths = try XCTUnwrap(hollow.sunk)
        XCTAssertEqual(depths.count, hollow.positions.count)
        // The floor stands 4 px in, two hollows deep; the raised relief and the plain surface stand at none.
        let floor = SIMD3<Float>(plain.point(at: SurfaceAddress(0.5, 0)).vector)
        let top = SIMD3<Float>(plain.point(at: SurfaceAddress(0.5, 180)).vector)
        var deepest: Float = 0
        for (k, p) in hollow.positions.enumerated() {
            if simd_distance(p, floor) < 6 { deepest = max(deepest, depths[k]) }
            if simd_distance(p, top) < 30 || abs(p.x) > 45 { XCTAssertEqual(depths[k], 0, accuracy: 0.01) }
            XCTAssertGreaterThanOrEqual(depths[k], 0)
        }
        XCTAssertEqual(deepest, 2, accuracy: 0.05)
        // A hollow with no relief has nothing to say.
        var bare = try cylinder().spec
        bare.hollow = 2
        XCTAssertNil(try Loft(bare).mesh().sunk)
    }
}
