import CoreGraphics
import LivenAppCore
import LivenKit
import XCTest

/// File ▸ Export Storyboard…: the name it offers, the sheet it saves of the scene as edited, and what it refuses.
final class ExportStoryboardTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scene: URL { package.appendingPathComponent("Examples/breakdown.liven") }

    func bytes(_ image: CGImage) -> Data? { image.dataProvider?.data as Data? }

    func testItOffersTheNameTheCommandWrites() {
        XCTAssertEqual(ExportStoryboard.fileName(scene: "breakdown"), "breakdown.storyboard.png")
        XCTAssertEqual(ExportStoryboard.title, "Export Storyboard…")
    }

    func testItSavesTheEnginesSheetOfTheSceneAsEdited() throws {
        let text = try String(contentsOf: scene, encoding: .utf8)
        let sheet = try ExportStoryboard.sheet(text: text, at: scene, options: OpenOptions())
        // The very sheet `liven storyboard` draws: the scene read leniently with the cards on, under the same title.
        let drawing = try loadDrawing(scene: scene, lenient: true, cards: true)
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let command = try drawing.storyboardSheet(title: StoryboardSheet.title(file: "breakdown.liven", storyboard: storyboard, until: drawing.until))
        XCTAssertEqual(sheet.width, command.width)
        XCTAssertEqual(sheet.height, command.height)
        XCTAssertEqual(bytes(sheet), bytes(command))
        // The text in hand is what is drawn, not the file on disk.
        let edited = text.replacingOccurrences(of: "note = \"The end card\"", with: "note = \"The last card of all, which says goodbye\"")
        XCTAssertNotEqual(edited, text)
        XCTAssertNotEqual(bytes(try ExportStoryboard.sheet(text: edited, at: scene, options: OpenOptions())), bytes(sheet))
    }

    func testItRefusesABrokenShotWithItsReason() throws {
        let text = try String(contentsOf: scene, encoding: .utf8)
        let broken = text.replacingOccurrences(of: "cue = \"a thought worth stopping\"", with: "cue = \"a thought nobody says\"")
        XCTAssertNotEqual(broken, text)
        XCTAssertThrowsError(try ExportStoryboard.sheet(text: broken, at: scene, options: OpenOptions())) { error in
            XCTAssertTrue("\(error)".contains("`shot.quiet.cue` quotes \"a thought nobody says\""), "\(error)")
        }
    }

    func testItRefusesASceneWithNoBreakdown() throws {
        let hello = package.appendingPathComponent("Examples/hello.toml")
        XCTAssertThrowsError(try ExportStoryboard.sheet(text: try String(contentsOf: hello, encoding: .utf8), at: hello, options: OpenOptions())) { error in
            XCTAssertTrue("\(error)".contains("has no breakdown, so no storyboard"), "\(error)")
        }
    }

    func testItWritesAPNG() throws {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("storyboard-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: out) }
        try ExportStoryboard.write(text: try String(contentsOf: scene, encoding: .utf8), at: scene, options: OpenOptions(), to: out)
        let data = try Data(contentsOf: out)
        XCTAssertEqual(Array(data.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }
}
