import CoreGraphics
import Foundation
import Metal
@testable import LivenKit
import XCTest

/// That what the GPU painter keeps of a drawing is only ever a shortcut: a frame is the same bytes whatever was
/// painted before it, in whatever order, on however many threads, and however the plan's work was split.
final class GPUFrameIndependenceTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func bytes(_ drawing: Drawing, at t: Double) throws -> Data {
        let image = try Painter.during(.gpu) { try drawing.image(at: t, scale: 1, ground: true) }
        return try XCTUnwrap(image.dataProvider?.data as Data?)
    }

    /// Eight moments across the movie, then each of its named stills.
    func moments(_ drawing: Drawing) -> [Double] {
        (0 ..< 8).map { drawing.until * Double($0) / 7 } + ((drawing as? Scene)?.schedule.stills.map(\.time) ?? [])
    }

    func testAFrameIsTheSameBytesWhateverWasPaintedBefore() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        for movie in try PainterCoverageTests().movies() {
            let name = movie.lastPathComponent
            let warm = try loadDrawing(scene: movie), other = try loadDrawing(scene: movie)
            let times = moments(warm)
            // In order, each frame on what the frames before it left kept.
            let kept = try times.map { try bytes(warm, at: $0) }
            // Each from a store with nothing in it.
            for (i, t) in times.enumerated() {
                (other as? Scene)?.paintStore.empty()
                XCTAssertEqual(try bytes(other, at: t), kept[i], "\(name) at \(t), painted from nothing")
            }
            // And in the other order, from nothing kept, which is a movie just read.
            (other as? Scene)?.paintStore.empty()
            for (i, t) in times.enumerated().reversed() {
                XCTAssertEqual(try bytes(other, at: t), kept[i], "\(name) at \(t), painted last frame first")
            }
        }
    }

    func testSplitsAgree() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let movie = package.appendingPathComponent("Examples/neomod.liven")
        let one = try Cores.splitting(workers: 1) { try bytes(try loadDrawing(scene: movie), at: 0) }
        let eight = try Cores.splitting(workers: 8, ignoringFloors: true) { try bytes(try loadDrawing(scene: movie), at: 0) }
        XCTAssertEqual(one, eight)
    }

    func testThreads() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let movie = package.appendingPathComponent("Examples/chirp.toml")
        let alone = try loadDrawing(scene: movie), together = try loadDrawing(scene: movie)
        let times = (0 ..< 8).map { alone.until * Double($0) / 7 }
        let expected = try times.map { try bytes(alone, at: $0) }
        let lock = NSLock()
        var painted = [Data?](repeating: nil, count: times.count)
        DispatchQueue.concurrentPerform(iterations: times.count) { i in
            let data = try? bytes(together, at: times[i])
            lock.lock()
            painted[i] = data
            lock.unlock()
        }
        for i in times.indices { XCTAssertEqual(painted[i], expected[i], "chirp at \(times[i]), painted beside seven others") }
    }
}
