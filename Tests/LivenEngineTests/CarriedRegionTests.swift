import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// Carried regions by numbers: a vertex's shares of its surface's carriers carry it to the blend of their places.
final class CarriedRegionTests: XCTestCase {
    /// A turn by `degrees` about `axis` that keeps `pivot` where it is.
    func about(_ pivot: Point3, _ axis: Direction3, by degrees: Double) -> SurfaceBones.Place {
        let turn = Turn3(about: axis, by: degrees * .pi / 180)
        return SurfaceBones.Place(turn: turn, move: Direction3(pivot.vector - turn.turned(pivot).vector))
    }

    func assertNear(_ a: Point3, _ b: Point3, _ tolerance: Double, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThanOrEqual(a.distance(to: b), tolerance, "\(what): \(a) against \(b)", file: file, line: line)
    }

    func shares(_ pairs: (Float, UInt8)...) -> CarriedShare {
        var s = CarriedShare.none
        for (k, pair) in pairs.enumerated() {
            s.share[k] = pair.0
            s.index[k] = pair.1
        }
        return s
    }

    /// A point wholly in a region goes exactly where its carrier's place takes it, its normal turned with it.
    func testAPointFullyCarriedGoesWithItsCarrier() throws {
        let jaw = about(Point3(0, 40, -20), .right, by: 30)
        let bones = try SurfaceBones(joints: [], carriers: [jaw])
        let p = Point3(5, 10, 30)
        assertNear(bones.carried(p, along: 0.3, shares: shares((1, 0))), jaw.applied(to: p), 1e-12, "the carried point")
        let n = Direction3(0, 0, 1)
        let turned = jaw.applied(to: n)
        XCTAssertLessThanOrEqual(simd_distance(bones.carried(n, along: 0.3, shares: shares((1, 0))).vector, turned.vector), 1e-12)
    }

    /// With no bend along the axis, each carrier pulls by its share and the pulls add.
    func testPullsAdd() throws {
        let one = SurfaceBones.Place(move: Direction3(10, 0, 0))
        let two = about(Point3(0, 0, 0), .near, by: 20)
        let bones = try SurfaceBones(joints: [], carriers: [one, two])
        let p = Point3(30, 12, 4)
        let d1 = one.applied(to: p).vector - p.vector, d2 = two.applied(to: p).vector - p.vector
        let carried = bones.carried(p, along: 0.5, shares: shares((0.3, 0), (0.5, 1)))
        XCTAssertLessThanOrEqual(simd_distance(carried.vector - p.vector, 0.3 * d1 + 0.5 * d2), 1e-6)
        // A vertex with no share is the axis's alone, which here is rest.
        assertNear(bones.carried(p, along: 0.5, shares: .none), p, 1e-12, "a vertex with no share")
    }

    /// Carriers that have not moved leave the surface at rest, and one that has moves it off rest.
    func testCarriersAtRestAreAtRest() throws {
        XCTAssertTrue(try SurfaceBones(joints: [], carriers: [.rest, .rest]).atRest)
        XCTAssertFalse(try SurfaceBones(joints: [], carriers: [.rest, SurfaceBones.Place(move: Direction3(0, 1, 0))]).atRest)
        let bones = try SurfaceBones(joints: [], carriers: [.rest])
        XCTAssertEqual(bones.rows, [], "no joint is no row")
        XCTAssertEqual(bones.place(at: 0.7), .rest, "no joint is the stretch before, at rest")
    }

    /// A surface bends by a joint or carries by a carrier, and by no more carriers than the most.
    func testWhatCarriersRefuse() {
        XCTAssertThrowsError(try SurfaceBones(joints: [])) { error in
            XCTAssertTrue("\(error)".contains("at least one joint or carries at least one region"), "\(error)")
        }
        let many = Array(repeating: SurfaceBones.Place.rest, count: SurfaceBones.mostCarriers + 1)
        XCTAssertThrowsError(try SurfaceBones(joints: [], carriers: many)) { error in
            XCTAssertTrue("\(error)".contains("\(SurfaceBones.mostCarriers + 1)"), "\(error)")
        }
        XCTAssertNoThrow(try SurfaceBones(joints: [], carriers: Array(many.dropLast())))
    }

