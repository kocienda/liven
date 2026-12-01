import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The shots' heads in the Script: one a shot, at its first word, and a shot with no words before the next one's;
/// and New Shot Here and a head's drop, turned from a character of the script into a word of the narration.
final class ScriptHeadsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("script-heads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("breakdown.liven")
        for name in ["breakdown.liven", "breakdown.txt", "breakdown.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var text: String { get throws { try String(contentsOf: folder.appendingPathComponent("breakdown.txt"), encoding: .utf8) } }
    private var file: SceneFile { get throws { try SceneFile(contentsOf: scene) } }
    private func breakdown() throws -> Breakdown { try XCTUnwrap(try loadDrawing(scene: scene).breakdown) }

    private func place() throws -> ScriptPlace {
        ScriptPlace(places: Narration.scriptPlaces(script: try text), words: Transcribing.present(at: FolderExport.wordsFile(for: scene)),
                    breakdown: try breakdown())
    }

    private func heads() throws -> [ScriptHeads.Head] {
        let breakdown = try breakdown()
        return ScriptHeads.heads(breakdown: breakdown, rows: BreakdownList.rows(of: breakdown), place: try place(),
                                 textLength: (try text as NSString).length)
    }

    func testOneHeadPerShotAtItsFirstWord() throws {
        let breakdown = try breakdown()
        let heads = try heads()
        XCTAssertEqual(heads.map(\.row.name), breakdown.shots.map(\.name))
        let script = try text as NSString
        for (shot, head) in zip(breakdown.shots, heads) where shot.cued {
            // The cue's first word, as the script writes it, at the head's place.
            let cue = try XCTUnwrap((file.value(at: SceneFile.Address([.key("shot"), .key(shot.name), .key("cue")])) as? String))
            let first = try XCTUnwrap(cue.split(separator: " ").first.map(String.init))
            let word = script.substring(with: NSRange(location: head.location, length: (first as NSString).length))
            XCTAssertEqual(Narration.comparable(word), Narration.comparable(first), shot.name)
            XCTAssertFalse(head.beforeNext)
        }
    }

    func testAddedTimeShotStandsBeforeTheNextHead() throws {
        let heads = try heads()
        let title = try XCTUnwrap(heads.first)
        XCTAssertNotNil(title.row.given)
        XCTAssertTrue(title.beforeNext)
        XCTAssertEqual(title.location, 0)
        XCTAssertEqual(heads[1].location, 0)
        let end = try XCTUnwrap(heads.last)
        XCTAssertNotNil(end.row.given)
        XCTAssertTrue(end.beforeNext)
        XCTAssertEqual(end.location, (try text as NSString).length)
    }

    func testNewShotHereCuesTheCaretsWord() throws {
        let place = try place()
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try breakdown()))
        // The caret in the middle of "camera" in "You read it to camera".
        let script = try text as NSString
        let camera = script.range(of: "camera")
        let caret = camera.location + 3
        let word = try XCTUnwrap(ScriptHeads.narrationWord(atCharacter: caret, place: place))
        let holder = try XCTUnwrap(ScriptHeads.shot(holding: word, in: try breakdown()))
        guard case .success(let split) = ScriptHeads.split(atCharacter: caret, place: place, lane: lane, in: try file) else {
            return XCTFail("the split was refused")
        }
        guard case .saved = Editing.perform(split.edit, on: try file) else { return XCTFail("the split was not saved") }
        let after = try breakdown()
        let made = try XCTUnwrap(after.shots.first { $0.name == split.name })
        XCTAssertEqual(made.words?.first, word)
        let k = try XCTUnwrap(after.shots.firstIndex { $0.name == split.name })
        XCTAssertEqual(after.shots[k - 1].name, holder.name)
        // The new head stands at the caret's word.
        let heads = ScriptHeads.heads(breakdown: after, rows: BreakdownList.rows(of: after),
                                      place: ScriptPlace(places: place.places, words: place.narration, breakdown: after),
                                      textLength: script.length)
        XCTAssertEqual(heads.first { $0.row.name == split.name }?.location, camera.location)
    }

    func testNewShotHereOnAShotsFirstWordIsRefused() throws {
        let place = try place()
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try breakdown()))
        let heads = try heads()
        let cued = try XCTUnwrap(heads.first { !$0.beforeNext })
        guard case .failure = ScriptHeads.split(atCharacter: cued.location, place: place, lane: lane, in: try file) else {
            return XCTFail("a split on a shot's first word was made")
        }
    }
}
