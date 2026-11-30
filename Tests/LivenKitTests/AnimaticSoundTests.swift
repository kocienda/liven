import AVFoundation
import XCTest
@testable import LivenKit

/// An animatic's sound: the take cut at the shots and the stretches `length` shots add, laid at the animatic's times,
/// silent under the slates and the added time, and silent with a reason where the words were not heard.
final class AnimaticSoundTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-animatic-sound-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    var fixtures: URL { package.appendingPathComponent("Tests/UnderlingTests/Fixtures") }

    /// A breakdown over the fixture take, its words heard from it: a title that adds a second before the first word,
    /// the speaker, a half-second insert in the middle of the take, and the speaker again.
    func talk(words: Bool = true, take: Bool = true) throws -> URL {
        let fm = FileManager.default
        if take { try fm.copyItem(at: fixtures.appendingPathComponent("example.wav"), to: scratch.appendingPathComponent("take.wav")) }
        if words { try fm.copyItem(at: fixtures.appendingPathComponent("example.words.json"), to: scratch.appendingPathComponent("talk.words.json")) }
        let url = scratch.appendingPathComponent("talk.liven")
        try """
        size = [200, 200]
        fps = 10

        [narration]
        audio = "take.wav"

        [shot.title]
        kind = "scene"
        length = 1

          [[shot.title.shape]]
          kind = "disc"
          at = [100, 100]
          size = 60

        [shot.hello]
        kind = "camera"
        cue = "This is some"

        [shot.insert]
        kind = "scene"
        length = 0.5

          [[shot.insert.shape]]
          kind = "disc"
          at = [100, 100]
          size = 40

        [shot.back]
        kind = "camera"
        cue = "to give an"
        """.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testTheTakeIsHeardWhereTheVideoHearsIt() throws {
        let a = try Animatic(scene: try talk())
        XCTAssertNil(a.silence)
        let sound = try XCTUnwrap(a.sound)
        let breakdown = try XCTUnwrap(a.drawing.breakdown)
        XCTAssertEqual(breakdown.gaps.count, 2)
        let timebase = MovieTimebase(fps: 10)
        var heard = 0, slates = 0
        for n in 0..<a.frames {
            for share in [0.0, 0.3, 0.7] {
                let t = timebase.seconds(ofFrame: n) + share / 10
                switch a.part(n) {
                case .slate:
                    XCTAssertNil(sound.takeTime(animatic: t), "frame \(n)")
                    slates += 1
                case .shot(_, let f):
                    let video = timebase.seconds(ofFrame: f) + share / 10
                    let expected = breakdown.takeTime(video: video)
                    let got = sound.takeTime(animatic: t)
                    XCTAssertEqual(got == nil, expected == nil, "frame \(n) at \(t)")
                    if let got, let expected {
                        XCTAssertEqual(got, expected, accuracy: 1e-9, "frame \(n)")
                        heard += 1
                    }
                }
            }
        }
        XCTAssertEqual(slates, 4 * 10 * 3)
        XCTAssertGreaterThan(heard, 100)
    }

    func testTheLaidSoundIsTheTakesOwnSamples() throws {
        let a = try Animatic(scene: try talk())
        let take = try MovieSound.read(scratch.appendingPathComponent("take.wav"))
        XCTAssertEqual(Double(take.frames) / 48_000, 4.576, accuracy: 0.001)
        XCTAssertTrue(take.samples.contains { $0 != 0 })
        let laid = try XCTUnwrap(try a.laidSound())
        XCTAssertEqual(laid.frames, Int((MovieTimebase(fps: 10).seconds(ofFrame: a.frames) * 48_000).rounded()))
        // Each piece is the take from its time.
        for piece in try XCTUnwrap(a.sound).pieces {
            let to = Int((piece.at * 48_000).rounded()), from = Int((piece.take * 48_000).rounded())
            let n = min(Int((piece.length * 48_000).rounded()), take.frames - from)
            guard n > 0 else { continue }
            XCTAssertEqual(laid.samples[to * 2..<(to + n) * 2], take.samples[from * 2..<(from + n) * 2])
        }
        // Silent under every slate.
        for i in 0..<4 {
            let start = a.ranges[i].lowerBound + 10 * i
            let from = start * 4_800, to = (start + 10) * 4_800
            XCTAssertTrue(laid.samples[from * 2..<to * 2].allSatisfy { $0 == 0 }, "slate \(i)")
        }
    }

    func testTheMovieCarriesTheSoundAsLongAsThePicture() async throws {
        let a = try Animatic(scene: try talk())
        let url = scratch.appendingPathComponent("animatic.mp4")
        try a.write(to: url)
        let asset = AVURLAsset(url: url)
        let audios = try await asset.loadTracks(withMediaType: .audio)
        let videos = try await asset.loadTracks(withMediaType: .video)
        let audio = try XCTUnwrap(audios.first)
        let video = try XCTUnwrap(videos.first)
        let heard = try await audio.load(.timeRange).duration.seconds
        let seen = try await video.load(.timeRange).duration.seconds
        XCTAssertEqual(seen, Double(a.frames) / 10, accuracy: 1e-6)
        XCTAssertEqual(heard, seen, accuracy: 0.1 / 2)
        // The sound reads back with something in it.
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: audio, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16,
                                                                             AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var loudest: Int16 = 0
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            var data = [Int16](repeating: 0, count: CMBlockBufferGetDataLength(block) / 2)
            data.withUnsafeMutableBytes { _ = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: $0.count, destination: $0.baseAddress!) }
            loudest = max(loudest, data.map { $0 == .min ? .max : abs($0) }.max() ?? 0)
        }
        XCTAssertGreaterThan(loudest, 1_000)
    }

    func testSilentWithAReason() throws {
        let estimated = try Animatic(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        XCTAssertNil(estimated.sound)
        XCTAssertEqual(estimated.silence, "the scene's `[narration]` names no take")
        // A take whose words have not been made: shots that add their own time, since a `cue` needs the words.
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("example.wav"), to: scratch.appendingPathComponent("take.wav"))
        let url = scratch.appendingPathComponent("lengths.liven")
        try """
        size = [200, 200]
        fps = 10

        [narration]
        audio = "take.wav"

        [shot.hello]
        kind = "camera"
        length = 1

        [shot.more]
        kind = "camera"
        length = 1
        """.write(to: url, atomically: true, encoding: .utf8)
        let unheard = try Animatic(scene: url)
        XCTAssertNil(unheard.sound)
        XCTAssertEqual(unheard.silence, "its take `take.wav` has no words heard from it yet: `liven transcribe` makes them")
        XCTAssertNil(try unheard.laidSound())
    }

    func testSilentWhereTheWordsAreAnEstimate() throws {
        let url = try talk()
        let words = scratch.appendingPathComponent("talk.words.json")
        var json = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: words)) as? [String: Any])
        json["estimated"] = true
        try JSONSerialization.data(withJSONObject: json).write(to: words)
        let a = try Animatic(scene: url)
        XCTAssertNil(a.sound)
        XCTAssertEqual(a.silence, "its words are estimated from a speaking rate, not heard from its take `take.wav`")
    }

    func testSilentWhereTheTakeIsGone() throws {
        let a = try Animatic(scene: try talk(take: false))
        XCTAssertNil(a.sound)
        XCTAssertEqual(a.silence, "its take `take.wav` is not there")
    }
}
