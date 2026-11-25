import XCTest
@testable import LivenKit

/// A `move` on a `path` that gives `d`: both outlines made cubics, the shorter subpath split until the two pair point
/// for point, blended under the move's curve, and the new outline held so moves chain; and what it refuses.
final class MorphTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func ends(_ s: PathData.Subpath) -> [CGPoint] { s.segments.map(\.end) }

    func testEverySegmentBecomesACubicThatDrawsTheSame() throws {
        let line = try PathData(parsing: "M 0 0 L 30 0").cubics()
        XCTAssertEqual(line.subpaths[0].segments, [.cubic(CGPoint(x: 10, y: 0), CGPoint(x: 20, y: 0), CGPoint(x: 30, y: 0))])
        let quad = try PathData(parsing: "M 0 0 Q 30 30 60 0").cubics()
        XCTAssertEqual(quad.subpaths[0].segments, [.cubic(CGPoint(x: 20, y: 20), CGPoint(x: 40, y: 20), CGPoint(x: 60, y: 0))])
        // A closed subpath gains its closing line as a segment, unless it already ends at its start.
        XCTAssertEqual(ends(try PathData(parsing: "M 0 0 H 10 V 10 Z").cubics().subpaths[0]), [CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10), .zero])
        XCTAssertEqual(try PathData(parsing: "M 0 0 H 10 V 10 L 0 0 Z").cubics().subpaths[0].segments.count, 3)
        // An arc is already cubics, and stays as it is.
        let arc = try PathData(parsing: "M 0 0 A 10 10 0 0 1 20 0")
        XCTAssertEqual(arc.cubics(), arc)
    }

    func testTheShorterSubpathsLongestSegmentsAreSplitUntilTheCountsMatch() throws {
        let short = try PathData(parsing: "M 0 0 L 30 0 L 40 0").cubics().subpaths[0]
        let split = PathData.split(short, to: 4)
        // The 30 is halved, then the two 15s outrank the 10: the first of them is halved next.
        XCTAssertEqual(ends(split).map(\.x), [7.5, 15, 30, 40])
        XCTAssertEqual(PathMeasure(PathData(subpaths: [split]).cgPath()).length, 40, accuracy: 1e-6)
        let (a, b) = try PathData.paired(try PathData(parsing: "M 0 0 L 30 0 L 40 0"), try PathData(parsing: "M 0 0 H 1 H 2 H 3 H 4 H 5"))
        XCTAssertEqual(a.subpaths[0].segments.count, 5)
        XCTAssertEqual(b.subpaths[0].segments.count, 5)
        // Two written with matching segments pair as written.
        let (c, _) = try PathData.paired(try PathData(parsing: "M 0 0 L 10 0 L 10 10"), try PathData(parsing: "M 0 0 L 0 10 L 10 10"))
        XCTAssertEqual(ends(c.subpaths[0]), [CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10)])
    }

    func testOutlinesThatCannotPairSayWhy() throws {
        XCTAssertThrowsError(try PathData.paired(try PathData(parsing: "M 0 0 H 9"), try PathData(parsing: "M 0 0 H 9 M 5 5 H 9"))) {
            XCTAssertEqual($0 as? PathData.Mismatch, .subpaths(from: 1, to: 2))
        }
        XCTAssertThrowsError(try PathData.paired(try PathData(parsing: "M 0 0 H 9 Z"), try PathData(parsing: "M 0 0 H 9"))) {
            XCTAssertEqual($0 as? PathData.Mismatch, .closed(subpath: 1, from: true))
        }
    }

    private func scene(_ moves: String) throws -> Drawing {
        try loadDrawing(text: """
            size = [400, 300]
            end = 5

            [[shape]]
            kind = "path"
            d = "M 0 0 H 100 V 100 H 0 Z"
            box = [100, 100]
            color = "#ff0000"
            at = [200, 150]
            size = [100, 100]
            shadow = false
            \(moves)
            """, at: url)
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

    /// The square, from x 150 to 250 and y 100 to 200, becomes the diamond on its sides' midpoints, and back.
    func testASquareBecomesADiamondAndAChainedMoveTakesItBack() throws {
        let diamond = "M 50 0 L 100 50 L 50 100 L 0 50 Z", square = "M 0 0 H 100 V 100 H 0 Z"
        let s = try scene("move = [{ at = 1, dur = 1, d = \"\(diamond)\", ease = \"linear\" }, { at = 3, dur = 1, d = \"\(square)\" }]")
        let ground = try pixels(try loadDrawing(text: "size = [400, 300]\n", at: url), 0)
        let red = "#ff0000"
        // At its start, the square: its corner is filled.
        let start = try pixels(s, 0.5)
        XCTAssertEqual(start(153, 103), red)
        XCTAssertEqual(start(240, 110), red)
        // Halfway, each corner is halfway to the next side's midpoint: (25, 0), (100, 25), (75, 100), (0, 75).
        let middle = try pixels(s, 1.5)
        XCTAssertEqual(middle(153, 103), ground(153, 103))
        XCTAssertEqual(middle(240, 110), ground(240, 110))
        XCTAssertEqual(middle(200, 150), red)
        XCTAssertEqual(middle(180, 103), red)
        // At its end and until the next move, the diamond, as a path written so draws it.
        let held = try pixels(s, 2.5)
        let written = try pixels(try loadDrawing(text: "size = [400, 300]\n\n[[shape]]\nkind = \"path\"\nd = \"\(diamond)\"\nbox = [100, 100]\ncolor = \"#ff0000\"\nat = [200, 150]\nsize = [100, 100]\nshadow = false\n", at: url), 0)
        for (x, y) in [(153, 103), (240, 110), (200, 102), (248, 150), (200, 150), (170, 120)] {
            XCTAssertEqual(held(x, y), written(x, y), "\(x), \(y)")
        }
        // The second move starts from the diamond and ends on the square.
        let back = try pixels(s, 4.5)
        XCTAssertEqual(back(153, 103), red)
        XCTAssertEqual(back(247, 197), red)
    }

    func testAMorphingPathWithARadiusIsRoundedInEachFrame() throws {
        let diamond = "M 50 0 L 100 50 L 50 100 L 0 50 Z"
        let s = try scene("radius = 20\nmove = { at = 1, dur = 1, d = \"\(diamond)\", ease = \"linear\" }")
        let sharp = try scene("move = { at = 1, dur = 1, d = \"\(diamond)\", ease = \"linear\" }")
        let ground = try pixels(try loadDrawing(text: "size = [400, 300]\n", at: url), 0)
        // It morphs through every frame.
        for i in 0...40 { _ = try s.image(at: Double(i) / 10, panels: []) }
        // At the start the square's corner (150, 100) is rounded off.
        XCTAssertEqual(try pixels(s, 0.5)(152, 102), ground(152, 102))
        XCTAssertEqual(try pixels(sharp, 0.5)(152, 102), "#ff0000")
        // Halfway, a square turned on corners (175, 100), (250, 125), (225, 200), (150, 175): 4 px in from its top
        // corner it is filled when sharp and rounded off with a radius.
        XCTAssertEqual(try pixels(sharp, 1.5)(177, 104), "#ff0000")
        XCTAssertEqual(try pixels(s, 1.5)(177, 104), ground(177, 104))
        XCTAssertEqual(try pixels(s, 1.5)(200, 150), "#ff0000")
    }

    func testAMorphWithFewerSegmentsSplitsAndStillLands() throws {
        // A triangle of three sides becomes the five-sided square written with a midpoint on its top.
        let s = try loadDrawing(text: """
            size = [400, 300]
            end = 3

            [[shape]]
            kind = "path"
            d = "M 50 0 L 100 100 L 0 100 Z"
            box = [100, 100]
            color = "#ff0000"
            at = [200, 150]
            size = [100, 100]
            shadow = false
            move = { at = 0, dur = 1, d = "M 0 0 H 50 H 100 V 100 H 0 Z" }
            """, at: url)
        let px = try pixels(s, 2)
        XCTAssertEqual(px(153, 103), "#ff0000")
        XCTAssertEqual(px(247, 103), "#ff0000")
    }

    func testWhatAMorphRefuses() {
        func message(_ move: String, kind: String = "") -> String {
            do { _ = try scene(move); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message("move = { at = 1, d = \"M 0 0 H 9 Z M 20 20 H 30 Z\" }"),
                       "`shape[0].move.d` has 2 subpaths, and the outline it morphs from has 1: a morph pairs subpaths in order, so the two must have as many")
        XCTAssertEqual(message("move = { at = 1, d = \"M 0 0 H 9 V 9\" }"),
                       "`shape[0].move.d`: its subpath 1 is open, and the outline it morphs from has subpath 1 closed: each pair must be open or closed alike")
        XCTAssertEqual(message("move = [{ at = 1, d = \"M 0 0 H 9 Z\" }, { at = 2, d = \"M 0 0 C 1 2\" }]"),
                       "`shape[0].move[1].d`: a number after `C` at offset 11")
        do {
            _ = try loadDrawing(text: "size = [400, 300]\nend = 2\n[[shape]]\nkind = \"rect\"\nat = [100, 100]\nsize = [50, 50]\nmove = { at = 1, d = \"M 0 0 H 9\" }\n", at: url)
            XCTFail("a rect morphed")
        } catch {
            XCTAssertEqual("\(error)", "`shape[0].move.d`: only a `path` has an outline to morph; this is a `rect`")
        }
    }
}
