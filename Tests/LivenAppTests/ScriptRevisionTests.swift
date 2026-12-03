import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// A script rewritten after its take: the words the take heard keep their times, and each rewritten stretch is timed
/// between its heard neighbors and marked as wanting the take again, in the words file, on its shot's row and in the
/// Script.
final class ScriptRevisionTests: XCTestCase {
    static let before = "one two three four five six seven eight nine ten"

    /// Ten words, each spoken for 0.4 s a second apart, every other one still `heard`, a card break after the fifth.
    static func heard() -> Narration {
        let words = before.split(separator: " ").enumerated().map { i, w in
            Narration.Word(String(w), Double(i), Double(i) + 0.4, break: i == 4, heard: i % 2 == 0)
        }
        return Narration(source: "take.wav", duration: 10.5, locale: "en-US", words: words)
    }

    func testARewrittenStretchIsTimedBetweenItsHeardNeighbors() {
        let present = Self.heard()
        let after = "one two three a much longer six seven eight nine ten"
        let revised = Narration.revised(present: present, before: Self.before, after: after)
        XCTAssertFalse(revised.estimated)
        XCTAssertEqual(revised.words.count, 11)
        // Words 1–3 and 6–10 keep their times and marks.
        XCTAssertEqual(Array(revised.words[0..<3]), Array(present.words[0..<3]))
        XCTAssertEqual(Array(revised.words[6...]), Array(present.words[5...]))
        // The three new words lie between word 3's end and word 6's start, in proportion to their lengths.
        let new = Array(revised.words[3..<6])
        XCTAssertEqual(new.map(\.text), ["a", "much", "longer"])
        XCTAssertEqual(revised.words[6].text, "six")
        XCTAssertTrue(new.allSatisfy(\.estimated))
        XCTAssertFalse(new.contains(where: \.heard))
        XCTAssertEqual(new[0].start, 2.4, accuracy: 1e-9)
        XCTAssertEqual(new[2].end, 5.0, accuracy: 1e-9)
        XCTAssertEqual(new[1].end - new[1].start, 4 * (new[0].end - new[0].start), accuracy: 1e-9)
        // The break on the last word dropped goes to the last word put in.
        XCTAssertTrue(new[2].break)
        XCTAssertFalse(revised.words.contains { !$0.estimated && $0.break })
    }

    func testTwoStretchesAtOnceAreTwoAndADeletionLeavesNoMark() {
        let present = Self.heard()
        let after = "one TWO! three five six seven eight nine and ten"
        let revised = Narration.revised(present: present, before: Self.before, after: after)
        // "TWO!" compares as "two", so it is no change; "four" is gone; "and" is put in before "ten".
        XCTAssertEqual(revised.words.map(\.text), ["one", "two", "three", "five", "six", "seven", "eight", "nine", "and", "ten"])
        XCTAssertEqual(revised.words.filter(\.estimated).map(\.text), ["and"])
        let and = revised.words[8]
        XCTAssertEqual(and.start, 8.4, accuracy: 1e-9)
        XCTAssertEqual(and.end, 9.0, accuracy: 1e-9)
        XCTAssertEqual(revised.words[3], present.words[4])
    }

    func testAStretchAtTheEndRunsToTheTakesEndAndNoChangeIsNoChange() {
        let present = Self.heard()
        let revised = Narration.revised(present: present, before: Self.before, after: Self.before + " eleven")
        XCTAssertEqual(revised.words.last?.text, "eleven")
        XCTAssertEqual(revised.words.last?.start ?? 0, 9.4, accuracy: 1e-9)
        XCTAssertEqual(revised.words.last?.end ?? 0, 10.5, accuracy: 1e-9)
        XCTAssertEqual(Narration.revised(present: present, before: Self.before, after: "# A heading\n" + Self.before), present)
    }

    /// A mistranscription fixed one word for one is a correction: no run of the Script wants the take again.
    func testACorrectedWordWantsNoTake() {
        let after = "one two three four bowing six seven eight nine ten"
        let revised = Narration.revised(present: Self.heard(), before: Self.before, after: after)
        XCTAssertEqual(revised.words[4].text, "bowing")
        XCTAssertEqual(revised.words[4].start, 4, accuracy: 1e-9)
        XCTAssertEqual(ScriptPlace(places: Narration.scriptPlaces(script: after), words: revised, shots: nil).wanting(), [])
    }

    /// A take heard again says the rewritten words, so they are no longer marked.
    func testATakeHeardAgainClearsTheMark() {
        let revised = Narration.revised(present: Self.heard(), before: Self.before,
                                        after: "one two three a much longer stretch six seven eight nine ten")
        var confirmed = revised
        for i in confirmed.words.indices { confirmed.words[i].heard = false }
        var take = confirmed
        for i in take.words.indices { take.words[i].estimated = false }
        let made = Transcribing.keepingCorrections(of: confirmed, in: take, take: "take.wav")
        XCTAssertFalse(made.narration.words.contains(where: \.estimated))
        XCTAssertEqual(made.narration.words.map(\.text), revised.words.map(\.text))
    }

    /// A shot whose words take in a marked run wants its take; the Script marks the run's place in the text.
    func testAShotAndTheScriptShowWhereTheTakeIsWanted() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples")
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("shots.liven"))
        let shots = try XCTUnwrap(drawing.shots)
        let numbers = try XCTUnwrap(shots.shots.first { $0.name == "numbers" }?.words)
        let rows = ShotRows.rows(of: shots, wanting: [numbers.lowerBound..<(numbers.lowerBound + 1)])
        XCTAssertEqual(rows.filter(\.wantsTake).map(\.name), ["numbers"])
        XCTAssertFalse(ShotRows.rows(of: shots).contains(where: \.wantsTake))

        let script = "Say one two. Then three four five."
        var words = Narration.estimated(script: script, rate: 150, source: "s")
        words.estimated = false
        words.words[3].estimated = true
        words.words[4].estimated = true
        let place = ScriptPlace(places: Narration.scriptPlaces(script: script), words: words, shots: nil)
        XCTAssertEqual(place.wanting(), [(script as NSString).range(of: "Then three")])
        // Words estimated whole, from a rate, want no take.
        words.estimated = true
        XCTAssertEqual(ScriptPlace(places: Narration.scriptPlaces(script: script), words: words, shots: nil).wanting(), [])
    }
}
