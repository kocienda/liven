import Underling
import XCTest

final class AlignmentTests: XCTestCase {
    private typealias Word = Narration.Word

    private func take(_ words: [Word], duration: Double = 3) -> Narration {
        Narration(source: "take.wav", duration: duration, locale: "en-US", words: words.map {
            var word = $0
            word.heard = true
            return word
        })
    }

    private let script = "Tug draws charts, quickly."

    private func assertTimes(_ word: Word, _ start: Double, _ end: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(word.start, start, accuracy: 1e-9, "\(word.text) starts", file: file, line: line)
        XCTAssertEqual(word.end, end, accuracy: 1e-9, "\(word.text) ends", file: file, line: line)
    }

    func testAnExactMatchTakesTheScriptsTextAndTheTakesTimes() {
        let result = Narration.aligned(script: script, take: take([
            Word("tug", 0.1, 0.4), Word("draws", 0.5, 0.9), Word("charts", 1.0, 1.4), Word("quickly", 1.5, 2.0),
        ]))
        XCTAssertEqual(result.narration.words, [
            Word("Tug", 0.1, 0.4), Word("draws", 0.5, 0.9), Word("charts,", 1.0, 1.4), Word("quickly.", 1.5, 2.0),
        ])
        XCTAssertEqual(result.narration.source, "take.wav")
        XCTAssertEqual(result.narration.duration, 3)
        XCTAssertFalse(result.narration.estimated)
        XCTAssertTrue(result.unheard.isEmpty)
        XCTAssertTrue(result.unscripted.isEmpty)
    }

    func testAWordTheSpeakerDroppedSharesTheGapAndIsReportedButNotMarked() {
        let result = Narration.aligned(script: script, take: take([
            Word("Tug", 0.1, 0.4), Word("draws", 0.5, 0.9), Word("quickly", 1.5, 2.0),
        ]))
        let words = result.narration.words
        XCTAssertEqual(words.map(\.text), ["Tug", "draws", "charts,", "quickly."])
        assertTimes(words[2], 0.9, 1.5)
        XCTAssertFalse(words.contains { $0.heard })
        XCTAssertEqual(result.unheard.map(\.text), ["charts,"])
        XCTAssertTrue(result.unscripted.isEmpty)
    }

    func testTwoDroppedWordsShareTheGapByTheirLengths() {
        let result = Narration.aligned(script: "a bb cccc d", take: take([Word("a", 0, 1), Word("d", 3.4, 4)]))
        let words = result.narration.words
        assertTimes(words[1], 1, 1.8)
        assertTimes(words[2], 1.8, 3.4)
        XCTAssertEqual(result.unheard.map(\.text), ["bb", "cccc"])
    }

    func testAWordTheSpeakerAddedIsKeptMarkedHeardAndReported() {
        let result = Narration.aligned(script: script, take: take([
            Word("Tug", 0.1, 0.4), Word("draws", 0.5, 0.9), Word("really", 0.9, 1.0), Word("charts", 1.0, 1.4),
            Word("quickly", 1.5, 2.0),
        ]))
        let words = result.narration.words
        XCTAssertEqual(words.map(\.text), ["Tug", "draws", "really", "charts,", "quickly."])
        XCTAssertEqual(words.map(\.heard), [false, false, true, false, false])
        assertTimes(words[2], 0.9, 1.0)
        XCTAssertEqual(result.unscripted, [Word("really", 0.9, 1.0, heard: true)])
        XCTAssertTrue(result.unheard.isEmpty)
    }

    func testAMisheardWordTakesTheScriptsTextAndIsNotReported() {
        let result = Narration.aligned(script: script, take: take([
            Word("Tag", 0.1, 0.4), Word("draws", 0.5, 0.9), Word("charts", 1.0, 1.4), Word("quickly", 1.5, 2.0),
        ]))
        XCTAssertEqual(result.narration.words.first, Word("Tug", 0.1, 0.4))
        XCTAssertFalse(result.narration.words.contains { $0.heard })
        XCTAssertTrue(result.unheard.isEmpty)
        XCTAssertTrue(result.unscripted.isEmpty)
    }

    func testAWordDroppedAtTheStartRunsFromZeroAndOneAtTheEndRunsToTheTakesEnd() {
        let result = Narration.aligned(script: script, take: take([Word("draws", 0.5, 0.9), Word("charts", 1.0, 1.4)]))
        let words = result.narration.words
        XCTAssertEqual(words.map(\.text), ["Tug", "draws", "charts,", "quickly."])
        assertTimes(words[0], 0, 0.5)
        assertTimes(words[3], 1.4, 3)
        XCTAssertEqual(result.unheard.map(\.text), ["Tug", "quickly."])
    }

