import XCTest
@testable import LivenKit

/// A paint that is a gradient: linear at an angle, through several stops, or radial, spanning the shape's box, in a
/// fill or a stroke; named in a style's `[gradient.<name>]`, which a scene's `[style]` may add or replace, or written
/// inline.
final class GradientTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scene(_ text: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\n" + text, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    /// One pixel's red, green and blue, 0 to 255.
    private func pixels(_ d: Drawing) throws -> (Int, Int) -> [Int] {
        let image = try d.image(at: 0, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        return { x, y in
            let i = ((y * scale) * w + x * scale) * 4
            return [Int(data[i]), Int(data[i + 1]), Int(data[i + 2])]
        }
    }

    /// A 200 by 100 rect in the middle of the frame, from x 100 to 300 and y 100 to 200, with no shadow.
    private func shape(_ keys: String, kind: String = "rect") -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\n\(kind == "rect" ? "radius = 0\n" : "")\(keys)\nat = [200, 150]\nsize = [200, 100]\nshadow = false\n"
    }

    private func near(_ a: [Int], _ b: [Int], within: Int = 12, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(zip(a, b).allSatisfy { abs($0 - $1) <= within }, "\(a) is not near \(b)", file: file, line: line)
    }

    func testALinearGradientRunsLeftToRightAcrossTheBox() throws {
        let px = try pixels(try scene(shape("color = { from = \"#ff0000\", to = \"#0000ff\" }")))
        near(px(101, 150), [255, 0, 0])
        near(px(298, 150), [0, 0, 255])
        near(px(200, 150), [128, 0, 128], within: 20)
        // The same at the top of the box as at the bottom.
        XCTAssertEqual(px(150, 105), px(150, 195))
    }

    func testAnAngleOf90RunsTopToBottom() throws {
        let px = try pixels(try scene(shape("color = { from = \"#ff0000\", to = \"#0000ff\", angle = 90 }")))
        near(px(200, 101), [255, 0, 0])
        near(px(200, 198), [0, 0, 255])
        XCTAssertEqual(px(110, 130), px(290, 130))
    }

    func testStopsPlaceEachColour() throws {
        let px = try pixels(try scene(shape("color = { stops = [[0, \"#ff0000\"], [0.5, \"#ffffff\"], [1, \"#0000ff\"]] }")))
        near(px(200, 150), [255, 255, 255])
        near(px(101, 150), [255, 0, 0])
        near(px(298, 150), [0, 0, 255])
    }

    func testARadialGradientRunsFromTheCentreToTheEdge() throws {
        let px = try pixels(try scene(shape("color = { from = \"#ffffff\", to = \"#000000\", radial = true }", kind: "disc")))
        near(px(200, 150), [255, 255, 255])
        near(px(298, 150), [0, 0, 0], within: 16)
        near(px(200, 198), [0, 0, 0], within: 16)
        // The same distance out along the box's shape is the same colour.
        near(px(250, 150), px(150, 150), within: 2)
    }

    func testAGradientStrokeBlendsAlongTheOutline() throws {
        let ground = try pixels(try scene(""))
        let px = try pixels(try scene(shape("fill = false\nstroke = { from = \"#ff0000\", to = \"#0000ff\" }\nstroke_width = 10")))
        near(px(100, 150), [255, 0, 0], within: 30)
        near(px(300, 150), [0, 0, 255], within: 30)
        XCTAssertEqual(px(200, 150), ground(200, 150))
    }

    func testAPathTakesAGradientToo() throws {
        let px = try pixels(try scene(shape("d = \"M 0 0 H 200 V 100 H 0 Z\"\ncolor = { from = \"#ff0000\", to = \"#0000ff\" }", kind: "path")))
        near(px(101, 150), [255, 0, 0])
        near(px(298, 150), [0, 0, 255])
    }

    /// A style's gradient by name, its colours roles of the palette the scene's overrides give; the scene's own
    /// gradient beside it, and one that replaces the style's whole.
    func testAStylesGradientIsNamedAndTheScenesOverridesAddOrReplaceThem() throws {
        let styles = FileManager.default.temporaryDirectory.appendingPathComponent("liven-gradient-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: styles) }
        try "[gradient.sky]\nfrom = \"blue\"\nto = \"white\"\nangle = 90\n".write(to: styles.appendingPathComponent("look.toml"), atomically: true, encoding: .utf8)
        let style = try Style.load(name: "look", dir: styles, overrides: [:])
        XCTAssertEqual(style.gradients["sky"], Gradient(stops: [.init(at: 0, color: "blue"), .init(at: 1, color: "white")], angle: 90))

        let replaced = try Style.load(name: "look", dir: styles, overrides: [
            "gradient": ["sky": ["stops": [[0, "red"], [1, "green"]]], "sea": ["from": "teal", "to": "blue", "radial": true]],
        ])
        XCTAssertEqual(replaced.gradients["sky"], Gradient(stops: [.init(at: 0, color: "red"), .init(at: 1, color: "green")]))
        XCTAssertEqual(replaced.gradients["sea"]?.radial, true)

        // Named in a scene, with the palette the scene overrides.
        let named = try loadDrawing(text: """
        size = [400, 300]
        [style]
        name = "look"
        palette = { blue = "#ff0000", white = "#0000ff" }

        [[shape]]
        kind = "rect"
        color = "sky"
        at = [200, 150]
        size = [200, 100]
        shadow = false
        """, at: styles.appendingPathComponent("scene.toml"), styles: styles)
        let inline = try scene(shape("color = { from = \"#ff0000\", to = \"#0000ff\", angle = 90 }"))
        XCTAssertEqual(try pixels(named)(200, 120), try pixels(inline)(200, 120))
    }

    func testBadGradientsSayWhatTheyTake() {
        func message(_ keys: String) -> String {
            do { _ = try scene(shape(keys)); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(message("color = \"sunset\"").hasPrefix("`shape[0].color`: no colour or gradient `sunset` in style `tug`"), message("color = \"sunset\""))
        XCTAssertEqual(message("color = { from = \"red\" }"), "`shape[0].color.to` is missing")
        XCTAssertEqual(message("color = { from = \"red\", to = \"blue\", stops = [[0, \"red\"], [1, \"blue\"]] }"), "`shape[0].color.stops` beside `from` and `to`: a gradient gives one or the other")
        for stops in ["[[0, \"red\"]]", "[[0.5, \"red\"], [0.2, \"blue\"]]", "[[0, \"red\"], [2, \"blue\"]]", "[\"red\", \"blue\"]"] {
            XCTAssertEqual(message("color = { stops = \(stops) }"), "`shape[0].color.stops` is a list of [place, colour] pairs, places from 0 to 1 in order, at least two", stops)
        }
        XCTAssertEqual(message("color = { from = \"red\", to = \"blue\", radial = true, angle = 45 }"), "`shape[0].color.angle` is for a linear gradient; a radial one runs from the centre out")
        XCTAssertEqual(message("color = { from = \"red\", to = \"blue\", spin = 1 }"), "`shape[0].color.spin` is not a key here (known: angle, from, radial, stops, to)")
        XCTAssertTrue(message("color = { from = \"red\", to = \"nope\" }").contains("no colour `nope`"))
        XCTAssertEqual(message("color = 3"), "`shape[0].color` is a colour, a gradient's name, or a gradient table")
    }

    /// The pairs a gradient is written as read back as the same gradient.
    func testAGradientsPairsReadBackAsTheSameGradient() throws {
        for g in [Gradient(stops: [.init(at: 0, color: "red"), .init(at: 1, color: "#00ff00")], angle: 30),
                  Gradient(stops: [.init(at: 0, color: "red"), .init(at: 0.4, color: "white"), .init(at: 1, color: "blue")], radial: true)] {
            var values: [String: Any] = [:]
            for (k, v) in g.pairs { values[k] = v }
            XCTAssertEqual(try Gradient(Table(values, path: "g")), g)
        }
    }
}
