import Underling
@testable import LivenKit
import XCTest

/// Underling keeps its own copy of Tug's wave, since it imports nothing of Liven's; the copy must be the engine's.
final class UnderlingWaveTests: XCTestCase {
    func testUnderlingsWaveIsTheEnginesWave() {
        func pairs(_ tracks: [[(Double, Double)]]) -> [[[Double]]] { tracks.map { $0.map { [$0.0, $0.1] } } }
        XCTAssertEqual(pairs(UnderlingWave.tracks), pairs(Wave.tracks))
        XCTAssertEqual(UnderlingWave.period, Wave.period)
        XCTAssertEqual(UnderlingWave.barWidth, Wave.barWidth)
        XCTAssertEqual(UnderlingWave.gap, Wave.gap)
        for bar in 0..<3 {
            for step in 0...96 {
                let phase = Double(step) / 96
                XCTAssertEqual(UnderlingWave.scale(bar, phase: phase), Wave.scale(bar, phase), accuracy: 1e-12)
            }
        }
    }
}
