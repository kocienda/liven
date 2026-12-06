import XCTest
@testable import LivenKit

/// A union read only as a `clip` (`Fixtures/union-clip.liven`): a hidden `op = "union"` path of ten moving shapes
/// of five kinds, two with holes, which twelve stripes and two lines clip to and nothing reads as an outline,
/// beside a union drawn as its own stroke. Under both painters, each frame looks as it does when the clipping
/// union is combined, and the stroked union keeps the combined outline it is drawn by.
final class UnionClipTests: XCTestCase {
    var scratch: URL!
    let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/union-clip.liven")

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-union-clip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    private func picture(_ s: Scene, _ t: Double, _ painter: Painter) throws -> LookBitmap {
        try LookBitmap(try Painter.during(painter) { try s.image(at: t, scale: 1, ground: true) })
    }

    private func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> [UInt8] {
        let i = (y * b.width + x) * 4
        return Array(b.bytes[i..<i + 3])
    }

    private func near(_ p: [UInt8], _ q: [UInt8], _ by: Int = 12) -> Bool {
        zip(p, q).allSatisfy { abs(Int($0) - Int($1)) <= by }
    }

    private func rgb(_ hex: String) -> [UInt8] {
        let v = UInt32(hex.dropFirst(), radix: 16)!
        return [UInt8(v >> 16 & 0xff), UInt8(v >> 8 & 0xff), UInt8(v & 0xff)]
    }

    /// The fixture as written, and the same movie with one more thing that reads `sil` as an outline and draws
    /// nothing, so `sil` is combined there as any union read by `along` is.
    private func pair() throws -> (clipped: Scene, combined: Scene) {
        let text = try String(contentsOf: fixture, encoding: .utf8)
        let reader = "\n[[shape]]\nkind = \"rect\"\nradius = 0\nshadow = false\nat = [0, 0]\nsize = [1, 1]\n"
            + "frame = { at = \"= along('sil', 0)\", opacity = \"= 0\" }\n"
        return (try scene(text), try scene(text + reader))
    }

    func testEachFrameLooksAsItDoesWithTheUnionCombined() throws {
        let (clipped, combined) = try pair()
        for painter in [Painter.coreGraphics, .gpu] {
            for t in [0, 0.4, 0.9, 1.3, 2.0] {
                let result = LookComparison.compare(try picture(combined, t, painter), try picture(clipped, t, painter))
                XCTAssertTrue(result.passes, "t = \(t) \(painter): \(result)")
            }
        }
    }

    func testOnlyAUnionReadAsAClipAloneGoesUncombined() throws {
        let (clipped, combined) = try pair()
        // `sil` is the movie's eleventh shape.
        let sil = try SceneFile.Address(parsing: "shape[10]")
        func index(_ s: Scene) throws -> Int { try XCTUnwrap(s.actors.firstIndex { $0.address == sil }) }
        XCTAssertEqual(clipped.clipOnly, [try index(clipped)])
        // Read by `along`, the same union is combined; drawn as a stroke, so is `ring`.
        XCTAssertEqual(combined.clipOnly, [])
        // Uncombined, it stands where its union does: at its operands' boxes together.
        for t in [0, 0.9, 2.0] {
            let a = try XCTUnwrap(clipped.framePose(clipped.actors[try index(clipped)], t)?.0)
            let b = try XCTUnwrap(combined.framePose(combined.actors[try index(combined)], t)?.0)
            XCTAssertNil(a.path)
            for (u, v) in [(a.x, b.x), (a.y, b.y), (a.w, b.w), (a.h, b.h)] { XCTAssertEqual(u, v, accuracy: 0.05, "t = \(t)") }
        }
    }

    func testTheClipCoversWhereAnyOperandCoversAndNowhereElse() throws {
        let (clipped, _) = try pair()
        for painter in [Painter.coreGraphics, .gpu] {
            let b = try picture(clipped, 0, painter)
            let ground = pixel(b, 395, 150)
            // On a stripe over the first rect: the stripe; on the same stripe past every operand: the ground.
            XCTAssertTrue(near(pixel(b, 70, 62), rgb("#3050d0")), "\(painter): over an operand")
            XCTAssertTrue(near(pixel(b, 20, 62), ground), "\(painter): over no operand")
            // The even-odd square's hole and the square wound against itself both clip nothing; their frames do.
            XCTAssertTrue(near(pixel(b, 250, 187), ground), "\(painter): the even-odd hole")
            XCTAssertTrue(near(pixel(b, 222, 187), rgb("#30a050")), "\(painter): the even-odd frame")
            XCTAssertTrue(near(pixel(b, 340, 190), ground), "\(painter): the hole wound against its frame")
            XCTAssertTrue(near(pixel(b, 310, 190), rgb("#30a050")), "\(painter): the frame wound against its hole")
        }
    }

    func testAWobbledUnionBendsItsPartsWhereItBendsItsOutline() throws {
        // In a look with a hand, the parts a moving union clips by are bent by the field its combined outline is
        // bent by, in the union's own space, so both painters clip to the same bent silhouette.
        let text = try String(contentsOf: fixture, encoding: .utf8).replacingOccurrences(of: "name = \"neomod\"", with: "name = \"tooled\"")
        let s = try scene(text)
        let sil = try XCTUnwrap(s.actors.firstIndex { $0.address == (try? SceneFile.Address(parsing: "shape[10]")) })
        var bent = 0
        for t in [0.4, 0.9, 1.3] {
            guard let hand = s.wobble(sil, at: t, memo: nil), hand.amplitude > 0 else { continue }
            bent += 1
            let outline = try XCTUnwrap(s.frameOutline(sil, t, wobbled: true)).path.boundingBoxOfPath
            let parts = try XCTUnwrap(s.clipParts(sil, t, wobbled: true)).reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) }
            for (u, v) in [(outline.minX, parts.minX), (outline.minY, parts.minY), (outline.maxX, parts.maxX), (outline.maxY, parts.maxY)] {
                XCTAssertEqual(u, v, accuracy: 0.25 * hand.amplitude, "t = \(t)")
            }
        }
        XCTAssertGreaterThan(bent, 0, "the union is bent at none of the times")
    }

    func testAUnionDrawnAsAStrokeKeepsItsCombinedOutline() throws {
        let (clipped, _) = try pair()
        for painter in [Painter.coreGraphics, .gpu] {
            let b = try picture(clipped, 0, painter)
            let ground = pixel(b, 395, 150)
            // The first disc's left edge is the union's, and is stroked; its right edge lies inside the second
            // disc, so the union has no edge there and nothing is drawn.
            XCTAssertTrue(near(pixel(b, 311, 25), rgb("#101010"), 40), "\(painter): the union's own edge")
            XCTAssertTrue(near(pixel(b, 350, 25), ground), "\(painter): an operand's edge inside the union")
        }
    }
}
