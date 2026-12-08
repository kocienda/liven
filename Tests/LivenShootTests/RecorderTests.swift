import AVFoundation
import Foundation
import ImageIO
import LivenKit
@testable import LivenShoot
import UniformTypeIdentifiers
import XCTest

/// The recorder's parts that need no screen: its buffer, its record, the request the agent is sent, and the movie a
/// recording's frames are written as.
final class RecorderTests: XCTestCase {
    func testBufferIsTheFrameAtItsScaleWithEvenSides() {
        XCTAssertTrue(RecorderSizing.pixels(points: CGSize(width: 1280, height: 800), scale: 2) == (2560, 1600))
        XCTAssertTrue(RecorderSizing.pixels(points: CGSize(width: 641.5, height: 400), scale: 1) == (642, 400))
        XCTAssertTrue(RecorderSizing.pixels(points: CGSize(width: 641, height: 401), scale: 1) == (642, 402))
    }

    func testBufferGrowsByAFrameDrawnSmallerThanIt() {
        // The spike's window with its shadow was drawn at 0.906 of a buffer sized from its frame.
        let grown = RecorderSizing.pixels(points: CGSize(width: 1000, height: 600), scale: 2, contentScale: 0.906)
        XCTAssertEqual(grown.width, 2208)
        XCTAssertEqual(grown.height, 1326)
        XCTAssertTrue(RecorderSizing.needsGrowing(contentScale: 0.906))
        XCTAssertFalse(RecorderSizing.needsGrowing(contentScale: 1))
        XCTAssertFalse(RecorderSizing.needsGrowing(contentScale: 0.9995))
        XCTAssertFalse(RecorderSizing.needsGrowing(contentScale: 0))
    }

    func testAGrownRecordingKeepsOnlyTheGrownStreamsFramesAndContent() {
        // The shadowed window: the first stream drew its content at 0.913 of a 2360 × 3528 buffer, and the grown
        // stream's buffer is 2584 × 3864. Frames still queued from the first stream arrive after the request to grow,
        // both before the grown stream is in place and after.
        struct Frame { var stream: Int; var scale: Double; var rect: CGRect; var size: (Int, Int) }
        let shrunk = CGRect(x: 102.5, y: 153.2, width: 1146, height: 1713.37)
        let whole = CGRect(x: 0, y: 0, width: 1292, height: 1932)
        let old = Frame(stream: 1, scale: 0.913, rect: shrunk, size: (2360, 3528))
        let new = Frame(stream: 2, scale: 1, rect: whole, size: (2584, 3864))

        var gate = RecorderGate<Int>()
        var kept: [(Int, Int)] = []
        func take(_ f: Frame) -> RecorderGate<Int>.Verdict {
            let verdict = gate.frame(from: f.stream, contentScale: f.scale, contentRect: f.rect)
            if verdict == .keep { kept.append(f.size) }
            return verdict
        }

        gate.swapped(to: 1)
        XCTAssertEqual(take(old), .grow(0.913))
        // Late frames of the old stream while the grown one is being made.
        for _ in 0..<3 { XCTAssertEqual(take(old), .drop) }
        gate.swapped(to: 2)
        // Late frames of the old stream after the grown one is in place.
        for _ in 0..<2 { XCTAssertEqual(take(old), .drop) }
        for _ in 0..<5 { XCTAssertEqual(take(new), .keep) }
        // One more stray from the old stream, and a frame the grown stream draws slightly small again: no second grow.
        XCTAssertEqual(take(old), .drop)
        XCTAssertEqual(gate.frame(from: 2, contentScale: 0.98, contentRect: whole), .keep)

        XCTAssertEqual(kept.count, 5)
        XCTAssertTrue(kept.allSatisfy { $0 == (2584, 3864) })
        XCTAssertEqual(gate.content, Rect(x: 0, y: 0, w: 1292, h: 1932))
        XCTAssertEqual(gate.contentScale, 1)
    }

