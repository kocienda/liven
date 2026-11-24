import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// Words made again over the words already there keep what a person did to them: with a take alone, the corrections
/// and card breaks; with a script, the card breaks. Each take here is a recognizer's answer given outright.
final class TranscribingTests: XCTestCase {
    private typealias Word = Narration.Word
    private static let take = Transcribing.Take(file: URL(fileURLWithPath: "/nowhere/take.wav"), name: "audio/take.wav")

    private static func hearing(_ words: [Word]) -> Transcribing.Hear {
        { url, _ in
            Narration(source: url.path, duration: 3, locale: "en-US", words: words.map { var w = $0; w.heard = true; return w })
        }
    }

    private static func present(_ words: [Word]) -> Narration {
        Narration(source: "audio/take.wav", duration: 3, locale: "en-US", words: words)
    }

    /// "Every" was confirmed, "starts" carries a card break, "today" was corrected but is no longer said, and the new
    /// take opens with a word the old one did not have.
    func testATakeAloneKeepsCorrectionsAndBreaksDropsWhatIsNoLongerSaidAndKeepsWhatIsNew() async throws {
        let present = Self.present([
            Word("Every", 0.1, 0.4), Word("scene", 0.5, 0.9, heard: true), Word("starts", 1.0, 1.4, break: true, heard: true),
            Word("here", 1.5, 1.9, heard: true), Word("today.", 2.0, 2.4),
        ])
        let made = try await Transcribing.make(take: Self.take, script: nil, rate: nil, present: present, hear: Self.hearing([
            Word("so", 0.0, 0.2), Word("every", 0.3, 0.6), Word("seen", 0.7, 1.0), Word("starts", 1.1, 1.5), Word("here", 1.6, 2.0),
        ]))
        let words = made.narration.words
        XCTAssertEqual(words.map(\.text), ["so", "Every", "seen", "starts", "here"],
                       "the confirmed word keeps its text; a word still heard takes the take's")
        XCTAssertEqual(words.map(\.heard), [true, false, true, true, true])
        XCTAssertEqual(words.map(\.break), [false, false, false, true, false])
        XCTAssertEqual(words.map(\.start), [0.0, 0.3, 0.7, 1.1, 1.6], "every word is at the new take's time")
        XCTAssertEqual(made.narration.source, "audio/take.wav")
        XCTAssertEqual(made.report, [
            "5 words heard in audio/take.wav, paired with the words already there: 1 confirmed or corrected kept, 1 no longer said, 1 said for the first time",
            "  no longer said in the take, dropped: \"today.\", was at 2.00 s",
        ])
    }

    /// A correction typed as one hyphenated word stands over the two words the take hears for it.
    func testACorrectedHyphenatedWordStandsOverTheTwoWordsHeardForIt() async throws {
        let present = Self.present([Word("It", 0.1, 0.3), Word("runs", 0.4, 0.8, heard: true), Word("on-device.", 0.9, 1.6, break: true)])
        let made = try await Transcribing.make(take: Self.take, script: nil, rate: nil, present: present, hear: Self.hearing([
            Word("it", 0.2, 0.4), Word("runs", 0.5, 0.9), Word("on", 1.0, 1.2), Word("device", 1.3, 1.8),
        ]))
        let words = made.narration.words
        XCTAssertEqual(words.map(\.text), ["It", "runs", "on-device."])
        XCTAssertEqual(words.map(\.heard), [false, true, false])
        XCTAssertEqual(words[2].start, 1.0, accuracy: 1e-9)
        XCTAssertEqual(words[2].end, 1.8, accuracy: 1e-9)
        XCTAssertTrue(words[2].break)
        XCTAssertEqual(made.report, ["3 words heard in audio/take.wav, paired with the words already there: 2 confirmed or corrected kept, 0 no longer said, 0 said for the first time"])
    }

    /// With no words already there, a take alone is what was heard, as before.
    func testATakeAloneWithNoWordsThereIsWhatWasHeard() async throws {
        let made = try await Transcribing.make(take: Self.take, script: nil, rate: nil, present: nil,
                                               hear: Self.hearing([Word("every", 0.1, 0.4), Word("scene", 0.5, 0.9)]))
        XCTAssertEqual(made.narration.words, [Word("every", 0.1, 0.4, heard: true), Word("scene", 0.5, 0.9, heard: true)])
        XCTAssertEqual(made.report, ["2 words heard in audio/take.wav"])
    }

    /// With a script, its text wins over a correction, and a paired word keeps its break from the words there.
    func testAScriptsWordsKeepTheBreaksOfTheWordsAlreadyThere() async throws {
        let present = Self.present([
            Word("Every", 0.1, 0.4), Word("scene", 0.5, 0.9, break: true), Word("start", 1.0, 1.4), Word("here.", 1.5, 1.9, break: true),
        ])
        let script = Transcribing.Script(text: "Every scene starts here, today.", name: "s.script.md")
        let heard = try await Transcribing.make(take: Self.take, script: script, rate: nil, present: present, hear: Self.hearing([
            Word("every", 0.1, 0.4), Word("scene", 0.5, 0.9), Word("starts", 1.0, 1.4), Word("here", 1.5, 1.9), Word("today", 2.0, 2.4),
        ]))
        XCTAssertEqual(heard.narration.words.map(\.text), ["Every", "scene", "starts", "here,", "today."])
        XCTAssertEqual(heard.narration.words.map(\.break), [false, true, false, true, false])
        XCTAssertFalse(heard.narration.words.contains { $0.heard })

        let estimated = try await Transcribing.make(take: nil, script: script, rate: nil, present: present, hear: Self.hearing([]))
        XCTAssertEqual(estimated.narration.words.map(\.break), [false, true, false, true, false])
        XCTAssertTrue(estimated.narration.estimated)
    }
}
