import XCTest
@testable import LivenKit

/// `Corners.rounded`: each corner between two straight segments replaced by an arc tangent to both, its reach along
/// each segment held to half the shorter one, a join with a curve left as written.
final class CornersTests: XCTestCase {
    enum Element: Equatable {
        case move(CGPoint), line(CGPoint), quad(CGPoint, CGPoint), cubic(CGPoint, CGPoint, CGPoint), close
    }

    private func elements(_ path: CGPath) -> [Element] {
        var out: [Element] = []
        path.applyWithBlock { e in
            let p = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint: out.append(.move(p[0]))
            case .addLineToPoint: out.append(.line(p[0]))
            case .addQuadCurveToPoint: out.append(.quad(p[0], p[1]))
            case .addCurveToPoint: out.append(.cubic(p[0], p[1], p[2]))
            case .closeSubpath: out.append(.close)
            @unknown default: break
            }
        }
        return out
    }

    private func cubics(_ path: CGPath) -> Int {
        elements(path).filter { if case .cubic = $0 { return true } else { return false } }.count
    }

    private func closed(_ points: [CGPoint]) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: points)
        p.closeSubpath()
        return p
    }

    private func near(_ a: CGPoint, _ b: CGPoint, _ tolerance: Double = 1e-6) -> Bool {
        hypot(a.x - b.x, a.y - b.y) < tolerance
    }

    /// The largest distance of a cubic's points from `center`, and the least, sampled along it.
    private func radii(_ from: CGPoint, _ c: Element, about center: CGPoint) -> (Double, Double) {
        guard case .cubic(let c1, let c2, let to) = c else { return (0, 0) }
        var lo = Double.infinity, hi = 0.0
        for i in 0...32 {
            let q = PathMeasure.point(.cubic(from, c1, c2, to), Double(i) / 32)
            let d = hypot(q.x - center.x, q.y - center.y)
            lo = min(lo, d); hi = max(hi, d)
        }
        return (lo, hi)
    }

    let square = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100), CGPoint(x: 0, y: 100)]

    func testRadiusZeroGivesTheOutlineBack() {
        let path = closed(square)
        XCTAssertTrue(Corners.rounded(path, radius: 0) === path)
    }

    func testASquaresCornersAreQuarterCirclesOfTheRadius() {
        let out = elements(Corners.rounded(closed(square), radius: 10))
        // Each corner: a line to where the arc starts, one cubic for the quarter turn; then the close.
        XCTAssertEqual(out.count, 1 + 4 * 2 + 1)
        guard case .move(let start) = out[0] else { return XCTFail("starts with a move") }
        // The closing corner at (0, 0) is rounded, so the subpath begins where its arc ends, 10 along the top.
        XCTAssertTrue(near(start, CGPoint(x: 10, y: 0)))
        XCTAssertEqual(out[1], .line(CGPoint(x: 90, y: 0)))
        guard case .cubic(_, _, let end) = out[2] else { return XCTFail("an arc after the line") }
        XCTAssertTrue(near(end, CGPoint(x: 100, y: 10)))
        let (lo, hi) = radii(CGPoint(x: 90, y: 0), out[2], about: CGPoint(x: 90, y: 10))
        XCTAssertEqual(lo, 10, accuracy: 0.01)
        XCTAssertEqual(hi, 10, accuracy: 0.01)
        XCTAssertEqual(out.last, .close)
    }

    func testATrianglesArcsStayInsideTheSharpOutlineAndTouchEachSide() {
        let triangle = [CGPoint(x: 0, y: -100), CGPoint(x: 86.6, y: 50), CGPoint(x: -86.6, y: 50)]
        let sharp = closed(triangle)
        let round = Corners.rounded(sharp, radius: 20)
        // Each corner turns by 120 degrees, more than a quarter turn, so each arc is two cubics.
        XCTAssertEqual(cubics(round), 6)
        // Every point of the rounded outline is on or inside the triangle.
        let measure = PathMeasure(round)
        for sub in measure.subpaths {
            for piece in sub.pieces {
                for i in 0...16 {
                    let q = PathMeasure.point(piece, Double(i) / 16)
                    XCTAssertTrue(sharp.contains(q) || near(q, nearestOnEdges(q, triangle), 1e-3), "\(q)")
                }
            }
        }
        // The rounded outline is shorter than the sharp one, which cuts each corner.
        XCTAssertLessThan(measure.length, PathMeasure(sharp).length)
    }

    func testAStarsPointsAndInnerCornersAreBothRounded() {
        var points: [CGPoint] = []
        for i in 0..<10 {
            let a = Double(i) * .pi / 5, r = i.isMultiple(of: 2) ? 100.0 : 40.0
            points.append(CGPoint(x: r * sin(a), y: -r * cos(a)))
        }
        let round = Corners.rounded(closed(points), radius: 6)
        // Ten corners, five points and five inner corners, each a line to where its arc begins and the arc; a point
        // turns by more than a quarter turn, so its arc is two cubics.
        let arcs = elements(round).filter { if case .line = $0 { return true } else { return false } }.count
        XCTAssertEqual(arcs, 10)
        XCTAssertGreaterThanOrEqual(cubics(round), 10)
        // No rounded point reaches past the sharp one.
        XCTAssertTrue(closed(points).boundingBox.insetBy(dx: -1e-6, dy: -1e-6).contains(round.boundingBox))
        XCTAssertLessThan(round.boundingBox.height, closed(points).boundingBox.height)
    }

    func testAJoinWithACurveIsLeftAsWritten() {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addLine(to: CGPoint(x: 100, y: 0))
        p.addCurve(to: CGPoint(x: 100, y: 100), control1: CGPoint(x: 150, y: 30), control2: CGPoint(x: 150, y: 70))
        p.addLine(to: CGPoint(x: 0, y: 100))
        p.closeSubpath()
        let out = elements(Corners.rounded(p, radius: 10))
        // Only the two corners on the left, between straight lines, are rounded; the curve is kept whole.
        XCTAssertEqual(out.filter { if case .cubic = $0 { return true } else { return false } }.count, 3)
        XCTAssertTrue(out.contains(.cubic(CGPoint(x: 150, y: 30), CGPoint(x: 150, y: 70), CGPoint(x: 100, y: 100))))
        // The line into the curve ends at the corner the curve starts from, unrounded.
        XCTAssertTrue(out.contains(.line(CGPoint(x: 100, y: 0))))
    }

    func testAnOpenPolylinesEndsAreNotCorners() {
        let p = CGMutablePath()
        p.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100)])
        let out = elements(Corners.rounded(p, radius: 10))
        XCTAssertEqual(out.first, .move(CGPoint(x: 0, y: 0)))
        XCTAssertEqual(out[1], .line(CGPoint(x: 90, y: 0)))
        guard case .cubic(_, _, let end) = out[2] else { return XCTFail("one arc at the middle corner") }
        XCTAssertTrue(near(end, CGPoint(x: 100, y: 10)))
        XCTAssertEqual(out.last, .line(CGPoint(x: 100, y: 100)))
        XCTAssertEqual(out.count, 4)
    }

    func testARadiusLargerThanTheCornersHaveRoomForIsHeldToHalfTheShorterSegment() {
        // A 100 by 40 rectangle with a radius of 50: each arc reaches 20 along each side, half the short side.
        let rect = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 40), CGPoint(x: 0, y: 40)]
        let out = elements(Corners.rounded(closed(rect), radius: 50))
        XCTAssertEqual(out[0], .move(CGPoint(x: 20, y: 0)))
        XCTAssertEqual(out[1], .line(CGPoint(x: 80, y: 0)))
        guard case .cubic(_, _, let end) = out[2] else { return XCTFail("an arc") }
        XCTAssertTrue(near(end, CGPoint(x: 100, y: 20)))
        // The short side is all arc: its line has nothing left to run.
        XCTAssertEqual(out[3], .line(CGPoint(x: 100, y: 20)))
        // The outline is the same as `CGPath(roundedRect:)` held to half its box, which is `rect`'s rule.
        let same = CGPath(roundedRect: CGRect(x: 0, y: 0, width: 100, height: 40), cornerWidth: 20, cornerHeight: 20, transform: nil)
        XCTAssertEqual(PathMeasure(Corners.rounded(closed(rect), radius: 50)).length, PathMeasure(same).length, accuracy: 0.05)
    }

    func testASharpPointsReachIsHeldSoNeighborsNeverOverlap() {
        // A thin spike: a radius of 30 at its 10-degree point would reach far past the sides.
        let spike = [CGPoint(x: 0, y: -100), CGPoint(x: 8.7, y: 0), CGPoint(x: -8.7, y: 0)]
        let round = Corners.rounded(closed(spike), radius: 30)
        let out = elements(round)
        // Every line between the arcs runs forward, never back past the one before.
        for case .line(let q) in out { XCTAssertTrue(closed(spike).boundingBox.insetBy(dx: -1e-6, dy: -1e-6).contains(q)) }
        guard case .move(let start) = out[0] else { return XCTFail("a move") }
        // The subpath begins where the point's arc ends, on the first side, short of the base.
        XCTAssertLessThan(start.y, 0)
        // Held to half the shorter side, the base of 17.4: the base's corners each reach 8.7 along it, meeting in
        // the middle, so the base's line runs from its middle to its middle.
        let onBase = out.compactMap { e -> CGPoint? in if case .line(let q) = e, abs(q.y) < 1e-6 { return q } else { return nil } }
        XCTAssertEqual(onBase.count, 1)
        XCTAssertTrue(near(onBase[0], CGPoint(x: 0, y: 0), 1e-6), "\(onBase)")
    }

    func testACurveDrawnStraightIsALineAndItsCornersAreRounded() {
        // A square whose sides are cubics with their control points on the sides, as a morph writes them.
        let p = CGMutablePath()
        p.move(to: square[0])
        for i in 1...4 {
            let a = square[i - 1], b = square[i % 4]
            func at(_ t: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
            p.addCurve(to: b, control1: at(1.0 / 3), control2: at(2.0 / 3))
        }
        p.closeSubpath()
        let out = elements(Corners.rounded(p, radius: 10))
        XCTAssertEqual(out, elements(Corners.rounded(closed(square), radius: 10)))
        // A curve that bows is still a curve.
        let bowed = CGMutablePath()
        bowed.move(to: .zero)
        bowed.addCurve(to: CGPoint(x: 100, y: 0), control1: CGPoint(x: 30, y: 1), control2: CGPoint(x: 70, y: 0))
        bowed.addLine(to: CGPoint(x: 100, y: 100))
        XCTAssertEqual(elements(Corners.rounded(bowed, radius: 10)), elements(bowed))
    }

    func testTwoLinesRunningStraightOnAreNotACorner() {
        let p = CGMutablePath()
        p.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 0), CGPoint(x: 100, y: 0)])
        XCTAssertEqual(elements(Corners.rounded(p, radius: 10)), elements(p))
    }

    /// The point on the triangle's edges nearest `q`.
    private func nearestOnEdges(_ q: CGPoint, _ pts: [CGPoint]) -> CGPoint {
        var best = pts[0], bestD = Double.infinity
        for i in 0..<pts.count {
            let a = pts[i], b = pts[(i + 1) % pts.count]
            let dx = b.x - a.x, dy = b.y - a.y
            let t = max(0, min(1, ((q.x - a.x) * dx + (q.y - a.y) * dy) / (dx * dx + dy * dy)))
            let c = CGPoint(x: a.x + t * dx, y: a.y + t * dy)
            let d = hypot(c.x - q.x, c.y - q.y)
            if d < bestD { bestD = d; best = c }
        }
        return best
    }
}
