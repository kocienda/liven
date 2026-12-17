import XCTest
import simd
@testable import LivenEngine

/// The keys `[B10]` gives `veins`, by numbers: `breaks`, a vein's strength falling along it to gaps, and `bands`, the
/// veins gathering into bands with clear stone between and a band's cloud; each the shader's own, faded to its mean
/// under the pixel, and a table that writes none of them laid out as before.
extension VeinsTests {
    /// A stone with every feature and the new keys.
    func bandedStone() -> PatternPaint.Veins {
        var v = stone()
        v.breaks = 0.8
        v.bands = 260
        v.bandWidth = 90
        v.bandCloud = 0.7
        return v
    }

    /// The twin gives what the shader gives with the new keys written.
    func testBreaksAndBandsAreTheShadersOwn() throws {
        let words = bandedStone().words
        var g = SystemRandomNumberGenerator()
        let places: [(SIMD3<Float>, Float)] = (0 ..< 512).map { _ in
            (SIMD3(Float.random(in: -400 ... 400, using: &g), Float.random(in: -200 ... 200, using: &g), Float.random(in: -60 ... 60, using: &g)),
             Float(pow(2.0, Double.random(in: -4 ... 8, using: &g))))
        }
        let gpu = try shaderAnswers(words, places, seed: 9)
        var differ = 0
        for ((p, fp), shader) in zip(places, gpu) {
            let cpu = answers(PatternField.veins(p, fp: fp, seed: 9, words: words, base: base))
            if zip(cpu, shader).contains(where: { abs($0 - $1) > 2e-3 * max(1, abs($0)) }) { differ += 1 }
        }
        XCTAssertLessThanOrEqual(differ, 10, "places where the twin and the shader differ, of \(places.count)")
    }

    /// With none of the new keys the spare words stay 0, which the shader reads as the veins of before.
    func testBreaksAndBandsLeftOutLeaveTheWordsAsBefore() {
        let w = stone().words
        XCTAssertEqual(w[6].y, 0, "no breaks")
        XCTAssertEqual(w[6].z, 0, "no bands")
        XCTAssertEqual(w[6].w, 0, "no band width")
        XCTAssertEqual(w[8].z, 0, "no band cloud")
    }

    /// Down one vein's middle, a plain vein is dark all the way; with `breaks` at 1 it has gaps where the stone shows
    /// whole and stretches where it is whole, and with `breaks` at a half it is never wholly gone.
    func testBreaksLeaveGapsAlongAVein() {
        var v = plain()
        let along = stride(from: Float(-400), through: 400, by: 2).map { SIMD3<Float>(51, $0, 7) }
        XCTAssertTrue(along.allSatisfy { sample($0, v).color.x < 1e-3 }, "whole with no breaks")
        v.breaks = 1
        let broken = along.map { sample($0, v).color.x }
        let gaps = broken.filter { $0 > 0.999 }.count, whole = broken.filter { $0 < 1e-3 }.count
        XCTAssertGreaterThan(gaps, along.count / 10, "gaps along it")
        XCTAssertGreaterThan(whole, along.count / 4, "and stretches where it is whole")
        v.breaks = 0.5
        XCTAssertTrue(along.allSatisfy { sample($0, v).color.x < 0.51 }, "half broken, never gone")
    }

    /// With bands 500 px apart and 150 wide, of the veins one in every 100 px some stand dark in a band and the rest
    /// are gone, clear stone, in runs: the dark ones in no more than three runs and the gone ones between them. A
    /// band's cloud darkens the stone between its veins and none outside it.
    func testBandsGatherTheVeins() {
        var v = plain()
        v.bands = 500
        v.bandWidth = 150
        let middles = (-10 ..< 10).map { Float($0) * 100 + 50 }
        let dark = middles.map { sample(SIMD3($0 + 1, 7, 3), v).color.x < 0.1 }
        let gone = middles.map { sample(SIMD3($0 + 1, 7, 3), v).color.x > 0.999 }
        XCTAssertGreaterThanOrEqual(dark.filter { $0 }.count, 3, "veins in the bands")
        XCTAssertGreaterThanOrEqual(gone.filter { $0 }.count, 8, "clear stone between")
        let runs = zip([false] + dark, dark).filter { !$0 && $1 }.count
        XCTAssertLessThanOrEqual(runs, 5, "the dark veins gather")
        v.bandCloud = 1
        v.cloudSize = 30
        var inside: [Float] = [], outside: [Float] = []
        for (k, m) in middles.enumerated() {
            if dark[k] { inside.append(sample(SIMD3(m + 15, 7, 3), v).color.x) }
            if k + 1 < middles.count, gone[k], gone[k + 1] { outside.append(sample(SIMD3(m + 50, 7, 3), v).color.x) }
        }
        XCTAssertFalse(outside.isEmpty)
        XCTAssertLessThan(inside.min() ?? 1, 0.9, "the stone in a band is clouded")
        XCTAssertTrue(outside.allSatisfy { $0 > 0.999 }, "and outside one it is clear")
    }

    /// Under the pixel a broken, banded vein is its mean: its strength's mean times the bands' share of the stone.
    func testBreaksAndBandsFadeToTheirMean() {
        var v = plain()
        v.breaks = 1
        v.bands = 500
        v.bandWidth = 150
        let mean = 1 - (150.0 / 500) * Shaders.veinsBreakMean * 10 / 100
        for x: Float in [3, 51, 177, 320] {
            XCTAssertEqual(sample(SIMD3(x, 11, 5), v, fp: 1e5).color.x, mean, accuracy: 1e-4, "at \(x)")
        }
    }
}
