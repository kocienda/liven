import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The words selected in the block and the lane, beside the canvas's selection, and the narration carried by Save As…
/// and templates.
final class WordSelectionTests: XCTestCase {
    private static let narration = Narration(source: "audio/take.wav", duration: 3, locale: "en-US", words: [
        .init("Every", 0.1, 0.4), .init("scene", 0.5, 0.9), .init("starts", 1.0, 1.4), .init("here.", 1.5, 1.9),
    ])

    // MARK: Selecting

    func testAClickTakesOneWordAndShiftOrADragReachesFromIt() {
        var words = WordSelection()
        XCTAssertNil(words.range)
        words.press(2, shift: false)
        XCTAssertEqual(words.range, 2...2)
        words.press(0, shift: true)
        XCTAssertEqual(words.range, 0...2, "reaching back from the first word pressed")
        XCTAssertEqual(words.phrase(in: Self.narration), "Every scene starts")
        words.press(1, shift: false)
        words.drag(to: 3)
        XCTAssertEqual(words.range, 1...3)
        words.drag(to: 0)
        XCTAssertEqual(words.range, 0...1, "a drag reaches either way from where it began")
        var fresh = WordSelection()
        fresh.press(3, shift: true)
        XCTAssertEqual(fresh.range, 3...3, "Shift with nothing selected starts the selection")
    }

    func testTheWordsAndTheCanvasAreSelectedSideBySide() {
        var canvas = Selection([SceneFile.Address([.key("shape"), .index(0)])])
        var words = WordSelection()
        words.press(1, shift: false)
        canvas.choose(SceneFile.Address([.key("shape"), .index(1)]), at: nil, shift: true)
        XCTAssertEqual(canvas.addresses.count, 2)
        XCTAssertEqual(words.range, 1...1, "choosing on the canvas leaves the words selected")
    }

    func testASelectionOutlivesACorrectionThatKeepsItsWords() {
        var words = WordSelection()
        words.press(1, shift: false)
        words.drag(to: 2)
        words.resolve(count: 4)
        XCTAssertEqual(words.range, 1...2)
        words.resolve(count: 3)
        XCTAssertEqual(words.range, 1...2, "its last word is still there")
        words.resolve(count: 2)
        XCTAssertTrue(words.isEmpty, "a word it held was taken out")
    }

    func testAClickOnAWordPutsThePlayheadOnItsStart() {
        let timeline = Timeline(fps: 30, frames: 90)
        XCTAssertEqual(WordSelection.playhead(onWord: 0, of: Self.narration, in: timeline), 3)
        XCTAssertEqual(WordSelection.playhead(onWord: 2, of: Self.narration, in: timeline), 30)
        XCTAssertEqual(WordSelection.playhead(onWord: 3, of: Self.narration, in: Timeline(fps: 30, frames: 40)), 39, "held to the scene's last frame")
        XCTAssertNil(WordSelection.playhead(onWord: 4, of: Self.narration, in: timeline))
    }

    // MARK: Carrying the narration

    private var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("word-selection-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: scratch) }

    private func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    /// A scene that names a take and a script, with its words heard in the take.
    private func narratedScene() throws -> URL {
        let project = scratch.appendingPathComponent("project")
        let scene = project.appendingPathComponent("talk.liven")
        try write(Data("size = [200, 100]\nend = 3\n\n[narration]\naudio = \"audio/take.wav\"\nscript = \"talk.script.md\"\n".utf8), to: scene)
        try write(Data("RIFF-not-really".utf8), to: project.appendingPathComponent("audio/take.wav"))
        try write(Data("Every scene starts here.\n".utf8), to: project.appendingPathComponent("talk.script.md"))
        try Self.narration.write(to: FolderExport.wordsFile(for: scene))
        return scene
    }

    func testSaveAsCarriesTheWordsTheTakeAndTheScript() throws {
        let scene = try narratedScene()
        let to = scratch.appendingPathComponent("saved/copy.liven")
        let copy = try TemplateCopy.saveAs(scene, to: to, styles: nil)
        XCTAssertEqual(Set(copy.files.map { $0.to.path(percentEncoded: false) }),
                       Set(["copy.words.json", "audio/take.wav", "talk.script.md"].map { scratch.appendingPathComponent("saved/\($0)").path(percentEncoded: false) }))
        XCTAssertEqual(copy.left, [])
        try copy.perform()
        let block = NarrationBlock.read(scene: to, sceneText: try String(contentsOf: to, encoding: .utf8))
        XCTAssertEqual(block.take?.lastPathComponent, "take.wav", "the copy plays its own take")
        XCTAssertEqual(block.narration?.words.count, 4)
    }

    func testATemplateCarriesTheNarrationBothWays() throws {
        let scene = try narratedScene()
        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        try library.saveTemplate(of: scene, named: "Talk", styles: nil).perform()
        let templates = library.folder(.templates)
        for name in ["Talk.words.json", "audio/take.wav", "talk.script.md"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: templates.appendingPathComponent(name).path), name)
        }
        let made = scratch.appendingPathComponent("elsewhere/new.liven")
        try library.newScene(from: templates.appendingPathComponent("Talk.liven"), at: made).perform()
        for name in ["new.words.json", "audio/take.wav", "talk.script.md"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("elsewhere/\(name)").path), name)
        }
    }

    func testANarrationFileThatIsNotThereIsSaidNotCarried() throws {
        let scene = try narratedScene()
        try FileManager.default.removeItem(at: scratch.appendingPathComponent("project/talk.script.md"))
        let copy = try TemplateCopy.saveAs(scene, to: scratch.appendingPathComponent("saved/copy.liven"), styles: nil)
        XCTAssertEqual(copy.left, ["talk.script.md is not there"])
    }
}
