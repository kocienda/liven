@testable import LivenEngine
import simd
import XCTest

/// A loft's rings worked from a wrap of placed surfaces, by numbers on plain solids: the cover as a true offset, the
/// bridge as a ball rolled over it, the ends by their poles and the misses.
final class WrapTests: XCTestCase {
    /// A sphere whose every vertex lies on it, cut finely enough that no point of it stands more than `within` px
    /// inside the true sphere.
    func sphere(center: SIMD3<Double> = .zero, radius: Double, within: Double = 0.01, depth: Double = 0) -> WrapSource {
        let rings = Int((Double.pi / acos(1 - within / radius)).rounded(.up)), around = 2 * rings
        var positions: [SIMD3<Double>] = [], indices: [UInt32] = []
        for i in 0 ... rings {
            let polar = Double.pi * Double(i) / Double(rings)
            for j in 0 ..< around {
                let azimuth = 2 * Double.pi * Double(j) / Double(around)
                positions.append(center + radius * SIMD3(sin(polar) * cos(azimuth), cos(polar), sin(polar) * sin(azimuth)))
            }
        }
        func v(_ i: Int, _ j: Int) -> UInt32 { UInt32(i * around + j % around) }
        for i in 0 ..< rings {
            for j in 0 ..< around {
                if i > 0 { indices += [v(i, j), v(i + 1, j), v(i, j + 1)] }
                if i < rings - 1 { indices += [v(i + 1, j), v(i + 1, j + 1), v(i, j + 1)] }
            }
        }
        return WrapSource(positions: positions, indices: indices, depth: depth)
    }

    /// An open tube of `radius` along y from `low` to `high`, with no caps; `hole` leaves out one cell, a row and a
    /// column of its grid.
    func tube(radius: Double, low: Double, high: Double, rows: Int = 40, around: Int = 200, hole: (row: Int, column: Int)? = nil) -> WrapSource {
        var positions: [SIMD3<Double>] = [], indices: [UInt32] = []
        for i in 0 ... rows {
            let y = low + (high - low) * Double(i) / Double(rows)
            for j in 0 ..< around {
                let a = 2 * Double.pi * (Double(j) + 0.5) / Double(around)
                positions.append(SIMD3(radius * sin(a), y, radius * cos(a)))
            }
        }
        func v(_ i: Int, _ j: Int) -> UInt32 { UInt32(i * around + j % around) }
        for i in 0 ..< rows {
            for j in 0 ..< around where !(hole.map { $0.row == i && $0.column == j } ?? false) {
                indices += [v(i, j), v(i + 1, j), v(i + 1, j + 1), v(i, j), v(i + 1, j + 1), v(i, j + 1)]
            }
        }
        return WrapSource(positions: positions, indices: indices, depth: 0)
    }

    func axis(_ low: Double, _ high: Double) -> [Point3] { [Point3(0, low, 0), Point3(0, high, 0)] }

    func radii(_ station: LoftSpec.Station) -> [Double]? {
        if case let .radii(r) = station.ring { return r }
        return nil
    }

    func closes(_ station: LoftSpec.Station) -> Bool { station.ring == .ellipse(w: 0, d: 0) }

    /// The station's center height on a straight axis along y.
    func height(_ station: LoftSpec.Station, _ low: Double, _ high: Double) -> Double { low + (high - low) * station.at }

    // MARK: The cover

    func testOneSphereIsCoveredAtItsRadiusGrownByItsDepth() throws {
        let a = 40.0
        for d in [0.0, 4.0] {
            let outer = a + d, low = -outer, high = outer
            var bridged: [[Double]] = []
            for bridge in [0.0, 30.0] {
                let result = try Wrap.rings(axis: axis(low, high), front: .near, stations: 33, around: 64, bridge: bridge,
                                            sources: [sphere(radius: a, depth: d)])
                XCTAssertTrue(closes(result.stations.first!) && closes(result.stations.last!), "both ends close at their poles")
                XCTAssertEqual(result.misses, 0)
                var steep: [Double] = []
                for station in result.stations {
                    let y = height(station, low, high)
                    guard let r = radii(station) else { continue }
                    let expected = (outer * outer - y * y).squareRoot()
                    for radius in r {
                        XCTAssertLessThanOrEqual(radius, outer + 1e-9)
                        // Where a ray meets the surface at less than 60° from its normal, the facets' sag reads within the bound.
                        if expected / outer >= 0.5 {
                            XCTAssertEqual(radius, expected, accuracy: 0.05, "depth \(d), bridge \(bridge), at y \(y)")
                            steep.append(radius)
                        }
                    }
                }
                bridged.append(steep)
            }
            for (plain, closed) in zip(bridged[0], bridged[1]) {
                XCTAssertEqual(plain, closed, accuracy: 0.05, "a bridge changes nothing on a ball, depth \(d)")
            }
        }
    }

