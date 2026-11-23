import XCTest
@testable import LivenKit

/// A `text` shape's outline: its letters' contours in reading order, what reads them, the paint keys on text, the
/// `draw` that fills each letter as it is finished, the `type` act on outlined text, and the `write-on` move.
final class TextOutlineTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 6\n" + text, at: url) as? Scene)
    }

    /// Red letters 100 tall in Helvetica's bold, centred in the frame.
    private func word(_ text: String, _ keys: String = "", color: String = "\"#ff0000\"") -> String {
        "\n[[shape]]\nkind = \"text\"\ntext = \"\(text)\"\nfont = \"Helvetica-Bold\"\ncolor = \(color)\nshadow = false\nat = [200, 150]\nsize = [300, 100]\n\(keys)\n"
    }

    /// One pixel's colour as hex at `t`.
    private func pixels(_ d: Drawing, _ t: Double) throws -> (Double, Double) -> String {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = Double(w) / 400
        return { x, y in
            let i = (Int(y * scale) * w + Int(x * scale)) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
    }

    private func bytes(_ d: Drawing, _ t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    /// The glyphs of the scene's first shape, each as its bounds in the frame.
    private func boxes(_ s: Scene, shown: Int? = nil) throws -> [CGRect] {
        let word = try XCTUnwrap(s.actors[0].shape as? Word)
        return word.glyphs(h: 100, shown: shown).map { $0.boundingBoxOfPath.offsetBy(dx: 200, dy: 150) }
    }

    private func subpaths(_ path: CGPath) -> Int {
        var n = 0
        path.applyWithBlock { if $0.pointee.type == .moveToPoint { n += 1 } }
        return n
    }

    func testTheOutlineIsTheLettersContoursInReadingOrder() throws {
        let s = try scene(word("oil"))
        let word = try XCTUnwrap(s.actors[0].shape as? Word)
        let glyphs = word.glyphs(h: 100)
        XCTAssertEqual(glyphs.count, 3)
        // An o is two contours, an i two, an l one; the whole outline runs them a letter at a time.
        XCTAssertEqual(glyphs.map(subpaths), [2, 2, 1])
        let whole = word.outline(w: 300, h: 100)
        XCTAssertEqual(subpaths(whole), 5)
        let boxes = glyphs.map(\.boundingBoxOfPath)
        XCTAssertLessThan(boxes[0].maxX, boxes[1].minX)
        XCTAssertLessThan(boxes[1].maxX, boxes[2].minX)
        var starts: [CGFloat] = []
        whole.applyWithBlock { if $0.pointee.type == .moveToPoint { starts.append($0.pointee.points[0].x) } }
        XCTAssertTrue(boxes[0].insetBy(dx: -1, dy: 0).minX <= starts[0] && starts[1] <= boxes[0].maxX + 1)
        XCTAssertTrue(starts[2] >= boxes[1].minX - 1 && starts[3] <= boxes[1].maxX + 1)
        XCTAssertGreaterThanOrEqual(starts[4], boxes[2].minX - 1)
        // The letters stand where the line of type sets them: centred on the shape's place, the x-height about it.
        let all = whole.boundingBoxOfPath
        XCTAssertEqual(all.midX, 0, accuracy: 4)
        XCTAssertTrue(all.minY < 0 && all.maxY > 0)
        // A space has no contours.
        let spaced = try XCTUnwrap(try scene(self.word("l l")).actors[0].shape as? Word)
        XCTAssertEqual(spaced.glyphs(h: 100).count, 2)
    }

    func testTextWithAColourAloneIsSetAsALineOfTypeAndAStrokeOrAGradientPaintsItsOutline() throws {
        let plain = try scene(word("ll"))
        let ground = try pixels(try scene(""), 0)
        let box = try boxes(plain)[0]
        let inside = (x: Double(box.midX), y: Double(box.midY)), beside = (x: Double(box.minX) - 5, y: Double(box.midY))
        XCTAssertEqual(try pixels(plain, 0)(inside.x, inside.y), "#ff0000")
        XCTAssertEqual(try pixels(plain, 0)(beside.x, beside.y), ground(beside.x, beside.y))
        // A stroke stands on the outline, half of it outside the letter.
        let stroked = try pixels(try scene(word("ll", "stroke = \"#00ff00\"\nstroke_width = 14\njoin = \"miter\"")), 0)
        XCTAssertEqual(stroked(beside.x, beside.y), "#00ff00")
        XCTAssertEqual(stroked(inside.x, inside.y), "#00ff00", "an l's stem is narrower than the stroke")
        // The outline alone, in the style's ink, where the fill is turned off.
        let hollow = try pixels(try scene(word("ll", "fill = false\nstroke_width = 2")), 0)
        XCTAssertEqual(hollow(inside.x, inside.y), ground(inside.x, inside.y))
        // A gradient spans the shape's box.
        let graded = try pixels(try scene(word("ll", color: "{ from = \"#0000ff\", to = \"#0000ff\" }")), 0)
        XCTAssertEqual(graded(inside.x, inside.y), "#0000ff")
        XCTAssertEqual(graded(beside.x, beside.y), ground(beside.x, beside.y))
    }

    func testADrawWritesTheLettersOnAndFillsEachWhenItsContoursAreWhole() throws {
        // Two sticks of the same length: the first is whole at half the draw.
        let s = try scene(word("ll", "draw = { at = 1, dur = 2, ease = \"linear\" }"))
        let ground = try pixels(try scene(""), 0)
        let boxes = try boxes(s)
        let first = (x: Double(boxes[0].midX), y: Double(boxes[0].midY)), second = (x: Double(boxes[1].midX), y: Double(boxes[1].midY))
        func at(_ t: Double) throws -> (String, String) {
            let p = try pixels(s, t)
            return (p(first.x, first.y), p(second.x, second.y))
        }
        let g = (ground(first.x, first.y), ground(second.x, second.y))
        XCTAssertTrue(try at(0.5) == g, "nothing of it before its draw")
        XCTAssertTrue(try at(1.8) == g, "the pen runs round the first letter, which is not yet filled")
        XCTAssertTrue(try at(2.1) == ("#ff0000", g.1), "the first letter fills when its outline is whole")
        XCTAssertTrue(try at(2.9) == ("#ff0000", g.1))
        XCTAssertTrue(try at(3.0) == ("#ff0000", "#ff0000"))
        // The pen shows on the letter being written and not on one that is finished.
        XCTAssertNotEqual(try bytes(s, 1.2), try bytes(s, 0.5), "the pen has left the first letter's start")
        // Once written it is the outline filled, and stays so: no frame changes as the draw ends.
        XCTAssertEqual(try bytes(s, 3.0), try bytes(s, 5))
        let outside = (x: Double(boxes[1].maxX) + 3, y: Double(boxes[1].midY))
        XCTAssertEqual(try pixels(s, 5)(outside.x, outside.y), ground(outside.x, outside.y), "no pen is left round a finished letter")
        // With a stroke of its own the stroke is what is drawn, and it stays.
        let stroked = try scene(word("ll", "stroke = \"#00ff00\"\nstroke_width = 6\ndraw = { at = 1, dur = 2, ease = \"linear\" }"))
        let near = (x: Double(boxes[1].maxX) + 1, y: Double(boxes[1].midY))
        XCTAssertEqual(try pixels(stroked, 1.8)(near.x, near.y), ground(near.x, near.y))
        XCTAssertEqual(try pixels(stroked, 5)(near.x, near.y), "#00ff00")
        XCTAssertEqual(try pixels(stroked, 2.1)(first.x, first.y), "#ff0000")
    }

    func testTextTypesOnWithAnOutline() throws {
        let s = try scene(word("ll", "id = \"word\"\nstroke = \"#00ff00\"\nstroke_width = 4\ntype = { at = 1, cps = 1 }"))
        let ground = try pixels(try scene(""), 0)
        let boxes = try boxes(s)
        let first = (x: Double(boxes[0].midX), y: Double(boxes[0].midY)), second = (x: Double(boxes[1].midX), y: Double(boxes[1].midY))
        XCTAssertEqual(try pixels(s, 0.5)(first.x, first.y), ground(first.x, first.y))
        XCTAssertEqual(try pixels(s, 1.5)(first.x, first.y), "#ff0000")
        XCTAssertEqual(try pixels(s, 1.5)(second.x, second.y), ground(second.x, second.y))
        XCTAssertEqual(try pixels(s, 2.5)(second.x, second.y), "#ff0000")
        // The letter shown stands where it will in the whole line, and the outline others read is of what shows.
        XCTAssertEqual(try self.boxes(s, shown: 1)[0].midX, boxes[0].midX, accuracy: 0.01)
        XCTAssertEqual(subpaths(try XCTUnwrap(s.frameOutline(0, 1.5)).path), 1)
        XCTAssertEqual(subpaths(try XCTUnwrap(s.frameOutline(0, 2.5)).path), 2)
    }

    func testAClipAnOpAndAnAlongMayNameText() throws {
        let cover = "\n[[shape]]\nkind = \"rect\"\ncolor = \"#0000ff\"\nradius = 0\nshadow = false\nat = [200, 150]\nsize = [400, 300]\nclip = \"word\"\n"
        let s = try scene(word("ll", "id = \"word\"\nhide = true") + cover)
        let ground = try pixels(try scene(""), 0)
        let box = try boxes(s)[0]
        let p = try pixels(s, 0)
        XCTAssertEqual(p(Double(box.midX), Double(box.midY)), "#0000ff")
        XCTAssertEqual(p(Double(box.minX) - 5, Double(box.midY)), ground(Double(box.minX) - 5, Double(box.midY)))
        XCTAssertNoThrow(try scene(word("ll", "id = \"word\"") + "\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\nat = [200, 150]\nsize = [40, 40]\n"
            + "\n[[shape]]\nkind = \"path\"\nop = \"subtract\"\nof = [\"word\", \"dot\"]\ncolor = \"#00ff00\"\n"))
        XCTAssertNoThrow(try scene(word("ll", "id = \"word\"") + "\n[[shape]]\nkind = \"disc\"\nat = [200, 150]\nsize = [20, 20]\nmove = { at = 1, dur = 2, along = \"word\" }\n"))
    }

    func testWriteOnIsTheDrawItWrites() throws {
        let a = try scene(word("ll", "enter = { move = \"write-on\", at = 1 }"))
        let b = try scene(word("ll", "draw = { at = 1, dur = 1.2, from = 0, to = 1, ease = \"linear\" }"))
        for t in [0.5, 1.3, 1.7, 2.0, 2.3, 4] { XCTAssertEqual(try bytes(a, t), try bytes(b, t), "at \(t)") }
        let item = try XCTUnwrap(a.schedule.items.first)
        XCTAssertEqual(item.acts.map(\.name), ["draw"])
        XCTAssertEqual(item.acts.map { $0.named?.move }, ["write-on"])
        XCTAssertEqual(item.acts.map(\.end), [2.2])
        let move = try XCTUnwrap(try MotionCatalog(folders: []).move(named: "write-on"))
        XCTAssertEqual(move.role, .enter)
        XCTAssertEqual(move.act, "draw")
        XCTAssertTrue(MotionCatalog.builtIn.contains { $0.name == "write-on" })
    }

    // MARK: case

    /// The glyphs' bounds of a text, set with `keys`.
    private func outlines(_ text: String, _ keys: String = "") throws -> [CGRect] {
        try boxes(try scene(word(text, keys)))
    }

    func testCaseSetsTheLettersWithoutChangingTheText() throws {
        let s = try scene(word("hello World", "case = \"upper\""))
        let shape = try XCTUnwrap(s.actors[0].shape as? Word)
        XCTAssertEqual(shape.text, "HELLO WORLD")
        XCTAssertEqual(shape.asWritten, "hello World")
        XCTAssertEqual(try outlines("hello World", "case = \"upper\""), try outlines("HELLO WORLD"))
        XCTAssertEqual(try outlines("Hello WORLD", "case = \"lower\""), try outlines("hello world"))
        XCTAssertEqual(try outlines("hello wORLD it's 2nd-rate", "case = \"title\""), try outlines("Hello WORLD It's 2nd-Rate"))
        XCTAssertNotEqual(try outlines("hello"), try outlines("hello", "case = \"upper\""))
        // A colour alone is set as a line of type, and that line is cased too.
        let typed = try scene(word("ab", "case = \"upper\"")), capitals = try scene(word("AB"))
        XCTAssertEqual(try bytes(typed, 1), try bytes(capitals, 1))
    }

    func testCaseIsOneOfThreeWords() throws {
        XCTAssertThrowsError(try loadDrawing(text: "size = [400, 300]\nend = 6\n" + word("ab", "case = \"small\""), at: url)) { error in
            XCTAssertEqual("\(error)", "`shape[0].case` is one of upper, lower, title")
        }
    }

    func testTypeCountsTheCasedCharacters() throws {
        // `ß` is two capitals, so the upper-cased line has three characters to type, each of one contour.
        let s = try scene(word("ßl", "case = \"upper\"\nstroke = \"#00ff00\"\ntype = { at = 1, cps = 1 }"))
        let shape = try XCTUnwrap(s.actors[0].shape as? Word)
        XCTAssertEqual(shape.characters, 3)
        XCTAssertEqual(subpaths(try XCTUnwrap(s.frameOutline(0, 2.5)).path), 2)
        XCTAssertEqual(subpaths(try XCTUnwrap(s.frameOutline(0, 3.5)).path), 3)
    }
}
