import XCTest
@testable import LivenKit

/// Paint on a move and an accent: a shape's `color`, `stroke` and `stroke_width` blended to a target that holds, a
/// colour flashed at an accent's peak, and the blends themselves.
final class TintTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scene(_ text: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\nend = 4\n" + text, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    private func bytes(_ d: Drawing, at t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    /// One pixel's red, green and blue at `t`.
    private func pixel(_ d: Drawing, at t: Double, x: Int = 200, y: Int = 150) throws -> [Int] {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        let i = ((y * scale) * w + x * scale) * 4
        return [Int(data[i]), Int(data[i + 1]), Int(data[i + 2])]
    }

    private func shape(_ kind: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\nshadow = false\nat = [200, 150]\nsize = [200, 100]\n\(keys)"
    }

    private func rect(_ keys: String) -> String { shape("rect", "radius = 0\n" + keys) }

    private func assertNear(_ a: [Int], _ b: [Int], _ accuracy: Int = 2, _ line: UInt = #line) {
        for c in 0..<3 { XCTAssertEqual(a[c], b[c], accuracy: accuracy, "channel \(c) of \(a) and \(b)", line: line) }
    }

    private func assertRefused(_ text: String, _ words: String, _ line: UInt = #line) {
        XCTAssertThrowsError(try scene(text), line: line) { e in
            XCTAssertTrue("\(e)".contains(words), "\(e)", line: line)
        }
    }

    private func srgb(_ c: CGColor) -> [Double] { Ink.components(c) }

    // MARK: The blends

    func testTwoColoursBlendPremultipliedAndKeepTheirEnds() {
        let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
        XCTAssertEqual(Ink.blend(from: .color(red), to: .color(blue), u: 0).flat, red)
        XCTAssertEqual(Ink.blend(from: .color(red), to: .color(blue), u: 1).flat, blue)
        let mid = srgb(Ink.blend(from: .color(red), to: .color(blue), u: 0.5).flat!)
        for (a, b) in zip(mid, [0.5, 0, 0.5, 1]) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        // To nothing, the colour stays itself and only its alpha falls: no darkening on the way out.
        let clear = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 0)
        let half = srgb(Ink.blend(from: .color(red), to: .color(clear), u: 0.5).flat!)
        for (a, b) in zip(half, [1, 0, 0, 0.5]) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        // From nothing is the target fading in.
        let fadeIn = srgb(Ink.blend(from: nil, to: .color(blue), u: 0.25).flat!)
        for (a, b) in zip(fadeIn, [0, 0, 1, 0.25]) { XCTAssertEqual(a, b, accuracy: 1e-9) }
    }

    func testAColourAndAGradientBlendAtTheGradientsPlaces() {
        let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1), black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        let g = Ink.gradient(places: [0, 1], colors: [black, white], angle: 90, radial: false)
        guard case .gradient(let places, let colors, let angle, let radial) = Ink.blend(from: .color(white), to: g, u: 0.5) else { return XCTFail("not a gradient") }
        XCTAssertEqual(places, [0, 1])
        XCTAssertEqual(angle, 90)
        XCTAssertFalse(radial)
        XCTAssertEqual(srgb(colors[0])[0], 0.5, accuracy: 1e-9)
        XCTAssertEqual(srgb(colors[1])[0], 1, accuracy: 1e-9)
    }

    func testTwoLinearGradientsBlendTheirAngleAndStops() {
        let a = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), b = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
        let from = Ink.gradient(places: [0, 1], colors: [a, b], angle: 0, radial: false)
        let to = Ink.gradient(places: [0.2, 1], colors: [b, a], angle: 90, radial: false)
        guard case .gradient(let places, _, let angle, _) = Ink.blend(from: from, to: to, u: 0.5) else { return XCTFail("not a gradient") }
        XCTAssertEqual(angle, 45)
        XCTAssertEqual(places[0], 0.1, accuracy: 1e-12)
    }

    func testIncompatibleGradientsAreReported() {
        let c = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        let linear = Ink.gradient(places: [0, 1], colors: [c, c], angle: 0, radial: false)
        let radial = Ink.gradient(places: [0, 1], colors: [c, c], angle: 0, radial: true)
        let three = Ink.gradient(places: [0, 0.5, 1], colors: [c, c, c], angle: 0, radial: false)
        XCTAssertNil(Ink.compatible(linear, linear))
        XCTAssertNil(Ink.compatible(.color(c), radial))
        XCTAssertNil(Ink.compatible(nil, three))
        XCTAssertEqual(Ink.compatible(linear, radial), "a linear gradient and a radial one")
        XCTAssertEqual(Ink.compatible(linear, three), "a gradient of 2 stops and one of 3")
    }

    // MARK: Drawn

    func testAMoveChangesARectsColourWhereItStands() throws {
        let d = try scene(rect("color = \"#ff0000\"\nmove = { at = 1, dur = 1, color = \"#0000ff\" }\n"))
        XCTAssertEqual(try pixel(d, at: 0.5), [255, 0, 0])
        XCTAssertEqual(try pixel(d, at: 2.5), [0, 0, 255])
        // The eased middle is the premultiplied blend of the two.
        assertNear(try pixel(d, at: 1.5), [128, 0, 128])
        // It stands where it stood.
        XCTAssertEqual(try pixel(d, at: 2.5, x: 299, y: 150), [0, 0, 255])
    }

    func testTheFlatKindsChangeColourByAMoveAndEndAsIfWrittenSo() throws {
        for kind in ["text", "pill", "page", "window", "wave", "symbol"] {
            let extra = kind == "text" ? "text = \"Hi\"\n" : kind == "symbol" ? "name = \"star.fill\"\n" : ""
            let moved = try scene(shape(kind, extra + "color = \"blue\"\nmove = { at = 1, dur = 1, color = \"teal\" }\n"))
            let written = try scene(shape(kind, extra + "color = \"teal\"\n"))
            XCTAssertEqual(try bytes(moved, at: 2.5), try bytes(written, at: 2.5), kind)
            XCTAssertNotEqual(try bytes(moved, at: 0.5), try bytes(written, at: 0.5), kind)
        }
    }

    func testAPagesDarkToneFollowsItsColour() throws {
        // The fold's corner, at the page's top right, is in the dark tone of the colour it has reached.
        let moved = try scene(shape("page", "color = \"blue\"\nmove = { at = 1, dur = 1, color = \"pink\" }\n"))
        let written = try scene(shape("page", "color = \"pink\"\n"))
        XCTAssertEqual(try pixel(moved, at: 2.5, x: 290, y: 108), try pixel(written, at: 0, x: 290, y: 108))
    }

    func testARectWithNoStrokeGainsOneAndItsWidthLerps() throws {
        let d = try scene(rect("color = \"#ff0000\"\nmove = { at = 1, dur = 1, stroke = \"#000000\", stroke_width = 8 }\n"))
        let ground = try pixel(d, at: 0.5, x: 98, y: 150)
        XCTAssertEqual(try pixel(d, at: 0.5, x: 102, y: 150), [255, 0, 0])
        XCTAssertEqual(try pixel(d, at: 2.5, x: 102, y: 150), [0, 0, 0])
        XCTAssertEqual(try pixel(d, at: 2.5, x: 98, y: 150), [0, 0, 0])
        XCTAssertNotEqual(ground, [0, 0, 0])

        let wide = try scene(rect("color = \"#ff0000\"\nstroke = \"#000000\"\nstroke_width = 2\nmove = { at = 1, dur = 1, stroke_width = 20 }\n"))
        XCTAssertNotEqual(try pixel(wide, at: 0.5, x: 93, y: 150), [0, 0, 0])
        XCTAssertEqual(try pixel(wide, at: 2.5, x: 93, y: 150), [0, 0, 0])
    }

    func testAPaintHoldsThroughALaterMoveThatNamesNone() throws {
        let d = try scene(rect("color = \"#ff0000\"\nmove = [{ at = 1, dur = 0.5, color = \"#0000ff\" }, { at = 2, dur = 0.5, to = [200, 160] }]\n"))
        XCTAssertEqual(try pixel(d, at: 3), [0, 0, 255])
    }

    func testAGradientMovesToAnotherOfItsKind() throws {
        let d = try scene(rect("color = { from = \"#ff0000\", to = \"#0000ff\" }\nmove = { at = 1, dur = 1, color = { from = \"#0000ff\", to = \"#ff0000\" } }\n"))
        assertNear(try pixel(d, at: 2.5, x: 110, y: 150), [0, 0, 255], 20)
        assertNear(try pixel(d, at: 0.5, x: 110, y: 150), [255, 0, 0], 20)
    }

    func testAnAccentFlashesAColourAtItsPeak() throws {
        let d = try scene(rect("color = \"#ff0000\"\naccent = { at = 1, dur = 1, color = \"#ffffff\" }\n"))
        XCTAssertEqual(try pixel(d, at: 0.5), [255, 0, 0])
        XCTAssertEqual(try pixel(d, at: 1.5), [255, 255, 255])
        XCTAssertEqual(try pixel(d, at: 2.5), [255, 0, 0])
    }

    /// Text is painted from its outline when it has a stroke or a gradient, so a move may give it either, and it
    /// changes as the move runs.
    func testAMoveGivesTextAStrokeAndAGradient() throws {
        let d = try scene(shape("text", "text = \"HH\"\ncolor = \"#ff0000\"\nmove = { at = 1, dur = 1, stroke = \"#0000ff\", stroke_width = 8, color = { from = \"#00ff00\", to = \"#0000ff\" } }\n"))
        XCTAssertNotEqual(try bytes(d, at: 0.5), try bytes(d, at: 3))
        XCTAssertEqual(try bytes(d, at: 2.5), try bytes(d, at: 3))
    }

    // MARK: Refused

    func testPaintRefusals() throws {
        assertRefused(shape("mark", "state = \"done\"\nmove = { at = 1, color = \"teal\" }\n"), "a `mark` has no `color` to change")
        assertRefused("[group.card]\nat = [0, 0]\nmove = { at = 1, color = \"teal\" }\n", "a group draws nothing; give `color` to the shapes in it")
        assertRefused(shape("pill", "move = { at = 1, stroke = \"teal\" }\n"), "a `pill` has no stroke; a `path`, a `rect`, a `disc` and a `text` have one")
        assertRefused(shape("pill", "move = { at = 1, stroke_width = 3 }\n"), "a `pill` has no stroke")
        assertRefused(shape("pill", "move = { at = 1, color = { from = \"red\", to = \"blue\" } }\n"), "a `pill` takes a colour, not a gradient")
        assertRefused(rect("accent = { at = 1, color = { from = \"red\", to = \"blue\" } }\n"), "an accent flashes a colour, not a gradient")
        assertRefused(rect("move = { at = 1, stroke_width = 0 }\n"), "stroke_width` is more than 0")
        assertRefused(rect("color = { from = \"red\", to = \"blue\" }\nmove = { at = 1, color = { from = \"red\", to = \"blue\", radial = true } }\n"),
                      "blends from `shape[0].color`, and they are a linear gradient and a radial one")
        assertRefused(rect("move = [{ at = 1, stroke = { from = \"red\", to = \"blue\" } }, { at = 2, stroke = { stops = [[0, \"red\"], [0.5, \"teal\"], [1, \"blue\"]] } }]\n"),
                      "blends from `shape[0].move[0].stroke`, and they are a gradient of 2 stops and one of 3")
    }
}
