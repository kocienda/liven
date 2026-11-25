import CoreText
import LivenAppCore
import LivenKit
import XCTest

/// Convert to Paths: which selection it takes, the one edit it saves, and the undo that puts the text back.
final class OutliningTests: XCTestCase {
    var folder: URL!
    var url: URL!

    let text = "size = [800, 300]\nend = 3\n\n[template.label]\nkind = \"text\"\nsize = [500, 60]\n\n[[shape]]\nkind = \"rect\"\nat = [400, 150]\nsize = [600, 200]\n\n# The title.\n[[shape]]\nkind = \"text\"\nid = \"title\"\ntext = \"Hi it\"\nfont = \"Helvetica-Bold\"\nat = [400, 150]\nsize = [500, 120]\nappear = { at = 0.2 }\n\n[[shape]]\nlike = \"label\"\ntext = \"under\"\nfont = \"Helvetica-Bold\"\nat = [400, 250]\n"

    override func setUpWithError() throws {
        // The gate reads this Mac's own Helvetica: where its file restricts it, there is nothing to convert here.
        if let why = FontEmbedding(font: CTFontCreateWithName("Helvetica-Bold" as CFString, 12, nil)).refusal { throw XCTSkip("this Mac's Helvetica Bold: \(why)") }
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-outlining-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("card.liven")
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    func draws(_ file: SceneFile) throws { _ = try SceneLoad.draw(file, with: OpenOptions()).get() }

    func testTheCommandTakesOneSelectedText() throws {
        let file = try SceneFile(contentsOf: url)
        XCTAssertEqual(Outlining.name, "Convert to Paths")
        XCTAssertEqual(Outlining.text(["shape[1]"], in: file), "shape[1]")
        XCTAssertEqual(Outlining.text(["shape[2]"], in: file), "shape[2]", "a text by its template")
        XCTAssertNil(Outlining.text(["shape[0]"], in: file))
        XCTAssertNil(Outlining.text(["shape[1]", "shape[2]"], in: file))
        XCTAssertNil(Outlining.text([], in: file))
        XCTAssertNil(Outlining.text(["template.label"], in: file))
    }

    func testConvertingIsOneSavedEditAndUndoPutsTheTextBack() throws {
        let held = try SceneFile(contentsOf: url)
        let drawing = try SceneLoad.draw(held, with: OpenOptions()).get().drawing
        let (edit, group, report) = try Outlining.convert("shape[1]", in: held, drawing: drawing)
        XCTAssertEqual(edit.name, "Convert to Paths")
        XCTAssertEqual(group, "group.title")
        XCTAssertEqual(report, "Converted `Hi it` to the group `title`: 4 paths, one a glyph.")
        guard case .saved(let file, let step) = Editing.perform(edit, on: held, check: draws) else { return XCTFail("not saved") }
        let disk = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(disk, file.text)
        XCTAssertTrue(disk.hasSuffix("\n# The title.\n[group.title]\nat = [400, 150]\nappear = { at = 0.2 }\n"), disk)
        let kinds = try XCTUnwrap(file.value(at: "shape") as? [[String: Any]]).map { $0["kind"] as? String ?? $0["like"] as? String }
        XCTAssertEqual(kinds, ["rect", "path", "path", "path", "path", "label"])
        XCTAssertEqual(step.name, "Convert to Paths")
        // One step back is the text, character for character.
        guard case .saved(let undone, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(undone.text, text)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), text)
    }

    func testATextWhoseLineRunsByFormulaIsRefusedAsTheEngineRefusesIt() throws {
        let counting = "size = [800, 300]\nend = 3\n\n[[shape]]\nkind = \"text\"\nid = \"count\"\ntext = \"0\"\nat = [400, 150]\nsize = 120\nframe = { text = \"= floor(t * 10)\" }\n"
        try counting.write(to: url, atomically: true, encoding: .utf8)
        let held = try SceneFile(contentsOf: url)
        let drawing = try SceneLoad.draw(held, with: OpenOptions()).get().drawing
        XCTAssertEqual(Outlining.text(["shape[0]"], in: held), "shape[0]", "the command takes it, and the engine says why it is refused")
        XCTAssertThrowsError(try Outlining.convert("shape[0]", in: held, drawing: drawing)) { error in
            XCTAssertEqual("\(error)", "`shape[0]` sets its line again in each frame by its `frame.text`: Convert to Paths writes the letters of one fixed line, and this text has none")
        }
        XCTAssertThrowsError(try Outlining.convertToPen("shape[0]", in: held, drawing: drawing)) { error in
            XCTAssertEqual("\(error)", "`shape[0]` sets its line again in each frame by its `frame.text`: \(Outlining.penName) writes the letters of one fixed line, and this text has none")
        }
    }

    func testATextByItsTemplateIsConvertedWithTheTemplatesKeys() throws {
        let held = try SceneFile(contentsOf: url)
        let drawing = try SceneLoad.draw(held, with: OpenOptions()).get().drawing
        let (edit, group, _) = try Outlining.convert("shape[2]", in: held, drawing: drawing)
        XCTAssertEqual(group, "group.under")
        guard case .saved(let file, _) = Editing.perform(edit, on: held, check: draws) else { return XCTFail("not saved") }
        XCTAssertTrue(file.text.hasSuffix("\n[group.under]\nat = [400, 250]\n"), file.text)
        XCTAssertEqual((file.value(at: "shape") as? [[String: Any]])?.count, 7)
    }

    // MARK: Convert to Pen Path

    func testConvertToPenPathTakesOneTextWrittenByHandAndOneUndoPutsItBack() throws {
        let hand = text.replacingOccurrences(of: "appear = { at = 0.2 }", with: "enter = { move = \"handwrite\", at = 0.2 }")
        try hand.write(to: url, atomically: true, encoding: .utf8)
        let held = try SceneFile(contentsOf: url)
        let drawing = try SceneLoad.draw(held, with: OpenOptions()).get().drawing
        XCTAssertEqual(Outlining.penName, "Convert to Pen Path")
        XCTAssertEqual(Outlining.handText(["shape[1]"], in: held, drawing: drawing), "shape[1]")
        XCTAssertNil(Outlining.handText(["shape[2]"], in: held, drawing: drawing), "a text not written by hand")
        XCTAssertNil(Outlining.handText(["shape[0]"], in: held, drawing: drawing))
        XCTAssertNil(Outlining.handText(["shape[1]", "shape[2]"], in: held, drawing: drawing))

        let (edit, kept, report) = try Outlining.convertToPen("shape[1]", in: held, drawing: drawing)
        XCTAssertEqual(edit.name, "Convert to Pen Path")
        XCTAssertEqual(kept, "shape[2]")
        XCTAssertTrue(report.hasPrefix("Wrote the pen path of `Hi it` as the hidden path `title-pen`: "), report)
        guard case .saved(let file, let step) = Editing.perform(edit, on: held, check: draws) else { return XCTFail("not saved") }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), file.text)
        let shapes = try XCTUnwrap(file.value(at: "shape") as? [[String: Any]])
        XCTAssertEqual(shapes.map { $0["kind"] as? String ?? $0["like"] as? String }, ["rect", "path", "text", "label"])
        XCTAssertEqual(shapes[2]["trace"] as? String, "title-pen")
        XCTAssertNil(shapes[2]["enter"])
        // One step back is the text as it was, character for character.
        guard case .saved(let undone, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(undone.text, hand)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), hand)
    }
}
