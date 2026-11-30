import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

final class NarrationLaneTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!

    private static let sceneText = """
    size = [200, 100]
    end = 4

    [beats]
    title = { cue = "starts here", on = "here" }
    tail = { cue = "every scene", nth = 1, edge = "end" }
    plain = 1.0

    [[shape]]
    kind = "rect"
    at = [100, 50]
    size = [40, 20]
    appear = { at = "plain" }

    """

    /// "Every scene starts here, and every scene ends here."
    private static let narration = Narration(source: "audio/take.wav", duration: 4, locale: "en-US", words: [
        .init("Every", 0.1, 0.4), .init("scene", 0.5, 0.9), .init("starts", 1.0, 1.4), .init("here,", 1.5, 1.9, heard: true),
        .init("and", 2.0, 2.2), .init("every", 2.3, 2.5), .init("scene", 2.6, 2.9), .init("ends", 3.0, 3.3), .init("here.", 3.4, 3.8),
    ])

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("narration-lane-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("s.liven")
        try Self.sceneText.write(to: scene, atomically: true, encoding: .utf8)
        try Self.narration.write(to: FolderExport.wordsFile(for: scene))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: SceneFile { get throws { try SceneFile(text: Self.sceneText) } }

    private func lane() throws -> NarrationLane {
        try XCTUnwrap(NarrationLane.read(scene: scene, file: try file))
    }

    /// `edit` made on the scene file, which is saved, and the scene read.
    private func made(_ edit: Edit) throws -> (text: String, drawing: Drawing) {
        var changed = try file
        try edit.make(&changed)
        try changed.text.write(to: scene, atomically: true, encoding: .utf8)
        return (changed.text, try loadDrawing(scene: scene))
    }

    private func beat(_ name: String, in drawing: Drawing) throws -> Double {
        try XCTUnwrap((drawing as? Scene)?.schedule.beats.first { $0.name == name }?.time)
    }

    // MARK: What the lane shows

    func testTheLaneIsTheWordsAtTheirTimesWithEachCuedBeatTiedToItsWord() throws {
        let lane = try lane()
        XCTAssertEqual(lane.words.map(\.text), Self.narration.words.map(\.text))
        XCTAssertEqual(lane.words[3].heard, true)
        XCTAssertEqual(lane.ties, [NarrationLane.Tie(beat: "tail", word: 0, atEnd: true), NarrationLane.Tie(beat: "title", word: 3)])
        // Each tie stands where its beat's marker is on the ruler, `tail` on the end of its word.
        let drawing = try loadDrawing(scene: scene)
        for tie in lane.ties { XCTAssertEqual(lane.time(of: tie), try beat(tie.beat, in: drawing), tie.beat) }
        XCTAssertNil(lane.take, "the take is not beside the scene")
        XCTAssertEqual(lane.targets, Self.narration.words.map(\.start), "a beat snaps to each word's start")
        try FileManager.default.removeItem(at: FolderExport.wordsFile(for: scene))
        XCTAssertNil(NarrationLane.read(scene: scene, file: try file), "no words, no lane")
    }

    /// In a breakdown whose shots add time, the words stand at the video's times, and each shot that starts on a cue
    /// is tied to its word beside the cued beats.
    func testABreakdownsWordsStandAtTheVideosTimesAndItsCuedShotsAreTied() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = package.appendingPathComponent("Examples/breakdown.liven")
        let breakdown = try XCTUnwrap(try loadDrawing(scene: url).breakdown)
        let file = try SceneFile(contentsOf: url)
        let taken = try XCTUnwrap(NarrationLane.read(scene: url, file: file))
        let lane = try XCTUnwrap(NarrationLane.read(scene: url, file: file, map: TakeMap(breakdown)))
        // The words file starts at 0; the title's two and a half seconds put every word that much later.
        XCTAssertEqual(taken.words[0].start, 0)
        XCTAssertEqual(lane.words[0].start, 2.5)
        for (video, take) in zip(lane.words, taken.words) {
            XCTAssertEqual(video.start, take.start + 2.5, accuracy: 1e-9)
            XCTAssertEqual(video.end, take.end + 2.5, accuracy: 1e-9)
        }
        // The last word ends where the end card begins, not after the three seconds it adds.
        XCTAssertEqual(try XCTUnwrap(lane.words.last).end, breakdown.shots[5].start, accuracy: 1e-9)
        XCTAssertEqual(lane.targets, lane.words.map(\.start))
        // The four cued shots, each on the first word of its cue, which is where the shot starts.
        let shots = lane.ties.filter(\.shot)
        XCTAssertEqual(shots.map(\.beat), ["hello", "numbers", "quiet", "back"])
        for tie in shots {
            let shot = try XCTUnwrap(breakdown.shots.first { $0.name == tie.beat })
            XCTAssertEqual(try XCTUnwrap(lane.time(of: tie)), shot.start, accuracy: 1e-9, tie.beat)
        }
        XCTAssertEqual(lane.words[shots[0].word].text, "Every")
        XCTAssertEqual(lane.words[shots[3].word].text, "Back")
        // The three beats' ties stand beside them, unmarked.
        XCTAssertEqual(Set(lane.ties.filter { !$0.shot }.map(\.beat)), ["hundred", "forty", "six"])
        // A word's click puts the playhead on the video's frame, not the take's.
        let narration = try XCTUnwrap(NarrationBlock.read(scene: url, sceneText: file.text).narration)
        let timeline = Timeline(fps: 30, frames: 2000)
        XCTAssertEqual(WordSelection.playhead(onWord: 0, of: narration, in: timeline), 0)
        XCTAssertEqual(WordSelection.playhead(onWord: 0, of: narration, in: timeline, map: TakeMap(breakdown)), 75)
    }

    func testABeatIsOverAWordOnlyWhileThePointerIsOnTheLane() throws {
        let lane = try lane()
        XCTAssertEqual(lane.word(at: 1.2), 2)
        XCTAssertNil(lane.word(at: 1.45), "between two words")
        XCTAssertNil(lane.word(at: 3.9), "past the last")
        XCTAssertEqual(lane.target(at: 1.2, onLane: true), 2)
        XCTAssertNil(lane.target(at: 1.2, onLane: false))
    }

    // MARK: The fewest words that say it once

    func testAQuoteIsTheFewestWordsTheNarrationSaysOnce() throws {
        let lane = try lane()
        XCTAssertEqual(lane.quote(of: 2).map { [$0.cue, $0.on ?? "-"] }, ["starts", "-"], "said once: the word alone")
        XCTAssertEqual(lane.quote(of: 4).map { [$0.cue, $0.on ?? "-"] }, ["and", "-"])
        // "scene" and "every scene" are both said twice; "scene starts" once.
        XCTAssertEqual(lane.quote(of: 1).map { [$0.cue, $0.on ?? "-"] }, ["scene starts", "-"])
        // "here" is said twice and nothing after the last one: the quote reaches back, and `on` names the word.
        XCTAssertEqual(lane.quote(of: 8).map { [$0.cue, $0.on ?? "-"] }, ["ends here", "here"])
        XCTAssertNil(lane.quote(of: 2)?.nth)
    }

    func testWhereNoShortQuoteIsSaidOnceTheWordIsCountedWithNth() throws {
        let go = NarrationLane(words: (0..<6).map { NarrationLane.Word(text: "go", start: Double($0), end: Double($0) + 0.5, heard: false) },
                               ties: [], take: nil)
        let q = try XCTUnwrap(go.quote(of: 4))
        XCTAssertEqual(q.cue, "go")
        XCTAssertNil(q.on)
        XCTAssertEqual(q.nth, 5)
        let dash = NarrationLane(words: [NarrationLane.Word(text: "—", start: 0, end: 1, heard: false)], ties: [], take: nil)
        XCTAssertNil(dash.quote(of: 0))
        XCTAssertThrowsError(try dash.cue("plain", onto: 0, in: file).get())
    }

    /// A hyphenated word is quoted as written, and named by `on` with its parts joined by a hyphen.
    func testAHyphenatedWordIsQuotedAndNamedWhole() throws {
        let texts = ["It", "runs", "on-device,", "and", "it", "runs", "on-device."]
        let lane = NarrationLane(words: texts.enumerated().map { NarrationLane.Word(text: $1, start: Double($0), end: Double($0) + 0.5, heard: false) },
                                 ties: [], take: nil)
        XCTAssertEqual(lane.quote(of: 2).map { [$0.cue, $0.on ?? "-"] }, ["on-device and", "-"])
        XCTAssertEqual(lane.quote(of: 6).map { [$0.cue, $0.on ?? "-"] }, ["and it runs on-device", "on-device"])
    }

    // MARK: What a drop writes

    func testAPlainBeatCarriedOntoAWordIsCuedOnItAndTheSceneTimesItThere() throws {
        let edit = try lane().drop("plain", at: 1.2, onLane: true, in: try file).get()
        XCTAssertEqual(edit.name, "Cue Marker on Word")
        let (text, drawing) = try made(edit)
        XCTAssertTrue(text.contains("plain = { cue = \"starts\" }\n"), text)
        XCTAssertEqual(try beat("plain", in: drawing), 1.0)
    }

    func testACuedBeatCarriedOntoAnotherWordIsCuedAgainKeepingItsEdge() throws {
        let edit = try lane().drop("tail", at: 3.1, onLane: true, in: try file).get()
        XCTAssertEqual(edit.name, "Cue Marker")
        let (text, drawing) = try made(edit)
        XCTAssertTrue(text.contains("tail = { cue = \"ends\", edge = \"end\" }\n"), text)
        XCTAssertEqual(try beat("tail", in: drawing), 3.3, "on the word's end, as its edge says")
        XCTAssertEqual(NarrationLane.read(scene: scene, file: try SceneFile(text: text))?.ties.first { $0.beat == "tail" }?.word, 7)
    }

    func testACuedBeatDroppedOnNoWordStaysAsItWasAndAPlainOneMoves() throws {
        let lane = try lane()
        XCTAssertThrowsError(try lane.drop("title", at: 1.45, onLane: true, in: try file).get(), "between words")
        XCTAssertThrowsError(try lane.drop("title", at: 2.4, onLane: false, in: try file).get(), "on the ruler")
        let moved = try lane.drop("plain", at: 1.45, onLane: true, in: try file).get()
        XCTAssertEqual(moved.name, "Move Marker")
        XCTAssertTrue(try made(moved).text.contains("plain = 1.45\n"))
    }

    func testACuedBeatIsHeldAgainstTheArrowsToo() throws {
        guard case .failure(let refusal) = TimelineBeats.move("title", to: 2, in: try file) else { return XCTFail("a cued beat moved") }
        XCTAssertEqual(refusal.message, "`beats.title` lands on a word of the Sound channel: drag it onto another word")
    }
}
