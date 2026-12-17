import XCTest
import simd
@testable import LivenEngine

/// Art laid on a surface by its chart, held by numbers: each corner where the chart's triangle under it puts it, a
/// quarter px off along the normal painted there, with its shares blended, and art past the chart's edge left out.
final class ChartArtTests: XCTestCase {
    /// A flat square 20 px a side in z = 0, its chart its own x and y, as two triangles; its left half goes with
    /// carrier 1 and its right with carrier 2.
    func square() -> SurfaceMesh {
        let corners: [SIMD2<Float>] = [[0, 0], [20, 0], [20, 20], [0, 20]]
        let shares = corners.map { CarriedShare(share: SIMD4(1, 0, 0, 0), index: SIMD4($0.x < 10 ? 1 : 2, 0, 0, 0)) }
        return SurfaceMesh(positions: corners.map { SIMD3($0.x, $0.y, 0) }, normals: Array(repeating: SIMD3(0, 0, 1), count: 4),
                           indices: [0, 1, 2, 0, 2, 3], carried: shares, lay: corners)
    }

    func testAPlaceIsFoundInTheTriangleThatHoldsIt() throws {
        let mesh = square()
        defer { withExtendedLifetime(mesh) {} }
        let locator = try XCTUnwrap(mesh.chartLocator)
        let found = try XCTUnwrap(locator.point(at: SIMD2(5, 2)))
        XCTAssertEqual(found.point.x, 5, accuracy: 1e-9)
        XCTAssertEqual(found.point.y, 2, accuracy: 1e-9)
        XCTAssertEqual(found.weights.sum(), 1, accuracy: 1e-12)
        XCTAssertNil(locator.point(at: SIMD2(25, 5)), "off the chart")
        XCTAssertNotNil(locator.point(at: SIMD2(10, 10)), "on the edge two triangles share")
    }

    func testArtStandsWhereTheChartPutsItALiftOffTheSurface() throws {
        let mesh = square()
        defer { withExtendedLifetime(mesh) {} }
        let locator = try XCTUnwrap(mesh.chartLocator)
        // A triangle in art px, y down, about (10, 10): its corners land at (10, 10), (15, 10) and (10, 5).
        let art = SurfaceArt.lift(triangles: [[0, 0], [5, 0], [0, 5]], chart: locator, at: SIMD2(10, 10), tolerance: 0.25)
        XCTAssertFalse(art.indices.isEmpty)
        for p in art.positions {
            XCTAssertEqual(Double(p.z), SurfaceArt.lift, accuracy: 1e-6, "a lift off the surface")
            XCTAssertTrue((10 - 1e-4 ... 15 + 1e-4).contains(Double(p.x)) && (5 - 1e-4 ... 10 + 1e-4).contains(Double(p.y)), "\(p)")
        }
        for n in art.normals { XCTAssertEqual(n, SIMD3(0, 0, 1)) }
        let first = try XCTUnwrap(art.positions.firstIndex { abs($0.x - 15) < 1e-5 && abs($0.y - 10) < 1e-5 }, "y down on the art is down the chart")
        // In the triangle (0, 0), (20, 0), (20, 20) its shares are a quarter, a quarter and a half: the corner on the
        // left half gives carrier 1 its quarter.
        XCTAssertEqual(art.carried?[first].index.x, 2, "most of it goes with carrier 2")
        XCTAssertEqual(art.carried?[first].share.x ?? 0, 0.75, accuracy: 1e-6)
        XCTAssertEqual(art.carried?[first].index.y, 1)
        XCTAssertEqual(art.carried?[first].share.y ?? 0, 0.25, accuracy: 1e-6)
        XCTAssertEqual(art.lay?.count, art.positions.count)
    }

    func testArtPastTheChartsEdgeIsLeftOut() throws {
        let mesh = square()
        defer { withExtendedLifetime(mesh) {} }
        let locator = try XCTUnwrap(mesh.chartLocator)
        // A square of art 10 px a side about (16, 10), so its right 6 px stand off the chart.
        let art = SurfaceArt.lift(triangles: [[0, 0], [10, 0], [10, 10], [0, 0], [10, 10], [0, 10]], chart: locator, at: SIMD2(16, 15), tolerance: 0.25)
        XCTAssertFalse(art.indices.isEmpty, "what lies on the chart is drawn")
        XCTAssertTrue(art.positions.allSatisfy { $0.x <= 20 + 1e-4 }, "nothing stands past the edge")
        XCTAssertGreaterThan(art.positions.map(\.x).max() ?? 0, 19.5, "cut close to the edge")
    }
}
