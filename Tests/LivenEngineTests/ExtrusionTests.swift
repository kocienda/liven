import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// A flat path given thickness, by numbers: its faces, its walls and their normals, a hole and a curve.
final class ExtrusionTests: XCTestCase {
    func slab(_ path: CGPath, evenOdd: Bool = false, thick: Double = 20) throws -> SurfaceMesh {
        try ExtrusionSpec(path: path, evenOdd: evenOdd, thick: thick).mesh()
    }

    /// Each triangle's three corners.
    func triangles(_ mesh: SurfaceMesh) -> [(Int, Int, Int)] {
        stride(from: 0, to: mesh.indices.count, by: 3).map { (Int(mesh.indices[$0]), Int(mesh.indices[$0 + 1]), Int(mesh.indices[$0 + 2])) }
    }

    func testASquareIsTwelveTrianglesWithAFaceOrASideNormalEach() throws {
        // A square 40 across, y down, about its origin.
        let mesh = try slab(CGPath(rect: CGRect(x: -20, y: -20, width: 40, height: 40), transform: nil))
        let all = triangles(mesh)
        XCTAssertEqual(all.count, 12, "two a face and two a side")
        var byNormal: [SIMD3<Float>: Int] = [:]
        for (a, b, c) in all {
            let n = mesh.normals[a]
            XCTAssertEqual(mesh.normals[b], n, "a square's triangle is flat-shaded")
            XCTAssertEqual(mesh.normals[c], n, "a square's triangle is flat-shaded")
            byNormal[n, default: 0] += 1
            // The triangle's own facing agrees with its normal, one way or the other.
            let p = mesh.positions
            let facing = simd_normalize(simd_cross(p[b] - p[a], p[c] - p[a]))
            XCTAssertEqual(abs(simd_dot(facing, n)), 1, accuracy: 1e-5, "the normal is square to its triangle")
        }
        let directions: [SIMD3<Float>] = [[0, 0, 1], [0, 0, -1], [1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0]]
        for d in directions { XCTAssertEqual(byNormal[d], 2, "two triangles face \(d)") }
        // The front face toward the viewer at half the thickness, the back behind.
        for (k, n) in mesh.normals.enumerated() where n.z != 0 { XCTAssertEqual(mesh.positions[k].z, 10 * n.z) }
        XCTAssertEqual(mesh.bounds.min.vector, SIMD3(-20, -20, -10))
        XCTAssertEqual(mesh.bounds.max.vector, SIMD3(20, 20, 10))
        XCTAssertTrue(mesh.addresses.allSatisfy { $0 == .zero }, "a slab has no address")
    }

    func testThePathIsYDownAndTheSlabYUp() throws {
        // A path that stands below its origin on the page stands below it in the slab.
        let mesh = try slab(CGPath(rect: CGRect(x: 0, y: 10, width: 10, height: 30), transform: nil))
        XCTAssertEqual(mesh.bounds.min.y, -40)
        XCTAssertEqual(mesh.bounds.max.y, -10)
    }

    func testAHolesWallFacesIntoTheHole() throws {
        let path = CGMutablePath()
        path.addRect(CGRect(x: -20, y: -20, width: 40, height: 40))
        path.addRect(CGRect(x: -5, y: -5, width: 10, height: 10))
        let mesh = try slab(path, evenOdd: true)
        // The wall on the hole's right edge, x = 5, faces left, into the hole; the outer right edge's faces right.
        XCTAssertEqual(wall(of: mesh, atX: 5), [SIMD3(-1, 0, 0)], "the hole's wall")
        XCTAssertEqual(wall(of: mesh, atX: 20), [SIMD3(1, 0, 0)], "the outside's wall")
        // Nothing of either face stands inside the hole.
        for (k, n) in mesh.normals.enumerated() where n.z != 0 {
            let p = mesh.positions[k]
            XCTAssertFalse(abs(p.x) < 5 - 1e-4 && abs(p.y) < 5 - 1e-4, "a face's corner in the hole at \(p)")
        }
        // Every face triangle's middle is solid: in the square and out of the hole.
        for (a, b, c) in triangles(mesh) where mesh.normals[a].z != 0 {
            let m = (mesh.positions[a] + mesh.positions[b] + mesh.positions[c]) / 3
            XCTAssertFalse(abs(m.x) < 5 && abs(m.y) < 5, "a face triangle covers the hole at \(m)")
        }
    }

