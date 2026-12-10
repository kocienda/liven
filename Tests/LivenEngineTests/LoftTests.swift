@testable import LivenEngine
import simd
import XCTest

/// The loft by numbers: a surface from rings along an axis, every point of it addressed.
final class LoftTests: XCTestCase {
    func ring(_ at: Double, _ w: Double, _ d: Double, shift: SIMD2<Double> = .zero) -> LoftSpec.Station {
        LoftSpec.Station(at: at, ring: .ellipse(w: w, d: d), shift: shift)
    }

    func upright(_ stations: [LoftSpec.Station], around: Int = 32, steps: Int = 8) -> LoftSpec {
        LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)], stations: stations, around: around, steps: steps)
    }

    /// An egg-like loft on a bent axis, closed at both ends, with a ring of radii and a shifted middle.
    var egg: LoftSpec {
        LoftSpec(axis: [Point3(0, 0, 0), Point3(5, 40, 3), Point3(0, 90, 10), Point3(-4, 120, 6)],
                 stations: [ring(0, 0, 0),
                            LoftSpec.Station(at: 0.3, ring: .radii([30, 36, 40, 34, 28, 33]), shift: SIMD2(2, 1)),
                            ring(0.7, 50, 44, shift: SIMD2(-1, 3)),
                            ring(1, 0, 0)],
                 around: 24, steps: 6)
    }

    func assertNear(_ a: Point3, _ b: Point3, _ tolerance: Double, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThanOrEqual(a.distance(to: b), tolerance, "\(what): \(a) against \(b)", file: file, line: line)
    }

    func assertNear(_ a: Direction3, _ b: Direction3, _ tolerance: Double, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThanOrEqual(simd_distance(a.vector, b.vector), tolerance, "\(what): \(a) against \(b)", file: file, line: line)
    }

    /// The angle between two directions, in radians.
    func angle(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        atan2(simd_length(simd_cross(a, b)), simd_dot(a, b))
    }

    // MARK: Sampling

    func testSamplingHoldsTheSurfaceWithinItsTolerance() throws {
        let radius = 17.5
        let loft = try Loft(upright([ring(0, 2 * radius, 2 * radius), ring(1, 2 * radius, 2 * radius)]))
        for tolerance in [0.25, 0.0625, 0.0039] {
            let sampling = loft.sampling(within: tolerance)
            // How far the middle of a chord between two neighbors round the ring stands inside the circle.
            let sag = radius * (1 - cos(Double.pi / Double(sampling.around)))
            XCTAssertLessThanOrEqual(sag, tolerance, "\(sampling.around) around at \(tolerance)")
            XCTAssertGreaterThanOrEqual(sampling.around, 32)
            XCTAssertEqual(sampling.around % 4, 0)
            XCTAssertEqual(sampling.steps, 8, "a straight wall needs no more steps")
        }
        XCTAssertEqual(loft.sampling(within: 0.25).around, 32, "the written sampling is enough for a quarter px")
        let fine = loft.sampling(within: 0.0039).around
        XCTAssertTrue((140 ... 160).contains(fine), "\(fine) around")
    }

    func testSamplingFollowsACurveAlong() throws {
        // A ball: its wall curves along as it does around, so a finer tolerance asks for more steps.
        let ball = try Loft(upright([ring(0, 0, 0), ring(0.15, 71, 71), ring(0.5, 100, 100), ring(0.85, 71, 71), ring(1, 0, 0)]))
        let loose = ball.sampling(within: 4), fine = ball.sampling(within: 0.01)
        XCTAssertEqual(loose.steps, 8)
        XCTAssertGreaterThan(fine.steps, 8)
        let sized = try Loft(LoftSpec(axis: ball.spec.axis, stations: ball.spec.stations, around: fine.around, steps: fine.steps))
        XCTAssertLessThan(sized.gridStep(at: SurfaceAddress(0.5, 0)), ball.gridStep(at: SurfaceAddress(0.5, 0)))
    }

    func testSamplingLaysEachStretchByItsOwnBend() throws {
        // A dome on a long straight tube: the dome's two stretches curve along and the tube's last does not.
        let loft = try Loft(upright([ring(0, 0, 0), ring(0.1, 142, 142), ring(0.2, 200, 200), ring(0.5, 200, 200), ring(1, 200, 200)]))
        let tolerance = 0.02
        let sampling = loft.sampling(within: tolerance)
        XCTAssertEqual(sampling.each.count, 4, "one a stretch between two stations")
        XCTAssertGreaterThan(sampling.each[0], 8)
        XCTAssertGreaterThan(sampling.each[1], 8)
        XCTAssertEqual(sampling.each[3], 8, "the straight tube keeps the written steps")
        XCTAssertEqual(sampling.steps, sampling.each.max())
        var spec = loft.spec
        spec.around = sampling.around
        spec.stepsEach = sampling.each
        let sized = try Loft(spec)
        XCTAssertEqual(sized.gridSize.along, sampling.each.reduce(0, +) + 1)
        // How far the worst chord between two rows stands from the surface.
        func worst(_ loft: Loft) -> Double {
            let addresses = loft.gridAddresses, around = loft.gridSize.around
            var worst = 0.0
            for i in 0 ..< addresses.count - around {
                let a = addresses[i], b = addresses[i + around]
                let chord = (loft.point(at: a).vector + loft.point(at: b).vector) / 2
                worst = max(worst, simd_distance(chord, loft.point(at: SurfaceAddress((a.along + b.along) / 2, a.around)).vector))
            }
            return worst
        }
        // Laid evenly at the most any stretch needs, the same surface takes more rows and is held no nearer.
        spec.stepsEach = []
        spec.steps = sampling.steps
        let even = try Loft(spec)
        XCTAssertLessThan(Double(sized.gridSize.along), 0.8 * Double(even.gridSize.along))
        XCTAssertLessThanOrEqual(worst(sized), tolerance, "every chord between two rows stands within the tolerance")
        XCTAssertLessThanOrEqual(worst(even), tolerance)
        // A spec that gives steps for the wrong count of stretches is refused.
        spec.stepsEach = [8, 8]
        XCTAssertThrowsError(try Loft(spec))
    }

    func testSamplingKeepsItsCaps() throws {
        let stations = (0 ..< 24).map { k in ring(Double(k) / 23, 40 + 30 * sin(Double(k)), 40 + 30 * cos(Double(k))) }
        let loft = try Loft(upright(stations))
        let sampling = loft.sampling(within: 1e-6)
        XCTAssertLessThanOrEqual(sampling.around, 256)
        XCTAssertLessThanOrEqual(sampling.steps, 64)
        XCTAssertGreaterThanOrEqual(sampling.around, 32)
        XCTAssertGreaterThanOrEqual(sampling.steps, 8)
        XCTAssertNoThrow(try Loft(LoftSpec(axis: loft.spec.axis, stations: stations, around: sampling.around, steps: sampling.steps)))
    }

    func testAWrittenSamplingIsAFloor() throws {
        let loft = try Loft(upright([ring(0, 35, 35), ring(1, 35, 35)], around: 96, steps: 12))
        let sampling = loft.sampling(within: 10)
        XCTAssertEqual(sampling.around, 96)
        XCTAssertEqual(sampling.steps, 12)
    }

    // MARK: Addresses

    func testACylinderIsRoundAndUpright() throws {
        let loft = try Loft(upright([ring(0, 40, 40), ring(1, 40, 40)]))
        assertNear(loft.point(at: SurfaceAddress(0.5, 0)), Point3(0, 50, 20), 1e-6, "the front halfway up")
        assertNear(loft.point(at: SurfaceAddress(0.5, 90)), Point3(20, 50, 0), 1e-6, "a quarter round")
        assertNear(loft.normal(at: SurfaceAddress(0.5, 90)), Direction3(1, 0, 0), 1e-6, "the normal a quarter round")
    }

    func testARootedAxisLeavesAlongTheNormal() throws {
        let host = try Loft(upright([ring(0, 40, 40), ring(1, 40, 40)]))
        let address = SurfaceAddress(0.5, 90)
        let lock = try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 0, 30)], stations: [ring(0, 6, 6), ring(1, 6, 6)]).rooted(on: host, at: address))
        // The axis is the middle of each ring: the two sides of a ring at its front and back.
        func middle(_ along: Double) -> SIMD3<Double> {
            (lock.point(at: SurfaceAddress(along, 0)).vector + lock.point(at: SurfaceAddress(along, 180)).vector) / 2
        }
        assertNear(Point3(middle(0)), host.point(at: address), 1e-6, "the lock starts on its host")
        let tangent = Direction3(simd_normalize(middle(0.1) - middle(0)))
        assertNear(tangent, host.normal(at: address), 1e-6, "the lock leaves along the host's normal")
    }

    func testAnEllipseRingIsItsWidthAcrossAndItsDepthForward() throws {
        let loft = try Loft(upright([ring(0, 60, 20), ring(1, 60, 20)]))
        assertNear(loft.point(at: SurfaceAddress(0.25, 0)), Point3(0, 25, 10), 1e-6, "the front, half the depth forward")
        assertNear(loft.point(at: SurfaceAddress(0.25, 90)), Point3(30, 25, 0), 1e-6, "the side, half the width across")
    }

    func testAClosedEndHasItsNormalAlongTheAxis() throws {
        let loft = try Loft(upright([ring(0, 0, 0), ring(1, 40, 40)], around: 16, steps: 2))
        assertNear(loft.point(at: SurfaceAddress(0, 30)), Point3(0, 0, 0), 1e-9, "the closed end, a point")
        assertNear(loft.normal(at: SurfaceAddress(0, 30)), Direction3(0, -1, 0), 1e-9, "the normal at the closed end")
        let mesh = loft.mesh()
        // No cap at the closed end, a cap of its own vertices at the open one: its ring closed on a copy of its
        // first vertex and a middle a triangle. Each of the grid's three rows closes on a copy of its own.
        XCTAssertEqual(mesh.positions.count, 3 * 16 + 3 + (17 + 16))
        for k in 0 ..< 16 { XCTAssertEqual(mesh.normals[k], SIMD3(0, -1, 0)) }
    }

    func testAFlatCapIsCapped() throws {
        let mesh = try Loft(upright([ring(0, 40, 40), ring(1, 40, 40)], around: 16, steps: 2)).mesh()
        XCTAssertEqual(mesh.positions.count, 3 * 16 + 3 + 2 * (17 + 16))
        XCTAssertEqual(mesh.indices.count, 2 * 16 * 6 + 2 * 16 * 3)
        let starts = zip(mesh.positions, mesh.normals).filter { $0.0 == SIMD3(0, 0, 0) }
        XCTAssertEqual(starts.map(\.1), Array(repeating: SIMD3(0, -1, 0), count: 16), "the bottom cap's middles, facing down the axis")
        let ends = zip(mesh.positions, mesh.normals).filter { $0.0 == SIMD3(0, 100, 0) }
        XCTAssertEqual(ends.map(\.1), Array(repeating: SIMD3(0, 1, 0), count: 16), "the top cap's middles, facing up it")
        // Each cap's ring is its own, every vertex facing along the axis.
        XCTAssertEqual(mesh.normals.filter { $0 == SIMD3(0, -1, 0) }.count, 17 + 16)
        XCTAssertEqual(mesh.normals.filter { $0 == SIMD3(0, 1, 0) }.count, 17 + 16)
        // Each of a cap's middles at the around between its triangle's two ring vertices, on the cap's along.
        let middles = zip(mesh.positions, mesh.addresses).filter { $0.0 == SIMD3(0, 0, 0) }.map(\.1)
        XCTAssertEqual(middles, (0 ..< 16).map { SIMD2<Float>(0, Float(360 * (Double($0) + 0.5) / 16)) })
    }

    /// A cap's triangles and the grid's are those of a mesh with no copies: each triangle's corners stand where they
    /// stood, so the picture is the same.
    func testTheCopiesStandWhereTheirOriginalsDo() throws {
        let mesh = try Loft(upright([ring(0, 40, 40), ring(1, 40, 40)], around: 16, steps: 2)).mesh()
        let corners = Set(mesh.indices.map { k -> [Float] in let p = mesh.positions[Int(k)]; return [p.x, p.y, p.z] })
        let grid = Set((0 ..< 3 * 16).map { k -> [Float] in let p = mesh.positions[k]; return [p.x, p.y, p.z] })
        XCTAssertEqual(corners, grid.union([[0, 0, 0], [0, 100, 0]]), "every corner a grid vertex or a cap's middle")
    }

    func testTheFrameAtAnAddressIsAroundAlongAndOut() throws {
        let loft = try Loft(egg)
        for address in [SurfaceAddress(0.2, 10), SurfaceAddress(0.5, 135), SurfaceAddress(0.8, 290)] {
            let m = loft.frame(at: address).matrix
            let x = SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z)
            let y = SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z)
            let z = SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z)
            for (name, c) in [("x", x), ("y", y), ("z", z)] { XCTAssertEqual(simd_length(c), 1, accuracy: 1e-9, "\(name) is unit") }
            XCTAssertEqual(simd_dot(x, y), 0, accuracy: 1e-9)
            XCTAssertEqual(simd_dot(y, z), 0, accuracy: 1e-9)
            XCTAssertEqual(simd_dot(z, x), 0, accuracy: 1e-9)
            assertNear(Direction3(z), loft.normal(at: address), 1e-9, "z is the normal")
            XCTAssertGreaterThan(simd_dot(x, loft.tangents(at: address).around.vector), 0.9, "x is around")
            XCTAssertGreaterThan(simd_dot(y, loft.tangents(at: address).along.vector), 0.9, "y is along")
            assertNear(Point3(SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z)), loft.point(at: address), 1e-9, "it stands on the point")
        }
    }

    /// An axis bent through a quarter circle, from up toward the front: the ring's front turns with the bend and no
    /// more, so the front at the end is the start's turned as the axis turned.
    func testACurvedAxisCarriesItsRingsWithoutTwist() throws {
        let axis = (0 ... 6).map { k -> Point3 in
            let a = Double(k) / 6 * .pi / 2
            return Point3(0, 100 * sin(a), 100 - 100 * cos(a))
        }
        let loft = try Loft(LoftSpec(axis: axis, stations: [ring(0, 20, 20), ring(1, 20, 20)]))
        let start = loft.tangents(at: SurfaceAddress(0, 0)).along.vector, end = loft.tangents(at: SurfaceAddress(1, 0)).along.vector
        let turned = simd_quatd(from: start, to: end).act(loft.normal(at: SurfaceAddress(0, 0)).vector)
        assertNear(loft.normal(at: SurfaceAddress(1, 0)), Direction3(turned), 1e-3, "the front at the end")
        XCTAssertEqual(simd_dot(loft.normal(at: SurfaceAddress(1, 0)).vector, end), 0, accuracy: 1e-3, "the front at the end is square to the axis there")
        XCTAssertLessThan(loft.normal(at: SurfaceAddress(1, 0)).y, -0.95, "the front has turned from forward to down with the bend")
    }

    // MARK: A straight, tilted axis

    /// Straight axes tilted out of the upright, each standing well to one side of its space's origin, where a
    /// point's rounding is largest against the axis's length: a collar's far from a head's joint among them.
    var tilted: [[Point3]] {
        [[Point3(0, -1.5, -7.7), Point3(0, 1.5, -7.5)],
         [Point3(0, -60, -306.1), Point3(0, 60, -301.9)],
         [Point3(211.3, -40.7, 0.9), Point3(214.9, 33.1, 6.7)]]
    }

    /// The front of the ring at `along`: the unit way from the straight axis's line to the surface at `around` 0.
    func rowFront(_ loft: Loft, _ axis: [Point3], along: Double) -> SIMD3<Double> {
        let a = axis.first!.vector, way = simd_normalize(axis.last!.vector - a)
        let p = loft.point(at: SurfaceAddress(along, 0)).vector
        let out = p - (a + simd_dot(p - a, way) * way)
        return simd_normalize(out)
    }

    /// Every row of the grid, and the places a rounding to either side of it, keep one front. It reads the surface's
    /// point and not its normal: a normal is a difference of the surface a little way to either side of a row, and
    /// never meets the row's own frame.
    func assertOneFront(_ axis: [Point3], _ what: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let steps = 8
        let loft = try Loft(LoftSpec(axis: axis, stations: [ring(0, 14, 20), ring(1, 14, 20)], steps: steps))
        let first = rowFront(loft, axis, along: 0)
        var worst = 0.0
        for k in 0 ... steps {
            let along = Double(k) / Double(steps)
            for nudge in [-1e-13, 0, 1e-13] where (0 ... 1).contains(along + nudge) {
                worst = max(worst, simd_distance(rowFront(loft, axis, along: along + nudge), first))
            }
        }
        XCTAssertLessThanOrEqual(worst, 1e-6, "\(what): a row's front parts from the first row's by \(worst)", file: file, line: line)
    }

    func testATiltedStraightAxisKeepsEveryRowsFront() throws {
        for (k, axis) in tilted.enumerated() { try assertOneFront(axis, "tilt \(k + 1)") }
    }

    func testThreeCollinearPointsLoftAsTwo() throws {
        for (k, axis) in tilted.enumerated() {
            let a = axis[0].vector, b = axis[1].vector
            try assertOneFront([axis[0], Point3(a + 0.37 * (b - a)), axis[1]], "tilt \(k + 1) through a third point")
        }
    }

    /// A tilted tube of one round ring is a tube: every vertex of its grid stands the ring's radius from the axis's
    /// line, and each column of the grid lies on one line parallel to the axis.
    func testATiltedTubesMeshIsATube() throws {
        for (k, axis) in tilted.enumerated() {
            let a = axis[0].vector, way = simd_normalize(axis[1].vector - a)
            let size = simd_distance(a, axis[1].vector) / 3, around = 32
            let loft = try Loft(LoftSpec(axis: axis, stations: [ring(0, size, size), ring(1, size, size)], around: around))
            let positions = loft.mesh().positions.map { SIMD3<Double>($0) }
            let rows = loft.gridAddresses.count / around
            // A vertex is held as a `Float`, a few millionths of where its axis stands.
            let slack = 1e-3 * max(1, size / 40)
            for r in 0 ..< rows {
                for c in 0 ..< around {
                    let p = positions[r * around + c]
                    let out = p - (a + simd_dot(p - a, way) * way)
                    XCTAssertEqual(simd_length(out), size / 2, accuracy: slack, "tilt \(k + 1): row \(r), column \(c) is not on the tube")
                    let run = p - positions[c]
                    XCTAssertLessThanOrEqual(simd_length(run - simd_dot(run, way) * way), slack, "tilt \(k + 1): row \(r), column \(c) has left its column's line")
                }
            }
        }
    }

    /// Every vertex of the grid stands on the surface at its own address, as near as a `Float` holds it, and faces as
    /// the surface does there.
    func testTheMeshStandsOnTheSurface() throws {
        let loft = try Loft(egg)
        let mesh = loft.mesh()
        let addresses = loft.gridAddresses
        // A closed loft is its grid and a copy of each row's first vertex, at 360°.
        let rows = addresses.count / 24
        XCTAssertEqual(addresses.count + rows, mesh.positions.count, "a closed loft is its grid and its seam")
        for (k, address) in addresses.enumerated() {
            let p = loft.point(at: address), v = mesh.positions[k]
            let got = Point3(Double(v.x), Double(v.y), Double(v.z))
            assertNear(got, p, 1e-6 * max(1, simd_length(p.vector)), "vertex \(k)")
            XCTAssertLessThanOrEqual(angle(SIMD3<Double>(mesh.normals[k]), loft.normal(at: address).vector), 1e-3, "the normal of vertex \(k)")
            XCTAssertEqual(mesh.addresses[k], SIMD2<Float>(Float(address.along), Float(address.around)), "the address of vertex \(k)")
        }
        for r in 0 ..< rows {
            let k = addresses.count + r
            XCTAssertEqual(mesh.positions[k], mesh.positions[r * 24], "the seam of row \(r) stands on its first vertex")
            XCTAssertEqual(mesh.normals[k], mesh.normals[r * 24])
            XCTAssertEqual(mesh.addresses[k], SIMD2<Float>(mesh.addresses[r * 24].x, 360), "the seam of row \(r) is at 360°")
        }
        XCTAssertGreaterThan(loft.finestStep, 0)
    }

    // MARK: Refusals

    func testWhatALoftRefuses() {
        let two = [ring(0, 10, 10), ring(1, 10, 10)]
        let cases: [(LoftSpec, String)] = [
            (LoftSpec(axis: [Point3(0, 0, 0)], stations: two), "2 or more axis points"),
            (upright([ring(0, 10, 10)]), "2 or more rings"),
            (upright([ring(0.1, 10, 10), ring(1, 10, 10)]), "first ring must stand at 0"),
            (upright([ring(0, 10, 10), ring(0.9, 10, 10)]), "last ring must stand at 1"),
            (upright([ring(0, 10, 10), ring(0.5, 10, 10), ring(0.5, 10, 10), ring(1, 10, 10)]), "increasing shares"),
            (upright([ring(0, -10, 10), ring(1, 10, 10)]), "negative size"),
            (upright([ring(0, 10, 10), LoftSpec.Station(at: 1, ring: .radii([10, -1, 10]))]), "negative radius"),
            (upright([ring(0, 10, 10), LoftSpec.Station(at: 1, ring: .radii([10, 10]))]), "3 or more radii"),
            (upright(two, around: 7), "around must be from 8 to 256"),
            (upright(two, around: 257), "around must be from 8 to 256"),
            (upright(two, steps: 0), "steps must be from 1 to 64"),
            (upright(two, steps: 65), "steps must be from 1 to 64"),
            (upright(Array(repeating: 0, count: 40).enumerated().map { ring(Double($0.offset) / 39, 10, 10) }, around: 256, steps: 64), "more than 65536"),
            (LoftSpec(axis: [Point3(5, 5, 5), Point3(5, 5, 5)], stations: two), "axis has no length"),
        ]
        for (spec, words) in cases {
            XCTAssertThrowsError(try Loft(spec), words) { error in
                XCTAssertTrue("\(error)".contains(words), "\(error) should say \(words)")
            }
        }
    }

    // MARK: The cache

    /// Two asks of one cache with equal specs share one mesh, lofted once.
    func testOneSpecIsLoftedOnce() throws {
        let cache = SurfaceCache()
        let before = cache.made
        let (_, first) = try cache.mesh(for: egg)
        let (_, second) = try cache.mesh(for: egg)
        XCTAssertTrue(first === second)
        XCTAssertEqual(cache.made, before + 1)
    }
}
