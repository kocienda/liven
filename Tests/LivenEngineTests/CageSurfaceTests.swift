import XCTest
import simd
@testable import LivenEngine

/// A cage's surface as a mesh by numbers: its vertices stand on the limit with the limit's normals, its triangles face
/// the way its normals do, a crease is drawn once a side and sharp in tone, and the shares it carries sum to at most 1.
final class CageSurfaceTests: XCTestCase {
    private func faceNormal(_ mesh: SurfaceMesh, _ t: Int) -> SIMD3<Double> {
        let p = (0..<3).map { SIMD3<Double>(mesh.positions[Int(mesh.indices[3 * t + $0])]) }
        return simd_normalize(simd_cross(p[1] - p[0], p[2] - p[0]))
    }

    func testTheMeshStandsOnTheLimit() throws {
        let (sheetPoints, sheetFaces) = CageShapes.sheet(4, leaving: [6])
        let cages = [try CageShapes.nose(),
                     try Cage(points: CageShapes.jostled(sheetPoints, by: 0.1), faces: sheetFaces)]
        for (c, cage) in cages.enumerated() {
            let surface = CageSurface(subdividing: cage.arrangement, levels: 4)
            let mesh = surface.mesh(for: cage.points)
            let limit = surface.limit.surface(for: cage.points)
            let level = surface.limit.map.arrangement
            XCTAssertEqual(mesh.indices.count, 6 * level.faces.count, "cage \(c): two triangles a face")
            XCTAssertTrue(mesh.indices.allSatisfy { Int($0) < mesh.positions.count }, "cage \(c)")
            XCTAssertTrue(mesh.addresses.allSatisfy { $0 == .zero }, "cage \(c): a cage has no address")
            XCTAssertNil(mesh.carried, "cage \(c): no shares given, none kept")
            for (v, point) in surface.vertexPoints.enumerated() {
                let p = Int(point)
                XCTAssertEqual(simd_distance(SIMD3<Double>(mesh.positions[v]), limit.positions[p].vector), 0,
                               accuracy: 1e-5, "cage \(c) vertex \(v)")
                // No crease here, so every vertex takes the limit's own normal.
                XCTAssertEqual(simd_distance(SIMD3<Double>(mesh.normals[v]), limit.normals[p].vector), 0,
                               accuracy: 1e-5, "cage \(c) vertex \(v)")
            }
            // Each triangle faces the way its corners' normals do, within a few degrees this far down.
            var worst = 0.0
            for t in 0..<mesh.indices.count / 3 {
                let n = faceNormal(mesh, t)
                for k in 0..<3 {
                    let m = SIMD3<Double>(mesh.normals[Int(mesh.indices[3 * t + k])])
                    worst = max(worst, acos(min(1, simd_dot(n, simd_normalize(m)))) * 180 / .pi)
                }
            }
            XCTAssertLessThan(worst, 12, "cage \(c): a triangle turned \(worst)° from its corners' normals")
            // The indices are the arrangement's alone, so moved points keep them.
            let moved = surface.mesh(for: CageShapes.jostled(cage.points, by: 0.05, seed: 11))
            XCTAssertEqual(moved.indices, mesh.indices, "cage \(c)")
        }
    }

    func testACreaseIsDrawnOnceASideAndSharp() throws {
        let cube = try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces, creases: CageShapes.cubeEdges)
        let surface = CageSurface(subdividing: cube.arrangement, levels: 2)
        let mesh = surface.mesh(for: cube.points)
        // Creased on every edge, the limit is the cube itself: every vertex's normal is its face's axis.
        for t in 0..<mesh.indices.count / 3 {
            let n = faceNormal(mesh, t)
            XCTAssertEqual(abs(n.x) + abs(n.y) + abs(n.z), 1, accuracy: 1e-5, "triangle \(t) lies on a face")
            for k in 0..<3 {
                let m = SIMD3<Double>(mesh.normals[Int(mesh.indices[3 * t + k])])
                XCTAssertEqual(simd_distance(m, n), 0, accuracy: 1e-5, "triangle \(t) corner \(k)")
            }
        }
        // A cube's corner is three vertices, a point on an edge two, a point inside a face one.
        var count = [Int32: Int]()
        for p in surface.vertexPoints { count[p, default: 0] += 1 }
        for corner in 0..<8 { XCTAssertEqual(count[Int32(corner)], 3, "corner \(corner)") }
        for e in 0..<cube.arrangement.edges.count { XCTAssertEqual(count[Int32(8 + e)], 2, "edge \(e)") }
        let faceFirst = 8 + cube.arrangement.edges.count
        for f in 0..<6 { XCTAssertEqual(count[Int32(faceFirst + f)], 1, "face \(f)") }

