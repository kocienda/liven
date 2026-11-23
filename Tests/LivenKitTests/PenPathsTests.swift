import XCTest
@testable import LivenKit

/// A text written by hand: its pen path in the guides, and Convert to Pen Path, which writes that path into the scene
/// as a hidden `path` the text traces, behind the licence gate Convert to Paths sits behind.
final class PenPathsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private let head = "size = [400, 300]\nend = 4\n\n[[shape]]\nkind = \"rect\"\ncolor = \"#202020\"\nat = [200, 150]\nsize = [380, 280]\n"

    private func word(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"text\"\ntext = \"Hit\"\nfont = \"Helvetica-Bold\"\ncolor = \"#ff0000\"\nshadow = false\nat = [200, 150]\nsize = [300, 100]\n\(keys)\n"
    }

    private let hand = "draw = { at = 1, dur = 2, ease = \"linear\", pen = \"hand\" }"

    private func scene(_ text: String) throws -> Scene { try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene) }

    /// The text at `shape[1]` converted with every font allowed, whatever this Mac's files say.
    private func converted(_ text: String, embedding: FontEmbedding = .installable) throws -> (pen: PenPaths, file: SceneFile) {
        var file = try SceneFile(text: text)
        let pen = try PenPaths("shape[1]", in: file, drawing: try scene(text), embedding: { _ in embedding })
        try pen.apply(to: &file)
        return (pen, file)
    }

    /// Which points of a grid over the frame are red at `t`.
    private func reds(_ d: Drawing, _ t: Double) throws -> [Bool] {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var out: [Bool] = []
        for y in stride(from: 0, to: h, by: 2) {
            for x in stride(from: 0, to: w, by: 2) {
                let i = (y * w + x) * 4
                out.append(data[i] > 160 && data[i + 1] < 90)
            }
        }
        return out
    }

    func testTheGuidesHoldAHandwrittenTextsPenPathInTheFrame() throws {
        let s = try scene(head + word(hand))
        let guides = s.guides(at: 2)
        XCTAssertEqual(guides.pens.count, 1)
        let pen = guides.pens[0]
        XCTAssertEqual(pen.address, "shape[1]")
        // H's two stems and bar, i's stem and dot, t's stem and bar.
        XCTAssertEqual(pen.strokes.count, 7)
        let all = pen.strokes.flatMap { $0 }
        let box = all.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        // Over the letters, which stand about the text's place, 100 tall.
        XCTAssertEqual(box.midX, 200, accuracy: 40)
        XCTAssertGreaterThan(box.height, 60)
        XCTAssertLessThan(box.height, 110)
        // The first stroke, the H's left stem, runs downward in the frame, whose y runs down.
        XCTAssertLessThan(pen.strokes[0].first!.y, pen.strokes[0].last!.y)
        XCTAssertEqual(s.penPath("shape[1]", at: 2), pen.strokes)
        XCTAssertTrue(s.writesByHand("shape[1]"))
        // A text drawn on round its contours, and a rect, have none.
        XCTAssertTrue(try scene(head + word("draw = { at = 1 }")).guides(at: 2).pens.isEmpty)
        XCTAssertNil(s.penPath("shape[0]", at: 2))
        XCTAssertFalse(s.writesByHand("shape[0]"))
        // Drawn over the frame, in the guides' colour.
        let with = try s.image(at: 2, scale: 1, ground: true, guides: true)
        let without = try s.image(at: 2, scale: 1, ground: true)
        XCTAssertNotEqual(with.dataProvider?.data as Data?, without.dataProvider?.data as Data?)
    }

    func testTheConvertedSceneIsTheLiveOneAtTheStartAndTheEnd() throws {
        let live = head + word(hand)
        let (pen, file) = try converted(live)
        XCTAssertEqual(pen.id, "hit-pen")
        XCTAssertEqual(pen.strokes, 7)
        XCTAssertEqual(pen.wiped, 0)
        XCTAssertEqual(pen.text, "shape[2]")
        XCTAssertEqual(pen.report, "Wrote the pen path of `Hit` as the hidden path `hit-pen`: 7 strokes; the text now traces it.")
        let shapes = try XCTUnwrap(file.value(at: "shape") as? [[String: Any]])
        XCTAssertEqual(shapes.map { $0["kind"] as? String }, ["rect", "path", "text"])
        let path = shapes[1], text = shapes[2]
        XCTAssertEqual(path["id"] as? String, "hit-pen")
        XCTAssertEqual(path["hide"] as? Bool, true)
        XCTAssertEqual(path["at"] as? [Int], [200, 150])
        XCTAssertEqual((path["draw"] as? [String: Any])?["ease"] as? String, "linear")
        XCTAssertNil(text["draw"])
        XCTAssertEqual(text["trace"] as? String, "hit-pen")
        XCTAssertNotNil(text["trace_width"])

        let before = try scene(live), after = try scene(file.text)
        // Nothing is shown before the draw, live or converted.
        XCTAssertEqual(try reds(before, 0.5).filter { $0 }.count, 0)
        XCTAssertEqual(try reds(after, 0.5).filter { $0 }.count, 0)
        // After it, the converted text is every letter whole: the text as it draws with no draw at all, byte for
        // byte, so no part of a letter is left outside the pen's line.
        let plain = try scene(head + word(""))
        XCTAssertEqual(try after.image(at: 3.5, panels: []).dataProvider?.data as Data?, try plain.image(at: 3.5, panels: []).dataProvider?.data as Data?)
        // Live, the letters are set from their outlines, which a text with no draw is not, so their edges fall a
        // shade apart; the letters are the same.
        let a = try reds(before, 3.5).filter { $0 }.count, b = try reds(after, 3.5).filter { $0 }.count
        XCTAssertGreaterThan(b, 100)
        XCTAssertEqual(Double(a), Double(b), accuracy: Double(b) * 0.05)
        // Midway, the converted text shows a part of its letters, as the live one does.
        let mid = try reds(after, 2).filter { $0 }.count
        XCTAssertGreaterThan(mid, 0)
        XCTAssertLessThan(mid, try reds(after, 3.5).filter { $0 }.count)
    }

    func testHandwriteIsConvertedAndItsMoveTakenOffTheText() throws {
        let (_, file) = try converted(head + word("enter = { move = \"handwrite\", at = 0.5 }\nid = \"title\""))
        let shapes = try XCTUnwrap(file.value(at: "shape") as? [[String: Any]])
        XCTAssertEqual(shapes[1]["id"] as? String, "title-pen")
        let draw = try XCTUnwrap(shapes[1]["draw"] as? [String: Any])
        XCTAssertEqual(draw["at"] as? Double, 0.5)
        XCTAssertEqual(draw["dur"] as? Double, 1.6)
        XCTAssertNil(shapes[2]["enter"])
        XCTAssertNoThrow(try scene(file.text))
    }

    func testARestrictedFontIsRefusedWithTheSameWordsAndTheSceneIsUnchanged() throws {
        let live = head + word(hand)
        let file = try SceneFile(text: live)
        for (embedding, why) in [(FontEmbedding.restricted, "Restricted License"), (.previewAndPrint, "Preview & Print"), (.bitmapOnly, "only its bitmaps")] {
            XCTAssertThrowsError(try PenPaths("shape[1]", in: file, drawing: try scene(live), embedding: { _ in embedding })) { error in
                let message = "\(error)"
                XCTAssertTrue(message.hasPrefix("Convert to Pen Path is refused for the font Helvetica Bold (`Helvetica-Bold`): its file "), message)
                XCTAssertTrue(message.contains(why), message)
                XCTAssertTrue(message.hasSuffix("The text draws, draws on, writes by hand and traces as it is; what is refused is writing the font's outlines, or a line worked out from them, into the scene"), message)
            }
        }
        XCTAssertEqual(file.text, live)
        // Drawing by hand is never gated.
        XCTAssertNoThrow(try scene(live).image(at: 2, scale: 0.5, ground: true))
    }

    func testOnlyATextWrittenByHandIsConverted() throws {
        func refusal(_ text: String, _ address: SceneFile.Address = "shape[1]") -> String {
            do {
                _ = try PenPaths(address, in: try SceneFile(text: text), drawing: try scene(text), embedding: { _ in .installable })
                return ""
            } catch { return "\(error)" }
        }
        XCTAssertEqual(refusal(head + word("draw = { at = 1 }")), "`shape[1]` is not written by hand: Convert to Pen Path takes a `text` whose `draw` has `pen = \"hand\"`, or `enter = \"handwrite\"`")
        XCTAssertEqual(refusal(head + word(hand), "shape[0]"), "`shape[0]` is a `rect`: Convert to Pen Path takes a `text`")
        let traced = head + word(hand + "\ntrace = \"line\"") + "\n[[shape]]\nkind = \"path\"\nid = \"line\"\nd = \"M 0 0 L 10 10\"\nstroke = \"ink\"\nsize = [10, 10]\nat = [10, 10]\n"
        XCTAssertTrue(refusal(traced).contains("already traces `line`"), refusal(traced))
    }
}
