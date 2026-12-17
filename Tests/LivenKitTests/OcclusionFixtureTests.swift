import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The bowl ball (`Fixtures/occlusion/`): a lit ball resting in an open bowl reads closed at its foot and darker in the
/// picture than the same ball with no occlusion, a ball alone is darkened nowhere, a toned ball is drawn as it was, and
/// the ball's surface buried in a bead pushed half into it reads open rather than closed, and a bowl drawn at less than
/// full opacity closes nothing while one whose opacity formula holds at 1 closes as any mesh does.
final class OcclusionFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/occlusion/bowl.liven")

    func load() throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
    }

    /// The ball of the use `use` as drawn at 0, its points in its part's space.
    func ball(_ s: Scene, _ use: String) throws -> SurfaceMesh {
        let n = try XCTUnwrap(s.actors.indices.first { s.named["\(use)/ball"] == .shape($0) }, use)
        let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
        return try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: s.formLens(at: 0))?.surface?.mesh)
    }

    func mean(_ values: [Float]) -> Float { values.reduce(0, +) / Float(max(1, values.count)) }

    func testABallInABowlIsClosedAtItsFoot() throws {
        let surface = try ball(try load(), "on")
        let open = try XCTUnwrap(surface.openShare)
        let ys = surface.positions.map(\.y)
        let foot = try XCTUnwrap(ys.indices.min { ys[$0] < ys[$1] }), crown = try XCTUnwrap(ys.indices.max { ys[$0] < ys[$1] })
        XCTAssertLessThan(open[foot], 0.25, "the foot, 3 px over the bowl's floor, is closed")
        XCTAssertEqual(open[crown], 1, "the crown, above the bowl's rim, is open")
        // The ball spans y from -77 to 23: its lowest third mostly closed, its highest third wholly open.
        let low = ys.indices.filter { ys[$0] < -44 }.map { open[$0] }, high = ys.indices.filter { ys[$0] > -10 }.map { open[$0] }
        XCTAssertLessThan(mean(low), 0.5)
        XCTAssertEqual(high.min(), 1)
    }

    /// The pair in the first row, lit with occlusion at the left and with none 400 px to its right: the left is
    /// nowhere lighter, darker in all, and the same at the ball's crown.
    func testTheLitBallIsDarkerWhereItIsClosed() throws {
        let b = try LookBitmap(try load().image(at: 0, scale: 1, ground: true))
        func luma(_ x: Int, _ y: Int) -> Int {
            let i = (y * b.width + x) * 4
            return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
        }
        var left = 0, right = 0, lighter = 0, darker = 0
        for y in 40 ..< 275 {
            for x in 60 ..< 340 {
                let l = luma(x, y), r = luma(x + 400, y)
                left += l
                right += r
                if l > r + 9 { lighter += 1 }
                if l + 30 < r { darker += 1 }
            }
        }
        XCTAssertEqual(lighter, 0, "occlusion lightens nothing")
        XCTAssertGreaterThan(darker, 300, "and darkens the ball where the bowl closes it in")
        XCTAssertLessThan(left, right)
        // The crown's first rows of the ball: open, and drawn alike.
        let top = try XCTUnwrap((40 ..< 275).first { y in luma(200, y) != luma(200, 39) })
        for y in top ..< top + 6 { XCTAssertEqual(luma(200, y), luma(600, y), accuracy: 6, "row \(y)") }
    }

    func testABallAloneIsDarkenedNowhere() throws {
        let surface = try ball(try load(), "alone")
        XCTAssertEqual(surface.openShare.map { $0.min() } ?? 1, 1)
    }

    /// A toned ball sets occlusion aside: no shares, and the pair in the second row drawn alike.
    func testAToneBallIsUnchanged() throws {
        let s = try load()
        XCTAssertNil(try ball(s, "toned-on").openShare)
        let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        var differ = 0
        for y in 290 ..< 525 {
            for x in 60 ..< 340 {
                let i = (y * b.width + x) * 4, j = i + 400 * 4
                for c in 0 ..< 3 where abs(Int(b.bytes[i + c]) - Int(b.bytes[j + c])) > 3 { differ += 1 }
            }
        }
        XCTAssertEqual(differ, 0)
    }

    /// The bowl's opacity by `bowl_fade`: left at its default it holds at 1 and closes the ball's foot as it does with
    /// no formula; held at a half, or moving in time, it closes nothing, so a faded mesh leaves no darkening behind.
    func testOnlyABowlDrawnBelowFullOpacityClosesNothing() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("occlusion-fade-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let props = movie.deletingLastPathComponent().appendingPathComponent("props/bowl-ball.toml")
        try FileManager.default.copyItem(at: props, to: folder.appendingPathComponent("props/bowl-ball.toml"))
        let text = """
        size = [800, 300]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [camera]
        kind = "orthographic"

        [[shape]]
        cast-member = "bowl-ball"
        id = "whole"
        at = [150, 150]

        [[shape]]
        cast-member = "bowl-ball"
        id = "half"
        at = [400, 150]
        with = { bowl_fade = 0.5 }

        [[shape]]
        cast-member = "bowl-ball"
        id = "moving"
        at = [650, 150]
        with = { bowl_fade = "= 1 - 0.5 * t" }
        """
        let file = folder.appendingPathComponent("fade.liven")
        try text.write(to: file, atomically: true, encoding: .utf8)
        let s = try XCTUnwrap(try loadDrawing(scene: file) as? Scene)
        func foot(_ use: String) throws -> Float {
            let surface = try ball(s, use)
            let ys = surface.positions.map(\.y)
            let i = try XCTUnwrap(ys.indices.min { ys[$0] < ys[$1] })
            return surface.openShare?[i] ?? 1
        }
        XCTAssertLessThan(try foot("whole"), 0.25, "a bowl whose opacity holds at 1 closes the foot")
        XCTAssertEqual(try foot("half"), 1, "a bowl held at half its opacity closes nothing")
        XCTAssertEqual(try foot("moving"), 1, "a bowl whose opacity moves closes nothing")
    }

    /// The bead, a closed loft of radius 16 about the ball's front, pointed toward its poles as a loft of a ball's rings is,
    /// holds the ball's surface within 10 px of its middle: those vertices read wholly open, where read as cast they would
    /// be closed and darken the visible surface about the bead.
    func testASurfaceBuriedInAnotherMeshIsOpen() throws {
        let surface = try ball(try load(), "buried")
        let open = try XCTUnwrap(surface.openShare)
        let bead = SIMD3<Float>(0, -27, 50)
        let inside = surface.positions.indices.filter { simd_distance(surface.positions[$0], bead) < 10 }
        XCTAssertFalse(inside.isEmpty)
        for i in inside { XCTAssertEqual(open[i], 1, "vertex \(i) at \(surface.positions[i]) inside the bead") }
        // Just outside it the bead closes the ball in, as any neighbor does.
        let ring = surface.positions.indices.filter { (17 ..< 22).contains(simd_distance(surface.positions[$0], bead)) }
        XCTAssertFalse(ring.isEmpty)
        XCTAssertLessThan(mean(ring.map { open[$0] }), 0.9)
    }
}
