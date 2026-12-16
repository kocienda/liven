import XCTest
import simd
@testable import LivenEngine

/// A cage's surface kept by `SurfaceCache`: the map by the arrangement, creases and level, the mesh by those and its
/// points, and a nose-sized cage at its capped level made within a bound of processor time.
final class CageCacheTests: XCTestCase {
    func testASecondAskReturnsTheKeptOne() throws {
        let cache = SurfaceCache()
        let cage = try CageShapes.nose()
        let first = cache.mesh(for: cage, levels: 3)
        let again = cache.mesh(for: cage, levels: 3)
        XCTAssertTrue(first === again, "the same cage at the same level is the mesh kept")
        XCTAssertEqual(cache.made, 1)
        XCTAssertEqual(cache.cageSurfacesMade, 1)
        // Another level is another map.
        _ = cache.mesh(for: cage, levels: 2)
        XCTAssertEqual(cache.cageSurfacesMade, 2)
        // Creases are part of the arrangement, so a creased cage is another map too.
        let cube = try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces)
        let creased = try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces, creases: CageShapes.cubeTopEdges)
        let plain = cache.mesh(for: cube, levels: 2), sharp = cache.mesh(for: creased, levels: 2)
        XCTAssertFalse(plain === sharp)
        XCTAssertEqual(cache.cageSurfacesMade, 4)
        // Shares are part of the mesh's key.
        let shares = [CarriedShare](repeating: CarriedShare(share: SIMD4(1, 0, 0, 0), index: SIMD4(2, 0, 0, 0)),
                                    count: cube.points.count)
        let carried = cache.mesh(for: cube, levels: 2, shares: shares)
        XCTAssertFalse(carried === plain)
        XCTAssertTrue(cache.mesh(for: cube, levels: 2, shares: shares) === carried)
        XCTAssertEqual(cache.cageSurfacesMade, 4)
    }

    func testMovedPointsReuseTheKeptMap() throws {
        let cache = SurfaceCache()
        let cage = try CageShapes.nose()
        let first = cache.mesh(for: cage, levels: 3)
        let moved = try Cage(points: CageShapes.jostled(cage.points, by: 0.03, seed: 5), arrangement: cage.arrangement)
        let second = cache.mesh(for: moved, levels: 3)
        XCTAssertFalse(first === second, "moved points are another mesh")
        XCTAssertEqual(cache.made, 2)
        XCTAssertEqual(cache.cageSurfacesMade, 1, "and the same kept map")
        // The kept map places them as a fresh one does.
        let fresh = CageSurface(subdividing: moved.arrangement, levels: 3).mesh(for: moved.points)
        XCTAssertEqual(second.positions, fresh.positions)
        XCTAssertEqual(second.normals, fresh.normals)
        XCTAssertEqual(second.indices, fresh.indices)
    }

    func testTheCacheHoldsItsCap() throws {
        let cage = try CageShapes.nose()
        let one = SurfaceCache().cageSurface(for: cage.arrangement, levels: 3).heldBytes
        let cache = SurfaceCache(cap: one * 3)
        for level in 1...4 { _ = cache.mesh(for: cage, levels: level) }
        XCTAssertLessThanOrEqual(cache.heldBytes, one * 3)
    }

    func testANoseAtItsCappedLevelIsMadeWithinItsBound() throws {
        let cage = try CageShapes.nose()
        let ys = cage.points.map(\.y)
        let level = CageLimit.level(for: cage, step: 2_000 / (ys.max()! - ys.min()!))
        XCTAssertEqual(level, 5)
        let made = cpuSeconds { SurfaceCache().mesh(for: cage, levels: level) }
        XCTAssertEqual(made.value.positions.count, 98_306)
        // Placing moved points again by the kept map, the cost a moving cage pays each frame.
        let cache = SurfaceCache()
        _ = cache.mesh(for: cage, levels: level)
        let moved = try Cage(points: CageShapes.jostled(cage.points, by: 0.01, seed: 9), arrangement: cage.arrangement)
        let placed = cpuSeconds { cache.mesh(for: moved, levels: level) }
        // Together the two take under a second alone; the bounds stand several times over, to catch a cost that grows by its order.
        XCTAssertLessThan(made.seconds, 4, "laying out and placing a nose of 98,306 vertices")
        XCTAssertLessThan(placed.seconds, 2, "placing it again by the kept map")
    }
}
