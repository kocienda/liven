import AVFoundation
import XCTest
@testable import LivenKit

/// A breakdown's frames given to its shots, and a stretch of a drawing written alone: the shots tile the video frame
/// for frame, and a stretch is the same frames the whole drawing gives, over `Examples/breakdown.liven`.
final class ShotFramesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shot-frames-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    var example: URL { package.appendingPathComponent("Examples/breakdown.liven") }

    /// The example, at its own rate or with its `fps` line written as another.
    func breakdown(fps: String? = nil) throws -> Drawing {
        guard let fps else { return try loadDrawing(scene: example) }
        let text = try String(contentsOf: example, encoding: .utf8).replacingOccurrences(of: "fps = 30\n", with: "fps = \(fps)\n")
        return try loadDrawing(text: text, at: example)
    }

    /// Every frame in exactly one range, in order, and each frame in the range of the shot whose stretch holds it.
    func assertTiles(_ d: Drawing, file: StaticString = #filePath, line: UInt = #line) throws {
        let b = try XCTUnwrap(d.breakdown, file: file, line: line)
        let ranges = try XCTUnwrap(d.shotFrames, file: file, line: line)
        XCTAssertEqual(ranges.count, b.shots.count, file: file, line: line)
        XCTAssertEqual(ranges.first?.lowerBound, 0, file: file, line: line)
        XCTAssertEqual(ranges.last?.upperBound, d.frames, file: file, line: line)
        for (a, z) in zip(ranges, ranges.dropFirst()) { XCTAssertEqual(a.upperBound, z.lowerBound, file: file, line: line) }
        for (i, r) in ranges.enumerated() {
            XCTAssertFalse(r.isEmpty, "shot \(b.shots[i].name) has frames", file: file, line: line)
            for f in r {
                let t = Double(f) / d.env.fps
                XCTAssertEqual(b.shot(at: t), i, "frame \(f)", file: file, line: line)
            }
            // Its first frame is at or after its marker, and less than a frame after it.
            if i > 0 {
                let first = Double(r.lowerBound) / d.env.fps
                XCTAssertGreaterThanOrEqual(first, b.shots[i].start, file: file, line: line)
                XCTAssertLessThan(first - b.shots[i].start, 1 / d.env.fps, file: file, line: line)
            }
        }
    }

    func testShotsTileTheVideo() throws {
        try assertTiles(try breakdown())
    }

    func testShotsTileTheVideoAtAFractionalRate() throws {
        let d = try breakdown(fps: "29.97")
        XCTAssertEqual(MovieTimebase(fps: d.env.fps).ticksPerFrame, 1001)
        try assertTiles(d)
    }

    func testAShotTooShortForAFrameHasNoneAndTheRestStillTile() throws {
        var b = try XCTUnwrap(try breakdown().breakdown)
        // A shot squeezed between two frames' times, after the second: it holds no frame's time.
        let k = Double(Int(b.shots[1].start * 30) + 1)
        b.shots.insert(b.shots[2], at: 2)
        b.shots[2].start = (k + 0.2) / 30
        b.shots[3].start = (k + 0.4) / 30
        XCTAssertLessThan(b.shots[3].start, b.shots[4].start)
        let ranges = b.frames(fps: 30, count: 900)
        XCTAssertEqual(ranges.count, b.shots.count)
        XCTAssertEqual(ranges.first?.lowerBound, 0)
        XCTAssertEqual(ranges.last?.upperBound, 900)
        for (a, z) in zip(ranges, ranges.dropFirst()) { XCTAssertEqual(a.upperBound, z.lowerBound) }
        XCTAssertTrue(ranges[2].isEmpty)
    }

    func testAStretchWrittenAsFramesIsTheWholeDrawingsFrames() throws {
        let d = try breakdown()
        let shot = try XCTUnwrap(d.shotFrames)[2]
        let stretch = shot.lowerBound..<(shot.lowerBound + 3)
        let dir = scratch.appendingPathComponent("stretch")
        var seen: [Int] = []
        try writeFrames(d, to: dir, frames: stretch) { done, total in
            XCTAssertEqual(total, 3)
            seen.append(done)
            return true
        }
        XCTAssertEqual(seen, [1, 2, 3])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted(), ["frame-0000.png", "frame-0001.png", "frame-0002.png"])
        for (n, f) in stretch.enumerated() {
            let one = scratch.appendingPathComponent("whole-\(f).png")
            try d.writeFrame(at: Double(f) / d.env.fps, to: one)
            XCTAssertEqual(try Data(contentsOf: dir.appendingPathComponent(String(format: "frame-%04d.png", n))), try Data(contentsOf: one), "frame \(f)")
        }
    }

    func testAStretchIsClampedToTheDrawing() throws {
        let d = try breakdown()
        XCTAssertEqual(d.stretch(nil), 0..<d.frames)
        XCTAssertEqual(d.stretch((d.frames - 2)..<(d.frames + 5)), (d.frames - 2)..<d.frames)
    }

    func testAStretchWrittenAsAMovieHoldsItsFramesFromZero() async throws {
        let d = try breakdown()
        let shot = try XCTUnwrap(d.shotFrames)[1]
        let stretch = shot.lowerBound..<(shot.lowerBound + 4)
        let url = scratch.appendingPathComponent("stretch.mov")
        try writeMovie(d, to: url, frames: stretch)
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var stamps: [CMTime] = []
        while let sample = output.copyNextSampleBuffer() {
            if CMSampleBufferGetNumSamples(sample) > 0 { stamps.append(CMSampleBufferGetPresentationTimeStamp(sample)) }
        }
        let timebase = MovieTimebase(fps: d.env.fps)
        XCTAssertEqual(stamps, (0..<4).map { timebase.time(ofFrame: $0) })
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, Double(4) / d.env.fps, accuracy: 1e-9)
    }
}
