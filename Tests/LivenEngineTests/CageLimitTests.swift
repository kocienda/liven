import XCTest
import simd
import LivenEngine

/// A cage's limit surface by numbers: a cube's limit is the known surface, the limit is where subdividing converges,
/// a small and a large drawing agree on it, and the level chosen for a drawn step stands within a quarter px.
final class CageLimitTests: XCTestCase {
    private func cube(creases: [Cage.Edge] = []) throws -> Cage {
        try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces, creases: creases)
    }

    private func height(of cage: Cage) -> Double {
        let ys = cage.points.map(\.y)
        return ys.max()! - ys.min()!
    }

    /// A point's normal read off the fan of its ring, for points far down the subdivision.
    private func fanNormal(_ p: Int, _ points: [Point3], _ a: Cage.Arrangement) -> Direction3 {
        let ring = a.rings[p], m = ring.neighbors.count
        var n = Direction3.zero
        for i in ring.faces.indices {
            n = n + (points[ring.neighbors[i]] - points[p]).cross(points[ring.neighbors[(i + 1) % m]] - points[p])
        }
        return n.unit!
    }

    func testACubesLimitIsTheKnownSurface() throws {
        let cage = try cube()
        let limit = CageLimit(subdividing: cage.arrangement, levels: 1)
        let (points, normals) = limit.surface(for: cage.points)
        // A corner of valence three goes to (9P + 4Σe + Σf) / 24, a half of the way out along each axis; a face's
        // middle, regular, to 68/81 of the way out.
        for corner in 0..<8 {
            let want = CageShapes.cubePoints[corner].vector * 0.5
            XCTAssertEqual(simd_distance(points[corner].vector, want), 0, accuracy: 1e-12, "corner \(corner)")
            let outward = Direction3(CageShapes.cubePoints[corner].vector).unit!
            XCTAssertEqual(normals[corner].angle(to: outward), 0, accuracy: 1e-9, "corner \(corner)")
        }
        let top = 8 + cage.arrangement.edges.count + 1
        XCTAssertEqual(simd_distance(points[top].vector, SIMD3(0, 0, 68.0 / 81)), 0, accuracy: 1e-12)
        XCTAssertEqual(normals[top].angle(to: .near), 0, accuracy: 1e-9)
        // Creased on every edge, it is the cube: its corners stay put and its edges' points lie on its edges.
        let sharp = try cube(creases: CageShapes.cubeEdges)
        let box = CageLimit(subdividing: sharp.arrangement, levels: 2).surface(for: sharp.points)
        for corner in 0..<8 { XCTAssertEqual(box.positions[corner], CageShapes.cubePoints[corner]) }
        for p in box.positions {
            XCTAssertEqual([p.x, p.y, p.z].filter { abs(abs($0) - 1) < 1e-12 }.count >= 1, true, "\(p) off the cube")
        }
    }

    func testTheLimitIsWhereSubdividingConverges() throws {
        let (mixedPoints, mixedFaces) = CageShapes.mixed()
        let lifted = CageShapes.jostled(mixedPoints, by: 0.2)
        let (sheetPoints, sheetFaces) = CageShapes.sheet(4, leaving: [6])
        let cages = [
            try CageShapes.nose(),
            try Cage(points: lifted, faces: mixedFaces),
            try Cage(points: CageShapes.jostled(sheetPoints, by: 0.25), faces: sheetFaces),
            try Cage(points: CageShapes.jostled(CageShapes.cubePoints, by: 0.3), faces: CageShapes.cubeFaces,
                     creases: CageShapes.cubeTopEdges),
        ]
        for (c, cage) in cages.enumerated() {
            let limit = CageLimit(subdividing: cage.arrangement, levels: 1)
            let (points, normals) = limit.surface(for: cage.points)
            let a = limit.map.arrangement
            // A point keeps its index at every later level, so it is read again down the subdivision, and nears its
            // limit by a fifth at least every two levels.
            let near = CageMap.subdivided(cage, levels: 5), far = CageMap.subdivided(cage, levels: 7)
            let size = height(of: cage)
            for i in points.indices {
                let gap = points[i].distance(to: far.points[i])
                XCTAssertEqual(gap / size, 0, accuracy: 1e-4, "cage \(c) point \(i)")
                XCTAssertLessThanOrEqual(gap, points[i].distance(to: near.points[i]) / 5 + 1e-12 * size,
                                         "cage \(c) point \(i)")
                // A smooth point's normal is the surface's, which the fan of a far level nears.
                let ring = a.rings[i]
                let smooth = ring.faces.count == ring.neighbors.count
                    && ring.neighbors.allSatisfy { !a.edgeCreased[a.edge(i, $0)!] }
                guard smooth else { continue }
                XCTAssertEqual(normals[i].angle(to: fanNormal(i, far.points, far.arrangement)), 0, accuracy: 0.01,
                               "cage \(c) point \(i)")
            }
        }
    }

    func testASharpPointsNormalNearsTheSurfacesOneSide() throws {
        // A border point's normal is read off its fan, which nears the surface's as the levels go down, halving its
        // error over two levels by an irregular border point, the hole's corners.
        let (points, faces) = CageShapes.sheet(4, leaving: [6])
        let cage = try Cage(points: CageShapes.jostled(points, by: 0.25), faces: faces)
        let far = CageMap.subdivided(cage, levels: 8)
        let rings = cage.arrangement.rings
        let border = (0..<points.count).filter { rings[$0].faces.count < rings[$0].neighbors.count }
        var errors: [Double] = []
        for k in [2, 4] {
            let normals = CageLimit(subdividing: cage.arrangement, levels: k).surface(for: cage.points).normals
            errors.append(border.map { normals[$0].angle(to: fanNormal($0, far.points, far.arrangement)) }.max()!)
        }
        XCTAssertLessThan(errors[1], errors[0] * 0.6)
        XCTAssertLessThan(errors[1], 0.05)
    }

    func testASmallAndALargeDrawingAgreeOnTheLimit() throws {
        let cage = try CageShapes.nose()
        let size = height(of: cage)
        let small = CageLimit.level(for: cage, step: 48 / size)
        let large = CageLimit.level(for: cage, step: 2_000 / size)
        XCTAssertLessThan(small, large)
        let a = CageLimit(subdividing: cage.arrangement, levels: small).surface(for: cage.points)
        let b = CageLimit(subdividing: cage.arrangement, levels: large).surface(for: cage.points)
        for i in a.positions.indices {
            XCTAssertEqual(a.positions[i].distance(to: b.positions[i]), 0, accuracy: 1e-12 * size, "point \(i)")
            XCTAssertEqual(a.normals[i].angle(to: b.normals[i]), 0, accuracy: 1e-9, "point \(i)")
        }
    }

    func testTheChosenLevelStandsWithinAQuarterPx() throws {
        let cage = try CageShapes.nose()
        let size = height(of: cage)
        for px in [24.0, 96, 480, 1_000] {
            let step = px / size
            let k = CageLimit.level(for: cage, step: step)
            let here = CageLimit(subdividing: cage.arrangement, levels: k)
            let next = CageLimit(subdividing: cage.arrangement, levels: k + 1)
            XCTAssertLessThanOrEqual(here.sag(for: cage.points, finer: next) * step, CageLimit.tolerance,
                                     "at \(px) px, level \(k)")
        }
    }

    func testTheCapHoldsANoseAt2000Px() throws {
        // A nose 2,000 px tall wants six levels by its sag, and the vertex cap holds it to five: six would make
        // 393,218 points.
        let cage = try CageShapes.nose()
        let step = 2_000 / height(of: cage)
        let one = CageLimit(subdividing: cage.arrangement, levels: 1)
        let sag = one.sag(for: cage.points, finer: CageLimit(subdividing: cage.arrangement, levels: 2)) * step
        let rate = CageLimit.rate(of: one.map.arrangement)
        XCTAssertEqual(rate, 0.41, accuracy: 0.001)
        XCTAssertGreaterThan(sag * pow(rate, Double(CageLimit.levelCap - 2)), CageLimit.tolerance)
        XCTAssertLessThanOrEqual(sag * pow(rate, Double(CageLimit.levelCap - 1)), CageLimit.tolerance)
        XCTAssertEqual(CageLimit.level(for: cage, step: step), 5)
        XCTAssertLessThanOrEqual(CageMap(subdividing: cage.arrangement, levels: 5).count, CageLimit.vertexCap)
        XCTAssertGreaterThan(CageMap(subdividing: cage.arrangement, levels: 6).count, CageLimit.vertexCap)
    }

    func testTheLevelIsHeldToTheVertexCap() throws {
        // A sheet of 64 by 64 quads has 513² points at level 3, past the cap, and 257² at level 2.
        let (points, faces) = CageShapes.sheet(64)
        let cage = try Cage(points: CageShapes.jostled(points, by: 0.3), faces: faces)
        XCTAssertEqual(CageLimit.level(for: cage, step: 10_000, cap: 99), 2)
        XCTAssertEqual(CageLimit.level(for: try cube(), step: 1e9), CageLimit.levelCap)
        XCTAssertEqual(CageLimit.level(for: try cube(), step: 1e-6), 1)
    }

    func testTheVertexCapCountsACreasePointOnceASide() throws {
        // A sheet less a corner quad, creased across from border to border, and a cube creased round its top and down
        // one edge, a point of three creases and a dart among its points: at each level the surface has more vertices
        // than points, and a cap between the two holds the level below.
        let (points, faces) = CageShapes.sheet(4, leaving: [0])
        let sheet = try Cage(points: points, faces: faces, creases: (0..<4).map { Cage.Edge(5 * $0 + 2, 5 * $0 + 7) })
        for cage in [sheet, try cube(creases: CageShapes.cubeTopEdges + [Cage.Edge(0, 4)])] {
            let one = CageMap(subdividing: cage.arrangement, levels: 1).arrangement
            for levels in 2...4 {
                let surface = CageSurface(subdividing: cage.arrangement, levels: levels)
                let vertices = surface.vertexPoints.count, points = surface.limit.map.count
                XCTAssertGreaterThan(vertices, points, "level \(levels)")
                XCTAssertEqual(CageLimit.level(sag: 1, rate: 0.25, at: one, step: 1e9, cap: 99, vertexCap: vertices),
                               levels, "a cap of the surface's own vertices allows level \(levels)")
                XCTAssertEqual(CageLimit.level(sag: 1, rate: 0.25, at: one, step: 1e9, cap: 99, vertexCap: vertices - 1),
                               levels - 1, "a cap of one vertex fewer holds it to level \(levels - 1)")
            }
        }
    }

    func testASharpPointsNormalIsItsFans() throws {
        // A flat sheet's border faces +z; a creased cube's normals all point out.
        let (points, faces) = CageShapes.sheet(3, leaving: [4])
        let flat = try Cage(points: points, faces: faces)
        for n in CageLimit(subdividing: flat.arrangement, levels: 2).surface(for: flat.points).normals {
            XCTAssertEqual(n.angle(to: .near), 0, accuracy: 1e-9)
        }
        let sharp = try cube(creases: CageShapes.cubeTopEdges)
        let s = CageLimit(subdividing: sharp.arrangement, levels: 2).surface(for: sharp.points)
        for (p, n) in zip(s.positions, s.normals) { XCTAssertGreaterThan(Direction3(p.vector).dot(n), 0) }
    }
}
