import LivenAppCore
import LivenKit
import XCTest

/// The Arrange pane's "In Each Frame": a thing's `frame` formulas listed in the pane's order, and what typing in one
/// writes, saved without touching the rest of the file whether `frame` is written inline or as dotted keys.
final class FramingTests: XCTestCase {
    let head = "size = [1000, 1000]\nfps = 30\nend = 3\n\n[template.dot]\nkind = \"disc\"\nsize = 20\nframe = { opacity = \"= 0.5\" }\n\n"
    var inline: String { head + "[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = 20\nframe = { tilt = \"= t * 90\", at = \"= pose + [t, 0]\" }\n\n[[shape]]\nlike = \"dot\"\nat = [300, 300]\n" }
    var dotted: String { head + "[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = 20\nframe.at = \"= pose + [t, 0]\"\nframe.tilt = \"= t * 90\"\n\n[[shape]]\nlike = \"dot\"\nat = [300, 300]\n" }

    /// `text` with the edit typing `typed` for `key` on `address` makes, checked to still draw.
    func typed(_ typed: String, _ key: String, on address: SceneFile.Address = "shape[0]", in text: String) throws -> SceneFile {
        var file = try SceneFile(text: text)
        try Framing.set(key, typed: typed, of: address).get().make(&file)
        _ = try loadDrawing(text: file.text, at: URL(fileURLWithPath: "/tmp/framing.liven"))
        return file
    }

    func testTheKeysAndTheirWords() {
        XCTAssertEqual(Framing.keys(group: false), ["at", "size", "tilt", "opacity"])
        XCTAssertEqual(Framing.keys(group: true), ["at", "tilt", "opacity"])
        XCTAssertEqual(Framing.keys(group: false).map(Framing.label), ["Position", "Size", "Angle", "Opacity"])
    }

    func testTheFormulasAreListedInOrderAndFromATemplate() throws {
        for text in [inline, dotted] {
            let file = try SceneFile(text: text)
            XCTAssertEqual(Framing.formulas(of: "shape[0]", file: file).map(\.key), ["at", "tilt"])
            XCTAssertEqual(Framing.formulas(of: "shape[0]", file: file).map(\.text), ["= pose + [t, 0]", "= t * 90"])
            XCTAssertEqual(Framing.formulas(of: "shape[1]", file: file).map(\.key), ["opacity"])
            XCTAssertEqual(Framing.formulas(of: "shape[1]", file: file).map(\.text), ["= 0.5"])
        }
    }

    /// A shape's own `frame` and its template's are merged by the scene key by key, so the pane lists both.
    func testAShapesOwnFormulaAndItsTemplatesAreListedTogether() throws {
        let text = head + "[[shape]]\nlike = \"dot\"\nat = [300, 300]\nframe = { at = \"= pose + [t, 0]\" }\n"
        let file = try SceneFile(text: text)
        XCTAssertEqual(Framing.formulas(of: "shape[0]", file: file).map(\.key), ["at", "opacity"])
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: URL(fileURLWithPath: "/tmp/framing.liven")) as? Scene)
        XCTAssertEqual(scene.schedule.items.first?.framed, ["at", "opacity"])
    }

    func testAFormulaTypedIsWrittenAndNothingElse() throws {
        for (text, was, now) in [(inline, "at = \"= pose + [t, 0]\"", "at = \"= pose + [t * 2, 0]\""),
                                 (dotted, "frame.at = \"= pose + [t, 0]\"", "frame.at = \"= pose + [t * 2, 0]\"")] {
            let file = try typed("= pose + [t * 2, 0]", "at", in: text)
            XCTAssertEqual(file.text, text.replacingOccurrences(of: was, with: now))
        }
        // A shape with no `frame` of its own is given one, written on it and not on its template.
        let given = try typed("= 0.25", "opacity", on: "shape[1]", in: inline)
        XCTAssertEqual(given.value(at: "shape[1].frame.opacity") as? String, "= 0.25")
        XCTAssertEqual(given.value(at: "template.dot.frame.opacity") as? String, "= 0.5")
    }

    func testEmptyTextRemovesTheKeyAndAnEmptiedFrame() throws {
        for text in [inline, dotted] {
            let one = try typed("", "tilt", in: text)
            XCTAssertNil(one.value(at: "shape[0].frame.tilt"))
            XCTAssertEqual(one.value(at: "shape[0].frame.at") as? String, "= pose + [t, 0]")
            let none = try typed("", "at", in: one.text)
            XCTAssertNil(none.value(at: "shape[0].frame"))
            XCTAssertEqual(none.text, text.components(separatedBy: "\n").filter { !$0.hasPrefix("frame") || $0.contains("opacity") }.joined(separator: "\n"))
        }
    }

    func testTextThatIsNoFormulaIsRefused() {
        guard case .failure(let r) = Framing.set("at", typed: "12", of: "shape[0]") else { return XCTFail("not refused") }
        XCTAssertEqual(r.message, "`12`: a formula read in each frame starts with `=`")
        guard case .failure(let s) = Framing.set("at", typed: "= [1,", of: "shape[0]") else { return XCTFail("not refused") }
        XCTAssertTrue(s.message.hasPrefix("`= [1,` is not a formula"), s.message)
    }
}
