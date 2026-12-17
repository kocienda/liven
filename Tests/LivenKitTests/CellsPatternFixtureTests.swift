import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The cells fixture (`Fixtures/patterns/cells.liven`): three tiles of one granite under a light from the front left,
/// its caricature, its real end and the tile with none of the cells' color laid on. Read across each tile's face.
final class CellsPatternFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/cells.liven")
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

    /// The places of a tile's face clear of its ends and edges; the tiles stand at y 90, 240 and 390 in the frame.
    func face(tile: Int) -> [(Int, Int)] {
        let y0 = [90, 240, 390][tile] * scale
        var out: [(Int, Int)] = []
        for y in stride(from: y0 - 40 * scale, to: y0 + 40 * scale, by: 1) {
            for x in stride(from: 120 * scale, to: 680 * scale, by: 1) { out.append((x, y)) }
        }
        return out
    }

    /// The share of a face's pixels whose luma lies within `range`.
    func share(_ b: LookBitmap, tile: Int, _ range: ClosedRange<Int>) -> Double {
        let places = face(tile: tile)
        return Double(places.filter { range.contains(luma(b, $0.0, $0.1)) }.count) / Double(places.count)
    }

    /// The painter takes the granite's cells in the member's space, its palette of two and, at the real end, four.
    func testTheTileTakesItsCells() throws {
        let s = try scene()
        let meshes = s.actors.indices.filter { s.actors[$0].shape is MeshShape }
        XCTAssertEqual(meshes.count, 3)
        let caricature = try XCTUnwrap(s.litFinish(meshes[0], s.actors[meshes[0]].shape as! MeshShape)?.pattern)
        XCTAssertEqual(caricature.kind, .cells)
        XCTAssertFalse(caricature.onSurface, "cells lie in space unless they say otherwise")
        XCTAssertEqual(caricature.words.count, Shaders.cellsWords)
        XCTAssertEqual(caricature.words[0], SIMD4(16, 1, 0, 1.5), "cells 16 px across, jittered whole, no crease")
        XCTAssertEqual(caricature.words[5], SIMD4(0.7, 0.3, 0, 0))
        let real = try XCTUnwrap(s.litFinish(meshes[1], s.actors[meshes[1]].shape as! MeshShape)?.pattern)
        XCTAssertEqual(real.words[0].z, 0.8, accuracy: 1e-6, "the real end sinks a crease")
        XCTAssertEqual(real.words[3].w, 1, "and writes a third color")
        XCTAssertEqual(real.words[5], SIMD4(0.5, 0.25, 0.15, 0.1))
    }

    /// The caricature is drawn as cells of two colors in about their shares: a pale gray most of the face and a
    /// charcoal the rest; the bare tile is neither.
    func testTheCellsAreDrawnInTheirShares() throws {
        let b = try picture()
        let dark = share(b, tile: 0, 0 ... 250), pale = share(b, tile: 0, 400 ... 765)
        XCTAssertEqual(dark, 0.3, accuracy: 0.1, "the charcoal's share of the caricature")
        XCTAssertEqual(pale, 0.7, accuracy: 0.1, "the gray's share")
        XCTAssertLessThan(share(b, tile: 2, 0 ... 250), 0.01, "the bare tile holds no charcoal")
    }

    /// The real end, with two more colors and a crease, is not the caricature drawn again; its creases darken the
    /// gray between cells.
    func testTheRealEndDiffers() throws {
        let b = try picture()
        let places = face(tile: 0)
        let offset = (240 - 90) * scale
        let differ = places.filter { abs(luma(b, $0.0, $0.1) - luma(b, $0.0, $0.1 + offset)) > 30 }.count
        XCTAssertGreaterThan(differ, places.count / 5, "pixels that differ, of \(places.count)")
        let palest = places.map { luma(b, $0.0, $0.1) }.max()!
        XCTAssertGreaterThan(share(b, tile: 1, palest + 20 ... 765), 0.02, "the real end's white, paler than any caricature cell")
    }
}
