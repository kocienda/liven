import CoreGraphics
import CoreText
import XCTest
@testable import LivenKit

/// The pen maker: where a pen goes to write a glyph, read from the glyph's shape by rule. Outlines drawn here hold
/// the rules one at a time; the Mac's Helvetica, which every Mac carries, holds them on real letters.
final class HandwritingTests: XCTestCase {
    // MARK: outlines drawn here, y up

    func rect(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, into p: CGMutablePath) {
        p.addRect(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
    }

    /// Rectangles joined into one filled shape, as a glyph's contours are.
    func shape(_ rects: [(Double, Double, Double, Double)]) -> CGPath {
        let p = CGMutablePath()
        for r in rects { rect(r.0, r.1, r.2, r.3, into: p) }
        return p
    }

    /// A ring: the outer ellipse and the inner one wound the other way, so the middle is empty.
    func ring() -> CGPath {
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: 0, y: 0, width: 100, height: 120))
        p.addEllipse(in: CGRect(x: -80, y: 20, width: 60, height: 80), transform: CGAffineTransform(scaleX: -1, y: 1))
        return p
    }

    func pen(_ outline: CGPath) -> PenPath { Handwriting.pen(outline) }

    func first(_ s: PenPath.Stroke) -> CGPoint { s.points.first! }
    func last(_ s: PenPath.Stroke) -> CGPoint { s.points.last! }

    func testAnUprightIsOneStrokeDrawnDownward() {
        let l = pen(shape([(40, 0, 60, 200)]))
        XCTAssertFalse(l.wipe)
        XCTAssertEqual(l.strokes.count, 1)
        let s = l.strokes[0]
        XCTAssertGreaterThan(first(s).y, last(s).y + 150)
        XCTAssertEqual(first(s).x, 50, accuracy: 3)
        // The width kept is half the stem's.
        XCTAssertEqual(s.radii[s.radii.count / 2], 10, accuracy: 2)
        XCTAssertEqual(s.start, 0)
        XCTAssertEqual(s.end, 1)
    }

    func testADotComesAfterTheStroke() {
        let i = pen(shape([(40, 0, 60, 120), (40, 150, 60, 170)]))
        XCTAssertEqual(i.strokes.count, 2)
        XCTAssertGreaterThan(first(i.strokes[0]).y, last(i.strokes[0]).y + 80)
        XCTAssertGreaterThan(first(i.strokes[1]).y, 140)
        XCTAssertTrue(i.strokes[1].lifted)
    }

    func testACrossbarThroughAStemIsDrawnLastAndRightward() {
        let t = pen(shape([(40, 0, 60, 200), (0, 130, 100, 150)]))
        XCTAssertEqual(t.strokes.count, 2)
        let stem = t.strokes[0], bar = t.strokes[1]
        XCTAssertGreaterThan(first(stem).y, last(stem).y + 150)
        XCTAssertLessThan(first(bar).x + 70, last(bar).x)
        XCTAssertEqual(first(bar).y, 140, accuracy: 4)
    }

    func testABarBetweenTwoStemsComesAfterBoth() {
        let h = pen(shape([(0, 0, 20, 200), (80, 0, 100, 200), (20, 90, 80, 110)]))
        XCTAssertEqual(h.strokes.count, 3)
        XCTAssertLessThan(first(h.strokes[0]).x, 20)
        XCTAssertGreaterThan(first(h.strokes[1]).x, 80)
        for s in h.strokes[0...1] { XCTAssertGreaterThan(first(s).y, last(s).y + 150) }
        XCTAssertLessThan(first(h.strokes[2]).x, last(h.strokes[2]).x)
        XCTAssertEqual(first(h.strokes[2]).y, 100, accuracy: 4)
    }

    func testALoopStartsAtItsTopAndRunsCounterClockwise() {
        let o = pen(ring())
        XCTAssertEqual(o.strokes.count, 1)
        let s = o.strokes[0]
        XCTAssertEqual(first(s).y, s.points.map(\.y).max()!, accuracy: 3)
        XCTAssertEqual(first(s).x, last(s).x, accuracy: 3)
        // Counter-clockwise from the top: it heads left first.
        XCTAssertLessThan(s.points[3].x, first(s).x)
    }

    func testAStrokeThatStartsWhereTheLastEndedIsNotLifted() {
        typealias F = Handwriting.Found
        let down = F(points: [CGPoint(x: 0, y: 100), CGPoint(x: 0, y: 0)], radii: [5, 5], closed: false)
        let on = F(points: [CGPoint(x: 1, y: 0), CGPoint(x: 61, y: 0)], radii: [5, 5], closed: false)
        let away = F(points: [CGPoint(x: 80, y: 100), CGPoint(x: 80, y: 0)], radii: [5, 5], closed: false)
        let timed = Handwriting.timed([down, on, away], size: 100)
        XCTAssertEqual(timed.map(\.lifted), [false, false, true])
        // Time by length, with a lift's worth before the third alone: 100 + 60 + 12 + 100.
        XCTAssertEqual(timed[0].end, 100.0 / 272, accuracy: 1e-9)
        XCTAssertEqual(timed[1].start, timed[0].end, accuracy: 1e-9)
        XCTAssertEqual(timed[2].start, 172.0 / 272, accuracy: 1e-9)
        XCTAssertEqual(timed[2].end, 1)
    }

    func testAnOutlineWithNoMiddleLineIsWipedOn() {
        XCTAssertTrue(pen(CGMutablePath()).wipe)
        let line = CGMutablePath()
        line.move(to: .zero)
        line.addLine(to: CGPoint(x: 100, y: 0))
        XCTAssertTrue(pen(line).wipe)
        XCTAssertTrue(pen(line).strokes.isEmpty)
    }

    func testTheShareReachedGrowsWithTime() {
        let h = pen(shape([(0, 0, 20, 200), (80, 0, 100, 200), (20, 90, 80, 110)]))
        XCTAssertTrue(h.reached(0).isEmpty)
        XCTAssertEqual(h.reached(1).count, 3)
        let mid = h.reached(h.strokes[0].end / 2)
        XCTAssertEqual(mid.count, 1)
        XCTAssertEqual(mid[0].points.last!.y, 100, accuracy: 15)
        // Scaled and moved as a glyph is, the radii scale with it.
        let half = h.applying(CGAffineTransform(a: 0.5, b: 0, c: 0, d: -0.5, tx: 10, ty: 200))
        XCTAssertEqual(half.strokes[0].radii[3], h.strokes[0].radii[3] / 2, accuracy: 1e-9)
        XCTAssertEqual(half.strokes[0].points[0].x, h.strokes[0].points[0].x / 2 + 10, accuracy: 1e-9)
    }

    // MARK: Helvetica

    func glyph(_ c: Character, _ name: String = "Helvetica") -> (CTFont, CGGlyph) {
        let font = CTFontCreateWithName(name as CFString, 100, nil)
        var chars = Array(String(c).utf16), g = [CGGlyph](repeating: 0, count: chars.count)
        XCTAssertTrue(CTFontGetGlyphsForCharacters(font, &chars, &g, chars.count))
        return (font, g[0])
    }

    func helvetica(_ c: Character) -> PenPath {
        let (font, g) = glyph(c)
        return Handwriting.pen(font, glyph: g)
    }

    func testHelveticasLettersAreWrittenByTheRules() {
        let l = helvetica("l")
        XCTAssertEqual(l.strokes.count, 1)
        XCTAssertGreaterThan(first(l.strokes[0]).y, last(l.strokes[0]).y)

        let i = helvetica("i")
        XCTAssertEqual(i.strokes.count, 2)
        XCTAssertGreaterThan(first(i.strokes[1]).y, first(i.strokes[0]).y)

        let o = helvetica("o")
        XCTAssertEqual(o.strokes.count, 1)
        XCTAssertLessThan(o.strokes[0].points[3].x, first(o.strokes[0]).x)

        let t = helvetica("t")
        XCTAssertEqual(t.strokes.count, 2)
        let bar = t.strokes[1]
        XCTAssertLessThan(first(bar).x, last(bar).x)
        XCTAssertEqual(first(bar).y, last(bar).y, accuracy: 20)
        // The bar's short left arm is kept, so it starts left of the stem, near the letter's left edge.
        XCTAssertLessThan(first(bar).x, t.bounds.minX + 60)
        // Against Helvetica Bold's wider stem both arms are short, and the bar is kept all the same.
        let (boldFont, boldT) = glyph("t", "Helvetica-Bold")
        let bold = Handwriting.pen(boldFont, glyph: boldT)
        XCTAssertEqual(bold.strokes.count, 2)
        XCTAssertLessThan(first(bold.strokes[1]).x, bold.bounds.minX + 60)
        XCTAssertGreaterThan(last(bold.strokes[1]).x, bold.bounds.maxX - 60)

        let h = helvetica("H")
        XCTAssertEqual(h.strokes.count, 3)
        XCTAssertLessThan(first(h.strokes[0]).x, first(h.strokes[1]).x)
        XCTAssertLessThan(first(h.strokes[2]).x, last(h.strokes[2]).x)
        for p in [l, i, o, t, h] {
            XCTAssertFalse(p.wipe)
            XCTAssertEqual(p.strokes.last?.end, 1)
        }
        // In the font's units per em, 2048 for Helvetica, whose `l` stands 1469 units tall.
        XCTAssertEqual(l.bounds.height, 1469, accuracy: 1)
    }

    func testABowlOnAStemsLeftIsWrittenFirstAndOneOnItsRightAfter() {
        func avenir(_ c: Character) -> PenPath {
            let (font, g) = glyph(c, "Avenir-Roman")
            return Handwriting.pen(font, glyph: g)
        }
        func mid(_ s: PenPath.Stroke) -> Double { s.points.reduce(0) { $0 + $1.x } / Double(s.points.count) }
        for c: Character in ["d", "g"] {
            let p = avenir(c)
            XCTAssertEqual(p.strokes.count, 2, "\(c)")
            // The bowl, on the left, before the stem (whose tail, in a `g`, reaches further left than the bowl).
            XCTAssertLessThan(mid(p.strokes[0]), mid(p.strokes[1]), "\(c)")
        }
        let b = avenir("b")
        XCTAssertEqual(b.strokes.count, 2)
        XCTAssertLessThan(mid(b.strokes[0]), mid(b.strokes[1]))
    }

    func testTheSameGlyphGivesTheSamePenPath() {
        let (font, g) = glyph("H")
        let units = CTFontCreateCopyWithAttributes(font, CGFloat(CTFontGetUnitsPerEm(font)), nil, nil)
        let outline = CTFontCreatePathForGlyph(units, g, nil)!
        XCTAssertEqual(Handwriting.pen(outline), Handwriting.pen(outline))
        XCTAssertEqual(Handwriting.pen(font, glyph: g), Handwriting.pen(outline))
        // Kept per font and glyph, whatever size the font asked with.
        XCTAssertEqual(Handwriting.pen(CTFontCreateWithName("Helvetica" as CFString, 12, nil), glyph: g), Handwriting.pen(outline))
    }
}
