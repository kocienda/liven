import XCTest
import LivenEngine
@testable import LivenKit

/// The cost fixture (`Fixtures/patterns/cost.liven`): a slab filling a 1080 frame in each pattern kind at its real
/// end, against the same slab in a plain wood. A pattern is worked out at every pixel it covers, so its cost is the
/// GPU's, and this holds the extra GPU time a whole frame of the dearest kind costs to its bound.
///
/// The bound was set once, on an M-series Mac with the tests' other shards idle: a frame's extra over the plain slab
/// was about 7 ms for rings, 4 for the weave, 27 for veins and 27 for cells (`liven timing` on the fixture, 5 ms for
/// the plain slab). It is held at 120 ms, several times over, so a pattern whose cost grows by its order fails it and
/// a loaded machine does not; each reading is the least of several warm pictures, which a busy GPU only lengthens.
final class PatternCostTests: XCTestCase {
    let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns")

    /// The extra milliseconds of GPU time a whole 1080 frame of any pattern kind may cost over the plain slab.
    static let bound = 120.0

    override func setUpWithError() throws { try requireCarried("neomod") }

    /// The least GPU time of six warm pictures of the fixture's slab made of `material`.
    func gpu(_ material: String) throws -> Double {
        let text = try String(contentsOf: fixture.appendingPathComponent("cost.liven"), encoding: .utf8)
            .replacingOccurrences(of: "material = \"fixture-marble\"\nat = [960, 540]", with: "material = \"\(material)\"\nat = [960, 540]")
        XCTAssertTrue(text.contains("material = \"\(material)\"\nat"), "the slab wears \(material)")
        let movie = fixture.appendingPathComponent(".cost-\(UUID().uuidString).liven")
        try text.write(to: movie, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: movie) }
        let s = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        let timing = PaintTiming()
        try PaintTiming.during(timing) {
            for _ in 0 ..< 7 { _ = try s.image(at: 0, scale: 1, ground: true) }
        }
        return try XCTUnwrap(timing.pictures.dropFirst().map(\.gpu).min())
    }

    func testAWholeFrameOfAPatternCostsWithinItsBound() throws {
        let plain = try gpu("fixture-plain")
        for material in ["fixture-oak", "fixture-marble", "fixture-denim", "fixture-granite"] {
            let extra = try gpu(material) - plain
            XCTAssertLessThan(extra, Self.bound, "a 1080 frame of \(material) costs \(extra) ms of GPU time over a plain one")
        }
    }
}
