import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

final class ReferenceWordsTests: XCTestCase {
    private var folder: URL!

    private static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// A short recording with speech, the one the recognizer is tested on.
    private static let take = package.appendingPathComponent("Tests/UnderlingTests/Fixtures/example.wav")

    /// What the sound is heard as, here: an answer given outright, so these tests need no speech model.
    private static let heard: Transcribing.Hear = { url, _ in
        Narration(source: url.path, duration: 2, locale: "en-US",
                  words: [.init("every", 0.1, 0.4), .init("scene", 0.5, 0.9), .init("starts", 1.0, 1.4), .init("here", 1.5, 1.9)])
    }

    /// A recognizer that must not be reached.
    private static let unreached: Transcribing.Hear = { _, _ in
        XCTFail("the recognizer was asked to hear a reference with no sound")
        return Narration(source: "", duration: 0, locale: "en-US", words: [])
    }

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("reference-words-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testTheSpeechIsHeardAsWordsWithTheirTimesAndARate() async throws {
        let heard = try await ReferenceReading.words(of: Self.take, hear: Self.heard)
        XCTAssertEqual(heard.words.map(\.text), ["every", "scene", "starts", "here"])
        XCTAssertEqual(heard.words.map(\.start), [0.1, 0.5, 1.0, 1.5])
        // Each word's time runs to the next word's start, the last to its own end: 1.8 s for four words.
        XCTAssertEqual(try XCTUnwrap(heard.rate), 60 * 4 / 1.8, accuracy: 0.001)
        XCTAssertEqual(heard.line, "4 words heard in example.wav, spoken at about 133 words a minute")
    }

    /// The reference is heard and nothing is written: a scene beside it, its `[narration]` naming a take and a
    /// script, its words file and the take itself are byte for byte as they were, and nothing is added to its folder.
    func testHearingAReferenceTouchesNoScene() async throws {
        let scene = folder.appendingPathComponent("s.liven")
        try """
        size = [200, 100]
        end = 2

        [narration]
        audio = "example.wav"
        script = "script.txt"
        rate = 140

        """.write(to: scene, atomically: true, encoding: .utf8)
        try "Every scene starts here.".write(to: folder.appendingPathComponent("script.txt"), atomically: true, encoding: .utf8)
        let wordsFile = FolderExport.wordsFile(for: scene)
        try Narration.estimated(script: "Every scene starts here.", rate: 140, source: "script.txt").write(to: wordsFile)
        let reference = folder.appendingPathComponent("example.wav")
        try FileManager.default.copyItem(at: Self.take, to: reference)

        let fm = FileManager.default
        let before = try fm.contentsOfDirectory(atPath: folder.path).sorted()
        let bytes = try before.map { try Data(contentsOf: folder.appendingPathComponent($0)) }

        let heard = try await ReferenceReading.words(of: reference, hear: Self.heard)
        XCTAssertEqual(heard.words.count, 4)

        XCTAssertEqual(try fm.contentsOfDirectory(atPath: folder.path).sorted(), before)
        for (name, data) in zip(before, bytes) {
            XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(name)), data, "\(name) changed")
        }
    }

    func testASilentMovieHasNoWordsAndSaysSo() async throws {
        let scene = folder.appendingPathComponent("quiet.liven")
        try "size = [64, 64]\nfps = 10\nend = 1\n".write(to: scene, atomically: true, encoding: .utf8)
        let movie = folder.appendingPathComponent("quiet.mp4")
        try writeMovie(try loadDrawing(scene: scene, lenient: false), to: movie, format: .h264)

        let heard = try await ReferenceReading.words(of: movie, hear: Self.unreached)
        XCTAssertEqual(heard.words, [])
        XCTAssertNil(heard.rate)
        XCTAssertEqual(heard.line, "quiet.mp4 has no sound, so it has no spoken words")
    }

    func testAnImageHasNoWordsAndSaysSo() async throws {
        let image = folder.appendingPathComponent("board.png")
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: image)
        let heard = try await ReferenceReading.words(of: image, hear: Self.unreached)
        XCTAssertEqual(heard.words, [])
        XCTAssertNil(heard.rate)
        XCTAssertEqual(heard.line, "board.png is a picture, so it has no spoken words")
    }

    func testSoundWithNoWordsHeardSaysSo() async throws {
        let heard = try await ReferenceReading.words(of: Self.take, hear: { url, _ in
            Narration(source: url.path, duration: 2, locale: "en-US", words: [])
        })
        XCTAssertEqual(heard.words, [])
        XCTAssertNil(heard.rate)
        XCTAssertEqual(heard.line, "no words were heard in example.wav")
    }

    func testSoundThatCannotBeHeardIsRefusedAsATakeIs() async throws {
        struct Deaf: Error, CustomStringConvertible { var description: String { "no speech model" } }
        do {
            _ = try await ReferenceReading.words(of: Self.take, hear: { _, _ in throw Deaf() })
            XCTFail("a reference that could not be heard was read as heard")
        } catch {
            XCTAssertEqual("\(error)", "example.wav could not be heard: no speech model")
        }
    }

    func testASilenceBetweenPhrasesDoesNotSlowTheRate() {
        let steady: [Narration.Word] = [.init("one", 0, 0.4), .init("two", 0.4, 0.8), .init("three", 0.8, 1.2), .init("four", 1.2, 1.6)]
        var paused = steady
        for k in 2..<4 {
            paused[k].start += 3
            paused[k].end += 3
        }
        XCTAssertEqual(ReferenceReading.speakingRate(steady), 150, accuracy: 0.001)
        XCTAssertEqual(ReferenceReading.speakingRate(paused), 150, accuracy: 0.001)
    }
}
