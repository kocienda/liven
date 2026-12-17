import XCTest
import CoreGraphics
import Foundation
import simd
import LivenEngine
@testable import LivenKit

/// The lit finish's variation, sheen and wet lobe, held by reading pixels. A lit tube is drawn under a light from the
/// viewer, so a round tube lights the same however it turns about its own axis and only its pattern can tell a turn.
final class LitVariationFixtureTests: XCTestCase {
    /// A tube 400 px long and 120 across, lofted through two parts so one can twist about the axis, its lit
    /// finish given `keys`, with no highlight unless they write one.
    func tube(_ keys: String) -> String {
        let highlight = keys.contains("highlight =") ? "" : "highlight = 0"
        return """
        height = 400

        [group.upper]
        joint = [0, -150, 0]

        [group.lower]
        in = "upper"
        joint = [0, 0, 0]

        [pose.twist]
        lower = { turn = [0, 180, 0] }

        [[shape]]
        in = "upper"
        id = "tube"
        kind = "mesh"
        axis = [[0, -200, 0], "upper", "lower", [0, 200, 0]]
        blend = 0.1
        rings = [
          { at = 0, size = [120, 120] },
          { at = 1, size = [120, 120] },
        ]
        around = 64
        steps = 64
        color = "#b08060"
        finish = "lit"
        \(highlight)
        \(keys)
        """
    }

    /// The tube's use, with `use` written on it and `after` after it, under a light from the viewer.
    func movie(_ use: String = "", after: String = "") -> String {
        """
        size = [600, 600]
        fps = 2
        end = 2

        [style]
        name = "neomod"

        [light]
        sky = "#202020"
        from = [0, 0, 1]

        [camera]

        [[shape]]
        cast-member = "tube"
        id = "t"
        at = [300, 100]
        \(use)
        \(after)
        """
    }

