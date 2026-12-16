import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The crossing ball (`Fixtures/crossing/`): a lit ball half sunk through a skin, a ball of radius 160 open behind, so
/// the skin is a sheet. Each of the ball's vertices stands inside the skin or out through it, by how far it stands from
/// the skin's middle against the skin's radius; the line where the skin crosses the ball is where that changes. The
/// readings are the open shares on either side of that line and at the line itself, worked along each edge of the
/// ball's triangles that crosses it as the painter blends a share between two corners, and the ball's pixels the
/// occlusion darkens beside the same ball with none.
final class CrossingFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/crossing/crossing.liven")
    /// The skin's radius about the member's origin.
    let skin: Float = 160

    func load() throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
    }

    /// The ball of the use `use` as drawn at 0, its points in its part's space.
    func ball(_ s: Scene, _ use: String) throws -> SurfaceMesh {
        let n = try XCTUnwrap(s.actors.indices.first { s.named["\(use)/ball"] == .shape($0) }, use)
        let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
        return try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: s.formLens(at: 0))?.surface?.mesh)
    }

    /// What the shares read on either side of the crossing and at it.
    struct Reading: CustomStringConvertible {
        /// Mean shares of the vertices inside the skin within 6 px of it, out through it within 6 px, out past 12 px,
        /// and inside deeper than 20 px.
        var inNear: Float, outNear: Float, outFar: Float, inDeep: Float
        /// The least share of a vertex out through the skin past 12 px.
        var outFarLeast: Float
        /// Over each edge that crosses the skin, the share the painter blends at the crossing, its mean and least, and
        /// how much darker that is than the edge's outer corner, its mean and most.
        var lineMean: Float, lineLeast: Float, bleedMean: Float, bleedMost: Float
        var edges: Int

        var description: String {
            String(format: "inside near %.3f, deep %.3f; outside near %.3f, far %.3f (least %.3f); at the line mean %.3f, least %.3f over %d edges; darker than the outer corner by %.3f on average, %.3f at most",
                   inNear, inDeep, outNear, outFar, outFarLeast, lineMean, lineLeast, edges, bleedMean, bleedMost)
        }
    }

    func mean(_ values: [Float]) -> Float { values.reduce(0, +) / Float(max(1, values.count)) }

    func reading(_ surface: SurfaceMesh) throws -> Reading {
        let open = try XCTUnwrap(surface.openShare)
        let d = surface.positions.map { simd_length($0) - skin }
        func shares(_ keep: (Float) -> Bool) -> [Float] { d.indices.filter { keep(d[$0]) }.map { open[$0] } }
        var line: [Float] = [], bleed: [Float] = []
        var seen = Set<UInt64>()
        let ix = surface.indices
        for k in stride(from: 0, to: ix.count - 2, by: 3) {
            for (a, b) in [(ix[k], ix[k + 1]), (ix[k + 1], ix[k + 2]), (ix[k + 2], ix[k])] {
                let lo = min(a, b), hi = max(a, b)
                guard seen.insert(UInt64(lo) << 32 | UInt64(hi)).inserted else { continue }
                let da = d[Int(a)], db = d[Int(b)]
                guard (da < 0) != (db < 0) else { continue }
                let t = da / (da - db)
                let at = open[Int(a)] + t * (open[Int(b)] - open[Int(a)])
                let outer = da > 0 ? open[Int(a)] : open[Int(b)]
                line.append(at)
                bleed.append(outer - at)
            }
        }
        return Reading(inNear: mean(shares { $0 < 0 && $0 > -6 }), outNear: mean(shares { $0 >= 0 && $0 < 6 }),
                       outFar: mean(shares { $0 > 12 }), inDeep: mean(shares { $0 < -20 }),
                       outFarLeast: shares { $0 > 12 }.min() ?? 1,
                       lineMean: mean(line), lineLeast: line.min() ?? 1, bleedMean: mean(bleed), bleedMost: bleed.max() ?? 0,
                       edges: line.count)
    }

    /// The ball's pixels in the first use darker by more than `by` (of 765) than the same pixel of the second use
    /// 400 px of the frame to its right, `apart` pixels of a picture drawn at `apart / 400`, which draws the ball with
    /// no occlusion: the ball's pixels are those of its pale color.
    func darkened(_ b: LookBitmap, rows: Range<Int>, apart: Int, by: Int) -> (pixels: Int, ball: Int) {
        func px(_ x: Int, _ y: Int) -> SIMD3<Int> {
            let i = (y * b.width + x) * 4
            return SIMD3(Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
        }
        var pixels = 0, ball = 0
        for y in rows {
            for x in 0 ..< apart {
                let off = px(x + apart, y)
                // The ball's pale color, lit or in its own shade: near gray, unlike the skin's warm brown or the ground.
                guard abs(off.x - off.z) < 40, off.x + off.y + off.z > 150, off.x >= off.z - 4 else { continue }
                ball += 1
                let on = px(x, y)
                if (on.x + on.y + on.z) + by < off.x + off.y + off.z { pixels += 1 }
            }
        }
        return (pixels, ball)
    }

    /// The shares about the line where the skin crosses the ball, and the ball's pixels the occlusion darkens, for each
    /// row. A ball with no skin is open everywhere, the ball just inside the skin is closed in by it, and out past 12 px
    /// through it the ball is open. And the visible ball takes no black from the covered ball across the line: the
    /// share blended where an edge crosses the skin is within 0.2 of its outer corner's (as found, the shallow row's
    /// fell 0.816 below it, to 0.184), and no pixel of the ball is darker than the same ball with no occlusion by more
    /// than 90 of 765 (as found, 122 were, and 32 by more than 180, a jagged dark rim along the crossing).
    func testTheSharesAboutTheCrossing() throws {
        let s = try load()
        let b = try LookBitmap(try s.image(at: 0, scale: 2, ground: true))
        for (row, prefix, rows) in [("half sunk", "", 0 ..< 880), ("shallow", "shallow-", 880 ..< 1760)] {
            let on = try reading(try ball(s, prefix + "on"))
            print("crossing, \(row), with the skin: \(on)")
            XCTAssertGreaterThan(on.edges, 0, "\(row): edges of the ball cross the skin")
            XCTAssertLessThan(on.inNear, 1, "\(row): the ball just inside the skin is closed in by it")
            XCTAssertGreaterThan(on.outFarLeast, 0.9, "\(row): out past 12 px the ball is open")
            let bare = try XCTUnwrap(try ball(s, prefix + "bare").openShare)
            XCTAssertEqual(bare.min(), 1, "\(row): with no skin the ball is closed nowhere")
            XCTAssertLessThan(on.bleedMost, 0.2, "\(row): the covered ball's share is not blended onto the visible ball")
            for by in [30, 90, 180] {
                let (pixels, ball) = darkened(b, rows: rows, apart: 800, by: by)
                print("crossing, \(row), the ball's pixels darker with occlusion by more than \(by) of 765: \(pixels) of \(ball)")
                if by >= 90 { XCTAssertEqual(pixels, 0, "\(row): no dark rim along the crossing, by more than \(by) of 765") }
            }
        }
    }
}
