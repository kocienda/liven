import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Art that moves on a surface costs what it moves: it is lifted again in each frame it moves in and stored by no
/// cache, a mouth's lift is short, and the surface cache holds its cap however many arts pass through it.
final class MovingArtTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/mesh")

    /// The egg of the mesh fixture with its mouth opening and closing by a `frame.scale`, in a folder of its own.
    func talkingEgg() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("moving-art-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let egg = try String(contentsOf: fixtures.appendingPathComponent("props/egg.toml"), encoding: .utf8)
        let mouth = "d = \"M 0 2 Q 22 20 44 2 Q 22 10 0 2 Z\"\n"
        XCTAssertTrue(egg.contains(mouth), "the egg's mouth is as this test writes it")
        let talker = egg.replacingOccurrences(of: mouth, with: mouth + "frame.scale = \"= [1, 1 + 0.6 * sin(9 * t)]\"\n")
        try talker.write(to: folder.appendingPathComponent("props/egg.toml"), atomically: true, encoding: .utf8)
        let movie = """
        size = [400, 420]
        fps = 30
        end = 2

        [style]
        name = "neomod"

        [light]
        sky = "#d9cdb4"
        from = [-1, 0.3, 0.4]

        [camera]

        [[shape]]
        cast-member = "egg"
        id = "talking"
        at = [200, 210]
        """
        let url = folder.appendingPathComponent("talking.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testAMovingMouthIsLiftedEachFrameAndStoredNowhere() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: try talkingEgg()) as? Scene)
        let painter = try MetalPainter.shared
        let cache = SurfaceCache.shared
        _ = try s.image(at: 0, scale: 1, ground: true)
        let held = cache.artHeldBytes
        let frames = 16, before = cache.made
        let (_, seconds) = try cpuSeconds {
            for f in 1 ..< frames {
                let plan = try s.plan(at: Double(f) / s.env.fps, scale: 1, ground: true, store: s.paintStore)
                var timing = PaintTiming.Picture()
                _ = try painter.paint(plan, store: s.paintStore, timing: &timing)
            }
        }
        // The mouth alone moves, so each frame lifts it again, once: a frame asks for it twice, as it plans and as it
        // paints, and the second ask is given the first's lift (`Scene.MovingArtKeep`, which holds an art's last lift
        // and no more; before it each frame lifted the mouth twice). None of those lifts is kept by the cache; the
        // eyes and the egg, at rest, are lifted and lofted by no frame.
        XCTAssertEqual(cache.made - before, frames - 1)
        XCTAssertEqual(cache.artHeldBytes, held, "a moving art was stored")
        // Planning and painting the 15 frames takes about 0.23 s of processor time alone in the tests' build, and took
        // 2.8 s while every corner of a lift was worked out on the surface; the bound is four times today's, so only a
        // cost of a worse order fails it. Optimized, the mouth's fill and line lift in about 0.45 ms together.
        XCTAssertLessThan(seconds, 1.0)
    }

    func testTheCacheHoldsItsCapKeysIncluded() throws {
        let cap = 64 * 1024
        let cache = SurfaceCache(cap: cap)
        let loft = try Loft(LoftSpec(axis: [Point3(0, -50, 0), Point3(0, 50, 0)], stations: [.init(at: 0, ring: .ellipse(w: 60, d: 60)), .init(at: 1, ring: .ellipse(w: 60, d: 60))]))
        for k in 0 ..< 1000 {
            // A thousand distinct arts, each a long run of triangles so its key outweighs its lifted mesh.
            var triangles: [SIMD2<Float>] = []
            for j in 0 ..< 200 {
                let x = Float(j % 20) * 0.01 + Float(k) * 1e-4
                triangles += [SIMD2(x, 0), SIMD2(x + 0.005, 0), SIMD2(x, 0.005)]
            }
            _ = cache.art(triangles: triangles, on: loft, at: SurfaceAddress(0.5, 0), tolerance: 0.25, keep: true)
            XCTAssertLessThanOrEqual(cache.artHeldBytes, cap, "after \(k + 1) arts")
        }
        XCTAssertLessThanOrEqual(cache.heldBytes, cap)
        XCTAssertEqual(cache.made, 1000)
    }
}
