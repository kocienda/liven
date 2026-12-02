import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// New Shot: when it is offered, where its toolbar item goes in an arrangement saved before it, and the first shot it
/// makes in a movie with none, with a second cut at the caret's word past the first.
final class NewShotTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("new-shot-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("narration.liven")
        for name in ["narration.txt", "narration.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
        // The example's narration with no sprites of its own, as a movie is before it is broken down into shots.
        try "size = [1080, 1080]\nfps = 30\n\n[narration]\nscript = \"narration.txt\"\nrate = 150\n"
            .write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var text: String { get throws { try String(contentsOf: folder.appendingPathComponent("narration.txt"), encoding: .utf8) } }
    private var file: SceneFile { get throws { try SceneFile(contentsOf: scene) } }

    private func place() throws -> ScriptPlace {
        ScriptPlace(places: Narration.scriptPlaces(script: try text), words: Transcribing.present(at: FolderExport.wordsFile(for: scene)),
                    breakdown: nil)
    }

    private func newShot(at caret: Int) throws -> (edit: Edit, name: String) {
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(nil))
        XCTAssertNotNil(lane)
        return try ScriptHeads.newShot(atCharacter: caret, place: try place(), lane: lane, hasWords: true, in: try file).get()
    }

    func testOfferedInTheScriptWithoutABreakdownAndElsewhereOnlyWithOne() {
        XCTAssertTrue(NewShot.enabled(inScript: true, reads: true, hasFile: true, isCastMember: false, hasBreakdown: false))
        XCTAssertTrue(NewShot.enabled(inScript: true, reads: true, hasFile: true, isCastMember: false, hasBreakdown: true))
        XCTAssertFalse(NewShot.enabled(inScript: false, reads: true, hasFile: true, isCastMember: false, hasBreakdown: false))
        XCTAssertTrue(NewShot.enabled(inScript: false, reads: true, hasFile: true, isCastMember: false, hasBreakdown: true))
        // Never in a movie that does not read, with no file, or in a cast member's window.
        XCTAssertFalse(NewShot.enabled(inScript: true, reads: false, hasFile: true, isCastMember: false, hasBreakdown: true))
        XCTAssertFalse(NewShot.enabled(inScript: true, reads: true, hasFile: false, isCastMember: false, hasBreakdown: true))
        XCTAssertFalse(NewShot.enabled(inScript: true, reads: true, hasFile: true, isCastMember: true, hasBreakdown: true))
    }

    func testTheToolbarItemIsPutOnceIntoASavedArrangementAfterInsertsItems() {
        let insert = ["liven.shape", "liven.text", "liven.castMember"]
        let saved = ["liven.sidebar", "liven.play", "NSToolbarFlexibleSpaceItem", "liven.shape", "liven.text", "NSToolbarFlexibleSpaceItem", "liven.inspector"]
        XCTAssertEqual(NewShot.insertion(saved: saved, item: "liven.newShot", after: insert, offered: false), 5)
        // Once offered, a user who took it out is not overruled.
        XCTAssertNil(NewShot.insertion(saved: saved, item: "liven.newShot", after: insert, offered: true))
        // No saved arrangement: the default set holds it.
        XCTAssertNil(NewShot.insertion(saved: nil, item: "liven.newShot", after: insert, offered: false))
        // An arrangement that holds it already.
        XCTAssertNil(NewShot.insertion(saved: saved + ["liven.newShot"], item: "liven.newShot", after: insert, offered: false))
        // None of Insert's items kept: at the end.
        XCTAssertEqual(NewShot.insertion(saved: ["liven.sidebar"], item: "liven.newShot", after: insert, offered: false), 1)
    }

    func testInAMovieWithNoShotsTheFirstIsMadeAtTheStart() throws {
        let made = try newShot(at: 0)
        guard case .saved(_, let step) = Editing.perform(made.edit, on: try file) else { return XCTFail("not saved") }
        XCTAssertEqual(step.name, NewShot.title)
        let breakdown = try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
        XCTAssertEqual(breakdown.shots.map(\.name), [made.name])
        XCTAssertEqual(breakdown.shots.first?.start, 0)
    }

    func testPastTheFirstWordASecondShotIsCutAtTheCaretAndNamed() throws {
        let script = try text as NSString
        let says = script.range(of: "scene says")
        let place = try place()
        let word = try XCTUnwrap(ScriptHeads.narrationWord(atCharacter: says.location + 2, place: place))
        let made = try newShot(at: says.location + 2)
        let before = try String(contentsOf: scene, encoding: .utf8)
        guard case .saved(_, let step) = Editing.perform(made.edit, on: try file) else { return XCTFail("not saved") }
        // One undo step takes both shots out.
        XCTAssertEqual(step.before, before)
        let breakdown = try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
        XCTAssertEqual(breakdown.shots.count, 2)
        XCTAssertEqual(breakdown.shots.last?.name, made.name)
        XCTAssertEqual(breakdown.shots.first?.start, 0)
        XCTAssertEqual(breakdown.shots.last?.words?.first, word)
        XCTAssertEqual(breakdown.shots.first?.words?.first, 0)
    }

    func testASelectionInAMovieWithNoShotsMakesTheFirstAndCarvesFromIt() throws {
        let script = try text as NSString
        let selection = script.range(of: "The scene says")
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(nil))
        let made = try ScriptHeads.newShot(over: selection, place: try place(), lane: lane, hasWords: true, in: try file).get()
        guard case .saved = Editing.perform(made.edit, on: try file) else { return XCTFail("not saved") }
        let breakdown = try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
        XCTAssertEqual(breakdown.shots.count, 3)
        let carved = try XCTUnwrap(breakdown.shots.first { $0.name == made.name })
        XCTAssertEqual(breakdown.shots[1].name, made.name)
        // The first shot is `camera`, as Add Shot makes it, so the words carved from it are `full`.
        XCTAssertEqual(breakdown.shots[0].kind, .camera)
        XCTAssertEqual(carved.kind, .scene)
        XCTAssertEqual(breakdown.shots[2].kind, .camera)
        XCTAssertEqual(carved.words?.count, 3)
    }
}
