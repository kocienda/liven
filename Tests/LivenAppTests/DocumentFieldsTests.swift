import LivenAppCore
import LivenKit
import XCTest

/// What the inspector's Document pane writes, against the text of real scenes before and after.
final class DocumentFieldsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func hello() throws -> String {
        try String(contentsOf: package.appendingPathComponent("Examples/hello.toml"), encoding: .utf8)
    }

    /// The edit made on `text`, as the edit path makes it before it saves.
    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    func testEachFieldIsNamedForUndo() {
        XCTAssertEqual(DocumentFields.canvas(width: 1, height: 1).name, "Canvas Size")
        XCTAssertEqual(DocumentFields.frameRate(30).name, "Frame Rate")
        XCTAssertEqual(DocumentFields.end("4").name, "End")
    }

    func testCanvasWritesOnlyTheSize() throws {
        let original = try hello()
        let after = try made(DocumentFields.canvas(width: 960, height: 1080), on: original)
        XCTAssertEqual(after, original.replacingOccurrences(of: "size = [1080, 1920]\nfps = 30", with: "size = [960, 1080]\nfps = 30"))
        XCTAssertNotEqual(after, original)
        // A file that relied on the default gains the key.
        XCTAssertEqual(try made(DocumentFields.canvas(width: 540, height: 1080), on: "fps = 30\n"), "fps = 30\nsize = [540, 1080]\n")
    }

    func testFrameRateWritesOnlyFpsWithinItsRange() throws {
        let original = try hello()
        XCTAssertEqual(try made(DocumentFields.frameRate(60), on: original),
                       original.replacingOccurrences(of: "size = [1080, 1920]\nfps = 30", with: "size = [1080, 1920]\nfps = 60"))
        XCTAssertEqual(try made(DocumentFields.frameRate(30), on: original), original)
        XCTAssertEqual(try made(DocumentFields.frameRate(500), on: "size = [960, 1080]\nfps = 30\n"), "size = [960, 1080]\nfps = 120\n")
        XCTAssertEqual(try made(DocumentFields.frameRate(0), on: "size = [960, 1080]\nfps = 30\n"), "size = [960, 1080]\nfps = 1\n")
        XCTAssertEqual(try made(DocumentFields.frameRate(24), on: "size = [960, 1080]\n"), "size = [960, 1080]\nfps = 24\n")
    }

    func testEndWritesANumberOrABeatAndEmptiedRemovesTheKey() throws {
        let original = try hello()
        XCTAssertEqual(DocumentFields.end(in: try SceneFile(text: original)), "4.2")
        XCTAssertEqual(try made(DocumentFields.end("5"), on: original), original.replacingOccurrences(of: "\nend = 4.2\n", with: "\nend = 5\n"))
        XCTAssertEqual(try made(DocumentFields.end(" 4.75 "), on: original), original.replacingOccurrences(of: "\nend = 4.2\n", with: "\nend = 4.75\n"))
        XCTAssertEqual(try made(DocumentFields.end("out+0.7"), on: original), original.replacingOccurrences(of: "\nend = 4.2\n", with: "\nend = \"out+0.7\"\n"))
        XCTAssertEqual(try made(DocumentFields.end("4.2"), on: original), original)
        XCTAssertEqual(try made(DocumentFields.end(""), on: original), original.replacingOccurrences(of: "\nend = 4.2\n", with: "\n"))

        // File ▸ New's scene says no end: the field is empty, typing adds the key, and emptying it again changes nothing.
        let new = SceneText.new(width: 960, height: 1080)
        XCTAssertEqual(DocumentFields.end(in: try SceneFile(text: new)), "")
        XCTAssertEqual(try made(DocumentFields.end("4"), on: new), "size = [960, 1080]\nfps = 30\nend = 4\n")
        XCTAssertEqual(try made(DocumentFields.end("  "), on: new), new)
    }

    func testATimeIsANumberOnlyWhenItIsDigits() {
        XCTAssertEqual(TimeText.value("0.18") as? Double, 0.18)
        XCTAssertEqual(TimeText.value("-1") as? Double, -1)
        XCTAssertEqual(TimeText.value("snap") as? String, "snap")
        XCTAssertEqual(TimeText.value("snap+0.3") as? String, "snap+0.3")
        XCTAssertEqual(TimeText.value("inf") as? String, "inf")
        XCTAssertEqual(TimeText.value("0x10") as? String, "0x10")
        XCTAssertEqual(TimeText.text(4), "4")
        XCTAssertEqual(TimeText.text(4.0), "4")
        XCTAssertEqual(TimeText.text(0.1333333), "0.133")
        XCTAssertEqual(TimeText.text("snap+0.3"), "snap+0.3")
        XCTAssertEqual(TimeText.text(nil), "")
        XCTAssertEqual(TimeText.text(true), "")
    }

    func testTheLengthAndTheStyleAreSaidInWords() throws {
        let scene = try SceneLoad.load(package.appendingPathComponent("Examples/hello.toml")).get()
        XCTAssertEqual(DocumentFields.length(until: scene.drawing.until, frames: scene.drawing.frames), "4.2 s · 127 frames")
        XCTAssertEqual(DocumentFields.length(until: 0, frames: 1), "0 s · 1 frame")
        XCTAssertEqual(DocumentFields.style(scene.drawing.env.style), "tug · built-in")
    }

    func testASceneTheAppCannotWriteSaysWhy() throws {
        let scene = try SceneLoad.load(package.appendingPathComponent("Examples/hello.toml")).get()
        XCTAssertNil(DocumentFields.unwritable(file: scene.file, drawing: scene.drawing, failure: nil))
        XCTAssertEqual(DocumentFields.unwritable(file: scene.file, drawing: scene.drawing, failure: "TOML, line 3"),
                       "The file does not read as it stands. Fix it in the text to change it here.")
        XCTAssertEqual(DocumentFields.unwritable(file: nil, drawing: scene.drawing, failure: nil), "A .json scene is shown and not changed here.")
        XCTAssertEqual(DocumentFields.unwritable(file: nil, drawing: nil, failure: "no such file"), "The scene did not open, so there is nothing to change.")
    }
}
