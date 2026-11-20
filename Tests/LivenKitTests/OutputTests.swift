import AVFoundation
import XCTest
@testable import LivenKit

/// The two writers over `Examples/hello.toml`: with no callback they write what they always wrote; with one they
/// report each frame, and a callback that answers stop leaves nothing behind.
final class OutputTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-output-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func hello() throws -> Drawing {
        try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
    }

    func names(in dir: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
    }

    /// The video frames a movie holds, counted by reading every sample.
    func movieFrames(_ url: URL) async throws -> Int {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var count = 0
        while let sample = output.copyNextSampleBuffer() {
            if CMSampleBufferGetNumSamples(sample) > 0 { count += 1 }
        }
        XCTAssertEqual(reader.status, .completed)
        return count
    }

    func testFramesWithNoCallbackAreEveryFrameAsWriteFrameDrawsIt() throws {
        let d = try hello()
        let dir = scratch.appendingPathComponent("frames")
        try writeFrames(d, to: dir)
        let expected = (0..<d.frames).map { String(format: "frame-%04d.png", $0) }
        XCTAssertEqual(try names(in: dir), expected)
        for f in [0, d.frames / 2, d.frames - 1] {
            let one = scratch.appendingPathComponent("one-\(f).png")
            try d.writeFrame(at: Double(f) / d.env.fps, to: one)
            XCTAssertEqual(try Data(contentsOf: dir.appendingPathComponent(expected[f])), try Data(contentsOf: one), "frame \(f)")
        }
    }

    func testFramesReportEachFrameWithARisingCount() throws {
        let d = try hello()
        var seen: [Int] = []
        try writeFrames(d, to: scratch.appendingPathComponent("frames")) { done, total in
            XCTAssertEqual(total, d.frames)
            seen.append(done)
            return true
        }
        XCTAssertEqual(seen, Array(1...d.frames))
    }

    func testFramesStoppedLeaveNothingTheyWrote() throws {
        let d = try hello()
        // Into a folder this call makes: the folder goes too.
        let made = scratch.appendingPathComponent("made")
        var calls = 0
        XCTAssertThrowsError(try writeFrames(d, to: made) { done, _ in calls += 1; return done < 5 }) {
            XCTAssertTrue($0 is CancellationError, "\($0)")
        }
        XCTAssertEqual(calls, 5)
        XCTAssertFalse(FileManager.default.fileExists(atPath: made.path))

        // Into a folder that was there: what was in it before stays, and only that.
        let there = scratch.appendingPathComponent("there")
        try FileManager.default.createDirectory(at: there, withIntermediateDirectories: true)
        try Data("keep".utf8).write(to: there.appendingPathComponent("notes.txt"))
        try Data("old".utf8).write(to: there.appendingPathComponent("frame-0002.png"))
        XCTAssertThrowsError(try writeFrames(d, to: there) { done, _ in done < 5 }) {
            XCTAssertTrue($0 is CancellationError, "\($0)")
        }
        XCTAssertEqual(try names(in: there), ["frame-0002.png", "notes.txt"])
    }

    func testMovieWithNoCallbackHoldsEveryFrame() async throws {
        let d = try hello()
        let url = scratch.appendingPathComponent("hello.mov")
        try writeMovie(d, to: url)
        let frames = try await movieFrames(url)
        XCTAssertEqual(frames, d.frames)
    }

    func testMovieReportsEachFrameAndStoppedLeavesNoFile() throws {
        let d = try hello()
        let url = scratch.appendingPathComponent("stopped.mov")
        var seen: [Int] = []
        XCTAssertThrowsError(try writeMovie(d, to: url) { done, total in
            XCTAssertEqual(total, d.frames)
            seen.append(done)
            return done < 8
        }) {
            XCTAssertTrue($0 is CancellationError, "\($0)")
        }
        XCTAssertEqual(seen, Array(1...8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}
