import CoreGraphics
import Foundation
@testable import LivenEngine
import XCTest

final class TessellatorTests: XCTestCase {
    /// The summed area of a result's triangles: the area they cover, where none overlaps another.
    func area(_ triangles: [Tessellator.Point]) -> Double {
        XCTAssertEqual(triangles.count % 3, 0)
        var sum = 0.0
        for i in stride(from: 0, to: triangles.count - 2, by: 3) {
            let a = triangles[i], b = triangles[i + 1], c = triangles[i + 2]
            sum += abs(Double((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x))) / 2
        }
        return sum
    }

    /// The area a path fills by `rule`, by Core Graphics' own geometry: its normalized outline's subpaths, each
    /// an area by the shoelace sum, a hole turning the other way round from what it is cut from. The curves are
    /// cut into chords at `tolerance` first, as the tessellator cuts them, so the two measure one polygon.
    func filled(_ path: CGPath, _ rule: CGPathFillRule, tolerance: Double = 0.01) -> Double {
        let chords = CGMutablePath()
        for line in Tessellator.flatten(path, tolerance: tolerance) {
            chords.addLines(between: line)
            chords.closeSubpath()
        }
        var sum = 0.0
        for line in Tessellator.flatten(chords.normalized(using: rule), tolerance: tolerance) {
            for i in 0..<line.count {
                let a = line[i], b = line[(i + 1) % line.count]
                sum += Double(a.x * b.y - b.x * a.y) / 2
            }
        }
        return abs(sum)
    }

    func assertArea(_ triangles: [Tessellator.Point], _ expected: Double, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(area(triangles), expected, accuracy: expected * 0.005, what, file: file, line: line)
    }

