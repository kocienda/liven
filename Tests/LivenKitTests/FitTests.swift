import AppKit
import XCTest
@testable import LivenKit

/// Text fitted to a place by the width the `text` shape draws it at: a fitted line stays inside its place as drawn,
/// a name too long is cut with `…`, and secondary text wraps to two lines.
final class FitTests: XCTestCase {
    func env(_ style: String = "tug") throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: style, dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    /// The ink of `text` as drawn: the box its glyphs' outlines make.
    func ink(_ text: String, font: NSFont, size: Double, align: WordAlign) -> CGRect {
        wordOutlines(text, font: font, left: 0, right: 0, size: size, align: align).reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }
    }

    func testAFittedLineStaysInItsPlaceAsDrawn() throws {
        for (style, mono) in [("tug", false), ("neomod", false), (TooledPreset.name, false), ("tug", true)] {
            let e = try env(style)
            for size in [14.0, 40.0] {
                let font = Fit.font(e, size: size, mono: mono)
                for text in ["Keymap", "Save handler", "Wavy jig AWT", "documents"] {
                    let w = Fit.width(text, font: font)
                    XCTAssertGreaterThan(w, 0)
                    let left = ink(text, font: font, size: size, align: .left)
                    XCTAssertGreaterThanOrEqual(Double(left.minX), -0.5, "\(style) \(text)")
                    XCTAssertLessThanOrEqual(Double(left.maxX), w + 0.5, "\(style) \(text)")
                    let center = ink(text, font: font, size: size, align: .center)
                    XCTAssertGreaterThanOrEqual(Double(center.minX), -(w / 2 + 0.5), "\(style) \(text)")
                    XCTAssertLessThanOrEqual(Double(center.maxX), w / 2 + 0.5, "\(style) \(text)")
                }
            }
        }
    }

    func testTheCodeFaceIsTheBuiltInMonoAndWidthGrowsWithSize() throws {
        let e = try env()
        XCTAssertEqual(Fit.font(e, size: 20, mono: true).fontName, Fit.mono)
        let small = Fit.width("Buffer", font: Fit.font(e, size: 10, mono: false))
        let large = Fit.width("Buffer", font: Fit.font(e, size: 20, mono: false))
        XCTAssertEqual(large, small * 2, accuracy: 0.5)
        XCTAssertGreaterThan(Fit.lineHeight(font: Fit.font(e, size: 20, mono: false)), 20)
    }

    func testANameThatFitsIsWholeAndOneThatDoesNotIsCutToFit() throws {
        let font = Fit.font(try env(), size: 20, mono: false)
        let whole = Fit.cut("Editor", font: font, within: 400)
        XCTAssertEqual(whole.text, "Editor")
        XCTAssertFalse(whole.cut)
        let limit = Fit.width("Authenti", font: font)
        let cut = Fit.cut("Authentication service", font: font, within: limit)
        XCTAssertTrue(cut.cut)
        XCTAssertTrue(cut.text.hasSuffix("…"))
        XCTAssertTrue("Authentication service".hasPrefix(String(cut.text.dropLast())))
        XCTAssertLessThanOrEqual(Fit.width(cut.text, font: font), limit)
        // A start never ends on a space before its ellipsis.
        let spaced = Fit.cut("Save handler", font: font, within: Fit.width("Save h", font: font))
        XCTAssertFalse(spaced.text.contains(" …"))
        // Nothing fits: the ellipsis alone.
        XCTAssertEqual(Fit.cut("Editor", font: font, within: 1).text, "…")
    }

    func testSecondaryTextWrapsToTwoLinesTheSecondCut() throws {
        let font = Fit.font(try env(), size: 20, mono: false)
        let within = Fit.width("checks the token", font: font)
        let short = Fit.wrap("the browser", font: font, within: within)
        XCTAssertEqual(short.lines, ["the browser"])
        XCTAssertFalse(short.cut)
        let two = Fit.wrap("checks the token before the body", font: font, within: within)
        XCTAssertEqual(two.lines.count, 2)
        XCTAssertFalse(two.cut)
        let long = Fit.wrap("checks the token and then reads the body against the schema it was given", font: font, within: within)
        XCTAssertEqual(long.lines.count, 2)
        XCTAssertTrue(long.cut)
        XCTAssertTrue(long.lines[1].hasSuffix("…"))
        for line in long.lines { XCTAssertLessThanOrEqual(Fit.width(line, font: font), within) }
        XCTAssertEqual(Fit.wrap("", font: font, within: within).lines, [])
        XCTAssertEqual(Fit.wrap("   ", font: font, within: within).lines, [])
    }

    func testAWordWiderThanALineIsCutOnItsOwnAndNeverTwice() throws {
        let font = Fit.font(try env(), size: 20, mono: false)
        let within = Fit.width("token", font: font)
        let wrapped = Fit.wrap("supercalifragilistic tokens remain here", font: font, within: within)
        XCTAssertTrue(wrapped.cut)
        XCTAssertLessThanOrEqual(wrapped.lines.count, 2)
        XCTAssertTrue(wrapped.lines[0].hasSuffix("…"))
        for line in wrapped.lines {
            XCTAssertLessThanOrEqual(Fit.width(line, font: font), within)
            XCTAssertFalse(line.contains("……"))
        }
        let alone = Fit.wrap("supercalifragilistic", font: font, within: within, lines: 1)
        XCTAssertEqual(alone.lines.count, 1)
        XCTAssertFalse(alone.lines[0].contains("……"))
    }
}
