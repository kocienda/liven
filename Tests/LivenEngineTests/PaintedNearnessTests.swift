@testable import LivenEngine
import simd
import XCTest

/// The normal a made surface is painted with at the place nearest a point, by numbers on plain meshes.
final class PaintedNearnessTests: XCTestCase {
    /// A unit square in the plane z = 0, two triangles split from corner 0 to corner 2, each corner given a normal.
    func square(_ normals: [SIMD3<Float>]) -> SurfaceMesh {
        SurfaceMesh(positions: [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 1, 0)],
                    normals: normals.map { simd_normalize($0) }, indices: [0, 1, 2, 0, 2, 3])
    }

    /// A sphere of `radius` about the origin, `rings` rows between the poles and `around` columns, each vertex's
    /// normal the true one, straight out.
    func sphere(radius: Float, rings: Int, around: Int) -> SurfaceMesh {
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        for i in 0 ... rings {
            for j in 0 ... around {
                let polar = Float.pi * Float(i) / Float(rings), azimuth = 2 * Float.pi * Float(j) / Float(around)
                let n = SIMD3(sin(polar) * cos(azimuth), cos(polar), sin(polar) * sin(azimuth))
                positions.append(n * radius)
                normals.append(n)
            }
        }
        let row = UInt32(around + 1)
        for i in 0 ..< UInt32(rings) {
            for j in 0 ..< UInt32(around) {
                let a = i * row + j, b = a + row, c = b + 1, d = a + 1
                indices += [a, b, d, b, c, d]
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices)
    }

    let up = SIMD3<Float>(0, 0, 1)

    func near(_ a: SIMD3<Double>, _ b: SIMD3<Double>, within e: Double = 1e-9, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThan(simd_distance(a, b), e, "\(a) against \(b)", file: file, line: line)
    }

    func testAPointOverAVertexReadsThatVertexsNormal() throws {
        let tilted = SIMD3<Float>(1, 0, 1)
        let reader = PaintedNearness(square([up, tilted, up, up]))
        let hit = try XCTUnwrap(reader.nearest(to: SIMD3(1, 0, 3)))
        near(hit.point, SIMD3(1, 0, 0))
        XCTAssertEqual(hit.distance, 3, accuracy: 1e-12)
        near(hit.normal, simd_normalize(SIMD3<Double>(tilted)), within: 1e-6)
    }

    func testBetweenVerticesTheNormalsAreBlendedByWhereThePlaceStands() throws {
        // Corner 1 leans along x, corner 2 along y; the place a quarter of the way up the edge from 1 to 2 reads
        // three quarters of the one and a quarter of the other.
        let n1 = simd_normalize(SIMD3<Float>(1, 0, 1)), n2 = simd_normalize(SIMD3<Float>(0, 1, 1))
        let reader = PaintedNearness(square([up, n1, n2, up]))
        let hit = try XCTUnwrap(reader.nearest(to: SIMD3(1, 0.25, 2)))
        near(hit.point, SIMD3(1, 0.25, 0))
        let blended = simd_normalize(0.75 * SIMD3<Double>(n1) + 0.25 * SIMD3<Double>(n2))
        near(hit.normal, blended, within: 1e-6)

        // Inside a triangle: its middle reads the mean of its three corners.
        let middle = try XCTUnwrap(reader.nearest(to: SIMD3(2.0 / 3, 1.0 / 3, 1)))
        let mean = simd_normalize(SIMD3<Double>(up) + SIMD3<Double>(n1) + SIMD3<Double>(n2))
        near(middle.normal, mean, within: 1e-6)
    }

    func testAPointBesideTheSurfaceReadsItsNearestEdge() throws {
        let n0 = simd_normalize(SIMD3<Float>(-1, 0, 1))
        let reader = PaintedNearness(square([n0, up, up, n0]))
        let hit = try XCTUnwrap(reader.nearest(to: SIMD3(-2, 0.5, 0)))
        near(hit.point, SIMD3(0, 0.5, 0))
        XCTAssertEqual(hit.distance, 2, accuracy: 1e-12)
        near(hit.normal, simd_normalize(SIMD3<Double>(n0)), within: 1e-6)
    }

    func testOnACurvedSurfaceTheBlendFollowsTheTrueNormalCloserThanAFacet() throws {
        let reader = PaintedNearness(sphere(radius: 100, rings: 12, around: 16))
        var worstBlend = 0.0, worstFacet = 0.0
        for k in 0 ..< 40 {
            let t = Double(k) * 0.37
            let p = 104 * simd_normalize(SIMD3(cos(t) * sin(1 + t * 0.1), cos(1 + t * 0.1), sin(t) * sin(1 + t * 0.1)))
            let hit = try XCTUnwrap(reader.nearest(to: p))
            let truth = simd_normalize(hit.point)
            worstBlend = max(worstBlend, acos(min(1, simd_dot(hit.normal, truth))))
            let c = reader.corners[try XCTUnwrap(reader.rays.nearest(to: p)).triangle]
            let a = reader.points[Int(c.x)], b = reader.points[Int(c.y)], d = reader.points[Int(c.z)]
            var facet = simd_normalize(simd_cross(b - a, d - a))
            if simd_dot(facet, truth) < 0 { facet = -facet }
            worstFacet = max(worstFacet, acos(min(1, simd_dot(facet, truth))))
        }
        XCTAssertLessThan(worstBlend, worstFacet / 2, "blended \(worstBlend) rad against facets \(worstFacet) rad")
        XCTAssertLessThan(worstBlend, 0.06)
    }

    func testAPlacedSurfaceAnswersAsItsUnplacedSelfCarriedByThePlace() throws {
        let mesh = sphere(radius: 50, rings: 8, around: 12)
        let place = Transform3(turn: Turn3(about: Direction3(1, 2, 3), by: 40 * .pi / 180), move: Direction3(30, -20, 70))
        let placed = PaintedNearness(mesh, place: place)
        let bare = PaintedNearness(mesh)
        let inverse = try XCTUnwrap(place.inverse)
        for p in [SIMD3<Double>(100, 0, 0), SIMD3(0, 90, 40), SIMD3(-10, -60, 80), SIMD3(30, -20, 70)] {
            let a = try XCTUnwrap(placed.nearest(to: p))
            let local = inverse.moved(Point3(p)).vector
            let b = try XCTUnwrap(bare.nearest(to: local))
            near(a.point, place.moved(Point3(b.point)).vector, within: 1e-6)
            near(a.normal, simd_normalize(place.applied(to: Direction3(b.normal)).vector), within: 1e-6)
            XCTAssertEqual(a.distance, b.distance, accuracy: 1e-6)
        }
    }

    func testAScaledPlaceKeepsTheNormalSquareToTheSurface() throws {
        // A plane leaning at 45 degrees, stretched three times along x: its surface then leans less steeply, and the
        // normal read must stand square to it, not be the leaning normal stretched.
        let lean = simd_normalize(SIMD3<Float>(1, 0, 1))
        let mesh = SurfaceMesh(positions: [SIMD3(0, 0, 0), SIMD3(1, 0, -1), SIMD3(1, 1, -1), SIMD3(0, 1, 0)],
                               normals: [lean, lean, lean, lean], indices: [0, 1, 2, 0, 2, 3])
        let reader = PaintedNearness(mesh, place: .scale(3, 1, 1))
        let hit = try XCTUnwrap(reader.nearest(to: SIMD3(1.5, 0.5, 2)))
        let alongSurface = SIMD3<Double>(3, 0, -1)
        XCTAssertEqual(simd_dot(hit.normal, alongSurface), 0, accuracy: 1e-9)
        XCTAssertEqual(simd_length(hit.normal), 1, accuracy: 1e-9)
    }

    func testNothingIsReadPastTheReach() throws {
        let reader = PaintedNearness(square([up, up, up, up]))
        XCTAssertNil(reader.nearest(to: SIMD3(0.5, 0.5, 5), within: 4))
        let hit = try XCTUnwrap(reader.nearest(to: SIMD3(0.5, 0.5, 3), within: 4))
        XCTAssertEqual(hit.distance, 3, accuracy: 1e-12)
        // The bound changes nothing the search finds within it: the bare search answers the same.
        let free = try XCTUnwrap(reader.nearest(to: SIMD3(0.5, 0.5, 3)))
        near(free.point, hit.point)
    }

    func testABoundedSearchAgreesWithTheBareOneOverASphere() throws {
        let reader = PaintedNearness(sphere(radius: 80, rings: 10, around: 14))
        for k in 0 ..< 60 {
            let t = Double(k) * 0.53
            let r = 60 + Double(k % 7) * 8
            let p = r * simd_normalize(SIMD3(cos(t), sin(t * 1.3), sin(t)))
            let free = try XCTUnwrap(reader.nearest(to: p))
            if let bounded = reader.nearest(to: p, within: 12) {
                XCTAssertEqual(bounded.distance, free.distance, accuracy: 1e-9)
                XCTAssertLessThanOrEqual(bounded.distance, 12)
            } else {
                XCTAssertGreaterThan(free.distance, 12)
            }
        }
    }

    func testAnEmptySurfaceAnswersNothing() {
        let reader = PaintedNearness(SurfaceMesh(positions: [], normals: [], indices: []))
        XCTAssertNil(reader.nearest(to: .zero))
    }
}
