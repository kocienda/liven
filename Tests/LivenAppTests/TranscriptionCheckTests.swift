import Foundation
import LivenAppCore
import LivenKit
import Underling
import XCTest

/// Check Transcription…: when it is offered, the prepared prompt it sends, and a confirmed one-for-one fix made as an
/// edit of the script keeping the take's times.
final class TranscriptionCheckTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-transcription-check-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        for name in ["shots.liven", "shots.txt", "shots.words.json"] {
            try FileManager.default.copyItem(at: examples.appendingPathComponent(name), to: scratch.appendingPathComponent(name))
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    var scene: URL { scratch.appendingPathComponent("shots.liven") }
    var script: URL { scratch.appendingPathComponent("shots.txt") }
    var words: URL { scratch.appendingPathComponent("shots.words.json") }

    /// The words as heard from a take: the example's, with the file's estimate taken off.
    private func heard() throws -> Narration {
        var present = try XCTUnwrap(Transcribing.present(at: words))
        present.estimated = false
        try present.write(to: words)
        return present
    }

    /// Offered only where the words were heard from a take: not for words estimated from a script, not where there
    /// is no words file, and not for a heard file with no words in it.
    func testOfferedOnlyWhereTheWordsWereHeardFromATake() throws {
        XCTAssertFalse(TranscriptionCheck.offered(scene: scene), "the example's words are estimated from its script")
        var present = try heard()
        XCTAssertTrue(TranscriptionCheck.offered(scene: scene))
        present.words = []
        try present.write(to: words)
        XCTAssertFalse(TranscriptionCheck.offered(scene: scene), "a heard file with no words has nothing to check")
        try FileManager.default.removeItem(at: words)
        XCTAssertFalse(TranscriptionCheck.offered(scene: scene), "no words file, nothing heard")
    }

    /// The prompt names the script, asks for the list with the words around each doubt and why, changes nothing
    /// before the list is confirmed and stops, says how a confirmed fix is made, and ends with the script and the
    /// chain to the next rung.
    func testThePromptAsksForAListFirstAndSaysHowAFixIsMade() {
        let told = TranscriptionCheck.prompt(script: "  We spent a hundred ours on it.\n", named: "talk.script.md")
        XCTAssertTrue(told.hasPrefix("Check the transcription of a script."))
        XCTAssertTrue(told.contains("The script is `talk.script.md`, beside the movie. Its words were heard from the movie's take by a speech recognizer"))
        XCTAssertTrue(told.contains("the words as written with a few words around them, what you think was said, and why"))
        XCTAssertTrue(told.contains("leave the speaker's own wording, grammar and false starts alone"))
        XCTAssertTrue(told.contains("Change nothing yet: answer with the list and stop."))
        XCTAssertTrue(told.contains("When I confirm the list, or confirm it with changes, make each fix as an edit of `talk.script.md` and of nothing else, one at a time"))
        XCTAssertTrue(told.contains("Put one word for one wherever the fix allows it, since a fix that keeps the count keeps the take's times for its words"))
        XCTAssertTrue(told.contains("Never change the movie's own file or the words file"))
        XCTAssertTrue(told.hasSuffix("The script:\n\nWe spent a hundred ours on it.\n\n" + Rungs.chain), "the script comes last, then the chain")
    }

    /// A confirmed fix of one word for one, made as an edit of the script over heard words, is a correction: the
    /// fixed word takes the time of the word it replaces and is not marked for recording again.
    func testAOneForOneFixKeepsTheTakesTimes() throws {
        let present = try heard()
        let before = try String(contentsOf: script, encoding: .utf8)
        let index = try XCTUnwrap(present.words.firstIndex { $0.text == "script." })
        let after = before.replacingOccurrences(of: "script.", with: "scripts.")
        XCTAssertNotEqual(before, after)
        let change = try ScriptEditing.change(scene: scene, scriptFile: script, before: before, after: after, present: present, rate: nil)
        let written = try XCTUnwrap(change.words?.after)
        let fixed = try Narration.decode(Data(written.utf8))
        XCTAssertEqual(fixed.words.count, present.words.count)
        XCTAssertEqual(fixed.words[index].text, "scripts.")
        XCTAssertEqual(fixed.words[index].start, present.words[index].start)
        XCTAssertEqual(fixed.words[index].end, present.words[index].end)
        XCTAssertFalse(fixed.words[index].estimated)
        XCTAssertFalse(fixed.estimated)
    }
}
