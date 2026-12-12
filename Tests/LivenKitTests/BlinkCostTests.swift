import XCTest
import CoreGraphics
@testable import LivenKit

/// The blinking egg (`Fixtures/blink/blink.liven`): one loft with an open relief for the eye's opening, two regions its
/// lids carry through that opening, and a crease and a fold whose `frame.rise` moves while the lid shuts. A frame in
/// which those rises move stands the surface again where they reach and keeps the written mesh's cut, rim, indices and
/// carried shares, so it costs what the reached vertices cost and never what lofting the host costs.
final class BlinkCostTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/blink")

    func bytes(_ image: CGImage) throws -> Data { try XCTUnwrap(image.dataProvider?.data) as Data }

    /// Twenty frames of the blink, each at rises no other frame has, painted warm. Alone they take about 0.2 s of
    /// processor time; with the host's mesh made again in each, as it once was, about 40 s across the cores.
    func testAFrameOfTheBlinkCostsWhatItsRisesReach() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("blink.liven")) as? Scene)
        let fps = 30.0
        // Warm: the host lofted, its art lifted and the painter's store filled, at a frame before those measured.
        let first = try s.image(at: 4 / fps, scale: 1, ground: true)
        let (last, seconds) = try cpuSeconds { () -> CGImage in
            var image = first
            for k in 5..<25 { image = try s.image(at: Double(k) / fps, scale: 1, ground: true) }
            return image
        }
        XCTAssertNotEqual(try bytes(first), try bytes(last), "the lid moves across the frames measured")
        XCTAssertLessThan(seconds, 1.5, "twenty frames of the blink took \(seconds) s of processor time")
    }
}
