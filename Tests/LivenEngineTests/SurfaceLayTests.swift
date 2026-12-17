import CoreGraphics
import Foundation
@testable import LivenEngine
import simd
import XCTest

/// Where each vertex lies on its surface in px (`lay`) and how the surface bends there (`bend`), on shapes whose
/// answers are known.
final class SurfaceLayTests: XCTestCase {
    /// A cylinder 100 across and 120 tall, along y.
    func cylinder() throws -> Loft {
        let ring = LoftSpec.Ring.ellipse(w: 100, d: 100)
        return try Loft(LoftSpec(axis: [Point3(0, -60, 0), Point3(0, 60, 0)], stations: [.init(at: 0, ring: ring), .init(at: 1, ring: ring)],
                                 around: 48, steps: 4))
    }

    /// A loft is laid round each ring from its seam and down each column from its first ring, in px.
    func testALoftIsLaidRoundAndDownInPx() throws {
        let mesh = try cylinder().mesh()
        let lay = try XCTUnwrap(mesh.lay)
        var checked = 0
        for k in mesh.positions.indices {
            let p = mesh.positions[k]
            guard hypot(p.x, p.z) > 49.9 else { continue }  // the side, not a cap's middle
            let a = mesh.addresses[k]
            XCTAssertEqual(Double(lay[k].x), 50 * Double(a.y) * .pi / 180, accuracy: 0.2, "round at \(a)")
            XCTAssertEqual(Double(lay[k].y), 120 * Double(a.x), accuracy: 0.2, "down at \(a)")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 100)
        // Round a whole ring is its circumference, which the seam's second column closes on.
        let whole = try cylinder().lays([SIMD2(0.5, 360)])[0]
        XCTAssertEqual(Double(whole.x), 100 * .pi, accuracy: 0.2)
        XCTAssertEqual(Double(whole.y), 60, accuracy: 0.05)
    }

    /// A shell is laid as its host is at its address.
    func testAShellIsLaidAsItsHost() throws {
        let host = try cylinder()
        let square = CGPath(rect: CGRect(x: -20, y: -15, width: 40, height: 30), transform: nil)
        let shell = try Shell(ShellSpec(address: SurfaceAddress(0.5, 90), path: square, rise: 3, edge: .round, lip: 4, tolerance: 0.25, maxEdge: 4), on: host)
        let lay = try XCTUnwrap(shell.mesh.lay)
        XCTAssertEqual(lay, host.lays(shell.mesh.addresses))
    }

    /// The bend of a ball is one over its radius everywhere, positive since it is convex; turned inside out, the
    /// same less; and a flat sheet bends nowhere.
    func testABallBendsByOneOverItsRadius() {
        let r: Float = 40
        let (positions, indices) = Self.ball(radius: r, rows: 24, columns: 48)
        let outward = positions.map { simd_normalize($0) }
        let bend = SurfaceBend.worked(positions: positions, normals: outward, indices: indices)
        for k in positions.indices where abs(positions[k].y) < 0.8 * r {
            XCTAssertEqual(bend[k], 1 / r, accuracy: 0.002, "at \(positions[k])")
        }
        let inward = SurfaceBend.worked(positions: positions, normals: outward.map { -$0 }, indices: indices)
        for k in positions.indices where abs(positions[k].y) < 0.8 * r {
            XCTAssertEqual(inward[k], -1 / r, accuracy: 0.002)
        }
        let flat = SurfaceBend.worked(positions: [SIMD3(0, 0, 0), SIMD3(10, 0, 0), SIMD3(0, 10, 0), SIMD3(10, 10, 0)],
                                      normals: Array(repeating: SIMD3(0, 0, 1), count: 4), indices: [0, 1, 2, 2, 1, 3])
        XCTAssertEqual(flat, [0, 0, 0, 0])
    }

