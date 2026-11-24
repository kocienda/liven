import XCTest
@testable import LivenKit

/// A `draw` with `pen = "hand"` on a text, and the `handwrite` move: each letter's fill shown only under its pen line
/// so far, a finished letter whole, a letter the rules cannot read wiped on, and the refusals.
final class HandwriteTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 6\n" + text, at: url) as? Scene)
    }

    /// Red letters 100 tall, centered in the frame.
    private func word(_ text: String, _ keys: String, font: String = "Helvetica-Bold") -> String {
        "\n[[shape]]\nkind = \"text\"\ntext = \"\(text)\"\nfont = \"\(font)\"\ncolor = \"#ff0000\"\nshadow = false\nat = [200, 150]\nsize = [300, 100]\n\(keys)\n"
    }

    private let hand = "draw = { at = 1, dur = 2, ease = \"linear\", pen = \"hand\" }"

    /// The frame at `t` as RGBA bytes, with a reader of whether a point in the frame is red.
    private func red(_ d: Drawing, _ t: Double) throws -> (Double, Double) -> Bool {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = Double(w) / 400
        return { x, y in
            let i = (Int(y * scale) * w + Int(x * scale)) * 4
            return data[i] > 200 && data[i + 1] < 60 && data[i + 2] < 60
        }
    }

    private func bytes(_ d: Drawing, _ t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    /// The letters of the scene's first shape as written by hand, each with its box in the frame.
    private func letters(_ s: Scene) throws -> [(box: CGRect, letter: Word.HandLetter)] {
        let word = try XCTUnwrap(s.actors[0].shape as? Word)
        return word.handLetters(h: 100).map { ($0.outline.boundingBoxOfPath.offsetBy(dx: 200, dy: 150), $0) }
    }

    /// How many red points of a box's grid there are, by columns from its left.
    private func redColumns(_ at: (Double, Double) -> Bool, _ box: CGRect, columns: Int) -> [Int] {
        (0..<columns).map { c in
            var n = 0
            for r in 0..<40 {
                let x = box.minX + (Double(c) + 0.5) * box.width / Double(columns)
                if at(x, box.minY + (Double(r) + 0.5) * box.height / 40) { n += 1 }
            }
            return n
        }
    }

    func testNothingIsShownAtTheStartAndTheWholeTextAtTheEnd() throws {
        let s = try scene(word("Hi", hand))
        let before = try red(s, 0.5)
        for (box, _) in try letters(s) {
            XCTAssertEqual(redColumns(before, box, columns: 8).reduce(0, +), 0)
        }
        // Finished, it is the text as a draw round its contours leaves it.
        let plain = try scene(word("Hi", "draw = { at = 1, dur = 2 }"))
        XCTAssertEqual(try bytes(s, 3.5), try bytes(plain, 3.5))
    }

    func testAFrameMidwayHoldsAShareOfTheLetters() throws {
        let s = try scene(word("HI", hand))
        let ls = try letters(s)
        XCTAssertEqual(ls.count, 2)
        let total = ls.reduce(0) { $0 + $1.letter.weight }
        // Just after the H is finished: the H is whole, the I barely begun.
        let t = 1 + 2 * (ls[0].letter.weight + 0.02 * ls[1].letter.weight) / total
        let at = try red(s, t)
        XCTAssertTrue(at(ls[0].box.midX, ls[0].box.midY))
        XCTAssertTrue(at(ls[0].box.minX + 4, ls[0].box.maxY - 4))
        XCTAssertFalse(at(ls[1].box.midX, ls[1].box.midY))
        XCTAssertFalse(at(ls[1].box.midX, ls[1].box.maxY - 4))

        // Halfway through the H's first stroke, its left stem drawn downward: the top shows, the bottom does not.
        let first = ls[0].letter.pen.strokes[0]
        let half = 1 + 2 * (first.end / 2) * ls[0].letter.weight / total
        let h = try red(s, half)
        let stem = ls[0].box.minX + 6
        XCTAssertTrue(h(stem, ls[0].box.minY + 8))
        XCTAssertFalse(h(stem, ls[0].box.maxY - 8))
        // The right stem is not begun.
        XCTAssertFalse(h(ls[0].box.maxX - 6, ls[0].box.minY + 8))
    }

    func testALetterTheRulesCannotReadIsWipedOnFromTheLeft() throws {
        // Snell Roundhand's M has more strokes than the rules read as writing.
        let s = try scene(word("M", hand, font: "SnellRoundhand"))
        let ls = try letters(s)
        XCTAssertEqual(ls.count, 1)
        XCTAssertTrue(ls[0].letter.pen.wipe)
        XCTAssertEqual(ls[0].letter.weight, ls[0].letter.outline.boundingBoxOfPath.width, accuracy: 1e-9)
        let columns = redColumns(try red(s, 2), ls[0].box, columns: 10)
        XCTAssertGreaterThan(columns[0...3].reduce(0, +), 0)
        XCTAssertEqual(columns[6...9].reduce(0, +), 0)
    }

    func testPenIsHandAndOnlyOnAText() throws {
        func load(_ text: String) throws { _ = try loadDrawing(text: "size = [400, 300]\nend = 6\n" + text, at: url) }
        XCTAssertThrowsError(try load(word("Hi", "draw = { at = 1, pen = \"brush\" }"))) { error in
            XCTAssertEqual("\(error)", "`shape[0].draw.pen` is `hand`: the letters written as a hand would")
        }
        let rect = "\n[[shape]]\nkind = \"rect\"\nstroke = \"ink\"\nat = [200, 150]\nsize = [100, 100]\ndraw = { at = 1, pen = \"hand\" }\n"
        XCTAssertThrowsError(try load(rect)) { error in
            XCTAssertEqual("\(error)", "`shape[0].draw.pen`: a `rect` has no letters to write by hand; `pen = \"hand\"` is for a `text`")
        }
        XCTAssertThrowsError(try load(word("Hi", "draw = [{ at = 1, pen = \"hand\" }, { at = 3, from = 1, to = 0 }]"))) { error in
            XCTAssertTrue("\(error)".contains("written by hand in every `draw` or in none"), "\(error)")
        }
        // A draw with no pen is today's.
        XCTAssertFalse(try scene(word("Hi", "draw = { at = 1 }")).actors[0].draws[0].hand)
        XCTAssertTrue(try scene(word("Hi", hand)).actors[0].draws[0].hand)
    }

    func testHandwriteIsTheDrawItWrites() throws {
        let a = try scene(word("Hi", "enter = { move = \"handwrite\", at = 1 }"))
        let b = try scene(word("Hi", "draw = { at = 1, dur = 1.6, ease = \"linear\", pen = \"hand\" }"))
        for t in [0.5, 1.3, 1.8, 2.2, 2.5, 4] { XCTAssertEqual(try bytes(a, t), try bytes(b, t), "at \(t)") }
        let item = try XCTUnwrap(a.schedule.items.first)
        XCTAssertEqual(item.acts.map(\.name), ["draw"])
        XCTAssertEqual(item.acts.map { $0.named?.move }, ["handwrite"])
        XCTAssertEqual(item.acts[0].end, 2.6, accuracy: 1e-9)
        let move = try XCTUnwrap(try MotionCatalog(folders: []).move(named: "handwrite"))
        XCTAssertEqual(move.role, .enter)
        XCTAssertEqual(move.act, "draw")
    }
}
