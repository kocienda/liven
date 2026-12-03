import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

final class NarrationBlockTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!
    private var words: URL { FolderExport.wordsFile(for: scene) }

    private static let sceneText = """
    size = [200, 100]
    end = 3

    [beats]
    title = { cue = "starts here", on = "here" }
    also = { cue = "every scene" }
    plain = 1.0

    [narration]
    audio = "audio/take.wav"

    [[shape]]
    kind = "rect"
    at = [100, 50]
    size = [40, 20]
    appear = { at = "title" }

    """

    private static let heard = Narration(source: "audio/take.wav", duration: 2.4, locale: "en-US", words: [
        .init("every", 0.1, 0.4), .init("scene", 0.5, 0.9, heard: true), .init("starts", 1.0, 1.4), .init("here", 1.5, 1.9),
    ])

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("narration-block-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("s.liven")
        try Self.sceneText.write(to: scene, atomically: true, encoding: .utf8)
        try Self.heard.write(to: words)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    // MARK: What the block shows

    func testTheBlockShowsTheWordsAsTheyStandWithTheirHeardMarksAndTheBeatsOnThem() throws {
        let block = NarrationBlock.read(scene: scene, sceneText: Self.sceneText)
        XCTAssertEqual(block.header, "audio/take.wav · 2s · 4 words")
        XCTAssertNil(block.take, "the take is not there")
        XCTAssertEqual(block.chips, [
            UnderlingWordChip("every", mark: "also"), UnderlingWordChip("scene", heard: true),
            UnderlingWordChip("starts"), UnderlingWordChip("here", mark: "title"),
        ])
        // With the take beside the scene, it is the block's to play.
        let audio = folder.appendingPathComponent("audio")
        try FileManager.default.createDirectory(at: audio, withIntermediateDirectories: true)
        try Data("take".utf8).write(to: audio.appendingPathComponent("take.wav"))
        XCTAssertEqual(NarrationBlock.read(scene: scene, sceneText: Self.sceneText).take?.lastPathComponent, "take.wav")
    }

    /// The take is the file `[narration].audio` names, wherever the words file's `source` says its times came from.
    func testTheTakeIsTheOneAudioNamesNeverTheWordsFilesSource() throws {
        let audio = folder.appendingPathComponent("audio")
        try FileManager.default.createDirectory(at: audio, withIntermediateDirectories: true)
        try Data("take".utf8).write(to: audio.appendingPathComponent("take.wav"))
        var elsewhere = Self.heard
        elsewhere.source = "/Users/someone/Desktop/first take.wav"
        try elsewhere.write(to: words)
        let block = NarrationBlock.read(scene: scene, sceneText: Self.sceneText)
        XCTAssertEqual(block.take?.standardizedFileURL, audio.appendingPathComponent("take.wav").standardizedFileURL)
        XCTAssertEqual(block.header, "/Users/someone/Desktop/first take.wav · 2s · 4 words", "the source is still the header's name")

        // A source that is a file beside the scene is not the take where `audio` names none.
        let noAudio = Self.sceneText.replacingOccurrences(of: "[narration]\naudio = \"audio/take.wav\"\n", with: "")
        try Self.heard.write(to: words)
        XCTAssertNil(NarrationBlock.read(scene: scene, sceneText: noAudio).take)
        XCTAssertNil(NarrationBlock.read(scene: scene, sceneText: nil).take)

        // No take where the words are estimated, or where the file `audio` names is not there.
        var estimated = Self.heard
        estimated.estimated = true
        try estimated.write(to: words)
        XCTAssertNil(NarrationBlock.read(scene: scene, sceneText: Self.sceneText).take)
        try Self.heard.write(to: words)
        try FileManager.default.removeItem(at: audio.appendingPathComponent("take.wav"))
        XCTAssertNil(NarrationBlock.read(scene: scene, sceneText: Self.sceneText).take)
    }

    func testTwoBeatsOnAWordAreBothNamedAndACueThatLandsNowhereMarksNothing() {
        let text = Self.sceneText.replacingOccurrences(of: "plain = 1.0", with: "second = { cue = \"here\" }\nlost = { cue = \"never said\" }")
        XCTAssertEqual(NarrationBlock.beats(on: Self.heard, sceneText: text), [0: ["also"], 3: ["second", "title"]])
        XCTAssertEqual(NarrationBlock.beats(on: Self.heard, sceneText: "size = [1, 1]\n"), [:])
        XCTAssertEqual(NarrationBlock.beats(on: Self.heard, sceneText: nil), [:])
    }

    func testAnEstimateSaysSoAndAMissingFileHasNoWords() throws {
        var estimated = Self.heard
        estimated.estimated = true
        estimated.source = "s.script.md"
        try estimated.write(to: words)
        XCTAssertEqual(NarrationBlock.read(scene: scene, sceneText: nil).header, "s.script.md · 4 words · times estimated until a take is heard")
        try FileManager.default.removeItem(at: words)
        let none = NarrationBlock.read(scene: scene, sceneText: nil)
        XCTAssertEqual(none.header, "No words yet")
        XCTAssertEqual(none.chips, [])
        try "not json".write(to: words, atomically: true, encoding: .utf8)
        XCTAssertEqual(NarrationBlock.read(scene: scene, sceneText: nil).header, "s.words.json does not read")
    }

    // MARK: A correction

    func testACorrectionIsOneWriteOfTheWordsFileAndIsUndoneToTheByte() throws {
        let before = try XCTUnwrap(text(words))
        let correction = try XCTUnwrap(try NarrationCorrection.make(.text(1, "scene"), wordsFile: words))
        XCTAssertEqual(correction.name, "Correct Word")
        XCTAssertEqual(text(words), before, "making one writes nothing")
        try correction.perform()
        XCTAssertEqual(try Narration.load(words).words[1], .init("scene", 0.5, 0.9), "the edit confirms the word")
        XCTAssertNoThrow(try loadDrawing(scene: scene), "the scene reads its corrected words")
        try correction.undo()
        XCTAssertEqual(text(words), before)
        XCTAssertNil(try NarrationCorrection.make(.text(0, "every"), wordsFile: words), "a word left as it was changes nothing")
    }

    func testACorrectionOnAFileThatChangedSinceIsRefused() throws {
        let correction = try XCTUnwrap(try NarrationCorrection.make(.insert(4, "today"), wordsFile: words))
        var other = Self.heard
        other.words[0].text = "Every"
        try other.write(to: words)
        XCTAssertThrowsError(try correction.perform())
        XCTAssertEqual(try Narration.load(words), other)
    }

    func testRemovingAWordACueQuotesBreaksTheSceneAndUndoMendsIt() throws {
        XCTAssertNoThrow(try loadDrawing(scene: scene))
        let correction = try XCTUnwrap(try NarrationCorrection.make(.remove(3), wordsFile: words))
        XCTAssertEqual(correction.name, "Delete Word")
        try correction.perform()
        XCTAssertThrowsError(try loadDrawing(scene: scene)) { error in
            XCTAssertTrue("\(error)".contains("quotes \"starts here\", which the narration does not say"), "\(error)")
        }
        try correction.undo()
        XCTAssertNoThrow(try loadDrawing(scene: scene))
    }

    /// A long narration's block folds to its first words, and a short one shows them all either way.
    func testALongNarrationFolds() {
        func block(_ count: Int) -> NarrationBlock {
            NarrationBlock(narration: nil, header: "", take: nil, chips: (0..<count).map { UnderlingWordChip("w\($0)") })
        }
        let short = block(NarrationBlock.foldPast)
        XCTAssertFalse(short.long)
        XCTAssertEqual(short.chips(folded: true).count, NarrationBlock.foldPast)
        let long = block(2099)
        XCTAssertTrue(long.long)
        XCTAssertEqual(long.chips(folded: true), Array(long.chips.prefix(NarrationBlock.foldedCount)))
        XCTAssertEqual(long.chips(folded: false).count, 2099)
        XCTAssertTrue(long.foldTitle(folded: true).hasPrefix("Show All 2"))
        XCTAssertTrue(long.foldTitle(folded: true).hasSuffix("099 Words"))
        XCTAssertEqual(long.foldTitle(folded: false), "Show Fewer Words")
    }
}
