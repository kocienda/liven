import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The wedge (`Fixtures/wedge/`): a faceted wedge shaded smooth at the left and a smooth lofted tube at the right,
/// each with its curved side toward the viewer under a raking light from the left. Lit with no highlight, a row across
/// either is lit less and less from its left edge to its terminator, so every place along the row where it brightens
/// again is a band: the readings count them, and how deep each is, across the part of the row the light reaches.
final class WedgeFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/wedge/wedge.liven")
    /// The picture is drawn at this scale.
    let scale = 2

    func picture(_ url: URL? = nil) throws -> LookBitmap {
        let s = try XCTUnwrap(try loadDrawing(scene: url ?? movie) as? Scene)
        return try LookBitmap(try s.image(at: 0, scale: Double(scale), ground: true))
    }

    /// A row's luma, the three channels summed, 0 to 765.
    func row(_ b: LookBitmap, _ y: Int) -> [Int] {
        (0 ..< b.width).map { x in
            let i = (y * b.width + x) * 4
            return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
        }
    }

    /// The bands of `luma` between `from` and `to`: each place the row turns dark and then light again by more than
    /// `by` before it reaches `to`, as it would not under a light that falls off smoothly, with the depth of each from
    /// the brightest before it.
    func bands(_ luma: [Int], from: Int, to: Int, by: Int) -> [Int] {
        var depths: [Int] = []
        guard to > from else { return depths }
        var peak = luma[from], trough = luma[from], falling = true
        for x in from + 1 ... to {
            let v = luma[x]
            if falling {
                trough = min(trough, v)
                if v > trough + by { depths.append(max(0, peak - trough)); falling = false; peak = v }
            } else {
                peak = max(peak, v)
                if v < peak - by { falling = true; trough = v }
            }
        }
        return depths
    }

    /// The lit side's span in a row: from the first column of the thing at or after `start` to the last column before
    /// its luma first falls below a fifth of its brightest past the brightest, which stands short of the terminator.
    func lit(_ luma: [Int], ground: Int, start: Int, end: Int) -> (Int, Int)? {
        guard let first = (start ..< end).first(where: { abs(luma[$0] - ground) > 30 }) else { return nil }
        let most = luma[first ..< end].max() ?? 0
        guard let brightest = (first ..< end).first(where: { luma[$0] == most }), let last = (brightest ..< end).first(where: { luma[$0] < most / 5 }) else { return nil }
        return (first + 2 * scale, last - 1)
    }

    /// The readings of one row of one thing: its lit span, the bands from its brightest column to the end of that
    /// span (the side's edge rises to the brightest, where its normal comes round to the light, before it falls),
    /// rising more than 2, 6 and 15 of 765, and the columns at its lit edge darker than half the brightest.
    func readings(_ b: LookBitmap, _ name: String, y: Int, start: Int, end: Int) throws -> (bands: [Int], edge: Int, wide: Int) {
        let ground = row(b, 2)[2]
        let luma = row(b, y * scale)
        let (from, to) = try XCTUnwrap(lit(luma, ground: ground, start: start, end: end), "\(name) at row \(y)")
        let most = luma[from ... to].max() ?? 0
        let brightest = (from ... to).first { luma[$0] == most } ?? from
        let edge = (from ... to).prefix { luma[$0] < most }.filter { luma[$0] < most / 2 }.count
        let found = [2, 6, 15].map { by in bands(luma, from: brightest, to: to, by: by).count }
        print("wedge fixture, \(name) at row \(y): lit from x \(from / scale) to \(to / scale); bands past the brightest rising more than 2, 6 and 15 of 765: \(found); dark at the lit edge: \(edge) px of the picture")
        return (found, edge, to - from)
    }

    /// Across the lit side of the faceted wedge and of the smooth tube, along three rows, the light falls from its
    /// brightest to the terminator with no band rising again by more than 2 of 765 (as found, the tube's rose six to
    /// eight times a row, once by more than 15, where the shadow read's tent reached the tube's own depth). The tube's
    /// lit edge is dark only in the rows the wedge's own shadow falls across, below row 195.
    func testTheLightFallsWithNoBands() throws {
        let b = try picture()
        for (name, start, end) in [("wedge", 0, 500 * scale), ("tube", 500 * scale, 1000 * scale)] {
            for y in [180, 250, 320] {
                let r = try readings(b, name, y: y, start: start, end: end)
                XCTAssertGreaterThan(r.wide, 100 * scale, "\(name) at row \(y): the lit side is wide")
                XCTAssertEqual(r.bands[0], 0, "\(name) at row \(y): no band across the lit side")
                if y < 195 { XCTAssertEqual(r.edge, 0, "\(name) at row \(y): the lit edge is lit") }
            }
        }
    }

    /// The tube alone (`tube.liven`), with nothing to cast on it: its lit edge is lit in every row, so the dark at
    /// the tube's edge in `wedge.liven` is the wedge's shadow and not the read's.
    func testTheTubeAloneHasALitEdge() throws {
        let b = try picture(movie.deletingLastPathComponent().appendingPathComponent("tube.liven"))
        for y in [180, 250, 320] {
            let r = try readings(b, "tube alone", y: y, start: 500 * scale, end: 1000 * scale)
            XCTAssertEqual(r.edge, 0, "row \(y): the lit edge is lit")
            XCTAssertEqual(r.bands[0], 0, "row \(y): no band across the lit side")
        }
    }
}
