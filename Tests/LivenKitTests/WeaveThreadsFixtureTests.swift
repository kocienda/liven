import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The threads fixture (`Fixtures/patterns/threads.liven`, `[B11]`): a ball in a steep denim twill drawn in cells and
/// the same drawn as threads, each turned so the seam where its rings close faces the viewer, and the hanging cloth at
/// a fifth of its size drawn as threads with its rib and with none. Read across the balls' fronts and the cloths' faces.
final class WeaveThreadsFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/threads.liven")
    let scale = 2

    override func setUpWithError() throws { try requireCarried("neomod") }

    func scene() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: movie) as? Scene) }

    func picture() throws -> LookBitmap {
        try LookBitmap(try scene().image(at: 0, scale: Double(scale), ground: true))
    }

    /// The luma of the pixel at `x`, `y` of the picture, 0 to 765.
    func luma(_ b: LookBitmap, _ x: Int, _ y: Int) -> Int {
        let i = (y * b.width + x) * 4
        return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
    }

    /// The spaces between the warp threads across a ball's front, where its seam faces the viewer: down each column
    /// of the ball's equator band its mean luma, and a thread's shaded side where that is least among its neighbors
    /// two to each side, from 60 px left of the seam to 60 px right of it.
    func spaces(_ b: LookBitmap, ballX: Int) -> [Int] {
        let c = ballX * scale
        let rows = (150 * scale) ... (190 * scale)
        let profile = ((c - 60 * scale) ... (c + 60 * scale)).map { x in Double(rows.reduce(0) { $0 + luma(b, x, $1) }) / Double(rows.count) }
        let sides = (2 ..< profile.count - 2).filter { k in
            profile[k] < profile[k - 1] && profile[k] <= profile[k + 1] && profile[k] < profile[k - 2] && profile[k] <= profile[k + 2]
        }
        return zip(sides.dropFirst(), sides).map { $0 - $1 }
    }

    /// The painter takes the threads ball's weave drawn as threads and the cells ball's as before.
    func testTheWeaveIsDrawnAsThreads() throws {
        let s = try scene()
        func words(_ id: String) throws -> [SIMD4<Float>] {
            let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape && s.actors[$0].parent.map { s.groups[$0].name.hasPrefix(id) } == true })
            return try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape)?.pattern).words
        }
        XCTAssertEqual(try words("cells").count, Shaders.weaveWords)
        let threads = try words("threads")
        XCTAssertEqual(threads.count, Shaders.weaveThreadWords)
        XCTAssertEqual(threads[0], SIMD4(4, 1, 1, 4), "a three-one twill stepping one pick a thread, 4 px a thread")
        XCTAssertEqual(threads[4].x, Float(4 * tan(63 * Double.pi / 180)), accuracy: 1e-4, "its pick the pitch times its angle's tangent")
        XCTAssertEqual(threads[4].w, 0.7, accuracy: 1e-6, "its flecks")
        XCTAssertEqual(threads[5].x, 0.6, accuracy: 1e-6, "its rib")
    }

    /// Drawn as threads, its round fitted to a whole count of threads, the ball's warp threads lie evenly across its
    /// seam, each a thread's width from the next with no part of a thread where the rings close; the ball drawn in
    /// cells, laid by its rings' own lengths, does not.
    func testTheThreadsBallHasNoSeam() throws {
        let b = try picture()
        let threads = spaces(b, ballX: 600), cells = spaces(b, ballX: 200)
        let width = threads.sorted()[threads.count / 2]
        XCTAssertGreaterThanOrEqual(threads.count, 12, "a dozen threads across the front")
        XCTAssertTrue(threads.allSatisfy { abs($0 - width) <= 2 }, "the threads' spaces across the seam: \(threads)")
        XCTAssertFalse(cells.allSatisfy { abs($0 - width) <= 2 }, "the cells ball's: \(cells)")
    }

    /// At a fifth of its size the cloth's threads are under the pixel and its rib is not: with its rib its face
    /// carries the twill's fine stripes, with none it is nearly its folds alone.
    func testTheDrapesTwillReadsAtADistance() throws {
        let b = try picture()
        func fine(_ x0: Int) -> Double {
            var sum = 0, n = 0
            for y in 400 * scale ..< 500 * scale {
                for x in (x0 - 40) * scale ..< (x0 + 40) * scale {
                    sum += abs(luma(b, x, y) - luma(b, x + 2, y)) + abs(luma(b, x, y) - luma(b, x, y + 2))
                    n += 1
                }
            }
            return Double(sum) / Double(n)
        }
        let ribbed = fine(250), plain = fine(550)
        XCTAssertGreaterThan(ribbed, plain * 1.5, "ribbed \(ribbed), with no rib \(plain)")
    }
}
