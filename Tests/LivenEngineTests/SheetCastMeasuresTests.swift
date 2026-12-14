@testable import LivenEngine
import simd
import XCTest

/// A cast sheet's measures, by numbers on plain solids: a bridge spanning a crease, a span outside which the sheet is
/// as written and across whose reach the cast eases in, an offset held at the depth, and the cache's one entry a key.
final class SheetCastMeasuresTests: XCTestCase {
    let solids = SheetCastTests()

    func ball(center: SIMD3<Double> = .zero, radius: Double = 40, depth: Double = 4) -> WrapSource {
        solids.ball(center: center, radius: radius, depth: depth)
    }

    /// How far a point stands from the x axis.
    func off(_ p: SIMD3<Double>) -> Double { (p.y * p.y + p.z * p.z).squareRoot() }

    // MARK: The bridge

    func testABridgeSpansTheCreaseBetweenTwoBallsAndStandsNoNearerThanTheDepth() throws {
        let sources = [ball(center: SIMD3(-30, 0, 0)), ball(center: SIMD3(30, 0, 0))]
        let casters = sources.map(solids.bare)
        let rows = 41, around = 48
        let points = solids.sheet(rows: rows, around: around, low: -100, high: 100) { _, _ in 70 }
        let plain = try SheetCast.cast(rows: rows, around: around, points: points, behind: 75, onto: sources)
        let none = try SheetCast.cast(rows: rows, around: around, points: points, measures: SheetCast.Measures(behind: 75, bridge: 0), onto: sources)
        XCTAssertEqual(none, plain, "a bridge of 0 follows the cover")
        let bridged = try SheetCast.cast(rows: rows, around: around, points: points, measures: SheetCast.Measures(behind: 75, bridge: 30), onto: sources)
        XCTAssertEqual(bridged.missed, plain.missed)
        for i in points.indices {
            XCTAssertGreaterThan(solids.clear(bridged.points[i], of: sources, casters), -1e-6, "point \(i) stands inside a cover")
            XCTAssertGreaterThanOrEqual(off(bridged.points[i]), off(plain.points[i]) - 1e-9, "point \(i) was brought nearer its sources")
        }
        // The covers meet 32.2 from the axis; a ball of 30 resting on both reaches down to 37.6 there.
        let middle = (rows / 2) * around
        for c in 0 ..< around {
            XCTAssertEqual(off(plain.points[middle + c]), 32.2, accuracy: 0.3)
            XCTAssertEqual(off(bridged.points[middle + c]), 37.6, accuracy: 1.5, "column \(c) of the crease's ring")
        }
        // Away from the crease the ball touches the cover, and the sheet stays on it.
        let crown = (rows / 2 + 6) * around
        XCTAssertEqual(off(bridged.points[crown]), off(plain.points[crown]), accuracy: 0.05)
    }

    // MARK: The span

