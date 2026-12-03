import CoreGraphics
import Foundation
import ImageIO
@testable import LivenAppCore
import LivenKit
import UniformTypeIdentifiers
import XCTest

final class ReferenceReadingTests: XCTestCase {
    private var folder: URL!
    private var movie: URL!

    /// A movie of three shots, cut at 1.5 s and 3 s: a blue frame with a disc drifting slowly across it, an amber
    /// frame, and a green frame with a disc crossing it fast. Each later frame covers the one before in a twentieth of
    /// a second, less than a frame at 10 a second, so the first frame of each shot is the shot's whole picture.
    private static let sceneText = """
    size = [320, 180]
    fps = 10
    end = 4.5

    [[shape]]
    kind = "rect"
    color = "#2050c0"
    shadow = false
    at = [160, 90]
    size = [320, 180]
    radius = 0

    [[shape]]
    kind = "disc"
    color = "#f0f0f0"
    shadow = false
    at = [80, 90]
    size = [40, 40]
    move = { at = 0, dur = 1.5, to = [130, 90], ease = "linear" }

    [[shape]]
    kind = "rect"
    color = "#e0a020"
    shadow = false
    at = [160, 90]
    size = [320, 180]
    radius = 0
    appear = { at = 1.45, dur = 0.05, scale = 1 }

    [[shape]]
    kind = "rect"
    color = "#30a050"
    shadow = false
    at = [160, 90]
    size = [320, 180]
    radius = 0
    appear = { at = 2.95, dur = 0.05, scale = 1 }

    [[shape]]
    kind = "disc"
    color = "#202020"
    shadow = false
    at = [40, 90]
    size = [40, 40]
    appear = { at = 2.95, dur = 0.05, scale = 1 }
    move = { at = 3, dur = 1.5, to = [280, 90], ease = "linear" }

    """

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("reference-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let scene = folder.appendingPathComponent("cuts.liven")
        try Self.sceneText.write(to: scene, atomically: true, encoding: .utf8)
        movie = folder.appendingPathComponent("cuts.mp4")
        try writeMovie(try loadDrawing(scene: scene, lenient: false), to: movie, format: .h264)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testTheCutsAreFoundAtTheirTimes() async throws {
        let reading = try await ReferenceReading.read(movie)
        XCTAssertEqual(reading.kind, .movie)
        XCTAssertEqual(reading.width, 320)
        XCTAssertEqual(reading.height, 180)
        // The engine writes the frame at the scene's end too: 46 frames at 10 a second.
        XCTAssertEqual(reading.duration, 4.6, accuracy: 0.01)
        XCTAssertEqual(reading.cuts.count, 2, "cuts found: \(reading.cuts)")
        guard reading.cuts.count == 2 else { return }
        XCTAssertEqual(reading.cuts[0], 1.5, accuracy: 0.01)
        XCTAssertEqual(reading.cuts[1], 3.0, accuracy: 0.01)
        XCTAssertEqual(reading.shots.map(\.start), [0] + reading.cuts)
        XCTAssertEqual(reading.shots.map(\.end), reading.cuts + [reading.duration])
    }

    /// The first shot's disc drifts across it on every frame, and the third's crosses it six times as fast; neither
    /// is a cut, since each is one shot changing steadily.
    func testMotionInsideAShotIsNotACut() async throws {
        let reading = try await ReferenceReading.read(movie)
        let inside = reading.cuts.filter { !(abs($0 - 1.5) < 0.01 || abs($0 - 3.0) < 0.01) }
        XCTAssertEqual(inside, [])
    }

    func testAScoreHighAmongHighScoresIsNotACutButOneAloneIs() {
        let times = (0..<30).map { Double($0) / 10 }
        let steady = [0] + Array(repeating: 0.12, count: 29)
        XCTAssertEqual(ReferenceReading.cuts(scores: steady, times: times), [])
        var lone = [0] + Array(repeating: 0.01, count: 29)
        lone[17] = 0.4
        XCTAssertEqual(ReferenceReading.cuts(scores: lone, times: times), [17])
        var small = lone
        small[17] = 0.05
        XCTAssertEqual(ReferenceReading.cuts(scores: small, times: times), [], "a jump below the least is not a cut")
    }

    func testEachStripCarriesItsShotsFramesAndTimes() async throws {
        let reading = try await ReferenceReading.read(movie)
        let cell = StripSheet.cell(width: 320, height: 180)
        XCTAssertEqual(cell.width, 360)
        XCTAssertEqual(cell.height, 203)
        let colors: [(r: Int, g: Int, b: Int)] = [(0x20, 0x50, 0xc0), (0xe0, 0xa0, 0x20), (0x30, 0xa0, 0x50)]
        XCTAssertEqual(reading.shots.count, 3)
        for (shot, color) in zip(reading.shots, colors) {
            XCTAssertEqual(shot.times, ReferenceReading.frameTimes(start: shot.start, end: shot.end))
            XCTAssertFalse(shot.times.isEmpty)
            for t in shot.times { XCTAssertTrue(t > shot.start && t < shot.end, "\(t) lies outside \(shot.start)–\(shot.end)") }
            // One row of up to three wide frames, each over its time's band, in 8 px gutters.
            let columns = min(shot.times.count, 3), rows = (shot.times.count + 2) / 3
            XCTAssertEqual(shot.strip.width, columns * cell.width + (columns + 1) * 8)
            XCTAssertEqual(shot.strip.height, rows * (cell.height + 24) + (rows + 1) * 8)
            // The first frame's middle is the shot's own color, not its neighbor's.
            let pixel = try XCTUnwrap(Self.pixel(of: shot.strip, x: 8 + cell.width / 2, yFromTop: 8 + cell.height / 2))
            XCTAssertEqual(pixel.r, color.r, accuracy: 24, "shot at \(shot.start)")
            XCTAssertEqual(pixel.g, color.g, accuracy: 24, "shot at \(shot.start)")
            XCTAssertEqual(pixel.b, color.b, accuracy: 24, "shot at \(shot.start)")
        }
    }

    func testFrameTimesFallInsideTheShotAndAreFewForAShortOne() {
        XCTAssertEqual(ReferenceReading.frameTimes(start: 0, end: 0.4), [0.2])
        XCTAssertEqual(ReferenceReading.frameTimes(start: 1, end: 2), [1.25, 1.75])
        XCTAssertEqual(ReferenceReading.frameTimes(start: 0, end: 30).count, 8)
    }

    /// A movie past the limit is read, not refused: across its whole length by frames sampled at a coarser step, its
    /// shots covering all of it, and the reading says the step it was read at.
    func testAReferencePastTheLimitIsReadAcrossItsWholeLength() async throws {
        let said = LockedLines()
        let reading = try await ReferenceReading.read(movie, longest: 2) { said.add($0) }
        let lines = said.lines
        // The movie as encoded runs a frame or so past the 4.5 s its scene asks for; its step is its own length
        // over the four samples two seconds hold at two a second.
        XCTAssertGreaterThan(reading.duration, 4.4)
        XCTAssertEqual(try XCTUnwrap(reading.step), reading.duration / 4, accuracy: 1e-9)
        XCTAssertEqual(reading.shots.first?.start, 0)
        XCTAssertEqual(try XCTUnwrap(reading.shots.last?.end), reading.duration, accuracy: 0.001)
        XCTAssertFalse(reading.shots.isEmpty)
        XCTAssertTrue(lines.first?.hasPrefix("reading cuts.mp4 across its whole length, a frame every") == true, "\(lines)")
        let short = try await ReferenceReading.read(movie)
        XCTAssertNil(short.step, "a movie inside the limit is read frame by frame")
        XCTAssertEqual(ReferenceReading.longest, 180)
    }

    /// A long movie is sampled at as many frames as three minutes are at two a second, whatever its length, each at
    /// the middle of its step; a movie up to the limit is not sampled.
    func testALongMovieIsSampledAtAsManyFramesAsThreeMinutesHold() {
        XCTAssertNil(ReferenceReading.sampling(duration: 180))
        XCTAssertNil(ReferenceReading.sampling(duration: 180.4))
        for duration in [600.0, 3600, 7200] {
            let step = try! XCTUnwrap(ReferenceReading.sampling(duration: duration))
            XCTAssertEqual(step, duration / 360, accuracy: 1e-9)
            let times = ReferenceReading.sampleTimes(duration: duration, step: step)
            XCTAssertEqual(times.count, 360)
            XCTAssertEqual(times[0], step / 2, accuracy: 1e-9)
            XCTAssertEqual(times[times.count - 1], duration - step / 2, accuracy: 1e-6)
        }
    }

    /// The reading of a long video says how it was read, so the treatment can weigh its cuts.
    func testTheTreatmentSaysHowALongVideoWasRead() async throws {
        let reading = try await ReferenceReading.read(movie, longest: 2)
        let text = Treatment.reading(reference: "cuts.mp4", reading: reading, heard: ReferenceReading.Heard(words: [], rate: nil, line: "it has no words"))
        XCTAssertTrue(text.contains("so it was read across its whole length by one frame every"), text)
        let short = try await ReferenceReading.read(movie)
        XCTAssertFalse(Treatment.reading(reference: "cuts.mp4", reading: short, heard: ReferenceReading.Heard(words: [], rate: nil, line: "it has no words"))
            .contains("read across its whole length"))
    }

    /// Stop cancels the turn's task, and a reading under a cancelled task ends rather than decoding the movie through.
    func testAStoppedReadingEnds() async throws {
        let movie = self.movie!
        let task = Task { try await ReferenceReading.read(movie) }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("a stopped reading read the movie through")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
    }

    func testAFileWithNoPictureIsRefused() async throws {
        let text = folder.appendingPathComponent("notes.mov")
        try "not a movie".write(to: text, atomically: true, encoding: .utf8)
        do {
            _ = try await ReferenceReading.read(text)
            XCTFail("a file with no picture was read")
        } catch {}
    }

    func testAnImageIsOneShotAtTheSizeAStageFrameIsSent() async throws {
        let image = folder.appendingPathComponent("board.png")
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 1600, height: 900, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 1600, height: 900))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(image as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(ctx.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        XCTAssertTrue(ReferenceReading.isImage(image))
        XCTAssertFalse(ReferenceReading.isImage(movie))
        let reading = try await ReferenceReading.read(image)
        XCTAssertEqual(reading.kind, .image)
        XCTAssertEqual(reading.cuts, [])
        XCTAssertEqual(reading.shots.count, 1)
        XCTAssertEqual(reading.shots[0].times, [])
        XCTAssertEqual(reading.shots[0].strip.width, PromptFrame.longest)
        XCTAssertEqual(reading.shots[0].strip.height, 450)
    }

    /// A pixel of `image` as 0 to 255 per channel, counted from its top left.
    private static func pixel(of image: CGImage, x: Int, yFromTop: Int) -> (r: Int, g: Int, b: Int)? {
        var bytes = [UInt8](repeating: 0, count: 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Core Graphics counts up from the bottom: shift the image so the wanted pixel lands on the context's one.
        ctx.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - yFromTop), width: image.width, height: image.height))
        return (Int(bytes[0]), Int(bytes[1]), Int(bytes[2]))
    }
}

/// The lines a reading says, kept from whatever thread says them.
private final class LockedLines: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String] = []

    func add(_ line: String) {
        lock.lock()
        kept.append(line)
        lock.unlock()
    }

    var lines: [String] {
        lock.lock()
        defer { lock.unlock() }
        return kept
    }
}