    func testAStoppedStreamsLateFramesAreDroppedUntilAnotherIsInPlace() {
        var gate = RecorderGate<Int>()
        gate.swapped(to: 1)
        XCTAssertEqual(gate.frame(from: 1, contentScale: 1, contentRect: nil), .keep)
        gate.swapped(to: nil)
        XCTAssertEqual(gate.frame(from: 1, contentScale: 1, contentRect: nil), .drop)
        gate.swapped(to: 2)
        XCTAssertEqual(gate.frame(from: 1, contentScale: 1, contentRect: nil), .drop)
        XCTAssertEqual(gate.frame(from: 2, contentScale: 1, contentRect: nil), .keep)
    }

    func testAWindowFilmedWithItsShadowIsFoundInsideThePicture() {
        // The real bundle: a 1180 × 1764-point window at scale 2 filmed with its shadow, every frame 2584 × 3864, the
        // opaque window at 112, 76. The shadow is uneven, 76 px above and 260 below, and ScreenCaptureKit's content
        // rectangle is the whole picture, so neither says where the window stands.
        let (width, height) = (2584, 3864)
        let window = (width: 2360, height: 3528)
        let (left, top) = (112, 76)
        let corner = 20
        func alpha(_ x: Int, _ y: Int) -> UInt8 {
            let (wx, wy) = (x - left, y - top)
            if wx >= 0, wy >= 0, wx < window.width, wy < window.height {
                // Rounded corners: outside the quarter circle the shadow shows through.
                let cx = wx < corner ? corner - wx : wx >= window.width - corner ? wx - (window.width - corner - 1) : 0
                let cy = wy < corner ? corner - wy : wy >= window.height - corner ? wy - (window.height - corner - 1) : 0
                if cx * cx + cy * cy <= corner * corner { return 255 }
            }
            // The shadow, darkest just under the window and never opaque.
            let below = max(0, y - (top + window.height)), above = max(0, top - y)
            let aside = max(0, left - x, x - (left + window.width - 1))
            let reach = Double(max(below / 2, above, aside))
            return UInt8(max(0, 230 - reach * 2.5))
        }
        let found = RecorderSizing.window(in: width, height, window: window, alpha: alpha)
        XCTAssertEqual(found, Rect(x: 112, y: 76, w: 2360, h: 3528))

        let recording = Recording(filter: .window, rate: 60, origin: 0, length: 1,
                                  content: Rect(x: 0, y: 0, w: 1292, h: 1932), scale: 2, window: found)
        XCTAssertEqual(ShootPictures.object(recording, offset: 0, movie: nil)["origin"] as? [Double], [112, 76])
        let data = try? JSONSerialization.data(withJSONObject: recording.raw)
        XCTAssertEqual(data.flatMap { try? JSONSerialization.jsonObject(with: $0) }.flatMap(Recording.init), recording)

        // A window filmed without its shadow is its picture, read without a look at a pixel.
        XCTAssertEqual(RecorderSizing.window(in: 2360, 3528, window: window) { _, _ in 0 }, Rect(x: 0, y: 0, w: 2360, h: 3528))
        // A picture with no opaque window in it says nothing.
        XCTAssertNil(RecorderSizing.window(in: 40, 40, window: (20, 20)) { _, _ in 128 })
    }

    func testEachMovieFrameShowsTheLatestPictureAtOrBeforeIt() {
        XCTAssertEqual(RecordedMovie.choice(times: [0.1, 0.11, 0.2, 0.5], fps: 10), [0, 0, 2, 2, 2, 3])
        XCTAssertEqual(RecordedMovie.choice(times: [0, 1.0 / 60, 2.0 / 60], fps: 30), [0, 2])
        XCTAssertEqual(RecordedMovie.choice(times: [], fps: 30), [])
    }

