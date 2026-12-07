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
        // `z` was appended to the keys after these lists were written, and `glow` after it, so they end each one; a line's ends after it.
        XCTAssertEqual(Framing.keys(group: true), ["at", "tilt", "opacity", "scale", "skew", "z", "depth"])
        XCTAssertEqual(Framing.keys(group: false, kind: "rect"), ["at", "size", "tilt", "opacity", "scale", "skew", "color", "stroke", "stroke_width", "radius", "draw", "z", "depth", "glow"])
        XCTAssertEqual(Framing.keys(group: false, kind: "text").map(Framing.label), ["Position", "Size", "Angle", "Opacity", "Scale", "Skew", "Color", "Stroke", "Stroke Width", "Drawn", "Text", "Depth", "Depth in World", "Glow"])
        XCTAssertEqual(Framing.keys(group: false, kind: "line"), ["at", "size", "tilt", "opacity", "scale", "skew", "stroke", "stroke_width", "draw", "z", "from", "to", "depth", "glow"])
        XCTAssertEqual(Framing.keys(group: false, kind: "limb").suffix(6).map(Framing.label), ["From", "To", "Width", "Swell", "Depth in World", "Glow"])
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

    /// The new keys are listed for the kinds that take them, a template's kind among them, each with its value now.
    func testTheNewKeysAreListedWithTheirValues() throws {
        let text = head + "[template.label]\nkind = \"text\"\nsize = 40\n\n[[shape]]\nkind = \"rect\"\nat = [100, 100]\nsize = 40\nframe = { radius = \"= t * 4\", color = '= \"red\"', scale = \"= 1 + t\" }\n\n[[shape]]\nlike = \"label\"\ntext = \"0\"\nat = [300, 300]\nframe = { text = \"= floor(t)\" }\n"
        let file = try SceneFile(text: text)
        XCTAssertEqual(Framing.formulas(of: "shape[0]", file: file).map(\.key), ["scale", "color", "radius"])
        XCTAssertEqual(Framing.formulas(of: "shape[1]", file: file).map(\.key), ["text"], "the text's kind is its template's")
        let drawing = try loadDrawing(text: text, at: URL(fileURLWithPath: "/tmp/framing.liven"))
        XCTAssertEqual(Framing.now("radius", of: "shape[0]", drawing: drawing, at: 1, failure: nil), .value("4"))
        XCTAssertEqual(Framing.now("color", of: "shape[0]", drawing: drawing, at: 1, failure: nil), .value("'red'"))
        XCTAssertEqual(Framing.now("text", of: "shape[1]", drawing: drawing, at: 2.5, failure: nil), .value("'2'"))
        let typed = try typed("= t * 2", "radius", in: text)
        XCTAssertEqual(typed.value(at: "shape[0].frame.radius") as? String, "= t * 2")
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

    // MARK: The values now

    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Each formula shows the value its run holds at the playhead's frame, as `liven trace` writes it; a thing with
    /// no formula for a key, or no such thing, shows nothing.
    func testAFormulaShowsItsValueNow() throws {
        let drawing = try loadDrawing(text: dotted, at: URL(fileURLWithPath: "/tmp/framing.liven"))
        XCTAssertEqual(Framing.now("at", of: "shape[0]", drawing: drawing, at: 1.5, failure: nil), .value("[101.5, 100]"))
        XCTAssertEqual(Framing.now("tilt", of: "shape[0]", drawing: drawing, at: 1.5, failure: nil), .value("135"))
        XCTAssertEqual(Framing.now("tilt", of: "shape[0]", drawing: drawing, at: 0.01, failure: nil), .value("0"), "the frame at or before the playhead")
        XCTAssertEqual(Framing.now("opacity", of: "shape[1]", drawing: drawing, at: 1, failure: nil), .value("0.5"), "a template's formula")
        XCTAssertNil(Framing.now("at", of: "shape[9]", drawing: drawing, at: 1, failure: nil))
        XCTAssertNil(Framing.now("at", of: "shape[0]", drawing: nil, at: 1, failure: nil))
        XCTAssertEqual(Framing.text(.point(1.234, -0.001)), "[1.23, 0]")
        XCTAssertEqual(Framing.text(.word("blue")), "'blue'", "a word is shown in quotes, as `liven bingo --eval` prints it")
    }

    /// A formula that breaks the scene shows the message `liven check` prints for it, and every other row shows
    /// nothing, since the drawing is no longer the file's.
    func testABrokenFormulaShowsCheckMessage() throws {
        let broken = dotted.replacingOccurrences(of: "frame.tilt = \"= t * 90\"", with: "frame.tilt = \"= t * \"")
        var failure = ""
        do {
            _ = try loadDrawing(text: broken, at: URL(fileURLWithPath: "/tmp/framing.liven"))
            XCTFail("the broken formula read")
        } catch {
            failure = "\(error)"
        }
        XCTAssertTrue(failure.hasPrefix("`shape[0].frame.tilt`"), failure)
        let drawing = try loadDrawing(text: dotted, at: URL(fileURLWithPath: "/tmp/framing.liven"))
        XCTAssertEqual(Framing.now("tilt", of: "shape[0]", drawing: drawing, at: 1, failure: failure), .broken(failure))
        XCTAssertNil(Framing.now("at", of: "shape[0]", drawing: drawing, at: 1, failure: failure))
        XCTAssertNil(Framing.now("opacity", of: "shape[1]", drawing: drawing, at: 1, failure: failure))
        XCTAssertNil(Framing.now("tilt", of: "shape[10]", drawing: drawing, at: 1, failure: "`shape[1].frame.tilt`: no"), "`shape[1]` is not `shape[10]`")
    }

    /// A simulated thing shows its place, its velocity and its states now, in that order and those words; one not
    /// yet baked shows a dash; one not simulated shows none.
    func testASimulatedThingShowsItsPlaceVelocityAndStates() throws {
        let bounce = try loadDrawing(scene: package.appendingPathComponent("Examples/bounce.liven"))
        let ball = Framing.simulated("shape[2]", drawing: bounce, at: 1, failure: nil)
        XCTAssertEqual(ball.map(\.label), ["Place", "Velocity"])
        XCTAssertEqual(ball.map(\.text), ["[150, 425.49]", "[0, -391.25]"], "the first copy, ball-1")
        XCTAssertTrue(Framing.simulated("shape[1]", drawing: bounce, at: 1, failure: nil).isEmpty, "the paddle moves by its acts")
        XCTAssertTrue(Framing.simulated("shape[2]", drawing: bounce, at: 1, failure: "`shape[2]`: no").isEmpty)

        let ticking = "size = [400, 400]\nfps = 30\nend = 2\n\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\nat = [200, 100]\nsize = 20\nphysics = { from = 0.5, gravity = [0, 0], state = { ticks = 0 }, step = { ticks = \"= ticks + 1\" } }\n"
        let baked = try loadDrawing(text: ticking, at: URL(fileURLWithPath: "/tmp/framing.liven"))
        let dot = Framing.simulated("shape[0]", drawing: baked, at: 1, failure: nil)
        XCTAssertEqual(dot.map(\.label), ["Place", "Velocity", "ticks"])
        XCTAssertEqual(dot.map(\.text), ["[200, 100]", "[0, 0]", "60"])
        let unbaked = try loadDrawing(text: ticking, at: URL(fileURLWithPath: "/tmp/framing.liven"), bake: .later)
        XCTAssertEqual(Framing.simulated("shape[0]", drawing: unbaked, at: 1, failure: nil).map(\.text), ["—", "—", "—"])
    }
}
