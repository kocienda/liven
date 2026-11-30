import XCTest
@testable import LivenKit

/// An SVG drawing converted once into a cast member of `path` shapes (`SVGImport`): each element it takes, transforms
/// flattened, paint inherited and written as hex, gradients inline, a clip path as a hidden outline, and what it
/// cannot carry counted; and the cast member it writes loads and draws as the drawing did.
final class SVGImportTests: XCTestCase {
    private func svg(_ body: String, viewBox: String = "0 0 100 100") -> String {
        "<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:xlink=\"http://www.w3.org/1999/xlink\" viewBox=\"\(viewBox)\">\n\(body)\n</svg>\n"
    }

    private func imported(_ text: String) throws -> SVGImport {
        try SVGImport(data: Data(text.utf8), named: "test.svg")
    }

    /// The cast member's shapes as tables, in order.
    private func shapes(_ i: SVGImport) throws -> [[String: Any]] {
        try XCTUnwrap(try SceneFile(text: i.text).value(at: "shape") as? [[String: Any]])
    }

    private func one(_ body: String, viewBox: String = "0 0 100 100") throws -> [String: Any] {
        let s = try shapes(try imported(svg(body, viewBox: viewBox)))
        XCTAssertEqual(s.count, 1)
        return try XCTUnwrap(s.first)
    }

    func testEachElementIsOnePathInABoxOfItsBoundsAboutTheViewBoxsCenter() throws {
        let rect = try one("<rect x=\"10\" y=\"20\" width=\"30\" height=\"40\" fill=\"red\"/>")
        XCTAssertEqual(rect["kind"] as? String, "path")
        XCTAssertEqual(rect["d"] as? String, "M 0 0 L 30 0 L 30 40 L 0 40 Z")
        XCTAssertEqual(rect["box"] as? [Int], [30, 40])
        XCTAssertEqual(rect["size"] as? [Int], [30, 40])
        XCTAssertEqual(rect["at"] as? [Int], [-25, -10])
        XCTAssertEqual(rect["color"] as? String, "#ff0000")
        XCTAssertEqual(rect["shadow"] as? Bool, false)

        let rounded = try one("<rect x=\"0\" y=\"0\" width=\"20\" height=\"10\" rx=\"5\"/>")
        XCTAssertEqual(rounded["d"] as? String, "M 5 0 L 15 0 C 17.76 0 20 2.24 20 5 L 20 5 C 20 7.76 17.76 10 15 10 L 5 10 C 2.24 10 0 7.76 0 5 L 0 5 C 0 2.24 2.24 0 5 0 Z")
        XCTAssertEqual(rounded["color"] as? String, "#000000", "an element with no fill is filled black, as SVG fills it")

        let circle = try one("<circle cx=\"50\" cy=\"50\" r=\"10\"/>")
        XCTAssertEqual(circle["box"] as? [Int], [20, 20])
        XCTAssertEqual(circle["at"] as? [Int], [0, 0])
        XCTAssertTrue((circle["d"] as? String)?.hasPrefix("M 20 10 C 20 15.52") == true)

        let ellipse = try one("<ellipse cx=\"50\" cy=\"40\" rx=\"20\" ry=\"10\"/>")
        XCTAssertEqual(ellipse["box"] as? [Int], [40, 20])
        XCTAssertEqual(ellipse["at"] as? [Int], [0, -10])

        // A line has no inside to fill, and a level one a box a pixel deep.
        let line = try one("<line x1=\"10\" y1=\"30\" x2=\"90\" y2=\"30\" stroke=\"blue\" stroke-width=\"4\"/>")
        XCTAssertEqual(line["d"] as? String, "M 0 0.5 L 80 0.5")
        XCTAssertEqual(line["box"] as? [Int], [80, 1])
        XCTAssertNil(line["color"])
        XCTAssertEqual(line["stroke"] as? String, "#0000ff")
        XCTAssertEqual(line["stroke_width"] as? Int, 4)
        XCTAssertEqual(line["cap"] as? String, "butt", "SVG's default ends, which are not Liven's")
        XCTAssertEqual(line["join"] as? String, "miter")

        let polyline = try one("<polyline points=\"0,0 10,10 20,0\" fill=\"none\" stroke=\"black\"/>")
        XCTAssertEqual(polyline["d"] as? String, "M 0 0 L 10 10 L 20 0")
        let polygon = try one("<polygon points=\"0 0 10 10 20-5\"/>")
        XCTAssertEqual(polygon["d"] as? String, "M 0 5 L 10 15 L 20 0 Z")

        let path = try one("<path d=\"M10 10h20v20z\" fill=\"#0f0\"/>")
        XCTAssertEqual(path["d"] as? String, "M 0 0 L 20 0 L 20 20 Z")
        XCTAssertEqual(path["color"] as? String, "#00ff00")
    }

