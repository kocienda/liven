import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// A surface written as rings in space sized for the picture, and what lies on one: a relief, a hole, a carried
/// region, lifted art, a shell and a lock, each on the fold, a surface that tucks under itself.
final class FreeLoftSizingTests: XCTestCase {
    let around = 48

    /// The fold, with what is given laid on it.
    func fold(reliefs: [ReliefSpec] = [], carried: [CarriedRegionSpec] = [], rim: Double = 0, hollow: Double = 0, within: Double = 0) throws -> Loft {
        let folded = FreeLoftTests.fold(around: around)
        var spec = FreeLoftTests.spec(rows: folded.rows, around: around, folded.points, rim: rim)
        spec.reliefs = reliefs
        spec.carried = carried
        spec.hollow = hollow
        spec.within = within
        return try Loft(spec)
    }

    func ellipse(_ w: Double, _ h: Double) -> CGPath { CGPath(ellipseIn: CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h), transform: nil) }

    /// A disc as a fan of 32 triangles about its middle.
    func disc(_ radius: Float) -> [SIMD2<Float>] {
        var out: [SIMD2<Float>] = []
        for k in 0 ..< 32 {
            let a = Float(k) / 32 * 2 * .pi, b = Float(k + 1) / 32 * 2 * .pi
            out += [SIMD2(0, 0), SIMD2(radius * cos(a), radius * sin(a)), SIMD2(radius * cos(b), radius * sin(b))]
        }
        return out
    }

    /// On the fold itself, where the surface runs back under its own rise.
    let home = SurfaceAddress(0.5, 100)
    /// On the rise under the fold, where the surface bends gently: a relief raised px off a fold that turns in a few
    /// px would pass through itself, as it would on any surface.
    let gentle = SurfaceAddress(0.15, 100)

    /// A place's flat point about an address, as a region there measures it.
    func flat(_ a: SIMD2<Float>, about address: SurfaceAddress, on loft: Loft) -> SIMD2<Double> {
        let ways = loft.flatWays(at: address)
        return SIMD2((Double(a.y) - address.around) * ways.perDegree, (address.along - Double(a.x)) * ways.perShare)
    }

    // MARK: Sizing

    func testSizedForAToleranceTheGridStandsWithinIt() throws {
        let written = try fold()
        let own = written.sampling(within: 0)
        XCTAssertEqual(own.around, around)
        XCTAssertEqual(own.steps, 2)
        XCTAssertEqual(own.each, [Int](repeating: 2, count: 7))
        var counts: [Int] = []
        for tolerance in [0.25, 0.03] {
            let sampling = written.sampling(within: tolerance)
            XCTAssertEqual(sampling.around % 4, 0)
            XCTAssertGreaterThanOrEqual(sampling.around, around)
            XCTAssertEqual(sampling.steps, sampling.each.max())
            var spec = written.spec
            spec.around = sampling.around
            spec.steps = sampling.steps
            spec.stepsEach = sampling.each
            let sized = try Loft(spec)
            let size = sized.gridSize, places = sized.gridAddresses
            XCTAssertEqual(size.around, sampling.around)
            XCTAssertEqual(size.along, sampling.each.reduce(0, +) + 1)
            counts.append(size.around * size.along)
            let alongs = (0 ..< size.along).map { places[$0 * size.around].along }
            var dice = FreeLoftTests.Dice(), farthest = 0.0
            for _ in 0 ..< 1000 {
                let at = SurfaceAddress(dice.next(), 360 * dice.next())
                let r = min((alongs.firstIndex { $0 > at.along } ?? size.along) - 1, size.along - 2)
                let c = min(Int(at.around / 360 * Double(size.around)), size.around - 1)
                func corner(_ row: Int, _ column: Int) -> SIMD3<Double> {
                    sized.point(at: SurfaceAddress(alongs[row], 360 * Double(column) / Double(size.around))).vector
                }
                // The cell's two triangles, as the mesh lays them.
                let a = corner(r, c), b = corner(r, c + 1), d = corner(r + 1, c), e = corner(r + 1, c + 1)
                let p = written.point(at: at).vector
                farthest = max(farthest, min(simd_distance(p, Loft.nearest(to: p, on: a, b, e)), simd_distance(p, Loft.nearest(to: p, on: a, e, d))))
            }
            XCTAssertLessThanOrEqual(farthest, tolerance, "px from the smooth surface at a tolerance of \(tolerance)")
        }
        XCTAssertGreaterThan(counts[1], 2 * counts[0], "a closer tolerance is a closer grid")
    }

    /// A ring that turns sharply at one place alone is given the columns that place needs.
    func testARingWithOneSharpTurnIsSizedByIt() throws {
        var points: [SIMD3<Double>] = []
        let rows = 4, around = 64
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let theta = 2 * Double.pi * Double(c) / Double(around)
                // A circle drawn out to a point near 20°, between the places a few samples round would read.
                let off = theta - 20 * Double.pi / 180
                let out = 30 + 14 * exp(-off * off / 0.01)
                points.append(SIMD3(out * sin(theta), 10 * Double(r), out * cos(theta)))
            }
        }
        let pointed = try Loft(FreeLoftTests.spec(rows: rows, around: around, points))
        var round: [SIMD3<Double>] = []
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let theta = 2 * Double.pi * Double(c) / Double(around)
                round.append(SIMD3(30 * sin(theta), 10 * Double(r), 30 * cos(theta)))
            }
        }
        let plain = try Loft(FreeLoftTests.spec(rows: rows, around: around, round))
        XCTAssertGreaterThan(pointed.sampling(within: 0.03).around, plain.sampling(within: 0.03).around)
    }

    /// The edge walls count toward the vertex cap, and a surface past it is brought back under.
    func testSizingHoldsToTheVertexCap() throws {
        let rows = 64, around = 128
        var points: [SIMD3<Double>] = []
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let theta = 2 * Double.pi * Double(c) / Double(around)
                let out = 300 + 40 * sin(Double(r) * 1.3) + 20 * cos(5 * theta)
                points.append(SIMD3(out * sin(theta), 30 * Double(r), out * cos(theta)))
            }
        }
        let loft = try Loft(FreeLoftTests.spec(rows: rows, around: around, points, rim: 2))
        let sampling = loft.sampling(within: 0.01)
        var spec = loft.spec
        spec.around = sampling.around
        spec.steps = sampling.steps
        spec.stepsEach = sampling.each
        XCTAssertNoThrow(try Loft(spec))
        XCTAssertGreaterThanOrEqual(sampling.each.min() ?? 0, 2)
    }

    // MARK: What lies on it

    func testAReliefStandsItsRiseOffTheRings() throws {
        for rise in [2.0, -2] {
            let relief = ReliefSpec(address: home, region: ReliefSpec.area(ellipse(8, 8)), rise: rise, edge: .taper, lip: 2, tolerance: 0.25)
            let loft = try fold(reliefs: [relief])
            let stood = loft.ringedPosition(at: home) + rise * loft.ringedNormal(at: home)
            XCTAssertLessThanOrEqual(simd_distance(loft.point(at: home).vector, stood), 1e-6, "a rise of \(rise)")
            // Far from it the surface is the rings'.
            let far = SurfaceAddress(0.5, 280)
            XCTAssertLessThanOrEqual(simd_distance(loft.point(at: far).vector, loft.ringedPosition(at: far)), 1e-9)
            let mesh = loft.mesh()
            for (i, a) in mesh.addresses.enumerated() where i % 5 == 0 {
                let at = SurfaceAddress(Double(a.x), Double(a.y))
                XCTAssertLessThan(simd_distance(SIMD3<Double>(mesh.positions[i]), loft.point(at: at).vector), 1e-3)
            }
        }
    }

    /// A taper relief on a grid laid closer for it: every vertex on the surface, more of them than the even grid has,
    /// and the edges still walled vertex for vertex.
    func testAGridLaidCloserOverReliefHoldsOnAFreeSurface() throws {
        let relief = ReliefSpec(address: gentle, region: ReliefSpec.area(ellipse(8, 6)), rise: 3, edge: .taper, lip: 3, tolerance: 0.25)
        let even = try fold(reliefs: [relief], rim: 2).mesh()
        let loft = try fold(reliefs: [relief], rim: 2, within: 0.25)
        let mesh = loft.mesh()
        XCTAssertGreaterThan(mesh.positions.count, even.positions.count)
        XCTAssertTrue(mesh.indices.allSatisfy { Int($0) < mesh.positions.count })
        let walls = try XCTUnwrap(loft.laid()?.edgeWalls)
        XCTAssertEqual(walls.count, 2)
        let first = walls.map(\.top).min()!
        for i in 0 ..< first {
            let at = SurfaceAddress(Double(mesh.addresses[i].x), Double(mesh.addresses[i].y))
            XCTAssertLessThan(simd_distance(SIMD3<Double>(mesh.positions[i]), loft.point(at: at).vector), 1e-3)
        }
        // No triangle is turned over: each faces the way its corners' normals do. A coarse cell beside a close one
        // is a fan through the vertices on its sides, and three on one side are a sliver with no area on the surface.
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let v = (0 ..< 3).map { Int(mesh.indices[k + $0]) }
            guard v.allSatisfy({ $0 < first }) else { continue }
            let places = v.map { mesh.addresses[$0] }
            let spread = (places[1].x - places[0].x) * (places[2].y - places[0].y) - (places[1].y - places[0].y) * (places[2].x - places[0].x)
            guard abs(spread) > 1e-6 else { continue }
            let face = simd_cross(mesh.positions[v[1]] - mesh.positions[v[0]], mesh.positions[v[2]] - mesh.positions[v[0]])
            XCTAssertGreaterThanOrEqual(simd_dot(face, mesh.normals[v[0]] + mesh.normals[v[1]] + mesh.normals[v[2]]), 0, "triangle \(k / 3) at \(places)")
        }
    }

    func testAnOpenReliefIsAHoleWithItsWalls() throws {
        var hole = ReliefSpec(address: home, region: ReliefSpec.area(ellipse(8, 8)), rise: -1, edge: .taper, lip: 2, tolerance: 0.05, open: true)
        hole.thick = 1.5
        let loft = try fold(reliefs: [hole], within: 0.25)
        let mesh = loft.mesh()
        // No triangle lies inside the hole: its three addresses inside the lip, 6 flat px from the middle. The walls
        // hang from the rim, at the rim's own addresses.
        var kept = 0, near = 0
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let far = (0 ..< 3).map { simd_length(flat(mesh.addresses[Int(mesh.indices[k + $0])], about: home, on: loft)) }
            if far.allSatisfy({ $0 < 5.5 }) { kept += 1 }
            if far.allSatisfy({ $0 < 8 }) { near += 1 }
        }
        XCTAssertEqual(kept, 0)
        XCTAssertGreaterThan(near, 8, "the lip is surface")
        let opening = try XCTUnwrap(loft.laid()?.opening)
        XCTAssertGreaterThan(opening.rim.count, 8)
        XCTAssertEqual(opening.walls.count, opening.rim.count, "a wall a rim vertex")
        for wall in opening.walls {
            let top = mesh.positions[Int(wall.top)], foot = mesh.positions[Int(wall.top) + 1]
            XCTAssertEqual(Double(simd_distance(top, foot)), 1.5, accuracy: 1e-3)
            // The rim is the line the relief comes to its full rise on, its lip in from its edge.
            XCTAssertEqual(simd_length(flat(mesh.addresses[Int(wall.top)], about: home, on: loft)), 6, accuracy: 0.1)
        }
        // The far side of the fold is whole.
        let far = SIMD3<Float>(loft.ringedPosition(at: SurfaceAddress(0.5, 280)))
        XCTAssertTrue(mesh.positions.contains { simd_distance($0, far) < 3 })
    }

    func testACarriedRegionGivesItsShares() throws {
        let region = CarriedRegionSpec(address: home, region: ReliefSpec.area(ellipse(12, 10)), edge: .taper, lip: 3, tolerance: 0.1, carrier: 0)
        let loft = try fold(carried: [region])
        let ways = loft.flatWays(at: home)
        func share(_ x: Double, _ y: Double) throws -> Double {
            let a = SIMD2<Float>(Float(home.along - y / ways.perShare), Float(home.around + x / ways.perDegree))
            let s = try XCTUnwrap(loft.carriedShares([a])?.first)
            return s.index[0] == 0 ? Double(s.share[0]) : 0
        }
        XCTAssertEqual(try share(0, 0), 1, accuracy: 1e-6, "the middle")
        XCTAssertEqual(try share(6, 3), 1, accuracy: 1e-6, "well inside")
        XCTAssertEqual(try share(16, 0), 0, "outside")
        XCTAssertEqual(try share(0, -14), 0, "outside")
        let across = try share(10.5, 0)
        XCTAssertTrue(across > 0.2 && across < 0.8, "on the lip, \(across)")
        let mesh = loft.mesh()
        XCTAssertEqual(mesh.carried, loft.carriedShares(mesh.addresses))
        XCTAssertTrue(mesh.carried?.contains { $0.share.x == 1 } ?? false)
        XCTAssertTrue(mesh.carried?.contains { $0.share.x == 0 } ?? false)
    }

    func testLiftedArtStandsItsLiftOffTheSurface() throws {
        for loft in [try fold(), try fold(reliefs: [ReliefSpec(address: home, region: ReliefSpec.area(ellipse(5, 5)), rise: 2, edge: .taper, lip: 2, tolerance: 0.25)])] {
            let art = SurfaceArt.lift(triangles: disc(9), loft: loft, at: home, tolerance: 0.25)
            XCTAssertGreaterThan(art.positions.count, 30)
            for (i, p) in art.positions.enumerated() {
                let at = SurfaceAddress(Double(art.addresses[i].x), Double(art.addresses[i].y))
                let (point, normal) = loft.pointAndNormal(at: at)
                let out = SIMD3<Double>(p) - point
                XCTAssertEqual(simd_length(out), SurfaceArt.lift, accuracy: 0.02, "corner \(i)")
                XCTAssertGreaterThan(simd_dot(simd_normalize(out), normal), 0.9, "corner \(i) stands out of the surface")
            }
        }
    }

    func testAShellStandsOffItAndItsSkirtReachesInside() throws {
        let host = try fold()
        let shell = try Shell(ShellSpec(address: home, path: ellipse(9, 7), rise: 3, edge: .wall, tolerance: 0.25, maxEdge: 3), on: host)
        XCTAssertGreaterThan(shell.topCount, 20)
        func height(_ i: Int) -> Double {
            let at = SurfaceAddress(Double(shell.mesh.addresses[i].x), Double(shell.mesh.addresses[i].y))
            let (point, normal) = host.pointAndNormal(at: at)
            return simd_dot(SIMD3<Double>(shell.mesh.positions[i]) - point, normal)
        }
        for i in 0 ..< shell.topCount { XCTAssertEqual(height(i), 3 + SurfaceArt.lift, accuracy: 0.02, "top vertex \(i)") }
        let skirt = shell.mesh.positions.count - shell.topCount
        XCTAssertGreaterThan(skirt, 8)
        var feet = 0
        for i in shell.topCount ..< shell.mesh.positions.count where height(i) < 0 {
            XCTAssertEqual(height(i), -Shell.sink, accuracy: 0.02, "skirt vertex \(i)")
            feet += 1
        }
        XCTAssertEqual(feet, skirt / 2, "every other skirt vertex is a foot inside the host")
    }

    func testALockGrowsFromIt() throws {
        let host = try fold()
        func ring(_ at: Double) -> LoftSpec.Station { LoftSpec.Station(at: at, ring: .ellipse(w: 4, d: 4)) }
        let lock = try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 0, 12)], stations: [ring(0), ring(1)]).rooted(on: host, at: home))
        func middle(_ along: Double) -> SIMD3<Double> {
            (lock.point(at: SurfaceAddress(along, 0)).vector + lock.point(at: SurfaceAddress(along, 180)).vector) / 2
        }
        XCTAssertLessThanOrEqual(simd_distance(middle(0), host.point(at: home).vector), 1e-6, "the lock starts on its host")
        XCTAssertLessThanOrEqual(simd_distance(simd_normalize(middle(0.2) - middle(0)), host.normal(at: home).vector), 1e-6, "and leaves along its normal")
    }

    /// A relief away from both ends moves in a frame by what it reaches: the written mesh's triangles kept, the
    /// surface stood at the new rise, and stood back where it was.
    func testAMovingRiseKeepsTheWrittenTriangles() throws {
        let home = gentle
        let relief = ReliefSpec(address: home, region: ReliefSpec.area(ellipse(8, 8)), rise: 2, edge: .taper, lip: 3, tolerance: 0.25)
        for rim in [0.0, 2] {
            let loft = try fold(reliefs: [relief], rim: rim, hollow: rim > 0 ? 2 : 0, within: 0.25)
            let base = loft.mesh()
            let (up, raised) = try XCTUnwrap(loft.risen([5], mesh: base))
            XCTAssertEqual(raised.indices, base.indices, "rim \(rim)")
            XCTAssertEqual(raised.addresses, base.addresses)
            XCTAssertLessThanOrEqual(simd_distance(up.point(at: home).vector, loft.ringedPosition(at: home) + 5 * loft.ringedNormal(at: home)), 1e-6)
            var moved = 0
            for i in 0 ..< base.positions.count where simd_distance(raised.positions[i], base.positions[i]) > 1e-3 { moved += 1 }
            XCTAssertTrue(moved > 0 && moved < base.positions.count / 4, "\(moved) of \(base.positions.count) moved")
            let (_, back) = try XCTUnwrap(up.risen([2], mesh: raised))
            XCTAssertEqual(back.indices, base.indices)
            for i in 0 ..< base.positions.count {
                XCTAssertLessThanOrEqual(simd_distance(back.positions[i], base.positions[i]), 1e-5, "vertex \(i)")
            }
        }
    }
}
