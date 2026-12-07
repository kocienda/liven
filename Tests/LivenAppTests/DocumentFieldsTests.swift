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
        XCTAssertEqual(DocumentFields.canvas(width: 1, height: 1).name, "Stage Size")
        XCTAssertEqual(DocumentFields.frameRate(FrameRates.standard[4]).name, "Tempo")
        XCTAssertEqual(DocumentFields.end("4").name, "End")
        XCTAssertEqual(DocumentFields.shutter(0.5).name, "Shutter")
        XCTAssertEqual(DocumentFields.samples(4).name, "Samples")
    }

    func testCanvasWritesOnlyTheSize() throws {
        let original = try hello()
        let after = try made(DocumentFields.canvas(width: 960, height: 1080), on: original)
        XCTAssertEqual(after, original.replacingOccurrences(of: "size = [1080, 1920]\nfps = 30", with: "size = [960, 1080]\nfps = 30"))
        XCTAssertNotEqual(after, original)
        // A file that relied on the default gains the key.
        XCTAssertEqual(try made(DocumentFields.canvas(width: 540, height: 1080), on: "fps = 30\n"), "fps = 30\nsize = [540, 1080]\n")
    }

    /// The rate item titled `title`, of the standard ones.
    private func rate(_ title: String) throws -> FrameRate {
        try XCTUnwrap(FrameRates.standard.first { $0.title == title })
    }

    func testTheFrameRatesAreTheStandardOnesSlowestFirst() {
        XCTAssertEqual(FrameRates.standard.map(\.title), ["23.976 fps", "24 fps", "25 fps", "29.97 fps", "30 fps", "50 fps", "59.94 fps", "60 fps"])
        XCTAssertFalse(FrameRates.standard.contains { $0.isFiles })
    }

    func testAStandardRateShowsAsItselfAmongTheStandardOnes() {
        for (fps, title) in [(30.0, "30 fps"), (24, "24 fps"), (29.97, "29.97 fps"), (23.976, "23.976 fps"), (59.94, "59.94 fps")] {
            let items = FrameRates.items(for: fps)
            XCTAssertEqual(items, FrameRates.standard, "\(fps)")
            XCTAssertEqual(items[FrameRates.chosen(for: fps, in: items)].title, title)
        }
    }

    func testAFilesOddRateIsOneMoreItemAtTheEndMarkedAsTheFiles() {
        for (fps, title) in [(12.5, "12.5 fps (this file's)"), (120, "120 fps (this file's)"), (29.9, "29.9 fps (this file's)")] {
            let items = FrameRates.items(for: fps)
            XCTAssertEqual(Array(items.dropLast()), FrameRates.standard)
            XCTAssertEqual(items.last, FrameRate(title: title, fps: fps, isFiles: true))
            XCTAssertEqual(FrameRates.chosen(for: fps, in: items), items.count - 1)
        }
    }

    func testChoosingARateWritesOnlyFpsAsAWholeNumberOrNTSCsDecimal() throws {
        let original = try hello()
        XCTAssertEqual(try made(DocumentFields.frameRate(try rate("60 fps")), on: original),
                       original.replacingOccurrences(of: "size = [1080, 1920]\nfps = 30", with: "size = [1080, 1920]\nfps = 60"))
        XCTAssertEqual(try made(DocumentFields.frameRate(try rate("30 fps")), on: original), original)
        for (title, written) in [("23.976 fps", "23.976"), ("29.97 fps", "29.97"), ("59.94 fps", "59.94"), ("25 fps", "25")] {
            XCTAssertEqual(try made(DocumentFields.frameRate(try rate(title)), on: "size = [960, 1080]\nfps = 30\n"), "size = [960, 1080]\nfps = \(written)\n")
        }
        XCTAssertEqual(try made(DocumentFields.frameRate(try rate("24 fps")), on: "size = [960, 1080]\n"), "size = [960, 1080]\nfps = 24\n")
        // The file's own rate is what the file already says: choosing it writes nothing.
        let odd = "size = [960, 1080]\nfps = 12.5\n"
        XCTAssertEqual(try made(DocumentFields.frameRate(try XCTUnwrap(FrameRates.items(for: 12.5).last)), on: odd), odd)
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

    func testTheShutterAndItsSamplesWriteTheirKeysAndTheDefaultsRemoveThem() throws {
        let new = SceneText.new(width: 960, height: 1080)
        let open = try made(DocumentFields.shutter(0.5), on: new)
        XCTAssertEqual(open, new + "shutter = 0.5\n")
        XCTAssertEqual(try made(DocumentFields.shutter(0), on: open), new, "0 takes the key away")
        XCTAssertEqual(try made(DocumentFields.shutter(1.7), on: new), new + "shutter = 1\n", "held to 1")
        let four = try made(DocumentFields.samples(4), on: open)
        XCTAssertEqual(four, open + "samples = 4\n")
        XCTAssertEqual(try made(DocumentFields.samples(8), on: four), open, "8, the default, takes the key away")
        XCTAssertEqual(try made(DocumentFields.samples(99), on: open), open + "samples = 32\n", "held to 32")
        XCTAssertTrue(DocumentFields.shutterNote.contains("The Stage plays one picture a frame"))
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
        XCTAssertEqual(DocumentFields.unwritable(file: nil, drawing: scene.drawing, failure: nil), "A .json movie is shown and not changed here.")
        XCTAssertEqual(DocumentFields.unwritable(file: nil, drawing: nil, failure: "no such file"), "The movie did not open, so there is nothing to change.")
        XCTAssertEqual(DocumentFields.unwritable(file: nil, drawing: nil, failure: nil, opening: true), "The movie is opening.")
        // A pile's Document pane writes its size, rate and style as a scene's does.
        let pile = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids/short-layout.toml")
        let loaded = try SceneLoad.load(pile, lenient: true).get()
        XCTAssertNotNil(loaded.drawing.pileSchedule)
        XCTAssertNil(DocumentFields.unwritable(file: loaded.file, drawing: loaded.drawing, failure: nil))
    }
}
