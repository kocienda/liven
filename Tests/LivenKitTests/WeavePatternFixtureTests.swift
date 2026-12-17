import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The weave fixture (`Fixtures/patterns/weave.liven`): three panels of one denim under a light from the front left,
/// its caricature, its real end and the panel with none of the weave's color laid on. Read across each panel's face.
final class WeavePatternFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/weave.liven")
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

    /// The places of a panel's face clear of its ends and edges; the panels stand at y 90, 240 and 390 in the frame.
    func face(panel: Int) -> [(Int, Int)] {
        let y0 = [90, 240, 390][panel] * scale
        var out: [(Int, Int)] = []
        for y in stride(from: y0 - 40 * scale, to: y0 + 40 * scale, by: 1) {
            for x in stride(from: 120 * scale, to: 680 * scale, by: 1) { out.append((x, y)) }
        }
        return out
    }

    /// The mean of how far each pixel of a face differs from the one `dx`, `dy` from it.
    func shifted(_ b: LookBitmap, panel: Int, _ dx: Int, _ dy: Int) -> Double {
        let places = face(panel: panel)
        let sum = places.reduce(0) { $0 + abs(luma(b, $1.0, $1.1) - luma(b, $1.0 + dx, $1.1 + dy)) }
        return Double(sum) / Double(places.count)
    }

    /// The painter takes the denim's weave laid on the panel's surface: a three-one twill, 5 px a thread.
    func testThePanelTakesItsWeave() throws {
        let s = try scene()
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let lit = try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape))
        let pattern = try XCTUnwrap(lit.pattern)
        XCTAssertEqual(pattern.kind, .weave)
        XCTAssertTrue(pattern.onSurface, "a weave is laid on the surface unless it says otherwise")
        XCTAssertEqual(pattern.words.count, Shaders.weaveWords)
        XCTAssertEqual(pattern.words[0], SIMD4(4, 1, 1, 5), "a three-one twill at 45 degrees, 5 px a thread")
        XCTAssertEqual(pattern.words[1].w, 1, "the warp's color is written")
        XCTAssertEqual(pattern.words[2].w, 1, "and the weft's")
    }

    /// The twill's line runs at 45 degrees: a pixel is nearly the one a thread's step along its line from it, and
    /// unlike the one the same step across it; the panel with none of its color laid on is nearly plain.
    func testTheTwillIsDrawn() throws {
        let b = try picture()
        let step = 5 * scale
        let along = shifted(b, panel: 0, step, step)
        let across = shifted(b, panel: 0, step, -step)
        XCTAssertGreaterThan(across, along * 3, "along the line \(along), across it \(across)")
        XCTAssertGreaterThan(across, 60, "the warp and the weft are drawn apart")
        XCTAssertLessThan(shifted(b, panel: 2, step, -step), across / 4, "the bare panel")
    }

    /// The real end, rounder and with slubs, streaks and fuzz, is not the caricature drawn again.
    func testTheRealEndDiffers() throws {
        let b = try picture()
        let places = face(panel: 0)
        let offset = (240 - 90) * scale
        let differ = places.filter { abs(luma(b, $0.0, $0.1) - luma(b, $0.0, $0.1 + offset)) > 30 }.count
        XCTAssertGreaterThan(differ, places.count / 5, "pixels that differ, of \(places.count)")
    }
}