    func testACoverStandsItsDepthSquareToASlantedPlane() throws {
        // A plane through the origin facing up and toward the viewer, at 45° to a ray cast straight up.
        let n = simd_normalize(SIMD3<Double>(0, 1, 1)), u = SIMD3<Double>(1, 0, 0), w = simd_cross(n, u)
        let corners = [u + w, -u + w, -u - w, u - w].map { 200 * $0 }
        let plane = WrapSource(positions: corners, indices: [0, 1, 2, 0, 2, 3], depth: 3)
        let caster = Wrap.caster([plane])
        for x in [-20.0, 0, 15] {
            let origin = SIMD3(x, -10.0, 0)
            let t = try XCTUnwrap(Wrap.cover(caster, ray: Ray(from: Point3(origin), along: .up)!))
            let p = origin + SIMD3(0, t, 0)
            XCTAssertEqual(simd_dot(p, n), 3, accuracy: 1e-9, "the depth is measured square to the plane")
            XCTAssertGreaterThan(abs(t - 10 - 3), 0.5, "and not along the ray")
        }
    }

    // MARK: The bridge

    func testABridgeSpansTheWaistBetweenTwoSpheres() throws {
        let a = 40.0, c = 20.0
        func waist(depth d: Double, bridge: Double) throws -> (waist: [Double], widest: Double) {
            let end = c + a + d
            let result = try Wrap.rings(axis: axis(-end, end), front: .near, stations: 127, around: 128, bridge: bridge,
                                        sources: [sphere(center: SIMD3(0, -c, 0), radius: a, depth: d),
                                                  sphere(center: SIMD3(0, c, 0), radius: a, depth: d)])
            XCTAssertEqual(result.misses, 0)
            let middle = result.stations[63]
            XCTAssertEqual(middle.at, 0.5, accuracy: 1e-12)
            let widest = result.stations.compactMap(radii).flatMap { $0 }.max()!
            return (try XCTUnwrap(radii(middle)), widest)
        }
        let checks: [(d: Double, bridge: Double, expected: Double)] = [
            (0, 0, (a * a - c * c).squareRoot()),
            (0, 30, ((a + 30) * (a + 30) - c * c).squareRoot() - 30),
            (4, 0, ((a + 4) * (a + 4) - c * c).squareRoot()),
            (4, 30, ((a + 4 + 30) * (a + 4 + 30) - c * c).squareRoot() - 30),
        ]
        for check in checks {
            let (ring, widest) = try waist(depth: check.d, bridge: check.bridge)
            for r in ring {
                XCTAssertEqual(r, check.expected, accuracy: 0.05, "depth \(check.d), bridge \(check.bridge)")
            }
            XCTAssertEqual(widest, a + check.d, accuracy: 0.05, "the equators are where they were, depth \(check.d), bridge \(check.bridge)")
        }
    }

    // MARK: Ends

    func testEndsCloseOnTheirPolesAndAreRefusedOffThem() throws {
        let a = 30.0
        for slack in [0.0, 0.5, -0.5] {
            let result = try Wrap.rings(axis: axis(-a - slack, a + slack), front: .near, stations: 17, around: 32, bridge: 0,
                                        sources: [sphere(radius: a, within: 0.05)])
            XCTAssertTrue(closes(result.stations.first!), "start, \(slack) past")
            XCTAssertTrue(closes(result.stations.last!), "end, \(slack) past")
        }
        for (slack, side) in [(5.0, "past"), (-5.0, "inside")] {
            XCTAssertThrowsError(try Wrap.rings(axis: [Point3(0, -a, 0), Point3(0, a + slack, 0)], front: .near, stations: 17,
                                                around: 32, bridge: 0, sources: [sphere(radius: a, within: 0.05)])) { error in
                let words = String(describing: error)
                XCTAssertTrue(words.contains("last point stands 5 px \(side) the pole"), words)
                XCTAssertTrue(words.contains("[0, 30, 0]"), words)
            }
        }
        // An open tube the axis leaves through: both ends are rings of the tube.
        let open = try Wrap.rings(axis: axis(-49, 49), front: .near, stations: 17, around: 32, bridge: 0,
                                  sources: [tube(radius: 20, low: -50, high: 50)])
        for end in [open.stations.first!, open.stations.last!] {
            let r = try XCTUnwrap(radii(end), "an open end is a ring")
            for radius in r { XCTAssertEqual(radius, 20, accuracy: 0.05) }
        }
        XCTAssertEqual(open.misses, 0)
    }

    // MARK: Misses

