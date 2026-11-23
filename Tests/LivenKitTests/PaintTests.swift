import XCTest
@testable import LivenKit

/// The paint keys `path`, `rect` and `disc` share: a fill, a stroke with its width, cap, join and dash, and the
/// defaults, which leave a `rect` and a `disc` drawn as they always were.
final class PaintTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scene(_ shapes: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\n" + shapes, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    private func bytes(_ d: Drawing) throws -> Data {
        try XCTUnwrap(try d.image(at: 0, panels: []).dataProvider?.data as Data?)
    }

    /// The frame as RGBA bytes, top row first, and a reader of one pixel's colour as hex.
    private func pixels(_ d: Drawing) throws -> (Int, Int) -> String {
        let image = try d.image(at: 0, panels: [])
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

    private func rect(_ keys: String, kind: String = "rect") -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\n\(keys)at = [200, 150]\nsize = [200, 100]\nshadow = false\n"
    }

    /// Every new key written at its default is the same picture as none written: an unkeyed `rect` and `disc` keep
    /// their fill and gain no stroke.
    func testTheDefaultsDrawARectAndADiscAsBefore() throws {
        let defaults = "fill = true\nstroke_width = 6\ncap = \"round\"\njoin = \"round\"\n"
        for kind in ["rect", "disc"] {
            XCTAssertEqual(try bytes(try scene(rect("", kind: kind))), try bytes(try scene(rect(defaults, kind: kind))), kind)
            XCTAssertEqual(try bytes(try scene(rect("", kind: kind))), try bytes(try scene(rect("color = \"blue\"\n", kind: kind))), kind)
        }
    }

    func testAStrokeIsDrawnOnTheOutlineOverTheFill() throws {
        let px = try pixels(try scene(rect("radius = 0\ncolor = \"#ff0000\"\nstroke = \"#00ff00\"\nstroke_width = 10\n")))
        XCTAssertEqual(px(200, 150), "#ff0000")
        // The stroke is centred on the edge, x = 100, and 10 wide.
        XCTAssertEqual(px(101, 150), "#00ff00")
        XCTAssertEqual(px(98, 150), "#00ff00")
        XCTAssertEqual(px(200, 101), "#00ff00")
        let ground = try pixels(try scene(""))
        XCTAssertEqual(px(90, 150), ground(90, 150))
        XCTAssertEqual(px(20, 20), ground(20, 20))
    }

    func testFillFalseDrawsTheOutlineAloneInInkUnlessAStrokeIsGiven() throws {
        let ground = try pixels(try scene(""))(200, 150)
        let hollow = try scene(rect("radius = 0\nfill = false\nstroke = \"#00ff00\"\n"))
        XCTAssertEqual(try pixels(hollow)(200, 150), ground)
        XCTAssertEqual(try pixels(hollow)(100, 150), "#00ff00")
        // With no stroke the outline is the style's ink, as a path with neither `color` nor `stroke` is.
        XCTAssertEqual(try bytes(try scene(rect("fill = false\n"))), try bytes(try scene(rect("fill = false\nstroke = \"ink\"\n"))))
        let line = "d = \"M 0 50 L 200 50\"\n"
        XCTAssertEqual(try bytes(try scene(rect(line, kind: "path"))), try bytes(try scene(rect(line + "stroke = \"ink\"\n", kind: "path"))))
        XCTAssertEqual(try bytes(try scene(rect(line + "color = \"red\"\nfill = false\n", kind: "path"))), try bytes(try scene(rect(line + "stroke = \"ink\"\n", kind: "path"))))
    }

    func testAPathTakesAFillAndAStrokeTogether() throws {
        let square = "d = \"M 0 0 H 200 V 100 H 0 Z\"\ncolor = \"#ff0000\"\nstroke = \"#00ff00\"\nstroke_width = 10\n"
        let px = try pixels(try scene(rect(square, kind: "path")))
        XCTAssertEqual(px(200, 150), "#ff0000")
        XCTAssertEqual(px(100, 150), "#00ff00")
    }

    func testWidthCapJoinAndDashEachChangeTheStroke() throws {
        let line = "d = \"M 20 50 L 180 50\"\nstroke = \"#00ff00\"\n"
        let plain = try bytes(try scene(rect(line, kind: "path")))
        for keys in ["stroke_width = 20\n", "cap = \"butt\"\n", "cap = \"square\"\n", "dash = [10, 10]\n"] {
            XCTAssertNotEqual(try bytes(try scene(rect(line + keys, kind: "path"))), plain, keys)
        }
        let corner = "d = \"M 20 90 L 100 10 L 180 90\"\nstroke = \"#00ff00\"\nstroke_width = 20\n"
        let round = try bytes(try scene(rect(corner, kind: "path")))
        for join in ["miter", "bevel"] {
            XCTAssertNotEqual(try bytes(try scene(rect(corner + "join = \"\(join)\"\n", kind: "path"))), round, join)
        }
        // A dash's gap shows the ground: 20 on, 20 off along y = 150 from x = 120.
        let px = try pixels(try scene(rect("d = \"M 20 50 L 180 50\"\nstroke = \"#00ff00\"\ncap = \"butt\"\ndash = [20, 20]\n", kind: "path")))
        XCTAssertEqual(px(130, 150), "#00ff00")
        XCTAssertEqual(px(150, 150), try pixels(try scene(""))(150, 150))
    }

    func testBadPaintKeysSayWhatTheyTake() {
        func message(_ keys: String) -> String {
            do { _ = try scene(rect(keys)); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message("cap = \"flat\"\n"), "`shape[0].cap` is butt, round or square, not `flat`")
        XCTAssertEqual(message("join = \"sharp\"\n"), "`shape[0].join` is miter, round or bevel, not `sharp`")
        XCTAssertEqual(message("stroke_width = 0\n"), "`shape[0].stroke_width` is more than 0: the stroke's width in pixels")
        for dash in ["[]", "[0, 0]", "[4, -2]", "[\"a\"]", "4"] {
            XCTAssertEqual(message("dash = \(dash)\n"), "`shape[0].dash` is a list of lengths in pixels, dash then gap, none below 0 and not all 0", dash)
        }
        XCTAssertEqual(message("fill = 1\n"), "`shape[0].fill` must be true or false")
    }

    func testTheShapesListingNamesThePaintKeys() {
        let listing = ShapeKinds.listing
        for key in ["fill", "stroke", "stroke_width", "cap", "join", "dash"] { XCTAssertTrue(listing.contains(key), key) }
        for kind in ["rect", "disc", "path"] {
            XCTAssertTrue(Set(try! ShapeKinds.kind(kind).keys).isSuperset(of: Paint.keys), kind)
        }
    }
}