    func testTransformsAreFlattenedThroughNestedGroups() throws {
        let s = try one("""
        <g transform="translate(50 50)">
          <g transform="scale(2) rotate(90)">
            <rect x="0" y="0" width="10" height="5" fill="none" stroke="red" stroke-width="1.5"/>
          </g>
        </g>
        """)
        // Rotated a quarter turn, then doubled: x from -10 to 0, y from 0 to 20, about the frame point (50, 50).
        XCTAssertEqual(s["box"] as? [Int], [10, 20])
        XCTAssertEqual(s["at"] as? [Int], [-5, 10])
        XCTAssertEqual(s["d"] as? String, "M 10 0 L 10 20 L 0 20 L 0 0 Z")
        XCTAssertEqual(s["stroke_width"] as? Int, 3, "a stroke's width is scaled with the shape")
        XCTAssertNil(s["color"])

        // A matrix, and `use` placed at its x and y after its own transform.
        let used = try shapes(try imported(svg("""
        <defs><rect id="r" width="10" height="10"/></defs>
        <use href="#r" x="20" y="30" transform="matrix(1 0 0 1 5 5)"/>
        <use xlink:href="#r" x="60" y="60"/>
        """)))
        XCTAssertEqual(used.map { $0["at"] as? [Int] }, [[-20, -10], [15, 15]])
    }

    func testPaintIsInheritedAndAStyleAttributeWins() throws {
        let s = try shapes(try imported(svg("""
        <g fill="red" stroke="green" style="stroke-width: 3; stroke-linecap: round" opacity="0.5">
          <rect width="10" height="10" style="fill: #00f"/>
          <rect width="10" height="10" fill-opacity="0.5" stroke="none"/>
          <path d="M0 0 L10 0 L10 10 Z M2 2 L8 2 L8 8 Z" fill-rule="evenodd" stroke-dasharray="2 1 3" stroke-linejoin="bevel"/>
          <rect width="10" height="10" color="#123456" fill="currentColor" stroke="none" opacity="0"/>
          <rect width="10" height="10" fill="none" stroke="none"/>
        </g>
        """)))
        XCTAssertEqual(s.count, 3, "nothing is written for what draws nothing")
        XCTAssertEqual(s[0]["color"] as? String, "#0000ff80", "the group's opacity is the color's")
        XCTAssertEqual(s[0]["stroke"] as? String, "#00800080")
        XCTAssertEqual(s[0]["stroke_width"] as? Int, 3)
        XCTAssertNil(s[0]["cap"], "round is Liven's own default")
        XCTAssertEqual(s[1]["color"] as? String, "#ff000040")
        XCTAssertNil(s[1]["stroke"])
        XCTAssertEqual(s[2]["rule"] as? String, "evenodd")
        XCTAssertEqual(s[2]["dash"] as? [Int], [2, 1, 3, 2, 1, 3], "an odd list is repeated, as SVG repeats it")
        XCTAssertEqual(s[2]["join"] as? String, "bevel")

        let current = try one("<rect width=\"10\" height=\"10\" color=\"rgb(255, 128, 0)\" fill=\"currentColor\"/>")
        XCTAssertEqual(current["color"] as? String, "#ff8000")
    }

