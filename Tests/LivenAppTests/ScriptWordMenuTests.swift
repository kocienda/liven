import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The Script's word menu: Mark as Rewritten and The Take Says This overrule how a change after the take was read,
/// each keeping the words' times, and Play This Stretch holds Play inside the words' frames.
final class ScriptWordMenuTests: XCTestCase {
    static let script = "one two three four five six seven eight nine ten"

    /// Ten words heard a second apart, each 0.4 s long, the fourth and fifth marked rewritten.
    static func heard() -> Narration {
        var words = script.split(separator: " ").enumerated().map { i, w in Narration.Word(String(w), Double(i), Double(i) + 0.4) }
        words[3].estimated = true
        words[4].estimated = true
        return Narration(source: "take.wav", duration: 10.5, locale: "en-US", words: words)
    }

    static func place(_ words: Narration?) -> ScriptPlace {
        ScriptPlace(places: Narration.scriptPlaces(script: script), words: words, shots: nil)
    }

    /// The character inside the word `word` of the script.
    static func at(_ word: String) -> Int { (script as NSString).range(of: word).location + 1 }

    func testAClickOnAWordTheTakeSaysOffersMarkAsRewritten() throws {
        let offer = try XCTUnwrap(ScriptWordMenu.offer(at: Self.at("two"), selection: NSRange(location: 0, length: 0),
                                                       place: Self.place(Self.heard())))
        XCTAssertEqual(offer.words, 1...1)
        XCTAssertEqual(offer.markRewritten, .rewritten(1...1))
        XCTAssertNil(offer.takeSaysThis)
        XCTAssertEqual(offer.start, 1)
        XCTAssertEqual(offer.end, 1.4)
    }

    func testAClickOnARewrittenWordTakesInItsWholeRun() throws {
        let offer = try XCTUnwrap(ScriptWordMenu.offer(at: Self.at("five"), selection: NSRange(location: 0, length: 0),
                                                       place: Self.place(Self.heard())))
        XCTAssertEqual(offer.words, 3...4)
        XCTAssertEqual(offer.takeSaysThis, .taken(3...4))
        XCTAssertNil(offer.markRewritten)
        XCTAssertEqual(offer.start, 3)
        XCTAssertEqual(offer.end, 4.4)
    }

    /// A click inside the selection acts on the words it touches, and a mixed selection offers both items.
    func testAClickInsideTheSelectionTakesItsWords() throws {
        let selection = (Self.script as NSString).range(of: "three four")
        let offer = try XCTUnwrap(ScriptWordMenu.offer(at: Self.at("four"), selection: selection, place: Self.place(Self.heard())))
        XCTAssertEqual(offer.words, 2...3)
        XCTAssertEqual(offer.markRewritten, .rewritten(2...3))
        XCTAssertEqual(offer.takeSaysThis, .taken(2...3))
        // A click outside it takes the word under the click instead.
        let outside = try XCTUnwrap(ScriptWordMenu.offer(at: Self.at("nine"), selection: selection, place: Self.place(Self.heard())))
        XCTAssertEqual(outside.words, 8...8)
    }

    /// Words estimated whole from a rate, and no words at all, were not heard from a take: nothing is offered.
    func testNothingIsOfferedWhereTheWordsWereNotHeard() {
        var estimate = Self.heard()
        estimate.estimated = true
        XCTAssertNil(ScriptWordMenu.offer(at: Self.at("two"), selection: NSRange(), place: Self.place(estimate)))
        XCTAssertNil(ScriptWordMenu.offer(at: Self.at("two"), selection: NSRange(), place: Self.place(nil)))
    }

    /// Each edit flips the mark and keeps every time; one that would change nothing makes no edit.
    func testTheMarksKeepTheTimes() throws {
        let present = Self.heard()
        let marked = try XCTUnwrap(present.applying(.rewritten(0...1)))
        XCTAssertEqual(marked.words.filter(\.estimated).map(\.text), ["one", "two", "four", "five"])
        XCTAssertEqual(marked.words.map(\.start), present.words.map(\.start))
        let taken = try XCTUnwrap(present.applying(.taken(3...4)))
        XCTAssertFalse(taken.words.contains(where: \.estimated))
        XCTAssertEqual(taken.words.map(\.end), present.words.map(\.end))
        XCTAssertNil(present.applying(.taken(0...1)))
        XCTAssertNil(present.applying(.rewritten(3...4)))
        XCTAssertNil(present.applying(.rewritten(9...10)))
        XCTAssertEqual(NarrationEdit.rewritten(0...0).name, ScriptWordMenu.markRewrittenTitle)
        XCTAssertEqual(NarrationEdit.taken(0...0).name, ScriptWordMenu.takeSaysThisTitle)
    }

    /// The stretch's frames are its words' times on the video, carried past a shot's added time.
    func testPlayThisStretchHoldsTheWordsFrames() throws {
        let offer = try XCTUnwrap(ScriptWordMenu.offer(at: Self.at("five"), selection: NSRange(), place: Self.place(Self.heard())))
        let timeline = Timeline(fps: 10, frames: 200)
        XCTAssertEqual(ScriptWordMenu.frames(of: offer, map: TakeMap(nil), timeline: timeline), 30...43)
    }
}
