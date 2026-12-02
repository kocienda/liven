import AVFoundation
import XCTest
@testable import LivenKit

/// A movie written with a sound beside its picture always finishes: whichever of the two runs out first is closed at
/// once, so the writer never waits on more of it, and a writer that stops coming ready is given up on with a reason
/// rather than waited on for good.
final class MovieSoundWriteTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-movie-sound-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// One flat picture `width` by `height`, drawn once and handed back for every frame.
    func picture(_ width: Int, _ height: Int) throws -> CGImage {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue))
        ctx.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try XCTUnwrap(ctx.makeImage())
    }

    /// A tone `seconds` long, so the sound track has something in it.
    func tone(_ seconds: Double) -> MovieSound {
        let frames = Int(seconds * Double(MovieSound.rate))
        var samples = [Int16](repeating: 0, count: frames * MovieSound.channels)
        for i in 0..<frames {
            let v = Int16(8_000 * sin(Double(i) * 2 * .pi * 440 / Double(MovieSound.rate)))
            samples[i * 2] = v
            samples[i * 2 + 1] = v
        }
        return MovieSound(samples: samples)
    }

    /// Writes `seconds` of picture at `fps` beside `sound`, at a size that keeps the encoder busy, and answers the
    /// lengths of the two tracks as written.
    func write(picture seconds: Double, fps: Double = 30, sound: MovieSound, width: Int = 1920, height: Int = 1080,
               format: MovieFormat = .h264) async throws -> (video: Double, audio: Double) {
        let image = try picture(width, height)
        let url = scratch.appendingPathComponent("movie-\(UUID().uuidString).\(format == .prores ? "mov" : "mp4")")
        let count = Int((seconds * fps).rounded())
        try writeMovie(width: width, height: height, fps: fps, ground: "#000000", frames: count, to: url, format: format,
                       sound: sound) { _ in (image, 1) }
        let asset = AVURLAsset(url: url)
        let videos = try await asset.loadTracks(withMediaType: .video)
        let audios = try await asset.loadTracks(withMediaType: .audio)
        let video = try await XCTUnwrap(videos.first).load(.timeRange).duration.seconds
        let audio = try await XCTUnwrap(audios.first).load(.timeRange).duration.seconds
        return (video, audio)
    }

    func testASoundAsLongAsThePictureIsWrittenWhole() async throws {
        let (video, audio) = try await write(picture: 4, sound: tone(4))
        XCTAssertEqual(video, 4, accuracy: 1e-6)
        XCTAssertEqual(audio, 4, accuracy: 0.05)
    }

    func testASoundShorterThanThePictureEndsAndThePictureRunsOn() async throws {
        let (video, audio) = try await write(picture: 4, sound: tone(1))
        XCTAssertEqual(video, 4, accuracy: 1e-6)
        XCTAssertEqual(audio, 1, accuracy: 0.05)
    }

    /// The sound is fed to its end after the last frame, and the movie, which is as long as its picture, cuts it there.
    func testASoundLongerThanThePictureIsCutAtThePicturesEnd() async throws {
        let (video, audio) = try await write(picture: 1, sound: tone(4))
        XCTAssertEqual(video, 1, accuracy: 1e-6)
        XCTAssertEqual(audio, 1, accuracy: 0.05)
    }

    func testASoundBesideAProResPictureIsWrittenWhole() async throws {
        let (video, audio) = try await write(picture: 2, sound: tone(2), width: 960, height: 540, format: .prores)
        XCTAssertEqual(video, 2, accuracy: 1e-6)
        XCTAssertEqual(audio, 2, accuracy: 0.05)
    }

    /// The animatic's shape: a small frame at 10 a second and a sound laid exactly as long, written many times over,
    /// as the test that once hung wrote it once.
    func testASmallSlowPictureBesideItsSoundFinishesEveryTime() async throws {
        for _ in 0..<20 {
            let (video, audio) = try await write(picture: 10.2, fps: 10, sound: tone(10.2), width: 200, height: 200)
            XCTAssertEqual(video, 10.2, accuracy: 1e-6)
            XCTAssertEqual(audio, 10.2, accuracy: 0.05)
        }
    }
}
