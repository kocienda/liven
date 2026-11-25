import CoreGraphics
import CoreText
import XCTest
@testable import LivenKit

/// The hand's field and the bend it gives an outline, as pure functions of the outline, the shape and the redraw.
final class WobbleTests: XCTestCase {
    /// A path's elements: each one's type and its points, in order.
    private func elements(_ path: CGPath) -> [(CGPathElementType, [CGPoint])] {
        var out: [(CGPathElementType, [CGPoint])] = []
        path.applyWithBlock { e in
            let count: Int
            switch e.pointee.type {
            case .moveToPoint, .addLineToPoint: count = 1
            case .addQuadCurveToPoint: count = 2
            case .addCurveToPoint: count = 3
            default: count = 0
            }
            out.append((e.pointee.type, (0..<count).map { e.pointee.points[$0] }))
        }
        return out
    }

    private func samePath(_ a: CGPath, _ b: CGPath) -> Bool {
        let x = elements(a), y = elements(b)
        return x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
    }

    private var roundedRect: CGPath { CGPath(roundedRect: CGRect(x: -80, y: -50, width: 160, height: 100), cornerWidth: 18, cornerHeight: 18, transform: nil) }

    private var blob: CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -60))
        p.addCurve(to: CGPoint(x: 70, y: 10), control1: CGPoint(x: 50, y: -70), control2: CGPoint(x: 80, y: -30))
        p.addCurve(to: CGPoint(x: -20, y: 65), control1: CGPoint(x: 60, y: 50), control2: CGPoint(x: 20, y: 70))
        p.addQuadCurve(to: CGPoint(x: 0, y: -60), control: CGPoint(x: -90, y: 0))
        p.closeSubpath()
        return p
    }

    private var glyph: CGPath {
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, 200, nil)
        var g: CGGlyph = 0
        var c: UniChar = UniChar(("g" as Character).asciiValue!)
        XCTAssertTrue(CTFontGetGlyphsForCharacters(font, &c, &g, 1))
        return CTFontCreatePathForGlyph(font, g, nil)!
    }

    func testNoAmplitudeIsThePathItself() {
        let path = blob
        XCTAssertTrue(Wobble(amplitude: 0, seed: 3, step: 7).displace(path) === path)
    }

    func testNoPointStraysPastTheAmplitude() {
        let hand = Wobble(amplitude: 3, seed: 5, step: 2)
        for path in [roundedRect, blob, glyph] {
            // The outline is cut into short pieces before it is bent, and each point of those is what moves.
            let before = elements(Wobble.split(path)), after = elements(hand.displace(path))
            XCTAssertEqual(before.count, after.count)
            var moved = false
            for (a, b) in zip(before, after) {
                XCTAssertEqual(a.0, b.0)
                for (p, q) in zip(a.1, b.1) {
                    let d = hypot(Double(q.x - p.x), Double(q.y - p.y))
                    XCTAssertLessThanOrEqual(d, 3 + 1e-9)
                    if d > 0.01 { moved = true }
                }
            }
            XCTAssertTrue(moved, "the outline is bent")
        }
        // Across the field, no offset is longer than the amplitude.
        for x in stride(from: -200.0, through: 200, by: 7.3) {
            for y in stride(from: -200.0, through: 200, by: 11.1) {
                let v = hand.offset(CGPoint(x: x, y: y))
                XCTAssertLessThanOrEqual(hypot(Double(v.dx), Double(v.dy)), 3 + 1e-9)
            }
        }
    }

    func testTheSameHandBendsTheSameAndAnotherBendsOtherwise() {
        let hand = Wobble(amplitude: 3, seed: 1, step: 4)
        XCTAssertTrue(samePath(hand.displace(blob), hand.displace(blob)))
        XCTAssertFalse(samePath(hand.displace(blob), Wobble(amplitude: 3, seed: 1, step: 5).displace(blob)))
        XCTAssertFalse(samePath(hand.displace(blob), Wobble(amplitude: 3, seed: 2, step: 4).displace(blob)))
    }

    /// The field is a function of position alone, so an outline bent piece by piece is the outline bent whole.
    func testSubpathsBentApartAreTheWholeBent() {
        let hand = Wobble(amplitude: 4, seed: 9, step: 1)
        let a = roundedRect
        var across = CGAffineTransform(translationX: 200, y: 40)
        let b = blob.copy(using: &across)!
        let whole = CGMutablePath()
        whole.addPath(a)
        whole.addPath(b)
        let apart = CGMutablePath()
        apart.addPath(hand.displace(a))
        apart.addPath(hand.displace(b))
        XCTAssertTrue(samePath(hand.displace(whole), apart))
    }

    /// Each handle moves with the anchor it belongs to, so the handle's direction, and so a corner's angle, is kept.
    /// The curve and the line are each shorter than a piece, so neither is cut before it is bent.
    func testHandlesMoveWithTheirAnchors() {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addCurve(to: CGPoint(x: 10, y: 0), control1: CGPoint(x: 2, y: 4), control2: CGPoint(x: 8, y: 4))
        p.addLine(to: CGPoint(x: 10, y: 10))
        let hand = Wobble(amplitude: 5, seed: 2, step: 3)
        let before = elements(p), after = elements(hand.displace(p))
        XCTAssertEqual(before.count, after.count, "nothing this short is cut")
        let start = hand.offset(CGPoint(x: 0, y: 0)), end = hand.offset(CGPoint(x: 10, y: 0))
        func moved(_ a: CGPoint, _ b: CGPoint) -> CGVector { CGVector(dx: b.x - a.x, dy: b.y - a.y) }
        func near(_ a: CGVector, _ b: CGVector, _ line: UInt = #line) {
            XCTAssertEqual(a.dx, b.dx, accuracy: 1e-9, line: line)
            XCTAssertEqual(a.dy, b.dy, accuracy: 1e-9, line: line)
        }
        let curve = (before[1].1, after[1].1)
        near(moved(curve.0[0], curve.1[0]), start)
        near(moved(curve.0[1], curve.1[1]), end)
        near(moved(curve.0[2], curve.1[2]), end)
        // The handle into the corner and the line out of it keep their directions relative to the moved anchor.
        let handle = CGVector(dx: curve.1[1].x - curve.1[2].x, dy: curve.1[1].y - curve.1[2].y)
        XCTAssertEqual(handle.dx, -2, accuracy: 1e-9)
        XCTAssertEqual(handle.dy, 4, accuracy: 1e-9)
    }

    /// A long straight side is cut into pieces no longer than `Wobble.piece` and bends along its length, so a rect
    /// or a line is redrawn by a hand and does not only move at its corners.
    func testALongLineBendsAlongItsLength() {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addLine(to: CGPoint(x: 400, y: 0))
        let cut = elements(Wobble.split(p))
        XCTAssertEqual(cut.count, 1 + Int((400 / Wobble.piece).rounded(.up)))
        for (i, e) in cut.dropFirst().enumerated() {
            XCTAssertEqual(Double(e.1.last!.x), 400 * Double(i + 1) / Double(cut.count - 1), accuracy: 1e-9)
            for point in e.1 { XCTAssertEqual(Double(point.y), 0, accuracy: 1e-12, "a cut line is the same line") }
        }
        let bent = elements(Wobble(amplitude: 3, seed: 5, step: 2).displace(p)).map { $0.1.last! }
        // The bent points do not lie on one straight line between the bent ends.
        let a = bent.first!, b = bent.last!
        let off = bent.map { q in abs(Double((b.x - a.x) * (q.y - a.y) - (b.y - a.y) * (q.x - a.x))) / Double(hypot(b.x - a.x, b.y - a.y)) }
        XCTAssertGreaterThan(off.max() ?? 0, 0.5)
    }

    /// A cut curve is the same curve: its pieces end on it, and a closed outline's closing side is cut as a line is.
    func testACutCurveIsTheSameCurve() {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addCurve(to: CGPoint(x: 300, y: 0), control1: CGPoint(x: 100, y: 200), control2: CGPoint(x: 200, y: 200))
        p.closeSubpath()
        let cut = Wobble.split(p)
        XCTAssertGreaterThan(elements(cut).count, 20)
        // Every anchor of the cut outline lies on the outline as written, and the two enclose the same area.
        let hairline = p.copy(strokingWithWidth: 0.5, lineCap: .round, lineJoin: .round, miterLimit: 10)
        for e in elements(cut) where !e.1.isEmpty { XCTAssertTrue(hairline.contains(e.1.last!), "\(e.1.last!)") }
        XCTAssertEqual(Double(cut.boundingBoxOfPath.height), Double(p.boundingBoxOfPath.height), accuracy: 1e-6)
    }

    func testRedrawsAreHeldForWholeFrames() {
        XCTAssertEqual(Wobble.hold(fps: 30), 4)
        XCTAssertEqual(Wobble.hold(fps: 24), 3)
        XCTAssertEqual(Wobble.hold(fps: 60), 8)
        XCTAssertEqual(Wobble.hold(fps: 4), 1)
        for fps in [24.0, 30, 60, 29.97] {
            let hold = Wobble.hold(fps: fps)
            for k in 0..<20 {
                let frames = (0..<hold).map { Wobble.step(at: Double(k * hold + $0) / fps, fps: fps) }
                XCTAssertEqual(Set(frames), [k], "every frame of redraw \(k) at \(fps)")
                XCTAssertEqual(Wobble.step(at: Wobble.start(of: k, fps: fps), fps: fps), k)
            }
        }
    }
}
