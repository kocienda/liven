import Clay
@testable import LivenKit
import XCTest

/// Clay keeps its own copy of Tug's wave, since it imports nothing of Liven's; the copy must be the engine's.
final class ClayWaveTests: XCTestCase {
    func testClaysWaveIsTheEnginesWave() {
        func pairs(_ tracks: [[(Double, Double)]]) -> [[[Double]]] { tracks.map { $0.map { [$0.0, $0.1] } } }
        XCTAssertEqual(pairs(ClayWave.tracks), pairs(Wave.tracks))
        XCTAssertEqual(ClayWave.period, Wave.period)
        XCTAssertEqual(ClayWave.barWidth, Wave.barWidth)
        XCTAssertEqual(ClayWave.gap, Wave.gap)
        for bar in 0..<3 {
            for step in 0...96 {
                let phase = Double(step) / 96
                XCTAssertEqual(ClayWave.scale(bar, phase: phase), Wave.scale(bar, phase), accuracy: 1e-12)
            }
        }
    }
}
