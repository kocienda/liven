import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The lofted egg (`Fixtures/mesh/`): it loads and checks, its eyes show only from the front, a turning egg cuts
/// nothing once warm and costs little to plan, and one worker loads what many do.
final class MeshFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/mesh")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    func testTheEggLoadsAndChecks() throws {
        for name in ["egg.liven", "turning.liven"] {
            let s = try load(name)
            XCTAssertTrue(s.actors.contains { $0.shape is MeshShape }, "\(name) holds a mesh")
            XCTAssertEqual(s.planeNotes, [], "\(name)")
            XCTAssertEqual(s.rigNotes, [], "\(name)")
        }
    }

    /// Where an eye's middle lies on the picture for the use `id`, and whether the eye faces the camera there.
    func eyeMiddles(_ s: Scene, use id: String) throws -> [CGPoint] {
        guard case .group(let use)? = s.named[id] else { throw LivenError("no use `\(id)`") }
        var out: [CGPoint] = []
        for side in ["eye-left", "eye-right"] {
            let n = try XCTUnwrap(s.actors.indices.first { s.named["\(id)/\(side)"] == .shape($0) }, "\(id)/\(side)")
            let place = try XCTUnwrap(s.formPlaces[n])
            XCTAssertEqual(place.use, use)
            let egg = try XCTUnwrap(place.over)
            let loft = try XCTUnwrap(try XCTUnwrap(s.actors[egg].shape as? MeshShape).loft)
            let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
            let address = try XCTUnwrap(place.address)
            out.append(try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: address)))).point)
        }
        return out
    }

    func testAtEachHeadingTheEyesShowOnlyFromTheFront() throws {
        let s = try load("egg.liven")
        let image = try s.image(at: 0, scale: 1, ground: true)
        let bitmap = try LookBitmap(image)
        func dark(_ p: CGPoint) -> Bool {
            let i = (Int(p.y) * bitmap.width + Int(p.x)) * 4
            return Int(bitmap.bytes[i]) + Int(bitmap.bytes[i + 1]) + Int(bitmap.bytes[i + 2]) < 3 * 64
        }
        for heading in [0, 45, 315] {
            for p in try eyeMiddles(s, use: "at-\(heading)") { XCTAssertTrue(dark(p), "heading \(heading): the eye at \(p) is not black") }
        }
        for heading in [135, 180, 225] {
            for p in try eyeMiddles(s, use: "at-\(heading)") { XCTAssertFalse(dark(p), "heading \(heading): an eye shows at \(p)") }
        }
    }

    func testATurningEggCutsNothing() throws {
        let s = try load("turning.liven")
        let painter = try MetalPainter.shared
        var grew: Int?
        for f in 0..<24 {
            let plan = try s.plan(at: Double(f) / s.env.fps, scale: 1, ground: true, store: s.paintStore)
            let before = TessellationCache.shared.tessellations
            var timing = PaintTiming.Picture()
            _ = try painter.paint(plan, store: s.paintStore, timing: &timing)
            guard f > 0 else { continue }
            XCTAssertGreaterThan(timing.surfaces, 0, "frame \(f) paints the egg's surfaces")
            XCTAssertEqual(timing.surfacesMade, 0, "frame \(f) made a surface")
            grew = (grew ?? 0) + TessellationCache.shared.tessellations - before
        }
        XCTAssertEqual(grew, 0, "the turn tessellated")
    }

    func testTheTurnCostsLittle() throws {
        // Loading the turning egg and planning its 121 frames takes about 0.43 s of processor time alone; the bound
        // is several times that, so only a cost of a worse order fails it.
        let (planned, seconds) = try cpuSeconds { () -> Int in
            let s = try load("turning.liven")
            var items = 0
            for f in 0..<s.frames { items += try s.plan(at: Double(f) / s.env.fps, scale: 1, ground: true).items.count }
            return items
        }
        XCTAssertGreaterThan(planned, 0)
        XCTAssertLessThan(seconds, 2.5)
    }

    func testRestingEggsAreKeptAndPaintedInFewDraws() throws {
        let s = try load("egg.liven")
        // Every surface of the sheet: each egg, the art laid on it and its locks, all at rest.
        let surfaces = s.actors.indices.filter { s.formPlaces[$0] != nil && (s.actors[$0].shape is MeshShape || s.formPlaces[$0]?.address != nil) }
        XCTAssertEqual(surfaces.count, 63)
        let cold = try s.image(at: 0.5, scale: 1, ground: true)
        let timing = PaintTiming()
        let warm = try PaintTiming.during(timing) { try s.image(at: 0.5, scale: 1, ground: true) }
        let picture = try XCTUnwrap(timing.pictures.first)
        // A warm picture paints every surface from what the store keeps, worked out by no plan, and the surfaces of
        // one use under one paint are one draw.
        XCTAssertEqual(picture.kept, surfaces.count)
        XCTAssertEqual(picture.direct, picture.kept + 1, "every item painted is kept but the ground")
        XCTAssertLessThan(picture.draws, surfaces.count / 2)
        // And it is the picture painted from nothing.
        XCTAssertTrue(LookComparison.compare(try LookBitmap(warm), try LookBitmap(cold)).passes)
        s.dropRestPoses()
        XCTAssertTrue(LookComparison.compare(try LookBitmap(warm), try LookBitmap(try s.image(at: 0.5, scale: 1, ground: true))).passes)
    }

    func testOneWorkerAndManyLoadTheEggAlike() throws {
        for name in ["egg.liven", "turning.liven"] {
            let url = folder.appendingPathComponent(name)
            let one = try Cores.splitting(workers: 1) { try loadDrawing(scene: url) }
            let many = try Cores.splitting(workers: 8, ignoringFloors: true) { try loadDrawing(scene: url) }
            try assertSame(try XCTUnwrap(one as? Scene), try XCTUnwrap(many as? Scene), name, every: 30)
        }
    }
}
