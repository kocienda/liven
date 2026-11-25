import XCTest
@testable import LivenKit

/// The figures written by numbers: a `line` by its two ends, an `arc` of the ellipse in its box, a regular
/// `polygon` and a `star`, each an outline painted by the shared paint keys.
final class FiguresTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A white ground and the roles a Carved style gives: `ink` black, `edge` red.
    let look = "size = [400, 300]\nend = 3\n[style]\nground = { color = \"#ffffff\", pattern = \"plain\" }\npalette = { ink = \"#000000\", edge = \"#ff0000\" }\n"
    let white = "#ffffff", black = "#000000", blue = "#0000ff", red = "#ff0000"

    private func scene(_ body: String) throws -> Drawing {
        try loadDrawing(text: look + body, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    private func message(_ body: String) -> String {
        do { _ = try scene(body); return "" } catch { return "\(error)" }
    }

    /// The frame at `t`: one pixel's color as hex, in the scene's own pixels, and every pixel's.
    private func pixels(_ d: Drawing, at t: Double = 0) throws -> (px: (Int, Int) -> String, all: [String]) {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        func hex(_ i: Int) -> String { String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2]) }
        return ({ x, y in hex(((y * scale) * w + x * scale) * 4) }, stride(from: 0, to: data.count, by: 4).map(hex))
    }

    /// Whether two colors are the same within a few levels a channel of antialiasing.
    private func near(_ a: String, _ b: String) -> Bool {
        func channels(_ h: String) -> [Int] { [1, 3, 5].map { Int(h.dropFirst($0).prefix(2), radix: 16)! } }
        return zip(channels(a), channels(b)).allSatisfy { abs($0 - $1) <= 6 }
    }

    private func shape(_ kind: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\nshadow = false\n\(keys)\n"
    }

    /// A figure in a box 200 square at the frame's center, whose ellipse reaches 100 px from (200, 150).
    private func boxed(_ kind: String, _ keys: String) -> String {
        shape(kind, "at = [200, 150]\nsize = [200, 200]\n\(keys)")
    }

    func testALineRunsFromItsFromToItsTo() throws {
        let px = try pixels(try scene(shape("line", "from = [100, 100]\nto = [300, 200]"))).px
        XCTAssertEqual(px(100, 100), black)
        XCTAssertEqual(px(300, 200), black)
        XCTAssertEqual(px(200, 150), black)
        // 20 px straight down from the middle is 18 px off the line, and its stroke is 6 wide.
        XCTAssertEqual(px(200, 170), white)
        // In a group at twice the scale, its ends are the group's.
        let grouped = try pixels(try scene("\n[group.g]\nat = [0, 0]\nscale = 2\n" + shape("line", "in = \"g\"\nfrom = [50, 50]\nto = [150, 100]"))).px
        XCTAssertEqual(grouped(100, 100), black)
        XCTAssertEqual(grouped(200, 150), black)
        XCTAssertEqual(grouped(300, 200), black)
        XCTAssertEqual(grouped(200, 170), white)
    }

    func testALineRefusesAtSizeAndTilt() {
        let line = "from = [100, 100]\nto = [300, 200]\n"
        for key in ["at = [1, 2]", "size = [3, 4]", "tilt = 30", "corner = [0, 0]"] {
            let name = String(key.prefix { $0 != " " })
            XCTAssertEqual(message(shape("line", line + key)), "`shape[0].\(name)`: a line is placed by `from` and `to`, so it takes no `\(name)`")
        }
        XCTAssertEqual(message(shape("line", "from = [5, 5]\nto = [5, 5]")), "`shape[0].to` is where `from` is: a line runs between two points")
        XCTAssertEqual(message(shape("line", "to = [5, 5]")), "`shape[0].from` is missing")
        XCTAssertTrue(message(shape("line", line + "color = \"blue\"")).contains("`shape[0].color` is not a key here"))
    }

    func testAnArcSweepsClockwiseFromTwelve() throws {
        let stroked = try pixels(try scene(boxed("arc", "angles = [0, 90]"))).px
        // 45 degrees, on the ellipse in the top right: (200 + 70.7, 150 − 70.7).
        XCTAssertEqual(stroked(271, 79), black)
        XCTAssertEqual(stroked(129, 221), white, "not the bottom left")
        XCTAssertEqual(stroked(129, 79), white, "not the top left")
        let pie = try pixels(try scene(boxed("arc", "angles = [0, 90]\nclose = \"pie\"\ncolor = \"#0000ff\""))).px
        XCTAssertEqual(pie(240, 110), blue)
        XCTAssertEqual(pie(160, 110), white)
        XCTAssertEqual(pie(240, 190), white)
        XCTAssertEqual(message(boxed("arc", "angles = [90, 0]")), "`shape[0].angles` runs clockwise from its first angle to its second, which is past it")
        XCTAssertEqual(message(boxed("arc", "angles = [0, 400]")), "`shape[0].angles` sweeps 400 degrees: an arc sweeps at most 360")
        XCTAssertEqual(message(boxed("arc", "angles = [0, 90]\nclose = \"shut\"")), "`shape[0].close` is one of none, chord, pie, not `shut`")
    }

    func testAPolygonAndAStarHaveTheirCorners() throws {
        // A square standing on a corner: its top corner at the top center of the box.
        let square = try pixels(try scene(boxed("polygon", "sides = 4\ncolor = \"#0000ff\""))).px
        XCTAssertEqual(square(200, 55), blue)
        XCTAssertEqual(square(115, 65), white, "the box's corner is outside a square on its corner")
        XCTAssertEqual(square(200, 150), blue)
        // A star of four points, its inner corners a quarter of the way out at 45 degrees.
        let star = try pixels(try scene(boxed("star", "points = 4\ninner = 0.25\ncolor = \"#0000ff\""))).px
        XCTAssertEqual(star(200, 55), blue, "the top point")
        XCTAssertEqual(star(235, 115), white, "45 degrees, half way out")
        XCTAssertEqual(star(200, 150), blue)
        XCTAssertTrue(message(boxed("polygon", "sides = 2")).hasPrefix("`shape[0].sides` is how many corners it has, a whole number from 3 to 64"))
        XCTAssertTrue(message(boxed("star", "points = 4.5")).hasPrefix("`shape[0].points` is how many points it has, a whole number from 2 to 64"))
        XCTAssertTrue(message(boxed("star", "points = 4\ninner = 1")).hasPrefix("`shape[0].inner` is how far out its inner corners are"))
    }

    func testARadiusRoundsAPolygonsAndAStarsCorners() throws {
        // A square on its corner, its top corner at (200, 50): rounded by 30, the arc's top is 30·(√2 − 1)·√2 ≈ 12
        // below it, so (200, 58) is outside and (200, 66) still in.
        let sharp = try pixels(try scene(boxed("polygon", "sides = 4\ncolor = \"#0000ff\""))).px
        let round = try pixels(try scene(boxed("polygon", "sides = 4\nradius = 30\ncolor = \"#0000ff\""))).px
        XCTAssertEqual(sharp(200, 58), blue)
        XCTAssertEqual(round(200, 58), white)
        XCTAssertEqual(round(200, 66), blue)
        XCTAssertEqual(round(200, 150), blue)
        // A star's point is sharp, so its reach is held to half its side: its top drawn back by about 34 px.
        let star = try pixels(try scene(boxed("star", "points = 4\ninner = 0.25\nradius = 10\ncolor = \"#0000ff\""))).px
        XCTAssertEqual(star(200, 70), white)
        XCTAssertEqual(star(200, 95), blue)
        XCTAssertEqual(star(200, 150), blue)
        // Its outline holds the arcs, inside the sharp one.
        let d = try XCTUnwrap(try scene(boxed("polygon", "sides = 5\nradius = 20\ncolor = \"#0000ff\"")) as? Scene)
        let (path, _) = try XCTUnwrap(d.frameOutline(0, 0))
        var cubics = 0
        path.applyWithBlock { if $0.pointee.type == .addCurveToPoint { cubics += 1 } }
        XCTAssertGreaterThanOrEqual(cubics, 5)
        let (written, _) = try XCTUnwrap(try XCTUnwrap(try scene(boxed("polygon", "sides = 5\ncolor = \"#0000ff\"")) as? Scene).frameOutline(0, 0))
        XCTAssertTrue(written.boundingBox.insetBy(dx: -1e-6, dy: -1e-6).contains(path.boundingBox))
        XCTAssertLessThan(path.boundingBox.height, written.boundingBox.height)
    }

    func testARadiusOfNoneOrZeroDrawsAsBefore() throws {
        for (kind, keys) in [("polygon", "sides = 6"), ("star", "points = 5"), ("path", "d = \"M 0 0 H 100 V 100 Z\"\nbox = [100, 100]\ncolor = \"#0000ff\"")] {
            let before = try pixels(try scene(boxed(kind, keys + "\nedge = true")), at: 1).all
            let zero = try pixels(try scene(boxed(kind, keys + "\nedge = true\nradius = 0")), at: 1).all
            XCTAssertEqual(before, zero, kind)
        }
    }

    func testAClipByARoundedPolygonClipsToTheRoundedOutline() throws {
        let rect = shape("rect", "at = [200, 150]\nsize = [400, 300]\nradius = 0\ncolor = \"#ff0000\"\nclip = \"p\"")
        let sharp = try pixels(try scene(boxed("polygon", "id = \"p\"\nsides = 4\nhide = true") + rect)).px
        let round = try pixels(try scene(boxed("polygon", "id = \"p\"\nsides = 4\nradius = 30\nhide = true") + rect)).px
        XCTAssertEqual(sharp(200, 58), red)
        XCTAssertEqual(round(200, 58), white)
        XCTAssertEqual(round(200, 150), red)
    }

    func testANegativeRadiusIsRefused() {
        for (kind, keys) in [("polygon", "sides = 4"), ("star", "points = 4"), ("path", "d = \"M 0 0 H 10 V 10 Z\"")] {
            XCTAssertTrue(message(boxed(kind, keys + "\nradius = -2")).hasPrefix("`shape[0].radius` is how far each corner is rounded, in pixels, 0 or more"), kind)
        }
        XCTAssertTrue(message(boxed("arc", "angles = [0, 90]\nradius = 4")).contains("`shape[0].radius` is not a key here"))
    }

    func testTheKindsTakeEdgeDrawAndClip() throws {
        // A star's edge: its right point is at (300, 150), and its edge, a round join there, stands offset by
        // (3, 3.5): the pixel whose center is (303.5, 153.5) is in its middle.
        let edged = try pixels(try scene(boxed("star", "points = 4\ncolor = \"#0000ff\"\nedge = true"))).px(303, 153)
        XCTAssertTrue(near(edged, red), edged)
        // Half a draw on a polygon's outline strokes about half of it.
        let outline = boxed("polygon", "sides = 6\nfill = false")
        let whole = try pixels(try scene(outline), at: 2.5).all.filter { $0 == black }.count
        let half = try pixels(try scene(outline + "draw = { at = 0, dur = 2 }\n"), at: 1).all.filter { $0 == black }.count
        XCTAssertGreaterThan(whole, 0)
        XCTAssertEqual(Double(half) / Double(whole), 0.5, accuracy: 0.15)
        // A rect clipped to a hidden polygon shows only inside it.
        let clipped = try pixels(try scene(boxed("polygon", "id = \"p\"\nsides = 4\nhide = true")
            + shape("rect", "at = [200, 150]\nsize = [400, 300]\nradius = 0\ncolor = \"#ff0000\"\nclip = \"p\""))).px
        XCTAssertEqual(clipped(200, 150), red)
        XCTAssertEqual(clipped(115, 65), white)
        // A star taken out of a disc: the middle is gone, the disc between its points stays.
        let bitten = try pixels(try scene(boxed("disc", "id = \"d\"\nhide = true") + boxed("star", "id = \"s\"\npoints = 4\ninner = 0.25\nhide = true")
            + "\n[[shape]]\nkind = \"path\"\nop = \"subtract\"\nof = [\"d\", \"s\"]\ncolor = \"#ff0000\"\nshadow = false\n")).px
        XCTAssertEqual(bitten(200, 150), white)
        XCTAssertEqual(bitten(256, 94), red)
    }
}