    func testAnAxisLeavingWhatItWrapsIsRefusedAndAStrayMissIsBlended() throws {
        XCTAssertThrowsError(try Wrap.rings(axis: axis(-49, 150), front: .near, stations: 32, around: 32, bridge: 0,
                                            sources: [tube(radius: 20, low: -50, high: 50)])) { error in
            let words = String(describing: error)
            XCTAssertTrue(words.contains("rays meet nothing it wraps"), words)
            XCTAssertTrue(words.contains("of its 1024 rays"), words)
        }
        // One cell cut out of the tube's wall, at its middle row, in front.
        // Its rows are 5 px tall, so the station at y 4.8 meets the hole and the one at 0 meets the wall below it.
        let holed = tube(radius: 20, low: -50, high: 50, rows: 20, around: 200, hole: (row: 10, column: 0))
        let result = try Wrap.rings(axis: axis(-49, 49), front: .near, stations: 33, around: 256, bridge: 0, sources: [holed])
        XCTAssertGreaterThanOrEqual(result.misses, 1, "a ray passes through the hole")
        XCTAssertLessThanOrEqual(result.misses, 4)
        XCTAssertEqual(result.rays, 33 * 256)
        for station in result.stations {
            for radius in try XCTUnwrap(radii(station)) { XCTAssertEqual(radius, 20, accuracy: 0.05) }
        }
    }

    // MARK: A lofted source

    /// A barrel lofted from three rings, capped flat at both ends, cut within `tolerance` px of its smooth surface.
    func barrel(within tolerance: Double) throws -> (loft: Loft, mesh: SurfaceMesh) {
        var spec = LoftSpec(axis: axis(-80, 80), stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 120, d: 120)),
                                                            LoftSpec.Station(at: 0.5, ring: .ellipse(w: 200, d: 160)),
                                                            LoftSpec.Station(at: 1, ring: .ellipse(w: 120, d: 120))])
        let sampling = try Loft(spec).sampling(within: tolerance)
        spec.around = sampling.around
        spec.steps = sampling.steps
        spec.stepsEach = sampling.each.allSatisfy { $0 == sampling.steps } ? [] : sampling.each
        let loft = try Loft(spec)
        return (loft, loft.mesh())
    }

    /// A source cut from a loft is read by the loft's smooth surface: its rings stand where the rings of the same
    /// loft cut as finely as a loft is cut stand, and not on the flat faces of its own triangles, which a source with
    /// no loft behind it is read by.
    func testALoftedSourceIsReadByItsSmoothSurface() throws {
        let coarse = try barrel(within: Wrap.tolerance), fine = try barrel(within: 0.002)
        XCTAssertLessThan(coarse.mesh.indices.count * 8, fine.mesh.indices.count, "the coarse cut is much the coarser")
        func rings(_ source: WrapSource) throws -> [[Double]] {
            try Wrap.rings(axis: axis(-83, 83), front: .near, stations: 17, around: 96, bridge: 0, sources: [source]).stations.compactMap(radii)
        }
        func apart(_ a: [[Double]], _ b: [[Double]]) -> Double {
            zip(a, b).reduce(0) { worst, rings in zip(rings.0, rings.1).reduce(worst) { max($0, abs($1.0 - $1.1)) } }
        }
        let truth = try rings(WrapSource(mesh: fine.mesh, depth: 3))
        let flat = WrapSource(mesh: coarse.mesh, depth: 3), smooth = WrapSource(mesh: coarse.mesh, depth: 3, loft: coarse.loft)
        XCTAssertEqual(truth.count, 15, "every ring between the two poles")
        // The ring next to each pole leaves the barrel past its cap's corner, a crease, where the triangles' answer
        // stands; every other ring leaves it through its wall.
        func wall(_ r: [[Double]]) -> [[Double]] { Array(r[1 ..< r.count - 1]) }
        let read = try rings(smooth)
        XCTAssertGreaterThan(apart(wall(try rings(flat)), wall(truth)), 0.1, "read by its triangles, the coarse cut's flats show")
        XCTAssertLessThan(apart(wall(read), wall(truth)), 0.02, "read by its loft, they do not")
        XCTAssertLessThan(apart(read, truth), 0.3, "and past a crease the wrap is still on its cover")
        // The two readings of one cut are two wraps.
        XCTAssertNotEqual(WrapKey(axis: axis(-83, 83), front: .near, stations: 17, around: 96, bridge: 0, sources: [flat]),
                          WrapKey(axis: axis(-83, 83), front: .near, stations: 17, around: 96, bridge: 0, sources: [smooth]))
    }

    // MARK: The cache

    func testOneKeyIsWorkedOutOnce() throws {
        let cache = SurfaceCache()
        let sources = [sphere(radius: 25, within: 0.1)]
        let key = WrapKey(axis: axis(-25, 25), front: .near, stations: 9, around: 16, bridge: 0, sources: sources)
        let first = try cache.wrap(for: key) { sources }
        let second = try cache.wrap(for: key) { XCTFail("a kept wrap reads no sources"); return sources }
        XCTAssertEqual(first, second)
        XCTAssertEqual(cache.made, 1)
        let deeper = [sphere(radius: 25, within: 0.1, depth: 2)]
        let other = WrapKey(axis: axis(-27, 27), front: .near, stations: 9, around: 16, bridge: 0, sources: deeper)
        XCTAssertNotEqual(key, other)
        _ = try cache.wrap(for: other) { deeper }
        XCTAssertEqual(cache.made, 2)
    }
}
