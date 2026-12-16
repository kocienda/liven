import XCTest
import simd
@testable import LivenEngine

/// A cage shaded into another surface where the two meet, by numbers on a flat sheet meeting walls: no point moves,
/// the border takes the wall's painted normal, nothing past the reach changes, each wall pulls by its own nearness,
/// and a frame whose points move keeps the targets the cage gave at rest.
final class CageJoinTests: XCTestCase {
    /// The sheet of six by six quads, 10 px each, on z = 0 facing +z, from x = 0 to 60.
    func sheet() throws -> Cage {
        let s = CageShapes.sheet(6)
        return try Cage(points: s.points.map { Point3($0.vector * 10) }, faces: s.faces)
    }

    /// A wall in the plane x = `x`, standing across the sheet's edge there, painted with `normal` everywhere.
    func wall(at x: Float, normal: SIMD3<Float>) -> SurfaceMesh {
        let n = simd_normalize(normal)
        return SurfaceMesh(positions: [SIMD3(x, -20, -20), SIMD3(x, 80, -20), SIMD3(x, 80, 20), SIMD3(x, -20, 20)],
                           normals: [n, n, n, n], indices: [0, 1, 2, 0, 2, 3])
    }

    let leftNormal = simd_normalize(SIMD3<Float>(-1, 0, 1))
    let rightNormal = simd_normalize(SIMD3<Float>(1, 0.5, 1))
    let levels = 3

    func join(_ mesh: SurfaceMesh, reach: Double) -> CageJoin { CageJoin(surface: PaintedNearness(mesh), reach: reach) }

    func testNoPointMovesAndTheBorderTakesTheWallsNormal() throws {
        let cache = SurfaceCache()
        let cage = try sheet()
        let bare = cache.mesh(for: cage, levels: levels)
        let joining = CageJoining(rest: cage.points, joins: [join(wall(at: 0, normal: leftNormal), reach: 12)])
        let joined = cache.mesh(for: cage, levels: levels, joining: joining)
        XCTAssertEqual(joined.positions, bare.positions, "no point of the cage moves")
        XCTAssertEqual(joined.indices, bare.indices)
        var border = 0, between = 0
        for (i, p) in joined.positions.enumerated() {
            let n = SIMD3<Double>(joined.normals[i]), own = SIMD3<Double>(bare.normals[i])
            if p.x < 1e-4 {
                border += 1
                XCTAssertLessThan(simd_distance(n, SIMD3<Double>(leftNormal)), 1e-5, "the border's normal is the wall's at \(p)")
            } else if p.x >= 12 {
                XCTAssertEqual(joined.normals[i], bare.normals[i], "nothing past the reach changes, at \(p)")
            } else {
                between += 1
                // Between, it leans from its own toward the wall's, nearer the wall's the nearer the wall.
                XCTAssertGreaterThan(simd_dot(n, SIMD3<Double>(leftNormal)), simd_dot(own, SIMD3<Double>(leftNormal)) - 1e-9)
                XCTAssertEqual(simd_length(n), 1, accuracy: 1e-5)
            }
        }
        XCTAssertGreaterThan(border, 4)
        XCTAssertGreaterThan(between, 4)
    }

    func testTheShareFallsSmoothlyFromTheMeetingToTheReach() {
        let j = join(wall(at: 0, normal: leftNormal), reach: 10)
        XCTAssertEqual(j.share(at: 0), 1)
        XCTAssertEqual(j.share(at: 10), 0)
        XCTAssertEqual(j.share(at: 15), 0)
        XCTAssertEqual(j.share(at: 5), 0.5, accuracy: 1e-12)
        var last = 1.0
        for k in 1 ... 20 {
            let s = j.share(at: Double(k) * 0.5)
            XCTAssertLessThanOrEqual(s, last)
            last = s
        }
        // Flat at both ends: the curve leaves the meeting and meets the reach with no slope.
        XCTAssertGreaterThan(j.share(at: 0.01), 0.9999)
        XCTAssertLessThan(j.share(at: 9.99), 0.0001)
    }