    func testAGradientIsWrittenInlineAtTheAngleItsEndsMake() throws {
        let s = try shapes(try imported(svg("""
        <defs>
          <linearGradient id="base"><stop offset="0" stop-color="red"/><stop offset="100%" stop-color="blue" stop-opacity="0.5"/></linearGradient>
          <linearGradient id="down" href="#base" x1="0" y1="0" x2="0" y2="1"/>
          <linearGradient id="three" x2="1" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="0.5" style="stop-color: black"/><stop offset="1" stop-color="#fff"/></linearGradient>
          <radialGradient id="glow"><stop offset="0.2" stop-color="yellow"/><stop offset="1" stop-color="orange"/></radialGradient>
        </defs>
        <rect width="20" height="10" fill="url(#base)"/>
        <rect width="20" height="10" fill="url(#down)"/>
        <rect width="20" height="10" fill="url(#three)"/>
        <circle cx="50" cy="50" r="10" fill="url(#glow)"/>
        <rect width="20" height="10" fill="url(#missing) green"/>
        """)))
        let base = try XCTUnwrap(s[0]["color"] as? [String: Any])
        XCTAssertEqual(base["from"] as? String, "#ff0000")
        XCTAssertEqual(base["to"] as? String, "#0000ff80")
        XCTAssertEqual(base["angle"] as? Int, 0)
        let down = try XCTUnwrap(s[1]["color"] as? [String: Any])
        XCTAssertEqual(down["angle"] as? Int, 90, "the stops come from the gradient its href names")
        XCTAssertEqual(down["from"] as? String, "#ff0000")
        // Corner to corner of a box twice as wide as it is deep.
        let three = try XCTUnwrap(s[2]["color"] as? [String: Any])
        XCTAssertEqual(three["angle"] as? Double, 26.57)
        XCTAssertEqual((three["stops"] as? [[Any]])?.map { $0[1] as? String }, ["#ffffff", "#000000", "#ffffff"])
        let glow = try XCTUnwrap(s[3]["color"] as? [String: Any])
        XCTAssertEqual(glow["radial"] as? Bool, true)
        XCTAssertEqual((glow["stops"] as? [[Any]])?.map { Table.double($0[0]) }, [0.2, 1])
        XCTAssertEqual(s[4]["color"] as? String, "#008000", "a paint whose url names nothing takes its fallback")
    }

    func testAClipPathIsAHiddenOutlineTheClippedShapesName() throws {
        let i = try imported(svg("""
        <defs><clipPath id="half"><rect width="50" height="100"/></clipPath></defs>
        <g clip-path="url(#half)">
          <circle cx="50" cy="50" r="40" fill="red"/>
          <circle cx="50" cy="50" r="20" fill="blue"/>
        </g>
        <rect x="60" width="10" height="10" style="clip-path: url(#nowhere)"/>
        """))
        let s = try shapes(i)
        XCTAssertEqual(s.count, 4, "one clipping outline for the two shapes it clips, and the third unclipped")
        XCTAssertEqual(s[0]["id"] as? String, "clip-1")
        XCTAssertEqual(s[0]["hide"] as? Bool, true)
        XCTAssertNil(s[0]["shadow"])
        XCTAssertEqual(s[0]["box"] as? [Int], [50, 100])
        XCTAssertEqual(s[0]["at"] as? [Int], [-25, 0])
        XCTAssertEqual(s[1]["clip"] as? String, "clip-1")
        XCTAssertEqual(s[2]["clip"] as? String, "clip-1")
        XCTAssertNil(s[3]["clip"])
        XCTAssertEqual(i.skipped.map(\.what), ["clip-path naming no clipPath"])
    }

    func testWhatCannotBeCarriedIsCountedByElement() throws {
        let i = try imported("""
        <?xml version="1.0"?>
        <svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" width="200px" height="100">
          <title>A drawing</title>
          <desc>what it is</desc>
          <inkscape:namedview pagecolor="#fff"/>
          <style>.a { fill: red }</style>
          <defs>
            <filter id="f"><feGaussianBlur stdDeviation="2"/></filter>
            <mask id="m"><rect width="10" height="10" fill="white"/></mask>
            <symbol id="s"><rect width="5" height="5"/></symbol>
          </defs>
          <rect width="10" height="10" filter="url(#f)"/>
          <text x="10" y="10">one<tspan>two</tspan></text>
          <text x="10" y="20">three</text>
          <image href="a.png" width="10" height="10"/>
          <use href="#s"/>
          <use href="#s"/>
          <path d="M 0 0 L 10 10 Q"/>
        </svg>
        """)
        XCTAssertEqual(i.shapes, 1)
        XCTAssertEqual(i.size, CGSize(width: 200, height: 100), "with no viewBox, the width and the height are the box")
        let counts = Dictionary(uniqueKeysWithValues: i.skipped.map { ($0.what, $0.count) })
        XCTAssertEqual(counts, ["filter": 1, "image": 1, "mask": 1, "path whose d cannot be read": 1, "style": 1, "symbol": 1, "text": 2])
        XCTAssertEqual(i.report, ["1 shape in a box of 200 × 100", "not carried: filter ×1, image ×1, mask ×1, path whose d cannot be read ×1, style ×1, symbol ×1, text ×2"])
        XCTAssertEqual(try imported(svg("<rect width=\"1\" height=\"1\"/>")).report.last, "everything in the drawing was carried")
    }

