import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The veins fixture (`Fixtures/patterns/veins.liven`): three slabs of one marble under a light from the front left,
/// its caricature, its real end and the slab with none of the veins laid on. Read across each slab's face.
final class VeinsPatternFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/veins.liven")
    let scale = 2

    override func setUpWithError() throws { try requireCarried("neomod") }

    func scene() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: movie) as? Scene) }

    func picture() throws -> LookBitmap {
        try LookBitmap(try scene().image(at: 0, scale: Double(scale), ground: true))
    }

    /// The luma of each pixel of a slab's face clear of its ends and edges, 0 to 765; the slabs stand at y 90, 240
    /// and 390 in the frame.
    func face(_ b: LookBitmap, slab: Int) -> [Int] {
        let y0 = [90, 240, 390][slab] * scale
        var out: [Int] = []
        for y in stride(from: y0 - 45 * scale, to: y0 + 45 * scale, by: 1) {
            for x in stride(from: 120 * scale, to: 680 * scale, by: 1) {
                let i = (y * b.width + x) * 4
                out.append(Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2]))
            }
        }
        return out
    }

    /// The pixels of a face darker than the bare slab's middle by more than `by`.
    func veined(_ luma: [Int], than bare: [Int], by: Int = 60) -> Int {
        let sorted = bare.sorted()
        let middle = sorted[sorted.count / 2]
        return luma.filter { $0 < middle - by }.count
    }

    /// The painter takes the marble's veins with their numbers: eleven words, at the caricature's spacing.
    func testTheSlabTakesItsVeins() throws {
        let s = try scene()
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let lit = try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape))
        let pattern = try XCTUnwrap(lit.pattern)
        XCTAssertEqual(pattern.kind, .veins)
        XCTAssertEqual(pattern.words.count, Shaders.veinsWords)
        XCTAssertEqual(pattern.words[0].w, 150, "the spacing")
        XCTAssertEqual(pattern.words[2].x, 1, "one vein a stretch")
        XCTAssertEqual(pattern.words[4].w, 1, "the vein's color is written")
    }

    /// The caricature's veins cross its face as dark lines on the stone; the bare slab has none.
    func testTheVeinsAreDrawn() throws {
        let b = try picture()
        let bare = face(b, slab: 2)
        let lines = veined(face(b, slab: 0), than: bare)
        XCTAssertGreaterThan(lines, 1500, "pixels the caricature's veins darken")
        XCTAssertLessThan(veined(bare, than: bare), 50, "the bare slab is plain")
    }

    /// The real end, with more veins, veinlets and clouds, darkens more of the face than the caricature does.
    func testTheRealEndHasMoreVeins() throws {
        let b = try picture()
        let bare = face(b, slab: 2)
        let caricature = veined(face(b, slab: 0), than: bare, by: 30)
        let real = veined(face(b, slab: 1), than: bare, by: 30)
        XCTAssertGreaterThan(real, caricature * 3 / 2, "real \(real), caricature \(caricature)")
    }
}