    func testAWindingHoleIsAHoleToo() throws {
        // The hole drawn the other way round is a hole under the nonzero rule.
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: -20, y: -20), CGPoint(x: 20, y: -20), CGPoint(x: 20, y: 20), CGPoint(x: -20, y: 20)])
        path.closeSubpath()
        path.addLines(between: [CGPoint(x: -5, y: -5), CGPoint(x: -5, y: 5), CGPoint(x: 5, y: 5), CGPoint(x: 5, y: -5)])
        path.closeSubpath()
        let mesh = try slab(path)
        XCTAssertEqual(wall(of: mesh, atX: 5), [SIMD3(-1, 0, 0)], "the hole's wall")
    }

    /// The normals of the wall triangles that stand wholly at `x`.
    func wall(of mesh: SurfaceMesh, atX x: Float) -> Set<SIMD3<Float>> {
        var normals: Set<SIMD3<Float>> = []
        for (a, b, c) in triangles(mesh) where mesh.normals[a].z == 0 {
            guard [a, b, c].allSatisfy({ abs(mesh.positions[$0].x - x) < 1e-4 }) else { continue }
            for k in [a, b, c] { normals.insert(mesh.normals[k]) }
        }
        return normals
    }

    func testACirclesWallIsSmooth() throws {
        let mesh = try slab(CGPath(ellipseIn: CGRect(x: -50, y: -50, width: 100, height: 100), transform: nil))
        var walls = 0
        for (k, n) in mesh.normals.enumerated() where n.z == 0 {
            walls += 1
            // A smooth wall's normal at a vertex is the radius through it.
            let p = mesh.positions[k]
            let radial = simd_normalize(SIMD2(p.x, p.y))
            XCTAssertGreaterThan(simd_dot(radial, SIMD2(n.x, n.y)), 0.9999, "the wall's normal at \(p) is \(n)")
        }
        XCTAssertGreaterThan(walls, 64, "a circle's wall is many segments")
    }

    func testACornerIsCreasedAndAGentleTurnIsNot() throws {
        // A triangle's corners are sharp; a regular 24-gon's turn 15° at each.
        let triangle = CGMutablePath()
        triangle.addLines(between: [CGPoint(x: 0, y: -30), CGPoint(x: 30, y: 20), CGPoint(x: -30, y: 20)])
        triangle.closeSubpath()
        let sharp = try slab(triangle)
        // At each corner the wall's vertices keep their own segment's normal: three directions, no blend.
        let wallNormals = Set(sharp.normals.filter { $0.z == 0 }.map { SIMD3(($0.x * 1e4).rounded(), ($0.y * 1e4).rounded(), 0) })
        XCTAssertEqual(wallNormals.count, 3, "a creased triangle's wall has three normals")

        let gon = CGMutablePath()
        gon.addLines(between: (0 ..< 24).map { k in
            let a = Double(k) * .pi / 12
            return CGPoint(x: 40 * cos(a), y: 40 * sin(a))
        })
        gon.closeSubpath()
        let smooth = try slab(gon)
        for (k, n) in smooth.normals.enumerated() where n.z == 0 {
            let p = smooth.positions[k]
            XCTAssertGreaterThan(simd_dot(simd_normalize(SIMD2(p.x, p.y)), SIMD2(n.x, n.y)), 0.9999, "a 15° turn is shared")
        }
    }

    /// A curve is cut to the slab's tolerance, and straight sides are kept as written: a ring written as thirty
    /// straight sides is a slab of thirty walls, however round its writer meant it.
    func testACurveIsCutToTheToleranceAndStraightSidesAreKept() {
        let round = ExtrusionSpec(path: CGPath(ellipseIn: CGRect(x: -7, y: -7, width: 14, height: 14), transform: nil), thick: 1.2)
        let (_, curved) = Tessellator.solid(round.path, rule: .winding, tolerance: round.tolerance)
        XCTAssertEqual(curved.count, 1)
        for (i, p) in curved[0].enumerated() {
            let q = curved[0][(i + 1) % curved[0].count]
            XCTAssertLessThanOrEqual(7 - hypot(Double(p.x + q.x) / 2, Double(p.y + q.y) / 2), round.tolerance, "chord \(i)")
        }
        let sided = CGMutablePath()
        for k in 0 ..< 30 {
            let a = Double(k) * .pi / 15, p = CGPoint(x: 7 * cos(a), y: 7 * sin(a))
            if k == 0 { sided.move(to: p) } else { sided.addLine(to: p) }
        }
        sided.closeSubpath()
        let spec = ExtrusionSpec(path: sided, thick: 1.2)
        let (_, straight) = Tessellator.solid(spec.path, rule: .winding, tolerance: spec.tolerance)
        XCTAssertEqual(straight.first?.count, 30)
        // Its chords stand four times the tolerance inside the circle it was written for.
        XCTAssertGreaterThan(7 * (1 - cos(Double.pi / 30)), 3 * spec.tolerance)
    }

    func testTheCacheCutsASlabOnce() throws {
        let cache = SurfaceCache()
        let spec = ExtrusionSpec(path: CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil), thick: 4)
        let a = try cache.mesh(for: spec)
        let b = try cache.mesh(for: ExtrusionSpec(path: CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil), thick: 4))
        XCTAssertTrue(a === b, "an equal spec shares the mesh")
        XCTAssertEqual(cache.made, 1)
        let c = try cache.mesh(for: ExtrusionSpec(path: spec.path, thick: 5))
        XCTAssertFalse(a === c, "another thickness is another slab")
        XCTAssertEqual(cache.made, 2)
        XCTAssertGreaterThan(cache.heldBytes, 0)
    }

    func testASlabThatFillsNothingOrHasNoThicknessIsRefused() {
        XCTAssertThrowsError(try slab(CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil), thick: 0))
        let line = CGMutablePath()
        line.move(to: .zero)
        line.addLine(to: CGPoint(x: 10, y: 0))
        XCTAssertThrowsError(try slab(line))
    }

    func testTheToleranceIsTheSlabsOwn() {
        let small = ExtrusionSpec(path: CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 4, height: 4), transform: nil), thick: 1)
        let large = ExtrusionSpec(path: CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 800, height: 400), transform: nil), thick: 1)
        XCTAssertEqual(small.tolerance, 0.01)
        XCTAssertEqual(large.tolerance, 0.2, accuracy: 1e-12)
    }
}
