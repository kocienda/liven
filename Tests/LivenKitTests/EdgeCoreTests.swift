import XCTest
@testable import LivenKit

/// The light edge, an outline drawn again in the palette's `edge`, offset and behind its group, and the core, a
/// narrower line run down a stroke.
final class EdgeCoreTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A plain white ground and the roles a Tooled style gives: `line` black, `edge` red.
    let look = "size = [400, 300]\nend = 3\n[style]\nground = { color = \"#ffffff\", pattern = \"plain\" }\npalette = { line = \"#000000\", edge = \"#ff0000\" }\n"

    private func scene(_ body: String, style: String? = nil) throws -> Drawing {
        try loadDrawing(text: (style ?? look) + body, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    private func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    /// Whether two colors are the same within the antialiasing of a few levels a channel.
    private func near(_ a: String, _ b: String) -> Bool {
        func channels(_ h: String) -> [Int] { [1, 3, 5].map { Int(h.dropFirst($0).prefix(2), radix: 16)! } }
        return zip(channels(a), channels(b)).allSatisfy { abs($0 - $1) <= 6 }
    }

    /// The frame at `t` as a reader of one pixel's color as hex, in the scene's own pixels, and every pixel's.
    private func pixels(_ d: Drawing, at t: Double = 0) throws -> (px: (Int, Int) -> String, all: [String]) {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        func hex(_ i: Int) -> String { String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2]) }
        let all = stride(from: 0, to: data.count, by: 4).map(hex)
        return ({ x, y in hex(((y * scale) * w + x * scale) * 4) }, all)
    }

    private func disc(edge: Bool, extra: String = "") -> String {
        "\n[[shape]]\nkind = \"disc\"\nat = [200, 150]\nsize = [100, 100]\ncolor = \"#0000ff\"\nstroke = \"line\"\nstroke_width = 6\nedge = \(edge)\nshadow = false\n\(extra)"
    }

    func testAnEdgeIsDrawnOffsetInTheEdgeColor() throws {
        // The stroke reaches 3 px out of the disc's rightmost point (250, 150); the edge, 4 wide about its offset of
        // (3, 3.5), runs from 1 to 5 px out, so 4 px out and 3.5 down is inside it and clear of both boundaries.
        let edged = try pixels(try scene(disc(edge: true))).px(254, 153)
        XCTAssertTrue(near(edged, "#ff0000"), edged)
        XCTAssertEqual(try pixels(try scene(disc(edge: false))).px(254, 153), "#ffffff")
        // The shape itself is drawn over its edge.
        XCTAssertEqual(try pixels(try scene(disc(edge: true))).px(200, 150), "#0000ff")
    }

    func testEdgesGoBehindEveryShapeOfTheGroup() throws {
        // Two rects in one group, the second edged; its edge runs down x = 253 inside the first, which shows there.
        let body = """

        [group.pair]
        at = [0, 0]

        [[shape]]
        kind = "rect"
        in = "pair"
        at = [250, 150]
        size = [120, 120]
        radius = 0
        color = "#00ff00"
        shadow = false

        [[shape]]
        kind = "rect"
        in = "pair"
        at = [150, 150]
        size = [200, 60]
        radius = 0
        color = "#0000ff"
        edge = true
        shadow = false

        """
        let px = try pixels(try scene(body)).px
        XCTAssertEqual(px(253, 160), "#00ff00", "the first rect lies over the second's edge")
        // Out of the first rect, below the second, the edge shows on the ground.
        XCTAssertTrue(near(px(120, 183), "#ff0000"), px(120, 183))
        // Drawn alone, the same edge lies over a shape drawn before it in no group.
        let loose = body.replacingOccurrences(of: "in = \"pair\"\n", with: "")
        let over = try pixels(try scene(loose)).px(253, 160)
        XCTAssertTrue(near(over, "#ff0000"), "a shape in no group is edged just before itself, over what came before: \(over)")
    }

    func testAnEdgeFollowsDrawAndFade() throws {
        // An open line, edged at its own width and offset down, so the whole of its edge shows below it.
        let line = tube("edge = true\n").replacingOccurrences(of: "stroke_width = 26", with: "stroke_width = 6")
        let whole = try pixels(try scene(line), at: 2).all.filter { $0 == "#ff0000" }.count
        let half = try pixels(try scene(line + "draw = { at = 0, dur = 2 }\n"), at: 1).all.filter { $0 == "#ff0000" }.count
        XCTAssertGreaterThan(whole, 0)
        XCTAssertEqual(Double(half) / Double(whole), 0.5, accuracy: 0.15, "half drawn, about half the edge")
        // Halfway through an appear the edge is faded with the shape: neither red nor ground.
        let fading = try pixels(try scene(disc(edge: true, extra: "appear = { at = 0, dur = 2, scale = 1 }\n")), at: 1).px(254, 153)
        let green = Int(fading.dropFirst(3).prefix(2), radix: 16)!
        XCTAssertTrue((30...225).contains(green), "faded edge \(fading)")
    }

    /// Tooled's former `edge` stands under every style's own, so a style that names no `edge` draws the light edge
    /// in it, on a dark ground as it is and on a light one in the underlay's cream. (Before, such a style refused `edge = true`;
    /// the rule was reversed so that a thing drawn in the manner loads in any look.)
    func testAStyleWithNoEdgeColorDrawsTooledsEdge() throws {
        let tug = "size = [400, 300]\n"
        XCTAssertTrue(message { _ = try self.scene(self.disc(edge: false).replacingOccurrences(of: "stroke = \"line\"", with: "stroke = \"ink\""), style: tug) }.isEmpty)
        let edged = try scene(disc(edge: true).replacingOccurrences(of: "stroke = \"line\"", with: "stroke = \"ink\""), style: tug)
        XCTAssertNil(edged.env.style.palette["edge"], "the style's own palette has none")
        let dark = Style.lightness(edged.env.style.ground.color) < 0.5
        XCTAssertEqual(try edged.env.style.hex("edge"), dark ? "#b48c5a" : Style.underlay["cream"]!)
    }

    private func tube(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"path\"\nd = \"M 0 1 L 200 1\"\nbox = [200, 2]\nat = [200, 150]\nsize = [200, 2]\nstroke = \"#000000\"\nstroke_width = 26\ncap = \"butt\"\nshadow = false\n\(keys)"
    }

    func testACoreRunsDownTheLine() throws {
        let px = try pixels(try scene(tube("core = \"#00ff00\"\ncore_width = 14\n"))).px
        XCTAssertEqual(px(200, 150), "#00ff00")
        XCTAssertEqual(px(200, 160), "#000000")
        XCTAssertEqual(px(200, 139), "#000000")
        // The default core is half the line.
        let half = try pixels(try scene(tube("core = \"#00ff00\"\n"))).px
        XCTAssertEqual(half(200, 155), "#00ff00")
        XCTAssertEqual(half(200, 158), "#000000")
        XCTAssertEqual(message { _ = try self.scene(self.tube("core = \"#00ff00\"\ncore_width = 26\n")) },
                       "`shape[0].core_width` is 26, not narrower than the stroke's 26: a core is narrower than its line")
        XCTAssertEqual(message { _ = try self.scene("\n[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 50]\ncore = \"#00ff00\"\n") },
                       "`shape[0].core` runs down a line; give the shape a `stroke`")
        XCTAssertEqual(message { _ = try self.scene(self.tube("core_width = 4\n")) },
                       "`shape[0].core_width` is the width of a `core`, and the shape has none")
    }

    func testNoEdgeKeyDrawsAsBefore() throws {
        let hello = package.appendingPathComponent("Examples/hello.toml")
        let text = try String(contentsOf: hello, encoding: .utf8)
        let unedged = text.replacingOccurrences(of: "[template.block]\n", with: "[template.block]\nedge = false\n")
            .replacingOccurrences(of: "kind = \"text\"\n", with: "kind = \"text\"\nedge = false\n")
        XCTAssertEqual(unedged.components(separatedBy: "edge = false").count, 3)
        let plain = try loadDrawing(text: text, at: hello), written = try loadDrawing(text: unedged, at: hello)
        for t in [0.5, 1.5, 4.0] {
            XCTAssertEqual(try plain.image(at: t, panels: []).dataProvider?.data as Data?, try written.image(at: t, panels: []).dataProvider?.data as Data?, "at \(t)")
        }
    }
}
