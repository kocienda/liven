import Foundation
@testable import LivenAppCore
import Underling
import XCTest

/// Where a dragged head lands in the Script: on word starts, sentence and paragraph starts pulling harder, and every
/// word start reachable.
final class ScriptSnapTests: XCTestCase {
    private let text = "One two. Three four?\n\"Five\" six\n\nSeven *eight.* Nine"

    private var words: [NSRange] { Narration.scriptPlaces(script: text).words.map(\.range) }

    func testEachStartIsAWordsASentencesOrAParagraphs() {
        let pulls = ScriptSnap.pulls(text: text, words: words)
        XCTAssertEqual(pulls, [.paragraph, .word, .sentence, .word, .sentence, .word, .paragraph, .word, .sentence])
    }

    func testTheNearestStartWinsWherePullsAreEqual() {
        XCTAssertEqual(ScriptSnap.snap([(0, .word, 20), (1, .word, 9), (2, .word, 30)]), 1)
    }

    func testASentenceStartPullsFromFartherThanAWordStart() {
        // The sentence start 18 points off beats a word start 6 points off; past its pull the word wins.
        XCTAssertEqual(ScriptSnap.snap([(1, .word, 6), (2, .sentence, 18)]), 2)
        XCTAssertEqual(ScriptSnap.snap([(1, .word, 6), (2, .sentence, 22)]), 1)
    }

    func testAParagraphStartPullsHarderThanASentenceStart() {
        XCTAssertEqual(ScriptSnap.snap([(2, .sentence, 10), (6, .paragraph, 20)]), 6)
    }

    func testEveryWordStartIsReachableBesideAStrongerOne() {
        // On a word's start, the word, however near a paragraph start stands.
        XCTAssertEqual(ScriptSnap.snap([(5, .word, 0), (6, .paragraph, 8)]), 5)
        XCTAssertEqual(ScriptSnap.snap([(5, .word, ScriptSnap.reach), (6, .paragraph, 5)]), 5)
    }

    func testNoCandidatesLandNowhere() {
        XCTAssertNil(ScriptSnap.snap([]))
    }
}
