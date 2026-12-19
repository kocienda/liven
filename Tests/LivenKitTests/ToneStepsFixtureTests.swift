import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The tone stack (`Fixtures/tone-steps/`): a cream ball with a blue one in front of it toward the light, six times in a
/// row: at 5 tones, at 12, at 12 reaching `#8a7560`, at 12 started two tones down, and at 5 and 12 taking the blue
/// ball's cast shade over a ridge and a socket of relief. Each reading is of the cream ball's flat tones in the picture.
final class ToneStepsFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/tone-steps/steps.liven")
    /// Each cell is this wide, its ball at its middle.
    let cell = 450

    struct RGB: Hashable { let r, g, b: Int; var luma: Int { r + g + b } }

    func picture() throws -> LookBitmap {
        let s = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        return try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> RGB {
        let i = (y * b.width + x) * 4
        return RGB(r: Int(b.bytes[i]), g: Int(b.bytes[i + 1]), b: Int(b.bytes[i + 2]))
    }

    /// Whether a color is one of the cream ball's: warm, where the ground and the blue ball are cool.
    func cream(_ c: RGB) -> Bool { c.r > c.b + 10 }

    /// The cream colors of cell `k` that cover more than `least` pixels each, lightest first: its flat tones, with the
    /// blended pixels along their edges left out (at a long edge one blend may cover a hundred).
    func tones(_ b: LookBitmap, cell k: Int, least: Int = 250) -> [RGB] {
        var counts: [RGB: Int] = [:]
        for y in 0 ..< b.height { for x in k * cell ..< (k + 1) * cell {
            let c = pixel(b, x, y)
            if cream(c) { counts[c, default: 0] += 1 }
        } }
        return counts.filter { $0.value > least }.keys.sorted { $0.luma > $1.luma }
    }

    func close(_ a: RGB, _ b: RGB, within: Int = 3) -> Bool { abs(a.r - b.r) <= within && abs(a.g - b.g) <= within && abs(a.b - b.b) <= within }

    /// At 5 tones the ball shows at most five; at 12 it shows more, the light reaching eight of them on the side seen.
    func testTwelveTonesShowMoreThanFive() throws {
        let b = try picture()
        let five = tones(b, cell: 0), twelve = tones(b, cell: 1)
        print("tone steps: 5 tones show \(five.count), 12 show \(twelve.count)")
        XCTAssertTrue((4...5).contains(five.count), "\(five)")
        XCTAssertGreaterThanOrEqual(twelve.count, 8, "\(twelve)")
        XCTAssertTrue(close(five[0], twelve[0]), "the lit tone is the color either way")
    }

    /// With a reach, the tones the ball shows past its shade are the ramp divided evenly toward the reach, each lighter
    /// than the fixed step it stands in place of.
    func testAReachIsTheDeepestTone() throws {
        let b = try picture()
        let reach = tones(b, cell: 2), plain = tones(b, cell: 1)
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let ramp = try MeshShape.deeper("cream", shade: nil, reach: "#8a7560", own: 12, tones: 12, amount: 0.8, style: style).map { hex -> RGB in
            let v = Int(hex.dropFirst().prefix(6), radix: 16)!
            return RGB(r: v >> 16, g: (v >> 8) & 255, b: v & 255)
        }
        XCTAssertEqual(ramp.last, RGB(r: 0x8a, g: 0x75, b: 0x60), "the ramp's last tone is the reach")
        let past = Array(reach.dropFirst(2))
        XCTAssertGreaterThanOrEqual(past.count, 5, "\(reach)")
        for (seen, tone) in zip(past, ramp) { XCTAssertTrue(close(seen, tone), "\(seen) against \(tone)") }
        for (r, p) in zip(reach.dropFirst(2), plain.dropFirst(2)) { XCTAssertGreaterThan(r.luma, p.luma, "unreached, each tone runs deeper") }
    }

    /// Started two tones down, the ball shows neither of its two lightest tones, and its lightest is the third.
    func testAToneStartsTheBallDownItsRamp() throws {
        let b = try picture()
        let down = tones(b, cell: 3), plain = tones(b, cell: 1)
        XCTAssertFalse(down.contains { close($0, plain[0]) || close($0, plain[1]) }, "\(down)")
        XCTAssertTrue(close(down[0], plain[2]), "\(down[0]) against \(plain[2])")
    }

    /// The pixels where a shaded cell differs from its unshaded twin: one shape where the blue ball's shade falls, each a
    /// cream darker than the twin's, with no speckle and no stripe across the ridge and the socket the shape crosses: the
    /// shapes of fewer than 20 px, and the size of the largest. The socket's own rim shades its wall, a shape of its own.
    func shade(_ b: LookBitmap, shaded k: Int, twin: Int) -> (count: Int, largest: Int, speckle: Int, darker: Int) {
        var differ = Set<Int>(), darker = 0
        for y in 0 ..< b.height { for x in 0 ..< cell {
            let s = pixel(b, k * cell + x, y), t = pixel(b, twin * cell + x, y)
            guard abs(s.luma - t.luma) > 6 else { continue }
            differ.insert(y * cell + x)
            if s.luma < t.luma { darker += 1 }
        } }
        // The largest 8-connected run of differing pixels.
        var seen = Set<Int>(), largest = 0, speckle = 0
        for start in differ where !seen.contains(start) {
            var stack = [start], size = 0
            seen.insert(start)
            while let p = stack.popLast() {
                size += 1
                let x = p % cell, y = p / cell
                for dy in -1...1 { for dx in -1...1 where dx != 0 || dy != 0 {
                    let q = (y + dy) * cell + x + dx
                    if x + dx >= 0, x + dx < cell, differ.contains(q), !seen.contains(q) { seen.insert(q); stack.append(q) }
                } }
            }
            largest = max(largest, size)
            if size < 20 { speckle += size }
        }
        return (differ.count, largest, speckle, darker)
    }

    /// Shaded, the ball takes the blue ball's shade as one hard shape a step deeper, clean over the relief it crosses.
    /// As first drawn its edge stepped with the light picture's texels where it crossed the ridge, the ridge's own
    /// hairline of shade under it read as a row of 2 px dashes, and a lit band ran inside it beside the terminator.
    func testShadedTakesOneCleanShape() throws {
        let b = try picture()
        for (k, twin) in [(4, 0), (5, 1)] {
            let s = shade(b, shaded: k, twin: twin)
            print("tone steps: cell \(k) differs from its twin at \(s.count) px, \(s.largest) in one shape, \(s.speckle) in specks, \(s.darker) darker")
            XCTAssertGreaterThan(s.count, 4000, "cell \(k) takes a shade")
            XCTAssertGreaterThanOrEqual(Double(s.largest), 0.9 * Double(s.count), "cell \(k)'s shade is one shape")
            XCTAssertLessThan(s.speckle, 10, "cell \(k)'s shade leaves no specks or dashes")
            XCTAssertGreaterThanOrEqual(Double(s.darker), 0.99 * Double(s.count), "cell \(k) is only ever deeper")
        }
    }

    /// The longest stack of consecutive rows of cell `k` each holding a run of the lit tone narrower than 20 px with a
    /// deeper cream on both sides: a band runs down many rows, a corner where two edges meet only a few.
    func sliverStack(_ b: LookBitmap, cell k: Int, lit: RGB) -> Int {
        var rows = Set<Int>()
        for y in 0 ..< b.height {
            var x = k * cell
            while x < (k + 1) * cell {
                guard close(pixel(b, x, y), lit) else { x += 1; continue }
                var end = x
                while end < (k + 1) * cell, close(pixel(b, end, y), lit) { end += 1 }
                if end - x < 20, x > k * cell, end < (k + 1) * cell {
                    let before = pixel(b, x - 1, y), after = pixel(b, end, y)
                    if cream(before), cream(after), before.luma < lit.luma - 20, after.luma < lit.luma - 20 { rows.insert(y) }
                }
                x = end
            }
        }
        var longest = 0
        for y in rows where !rows.contains(y - 1) {
            var n = 1
            while rows.contains(y + n) { n += 1 }
            longest = max(longest, n)
        }
        return longest
    }

    /// Inside the shade, no lit tone stands between the cast shade and the ball's own: no narrow run of the lit tone
    /// between deeper ones stacks down more than sixteen rows; the corner where the shade's edge meets the terminator
    /// stacks eight, and as first drawn a run about 10 px wide stood in all 72 rows the shade crossed the terminator.
    func testNoLitBandInsideTheShade() throws {
        let b = try picture()
        let lit = tones(b, cell: 0)[0]
        for k in [4, 5] {
            let stack = sliverStack(b, cell: k, lit: lit)
            XCTAssertLessThanOrEqual(stack, 16, "cell \(k): a lit sliver stands in \(stack) rows running")
        }
    }
}
