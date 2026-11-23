import XCTest
@testable import LivenKit

/// The `draw` act: a stroke revealed along its outline's length and taken back, the fill left alone; the `draw-on`
/// and `draw-off` moves that write one; its bars in the schedule; and what it refuses.
final class DrawTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url) as? Scene)
    }

    /// One pixel's colour as hex at `t`.
    private func pixels(_ d: Drawing, _ t: Double) throws -> (Int, Int) -> String {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        return { x, y in
            let i = ((y * scale) * w + x * scale) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
    }

    private func bytes(_ d: Drawing, _ t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    /// A line across the middle, from x 100 to 300 at y 150, stroked green, 10 wide with square-cut ends.
    private func line(_ acts: String) -> String {
        "\n[[shape]]\nkind = \"path\"\nd = \"M 0 50 L 200 50\"\nstroke = \"#00ff00\"\nstroke_width = 10\ncap = \"butt\"\nat = [200, 150]\nsize = [200, 100]\nshadow = false\n\(acts)\n"
    }

    func testADrawRevealsTheStrokeFromItsStartAndAnEraseTakesItBack() throws {
        let s = try scene(line("draw = [{ at = 1, dur = 1, ease = \"linear\" }, { at = 3, dur = 1, from = 1, to = 0, ease = \"linear\" }]"))
        let ground = try pixels(try scene(""), 0)
        let green = "#00ff00"
        // Before the first draw, which reveals from 0, none of it.
        let before = try pixels(s, 0.5)
        XCTAssertEqual(before(110, 150), ground(110, 150))
        // Halfway, the first half: its drawn end at x 200.
        let middle = try pixels(s, 1.5)
        XCTAssertEqual(middle(150, 150), green)
        XCTAssertEqual(middle(195, 150), green)
        XCTAssertEqual(middle(205, 150), ground(205, 150))
        XCTAssertEqual(middle(250, 150), ground(250, 150))
        // At its end and after, all of it, and the very frame of the line with no draw.
        let after = try pixels(s, 2.5)
        XCTAssertEqual(after(290, 150), green)
        XCTAssertEqual(try bytes(s, 2.5), try bytes(try scene(line("")), 2.5))
        // Halfway through the erase its end is back at x 200; after it, nothing.
        let erasing = try pixels(s, 3.5)
        XCTAssertEqual(erasing(150, 150), green)
        XCTAssertEqual(erasing(250, 150), ground(250, 150))
        let gone = try pixels(s, 4.5)
        XCTAssertEqual(gone(150, 150), ground(150, 150))
    }

    func testAFirstDrawThatStartsPartWayHoldsAtItsFromBefore() throws {
        let s = try scene(line("draw = { at = 1, dur = 1, from = 0.5, to = 1 }"))
        let ground = try pixels(try scene(""), 0)
        let before = try pixels(s, 0.5)
        XCTAssertEqual(before(150, 150), "#00ff00")
        XCTAssertEqual(before(250, 150), ground(250, 150))
    }

    func testTheFillIsLeftAloneAndARectsOutlineDrawsOn() throws {
        let rect = "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#ff0000\"\nstroke = \"#00ff00\"\nstroke_width = 10\nat = [200, 150]\nsize = [200, 100]\nshadow = false\n"
        let s = try scene(rect + "draw = { at = 1, dur = 1 }\n")
        let ground = try pixels(try scene(""), 0)
        let before = try pixels(s, 0.5)
        XCTAssertEqual(before(200, 150), "#ff0000")
        XCTAssertEqual(before(98, 150), ground(98, 150))
        XCTAssertEqual(try bytes(s, 2.5), try bytes(try scene(rect), 2.5))
    }

    func testDrawOnAndDrawOffAreTheDrawsTheyWrite() throws {
        for (use, written) in [("enter = { move = \"draw-on\", at = 1 }", "draw = { at = 1, dur = 0.8, from = 0, to = 1, ease = \"in-out-cubic\" }"),
                               ("leave = { move = \"draw-off\", at = 2 }", "draw = { at = 2, dur = 0.6, from = 1, to = 0, ease = \"in-out-cubic\" }")] {
            let a = try scene(line(use)), b = try scene(line(written))
            for t in [0.5, 1.2, 1.5, 2.2, 2.4, 3] { XCTAssertEqual(try bytes(a, t), try bytes(b, t), "\(use) at \(t)") }
        }
    }

    func testADrawsBarsAreScheduledAndAnEraseOfAStrokeAloneIsItsLeaving() throws {
        let s = try scene(line("enter = \"draw-on\"\ndraw = [{ at = 2, dur = 0.5, from = 1, to = 0.5 }, { at = 3, dur = 1, from = 0.5, to = 0 }]"))
        let item = try XCTUnwrap(s.schedule.items.first)
        XCTAssertEqual(item.acts.map(\.name), ["draw", "draw", "draw"])
        XCTAssertEqual(item.acts.map(\.start), [2, 3, 0])
        XCTAssertEqual(item.acts.map(\.end), [2.5, 4, 0.8])
        XCTAssertEqual(item.acts.map(\.address), ["shape[0].draw[0]", "shape[0].draw[1]", "shape[0].enter"])
        XCTAssertEqual(item.acts.map { $0.named?.move }, [nil, nil, "draw-on"])
        XCTAssertEqual(item.leaves, 4)
        // With a fill, what is left is the fill: it stays.
        let filled = try scene(line("color = \"#ff0000\"\nleave = { move = \"draw-off\", at = 1 }"))
        XCTAssertEqual(filled.schedule.items.first?.leaves, .infinity)
        XCTAssertTrue(s.summary.contains { $0.hasSuffix("erases 2.00, erases 3.00, draws 0.00") }, "\(s.summary)")
    }

    func testWhatADrawRefuses() {
        func message(_ text: String) -> String {
            do { _ = try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message("\n[[shape]]\nkind = \"symbol\"\nname = \"star.fill\"\nat = [200, 150]\nsize = 40\ndraw = { at = 1 }\n"),
                       "`shape[0].draw`: a `symbol` has no outline to draw; a `path`, a `rect`, a `disc` and a `text` have one")
        XCTAssertEqual(message("\n[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\nenter = \"draw-on\"\n"),
                       "`shape[0].enter` draws the stroke, and this `rect` has none: give it `stroke`, or `fill = false` for its outline in `ink`")
        XCTAssertEqual(message(line("draw = { at = 1, to = 1.5 }")), "`shape[0].draw.to` is a share of the outline's length, from 0 at its start to 1 at its end")
        XCTAssertEqual(message(line("draw = { at = 1, from = 1 }")), "`shape[0].draw`: `from` and `to` are the same, so the draw changes nothing")
        XCTAssertEqual(message(line("draw = { from = 0 }")), "`shape[0].draw.at` is missing")
        XCTAssertEqual(message(line("draw = [{ at = 1 }, { at = 2, spin = 1 }]")), "`shape[0].draw[1].spin` is not a key here (known: at, dur, ease, from, pen, stagger, to)")
        XCTAssertEqual(message(line("draw = 3")), "`shape[0].draw` must be a table or a list of them")
        XCTAssertEqual(message("\n[group.g]\nat = [0, 0]\nenter = \"draw-on\"\n"),
                       "`group.g.enter`: a group draws nothing, so it has no stroke to draw; give the move to a shape in it")
    }

    func testAnOutlineIsMeasuredAndCutAlongItsLength() throws {
        let circle = PathMeasure(CGPath(ellipseIn: CGRect(x: -50, y: -50, width: 100, height: 100), transform: nil))
        XCTAssertEqual(circle.length, 100 * .pi, accuracy: 0.5)
        let l = CGMutablePath()
        l.move(to: .zero)
        l.addLine(to: CGPoint(x: 100, y: 0))
        l.addLine(to: CGPoint(x: 100, y: 100))
        let half = try XCTUnwrap(PathMeasure(l).trimmed(to: 0.75))
        XCTAssertEqual(half.currentPoint.x, 100, accuracy: 1e-9)
        XCTAssertEqual(half.currentPoint.y, 50, accuracy: 1e-9)
        XCTAssertNil(PathMeasure(l).trimmed(to: 0))
        // A cubic cut halfway along keeps its curve: its end is where its length runs out.
        let c = CGMutablePath()
        c.move(to: .zero)
        c.addCurve(to: CGPoint(x: 100, y: 0), control1: CGPoint(x: 0, y: 100), control2: CGPoint(x: 100, y: 100))
        let cut = try XCTUnwrap(PathMeasure(c).trimmed(to: 0.5))
        XCTAssertEqual(cut.currentPoint.x, 50, accuracy: 0.5)
        XCTAssertEqual(PathMeasure(cut).length, PathMeasure(c).length / 2, accuracy: 0.5)
    }
}