    /// A surface carried by more than sixteen parts moves a point with the very carrier its share names, the first,
    /// the seventeenth and the last alike, and hands the painter a row for every one, each its own.
    func testACarrierPastTheSixteenthCarries() throws {
        let count = SurfaceBones.mostCarriers
        XCTAssertGreaterThan(count, 16)
        // Each carrier moves and turns by its own amount, so no two carry a point to one place.
        let places = (0 ..< count).map { k in
            SurfaceBones.Place(turn: Turn3(about: .near, by: Double(k + 1) * .pi / 180), move: Direction3(Double(k + 1) * 3, Double(k) * -2, 5))
        }
        let bones = try SurfaceBones(joints: [], carriers: places)
        let p = Point3(30, 12, 4)
        for k in [0, 15, 16, 17, 23, count - 1] {
            let whole = bones.carried(p, along: 0.4, shares: shares((1, UInt8(k))))
            assertNear(whole, places[k].applied(to: p), 1e-12, "the point wholly with carrier \(k)")
            for other in 0 ..< count where other != k {
                XCTAssertGreaterThan(whole.distance(to: places[other].applied(to: p)), 1, "carrier \(k) is not carrier \(other)")
            }
        }
        // Two carriers past the sixteenth pull by their shares and the pulls add.
        let d20 = places[20].applied(to: p).vector - p.vector, d40 = places[40].applied(to: p).vector - p.vector
        let mixed = bones.carried(p, along: 0.4, shares: shares((0.25, 20), (0.5, 40)))
        XCTAssertLessThanOrEqual(simd_distance(mixed.vector - p.vector, 0.25 * d20 + 0.5 * d40), 1e-9)
        // A lock riding wholly with a late carrier takes that carrier's place.
        let ride = bones.place(at: 0.4, shares: shares((1, 33)), foot: p)
        assertNear(ride.applied(to: Point3(3, 4, 5)), places[33].applied(to: Point3(3, 4, 5)), 1e-9, "a rider of carrier 33")
        // The painter's rows: one a carrier, in order, 2 KB at the most.
        let rows = bones.carrierRows
        XCTAssertEqual(rows.count, count)
        XCTAssertLessThanOrEqual(MemoryLayout<PaintSurfaceCarrier>.stride * rows.count, 4096, "what `setVertexBytes` takes")
        for k in 0 ..< count {
            XCTAssertEqual(rows[k].move, SIMD4(Float(k + 1) * 3, Float(k) * -2, 5, 0), "row \(k) is carrier \(k)'s")
        }
    }

    /// A region whose carrier is past the sixteenth gives its vertices shares that name that carrier.
    func testARegionOfALateCarrierNamesIt() throws {
        let late = SurfaceBones.mostCarriers - 1
        let loft = try cylinder(carried: [region(square(30), carrier: late)])
        let s = try XCTUnwrap(loft.carriedShares([address(loft, 0, 0)])?.first)
        XCTAssertEqual(s.share[0], 1)
        XCTAssertEqual(Int(s.index[0]), late)
    }

