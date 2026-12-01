import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The caret, the narration's word and the playhead as one place: the script's words paired with the words file's,
/// one for one for an estimate and through the alignment's runs for a take.
final class ScriptPlaceTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples")

    func script() throws -> String {
        try String(contentsOf: examples.appendingPathComponent("breakdown.txt"), encoding: .utf8)
    }

    /// Words timed one a second, as a take would give them.
    func narration(_ texts: [String]) -> Narration {
        Narration(source: "take.m4a", duration: Double(texts.count),
                  locale: "en-US", words: texts.enumerated().map { Narration.Word($1, Double($0), Double($0) + 0.8, heard: true) })
    }

    func testIdentityForAnEstimate() throws {
        let text = try script()
        let places = Narration.scriptPlaces(script: text)
        let estimate = Narration.estimated(script: text, source: "breakdown.txt")
        XCTAssertEqual(estimate.words.count, places.words.count)
        let place = ScriptPlace(places: places, words: estimate, breakdown: nil)
        for i in places.words.indices {
            XCTAssertEqual(place.narrationWord(ofScriptWord: i), i)
            XCTAssertEqual(place.scriptWord(ofNarrationWord: i), i)
        }
    }

    func testAlignedWithAHeardWord() {
        let text = "The quick brown fox jumps over the lazy dog today."
        let places = Narration.scriptPlaces(script: text)
        // "um" heard after "brown", which the script does not say.
        var heard = places.words.map(\.text)
        heard.insert("um", at: 3)
        let place = ScriptPlace(places: places, words: narration(heard), breakdown: nil)
        for i in 0..<3 { XCTAssertEqual(place.narrationWord(ofScriptWord: i), i) }
        for i in 3..<places.words.count { XCTAssertEqual(place.narrationWord(ofScriptWord: i), i + 1) }
        XCTAssertNil(place.scriptWord(ofNarrationWord: 3))
        XCTAssertEqual(place.scriptWord(ofNarrationWord: 4), 3)
    }

    func testAlignedWithAWordNotHeard() {
        let text = "The quick brown fox jumps over the lazy dog today."
        let places = Narration.scriptPlaces(script: text)
        // "fox" not heard.
        var heard = places.words.map(\.text)
        heard.remove(at: 3)
        let place = ScriptPlace(places: places, words: narration(heard), breakdown: nil)
        for i in 0..<3 { XCTAssertEqual(place.narrationWord(ofScriptWord: i), i) }
        for i in 4..<places.words.count { XCTAssertEqual(place.narrationWord(ofScriptWord: i), i - 1) }
        // The word not heard stands for the next heard word, "jumps".
        XCTAssertEqual(place.narrationWord(ofScriptWord: 3), 3)
        XCTAssertEqual(place.scriptWord(ofNarrationWord: 3), 4)
    }

    func testCaretInUnspokenTextStandsForTheNextWord() {
        let text = "# A heading\n\n<!-- a note -->\nFirst words here.\n"
        let place = ScriptPlace(places: Narration.scriptPlaces(script: text), words: nil, breakdown: nil)
        XCTAssertEqual(place.places.words.first?.text, "First")
        XCTAssertEqual(place.scriptWord(atCaret: 4), 0)
        XCTAssertEqual(place.scriptWord(atCaret: (text as NSString).range(of: "note").location), 0)
        // In a word, and just after it, the caret stands for that word.
        let words = (text as NSString).range(of: "words")
        XCTAssertEqual(place.scriptWord(atCaret: words.location + 2), 1)
        XCTAssertEqual(place.scriptWord(atCaret: NSMaxRange(words)), 1)
        // Past the last word, the last.
        XCTAssertEqual(place.scriptWord(atCaret: (text as NSString).length), 2)
    }

    func testPlayheadInAGapNamesTheShot() throws {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven"))
        let breakdown = try XCTUnwrap(drawing.breakdown)
        let title = try XCTUnwrap(breakdown.shots.first)
        XCTAssertNotNil(title.given)
        let text = try script()
        let words = try XCTUnwrap(Transcribing.present(at: examples.appendingPathComponent("breakdown.words.json")))
        let place = ScriptPlace(places: Narration.scriptPlaces(script: text), words: words, breakdown: breakdown)
        let map = TakeMap(breakdown)
        let inside = (title.start + title.end) / 2
        XCTAssertNil(place.narrationWord(atVideo: inside, map: map))
        XCTAssertEqual(place.gapShot(atVideo: inside, map: map), title.name)
        // Past the title, the first word is spoken at its time moved by the title's length.
        let first = map.video(take: words.words[0].start)
        XCTAssertEqual(place.narrationWord(atVideo: first, map: map), 0)
        XCTAssertNil(place.gapShot(atVideo: first, map: map))
        // A cued shot is shown at its first word's place in the script.
        let cued = try XCTUnwrap(breakdown.shots.first { $0.cued })
        let range = try XCTUnwrap(place.range(ofShot: cued.name))
        XCTAssertEqual(place.scriptWord(atCaret: range.location), cued.words?.first)
    }

    /// A selection from the last word of one shot to the first of the next proposes those two shots; a collapsed one
    /// proposes none.
    func testShotsUnderASelection() throws {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven"))
        let breakdown = try XCTUnwrap(drawing.breakdown)
        let words = try XCTUnwrap(Transcribing.present(at: examples.appendingPathComponent("breakdown.words.json")))
        let place = ScriptPlace(places: Narration.scriptPlaces(script: try script()), words: words, breakdown: breakdown)
        let hello = try XCTUnwrap(breakdown.shots.first { $0.name == "hello" }?.words)
        let numbers = try XCTUnwrap(breakdown.shots.first { $0.name == "numbers" }?.words)
        let from = try XCTUnwrap(place.scriptWord(ofNarrationWord: hello.upperBound - 1).flatMap(place.range(ofScriptWord:)))
        let to = try XCTUnwrap(place.scriptWord(ofNarrationWord: numbers.lowerBound).flatMap(place.range(ofScriptWord:)))
        let selection = NSRange(location: from.location + 1, length: to.location + 1 - (from.location + 1))
        XCTAssertEqual(place.shots(under: selection), ["hello", "numbers"])
        XCTAssertEqual(place.shots(under: NSRange(location: to.location, length: 0)), [])
        XCTAssertEqual(place.shots(under: to), ["numbers"])
    }
}
