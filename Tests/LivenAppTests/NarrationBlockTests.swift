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
}