    /// A thing riding the surface whole is set where the surface carries its foot, under a unit turn between the
    /// places it blends.
    func testALockRidesItsFootExactly() throws {
        let joint = Point3(0, 100, 0)
        let elbow = SurfaceBones.Joint(along: 0.5, at: joint, place: about(joint, .near, by: 40))
        let jaw = about(Point3(0, 20, 0), .right, by: 25)
        let bones = try SurfaceBones(joints: [elbow], carriers: [jaw])
        let foot = Point3(12, 90, 8)
        let s = shares((0.6, 0))
        let ride = bones.place(at: 0.45, shares: s, foot: foot)
        assertNear(ride.applied(to: foot), bones.carried(foot, along: 0.45, shares: s), 1e-9, "the foot")
        XCTAssertEqual(simd_length(ride.turn.quaternion.vector), 1, accuracy: 1e-12)
        // Wholly carried, the rider takes the carrier's place.
        let whole = bones.place(at: 0.45, shares: shares((1, 0)), foot: foot)
        XCTAssertTrue(whole.turn.isSame(as: jaw.turn, tolerance: 1e-9))
        assertNear(whole.applied(to: Point3(3, 4, 5)), jaw.applied(to: Point3(3, 4, 5)), 1e-9, "a point beside the foot")
    }

    // MARK: Shares on a loft

