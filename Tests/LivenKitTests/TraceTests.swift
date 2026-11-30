import XCTest
@testable import LivenKit

/// `trace`: a shape shown only under another shape's line, `trace_width` wide, as far as that shape's own `draw`
/// has reached; on a shape, a group and a text; what it refuses; and a cast member's own names scoped.
final class TraceTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url) as? Scene)
    }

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

    /// A red rect over the whole frame.
    private func cover(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#ff0000\"\nat = [200, 150]\nsize = [400, 300]\nshadow = false\n\(keys)\n"
    }

    /// A hidden line across the middle, from x 100 to 300 at y 150, 10 wide with square-cut ends.
    private func line(_ keys: String = "") -> String {
        "\n[[shape]]\nkind = \"path\"\nid = \"line\"\nd = \"M 0 50 L 200 50\"\nstroke_width = 10\ncap = \"butt\"\nat = [200, 150]\nsize = [200, 100]\nhide = true\n\(keys)\n"
    }

    private let red = "#ff0000"

    func testAShapeShowsUnderTheLineAsFarAsItIsDrawn() throws {
        let s = try scene(cover("trace = \"line\"") + line("draw = { at = 1, dur = 2, ease = \"linear\" }"))
        let ground = try pixels(try scene(""), 0)
        func shows(_ t: Double, _ x: Int, _ y: Int) throws -> Bool {
            let c = try pixels(s, t)(x, y)
            XCTAssertTrue(c == red || c == ground(x, y), "\(c) at \(x), \(y), \(t) s")
            return c == red
        }
        // Nothing before the line's draw, since none of it is drawn.
        XCTAssertFalse(try shows(0.5, 150, 150))
        // A quarter, a half, three quarters, the whole.
        XCTAssertTrue(try shows(1.5, 140, 150))
        XCTAssertFalse(try shows(1.5, 160, 150))
        XCTAssertTrue(try shows(2.0, 190, 150))
        XCTAssertFalse(try shows(2.0, 210, 150))
        XCTAssertTrue(try shows(2.5, 240, 150))
        XCTAssertFalse(try shows(2.5, 260, 150))
        XCTAssertTrue(try shows(3.5, 290, 150))
        // Only under the line: its width is the line's own stroke width, and it ends where the line ends.
        XCTAssertTrue(try shows(3.5, 200, 153))
        XCTAssertFalse(try shows(3.5, 200, 158))
        XCTAssertFalse(try shows(3.5, 95, 150))
        XCTAssertFalse(try shows(3.5, 305, 150))
        // The line itself, hidden, draws nothing.
        XCTAssertEqual(try pixels(try scene(line("draw = { at = 1, dur = 2 }")), 3.5)(200, 150), ground(200, 150))
    }

    func testTraceWidthIsTheLinesWidthAndALineWithNoDrawShowsItWhole() throws {
        let s = try scene(cover("trace = \"line\"\ntrace_width = 60") + line())
        let ground = try pixels(try scene(""), 0)
        let p = try pixels(s, 0)
        XCTAssertEqual(p(200, 125), red)
        XCTAssertEqual(p(200, 175), red)
        XCTAssertEqual(p(200, 185), ground(200, 185))
        XCTAssertEqual(p(110, 150), red)
    }

    func testATraceAndAClipBothNarrowAShape() throws {
        let disc = "\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\nat = [150, 150]\nsize = [60, 60]\nhide = true\n"
        let s = try scene(cover("trace = \"line\"\nclip = \"dot\"") + line() + disc)
        let ground = try pixels(try scene(""), 0)
        let p = try pixels(s, 0)
        XCTAssertEqual(p(150, 150), red)
        XCTAssertEqual(p(250, 150), ground(250, 150), "under the line and outside the disc")
        XCTAssertEqual(p(150, 170), ground(150, 170), "inside the disc and off the line")
    }

    func testAGroupsTraceShowsItsShapesUnderTheLine() throws {
        let s = try scene("\n[group.g]\nat = [0, 0]\ntrace = \"line\"\n" + cover("in = \"g\"") + line("draw = { at = 1, dur = 2, ease = \"linear\" }"))
        let ground = try pixels(try scene(""), 0)
        XCTAssertEqual(try pixels(s, 0.5)(150, 150), ground(150, 150))
        XCTAssertEqual(try pixels(s, 2.0)(150, 150), red)
        XCTAssertEqual(try pixels(s, 2.0)(250, 150), ground(250, 150))
        XCTAssertEqual(try pixels(s, 3.5)(250, 150), red)
        XCTAssertEqual(try pixels(s, 3.5)(250, 170), ground(250, 170))
    }

    func testTextIsWrittenUnderAPensLine() throws {
        // An l's stem with a pen's line down it, top to bottom: the letter appears from its top.
        let word = "\n[[shape]]\nkind = \"text\"\ntext = \"l\"\nfont = \"Helvetica-Bold\"\ncolor = \"#ff0000\"\nshadow = false\nat = [200, 150]\nsize = [100, 100]\ntrace = \"pen\"\ntrace_width = 60\n"
        let s = try scene(word + "\n[[shape]]\nkind = \"path\"\nid = \"pen\"\nd = \"M 0 0 L 0 200\"\ncap = \"butt\"\nbox = [1, 200]\nat = [200, 150]\nsize = [1, 200]\nhide = true\ndraw = { at = 1, dur = 2, ease = \"linear\" }\n")
        let stem = try XCTUnwrap(s.actors[0].shape as? Word).outline(w: 100, h: 100).boundingBoxOfPath.offsetBy(dx: 200, dy: 150)
        let ground = try pixels(try scene(""), 0)
        let x = Int(stem.midX), top = Int(stem.minY) + 6, bottom = Int(stem.maxY) - 6
        XCTAssertEqual(try pixels(s, 0.5)(x, top), ground(x, top))
        XCTAssertEqual(try pixels(s, 2.0)(x, top), red)
        XCTAssertEqual(try pixels(s, 2.0)(x, bottom), ground(x, bottom))
        XCTAssertEqual(try pixels(s, 3.5)(x, bottom), red)
    }

    func testATracedShapesDrawNeedsNoStroke() {
        func message(_ text: String) -> String {
            do { _ = try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url); return "" } catch { return "\(error)" }
        }
        // A filled path with no stroke: its draw is refused standing alone, and taken when a trace reads it.
        let filled = "\n[[shape]]\nkind = \"path\"\nid = \"line\"\nd = \"M 0 50 L 200 50\"\ncolor = \"#00ff00\"\nat = [200, 150]\nsize = [200, 100]\nhide = true\ndraw = { at = 1 }\n"
        XCTAssertEqual(message(filled), "`shape[0].draw` draws the stroke, and this `path` has none: give it `stroke`, or `fill = false` for its outline in `ink`")
        XCTAssertEqual(message(filled + cover("trace = \"line\"")), "")
        XCTAssertEqual(message("\n[group.g]\nat = [0, 0]\ntrace = \"line\"\n" + filled), "")
    }

    func testWhatATraceRefuses() {
        func message(_ text: String) -> String {
            do { _ = try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message(cover("id = \"cover\"\ntrace = \"nowhere\"")),
                       "`shape[0].trace` names `nowhere`, which no shape's `id` is (there are: cover)")
        XCTAssertEqual(message(cover("id = \"cover\"\ntrace = \"cover\"")),
                       "`shape[0].trace` names this shape itself: a trace is another shape's line")
        XCTAssertEqual(message(cover("trace = \"star\"") + "\n[[shape]]\nkind = \"symbol\"\nid = \"star\"\nname = \"star.fill\"\nat = [200, 150]\nsize = 40\n"),
                       "`shape[0].trace` names `star`, a `symbol`, which has no outline to trace; a shape with an outline has one (`liven shapes`)")
        XCTAssertEqual(message(cover("trace_width = 20")),
                       "`shape[0].trace_width` needs `trace`: the `id` of the shape whose line it is the width of")
        XCTAssertEqual(message(cover("trace = \"line\"\ntrace_width = 0") + line()),
                       "`shape[0].trace_width` is more than 0: the line's width in pixels")
        XCTAssertEqual(message("\n[group.g]\nat = [0, 0]\ntrace = \"nowhere\"\n"),
                       "`group.g.trace` names `nowhere`, which no shape's `id` is")
    }

    func testACastMembersOwnTraceIsScopedToItsUse() {
        var shape: [String: Any] = ["kind": "text", "trace": "pen", "clip": "elsewhere"]
        CastMembers.scoping(&shape, ids: ["pen"], group: "sign")
        XCTAssertEqual(shape["trace"] as? String, "sign/pen")
        XCTAssertEqual(shape["clip"] as? String, "elsewhere")
    }
}