    func testRecordingReadsBackItsFramesStopsAndContent() throws {
        let recording = Recording(
            filter: .window, rate: 60, origin: 1234.5, length: 4,
            frames: [.init(file: "frame-00000.png", time: 0.1), .init(file: "frame-00001.png", time: 0.117)],
            events: [.init(time: 0.09, kind: .started, width: 2560, height: 1600),
                     .init(time: 2, kind: .stopped, code: -3815, message: "Failed to find any displays or windows to capture"),
                     .init(time: 2.3, kind: .started, width: 2560, height: 1600)],
            dropped: 3, content: Rect(x: 0, y: 0, w: 1280, h: 800), scale: 2, contentScale: 0.906)
        let data = try JSONSerialization.data(withJSONObject: recording.raw)
        let back = try XCTUnwrap(Recording(try JSONSerialization.jsonObject(with: data)))
        XCTAssertEqual(back, recording)
        XCTAssertEqual(back.stops.map(\.code), [-3815])
        XCTAssertNil(Recording(["filter": "window"]))
    }

    func testSummarySaysFramesRateGapsDropsAndStops() {
        let frames = (0..<61).map { Recording.Frame(file: "f\($0)", time: Double($0) / 60) }
        let recording = Recording(filter: .application, rate: 60, origin: 0, length: 1, frames: frames,
                                  events: [.init(time: 0.5, kind: .stopped, code: 1)], dropped: 2)
        XCTAssertEqual(recording.summary, "61 frames over 1.0 s, 60.0 a second; gaps p50 17 ms, p95 17 ms, max 17 ms; 2 dropped, 1 stop")
    }

    func testRecordRequestRoundTripsAndNamesWhatIsWrong() throws {
        let asked = AgentRecord(bundleID: "dev.tugapp.app", windows: [42, 7], filter: .window, seconds: 12, out: "/tmp/r",
                                movie: "hevc", fps: 24, cursor: true, shadow: true)
        let data = try JSONSerialization.data(withJSONObject: asked.raw)
        XCTAssertEqual(try AgentRecord(try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])), asked)
        XCTAssertEqual(asked.settings.windows, [42, 7])
        XCTAssertEqual(asked.settings.rate, 60)

        let plain = try AgentRecord(["app": "a.b", "seconds": 3, "out": "/tmp/r"])
        XCTAssertEqual(plain.filter, .application)
        XCTAssertNil(plain.movie)
        XCTAssertFalse(plain.cursor)

        XCTAssertThrowsError(try AgentRecord(["seconds": 3, "out": "/tmp/r"]))
        XCTAssertThrowsError(try AgentRecord(["app": "a.b", "seconds": 0, "out": "/tmp/r"]))
        XCTAssertThrowsError(try AgentRecord(["app": "a.b", "seconds": 3, "out": "relative"]))
        XCTAssertThrowsError(try AgentRecord(["app": "a.b", "seconds": 3, "out": "/tmp/r", "filter": "screen"]))
        XCTAssertThrowsError(try AgentRecord(["app": "a.b", "seconds": 3, "out": "/tmp/r", "movie": "gif"]))
    }

    func testRecordedFramesWriteAMovieAtTheAskedRate() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("recorder-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let frames = try [0.0, 0.07, 0.31].enumerated().map { n, t in
            (url: try png(width: 64, height: 32, gray: CGFloat(n) / 3, in: folder, named: "f\(n).png"), time: t)
        }
        let movie = folder.appendingPathComponent("m.mov")
        try RecordedMovie.write(frames: frames, fps: 10, to: movie, format: .prores)
        let asset = AVURLAsset(url: movie)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
        XCTAssertEqual(track.naturalSize, CGSize(width: 64, height: 32))
        XCTAssertEqual(asset.duration.seconds, 0.4, accuracy: 0.001)

        let wide = [(url: try png(width: 4098, height: 2, gray: 0, in: folder, named: "wide.png"), time: 0.0)]
        XCTAssertThrowsError(try RecordedMovie.write(frames: wide, fps: 10, to: folder.appendingPathComponent("w.mp4"), format: .h264)) {
            XCTAssertTrue("\($0)".contains("4096"), "\($0)")
        }
    }

    private func png(width: Int, height: Int, gray: CGFloat, in folder: URL, named name: String) throws -> URL {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue))
        ctx.setFillColor(CGColor(red: gray, green: gray, blue: gray, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let url = folder.appendingPathComponent(name)
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, try XCTUnwrap(ctx.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return url
    }
}
