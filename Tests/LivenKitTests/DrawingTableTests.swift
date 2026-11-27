import XCTest
@testable import LivenKit

/// A style's `[drawing]` table: the line, detail and light edge a look draws with at each height, its built-in
/// values, how a style writes over them, and a stroke width named by them.
final class DrawingTableTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func style(_ text: String) throws -> Style {
        try Style(Table(try TOML.parse(text), path: "style"))
    }

    private func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    /// The built-in values are the sizes the Tooled manner settled on, at 240, 96, 48 and 24 px.
    func testBuiltInValuesAreTheSizesTable() {
        let d = Style().drawing
        for (h, line, edge, offset, tone) in [(240.0, 6.0, 4.0, [3.0, 3.5], 1.0), (96.0, 4.0, 2.5, [2.0, 2.5], 0.85), (48.0, 1.5, 1.0, [0.75, 1.0], 0.7), (24.0, 1.0, 0.75, [0.5, 0.75], 0.6)] as [(Double, Double, Double, [Double], Double)] {
            XCTAssertEqual(d.line(at: h), line, "line at \(h)")
            XCTAssertEqual(d.edge(at: h), edge, "edge at \(h)")
            XCTAssertEqual(d.edgeOffset(at: h), offset, "offset at \(h)")
            XCTAssertEqual(d.edgeTone(at: h), tone, "tone at \(h)")
        }
        XCTAssertEqual(d.detail(at: 240), 4)
        XCTAssertEqual(d.detail(at: 96), 16.0 / 6, accuracy: 1e-12)
        // The fine line is half the line at the large register, and keeps that proportion in a row that leaves it out.
        XCTAssertEqual(d.fine(at: 240), 3)
        XCTAssertEqual(d.fine(at: 96), 2, accuracy: 1e-12)
    }

    func testInterpolatesBetweenRowsAndHoldsAtTheEnds() {
        let d = Style().drawing
        let line: Double = 4 + 2 * 64 / 144
        XCTAssertEqual(d.line(at: 160), line, accuracy: 1e-12)
        let down: Double = 1 + 1.5 * 24 / 48
        XCTAssertEqual(d.edgeOffset(at: 72)[1], down, accuracy: 1e-12)
        XCTAssertEqual(d.line(at: 300), 6)
        XCTAssertEqual(d.line(at: 10), 1)
        XCTAssertEqual(d.edgeTone(at: 10), 0.6)
        // A row that leaves out the tone has the top-level tone, which is 1 unless a style says otherwise.
        XCTAssertEqual(try style("[drawing]\nedge_tone = 0.5\n[[drawing.size]]\nheight = 100\nline = 5\n").drawing.edgeTone(at: 100), 0.5)
        XCTAssertTrue(message { _ = try style("[drawing]\nedge_tone = 2\n") }.contains("is the light edge's opacity, 0 to 1"))
    }

    func testAStyleOverridesKeyByKeyAndRowsWhole() throws {
        let wider = try style("[drawing]\nline = 8\n").drawing
        XCTAssertEqual(wider.line, 8)
        XCTAssertEqual(wider.edge, 4)
        XCTAssertEqual(wider.sizes, Style().drawing.sizes)
        // A row that leaves out detail, edge and offset has its line times the top-level value over the top-level line.
        XCTAssertEqual(wider.detail(at: 96), 2.0, accuracy: 1e-12)

        let own = try style("[drawing]\n[[drawing.size]]\nheight = 120\nline = 5\n").drawing
        XCTAssertEqual(own.sizes, [Style.Drawing.Row(height: 120, line: 5)])
        XCTAssertEqual(own.line(at: 24), 5)
        XCTAssertEqual(own.edge(at: 120), 20.0 / 6, accuracy: 1e-12)
        XCTAssertEqual(own.edgeOffset(at: 120), [2.5, 17.5 / 6])
    }

    func testRefusals() {
        XCTAssertEqual(message { _ = try style("[drawing]\nweight = 3\n") },
                       "`style.drawing.weight` is not a key here (known: detail, edge, edge_offset, edge_tone, fine, height, line, size, wobble)")
        XCTAssertEqual(message { _ = try style("[drawing]\n[[drawing.size]]\nheight = 240\nline = 5\n") },
                       "`style.drawing.size[0].height` is 240, not below `style.drawing.height` (240): a row is a smaller size")
        XCTAssertEqual(message { _ = try style("[drawing]\n[[drawing.size]]\nheight = 90\nline = 5\n[[drawing.size]]\nheight = 90\nline = 4\n") },
                       "`style.drawing.size[1].height` is 90, the height of another row: a size has one row")
        XCTAssertEqual(message { _ = try style("[drawing]\nedge_offset = [1, 2, 3]\n") }, "`style.drawing.edge_offset` must be a list of 2 numbers")
        XCTAssertEqual(message { _ = try style("[drawing]\nedge = 0\n") }, "`style.drawing.edge` is more than 0, in pixels")
        XCTAssertEqual(message { _ = try style("[drawing]\n[[drawing.size]]\nheight = 90\n") }, "`style.drawing.size[0].line` is missing")
        // A smaller top height takes the built-in rows above it with it only when the style gives rows of its own.
        XCTAssertEqual(message { _ = try style("[drawing]\nheight = 90\n") },
                       "`style.drawing.size[0].height` is 96, not below `style.drawing.height` (90): a row is a smaller size")
    }

    /// `wobble` is how far a moving outline strays: 0 unless a style says, refused below 0, and one value of the look,
    /// never a size row's.
    func testWobbleIsOneValueOfTheLook() throws {
        XCTAssertEqual(Style().drawing.wobble, 0)
        XCTAssertEqual(try style("[drawing]\nwobble = 2.5\n").drawing.wobble, 2.5)
        XCTAssertEqual(try style("[drawing]\nwobble = 0\n").drawing.wobble, 0)
        XCTAssertEqual(message { _ = try style("[drawing]\nwobble = -1\n") },
                       "`style.drawing.wobble` is how far a moving outline strays, in pixels, not below 0")
        XCTAssertEqual(message { _ = try style("[drawing]\n[[drawing.size]]\nheight = 90\nline = 5\nwobble = 2\n") },
                       "`style.drawing.size[0].wobble` is not a key here (known: detail, edge, edge_offset, edge_tone, fine, height, line)")
    }

    private func bytes(_ stroke: String, style: String = "") throws -> Data {
        let text = "size = [200, 120]\n\(style)\n[[shape]]\nkind = \"rect\"\nat = [100, 60]\nsize = [120, 60]\nfill = false\nstroke = \"#00ff00\"\nstroke_width = \(stroke)\nshadow = false\n"
        let d = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
        return try XCTUnwrap(try d.image(at: 0, panels: []).dataProvider?.data as Data?)
    }

    func testNamedWidthDrawsAsItsNumber() throws {
        XCTAssertEqual(try bytes("\"line\""), try bytes("6"))
        XCTAssertEqual(try bytes("\"detail\""), try bytes("4"))
        XCTAssertNotEqual(try bytes("\"line\""), try bytes("\"detail\""))
        XCTAssertEqual(try bytes("\"fine\""), try bytes("3"))
        XCTAssertEqual(try bytes("\"fine\"", style: "[style.drawing]\nfine = 2\n"), try bytes("2"))
        // The style's own line is the one drawn.
        XCTAssertEqual(try bytes("\"line\"", style: "[style.drawing]\nline = 9\n"), try bytes("9"))
        XCTAssertEqual(message { _ = try self.bytes("\"thick\"") }, "`shape[0].stroke_width` is a width in pixels, or `line`, `detail` or `fine`")
        XCTAssertEqual(message { _ = try self.bytes("0") }, "`shape[0].stroke_width` is more than 0: the stroke's width in pixels")
    }
}