    func draw(_ member: String, _ movie: String, at time: Double = 1) throws -> LookBitmap {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lit-variation-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/tube.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("tube.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return try LookBitmap(try s.image(at: time, scale: 1, ground: true))
    }

    func rgb(_ b: LookBitmap, _ x: Int, _ y: Int) -> SIMD3<Double> {
        let i = (y * b.width + x) * 4
        return SIMD3(Double(b.bytes[i]), Double(b.bytes[i + 1]), Double(b.bytes[i + 2]))
    }

    func level(_ b: LookBitmap, _ x: Int, _ y: Int) -> Double { simd_dot(rgb(b, x, y), SIMD3(0.2126, 0.7152, 0.0722)) }

    /// The mean difference in level between two pictures over the rows `rows` and the columns `columns`.
    func difference(_ a: LookBitmap, _ b: LookBitmap, rows: Range<Int>, columns: Range<Int>, shift: Int = 0) -> Double {
        var sum = 0.0, n = 0.0
        for y in rows {
            for x in columns {
                sum += abs(level(a, x, y) - level(b, x + shift, y))
                n += 1
            }
        }
        return sum / n
    }

    /// How alike a picture's change from `plain` is to itself moved `dx` across and `dy` down, from 1, the same, to
    /// 0, unrelated, over the tube's middle: the length of a streak each way.
    func likeness(_ varied: LookBitmap, _ plain: LookBitmap, dx: Int, dy: Int) -> Double {
        let rows = 120..<420, columns = 270..<330
        func d(_ x: Int, _ y: Int) -> Double { level(varied, x, y) - level(plain, x, y) }
        var mean = 0.0
        for y in rows { for x in columns { mean += d(x, y) } }
        mean /= Double(rows.count * columns.count)
        var together = 0.0, alone = 0.0
        for y in rows {
            for x in columns {
                let a = d(x, y) - mean, b = d(x + dx, y + dy) - mean
                together += a * b
                alone += a * a
            }
        }
        return together / alone
    }

    /// The change from `plain` across the tube along row 250, a value a column from 240 to 359.
    func across(_ lit: LookBitmap, _ plain: LookBitmap) -> [Double] {
        (240..<360).map { level(lit, $0, 250) - level(plain, $0, 250) }
    }

    // The tube runs down rows 20 to 460 and columns 240 to 360. The twist turns the stretch above about row 80 and
    // spreads over the rows just below it, so rows 25 to 55 turn and rows 110 to 440 stay.
    let turning = 25..<55, staying = 110..<440, middle = 250..<350
    let twist = "[[go]]\nuse = \"t\"\nto = \"twist\"\nat = 0\ndur = 0.5"

    /// The noise is read where the surface stood at rest, so it goes with the tube: twisting a stretch of it half a
    /// turn about its axis leaves the plain tube as it was but shows the turned stretch's other side.
    func testVariationGoesWithAPartThatTurns() throws {
        for keys in ["mottle = 1\nmottle_size = 10", "grain = 1\ngrain_size = 60"] {
            let plain = tube(""), varied = tube(keys)
            let plainRest = try draw(plain, movie()), plainTwisted = try draw(plain, movie(after: twist))
            let rest = try draw(varied, movie()), twisted = try draw(varied, movie(after: twist))
            XCTAssertLessThan(difference(plainRest, plainTwisted, rows: turning, columns: middle), 0.5, keys)
            XCTAssertGreaterThan(difference(plainRest, rest, rows: turning, columns: middle), 3, "\(keys) varies the tube")
            XCTAssertLessThan(difference(rest, twisted, rows: staying, columns: middle), 0.5, "\(keys): the stretch that stays keeps its pattern")
            XCTAssertGreaterThan(difference(rest, twisted, rows: turning, columns: middle), 4, "\(keys): the turned stretch shows its other side")
        }
    }

    /// A turn of the whole use shows the tube's back, and a move carries its pattern with it: seen by an orthographic
    /// camera, which sees a thing moved aside from the same way, the moved tube is the same picture moved.
    func testVariationGoesWithTheUseThatTurnsAndMoves() throws {
        let plain = tube(""), mottled = tube("mottle = 1\nmottle_size = 10")
        let all = 30..<450
        let rest = try draw(mottled, movie())
        XCTAssertLessThan(difference(try draw(plain, movie()), try draw(plain, movie("turn = [0, 180, 0]")), rows: all, columns: middle), 0.5)
        XCTAssertGreaterThan(difference(rest, try draw(mottled, movie("turn = [0, 180, 0]")), rows: all, columns: middle), 4)
        let flat = movie().replacingOccurrences(of: "[camera]\n", with: "[camera]\nkind = \"orthographic\"\n")
        let aside = flat.replacingOccurrences(of: "at = [300, 100]", with: "at = [340, 100]")
        XCTAssertLessThan(difference(try draw(plain, flat), try draw(plain, aside), rows: all, columns: middle, shift: 40), 0.5)
        XCTAssertLessThan(difference(try draw(mottled, flat), try draw(mottled, aside), rows: all, columns: middle, shift: 40), 0.5)
    }

    /// A grain's streaks run along the loft unless `grain_way` turns them: alike far further that way than across.
    func testAGrainRunsAlongTheLoftOrItsWay() throws {
        let plain = try draw(tube(""), movie())
        let along = try draw(tube("grain = 1\ngrain_size = 60"), movie())
        XCTAssertGreaterThan(likeness(along, plain, dx: 0, dy: 6), likeness(along, plain, dx: 6, dy: 0) + 0.2)
        let round = try draw(tube("grain = 1\ngrain_size = 60\ngrain_way = [1, 0, 0]"), movie())
        XCTAssertGreaterThan(likeness(round, plain, dx: 6, dy: 0), likeness(round, plain, dx: 0, dy: 6) + 0.2)
        // A mottle's blotches are alike as far each way.
        let mottled = try draw(tube("mottle = 1\nmottle_size = 20"), movie())
        XCTAssertEqual(likeness(mottled, plain, dx: 0, dy: 6), likeness(mottled, plain, dx: 6, dy: 0), accuracy: 0.2)
    }

    /// A sheen adds light where the tube turns edge-on to the eye and none where it faces it.
    func testASheenIsBrightestAtTheSilhouette() throws {
        let plain = try draw(tube(""), movie())
        let change = across(try draw(tube("sheen = 1"), movie()), plain)
        XCTAssertLessThan(abs(change[60]), 1, "facing the eye, no sheen")
        let peak = try XCTUnwrap(change.indices.max { change[$0] < change[$1] })
        XCTAssertGreaterThan(change[peak], 10)
        XCTAssertGreaterThan(abs(peak - 60), 45, "brightest within 15 px of the silhouette")
        // Tinted by its color: a red sheen adds red and little blue.
        let red = try draw(tube("sheen = 1\nsheen_color = \"#ff0000\""), movie())
        let x = 240 + peak
        XCTAssertGreaterThan(rgb(red, x, 250).x - rgb(plain, x, 250).x, 4 * max(rgb(red, x, 250).z - rgb(plain, x, 250).z, 0.5))
    }

    /// The wet lobe is a second, tight highlight: where the broad one would be, far narrower.
    func testTheWetLobeIsSmallerThanTheBroadOne() throws {
        let plain = try draw(tube(""), movie())
        func width(_ change: [Double]) -> Int {
            let most = change.max() ?? 0
            return change.filter { $0 > most / 2 }.count
        }
        let broad = across(try draw(tube("highlight = 1\nhighlight_size = 0.5"), movie()), plain)
        let wet = across(try draw(tube("wet = 1"), movie()), plain)
        XCTAssertGreaterThan(wet.max() ?? 0, 20)
        let peak = try XCTUnwrap(wet.indices.max { wet[$0] < wet[$1] })
        XCTAssertLessThan(abs(peak - 60), 4, "between the light and the eye, both straight on")
        XCTAssertGreaterThanOrEqual(width(wet), 1)
        XCTAssertLessThan(width(wet) * 3, width(broad))
        // It lies over the broad one rather than in its place, a dim one so neither is cut off at white.
        let dim = across(try draw(tube("highlight = 0.2\nhighlight_size = 0.5"), movie()), plain)
        let both = across(try draw(tube("highlight = 0.2\nhighlight_size = 0.5\nwet = 1"), movie()), plain)
        XCTAssertGreaterThan(both[60], dim[60] + 10)
        XCTAssertEqual(both[30], dim[30], accuracy: 1)
    }
}
