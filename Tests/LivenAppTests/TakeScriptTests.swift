import Foundation
@testable import LivenAppCore
import Underling
import XCTest

/// A script made from a take: its words as prose in paragraphs, one for one with the words heard.
final class TakeScriptTests: XCTestCase {
    private static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("UnderlingTests/Fixtures")

    /// Words spoken one after another, a tenth of a second apart, each `pause` a longer gap after its word.
    private func spoken(_ text: String, pauses: [Int: Double] = [:]) -> [Narration.Word] {
        var at = 0.0
        return text.split(separator: " ").enumerated().map { i, word in
            defer { at += 0.4 + (pauses[i] ?? 0.1) }
            return Narration.Word(String(word), at, at + 0.4, heard: true)
        }
    }

    func testSentencesAreJoinedAndAParagraphEndsAtAPauseAfterASentence() {
        let words = spoken("We met. It rained all day. Then the sun came out.", pauses: [1: 0.3, 5: 1.0])
        XCTAssertEqual(TakeScript.text(words), "We met. It rained all day.\n\nThen the sun came out.\n")
    }

    func testAPauseMidSentenceEndsNoParagraphButALongOneDoes() {
        XCTAssertEqual(TakeScript.text(spoken("and so we went on home.", pauses: [1: 1.5])), "and so we went on home.\n")
        XCTAssertEqual(TakeScript.text(spoken("and so we went on home.", pauses: [1: 2.5])), "and so\n\nwe went on home.\n")
    }

    func testAParagraphHoldsAtMostFiveSentences() {
        let words = spoken("One. Two. Three. Four. Five. Six. Seven.")
        XCTAssertEqual(TakeScript.text(words), "One. Two. Three. Four. Five.\n\nSix. Seven.\n")
    }

    /// A word that would read as markdown at a line's start never starts a paragraph, so it stays a spoken word.
    func testNoParagraphStartsOnAWordMarkdownWouldTakeAway() {
        let words = spoken("It ended. #1 was first. It ended. 2. was next.", pauses: [1: 1.0, 6: 1.0])
        let text = TakeScript.text(words)
        XCTAssertEqual(text, "It ended. #1 was first. It ended. 2. was next.\n")
        XCTAssertEqual(Narration.spoken(script: text).words, words.map(\.text))
    }

    func testNoWordsMakeAnEmptyScript() {
        XCTAssertEqual(TakeScript.text([]), "")
    }

    /// Every words file Liven is tested on makes a script whose spoken words are its own, in order, so the words file
    /// does not change when the script is written, but for a word with no letter or digit, which the script reader
    /// always joins to the word before; and that script is the made one until it is edited.
    func testTheScriptsWordsAreTheTakesOneForOne() throws {
        for name in ["example.words.json", "short-atoms.words.json"] {
            let words = try Narration.load(Self.fixtures.appendingPathComponent(name)).words
            let text = TakeScript.text(words)
            var joined: [String] = []
            for word in words.map(\.text) {
                if Narration.comparable(word).isEmpty, !joined.isEmpty { joined[joined.count - 1] += word } else { joined.append(word) }
            }
            XCTAssertEqual(Narration.spoken(script: text).words, joined, name)
            XCTAssertTrue(TakeScript.isMade(text, from: words), name)
            XCTAssertFalse(TakeScript.isMade(text + "More.\n", from: words), name)
            var rewritten = words
            rewritten[0].estimated = true
            XCTAssertFalse(TakeScript.isMade(text, from: rewritten), name)
        }
    }
}