    /// A cylinder of radius 50 up the y axis, 100 long, with the reliefs and carried regions given.
    func cylinder(_ reliefs: [ReliefSpec] = [], carried: [CarriedRegionSpec] = []) throws -> Loft {
        var spec = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                            stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))],
                            around: 48, steps: 8, reliefs: reliefs)
        spec.carried = carried
        return try Loft(spec)
    }

    func square(_ half: Double) -> CGPath { CGPath(rect: CGRect(x: -half, y: -half, width: 2 * half, height: 2 * half), transform: nil) }

    func region(_ path: CGPath, lip: Double = 10, edge: ShellSpec.Edge = .taper, carrier: Int = 0, seam: Int? = nil) -> CarriedRegionSpec {
        CarriedRegionSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(path), edge: edge, lip: lip, tolerance: 0.1, carrier: carrier, seam: seam)
    }

    /// An open slit across the front at the middle, 40 px long and 4 wide, its hole 2 px across.
    func slit() -> ReliefSpec {
        let line = CGMutablePath()
        line.move(to: CGPoint(x: -20, y: 0))
        line.addLine(to: CGPoint(x: 20, y: 0))
        return ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.line(line, width: 4), rise: -2, lip: 1, tolerance: 0.1, open: true)
    }

    /// The host address of a flat point about the middle of the front, measured as a region measures it.
    func address(_ loft: Loft, _ x: Double, _ y: Double) -> SIMD2<Float> {
        let ways = loft.flatWays(at: SurfaceAddress(0.5, 0))
        return SIMD2(Float(0.5 - y / ways.perShare), Float(x / ways.perDegree))
    }

    /// The share of `carrier` at a flat point, or 0 where no slot names it.
    func share(_ loft: Loft, _ x: Double, _ y: Double, of carrier: UInt8 = 0) throws -> Double {
        let s = try XCTUnwrap(loft.carriedShares([address(loft, x, y)])?.first)
        for k in 0 ..< CarriedShare.most where s.share[k] > 0 && s.index[k] == carrier { return Double(s.share[k]) }
        return 0
    }

    /// A surface that carries no region makes the very mesh it made before, and carries no shares.
    func testASpecWithNoRegionMakesTheSameMesh() throws {
        let relief = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(20)), rise: 3, edge: .round, tolerance: 0.25)
        let written = try cylinder([relief]).mesh()
        var spec = try cylinder([relief]).spec
        spec.carried = []
        let again = try Loft(spec).mesh()
        XCTAssertNil(again.carried)
        XCTAssertNil(written.carried)
        XCTAssertEqual(again.positions, written.positions)
        XCTAssertEqual(again.normals, written.normals)
        XCTAssertEqual(again.addresses, written.addresses)
        XCTAssertEqual(again.indices, written.indices)
    }

    /// Inside a region past its lip a place is wholly carried, outside it is not, and across the lip its share rises
    /// by the taper's smoothstep.
    func testTheShareFallsOverTheLip() throws {
        let loft = try cylinder(carried: [region(square(30), lip: 10)])
        XCTAssertEqual(try share(loft, 0, 0), 1, accuracy: 1e-6, "the middle")
        XCTAssertEqual(try share(loft, 0, 18), 1, accuracy: 1e-6, "past the lip")
        XCTAssertEqual(try share(loft, 35, 0), 0, "outside")
        XCTAssertEqual(try share(loft, 0, -45), 0, "far outside")
        XCTAssertEqual(try share(loft, 25, 0), 0.5, accuracy: 0.01, "halfway across the lip")
        XCTAssertEqual(try share(loft, 27.5, 0), 0.15625, accuracy: 0.01, "a quarter of the way in")
        XCTAssertLessThan(try share(loft, 29.9, 0), 0.01, "at the edge")
        var last = -1.0
        for x in stride(from: 29.5, through: 20.5, by: -0.5) {
            let s = try share(loft, x, 0)
            XCTAssertGreaterThan(s, last, "rising at \(x)")
            last = s
        }
        let mesh = loft.mesh()
        XCTAssertEqual(mesh.carried, loft.carriedShares(mesh.addresses), "the mesh carries every vertex's shares")
    }

    /// A region whose edge runs through an open slit carries wholly right up to the slit's lower rim, near the slit's
    /// corners partly, and nothing above it.
    func testASeamCarriesRightToTheRim() throws {
        let top = CGMutablePath()
        top.addLines(between: [CGPoint(x: -40, y: 0), CGPoint(x: -20, y: 0), CGPoint(x: 0, y: 0), CGPoint(x: 20, y: 0), CGPoint(x: 40, y: 0),
                               CGPoint(x: 40, y: 40), CGPoint(x: -40, y: 40)])
        top.closeSubpath()
        let loft = try cylinder([slit()], carried: [region(top, lip: 6, seam: 0)])
        for x in stride(from: -10.0, through: 10, by: 2.5) {
            XCTAssertEqual(try share(loft, x, 1.5), 1, accuracy: 1e-6, "the lower rim at \(x)")
            XCTAssertEqual(try share(loft, x, -1.5), 0, "the upper rim at \(x)")
        }
        let corner = try share(loft, 19, 1.5)
        XCTAssertGreaterThan(corner, 0, "near the slit's corner")
        XCTAssertLessThan(corner, 1, "near the slit's corner")
        let unseamed = try cylinder([slit()], carried: [region(top, lip: 6)])
        XCTAssertLessThan(try share(unseamed, 0, 1.5), 0.5, "with no seam the rim is in the lip")
        let mesh = loft.mesh()
        XCTAssertEqual(mesh.carried, loft.carriedShares(mesh.addresses))
    }

    /// An edge drawn as one straight segment through the slit loses only what lies in the slit's hole: beside the
    /// slit it is still an edge.
    func testASeamDropsOnlyWhatLiesInTheHole() throws {
        let loft = try cylinder([slit()], carried: [region(CGPath(rect: CGRect(x: -40, y: 0, width: 80, height: 40), transform: nil), lip: 6, seam: 0)])
        XCTAssertLessThan(try share(loft, -30, 2), 1, "just below the edge beside the slit")
        XCTAssertGreaterThan(try share(loft, -30, 2), 0)
        XCTAssertEqual(try share(loft, 0, 2), 1, accuracy: 1e-6, "just below the slit's middle")
    }

    /// Two regions of one carrier take the larger share; of five carriers the four largest are kept; and shares
    /// summing past 1 are divided by their sum.
    func testOneCarrierTakesTheLargerAndFourAreKept() throws {
        let narrow = region(square(30), lip: 10), wide = region(square(30), lip: 20)
        let both = try cylinder(carried: [narrow, wide])
        XCTAssertEqual(try share(both, 25, 0), try share(try cylinder(carried: [narrow]), 25, 0), accuracy: 1e-6)
        XCTAssertGreaterThan(try share(both, 25, 0), try share(try cylinder(carried: [wide]), 25, 0))
        let five = try cylinder(carried: (0 ..< 5).map { region(square(30), carrier: $0) })
        let s = try XCTUnwrap(five.carriedShares([address(five, 0, 0)])?.first)
        XCTAssertEqual(s.share, SIMD4(repeating: 0.25))
        XCTAssertEqual(s.index, SIMD4(0, 1, 2, 3))
        let two = try cylinder(carried: [region(square(30), carrier: 0), region(square(30), carrier: 1)])
        let half = try XCTUnwrap(two.carriedShares([address(two, 0, 0)])?.first)
        XCTAssertEqual(half.share, SIMD4(0.5, 0.5, 0, 0))
    }

    /// Art lifted on a carried surface, a shell made on it, and the surface stood again at another rise each carry
    /// the shares their own addresses have.
    func testArtAShellAndARisenSurfaceCarryTheirShares() throws {
        let bump = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(10)), rise: 2, edge: .round, tolerance: 0.25)
        let loft = try cylinder([bump], carried: [region(square(30), lip: 10)])
        let art = SurfaceArt.lift(triangles: [SIMD2(-20, -20), SIMD2(25, -20), SIMD2(0, 28)], loft: loft, at: SurfaceAddress(0.5, 0), tolerance: 0.25)
        XCTAssertEqual(art.carried, loft.carriedShares(art.addresses))
        XCTAssertTrue(art.carried?.contains { $0.share.x > 0 && $0.share.x < 1 } ?? false, "art across the lip is carried partly")
        let shell = try Shell(ShellSpec(address: SurfaceAddress(0.5, 0), path: square(28), rise: 2, edge: .round, lip: 4, tolerance: 0.25, maxEdge: 4), on: loft)
        XCTAssertEqual(shell.mesh.carried, loft.carriedShares(shell.mesh.addresses))
        let base = loft.mesh()
        let (risen, mesh) = try XCTUnwrap(loft.risen([5], mesh: base))
        XCTAssertEqual(mesh.carried, base.carried)
        XCTAssertEqual(risen.restood(art: art).carried, art.carried)
    }

    /// A surface with a hole through it and a region carried across the hole, stood again at other rises, is the mesh
    /// made whole at those rises, vertex for vertex: the grid, the hole's rim where a rise reaches it and the walls
    /// under that rim. The hole's cut, the indices, the addresses and the shares are the written mesh's own, and a
    /// vertex no changed rise reaches is the written mesh's to the bit.
    func testARisenOpenedCarriedSurfaceIsTheMeshMadeWholeAtThoseRises() throws {
        var hole = slit()
        hole.thick = 1.5
        // A bump across the slit's middle, which reaches its rim, and one round the back, which reaches nothing of it.
        let bump = ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square(8)), rise: 3, edge: .round, lip: 3, tolerance: 0.1)
        let back = ReliefSpec(address: SurfaceAddress(0.5, 180), region: ReliefSpec.area(square(8)), rise: 2, edge: .round, lip: 3, tolerance: 0.1)
        let loft = try cylinder([hole, bump, back], carried: [region(square(30), lip: 10, seam: 0)])
        let base = loft.mesh()
        let grid = loft.gridSize.around * loft.gridSize.along
        XCTAssertGreaterThan(base.positions.count, grid + loft.gridSize.along + 2 * (2 * loft.gridSize.around + 1), "the hole adds a rim and walls to the mesh")
        for rises in [[-2, 0.5, 2], [-2, 6, 2], [-2, 0, 0], [-5, 1, 2]] {
            let (risen, mesh) = try XCTUnwrap(loft.risen(rises, mesh: base), "\(rises)")
            let whole = risen.mesh()
            XCTAssertEqual(mesh.positions.count, whole.positions.count, "\(rises)")
            XCTAssertEqual(mesh.indices, whole.indices, "\(rises)")
            XCTAssertEqual(mesh.indices, base.indices, "\(rises)")
            XCTAssertEqual(mesh.addresses, base.addresses, "\(rises)")
            XCTAssertEqual(mesh.carried, base.carried, "\(rises)")
            XCTAssertEqual(mesh.carried, whole.carried, "\(rises)")
            var worst = 0.0, worstNormal = 1.0, moved = 0, movedPastGrid = 0
            for i in mesh.positions.indices {
                worst = max(worst, Double(simd_distance(mesh.positions[i], whole.positions[i])))
                worstNormal = min(worstNormal, Double(simd_dot(mesh.normals[i], whole.normals[i])))
                guard mesh.positions[i] != base.positions[i] || mesh.normals[i] != base.normals[i] else { continue }
                moved += 1
                if i >= grid + loft.gridSize.along { movedPastGrid += 1 }
            }
            XCTAssertLessThan(worst, 1e-3, "\(rises)")
            XCTAssertGreaterThan(worstNormal, 0.9999, "\(rises)")
            XCTAssertGreaterThan(moved, 20, "\(rises)")
            XCTAssertLessThan(moved, mesh.positions.count / 2, "\(rises): what no rise reaches is the written mesh's")
            // The bump stands across the slit, so its rise, like the slit's own, moves rim and wall.
            XCTAssertGreaterThan(movedPastGrid, 4, "\(rises)")
        }
        // The back's rise alone: the rim and the walls are the written mesh's to the bit.
        let (_, behind) = try XCTUnwrap(loft.risen([-2, 3, 5], mesh: base))
        XCTAssertEqual(Array(behind.positions[(grid + loft.gridSize.along)...]), Array(base.positions[(grid + loft.gridSize.along)...]))
        XCTAssertNotEqual(behind.positions, base.positions)
    }

    /// A region that tapers or rounds needs a lip, and its seam must name an open relief of its own surface.
    func testWhatARegionRefuses() {
        XCTAssertThrowsError(try cylinder(carried: [region(square(30), lip: 0)])) { XCTAssertTrue("\($0)".contains("lip"), "\($0)") }
        XCTAssertNoThrow(try cylinder(carried: [region(square(30), lip: 0, edge: .wall)]))
        XCTAssertThrowsError(try cylinder([slit()], carried: [region(square(30), seam: 1)])) { XCTAssertTrue("\($0)".contains("seam"), "\($0)") }
        var shut = slit()
        shut.open = false
        XCTAssertThrowsError(try cylinder([shut], carried: [region(square(30), seam: 0)])) { XCTAssertTrue("\($0)".contains("open relief"), "\($0)") }
        XCTAssertThrowsError(try cylinder(carried: [region(square(30), carrier: SurfaceBones.mostCarriers)]))
    }

    /// A carrier's row is the shader's own: its turn's imaginary part then its real, its move and a zero, 32 bytes.
    func testTheCarrierRowIsTheShadersOwn() throws {
        XCTAssertEqual(MemoryLayout<PaintSurfaceCarrier>.stride, 32)
        let jaw = about(Point3(0, 20, 0), .right, by: 25)
        let row = try XCTUnwrap(try SurfaceBones(joints: [], carriers: [jaw]).carrierRows.first)
        let q = jaw.turn.quaternion
        XCTAssertEqual(row.turn, SIMD4(Float(q.imag.x), Float(q.imag.y), Float(q.imag.z), Float(q.real)))
        XCTAssertEqual(row.move, SIMD4(Float(jaw.move.vector.x), Float(jaw.move.vector.y), Float(jaw.move.vector.z), 0))
    }

    // MARK: Painted

    let painting = SurfacePainting()

    /// The tube 20 across upright from -80 to 80, its upper half a region carried by carrier 0: full past 0.6 of
    /// its length, none before 0.4, and rising smoothly between. With `shares` false the same mesh keeps none.
    func carriedTube(shares: Bool = true) throws -> SurfaceMesh {
        let plain = try Loft(LoftSpec(axis: [Point3(0, -80, 0), Point3(0, 80, 0)],
                                      stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 40, d: 40)), LoftSpec.Station(at: 1, ring: .ellipse(w: 40, d: 40))],
                                      around: 24, steps: 32)).mesh()
        let carried = plain.addresses.map { a -> CarriedShare in
            let c = min(max((a.x - 0.4) / 0.2, 0), 1)
            return self.shares((c * c * (3 - 2 * c), 0))
        }
        return SurfaceMesh(positions: plain.positions, normals: plain.normals, indices: plain.indices, addresses: plain.addresses, sunk: plain.sunk,
                           carried: shares ? carried : nil)
    }

    func item(_ mesh: SurfaceMesh, bones: SurfaceBones?) -> FramePlan.Item { painting.item(mesh, bones: bones) }

    /// The upper half carried a quarter turn about z at the origin: the painted silhouette holds the CPU's carried
    /// points, lying along -x, and leaves the place it stood along +y bare.
    func testAPaintedCarryHoldsTheTwinsPoints() throws {
        let mesh = try carriedTube()
        let bones = try SurfaceBones(joints: [], carriers: [about(.origin, .near, by: 90)])
        let painted = try painting.paint([item(mesh, bones: bones)])
        func covered(_ p: Point3) -> Bool { let (x, y) = painting.projected(p); return painted.at(x, y)[3] > 250 }
        for along in [0.7, 0.8, 0.9, 0.95] {
            let p = bones.carried(Point3(0, -80 + 160 * along, 20), along: along, shares: shares((1, 0)))
            XCTAssertTrue(covered(p), "the front of the axis at \(along), carried to \(p)")
        }
        XCTAssertTrue(covered(Point3(-60, 0, 20)), "the upper half lies along -x")
        XCTAssertFalse(covered(Point3(0, 60, 0)), "and no longer along +y")
        XCTAssertTrue(covered(Point3(0, -60, 20)), "the lower half stays where it stood")
    }

    /// Carriers all at rest paint exactly as no bones: the plain path.
    func testCarriersAtRestPaintAsNone() throws {
        let mesh = try carriedTube()
        let rest = try SurfaceBones(joints: [], carriers: [.rest])
        XCTAssertEqual(try painting.paint([item(mesh, bones: rest)]).bytes, try painting.paint([item(mesh, bones: nil)]).bytes)
    }

    /// A carried surface is a draw of its own: two under one row are joined into one draw uncarried, and drawn
    /// apart carried.
    func testACarriedSurfaceIsNotJoined() throws {
        let mesh = try carriedTube()
        let bones = try SurfaceBones(joints: [], carriers: [about(.origin, .near, by: 30)])
        let paint = SurfacePaint(color: painting.red, bones: bones)
        let plain = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, SurfacePaint(color: painting.red)), .surface(mesh, SurfacePaint(color: painting.red))], route: .direct)
        let carried = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, paint), .surface(mesh, paint)], route: .direct)
        XCTAssertEqual(try painting.paint([plain]).record.surfaces, 1)
        XCTAssertEqual(try painting.paint([carried]).record.surfaces, 2)
    }

    /// A mesh that keeps no shares is never painted carried: with joints it paints as its joints alone bend it, and
    /// with none as no bones at all.
    func testAMeshWithoutSharesPaintsUncarried() throws {
        let mesh = try carriedTube(shares: false)
        let carrier = about(.origin, .near, by: 90)
        let joint = SurfaceBones.Joint(along: 0.5, at: .origin, place: about(.origin, .near, by: 45))
        let both = try SurfaceBones(joints: [joint], carriers: [carrier])
        let bent = try SurfaceBones(joints: [joint])
        XCTAssertEqual(try painting.paint([item(mesh, bones: both)]).bytes, try painting.paint([item(mesh, bones: bent)]).bytes)
        let alone = try SurfaceBones(joints: [], carriers: [carrier])
        XCTAssertEqual(try painting.paint([item(mesh, bones: alone)]).bytes, try painting.paint([item(mesh, bones: nil)]).bytes)
    }
}