    /// A slab's faces are laid by its path's own x and y, its walls by the length round the outline and the depth
    /// from the front face; its edges, convex, bend outward, and its twin vertices at an edge bend alike.
    func testASlabIsLaidByItsPathAndBendsAtItsEdges() throws {
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 40), transform: nil)
        let mesh = try ExtrusionSpec(path: path, thick: 10).mesh()
        let lay = try XCTUnwrap(mesh.lay)
        var faces = 0, walls = 0
        for k in mesh.positions.indices {
            let p = mesh.positions[k], n = mesh.normals[k]
            if abs(n.z) > 0.5 {
                XCTAssertEqual(lay[k].x, p.x, accuracy: 1e-4)
                XCTAssertEqual(lay[k].y, -p.y, accuracy: 1e-4, "the path's own y, down")
                faces += 1
            } else {
                XCTAssertEqual(lay[k].y, 5 - p.z, accuracy: 1e-4, "the depth from the front face")
                XCTAssertTrue((0 ... 280.001).contains(lay[k].x), "round the outline, at most its length: \(lay[k].x)")
                walls += 1
            }
        }
        XCTAssertGreaterThan(faces, 0)
        XCTAssertGreaterThan(walls, 0)
        let bend = mesh.bend
        XCTAssertTrue(bend.allSatisfy { $0 >= -1e-6 }, "a box bends nowhere inward")
        // Every vertex at one corner, of a face or a wall, is one point and bends as one.
        let corner = mesh.positions.indices.filter { simd_distance(mesh.positions[$0], SIMD3(0, 0, 5)) < 1e-4 }
        XCTAssertGreaterThan(corner.count, 1)
        XCTAssertGreaterThan(bend[corner[0]], 0)
        for k in corner { XCTAssertEqual(bend[k], bend[corner[0]], accuracy: 1e-6) }
    }

    /// A cage's surface has no lay to give; its bend is worked from its triangles all the same.
    func testASurfaceWithNoLayCarriesZerosAndItsBend() throws {
        let mesh = SurfaceMesh(positions: [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(0, 1, 0)], normals: Array(repeating: SIMD3(0, 0, 1), count: 3),
                               indices: [0, 1, 2])
        XCTAssertNil(mesh.lay)
        XCTAssertEqual(mesh.bend, [0, 0, 0])
    }

    /// Surfaces joined into one draw keep each one's lay and bend, and a surface opened for its shares keeps both.
    func testJoinedAndOpenedSurfacesKeepTheirLayAndBend() throws {
        let a = try cylinder().mesh()
        let b = SurfaceMesh(positions: [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(0, 1, 0)], normals: Array(repeating: SIMD3(0, 0, 1), count: 3),
                            indices: [0, 1, 2])
        let joined = SurfaceJoins.shared.joined([a, b])
        let lay = try XCTUnwrap(joined.lay)
        XCTAssertEqual(Array(lay.prefix(a.positions.count)), try XCTUnwrap(a.lay))
        XCTAssertEqual(Array(lay.suffix(3)), [.zero, .zero, .zero])
        XCTAssertEqual(joined.bend, a.bend + b.bend)
        let opened = a.opened([Float](repeating: 0.5, count: a.positions.count))
        XCTAssertEqual(opened.lay, a.lay)
        XCTAssertEqual(opened.bend, a.bend)
    }

    /// A UV ball of `radius` about the origin, `rows` bands from pole to pole and `columns` round, its seam's
    /// vertices twinned as a loft's are.
    static func ball(radius: Float, rows: Int, columns: Int) -> ([SIMD3<Float>], [UInt32]) {
        var positions: [SIMD3<Float>] = []
        for r in 0 ... rows {
            let phi = Float.pi * Float(r) / Float(rows)
            for c in 0 ... columns {
                let theta = 2 * Float.pi * Float(c) / Float(columns)
                positions.append(radius * SIMD3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)))
            }
        }
        var indices: [UInt32] = []
        for r in 0 ..< rows {
            for c in 0 ..< columns {
                let a = UInt32(r * (columns + 1) + c), b = a + 1, d = a + UInt32(columns + 1), e = d + 1
                indices += [a, d, b, b, d, e]
            }
        }
        return (positions, indices)
    }
}