    func testAPointOutsideTheSpanIsAsWrittenAndTheCastEasesInAcrossTheReach() throws {
        let sources = [ball()]
        let rows = 21, around = 24
        let points = solids.sheet(rows: rows, around: around, low: -30, high: 30) { x, a in 60 + 2 * cos(2 * a) + x / 20 }
        let whole = try SheetCast.cast(rows: rows, around: around, points: points, behind: 65, onto: sources)
        XCTAssertEqual(whole.missed, [])
        let span = SheetCast.Span(rows: 4 ... 16, column: 20, columns: 12, rowReach: SIMD2(4, 0), columnReach: SIMD2(3, 3))
        let measures = SheetCast.Measures(behind: 65, bridge: 12, span: span, offsets: Array(repeating: 3, count: points.count))
        let cast = try SheetCast.cast(rows: rows, around: around, points: points, measures: measures, onto: sources)
        var moved = 0
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let i = r * around + c, inside = (4 ... 16).contains(r) && (c >= 20 || c < 8)
                if !inside || r == 4 || c == 20 || c == 7 {
                    XCTAssertEqual(cast.points[i], points[i], "ring \(r), column \(c) is outside the span or on its eased border")
                } else {
                    XCTAssertNotEqual(cast.points[i], points[i], "ring \(r), column \(c) is cast")
                    moved += 1
                }
            }
        }
        XCTAssertEqual(moved, 12 * 10)
        // With no bridge and no offset, a point's share of the whole cast's move is its weight, rising across each reach.
        let eased = try SheetCast.cast(rows: rows, around: around, points: points, measures: SheetCast.Measures(behind: 65, span: span), onto: sources)
        func share(_ r: Int, _ c: Int) -> Double {
            let i = r * around + c
            return simd_length(eased.points[i] - points[i]) / simd_length(whole.points[i] - points[i])
        }
        let down = (4 ... 9).map { share($0, 0) }
        XCTAssertEqual(down[0], 0)
        XCTAssertEqual(down[2], 0.5, accuracy: 1e-9)
        XCTAssertEqual(down[4], 1, accuracy: 1e-9)
        XCTAssertEqual(down[5], 1, accuracy: 1e-9)
        for k in 1 ..< down.count { XCTAssertGreaterThanOrEqual(down[k], down[k - 1], "the ease falls back at ring \(4 + k)") }
        let round = [20, 21, 22, 23, 0].map { share(10, $0) }
        XCTAssertEqual(round[0], 0)
        XCTAssertEqual(round[3], 1, accuracy: 1e-9)
        for k in 1 ..< round.count { XCTAssertGreaterThanOrEqual(round[k], round[k - 1], "the ease falls back round") }
        XCTAssertEqual(share(16, 0), 1, accuracy: 1e-9, "a reach of 0 casts the span whole to its border")
        XCTAssertEqual(eased.points[10 * around], whole.points[10 * around])
        XCTAssertEqual(SheetCast.Span(rows: 0 ... 20, column: 0, columns: around, columnReach: SIMD2(5, 5)).weight(row: 3, column: 0, around: around), 1,
                       "a span of every column has no ends round")
    }

    // MARK: Offsets

    func testAnOffsetIsAddedAlongTheCastSheetsWayOutAndHeldAtTheDepth() throws {
        let sources = [ball()]
        let casters = sources.map(solids.bare)
        let rows = 21, around = 24
        let points = solids.sheet(rows: rows, around: around, low: -30, high: 30) { _, _ in 60 }
        func cast(_ offset: Double) throws -> [SIMD3<Double>] {
            try SheetCast.cast(rows: rows, around: around, points: points,
                               measures: SheetCast.Measures(behind: 65, offsets: Array(repeating: offset, count: points.count)), onto: sources).points
        }
        let plain = try SheetCast.cast(rows: rows, around: around, points: points, behind: 65, onto: sources).points
        XCTAssertEqual(try cast(0), plain)
        let out = try cast(5), inward = try cast(-10)
        for i in points.indices {
            XCTAssertEqual(simd_length(out[i] - plain[i]), 5, accuracy: 1e-9)
            // The cast sheet lies on a ball, so its way out is the ball's but for the sheet's own sampling.
            XCTAssertEqual(solids.clear(out[i], of: sources, casters), 5, accuracy: 0.2, "point \(i)")
            let held = solids.clear(inward[i], of: sources, casters)
            XCTAssertGreaterThan(held, -1e-6, "point \(i) was taken under the depth")
            XCTAssertLessThan(held, 0.01, "point \(i) stopped short of the depth")
        }
    }

    // MARK: The cache

    func testOneKeyIsCastOnce() throws {
        let cache = SurfaceCache()
        let sources = [ball()]
        let rows = 9, around = 16
        let points = solids.sheet(rows: rows, around: around, low: -30, high: 30) { _, _ in 60 }
        let measures = SheetCast.Measures(behind: 65, bridge: 8, span: SheetCast.Span(rows: 1 ... 7, column: 0, columns: around, rowReach: SIMD2(2, 2)),
                                          offsets: Array(repeating: 1, count: points.count))
        let key = SheetCastKey(rows: rows, around: around, points: points, measures: measures, sources: sources)
        let first = try cache.sheetCast(for: key) { sources }
        let second = try cache.sheetCast(for: SheetCastKey(rows: rows, around: around, points: points, measures: measures, sources: sources)) {
            XCTFail("a kept cast reads no sources")
            return sources
        }
        XCTAssertEqual(first, second)
        XCTAssertEqual(first, try SheetCast.cast(rows: rows, around: around, points: points, measures: measures, onto: sources))
        XCTAssertEqual(cache.made, 1)
        func other(_ change: (inout SheetCast.Measures) -> Void) -> SheetCastKey {
            var m = measures
            change(&m)
            return SheetCastKey(rows: rows, around: around, points: points, measures: m, sources: sources)
        }
        XCTAssertNotEqual(key, other { $0.behind = 66 })
        XCTAssertNotEqual(key, other { $0.bridge = 9 })
        XCTAssertNotEqual(key, other { $0.span?.rowReach.y = 3 })
        XCTAssertNotEqual(key, other { $0.span = nil })
        XCTAssertNotEqual(key, other { $0.offsets?[5] = 2 })
        var moved = points
        moved[5].x += 0.5
        XCTAssertNotEqual(key, SheetCastKey(rows: rows, around: around, points: moved, measures: measures, sources: sources))
        XCTAssertNotEqual(key, SheetCastKey(rows: rows, around: around, points: points, measures: measures, sources: [ball(depth: 5)]))
        _ = try cache.sheetCast(for: other { $0.bridge = 9 }) { sources }
        XCTAssertEqual(cache.made, 2)
    }

    // MARK: Refusals

    func testMeasuresThatCannotBeCastAreRefused() throws {
        let source = ball(radius: 30, depth: 2)
        let points = solids.sheet(rows: 4, around: 12, low: -10, high: 10) { _, _ in 50 }
        func refused(_ measures: SheetCast.Measures, _ message: String) {
            XCTAssertThrowsError(try SheetCast.cast(rows: 4, around: 12, points: points, measures: measures, onto: [source])) {
                XCTAssertEqual("\($0)", message)
            }
        }
        refused(SheetCast.Measures(behind: 30, bridge: -2), "a sheet is bridged by 0 px or more, not -2.0")
        refused(SheetCast.Measures(behind: 30, span: SheetCast.Span(rows: 1 ... 4, column: 0, columns: 12)), "a sheet of 4 rings has no rings 1 to 4")
        refused(SheetCast.Measures(behind: 30, span: SheetCast.Span(rows: 0 ... 3, column: 3, columns: 13)),
                "a sheet of rings of 12 points has no 13 points round from 3")
        refused(SheetCast.Measures(behind: 30, span: SheetCast.Span(rows: 0 ... 3, column: 0, columns: 12, rowReach: SIMD2(1, -1))),
                "a cast is eased over a reach of 0 or more, not -1.0")
        refused(SheetCast.Measures(behind: 30, offsets: [1, 2]), "a sheet of 48 points takes an offset a point, and is given 2")
    }
}
