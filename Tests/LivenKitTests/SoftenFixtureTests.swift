import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The soften tube (`Fixtures/soften/`): a tube with a ridge shorter than a distance and a swell far longer, drawn as
/// written and with its tones worked from normals smoothed over that distance. The tones are read from the picture:
/// the ridge's patch is there as written and gone softened, the swell's band stands where it stood, and art laid
/// over the ridge takes the tube's tones either way.
final class SoftenFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/soften/tube.liven")

    /// Shares along the tube: the ridge's middle and the swell's two ends, as the member writes them.
    let ridge = 0.76667, swell = 0.13333 ... 0.53333

    func load() throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
    }

    func picture(_ s: Scene) throws -> LookBitmap {
        try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func rgb(_ b: LookBitmap, _ x: Int, _ y: Int) -> SIMD3<Int> {
        let i = (y * b.width + x) * 4
        return SIMD3(Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
    }

    func near(_ a: SIMD3<Int>, _ b: SIMD3<Int>, within: Int = 6) -> Bool {
        simd_reduce_max(simd_abs(a &- b)) <= within
    }

    /// Where the address `[along, around]` of the tube of the use `use` is seen in the picture.
    func seen(_ s: Scene, _ use: String, along: Double, around: Double) throws -> CGPoint {
        let tube = try XCTUnwrap(s.actors.indices.first { s.named["\(use)/tube"] == .shape($0) }, use)
        let place = try XCTUnwrap(s.formPlaces[tube]), part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let loft = try XCTUnwrap(try XCTUnwrap(s.actors[tube].shape as? MeshShape).loft)
        return try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: SurfaceAddress(along, around))))).point
    }

    /// Down the picture's column under the tube's address `around` degrees round, from the share `from` along it to
    /// the share `to`: whether each pixel is the tone at `lit`, a share along that same column, and the y of the first.
    func column(_ s: Scene, _ b: LookBitmap, _ use: String, around: Double, lit: Double, from: Double, to: Double) throws -> (top: Int, isLit: [Bool]) {
        let x = Int(try seen(s, use, along: lit, around: around).x.rounded())
        let tone = rgb(b, x, Int(try seen(s, use, along: lit, around: around).y.rounded()))
        let a = Int(try seen(s, use, along: from, around: around).y.rounded()), z = Int(try seen(s, use, along: to, around: around).y.rounded())
        let top = min(a, z), foot = max(a, z)
        return (top, (top ... foot).map { near(rgb(b, x, $0), tone) })
    }

    /// The y of each change between the lit tone and another down a column.
    func edges(_ column: (top: Int, isLit: [Bool])) -> [Int] {
        column.isLit.indices.dropFirst().filter { column.isLit[$0] != column.isLit[$0 - 1] }.map { column.top + $0 }
    }

    /// The bare tube is read 30 degrees round from its front, clear of the art at its front. The ridge, 8 px long,
    /// draws a band of another tone as written and none with the tube softened over 16 px.
    func testARidgeShorterThanTheDistanceDrawsNoPatch() throws {
        let s = try load(), b = try picture(s)
        let plain = try column(s, b, "plain", around: 30, lit: 0.95, from: ridge - 0.08, to: ridge + 0.08)
        let soft = try column(s, b, "soft", around: 30, lit: 0.95, from: ridge - 0.08, to: ridge + 0.08)
        let patch = plain.isLit.filter { !$0 }.count
        XCTAssertGreaterThanOrEqual(patch, 3, "as written the ridge draws a band of another tone, \(patch) px down the column")
        XCTAssertEqual(edges(plain).count, 2, "as written the ridge's band is one band")
        XCTAssertEqual(soft.isLit.filter { !$0 }.count, 0, "softened over twice its length the ridge steps no tone")
    }

    /// The swell, 120 px long, draws a band of another tone on its under side, and softened over 16 px each edge of
    /// the band stands within 2 px of where it stood, at the tube's front and 30 degrees round.
    func testASwellFarLongerThanTheDistanceKeepsItsToneEdges() throws {
        let s = try load(), b = try picture(s)
        for around in [0.0, 30] {
            let plain = edges(try column(s, b, "plain", around: around, lit: 0.95, from: swell.lowerBound - 0.05, to: swell.upperBound + 0.05))
            let soft = edges(try column(s, b, "soft", around: around, lit: 0.95, from: swell.lowerBound - 0.05, to: swell.upperBound + 0.05))
            XCTAssertEqual(plain.count, 2, "\(around)° round, as written the swell draws one band: its edges at \(plain)")
            XCTAssertEqual(soft.count, 2, "\(around)° round, softened the swell draws one band: its edges at \(soft)")
            guard plain.count == 2, soft.count == 2 else { continue }
            XCTAssertGreaterThan(plain[1] - plain[0], 40, "\(around)° round, the swell's band is wide")
            for k in 0 ..< 2 {
                XCTAssertLessThanOrEqual(abs(plain[k] - soft[k]), 2, "\(around)° round, the band's edge moved from \(plain[k]) to \(soft[k])")
            }
        }
    }

    /// The patch of toned art over the ridge at the tube's front takes the tube's tones where it lies: as written it
    /// steps into its own second tone on the ridge's under side, and softened it is one tone from end to end.
    func testTonedArtOverTheRidgeTakesTheSoftenedTone() throws {
        let s = try load(), b = try picture(s)
        // The patch is 40 px long about the ridge on a tube 300 long: its middle 30 px are read, lit by a place 13 px up it.
        let reach = 15.0 / 300, lit = ridge + 13.0 / 300
        let plain = try column(s, b, "plain", around: 0, lit: lit, from: ridge - reach, to: ridge + reach)
        let soft = try column(s, b, "soft", around: 0, lit: lit, from: ridge - reach, to: ridge + reach)
        // The lit tone read is the art's and not the tube's.
        let x = Int(try seen(s, "soft", along: lit, around: 0).x.rounded()), y = Int(try seen(s, "soft", along: lit, around: 0).y.rounded())
        let bare = try seen(s, "soft", along: 0.95, around: 0)
        XCTAssertFalse(near(rgb(b, x, y), rgb(b, Int(bare.x.rounded()), Int(bare.y.rounded())), within: 30), "the patch is painted over the tube")
        XCTAssertGreaterThanOrEqual(plain.isLit.filter { !$0 }.count, 3, "as written the art steps a tone on the ridge's under side")
        XCTAssertEqual(edges(plain).count, 2, "as written the art's deeper tone is one band")
        XCTAssertEqual(soft.isLit.filter { !$0 }.count, 0, "softened the art over the ridge is one tone")
    }

    /// Softening changes the tones and nothing of the shape: where the two tubes stand, the same pixels are wholly
    /// the ground's, so the same hold some of the tube.
    func testSofteningMovesNoOutline() throws {
        let s = try load(), b = try picture(s)
        let ground = rgb(b, 2, 2), half = b.width / 2
        var differing = 0, tube = 0
        for y in 0 ..< b.height {
            for x in 0 ..< half {
                let plain = rgb(b, x, y) == ground, soft = rgb(b, x + half, y) == ground
                if plain != soft { differing += 1 }
                if !plain { tube += 1 }
            }
        }
        XCTAssertGreaterThan(tube, 100_000)
        XCTAssertEqual(differing, 0, "\(differing) px are the tube's under one use and the ground's under the other")
    }

    /// A load that takes the memory of a load at another distance draws what a cold load draws: the distance is part
    /// of what a member's kept work is kept by.
    func testAWarmLoadAtAnotherDistanceEqualsACold() throws {
        let text = try String(contentsOf: movie, encoding: .utf8)
        let edited = text.replacingOccurrences(of: "with = { soften = 16 }", with: "with = { soften = 6 }")
        XCTAssertNotEqual(text, edited)
        let memory = LoadMemory()
        let first = try picture(try XCTUnwrap(try loadDrawing(text: text, at: movie, memory: memory) as? Scene))
        let warm = try picture(try XCTUnwrap(try loadDrawing(text: edited, at: movie, memory: memory) as? Scene))
        let cold = try picture(try XCTUnwrap(try loadDrawing(text: edited, at: movie) as? Scene))
        XCTAssertEqual(warm.bytes, cold.bytes)
        XCTAssertNotEqual(warm.bytes, first.bytes, "the distance changes the picture")
    }
}