    func testTwoWallsEachPullTheirOwnSide() throws {
        let cache = SurfaceCache()
        let cage = try sheet()
        let bare = cache.mesh(for: cage, levels: levels)
        let joining = CageJoining(rest: cage.points, joins: [join(wall(at: 0, normal: leftNormal), reach: 12),
                                                            join(wall(at: 60, normal: rightNormal), reach: 12)])
        let joined = cache.mesh(for: cage, levels: levels, joining: joining)
        let pull = cache.cagePull(for: cage.arrangement, levels: levels, joining: joining)
        for (i, p) in joined.positions.enumerated() {
            let n = SIMD3<Double>(joined.normals[i])
            if p.x < 1e-4 {
                XCTAssertLessThan(simd_distance(n, SIMD3<Double>(leftNormal)), 1e-5)
            } else if p.x > 60 - 1e-4 {
                XCTAssertLessThan(simd_distance(n, SIMD3<Double>(simd_normalize(rightNormal))), 1e-5)
            } else if p.x >= 12, p.x <= 48 {
                XCTAssertEqual(joined.normals[i], bare.normals[i])
                XCTAssertEqual(pull.share(i), 0)
            } else {
                // Each side is pulled toward its own wall alone: the left leans to -x, the right to +x.
                XCTAssertEqual(p.x < 30 ? n.x < 0 : n.x > 0, true, "at \(p), normal \(n)")
            }
        }
    }

    func testAFrameWhosePointsMoveKeepsTheRestTargets() throws {
        let cache = SurfaceCache()
        let cage = try sheet()
        let joining = CageJoining(rest: cage.points, joins: [join(wall(at: 0, normal: leftNormal), reach: 12)])
        // The sheet lifted and bent in a frame: its points move, the targets stay those worked at rest.
        let moved = try Cage(points: cage.points.map { Point3($0.x, $0.y, 4 * sin($0.x / 20) + 3) }, arrangement: cage.arrangement)
        let bare = cache.mesh(for: moved, levels: levels)
        let joined = cache.mesh(for: moved, levels: levels, joining: joining)
        XCTAssertEqual(joined.positions, bare.positions)
        let pull = cache.cagePull(for: cage.arrangement, levels: levels, joining: joining)
        let rest = cache.mesh(for: cage, levels: levels)
        for (i, p) in rest.positions.enumerated() {
            let n = SIMD3<Double>(joined.normals[i])
            if p.x < 1e-4 {
                XCTAssertLessThan(simd_distance(n, SIMD3<Double>(leftNormal)), 1e-5, "the border keeps the wall's normal as it moves")
            } else if p.x >= 12 {
                XCTAssertEqual(joined.normals[i], bare.normals[i], "past the rest reach the moved normal is its own")
            }
            if p.x >= 12 { XCTAssertEqual(pull.share(i), 0) }
            if p.x < 1e-4 { XCTAssertEqual(pull.share(i), 1, accuracy: 1e-9) }
        }
        XCTAssertEqual(cache.cagePull(for: cage.arrangement, levels: levels, joining: joining).pulls,
                       pull.pulls, "one pull a cage, level and joining, whatever the frame's points")
    }

    func testTheJoinIsPartOfTheMeshsKey() throws {
        let cache = SurfaceCache()
        let cage = try sheet()
        let bare = cache.mesh(for: cage, levels: levels)
        let left = wall(at: 0, normal: leftNormal)
        let near = CageJoining(rest: cage.points, joins: [join(left, reach: 12)])
        let joined = cache.mesh(for: cage, levels: levels, joining: near)
        XCTAssertFalse(joined === bare, "a joined cage is another mesh")
        XCTAssertTrue(cache.mesh(for: cage, levels: levels, joining: CageJoining(rest: cage.points, joins: [join(left, reach: 12)])) === joined,
                      "an equal joining, read from another reader of the same wall, is the kept mesh")
        XCTAssertFalse(cache.mesh(for: cage, levels: levels, joining: CageJoining(rest: cage.points, joins: [join(left, reach: 20)])) === joined,
                       "another reach is another mesh")
        XCTAssertFalse(cache.mesh(for: cage, levels: levels, joining: CageJoining(rest: cage.points, joins: [join(wall(at: 0, normal: rightNormal), reach: 12)])) === joined,
                       "another surface is another mesh")
        XCTAssertTrue(cache.mesh(for: cage, levels: levels, joining: CageJoining(rest: cage.points, joins: [])) === bare,
                      "a joining that names nothing is the bare mesh")
    }

    func testAJoinOutOfReachChangesNothing() throws {
        let cache = SurfaceCache()
        let cage = try sheet()
        let bare = cache.mesh(for: cage, levels: levels)
        let far = CageJoining(rest: cage.points, joins: [join(wall(at: -40, normal: leftNormal), reach: 12)])
        let joined = cache.mesh(for: cage, levels: levels, joining: far)
        XCTAssertEqual(joined.normals, bare.normals)
        XCTAssertTrue(cache.cagePull(for: cage.arrangement, levels: levels, joining: far).isEmpty)
    }
}
