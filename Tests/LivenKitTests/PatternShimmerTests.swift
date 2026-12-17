import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The shimmer fixture (`Fixtures/patterns/shimmer.liven`): four balls 16 px tall, one of each pattern kind at its
/// real end, each pattern far finer than a pixel, sliding right 0.23 px a frame. Filtered, every ball is its pattern's
/// mean: its color holds steady from frame to frame as it moves.
final class PatternShimmerTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/shimmer.liven")

    override func setUpWithError() throws { try requireCarried("neomod") }

    /// The mean of each channel over a box 28 px square about a ball, which holds the whole ball at every frame, so
    /// it moves only as the ball's own color does.
    func mean(_ b: LookBitmap, ball: Int) -> SIMD3<Double> {
        let cy = 40 + 40 * ball
        var sum = SIMD3<Double>(0, 0, 0)
        for y in cy - 14 ..< cy + 14 {
            for x in 87 ..< 115 {
                let i = (y * b.width + x) * 4
                sum += SIMD3(Double(b.bytes[i]), Double(b.bytes[i + 1]), Double(b.bytes[i + 2]))
            }
        }
        return sum / Double(28 * 28)
    }

    func testASmallPatternedBallHoldsItsColorAsItMoves() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        let frames = try (0 ..< 8).map { k in try LookBitmap(try s.image(at: Double(k) * 0.5, scale: 1, ground: true)) }
        for (ball, name) in ["rings", "veins", "weave", "cells"].enumerated() {
            let means = frames.map { mean($0, ball: ball) }
            for channel in 0 ..< 3 {
                let values = means.map { $0[channel] }
                let swing = values.max()! - values.min()!
                XCTAssertLessThan(swing, 0.6, "the \(name) ball's channel \(channel) holds steady as it moves: \(values)")
            }
        }
    }
}
