import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The rings fixture (`Fixtures/patterns/rings.liven`): four boards of one oak under a light from the front left, its
/// caricature, its real end, the board with none of the rings laid on and the board lit by their bump alone. Read
/// across each board's face, where the rings cross it in arches.
final class RingsPatternFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/rings.liven")
    let scale = 2

    override func setUpWithError() throws { try requireCarried("neomod") }

    func scene() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: movie) as? Scene) }

    func picture() throws -> LookBitmap {
        try LookBitmap(try scene().image(at: 0, scale: Double(scale), ground: true))
    }

    /// The luma of the row through a board's middle, 0 to 765, across its face clear of its ends; the boards stand
    /// at y 90, 240, 390 and 540 in the frame.
    func row(_ b: LookBitmap, board: Int, dy: Int = 0) -> [Int] {
        let y = [90, 240, 390, 540][board] * scale + dy
        return stride(from: 120 * scale, to: 680 * scale, by: 1).map { x in
            let i = (y * b.width + x) * 4
            return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
        }
    }

    /// How far a row's luma moves from column to column, summed: how much it is striped.
    func striping(_ luma: [Int]) -> Int { zip(luma, luma.dropFirst()).reduce(0) { $0 + abs($1.0 - $1.1) } }

    /// The painter takes the oak's rings with their numbers: eleven words and three for its knot, at the oak's width.
    func testTheBoardTakesItsRings() throws {
        let s = try scene()
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let lit = try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape))
        let pattern = try XCTUnwrap(lit.pattern)
        XCTAssertEqual(pattern.kind, .rings)
        XCTAssertEqual(pattern.words.count, Shaders.ringsWords + 3)
        XCTAssertEqual(pattern.words[0].w, 10, "the ring's width")
        XCTAssertEqual(pattern.words[8].z, 1, "one knot")
        XCTAssertEqual(pattern.words[4].w, 1, "earlywood's color is written")
    }

    /// The caricature's rings cross its face as stripes of earlywood and latewood; the board with none laid on is
    /// near flat across, its gloss alone moving.
    func testTheRingsAreDrawn() throws {
        let b = try picture()
        let whole = striping(row(b, board: 0)), bare = striping(row(b, board: 2))
        XCTAssertGreaterThan(whole, 6 * bare, "rings \(whole), bare \(bare)")
        let luma = row(b, board: 0)
        XCTAssertGreaterThan((luma.max() ?? 0) - (luma.min() ?? 0), 120, "earlywood and latewood stand apart")
    }

    /// The real end adds its pores and rays, which the caricature has none of.
    func testTheRealEndAddsPoresAndRays() throws {
        let b = try picture()
        // The two boards' faces, the same place on each 150 px apart, pixel by pixel.
        var differ = 0, darker = 0
        for dy in -50 ... 50 {
            let caricature = row(b, board: 0, dy: dy), real = row(b, board: 1, dy: dy)
            for (c, r) in zip(caricature, real) where abs(c - r) > 24 {
                differ += 1
                if r < c { darker += 1 }
            }
        }
        XCTAssertGreaterThan(differ, 500, "pixels the pores and rays darken")
        XCTAssertGreaterThan(darker, differ * 3 / 4, "they darken the wood")
    }

    /// The rings' bump alone, with none of their color, is read by the light: the board is striped where the bare
    /// one is near flat.
    func testTheBumpIsReadByTheLight() throws {
        let b = try picture()
        let bumped = striping(row(b, board: 3)), bare = striping(row(b, board: 2))
        XCTAssertGreaterThan(bumped, 2 * bare, "bumped \(bumped), bare \(bare)")
    }
}
