import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Art on a surface whose relief moves (`Fixtures/art-rise/`): art whose own outline stands still is lifted once and
/// carried onto the surface as it stands in each frame; art a formula moves is lifted once in each frame it moves in
/// and in no frame it does not, though its formula may move it in any; and over a pit sunk under it, with a round
/// edge near the loft's closed end, its lift is short at a large size.
final class ArtRiseTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/art-rise")

    func load(_ name: String, _ change: (String) -> String = { $0 }) throws -> Scene {
        let url = fixtures.appendingPathComponent("\(name).liven")
        let text = change(try String(contentsOf: url, encoding: .utf8))
        return try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
    }

    /// The surfaces the cache made for each of `frames` of `s`, painted in order.
    func made(_ s: Scene, frames: ClosedRange<Int>) throws -> [Int] {
        let painter = try MetalPainter.shared
        return try frames.map { f in
            let before = SurfaceCache.shared.made
            let plan = try s.plan(at: Double(f) / s.env.fps, scale: 1, ground: true, store: s.paintStore)
            var timing = PaintTiming.Picture()
            _ = try painter.paint(plan, store: s.paintStore, timing: &timing)
            return SurfaceCache.shared.made - before
        }
    }

    /// The triangles of art `name` as `s` draws it at `t`.
    func triangles(_ s: Scene, _ name: String, at t: Double) throws -> Int {
        guard case .shape(let n)? = s.named[name] else { throw XCTSkip("no `\(name)`") }
        let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], t), name)
        let surface = try XCTUnwrap(try XCTUnwrap(s.formDrawn(n, pose, at: t, lens: s.formLens(at: t)), name).surface, name)
        return surface.mesh.indices.count / 3
    }

    func testArtAtRestOnARisingHostIsLiftedOnceAndCarried() throws {
        let s = try load("carried")
        _ = try s.image(at: 0, scale: 1, ground: true)
        // The wing rises from 0.25 s to 1.25 s, frames 2 to 10: the nostril over it is carried and nothing is made.
        XCTAssertEqual(try made(s, frames: 1 ... 12), Array(repeating: 0, count: 12))
        XCTAssertGreaterThan(try triangles(s, "nose/nostril", at: 0.75), 50)
    }

    func testArtAFormulaMovesIsLiftedOnceInEachFrameItMovesIn() throws {
        // `flare` as a formula of the time, so the nostril's `frame.scale` may move it in any frame and it never
        // rests: level for the first second, then rising.
        let s = try load("grown") {
            let level = $0.replacingOccurrences(of: "flare = 0, grow = 1", with: "flare = \"= max(0, t - 1)\", grow = 1")
            return String(level[..<(level.range(of: "[[go]]")?.lowerBound ?? level.endIndex)])
        }
        _ = try s.image(at: 0, scale: 1, ground: true)
        XCTAssertEqual(try made(s, frames: 1 ... 8), Array(repeating: 0, count: 8), "while its outline stands still its last lift serves")
        XCTAssertEqual(try made(s, frames: 9 ... 12), Array(repeating: 1, count: 4), "and each frame that moves it lifts it once")
    }

    func testAGrownNostrilOverARoundPitIsLiftedInShortOrderAtEightTimes() throws {
        // The fixture at eight times its written size, where the lift once took a second a frame, and at sixteen
        // times over four; the skull's close-up, larger again, never finished.
        let s = try load("pit") {
            $0.replacingOccurrences(of: "size = [600, 600]", with: "size = [2400, 2400]").replacingOccurrences(of: "at = [300, 300]", with: "at = [1200, 1200]")
                .replacingOccurrences(of: "size = 480", with: "size = 1920")
        }
        var counts: [Int] = []
        let (_, seconds) = try cpuSeconds {
            for f in 3 ... 8 { counts.append(try triangles(s, "nose/nostril-grown", at: Double(f) / s.env.fps)) }
        }
        XCTAssertGreaterThan(try XCTUnwrap(counts.min()), 2_000, "\(counts)")
        XCTAssertLessThan(try XCTUnwrap(counts.max()), 120_000, "\(counts)")
        // Six frames' lifts take about 0.5 s of processor time alone in the tests' build, and took over 6 s; the bound
        // is several times today's, so only a cost of a worse order fails it.
        XCTAssertLessThan(seconds, 3.0)
    }
}
