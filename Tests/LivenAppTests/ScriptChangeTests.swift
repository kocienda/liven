import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// A commit of the Script's typing: the script written from the text committed before, and the words following it:
/// made again where the app made them, and where they were heard, kept but for the stretch rewritten.
final class ScriptChangeTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-script-change-\(UUID().uuidString)")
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

    func testEstimatedWordsFollowTheScript() throws {
        let before = try String(contentsOf: script, encoding: .utf8)
        let after = before.replacingOccurrences(of: "Every video", with: "Each video")
        XCTAssertNotEqual(before, after)
        // A card break set on the copy's sixth word, "script.", which the new words keep.
        var present = try XCTUnwrap(Transcribing.present(at: words))
        XCTAssertTrue(present.estimated)
        XCTAssertEqual(present.words[5].text, "script.")
        present.words[5].break = true
        try present.write(to: words)
        XCTAssertEqual(ScriptEditing.scriptFile(for: scene)?.standardizedFileURL, script.standardizedFileURL)

        let change = try ScriptEditing.change(scene: scene, scriptFile: script, before: before, after: after, present: present, rate: 150)
        XCTAssertEqual(change.name, "Typing")
        XCTAssertEqual(change.script, FileWrite(file: script, before: before, after: after))
        let write = try XCTUnwrap(change.words)
        XCTAssertEqual(write.file.standardizedFileURL, words.standardizedFileURL)
        XCTAssertEqual(write.before, try String(contentsOf: words, encoding: .utf8))
        var expected = Narration.estimated(script: after, rate: 150, source: "shots.txt")
        expected.words = Transcribing.keepingBreaks(of: present, in: expected.words)
        let made = try Narration.decode(Data(try XCTUnwrap(write.after).utf8))
        XCTAssertEqual(made, expected)
        XCTAssertEqual(made.words.first?.text, "Each")
        // The old breaks are kept: every break the words had is still there, on the word in the same place.
        XCTAssertEqual(made.words.map(\.break), present.words.map(\.break))

        // Written, and written back, each from the text it was made against.
        try change.apply()
        XCTAssertEqual(try String(contentsOf: script, encoding: .utf8), after)
        XCTAssertEqual(try String(contentsOf: words, encoding: .utf8), write.after)
        try change.reversed.apply()
        XCTAssertEqual(try String(contentsOf: script, encoding: .utf8), before)
        XCTAssertEqual(try String(contentsOf: words, encoding: .utf8), write.before)
        // A script changed since is refused, and nothing is written.
        try "something else".write(to: script, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try change.apply())
        XCTAssertEqual(try String(contentsOf: words, encoding: .utf8), write.before)
    }

    func testHeardWordsAreRevisedOnlyWhereTheScriptChanged() throws {
        let before = try String(contentsOf: script, encoding: .utf8)
        var present = try XCTUnwrap(Transcribing.present(at: words))
        present.estimated = false
        let change = try ScriptEditing.change(scene: scene, scriptFile: script, before: before, after: before + "\nMore.", present: present, rate: 150)
        XCTAssertEqual(change.script.after, before + "\nMore.")
        let made = try Narration.decode(Data(try XCTUnwrap(change.words?.after).utf8))
        XCTAssertFalse(made.estimated)
        XCTAssertEqual(Array(made.words.dropLast()), present.words)
        let more = try XCTUnwrap(made.words.last)
        XCTAssertEqual(more.text, "More.")
        XCTAssertTrue(more.estimated)
        XCTAssertEqual(more.start, present.words.last?.end)
        // A commit that changes no spoken word writes no words.
        XCTAssertNil(try ScriptEditing.change(scene: scene, scriptFile: script, before: before, after: before + "\n# A heading", present: present, rate: 150).words)
    }

    // MARK: Start Script

    /// On a scene with no `[narration]`, Start Script writes `<scene>.script.md`, empty, and names it; its reverse
    /// removes both.
    func testStartScriptNamesItAndUndoesAsOne() throws {
        let hello = scratch.appendingPathComponent("hello.toml")
        try FileManager.default.copyItem(at: examples.appendingPathComponent("hello.toml"), to: hello)
        let text = try String(contentsOf: hello, encoding: .utf8)
        XCTAssertFalse(text.contains("[narration]"))
        let change = try ScriptEditing.start(scene: hello, sceneText: text)
        let made = scratch.appendingPathComponent("hello.script.md")
        XCTAssertEqual(change.script, FileWrite(file: made, before: nil, after: ""))
        XCTAssertNil(change.words)
        try change.apply()
        XCTAssertEqual(try String(contentsOf: made, encoding: .utf8), "")
        XCTAssertEqual(ScriptEditing.scriptFile(for: hello)?.standardizedFileURL, made.standardizedFileURL)
        XCTAssertEqual(try NarrationSettings.read(scene: hello)?.script, "hello.script.md")
        try change.reversed.apply()
        XCTAssertFalse(FileManager.default.fileExists(atPath: made.path))
        XCTAssertEqual(try String(contentsOf: hello, encoding: .utf8), text)
        // A scene that already names a script is refused.
        XCTAssertThrowsError(try ScriptEditing.start(scene: scene, sceneText: try String(contentsOf: scene, encoding: .utf8)))
        // The script is named by its own name, whatever spelling of the folder the scene was opened by.
        let spelled = URL(fileURLWithPath: hello.path.hasPrefix("/private") ? String(hello.path.dropFirst(8)) : "/private" + hello.path)
        XCTAssertTrue(try XCTUnwrap(ScriptEditing.start(scene: spelled, sceneText: text).scene).after.contains("script = \"hello.script.md\""))
    }

    /// Where the scene's words were heard from a take, the script starts as their prose in paragraphs, and the Script
    /// owes such a scene that script, made unasked; a scene with no heard words is owed none.
    func testStartScriptFromHeardWords() throws {
        var file = try SceneFile(contentsOf: scene)
        try file.remove(at: "narration.script")
        try file.set("take.m4a", at: "narration.audio")
        try file.save()
        XCTAssertNil(ScriptEditing.owed(scene: scene, sceneText: file.text), "estimated words are owed no script")
        var words = try XCTUnwrap(Transcribing.present(at: self.words))
        words.estimated = false
        try words.write(to: self.words)
        let change = try ScriptEditing.start(scene: scene, sceneText: file.text)
        XCTAssertEqual(change.script.after, TakeScript.text(words.words))
        XCTAssertEqual(Narration.spoken(script: try XCTUnwrap(change.script.after)).words, words.words.map(\.text))
        XCTAssertEqual(change.name, "Start Script")
        XCTAssertEqual(change.script.file.lastPathComponent, "shots.script.md")
        XCTAssertTrue(try XCTUnwrap(change.scene).after.contains("script = \"shots.script.md\""))
        let owed = try XCTUnwrap(ScriptEditing.owed(scene: scene, sceneText: file.text))
        XCTAssertEqual(owed.script, change.script)
        XCTAssertEqual(owed.scene, change.scene)
        XCTAssertEqual(owed.name, "Make Script from Take")
        try owed.apply()
        XCTAssertNil(ScriptEditing.owed(scene: scene, sceneText: try String(contentsOf: scene, encoding: .utf8)), "a scene with a script is owed none")
    }

    // MARK: the scene following an edit

    private func followed(_ edit: (String) -> String) throws -> (change: ScriptChange, before: String, after: String) {
        let before = try String(contentsOf: script, encoding: .utf8)
        let after = edit(before)
        XCTAssertNotEqual(before, after)
        let change = try ScriptEditing.change(scene: scene, sceneText: try String(contentsOf: scene, encoding: .utf8), scriptFile: script,
                                              before: before, after: after, present: Transcribing.present(at: words),
                                              shots: try loadDrawing(scene: scene).shots, rate: nil)
        return (change, before, after)
    }

    /// The script word a cue at `address` lands on, in `sceneText`, under the words `narration`: through the words'
    /// landing, then the script's places.
    private func scriptWord(_ name: String, at address: SceneFile.Address, sceneText: String, narration: Narration, text: String) throws -> Int {
        let value = try SceneFile(text: sceneText).value(at: address)
        let table = try XCTUnwrap(value as? [String: Any], name)
        let cue = table.filter { ["cue", "on", "edge", "nth"].contains($0.key) }
        let spoken = NarrationWords(words: narration.words.map { NarrationWords.Word($0.text, $0.start, $0.end) })
        let word = try spoken.landing(ofBeat: name, cue: cue)
        let place = ScriptPlace(places: Narration.scriptPlaces(script: text), words: narration, shots: nil)
        return try XCTUnwrap(place.scriptWord(ofNarrationWord: word))
    }

    private func newWords(_ change: ScriptChange) throws -> Narration {
        try Narration.decode(Data(try XCTUnwrap(change.words?.after).utf8))
    }

    private let shot = { (name: String) in SceneFile.Address([.key("shot"), .key(name)]) }
    private let beat = { (name: String) in SceneFile.Address([.key("beats"), .key(name)]) }

    /// Two edits in one commit, a shot's opening word and a beat's: each cue keeps its word, and the shots between
    /// them, which the edit did not touch, are not taken for emptied.
    func testRewritingAShotsOpeningWordsKeepsItsWord() throws {
        let (change, before, after) = try followed {
            $0.replacingOccurrences(of: "Every video", with: "Each video").replacingOccurrences(of: "six shots", with: "nine shots")
        }
        let sceneChange = try XCTUnwrap(change.scene)
        let old = try XCTUnwrap(Transcribing.present(at: words)), new = try newWords(change)
        for (name, address) in [("hello", shot("hello")), ("six", beat("six"))] {
            let was = try scriptWord(name, at: address, sceneText: sceneChange.before, narration: old, text: before)
            let now = try scriptWord(name, at: address, sceneText: sceneChange.after, narration: new, text: after)
            XCTAssertEqual(now, was, name)
        }
        XCTAssertTrue(change.removed.isEmpty)
        XCTAssertNil(change.question)
        // The scene still loads with the new words.
        try change.apply()
        XCTAssertNoThrow(try loadDrawing(scene: scene))
    }

    func testAQuoteMadeTwiceGetsALongerQuote() throws {
        let (change, before, after) = try followed { "Back to camera at the start. " + $0 }
        let sceneChange = try XCTUnwrap(change.scene)
        let old = try XCTUnwrap(Transcribing.present(at: words)), new = try newWords(change)
        let was = try scriptWord("back", at: shot("back"), sceneText: sceneChange.before, narration: old, text: before)
        let now = try scriptWord("back", at: shot("back"), sceneText: sceneChange.after, narration: new, text: after)
        let added = Narration.words(ofScript: after).count - Narration.words(ofScript: before).count
        XCTAssertEqual(now, was + added)
        let cue = try XCTUnwrap((try SceneFile(text: sceneChange.after).value(at: shot("back")) as? [String: Any])?["cue"] as? String)
        XCTAssertNotEqual(cue, "Back to camera")
        // A cue the edit did not make ambiguous is left as it was.
        XCTAssertEqual((try SceneFile(text: sceneChange.after).value(at: shot("hello")) as? [String: Any])?["cue"] as? String, "Every video starts")
    }

    func testUntouchedCuesAreNotRewritten() throws {
        let (change, _, _) = try followed { $0.replacingOccurrences(of: "wrap it up", with: "close it out") }
        XCTAssertNotNil(change.words)
        XCTAssertNil(change.scene)
        XCTAssertTrue(change.removed.isEmpty)
    }

    func testEmptiedShotIsRemovedWithAQuestionWhereItHoldsSprites() throws {
        let (change, _, _) = try followed {
            $0.replacingOccurrences(of: "Then a thought worth stopping on comes up over your face. ", with: "")
        }
        XCTAssertEqual(change.removed, ["quiet"])
        XCTAssertNotNil(change.question)
        let after = try XCTUnwrap(change.scene?.after)
        XCTAssertFalse(after.contains("[shot.quiet]"))
        XCTAssertTrue(after.contains("[shot.back]"))
        try change.apply()
        let drawn = try XCTUnwrap(try loadDrawing(scene: scene).shots)
        XCTAssertEqual(drawn.shots.map(\.name), ["open", "hello", "numbers", "back", "close"])
    }

    /// A silent shot is carried with its word as any cued shot is: an edit that makes its quote say two places gets
    /// it a longer quote, and it keeps its `edge = "end"` and its `length`, so it stays silent.
    func testASilentShotIsCarriedAndStaysSilent() throws {
        var file = try SceneFile(contentsOf: scene)
        try file.set("around you", at: shot("close") + "cue")
        try file.set("end", at: shot("close") + "edge")
        try file.save()
        XCTAssertTrue(try XCTUnwrap(try loadDrawing(scene: scene).shots).shots[5].silent)

        let (change, before, after) = try followed { "Around you, the room goes quiet. " + $0 }
        let sceneChange = try XCTUnwrap(change.scene)
        let old = try XCTUnwrap(Transcribing.present(at: words)), new = try newWords(change)
        let was = try scriptWord("close", at: shot("close"), sceneText: sceneChange.before, narration: old, text: before)
        let now = try scriptWord("close", at: shot("close"), sceneText: sceneChange.after, narration: new, text: after)
        XCTAssertEqual(now, was + Narration.words(ofScript: after).count - Narration.words(ofScript: before).count)
        let close = try XCTUnwrap(try SceneFile(text: sceneChange.after).value(at: shot("close")) as? [String: Any])
        XCTAssertNotEqual(close["cue"] as? String, "around you")
        XCTAssertEqual(close["edge"] as? String, "end")
        XCTAssertEqual(close["length"] as? Int, 3)
        XCTAssertTrue(change.removed.isEmpty)
        try change.apply()
        let drawn = try XCTUnwrap(try loadDrawing(scene: scene).shots)
        XCTAssertTrue(drawn.shots[5].silent)
    }

    /// A silent shot whose word is taken out with the sentence before its pause follows the last word left before
    /// the pause, never the next shot's first word, so the movie still reads and the shot stays between the two.
    func testASilentShotWhoseWordIsTakenOutFollowsTheWordBefore() throws {
        var file = try SceneFile(contentsOf: scene)
        try file.insertTable(shot("card"), pairs: [("kind", "graphic"), ("cue", "says it"), ("edge", "end"), ("length", 3)],
                             after: shot("numbers"))
        try file.save()
        let shots = try XCTUnwrap(try loadDrawing(scene: scene).shots)
        XCTAssertEqual(shots.shots.map(\.name), ["open", "hello", "numbers", "card", "quiet", "back", "close"])
        XCTAssertTrue(shots.shots[3].silent)

        let (change, _, after) = try followed { $0.replacingOccurrences(of: "Each number lands on the word that says it. ", with: "") }
        XCTAssertTrue(change.removed.isEmpty)
        let sceneChange = try XCTUnwrap(change.scene)
        let new = try newWords(change)
        let now = try scriptWord("card", at: shot("card"), sceneText: sceneChange.after, narration: new, text: after)
        XCTAssertEqual(Narration.words(ofScript: after)[now], "shots.")
        try change.apply()
        let drawn = try XCTUnwrap(try loadDrawing(scene: scene).shots)
        XCTAssertEqual(drawn.shots.map(\.name), ["open", "hello", "numbers", "card", "quiet", "back", "close"])
        XCTAssertTrue(drawn.shots[3].silent)
    }

    /// A rewrite of a 5,000-word script from near its start to near its end, some sentences kept, is compared word for
    /// word: no shot is taken for emptied, every shot that starts on a kept word keeps it, one whose words were
    /// rewritten stays inside the stretch rewritten around it, and every kept word keeps the time it was heard at.
    func testALongRewriteKeepsItsShotsAndHeardTimes() throws {
        var seed: UInt64 = 20261130
        func next(_ bound: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 33) % UInt64(bound))
        }
        // 500 sentences of 10 words. A kept one says words no other sentence says; the rest are drawn from 300.
        let keeps = { (s: Int) in s < 3 || s > 496 || s % 7 == 0 }
        func own(_ s: Int) -> [String] { (0..<10).map { "s\(s)w\($0)" } }
        func drawn() -> [String] { (0..<10).map { _ in "w\(next(300))" } }
        func text(_ sentences: [[String]]) -> String { sentences.map { $0.joined(separator: " ") + "." }.joined(separator: "\n") + "\n" }
        let old = (0..<500).map { keeps($0) ? own($0) : drawn() }
        let new = (0..<500).map { keeps($0) ? old[$0] : drawn() }
        let before = text(old), after = text(new)
        XCTAssertEqual(Narration.words(ofScript: before).count, 5000)
        // Heard words, each kept word's time its own.
        var present = Narration.estimated(script: before, rate: 150, source: "long.txt")
        present.estimated = false
        for i in present.words.indices { present.words[i].estimated = false }
        // A camera shot on the first words of every tenth sentence, kept or not; the first starts at 0 and needs no cue.
        let cued = Array(stride(from: 0, to: 500, by: 10))
        var sceneText = "size = [200, 200]\nfps = 10\n\n[narration]\nscript = \"long.txt\"\n"
        for s in cued { sceneText += "\n[shot.s\(s)]\nkind = \"camera\"\n" + (s == 0 ? "" : "cue = \"\(old[s].prefix(3).joined(separator: " "))\"\n") }
        let longScene = scratch.appendingPathComponent("long.liven"), longScript = scratch.appendingPathComponent("long.txt")
        try sceneText.write(to: longScene, atomically: true, encoding: .utf8)
        try before.write(to: longScript, atomically: true, encoding: .utf8)
        try present.encoded().write(to: scratch.appendingPathComponent("long.words.json"))
        let shots = try XCTUnwrap(try loadDrawing(scene: longScene).shots)
        XCTAssertEqual(shots.shots.count, cued.count)

        let start = Date()
        let change = try ScriptEditing.change(scene: longScene, sceneText: sceneText, scriptFile: longScript, before: before, after: after,
                                              present: present, shots: shots, rate: nil)
        let took = Date().timeIntervalSince(start)
        XCTAssertLessThan(took, 60, "the change took \(took) s")

        // Each rewritten stretch still holds words, so no shot is emptied and nothing is asked.
        XCTAssertEqual(change.removed, [])
        XCTAssertNil(change.question)
        // Every kept word keeps its heard time; sentences keep their places, so word i is word i.
        let made = try newWords(change)
        XCTAssertFalse(made.estimated)
        XCTAssertEqual(made.words.count, 5000)
        for s in 0..<500 where keeps(s) {
            for w in 0..<10 {
                let i = s * 10 + w
                XCTAssertEqual(made.words[i].start, present.words[i].start, "sentence \(s), word \(w)")
                XCTAssertEqual(made.words[i].end, present.words[i].end, "sentence \(s), word \(w)")
                XCTAssertFalse(made.words[i].estimated, "sentence \(s), word \(w)")
            }
        }
        // A kept shot still starts on its first word; a rewritten one between the kept sentences around it.
        try change.apply()
        let cut = try XCTUnwrap(try loadDrawing(scene: longScene).shots)
        XCTAssertEqual(cut.shots.map(\.name), cued.map { "s\($0)" })
        for shot in cut.shots {
            let s = try XCTUnwrap(Int(shot.name.dropFirst()))
            if keeps(s) {
                XCTAssertEqual(shot.start, present.words[s * 10].start, accuracy: 1e-9, shot.name)
            } else {
                let after = try XCTUnwrap((0..<s).last(where: keeps)) + 1, until = try XCTUnwrap((s..<500).first(where: keeps))
                XCTAssertGreaterThanOrEqual(shot.start, made.words[after * 10].start, shot.name)
                XCTAssertLessThan(shot.start, made.words[until * 10].start, shot.name)
            }
        }
    }

    func testUndoPutsBackAllThreeFiles() throws {
        let files = [script, words, scene]
        let was = try files.map { try String(contentsOf: $0, encoding: .utf8) }
        let (change, _, _) = try followed {
            $0.replacingOccurrences(of: "Then a thought worth stopping on comes up over your face. ", with: "")
                .replacingOccurrences(of: "Every video", with: "Each video")
        }
        XCTAssertNotNil(change.scene)
        XCTAssertNotNil(change.words)
        try change.apply()
        XCTAssertNotEqual(try files.map { try String(contentsOf: $0, encoding: .utf8) }, was)
        try change.reversed.apply()
        XCTAssertEqual(try files.map { try String(contentsOf: $0, encoding: .utf8) }, was)
    }

    func testTheScriptIsAWindowPartAfterTheStage() {
        XCTAssertEqual(WindowPart.script.title, "Script")
        XCTAssertEqual(WindowPart.script.key, "0")
        XCTAssertEqual(WindowPart.allCases.firstIndex(of: .script), WindowPart.allCases.firstIndex(of: .stage).map { $0 + 1 })
    }
}
