import CoreGraphics
import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

final class NarratingTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!

    private static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// The short take the recognizer is tested on.
    private static let take = package.appendingPathComponent("Tests/UnderlingTests/Fixtures/example.wav")

    /// What the take is heard as, here: a recognizer's answer given outright, so these tests need no speech model.
    private static let heard: Transcribing.Hear = { url, _ in
        Narration(source: url.path, duration: 2, locale: "en-US",
                  words: [.init("every", 0.1, 0.4), .init("scene", 0.5, 0.9), .init("starts", 1.0, 1.4), .init("here", 1.5, 1.9)])
    }

    private static let sceneText = """
    size = [200, 100]
    end = 2

    [[shape]]
    kind = "rect"
    at = [100, 50]
    size = [40, 20]

    """

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("narrating-\(UUID().uuidString)")
        let elsewhere = folder.appendingPathComponent("elsewhere")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("s.liven")
        try Self.sceneText.write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func attach(script text: String, named name: String = "script.txt") throws -> Attachment {
        let url = folder.appendingPathComponent("elsewhere").appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return Attachment(kind: .text, url: url)
    }

    private func attachTake(named name: String = "take.wav") throws -> Attachment {
        let url = folder.appendingPathComponent("elsewhere").appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) { try FileManager.default.copyItem(at: Self.take, to: url) }
        return Attachment(kind: .audio, url: url)
    }

    private func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }
    private var words: URL { FolderExport.wordsFile(for: scene) }
    private var script: URL { Narrating.scriptFile(for: scene) }

    // MARK: A script

    func testASentScriptIsCopiedNamedAndEstimatedAsOneChangeAndUndoneAsOne() async throws {
        let change = try await Narrating.change(scene: scene, text: Self.sceneText,
                                                attachments: [try attach(script: "Every scene starts here.")], hear: Self.heard)
        // Worked out, nothing written.
        XCTAssertNil(text(words))
        XCTAssertNil(text(script))
        XCTAssertEqual(change.settings, NarrationSettings(script: "s.script.md"))
        XCTAssertNil(change.take)
        XCTAssertEqual(change.files.map(\.file), [script, words])
        XCTAssertEqual(change.report, ["4 words of s.script.md, their times estimated at 150 words a minute until a take is heard"])

        try change.perform()
        XCTAssertEqual(text(script), "Every scene starts here.")
        let made = try Narration.load(words)
        XCTAssertTrue(made.estimated)
        XCTAssertEqual(made.words.map(\.text), ["Every", "scene", "starts", "here."])
        // A scene with no `[narration]` is given one, as an inline table among its own keys.
        XCTAssertEqual(text(scene), Self.sceneText.replacingOccurrences(of: "end = 2\n", with: "end = 2\nnarration = { script = \"s.script.md\" }\n"))
        let settings = try NarrationSettings.read(scene: scene)
        XCTAssertEqual(settings, NarrationSettings(script: "s.script.md"))
        // The scene still draws, now with its narration.
        XCTAssertNoThrow(try loadDrawing(scene: scene))

        try change.undo()
        XCTAssertEqual(text(scene), Self.sceneText)
        XCTAssertNil(text(script))
        XCTAssertNil(text(words))
    }

    func testASceneRefusedForWantingItsWordsIsMendedByItsNarration() async throws {
        // A beat that quotes a narration the scene does not have yet: the scene does not read until it has one.
        let quoting = Self.sceneText.replacingOccurrences(of: "end = 2\n", with: "end = 2\n\n[beats]\nhere = { cue = \"starts here\", on = \"here\" }\n")
        try quoting.write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(scene: scene))
        let change = try await Narrating.change(scene: scene, text: quoting, attachments: [try attach(script: "Every scene starts here.")], hear: Self.heard)
        try change.perform()
        let drawn = try XCTUnwrap(try loadDrawing(scene: scene) as? Scene)
        XCTAssertEqual(drawn.schedule.beats.first { $0.name == "here" }.map { $0.time > 0 }, true, "the beat lands on its word")
        try change.undo()
        XCTAssertEqual(text(scene), quoting)
    }

    func testASecondScriptStandsInForTheFirstWhoseFileStaysInTheFolder() async throws {
        let before = Self.sceneText + "\n[narration]\nscript = \"old.txt\"\nrate = 120\n"
        try before.write(to: scene, atomically: true, encoding: .utf8)
        try "The old words.".write(to: folder.appendingPathComponent("old.txt"), atomically: true, encoding: .utf8)
        let change = try await Narrating.change(scene: scene, text: before, attachments: [try attach(script: "New words, spoken slowly.")],
                                                hear: Self.heard)
        try change.perform()
        XCTAssertEqual(text(scene), Self.sceneText + "\n[narration]\nscript = \"s.script.md\"\nrate = 120\n")
        XCTAssertEqual(text(folder.appendingPathComponent("old.txt")), "The old words.")
        XCTAssertEqual(change.report, ["4 words of s.script.md, their times estimated at 120 words a minute until a take is heard"])
        // And another after it writes over the copy, which undo puts back.
        let next = try await Narrating.change(scene: scene, text: text(scene)!, attachments: [try attach(script: "Third.", named: "third.md")],
                                              hear: Self.heard)
        XCTAssertNil(next.scene, "the scene already names the copy")
        try next.perform()
        XCTAssertEqual(text(script), "Third.")
        try next.undo()
        XCTAssertEqual(text(script), "New words, spoken slowly.")
    }

    // MARK: A take

    func testASentTakeIsCopiedIntoAudioAndHeardAgainstTheScenesScript() async throws {
        let first = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attach(script: "Every scene starts here.")],
                                               hear: Self.heard)
        try first.perform()
        let change = try await Narrating.change(scene: scene, text: text(scene)!, attachments: [try attachTake()], hear: Self.heard)
        let copied = folder.appendingPathComponent("audio/take.wav")
        XCTAssertEqual(change.take, NarrationChange.TakeCopy(from: folder.appendingPathComponent("elsewhere/take.wav"), to: copied, copies: true))
        XCTAssertEqual(change.settings, NarrationSettings(audio: "audio/take.wav", script: "s.script.md"))
        XCTAssertEqual(change.report.first, "the words of s.script.md at the times heard in audio/take.wav: 4 paired, 0 not heard, 0 heard but not in the script")
        XCTAssertFalse(FileManager.default.fileExists(atPath: copied.path))

        try change.perform()
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: copied.path, andPath: Self.take.path))
        let made = try Narration.load(words)
        XCTAssertFalse(made.estimated)
        XCTAssertEqual(made.source, "audio/take.wav")
        XCTAssertEqual(made.words.map(\.start), [0.1, 0.5, 1.0, 1.5])
        XCTAssertEqual(try NarrationSettings.read(scene: scene), NarrationSettings(audio: "audio/take.wav", script: "s.script.md"))

        try change.undo()
        XCTAssertFalse(FileManager.default.fileExists(atPath: copied.path))
        XCTAssertTrue(try Narration.load(words).estimated, "the script's estimate is back")
        XCTAssertEqual(try NarrationSettings.read(scene: scene), NarrationSettings(script: "s.script.md"))
    }

    /// A take sent alone leaves a script made from its words, in the same change, whose words are the take's; undo takes
    /// it away with the rest.
    func testATakeAloneLeavesAScriptMadeFromItsWords() async throws {
        let change = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attachTake()], hear: Self.heard)
        XCTAssertEqual(change.settings, NarrationSettings(audio: "audio/take.wav", script: "s.script.md"))
        XCTAssertEqual(change.files.map(\.file), [script, words])
        XCTAssertNil(change.question)
        try change.perform()
        let heard = try Narration.load(words)
        XCTAssertEqual(heard.words.map(\.text), ["every", "scene", "starts", "here"])
        XCTAssertEqual(text(script), "every scene starts here\n")
        XCTAssertEqual(Narration.spoken(script: text(script)!).words, heard.words.map(\.text))
        XCTAssertEqual(try NarrationSettings.read(scene: scene), NarrationSettings(audio: "audio/take.wav", script: "s.script.md"))
        XCTAssertTrue(NarrationReport.text(change).hasPrefix("The narration is now `audio/take.wav` and `s.script.md`: 4 words, 0:0"), NarrationReport.text(change))
        try change.undo()
        XCTAssertNil(text(script))
        XCTAssertNil(text(words))
        XCTAssertEqual(text(scene), Self.sceneText)
    }

    /// A video made the take is never copied: its sound alone is written as `audio/<name>.m4a`, named in
    /// `[narration]`, and the report says the video stayed where it was. Undo takes the sound away.
    func testAVideosSoundIsTheTakeAndTheVideoIsNeverCopied() async throws {
        let video = folder.appendingPathComponent("elsewhere/talk.mov")
        let ctx = CGContext(data: nil, width: 64, height: 36, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = try XCTUnwrap(ctx.makeImage())
        try writeMovie(width: 64, height: 36, fps: 10, ground: "#000000", frames: 20, to: video, format: .h264,
                       sound: try MovieSound.read(Self.take)) { _ in (image, 1) }

        let change = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [Attachment(kind: .audio, url: video)],
                                                hear: Self.heard)
        let sound = folder.appendingPathComponent("audio/talk.m4a")
        XCTAssertEqual(change.take?.to, sound)
        XCTAssertEqual(change.take?.video, video)
        XCTAssertEqual(change.settings.audio, "audio/talk.m4a")
        try change.perform()
        let audio = try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("audio").path)
        XCTAssertEqual(audio, ["talk.m4a"], "the sound alone, never the video")
        let hasSound = await Attaching.hasSound(sound)
        let hasPicture = await Importing.hasPicture(sound)
        XCTAssertTrue(hasSound)
        XCTAssertFalse(hasPicture)
        XCTAssertEqual(try NarrationSettings.read(scene: scene)?.audio, "audio/talk.m4a")
        XCTAssertTrue(NarrationReport.text(change).hasPrefix(
            "The narration is now `audio/talk.m4a`, the sound of `talk.mov`, which stays where it is, and `s.script.md`: 4 words, "), NarrationReport.text(change))
        XCTAssertTrue(NarrationReport.detail(change).contains(
            "The sound of `talk.mov` was written as `audio/talk.m4a`; the video stays where it is and was not copied."))
        try change.undo()
        XCTAssertFalse(FileManager.default.fileExists(atPath: sound.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: video.path))
    }

    /// A script in another format is read for its text, which is what the script file holds.
    func testAScriptInAnotherFormatIsReadForItsText() async throws {
        let srt = try attach(script: "1\n00:00:00,100 --> 00:00:01,900\nEvery scene starts here.\n", named: "talk.srt")
        let change = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [srt], hear: Self.heard)
        try change.perform()
        XCTAssertEqual(text(script), "Every scene starts here.\n")
    }

    /// A script sent later replaces the one made from the take with no question; one edited since it was made is
    /// replaced only once the user says so.
    func testALaterScriptAsksOnlyWhereTheMadeScriptWasEdited() async throws {
        let first = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attachTake()], hear: Self.heard)
        try first.perform()
        let unedited = try await Narrating.change(scene: scene, text: text(scene)!, attachments: [try attach(script: "Every scene starts here.")],
                                                  hear: Self.heard)
        XCTAssertNil(unedited.question)
        try "every scene starts here, I said\n".write(to: script, atomically: true, encoding: .utf8)
        let edited = try await Narrating.change(scene: scene, text: text(scene)!, attachments: [try attach(script: "Every scene starts here.")],
                                                hear: Self.heard)
        XCTAssertEqual(edited.question, "Replace the script `s.script.md`? It was changed since it was made from the take; Undo puts it back.")
        try edited.perform()
        XCTAssertEqual(text(script), "Every scene starts here.")
        try edited.undo()
        XCTAssertEqual(text(script), "every scene starts here, I said\n")
    }

    /// A take and a script sent together to a movie whose script was written by hand, with no take of its own, ask
    /// nothing: the question guards a script against a take's words, and the movie had none.
    func testATakeAndAScriptSentTogetherAskNothingOfAMovieWithNoTake() async throws {
        let first = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attach(script: "Written by hand.")],
                                               hear: Self.heard)
        try first.perform()
        let both = try await Narrating.change(scene: scene, text: text(scene)!,
                                              attachments: [try attachTake(), try attach(script: "Every scene starts here.", named: "new.txt")],
                                              hear: Self.heard)
        XCTAssertNil(both.question)
    }

    /// A take sent again over words a person corrected keeps the correction, and undo puts the words file back as it was.
    func testATakeSentAgainKeepsTheCorrectionAndUndoRestoresTheWordsBefore() async throws {
        let first = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attachTake()], hear: Self.heard)
        try first.perform()
        // A movie narrated by a take before a take left a script: its narration names the take alone.
        var file = try SceneFile(contentsOf: scene)
        try file.remove(at: "narration.script")
        try file.save()
        try FileManager.default.removeItem(at: script)
        var corrected = try Narration.load(words)
        for i in 0..<3 { corrected.words[i].heard = true }
        corrected.words[3].text = "here!"
        corrected.words[3].heard = false
        corrected.words[1].break = true
        try corrected.write(to: words)
        let before = text(words)

        let again = try await Narrating.change(scene: scene, text: text(scene)!, attachments: [try attachTake()], hear: Self.heard)
        try again.perform()
        let made = try Narration.load(words)
        XCTAssertEqual(made.words.map(\.text), ["every", "scene", "starts", "here!"])
        XCTAssertEqual(made.words.map(\.heard), [true, true, true, false])
        XCTAssertEqual(made.words.map(\.break), [false, true, false, false])
        XCTAssertEqual(again.report.first, "4 words heard in audio/take.wav, paired with the words already there: 1 confirmed or corrected kept, 0 no longer said, 0 said for the first time")

        try again.undo()
        XCTAssertEqual(text(words), before)
    }

    func testATakeOfANameAlreadyTakenGoesBesideItAndTheSameTakeIsUsedWhereItIs() async throws {
        let audio = folder.appendingPathComponent("audio")
        try FileManager.default.createDirectory(at: audio, withIntermediateDirectories: true)
        try Data("another recording".utf8).write(to: audio.appendingPathComponent("take.wav"))
        let other = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attachTake()], hear: Self.heard)
        XCTAssertEqual(other.take?.to.lastPathComponent, "take 2.wav")
        XCTAssertEqual(other.settings.audio, "audio/take 2.wav")
        try other.perform()
        // The same bytes again: nothing is copied, and undo leaves the copy that was there.
        let same = try await Narrating.change(scene: scene, text: text(scene)!, attachments: [try attachTake()], hear: Self.heard)
        XCTAssertEqual(same.take?.to.lastPathComponent, "take 2.wav")
        XCTAssertEqual(same.take?.copies, false)
        try same.perform()
        try same.undo()
        XCTAssertTrue(FileManager.default.fileExists(atPath: audio.appendingPathComponent("take 2.wav").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: audio.appendingPathComponent("take.wav").path))
    }

    /// What the recognizer says while a take is heard reaches whoever sent it, line by line, in the order it was said.
    func testWhatTheRecognizerSaysReachesTheCallerInOrder() async throws {
        final class Said: @unchecked Sendable {
            private let lock = NSLock()
            private var lines: [String] = []
            func add(_ line: String) { lock.withLock { lines.append(line) } }
            var all: [String] { lock.withLock { lines } }
        }
        let said = Said()
        let saying: Transcribing.Hear = { url, status in
            status("downloading the speech model for en-US")
            status("extracting the audio")
            return try await Self.heard(url, status)
        }
        let change = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attachTake()],
                                                status: { said.add($0) }, hear: saying)
        XCTAssertEqual(said.all, ["downloading the speech model for en-US", "extracting the audio"])
        XCTAssertFalse(change.files.isEmpty, "the words were made after it")
    }

    func testATakeThatCannotBeHeardMakesNothing() async throws {
        let deaf: Transcribing.Hear = { _, _ in throw LivenError("no speech model") }
        do {
            _ = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attachTake()], hear: deaf)
            XCTFail("an unheard take made words")
        } catch let unheard as Transcribing.Unheard {
            XCTAssertEqual(unheard.description, "audio/take.wav could not be heard: no speech model")
        }
        XCTAssertNil(text(words))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("audio").path))
        XCTAssertEqual(text(scene), Self.sceneText)
    }

    func testAChangeMadeOnAFileThatChangedSinceWritesNothing() async throws {
        let change = try await Narrating.change(scene: scene, text: Self.sceneText, attachments: [try attach(script: "Every scene starts here."), try attachTake()],
                                                hear: Self.heard)
        try (Self.sceneText + "# changed\n").write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try change.perform())
        XCTAssertNil(text(words))
        XCTAssertNil(text(script))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("audio/take.wav").path))
    }

    // MARK: The words, and what is said of them

    func testTheExamplesWordsAreWhatTheOneWayOfMakingWordsMakes() async throws {
        let example = Self.package.appendingPathComponent("Examples/narration.liven")
        let settings = try XCTUnwrap(try NarrationSettings.read(scene: example))
        let made = try await Transcribing.make(scene: example, settings: settings, hear: Self.heard)
        XCTAssertEqual(made.narration, try Narration.load(FolderExport.wordsFile(for: example)))
    }

    /// A markdown script's headings, tables and comments are left out, and the report's first line counts them.
    func testAScriptsLinesLeftOutAreCountedInTheReport() async throws {
        let script = Transcribing.Script(text: "# Charts\n\n| Time | Line |\n|---|---|\n| 0.48 | Tug draws charts |\n\nTug draws *charts*, on-device.\n<!-- a note -->\n",
                                         name: "s.script.md")
        let estimated = try await Transcribing.make(take: nil, script: script, rate: nil, hear: Self.heard)
        XCTAssertEqual(estimated.narration.words.map(\.text), ["Tug", "draws", "charts,", "on-device."])
        XCTAssertEqual(estimated.report, ["4 words of s.script.md, their times estimated at 150 words a minute until a take is heard; 5 lines of the script left out as not spoken"])
        let take = Transcribing.Take(file: Self.take, name: "audio/take.wav")
        let heard = try await Transcribing.make(take: take, script: script, rate: nil, hear: Self.heard)
        XCTAssertTrue(heard.report[0].hasSuffix("; 5 lines of the script left out as not spoken"), heard.report[0])
    }

    /// A script with no spoken word is refused, before a take is heard, saying so.
    func testAScriptWithNoSpokenTextIsRefused() async throws {
        let never: Transcribing.Hear = { _, _ in XCTFail("the take was heard"); throw LivenError("heard") }
        let take = Transcribing.Take(file: Self.take, name: "audio/take.wav")
        for (text, message) in [
            ("# Charts\n\n| a | b |\n|---|---|\n", "s.script.md holds no spoken text: its 3 lines are headings, table rows, rules, code or comments"),
            ("```\ncode\n```", "s.script.md holds no spoken text: its 3 lines are headings, table rows, rules, code or comments"),
            ("<!-- only a note -->", "s.script.md holds no spoken text: its one line is a heading, a table row, a rule, code or a comment"),
            ("\n  \n", "s.script.md holds no spoken text"),
        ] {
            do {
                _ = try await Transcribing.make(take: take, script: Transcribing.Script(text: text, name: "s.script.md"), rate: nil, hear: never)
                XCTFail("\(text.debugDescription) was made")
            } catch {
                XCTAssertEqual("\(error)", message)
            }
        }
    }

    /// The reply says only what the narration now is, its word count and its length; the assistant is told how its
    /// words were made.
    func testOnlyAScriptOrATakeSetsTheNarrationAndTheReplySaysWhatItNowIs() async throws {
        XCTAssertFalse(Narrating.narrates([Attachment(kind: .image, name: "a.png", path: "/tmp/a.png")]))
        XCTAssertTrue(Narrating.narrates([Attachment(kind: .image, name: "a.png", path: "/tmp/a.png"), try attachTake()]))
        let change = try await Narrating.change(scene: scene, text: Self.sceneText,
                                                attachments: [try attach(script: "Every scene starts here today."), try attachTake()], hear: Self.heard)
        XCTAssertEqual(NarrationReport.text(change), "The narration is now `audio/take.wav` and `s.script.md`: \(change.count) words, \(NarrationReport.duration(change.length)).")
        XCTAssertEqual(change.count, 5)
        let report = NarrationReport.detail(change).components(separatedBy: "\n\n")
        XCTAssertEqual(report.count, 2)
        XCTAssertEqual(report[0], "The narration is now `audio/take.wav` and `s.script.md`. Wrote `s.words.json`: the words of s.script.md at the times heard in audio/take.wav: 4 paired, 1 not heard, 0 heard but not in the script.")
        XCTAssertTrue(report[1].hasPrefix("- not heard in the take: \"today.\", given "), report[1])
    }
}

extension NarratingTests {
    /// A length is written as a clock reads it.
    func testALengthReadsAsAClock() {
        XCTAssertEqual(NarrationReport.duration(4.4), "0:04")
        XCTAssertEqual(NarrationReport.duration(171), "2:51")
        XCTAssertEqual(NarrationReport.duration(3723), "1:02:03")
    }
}