    func testWordsAddedAtTheEndsAreKept() {
        let result = Narration.aligned(script: "draws charts", take: take([
            Word("so", 0, 0.2), Word("draws", 0.5, 0.9), Word("charts", 1.0, 1.4), Word("okay", 1.6, 1.9),
        ]))
        XCTAssertEqual(result.narration.words.map(\.text), ["so", "draws", "charts", "okay"])
        XCTAssertEqual(result.unscripted.map(\.text), ["so", "okay"])
    }

    func testAScriptSplitsAtWhitespaceAndADashStandingAloneJoinsTheWordBefore() {
        XCTAssertEqual(Narration.words(ofScript: "It draws — then\nit  stops."), ["It", "draws—", "then", "it", "stops."])
        XCTAssertEqual(Narration.comparable("“Charts,”"), "charts")
    }

    // MARK: One written word, several heard, and the reverse

    func testAHyphenatedScriptWordHeardAsTwoTakesTheirWholeSpan() {
        let result = Narration.aligned(script: "Tug draws charts on-device, right here.", take: take([
            Word("Tug", 0.1, 0.4), Word("draws", 0.5, 0.9), Word("charts", 1.0, 1.4), Word("on", 1.5, 1.7),
            Word("device", 1.8, 2.3, break: true), Word("right", 2.4, 2.7), Word("here", 2.8, 3.0),
        ]))
        let words = result.narration.words
        XCTAssertEqual(words.map(\.text), ["Tug", "draws", "charts", "on-device,", "right", "here."])
        assertTimes(words[3], 1.5, 2.3)
        XCTAssertTrue(words[3].break, "the last heard word's break is the written word's")
        XCTAssertFalse(words.contains { $0.heard })
        XCTAssertTrue(result.unheard.isEmpty)
        XCTAssertTrue(result.unscripted.isEmpty)
    }

    func testTwoScriptWordsHeardAsOneShareItsSpanByTheirLengths() {
        let result = Narration.aligned(script: "It runs on device, and stops.", take: take([
            Word("It", 0.1, 0.3), Word("runs", 0.4, 0.8), Word("on-device", 1.0, 2.0, break: true), Word("and", 2.1, 2.3),
            Word("stops", 2.4, 2.9),
        ]))
        let words = result.narration.words
        XCTAssertEqual(words.map(\.text), ["It", "runs", "on", "device,", "and", "stops."])
        assertTimes(words[2], 1.0, 1.25)
        assertTimes(words[3], 1.25, 2.0)
        XCTAssertEqual(words.map(\.break), [false, false, false, true, false, false])
        XCTAssertFalse(words.contains { $0.heard })
        XCTAssertTrue(result.unheard.isEmpty)
        XCTAssertTrue(result.unscripted.isEmpty)
    }

    /// A word said between the heard parts of one written word falls inside its span, so it joins it.
    func testADashedScriptWordHeardAsTwoTakesInAWordSaidBetweenThem() {
        let result = Narration.aligned(script: "the transcript—every one", take: take([
            Word("the", 0, 0.2), Word("transcript", 0.3, 0.9), Word("um", 1.0, 1.1), Word("every", 1.2, 1.5),
            Word("one", 1.6, 1.9),
        ]))
        let words = result.narration.words
        XCTAssertEqual(words.map(\.text), ["the", "transcript—every", "one"])
        assertTimes(words[1], 0.3, 1.5)
        XCTAssertTrue(result.unscripted.isEmpty)
        XCTAssertTrue(result.unheard.isEmpty)
    }

    func testTheEstimateGivesEachWordAShareOfAMinuteWithPausesAtPunctuation() {
        let narration = Narration.estimated(script: "Hello, world. Again — once", rate: 120, source: "script.md")
        let words = narration.words
        XCTAssertEqual(words.map(\.text), ["Hello,", "world.", "Again—", "once"])
        assertTimes(words[0], 0, 0.5)
        assertTimes(words[1], 0.75, 1.25)
        assertTimes(words[2], 1.7, 2.2)
        assertTimes(words[3], 2.45, 2.95)
        XCTAssertEqual(narration.duration, 2.95, accuracy: 1e-9)
        XCTAssertTrue(narration.estimated)
        XCTAssertEqual(narration.source, "script.md")
        XCTAssertFalse(words.contains { $0.heard })
    }

    func testTheEstimateDefaultsToOneHundredFiftyWordsAMinute() {
        let words = Narration.estimated(script: "one two \"three.\" four", source: "s").words
        assertTimes(words[0], 0, 0.4)
        assertTimes(words[1], 0.4, 0.8)
        assertTimes(words[2], 0.8, 1.2)
        assertTimes(words[3], 1.65, 2.05)
        XCTAssertEqual(Narration.estimated(script: "one two", rate: 0, source: "s").words[1].start, 0.4, accuracy: 1e-9)
    }
}
