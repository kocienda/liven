import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Art names the surfaces it lies on (`SurfacePaint.host`): the very meshes its plan paints them by in the same
/// picture, one for art on a mesh and two, the shell's and the shell's host's, for art on a shell. A surface that is
/// no art names none.
final class ArtHostTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    /// Every surface a movie's plan hands the painter at its start: its mesh and its paint.
    func surfaces(_ movie: String) throws -> [(mesh: SurfaceMesh, paint: SurfacePaint)] {
        let scene = try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent(movie)) as? Scene)
        var found: [(SurfaceMesh, SurfacePaint)] = []
        for item in try scene.plan(at: 0, scale: 1, ground: true).items {
            for op in item.ops { if case .surface(let mesh, let paint) = op { found.append((mesh, paint)) } }
        }
        return found
    }

    /// The count of art by how many surfaces it names, each of them checked to be a surface the plan paints.
    func hostCounts(_ movie: String) throws -> [Int: Int] {
        let all = try surfaces(movie)
        let painted = Set(all.filter { !$0.paint.art }.map { ObjectIdentifier($0.mesh) })
        var counts: [Int: Int] = [:]
        for (_, paint) in all {
            guard paint.art else {
                XCTAssertTrue(paint.host.isEmpty, "\(movie): a surface that is no art names no host")
                continue
            }
            counts[paint.host.count, default: 0] += 1
            for host in paint.host {
                XCTAssertTrue(painted.contains(ObjectIdentifier(host)), "\(movie): art names a surface its plan paints")
            }
        }
        return counts
    }

    /// A plan with no art naming what it lies on, which the painter paints as it did before art was marked: by depth
    /// and its sliver alone.
    static func unmarked(_ plan: FramePlan) -> FramePlan {
        var plan = plan
        for i in plan.items.indices {
            plan.items[i].ops = plan.items[i].ops.map { op in
                guard case .surface(let mesh, var paint) = op else { return op }
                paint.host = []
                return .surface(mesh, paint)
            }
        }
        return plan
    }

    /// How many pixels of a plan's picture differ from the picture of the same plan with no art marked, those within
    /// 2 px of the ground, whose color is the picture's first pixel's, left out; and how many pieces of art the
    /// plan holds. Art is lifted a quarter px off its surface, so at the surface's outline a sliver of it once hung
    /// past the outline over the ground, and marked it does not: those are the pixels left out.
    static func markMoves(_ plan: FramePlan) throws -> (pixels: Int, art: Int) {
        var record = PaintTiming.Picture()
        let marked = try LookBitmap(try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record))
        let plain = try LookBitmap(try MetalPainter.shared.paint(unmarked(plan), store: PaintStore(), timing: &record))
        var differing = 0
        let ground = Array(marked.bytes[0 ..< 4])
        func isGround(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < marked.width, y < marked.height else { return true }
            let i = (y * marked.width + x) * 4
            return Array(marked.bytes[i ..< i + 4]) == ground
        }
        for i in stride(from: 0, to: marked.bytes.count, by: 4) where marked.bytes[i ..< i + 4] != plain.bytes[i ..< i + 4] {
            let x = (i / 4) % marked.width, y = (i / 4) / marked.width
            var atOutline = false
            for dy in -2 ... 2 { for dx in -2 ... 2 where isGround(x + dx, y + dy) { atOutline = true } }
            if !atOutline { differing += 1 }
        }
        let art = plan.items.flatMap(\.ops).filter { if case .surface(_, let paint) = $0 { !paint.host.isEmpty } else { false } }.count
        return (differing, art)
    }

    /// The surface art lies on, drawn again to take its mark, lands on the very depth it wrote: where nothing
    /// covers the art, marking it changes no pixel inside its surface's outline. Held for surfaces painted joined
    /// under one row, bent through joints and carrying a region, at rest and moved, and for art on a shell and over
    /// relief, fixed and rising.
    func testWhereNothingCoversArtItsMarkChangesNoPixel() throws {
        for (movie, t) in [("mesh/egg.liven", 0.0), ("mesh/turning.liven", 0.5), ("bend/dressed.liven", 0), ("carried/shut.liven", 0),
                           ("carried/opening.liven", 0.5), ("drawn-size/small-10x.liven", 0), ("covered/camera.liven", 0), ("covered/flat.liven", 0),
                           ("shell/egg.liven", 0),("relief/egg.liven", 0), ("relief-mouth/mouth.liven", 0), ("relief-mouth/opening.liven", 0.5)] {
            var text = try String(contentsOf: fixtures.appendingPathComponent(movie), encoding: .utf8)
            // The covered ball with no cap, which is what would cover its art.
            text = text.replacingOccurrences(of: "capped = 1", with: "capped = 0")
            let scene = try XCTUnwrap(try loadDrawing(text: text, at: fixtures.appendingPathComponent(movie)) as? Scene)
            let moved = try Self.markMoves(try scene.plan(at: t, scale: 1, ground: true))
            XCTAssertGreaterThan(moved.art, 0, "\(movie) holds art")
            XCTAssertEqual(moved.pixels, 0, "\(movie) at \(t): pixels the mark changes")
        }
    }

    func testArtOnAMeshNamesItsMesh() throws {
        for movie in ["covered/flat.liven", "covered/camera.liven", "mesh/egg.liven", "relief/egg.liven", "carried/egg.liven", "drawn-size/small-10x.liven"] {
            let counts = try hostCounts(movie)
            XCTAssertGreaterThan(counts[1] ?? 0, 0, "\(movie) holds art on a mesh")
            XCTAssertEqual(counts.keys.sorted(), [1], "\(movie): every piece of art names one surface")
        }
    }

    func testArtOnAShellNamesTheShellAndItsHost() throws {
        let counts = try hostCounts("shell/egg.liven")
        XCTAssertGreaterThan(counts[2] ?? 0, 0, "the stripe lies on the cap")
        XCTAssertGreaterThan(counts[1] ?? 0, 0, "the eyes lie on the egg")
        XCTAssertEqual(counts.keys.sorted(), [1, 2])
    }

    func testArtOnABentMeshNamesItsMesh() throws {
        for movie in try FileManager.default.contentsOfDirectory(atPath: fixtures.appendingPathComponent("bend").path).filter({ $0.hasSuffix(".liven") }).sorted() {
            let counts = try hostCounts("bend/\(movie)")
            XCTAssertEqual(counts.keys.filter { $0 != 1 }, [], "bend/\(movie): every piece of art names one surface")
        }
    }
}
