import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The oak fixture (`Fixtures/patterns/oak.liven`): five planks of one oak about a pith 115 px behind each face, the
/// rings tapered into one cathedral, a knot the rings swirl round beside the same knot as drawn before and the oak
/// with no knot, and pores at an oak's proportions. Read from the picture at scale 2.
final class OakFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/oak.liven")
    let scale = 2

    override func setUpWithError() throws { try requireCarried("neomod") }

    func picture() throws -> LookBitmap {
        let scene = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        return try LookBitmap(try scene.image(at: 0, scale: Double(scale), ground: true))
    }

    /// The planks' middles in the frame, top to bottom.
    enum Plank: Int { case cathedral = 80, knot = 220, before = 360, clear = 500, pores = 640 }

    /// The luma, 0 to 765, at a place on a plank in frame px from its middle.
    func luma(_ b: LookBitmap, _ plank: Plank, x: Int, dy: Int) -> Int {
        let px = x * scale, py = (plank.rawValue + dy) * scale
        let i = (py * b.width + px) * 4
        return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
    }

    /// A row of a plank in drawn px, across its face clear of its ends.
    func row(_ b: LookBitmap, _ plank: Plank, dy: Int) -> [Int] {
        let y = (plank.rawValue + dy) * scale
        return stride(from: 110 * scale, to: 690 * scale, by: 1).map { x in
            let i = (y * b.width + x) * 4
            return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
        }
    }

    /// The shift in drawn px, within `reach` either way, that best lays `b` over `a`: `b[x + lag]` nearest `a[x]`.
    func lag(_ a: [Int], _ b: [Int], reach: Int) -> Int {
        var best = 0, least = Double.infinity
        for l in -reach ... reach {
            var sum = 0, n = 0
            for x in max(0, -l) ..< min(a.count, b.count - l) { sum += abs(a[x] - b[x + l]); n += 1 }
            let mean = Double(sum) / Double(max(n, 1))
            if mean < least { least = mean; best = l }
        }
        return best
    }

    /// The tapered rings fall a year at a time along the plank's middle, and either side of it the same arches stand
    /// moved along the same way by the same amount, (√(115² + 20²) − 115) / 0.06 px, so every arch points one way: one
    /// cathedral. The plank with no taper holds one year down its middle.
    func testTheTaperDrawsOneCathedral() throws {
        let b = try picture()
        let middle = row(b, .cathedral, dy: 0)
        let crossings = zip(middle, middle.dropFirst()).filter { ($0 < 400) != ($1 < 400) }.count
        XCTAssertGreaterThanOrEqual(crossings, 8, "the rings cross the plank's middle")
        let expected = Int(((115.0 * 115 + 20 * 20).squareRoot() - 115) / 0.06 * Double(scale))
        let above = lag(middle, row(b, .cathedral, dy: -20), reach: 90), below = lag(middle, row(b, .cathedral, dy: 20), reach: 90)
        XCTAssertEqual(above, expected, accuracy: 10, "the arches above the middle")
        XCTAssertEqual(below, expected, accuracy: 10, "and below it, moved the same way")
        let clear = row(b, .clear, dy: 0)
        XCTAssertLessThan((clear.max() ?? 0) - (clear.min() ?? 0), 30, "with no taper the middle is one year")
    }

    /// With `knot_flow` the trunk's rings bend round the knot well past its edge, into an eye; the knot as drawn
    /// before stops the rings at its edge, so beside it the plank is the clear plank's.
    func testTheRingsSwirlRoundTheKnot() throws {
        let b = try picture()
        func moved(_ plank: Plank) -> Int {
            var n = 0
            for dy in -55 ... 55 {
                for x in 110 ..< 690 {
                    let dx = Double(x - 400) / 1.07, d = (dx * dx + Double(dy * dy)).squareRoot()
                    if d < 45 { continue }
                    if abs(luma(b, plank, x: x, dy: dy) - luma(b, .clear, x: x, dy: dy)) > 60 { n += 1 }
                }
            }
            return n
        }
        let swirl = moved(.knot), before = moved(.before)
        XCTAssertGreaterThan(swirl, 4000, "the rings past the knot's edge are bent")
        XCTAssertGreaterThan(swirl, 8 * max(before, 1), "far more than a knot of before moves them: \(swirl) against \(before)")
    }

    /// Pores 2 px across in rings 20 px wide stand as dark specks in the earlywood, each about as tall as its size:
    /// no taller than 3 px of the frame, where a pore a share of the ring would be near 5.
    func testPoresShowAtAnOaksProportions() throws {
        let b = try picture()
        func at(_ x: Int, _ dy: Int, _ sub: Int) -> Int {
            let py = (Plank.pores.rawValue + dy) * scale + sub, px = x * scale
            let i = (py * b.width + px) * 4
            return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
        }
        let rows = (-58 ... 58).filter { abs($0) > 40 }
        let all = (110 ..< 690).flatMap { x in rows.map { at(x, $0, 0) } }.sorted()
        let ground = all[all.count / 2]
        var dark = 0
        var runs: [Int] = []
        for x in 110 ..< 690 {
            var run = 0
            for dy in rows {
                for sub in 0 ..< scale {
                    if at(x, dy, sub) < ground - 120 {
                        dark += 1
                        run += 1
                    } else if run > 0 {
                        runs.append(run)
                        run = 0
                    }
                }
            }
            if run > 0 { runs.append(run) }
        }
        XCTAssertGreaterThan(dark, 150, "the pores show")
        let tallest = runs.sorted()[runs.count * 9 / 10]
        XCTAssertLessThanOrEqual(tallest, 3 * scale, "a pore is about its own size tall, \(tallest) drawn px")
    }
}