    func closed(_ points: [(Double, Double)]) -> CGMutablePath {
        let path = CGMutablePath()
        path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    /// A five-point star drawn in one stroke, each line crossing two others, its points `r` from the origin.
    func star(_ r: Double) -> CGMutablePath {
        closed((0..<5).map { i in
            let angle = Double(i * 2) * 2 * .pi / 5 - .pi / 2
            return (r * cos(angle), r * sin(angle))
        })
    }

    // MARK: Fills

    func testARectADiscAndARoundRectHaveTheirAreas() {
        assertArea(Tessellator.fill(CGPath(rect: CGRect(x: -50, y: -25, width: 100, height: 50), transform: nil), rule: .winding, tolerance: 0.1), 5000, "a rect")
        assertArea(Tessellator.fill(CGPath(ellipseIn: CGRect(x: -50, y: -50, width: 100, height: 100), transform: nil), rule: .winding, tolerance: 0.1), .pi * 2500, "a disc")
        let round = CGPath(roundedRect: CGRect(x: 0, y: 0, width: 200, height: 100), cornerWidth: 20, cornerHeight: 20, transform: nil)
        assertArea(Tessellator.fill(round, rule: .winding, tolerance: 0.1), 20_000 - (4 - .pi) * 400, "a round rect")
    }

    func testASelfCrossingStarFillsByItsRule() {
        let r = 100.0
        // The star's inner corners stand this far out, and the pentagon they make is its middle.
        let inner = r * cos(2 * .pi / 5) / cos(.pi / 5)
        let whole = 5 * r * inner * sin(.pi / 5)
        let middle = 2.5 * inner * inner * sin(2 * .pi / 5)
        let winding = Tessellator.fill(star(r), rule: .winding, tolerance: 0.1)
        let evenOdd = Tessellator.fill(star(r), rule: .evenOdd, tolerance: 0.1)
        assertArea(winding, whole, "the whole star under the nonzero rule")
        assertArea(evenOdd, whole - middle, "the star less its middle under the even-odd rule")
        XCTAssertGreaterThan(area(winding) - area(evenOdd), middle * 0.9)
    }

    func testAHoleIsLeftOut() {
        let path = closed([(0, 0), (100, 0), (100, 100), (0, 100)])
        path.addPath(closed([(30, 30), (70, 30), (70, 70), (30, 70)]))
        assertArea(Tessellator.fill(path, rule: .evenOdd, tolerance: 0.1), 10_000 - 1600, "a rect with a rect hole, even-odd")
        // Both drawn the same way round, the nonzero rule fills the hole.
        assertArea(Tessellator.fill(path, rule: .winding, tolerance: 0.1), 10_000, "the same under the nonzero rule")
        let turned = closed([(0, 0), (100, 0), (100, 100), (0, 100)])
        turned.addPath(closed([(30, 30), (30, 70), (70, 70), (70, 30)]))
        assertArea(Tessellator.fill(turned, rule: .winding, tolerance: 0.1), 10_000 - 1600, "a hole drawn the other way round")
    }

    func testTwoOverlappingRectsAreCoveredOnce() {
        let path = closed([(0, 0), (100, 0), (100, 100), (0, 100)])
        path.addPath(closed([(50, 50), (150, 50), (150, 150), (50, 150)]))
        assertArea(Tessellator.fill(path, rule: .winding, tolerance: 0.1), 17_500, "the union")
        assertArea(Tessellator.fill(path, rule: .evenOdd, tolerance: 0.1), 15_000, "the two less what they share")
    }

    /// No two triangles of one result overlap: their summed area is the area of what the path fills, which is
    /// larger wherever one lies over another.
    func testNoTwoTrianglesOfAResultOverlap() {
        let rects = closed([(0, 0), (100, 0), (100, 100), (0, 100)])
        rects.addPath(closed([(50, 50), (150, 50), (150, 150), (50, 150)]))
        let rings = CGMutablePath()
        rings.addEllipse(in: CGRect(x: 0, y: 0, width: 120, height: 120))
        rings.addEllipse(in: CGRect(x: 60, y: 20, width: 120, height: 120))
        rings.addEllipse(in: CGRect(x: 30, y: 30, width: 40, height: 40))
        for (name, path) in [("star", star(100)), ("rects", rects), ("rings", rings)] as [(String, CGPath)] {
            for rule in [CGPathFillRule.winding, .evenOdd] {
                let expected = filled(path, rule)
                XCTAssertGreaterThan(expected, 0)
                XCTAssertEqual(area(Tessellator.fill(path, rule: rule, tolerance: 0.01)), expected, accuracy: expected * 0.005, "\(name), \(rule == .winding ? "nonzero" : "even-odd")")
            }
        }
    }

    func testTheFanAndTheSweepGiveADiscOneArea() {
        let disc = CGPath(ellipseIn: CGRect(x: -80, y: -60, width: 160, height: 120), transform: nil)
        let before = Tessellator.oddSlabs
        let fan = Tessellator.fill(disc, rule: .winding, tolerance: 0.05)
        let sweep = Tessellator.fill(disc, rule: .winding, tolerance: 0.05, fast: false)
        XCTAssertNotEqual(fan.count, sweep.count, "the sweep cuts a disc into slabs, which the fan does not")
        XCTAssertEqual(area(fan), area(sweep), accuracy: area(fan) * 0.0005)
        XCTAssertEqual(Tessellator.oddSlabs, before)
    }

    func testAStarDrawnInOneStrokeIsNotConvexAndARectIs() {
        XCTAssertFalse(Tessellator.isConvex(Tessellator.flatten(star(100), tolerance: 0.1)[0]))
        XCTAssertTrue(Tessellator.isConvex(Tessellator.flatten(CGPath(rect: CGRect(x: 0, y: 0, width: 4, height: 3), transform: nil), tolerance: 0.1)[0]))
        XCTAssertFalse(Tessellator.isConvex(Tessellator.flatten(closed([(0, 0), (10, 0), (5, 2), (10, 10), (0, 10)]), tolerance: 0.1)[0]))
    }

    func testAPathThatFillsNothingGivesNoTriangles() {
        let line = CGMutablePath()
        line.move(to: .zero)
        line.addLine(to: CGPoint(x: 10, y: 10))
        XCTAssertTrue(Tessellator.fill(line, rule: .winding, tolerance: 0.1).isEmpty)
        XCTAssertTrue(Tessellator.fill(CGMutablePath(), rule: .winding, tolerance: 0.1).isEmpty)
    }

    // MARK: Strokes

    func line(_ from: (Double, Double), _ to: (Double, Double)) -> CGMutablePath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: from.0, y: from.1))
        path.addLine(to: CGPoint(x: to.0, y: to.1))
        return path
    }

    /// A line to be widened on the picture keeps, beside each vertex, how far across its middle line the vertex
    /// stands, in line units, and the line's direction there.
    func testAScreenStrokeKnowsEachVertexsPlaceAcrossItsLine() {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 100, y: 0))
        let made = Tessellator.screenStroke(path, StrokeStyle(width: 6), lineSpace: nil, tolerance: 0.1)
        XCTAssertFalse(made.points.isEmpty)
        XCTAssertEqual(made.points.count, made.lines.count)
        for (p, l) in zip(made.points, made.lines) {
            XCTAssertEqual(abs(l.offset.x), 3, accuracy: 1e-4)
            XCTAssertEqual(l.along.x, 1, accuracy: 1e-6)
            XCTAssertEqual(l.along.y, 0, accuracy: 1e-6)
            XCTAssertEqual(l.middle.y, 0, accuracy: 1e-4)
            XCTAssertEqual(p.x, l.middle.x, accuracy: 1e-4)
        }

        // Measured in a line space twice the shape's: the middle in the shape's space, the offset in line units.
        let scaled = Tessellator.screenStroke(path, StrokeStyle(width: 6), lineSpace: CGAffineTransform(scaleX: 2, y: 2), tolerance: 0.1)
        XCTAssertFalse(scaled.points.isEmpty)
        for (p, l) in zip(scaled.points, scaled.lines) {
            XCTAssertEqual(abs(p.y), 6, accuracy: 1e-4)
            XCTAssertEqual(abs(l.offset.x), 3, accuracy: 1e-4)
            XCTAssertEqual(l.middle.y, 0, accuracy: 1e-4)
            XCTAssertEqual(p.x, l.middle.x, accuracy: 1e-4)
            XCTAssertLessThanOrEqual(l.middle.x, 100.0001)
        }
    }

    /// A pen's line of `count` points: a hand's cursive running right, looping over itself, in straight runs and curves.
    func penPath(_ count: Int) -> CGMutablePath {
        let path = CGMutablePath()
        func point(_ i: Int) -> CGPoint {
            let t = Double(i) * 0.15
            return CGPoint(x: 6 * t + 12 * cos(t * 1.7), y: 18 * sin(t * 1.1) + 6 * sin(t * 3.3))
        }
        path.move(to: point(0))
        var i = 1
        while i < count {
            if i % 7 == 0, i + 1 < count {
                path.addQuadCurve(to: point(i + 1), control: point(i))
                i += 2
            } else {
                path.addLine(to: point(i))
                i += 1
            }
        }
        return path
    }

    /// Two cuts of a screen stroke hold the same vertices and the same places across their lines, value for value.
    func assertSameCut(_ grid: (points: [Tessellator.Point], lines: [PaintLine]), _ all: (points: [Tessellator.Point], lines: [PaintLine]), _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(all.points.isEmpty, what, file: file, line: line)
        XCTAssertEqual(grid.points, all.points, what, file: file, line: line)
        XCTAssertEqual(grid.lines.count, all.lines.count, what, file: file, line: line)
        var differing = 0
        for (g, a) in zip(grid.lines, all.lines) where g.middle != a.middle || g.along != a.along || g.offset != a.offset { differing += 1 }
        XCTAssertEqual(differing, 0, "\(what): vertices placed by another segment than the search's", file: file, line: line)
    }

    /// A screen stroke finds each vertex's segment through a grid, and its cut is the search of every segment's
    /// exactly: on the strokes these tests cut, with joins, caps, dashes, curves and a line space, and on a long pen
    /// line that loops over itself.
    func testAScreenStrokesGridFindsWhatTheSearchFinds() {
        let closed = CGPath(roundedRect: CGRect(x: 0, y: 0, width: 80, height: 50), cornerWidth: 12, cornerHeight: 12, transform: nil)
        let zigzag = CGMutablePath()
        zigzag.move(to: .zero)
        for k in 1 ... 12 { zigzag.addLine(to: CGPoint(x: Double(k) * 15, y: k % 2 == 0 ? 0 : 30)) }
        let dot = line((10, 10), (10, 10))
        let cases: [(String, CGPath, StrokeStyle, CGAffineTransform?)] = [
            ("a line", line((0, 0), (100, 0)), StrokeStyle(width: 6), nil),
            ("a line in a doubled line space", line((0, 0), (100, 0)), StrokeStyle(width: 6), CGAffineTransform(scaleX: 2, y: 2)),
            ("a line in a turned-over line space", line((0, 0), (100, 40)), StrokeStyle(width: 6), CGAffineTransform(scaleX: -1.5, y: 0.5)),
            ("a dashed line", line((0, 0), (100, 30)), StrokeStyle(width: 10, dash: [10, 10]), nil),
            ("round caps", line((0, 0), (100, 0)), StrokeStyle(width: 10, cap: .round), nil),
            ("a mitered zigzag", zigzag, StrokeStyle(width: 8, join: .miter), nil),
            ("a round-joined zigzag", zigzag, StrokeStyle(width: 8, cap: .round, join: .round), nil),
            ("a closed rounded box", closed, StrokeStyle(width: 5), nil),
            ("a round cap's dot", dot, StrokeStyle(width: 8, cap: .round), nil),
            ("a pen line", penPath(200), StrokeStyle(width: 4, cap: .round, join: .round), nil),
        ]
        for (what, path, style, space) in cases {
            let grid = Tessellator.screenStroke(path, style, lineSpace: space, tolerance: 0.1)
            let all = Tessellator.screenStroke(path, style, lineSpace: space, tolerance: 0.1, searchAll: true)
            assertSameCut(grid, all, what)
        }
    }

    /// A long pen line's segments are found through the grid in time near the line's length: a vertex on each side
    /// of every one of 20,000 segments, which a search of every segment would take minutes of processor time over,
    /// each answer the search's where it is asked.
    func testAPenLinesGridFindsSegmentsInLinearTime() {
        var segments: [SegmentGrid.Segment] = []
        for polyline in Tessellator.polylines(penPath(20000), tolerance: 0.1) {
            for k in 1 ..< polyline.count { segments.append((polyline[k - 1], polyline[k])) }
        }
        XCTAssertGreaterThan(segments.count, 20000)
        var vertices: [CGPoint] = []
        for (a, b) in segments {
            let ex = b.x - a.x, ey = b.y - a.y, length = max((ex * ex + ey * ey).squareRoot(), 1e-9)
            let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            vertices.append(CGPoint(x: mid.x - 2 * ey / length, y: mid.y + 2 * ex / length))
            vertices.append(CGPoint(x: mid.x + 2 * ey / length, y: mid.y - 2 * ex / length))
        }
        let (found, seconds) = cpuSeconds { () -> [Int] in
            let grid = SegmentGrid(segments)
            return vertices.map { grid.nearest($0) }
        }
        XCTAssertLessThan(seconds, 5.0, "\(vertices.count) vertices took \(seconds) s of processor time to find their segments")
        var differing = 0
        for i in stride(from: 0, to: vertices.count, by: 101) where found[i] != SegmentGrid.nearest(vertices[i], among: segments) { differing += 1 }
        XCTAssertEqual(differing, 0, "vertices given another segment than the search's")
    }

    /// A line's polylines are open as it runs and closed with their first point again at their end.
    func testPolylinesKeepAnOpenLineOpenAndCloseAClosedOne() {
        let open = CGMutablePath()
        open.move(to: CGPoint(x: 0, y: 0))
        open.addLine(to: CGPoint(x: 10, y: 0))
        XCTAssertEqual(Tessellator.polylines(open, tolerance: 0.1), [[CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0)]])
        let closed = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
        let lines = Tessellator.polylines(closed, tolerance: 0.1)
        XCTAssertEqual(lines.count, 1)
        XCTAssertEqual(lines[0].count, 5)
        XCTAssertEqual(lines[0].first, lines[0].last)
    }

    func testAStrokeHasItsWidthTimesItsLength() {
        let path = line((0, 0), (100, 0))
        assertArea(Tessellator.stroke(path, StrokeStyle(width: 10), lineSpace: nil, tolerance: 0.1), 1000, "a butt-capped line")
        assertArea(Tessellator.stroke(path, StrokeStyle(width: 10, dash: [10, 10]), lineSpace: nil, tolerance: 0.1), 500, "the same dashed half on, half off")
        assertArea(Tessellator.stroke(path, StrokeStyle(width: 10, cap: .square), lineSpace: nil, tolerance: 0.1), 1100, "square caps")
        assertArea(Tessellator.stroke(path, StrokeStyle(width: 10, cap: .round), lineSpace: nil, tolerance: 0.01), 1000 + .pi * 25, "round caps")
        XCTAssertTrue(Tessellator.stroke(path, StrokeStyle(width: 0), lineSpace: nil, tolerance: 0.1).isEmpty)
        XCTAssertTrue(Tessellator.stroke(path, StrokeStyle(width: -2), lineSpace: nil, tolerance: 0.1).isEmpty)
    }

    /// Under a line space twice as wide as it is tall, the line is measured where the path is half as wide: a
    /// line down the page comes back twice its width across, and a line across it keeps its width.
    func testALineSpaceStretchesTheOutlineAndNotTheLine() {
        let space = CGAffineTransform(scaleX: 2, y: 1)
        assertArea(Tessellator.stroke(line((0, 0), (0, 100)), StrokeStyle(width: 10), lineSpace: space, tolerance: 0.1), 2000, "a line down the page")
        assertArea(Tessellator.stroke(line((0, 0), (100, 0)), StrokeStyle(width: 10), lineSpace: space, tolerance: 0.1), 1000, "a line across it")
        // The same construction by hand, on an outline with a corner and a curve.
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 80, y: 0))
        path.addQuadCurve(to: CGPoint(x: 120, y: 60), control: CGPoint(x: 120, y: 0))
        let style = StrokeStyle(width: 8, cap: .round, join: .round)
        var back = space.inverted(), out = space
        let byHand = path.copy(using: &back)!.copy(strokingWithWidth: 8, lineCap: .round, lineJoin: .round, miterLimit: 10).copy(using: &out)!
        let expected = filled(byHand, .winding)
        XCTAssertEqual(area(Tessellator.stroke(path, style, lineSpace: space, tolerance: 0.01)), expected, accuracy: expected * 0.005)
        XCTAssertNotEqual(area(Tessellator.stroke(path, style, lineSpace: nil, tolerance: 0.01)), expected, accuracy: expected * 0.02)
    }

    // MARK: The tolerance

    func testTheToleranceHalvesAsTheStretchDoublesAndIsOneWithinABucket() {
        func tolerance(_ scale: Double, device: Double = 1) -> Double {
            Tessellator.tolerance(for: CGAffineTransform(scaleX: scale, y: scale), deviceScale: device)
        }
        XCTAssertEqual(tolerance(1), 0.1)
        XCTAssertEqual(tolerance(2), 0.05)
        XCTAssertEqual(tolerance(4), 0.025)
        XCTAssertEqual(tolerance(0.5), 0.2)
        // Within a bucket, above 2 and up to 4, the tolerance is one.
        XCTAssertEqual(tolerance(2.1), tolerance(4))
        XCTAssertEqual(tolerance(3), tolerance(3.9))
        XCTAssertNotEqual(tolerance(4), tolerance(4.1))
        // The picture's own scale counts as the transform's does.
        XCTAssertEqual(tolerance(1, device: 4), tolerance(4))
        XCTAssertEqual(tolerance(0.5, device: 2), tolerance(1))
        // A turn changes nothing, and the exponent is held at both ends.
        XCTAssertEqual(Tessellator.tolerance(for: CGAffineTransform(rotationAngle: 1).scaledBy(x: 2, y: 2), deviceScale: 1), 0.05, accuracy: 1e-12)
        XCTAssertEqual(tolerance(100_000), 0.1 / 256)
        XCTAssertEqual(tolerance(0.000_01), 1.6)
        XCTAssertEqual(tolerance(0), 1.6)
    }

    // MARK: The cache

    func testTheCacheSaysWhatItCutAndWhatItFound() {
        let cache = TessellationCache(cap: 1 << 20)
        let disc = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)
        var asked = TessellationCache.Asked()
        _ = cache.fill(disc, rule: .winding, tolerance: 0.1, asked: &asked)
        _ = cache.fill(disc, rule: .winding, tolerance: 0.1, asked: &asked)
        _ = cache.stroke(disc, StrokeStyle(width: 4), lineSpace: nil, tolerance: 0.1, asked: &asked)
        _ = cache.screenStroke(disc, StrokeStyle(width: 4), lineSpace: nil, tolerance: 0.1, asked: &asked)
        _ = cache.screenStroke(disc, StrokeStyle(width: 4), lineSpace: nil, tolerance: 0.1, asked: &asked)
        XCTAssertEqual(asked.cut, 3)
        XCTAssertEqual(asked.found, 2)
        XCTAssertEqual(asked.total, 5)
        XCTAssertEqual(cache.tessellations, asked.cut)
    }

    func testCache() {
        let cache = TessellationCache(cap: 1 << 20)
        let disc = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil)
        let first = cache.fill(disc, rule: .winding, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, 1)
        // The same content in another path object is the same entry.
        let again = cache.fill(CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 100), transform: nil), rule: .winding, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, 1)
        XCTAssertEqual(first, again)
        XCTAssertEqual(first, Tessellator.fill(disc, rule: .winding, tolerance: 0.1))
        // Another rule, another tolerance, another path and a stroke are each their own.
        _ = cache.fill(disc, rule: .evenOdd, tolerance: 0.1)
        _ = cache.fill(disc, rule: .winding, tolerance: 0.05)
        _ = cache.fill(CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 100, height: 101), transform: nil), rule: .winding, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, 4)
        let style = StrokeStyle(width: 4)
        let stroked = cache.stroke(disc, style, lineSpace: nil, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, 5)
        XCTAssertEqual(cache.stroke(disc, style, lineSpace: nil, tolerance: 0.1), stroked)
        XCTAssertEqual(cache.tessellations, 5)
        _ = cache.stroke(disc, StrokeStyle(width: 5), lineSpace: nil, tolerance: 0.1)
        _ = cache.stroke(disc, StrokeStyle(width: 4, dash: [3, 3]), lineSpace: nil, tolerance: 0.1)
        _ = cache.stroke(disc, style, lineSpace: CGAffineTransform(scaleX: 2, y: 1), tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, 8)
        XCTAssertEqual(cache.count, 8)
        XCTAssertGreaterThan(cache.bytes, 0)
    }

    func testAFullCacheDropsTheLeastRecentlyUsed() {
        func rect(_ w: Int) -> CGPath { CGPath(rect: CGRect(x: 0, y: 0, width: w, height: 10), transform: nil) }
        // A rect is two triangles, 48 bytes; the cache holds four of them and not five.
        let size = 6 * MemoryLayout<Tessellator.Point>.stride
        let cache = TessellationCache(cap: size * 4)
        for w in 1...4 { _ = cache.fill(rect(w), rule: .winding, tolerance: 0.1) }
        XCTAssertEqual(cache.count, 4)
        XCTAssertEqual(cache.bytes, size * 4)
        // The first is used again, so the second is now the oldest.
        _ = cache.fill(rect(1), rule: .winding, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, 4)
        _ = cache.fill(rect(5), rule: .winding, tolerance: 0.1)
        XCTAssertLessThanOrEqual(cache.bytes, size * 4)
        let made = cache.tessellations
        _ = cache.fill(rect(1), rule: .winding, tolerance: 0.1)
        _ = cache.fill(rect(5), rule: .winding, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, made, "the one just used and the one just made are both kept")
        _ = cache.fill(rect(2), rule: .winding, tolerance: 0.1)
        XCTAssertEqual(cache.tessellations, made + 1, "the oldest went")
        // What is larger than the cache is made and not kept.
        let small = TessellationCache(cap: size - 1)
        _ = small.fill(rect(1), rule: .winding, tolerance: 0.1)
        _ = small.fill(rect(1), rule: .winding, tolerance: 0.1)
        XCTAssertEqual(small.tessellations, 2)
        XCTAssertEqual(small.count, 0)
    }
}
