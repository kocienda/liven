import CoreGraphics
import Foundation
@testable import LivenKit
import Metal
import XCTest

/// A movie's `shutter` and `samples`: read with their refusals, and each written frame the premultiplied average of
/// its samples across its open time, a frame in which nothing moves drawn once and a shutter of 0 the picture of
/// today.
final class ShutterTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func refusal(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
            XCTFail("the movie was read", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// A white disc crossing a dark ground from 0.2 s to 1.2 s, then held to the end at 2 s.
    func crossing(_ keys: String = "") -> String {
        "size = [320, 180]\nfps = 30\nend = 2\n\(keys)\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#202020\"\npattern = \"plain\"\n[style.shadow]\nalpha = 0\n\n"
            + "[[shape]]\nkind = \"disc\"\ncolor = \"#ffffff\"\nat = [40, 90]\nsize = [40, 40]\nmove = { at = 0.2, dur = 1, to = [280, 90], ease = \"linear\" }\n"
    }

    /// An image's bytes as 8-bit premultiplied RGBA in sRGB.
    func bytes(_ image: CGImage) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: image.width * image.height * 4)
        out.withUnsafeMutableBytes { raw in
            let ctx = CGContext(data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
            ctx.setBlendMode(.copy)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return out
    }

    func testTheKeysAreRead() throws {
        XCTAssertNil(try scene(crossing()).shutter, "no key is one instant a frame")
        XCTAssertNil(try scene(crossing("shutter = 0")).shutter, "a shutter of 0 is no shutter")
        XCTAssertEqual(try scene(crossing("shutter = 0.5")).shutter, Shutter(open: 0.5, samples: 8), "8 samples by default")
        XCTAssertEqual(try scene(crossing("shutter = 1\nsamples = 32")).shutter, Shutter(open: 1, samples: 32))
        XCTAssertEqual(try scene(crossing("shutter = 0.25\nsamples = 2")).shutter?.samples, 2)
        XCTAssertTrue(try scene(crossing("shutter = 0.5")).summary.contains("shutter: 0.5 open, 8 samples a frame (written pictures only)"))
    }

    func testTheKeysAreRefused() {
        for bad in ["shutter = 1.5", "shutter = -0.1", "shutter = \"half\""] {
            XCTAssertTrue(refusal(crossing(bad)).contains("`shutter` is the share of a frame's time"), bad)
        }
        for bad in ["shutter = 0.5\nsamples = 1", "shutter = 0.5\nsamples = 33", "shutter = 0.5\nsamples = 2.5", "samples = \"many\""] {
            XCTAssertTrue(refusal(crossing(bad)).contains("`samples` is how many pictures"), bad)
        }
    }

    func testTheSamplesSpreadAcrossTheOpenTime() {
        let times = Shutter(open: 0.5, samples: 4).times(at: 1, fps: 25)
        XCTAssertEqual(times.count, 4)
        for (k, t) in times.enumerated() { XCTAssertEqual(t, 1 + 0.02 * Double(k) / 4, accuracy: 1e-12) }
    }

    func testAMovingDiscIsTheAverageOfItsSamples() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let s = try scene(crossing("shutter = 1\nsamples = 4"))
        let t = 0.7
        let times = s.exposureTimes(at: t)
        XCTAssertEqual(times.count, 4, "mid-move, every sample is drawn")
        let shuttered = bytes(try s.exposure(at: t))
        let pictures = try times.map { bytes(try s.image(at: $0, scale: 1, ground: true)) }
        var worst = 0
        for i in shuttered.indices {
            let mean = (pictures.reduce(0) { $0 + Int($1[i]) } + 2) / 4
            worst = max(worst, abs(Int(shuttered[i]) - mean))
        }
        XCTAssertLessThanOrEqual(worst, 1, "each byte is its samples' premultiplied average")
        XCTAssertNotEqual(shuttered, pictures[0], "the frame is blurred along the move")
    }

    func testAHeldFrameIsDrawnOnce() throws {
        let s = try scene(crossing("shutter = 0.5"))
        XCTAssertEqual(s.exposureTimes(at: 0), [0], "before the move, nothing moves across the open time")
        XCTAssertEqual(s.exposureTimes(at: 1.6), [1.6], "after the move, one picture")
        XCTAssertEqual(s.exposureTimes(at: 0.5).count, 8, "inside the move, eight")
        // The frame whose open time reaches into the move is drawn in full.
        XCTAssertEqual(s.exposureTimes(at: 0.2 - 0.25 / 30).count, 8)
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        XCTAssertEqual(bytes(try s.exposure(at: 1.6)), bytes(try s.image(at: 1.6, scale: 1, ground: true)))
    }

    func testAShutterOfZeroIsTodaysPicture() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let plain = try scene(crossing()), zero = try scene(crossing("shutter = 0"))
        for t in [0.0, 0.7, 1.6] {
            XCTAssertEqual(zero.exposureTimes(at: t), [t])
            XCTAssertEqual(try png(zero.exposure(at: t)), try png(plain.image(at: t, panels: [])), "at \(t)")
        }
    }

    func png(_ image: CGImage) throws -> Data {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("shutter-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        try writePNG(image, to: url)
        return try Data(contentsOf: url)
    }

    /// A simulated thing is laid on the straight line between two steps of its bake, so a shutter's samples of a
    /// falling ball each stand somewhere of their own and the blur is as fine as the samples.
    func testAFallingBallStandsBetweenStepsAtEachSample() throws {
        let text = "size = [400, 1000]\nfps = 30\nend = 2\nshutter = 1\nsamples = 8\n\n[physics]\nrate = 60\n\n"
            + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [200, 0]\nsize = 20\nphysics = { from = 0, gravity = [0, 800] }\n"
        let s = try scene(text)
        let times = s.exposureTimes(at: 1)
        XCTAssertEqual(times.count, 8)
        let ys = try times.map { try XCTUnwrap(s.framePose(s.actors[0], $0)?.0).y }
        for k in 1..<ys.count { XCTAssertGreaterThan(ys[k], ys[k - 1], "sample \(k) falls further than the one before") }
        // Eight samples across one frame at 60 steps a second fall between steps, and each lies on the line between them.
        let store = try XCTUnwrap(s.store)
        let step = Int((times[1] * 60).rounded(.down))
        let a = store.state(0, step: step), b = store.state(0, step: step + 1)
        let share = times[1] * 60 - Double(step)
        XCTAssertGreaterThan(share, 0)
        XCTAssertEqual(ys[1], a.y + share * (b.y - a.y), accuracy: 1e-6)
    }
}