    func testWhatIsNotAnSVGDrawingIsRefused() {
        XCTAssertThrowsError(try imported("<html><body/></html>")) { e in
            XCTAssertTrue("\(e)".contains("its first element is <html>"), "\(e)")
        }
        XCTAssertThrowsError(try imported("not xml at all")) { e in
            XCTAssertTrue("\(e)".contains("test.svg is not an SVG drawing that can be read"), "\(e)")
        }
    }

    func testAHexColorMayCarryItsOpacity() {
        XCTAssertEqual(rgb("#ff000080").alpha, 128.0 / 255, accuracy: 1e-9)
        XCTAssertEqual(rgb("#ff000080", 0.5).alpha, 64.0 / 255, accuracy: 1e-9)
        XCTAssertEqual(rgb("#ff0000").components, rgb("#ff0000ff").components)
        XCTAssertEqual(try Style.load(name: "tug", dir: nil, overrides: [:]).dark("#646464"), "#464646")
        XCTAssertEqual(try Style.load(name: "tug", dir: nil, overrides: [:]).dark("#64646480"), "#46464680")
    }

    /// A cast member's own ids are its own in each use: two uses of an imported drawing are each clipped where they stand.
    func testEachUseOfACastMemberIsClippedByItsOwnOutline() throws {
        let i = try imported(svg("""
        <defs><clipPath id="left"><rect width="50" height="100"/></clipPath></defs>
        <rect width="100" height="100" fill="#00ff00" clip-path="url(#left)"/>
        """))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("svg-uses-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try i.text.write(to: dir.appendingPathComponent("props/half.toml"), atomically: true, encoding: .utf8)
        let d = try loadDrawing(text: """
        size = [400, 200]

        [[shape]]
        cast-member = "half"
        at = [100, 100]

        [[shape]]
        cast-member = "half"
        id = "other"
        at = [300, 100]
        """, at: dir.appendingPathComponent("two.toml"))
        let image = try d.image(at: 0, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        func at(_ x: Int, _ y: Int) -> String {
            let i = ((y * scale) * w + x * scale) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
        XCTAssertEqual(at(80, 100), "#00ff00")
        XCTAssertNotEqual(at(120, 100), "#00ff00")
        XCTAssertEqual(at(280, 100), "#00ff00")
        XCTAssertNotEqual(at(320, 100), "#00ff00")
    }

    /// The cast member it writes loads through `loadDrawing(castMember:)` and draws where the drawing put each thing.
    func testTheWrittenCastMemberDrawsAsTheDrawingDid() throws {
        let i = try imported(svg("""
        <defs><clipPath id="left"><rect width="50" height="100"/></clipPath></defs>
        <rect x="10" y="10" width="30" height="30" fill="#ff0000"/>
        <g transform="translate(60 10)"><rect width="30" height="30" fill="#0000ff"/></g>
        <rect x="0" y="60" width="100" height="30" fill="#00ff00" clip-path="url(#left)"/>
        """))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("svg-import-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("drawing.toml")
        try i.text.write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(try CastMemberFile(contentsOf: url).about, "Imported from test.svg")

        let d = try loadDrawing(castMember: url)
        let origin = d.layout(at: 0).origin
        let image = try d.image(at: 0, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = Double(w) / d.env.width
        // A point of the drawing, measured from its viewBox's top left, as a pixel's color.
        func at(_ x: Double, _ y: Double) -> String {
            let px = Int(((origin.x + x - 50) * scale).rounded()), py = Int(((origin.y + y - 50) * scale).rounded())
            let i = (py * w + px) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
        XCTAssertEqual(at(25, 25), "#ff0000")
        XCTAssertEqual(at(75, 25), "#0000ff")
        XCTAssertEqual(at(25, 75), "#00ff00")
        XCTAssertNotEqual(at(75, 75), "#00ff00", "the clip keeps the green to the left half")
        XCTAssertNotEqual(at(50, 50), "#ff0000")
    }
}