        // With its top edges alone creased, the sides stay smooth: a point on the top's rim is two vertices, one
        // facing up and one out, and a point down a side is one.
        let top = try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces, creases: CageShapes.cubeTopEdges)
        let rim = CageSurface(subdividing: top.arrangement, levels: 3)
        let drawn = rim.mesh(for: top.points)
        let corner6 = rim.vertexPoints.indices.filter { rim.vertexPoints[$0] == 6 }
        XCTAssertEqual(corner6.count, 2, "a crease point with two creases is drawn twice")
        let ups = corner6.map { SIMD3<Double>(drawn.normals[$0]) }
        XCTAssertGreaterThan(acos(simd_dot(ups[0], ups[1])) * 180 / .pi, 30, "its two sides face apart")
        XCTAssertEqual(rim.vertexPoints.filter { $0 == 0 }.count, 1, "a smooth corner is drawn once")
    }

    func testSharesSumToAtMostOne() throws {
        let cage = try CageShapes.nose()
        let surface = CageSurface(subdividing: cage.arrangement, levels: 3)
        // Each control point rides up to four of six carriers, some summing to 1 and some to less.
        var state: UInt64 = 3
        func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53)
        }
        let given = cage.points.indices.map { p -> CarriedShare in
            var s = CarriedShare.none
            let picks = (0..<4).map { _ in next() }, total = picks.reduce(0, +)
            let scale = p % 3 == 0 ? 1 / total : 0.9 / total
            for slot in 0..<4 {
                s.share[slot] = Float(picks[slot] * scale)
                s.index[slot] = UInt8((p + 2 * slot) % 6)
            }
            return s
        }
        let mesh = surface.mesh(for: cage.points, shares: given)
        let carried = try XCTUnwrap(mesh.carried)
        XCTAssertEqual(carried.count, mesh.positions.count)
        for (v, c) in carried.enumerated() {
            XCTAssertLessThanOrEqual(c.share.sum(), 1 + 1e-6, "vertex \(v)")
            XCTAssertTrue((0..<4).allSatisfy { c.share[$0] >= 0 }, "vertex \(v)")
            XCTAssertGreaterThan(c.share.sum(), 0, "vertex \(v)")
            // The four kept are the largest, in order.
            XCTAssertTrue((0..<3).allSatisfy { c.share[$0] >= c.share[$0 + 1] }, "vertex \(v)")
        }

        // Every control point wholly on one carrier: every vertex wholly on it.
        let whole = CarriedShare(share: SIMD4(1, 0, 0, 0), index: SIMD4(5, 0, 0, 0))
        for c in surface.carried(Array(repeating: whole, count: cage.points.count)) {
            XCTAssertEqual(c.share[0], 1, accuracy: 1e-6)
            XCTAssertEqual(c.index[0], 5)
            XCTAssertEqual(c.share[1], 0)
        }

        // On a sheet whose left two columns ride carrier 1, the left edge rides it wholly and the right not at all.
        let (points, faces) = CageShapes.sheet(4)
        let sheet = try Cage(points: points, faces: faces)
        let flat = CageSurface(subdividing: sheet.arrangement, levels: 3)
        let left = points.map { p in
            p.x <= 1 ? CarriedShare(share: SIMD4(1, 0, 0, 0), index: SIMD4(1, 0, 0, 0)) : .none
        }
        let flatMesh = flat.mesh(for: sheet.points, shares: left)
        for (v, c) in try XCTUnwrap(flatMesh.carried).enumerated() {
            let x = flatMesh.positions[v].x
            if x < 1e-6 { XCTAssertEqual(c.share[0], 1, accuracy: 1e-6, "vertex \(v) at x \(x)") }
            if x > 3 - 1e-6 { XCTAssertEqual(c.share.sum(), 0, "vertex \(v) at x \(x)") }
        }
    }
}
