import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit
import simd

/// The drawn-size fixture (`Fixtures/drawn-size/`): a member written 48 px tall and the same member written ten
/// times larger. What is cut for a mesh is cut for the size it is drawn at, in steps of two, so the small member
/// drawn large looks as the large one does, a member at its written size is cut as it is written, and a camera that
/// brings a resting member across a step paints the picture a cold one does.
final class DrawnSizeTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/drawn-size")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// Everything of the scene drawn as a surface, a mesh or art over one, as it is drawn at `t`.
    func surfaces(_ s: Scene, at t: Double) throws -> [(name: String, drawn: Scene.FormDrawn)] {
        var out: [(String, Scene.FormDrawn)] = []
        for n in s.actors.indices where s.formPlaces[n] != nil {
            let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], t))
            let drawn = try XCTUnwrap(s.formDrawn(n, pose, at: t, lens: s.formLens(at: t)), "shape \(n) is not drawn")
            if drawn.surface != nil { out.append((s.named.first { $0.value == .shape(n) }?.key ?? "\(n)", drawn)) }
        }
        return out
    }

    func testTheStepIsAPowerOfTwoOfTheScale() {
        let scales = [0.5, 1, 1.0000000002, 1.01, 2, 10, 51, 1000]
        XCTAssertEqual(scales.map { Scene.drawnStep(scale: $0) }, [1, 1, 1, 2, 2, 16, 64, 256])
    }

    func testAtItsWrittenSizeArtIsCutAsBefore() throws {
        let written = try surfaces(try load("small-1x.liven"), at: 0)
        XCTAssertEqual(written.count, 4, "the skull, the eye, the mouth and the rim")
        for (name, drawn) in written { XCTAssertEqual(drawn.surface?.step, 1, name) }
        for name in ["large-1x.liven"] {
            for (thing, drawn) in try surfaces(try load(name), at: 0) { XCTAssertEqual(drawn.surface?.step, 1, "\(name): \(thing)") }
        }
        // And drawn ten times larger, everything of it is at the step that holds ten.
        for (name, drawn) in try surfaces(try load("small-10x.liven"), at: 0) { XCTAssertEqual(drawn.surface?.step, 16, name) }
    }

    /// The vertices of art cut finer are more: the eye's fill at ten times its written size against at its own.
    func testArtDrawnLargeIsCutFiner() throws {
        func eye(_ name: String) throws -> Int {
            let drawn = try XCTUnwrap(try surfaces(try load(name), at: 0).first { $0.name == "head/eye" }).drawn
            return try XCTUnwrap(drawn.surface).mesh.positions.count
        }
        XCTAssertGreaterThan(try eye("small-10x.liven"), try eye("small-1x.liven"))
    }

    func testArtDrawnLargeLooksAsArtWrittenLarge() throws {
        let small = try load("small-10x.liven"), large = try load("large-1x.liven")
        let a = try small.image(at: 0, scale: 1, ground: true), b = try large.image(at: 0, scale: 1, ground: true)
        let drawn = try surfaces(large, at: 0)
        for thing in ["head/eye", "head/mouth"] {
            let art = try XCTUnwrap(drawn.first { $0.name == thing }, thing).drawn
            // Its box on the picture, grown 8 px: the art's interior and its edge.
            let box = CGRect(x: art.transform.tx - art.w / 2, y: art.transform.ty - art.h / 2, width: art.w, height: art.h).insetBy(dx: -8, dy: -8).integral
            XCTAssertGreaterThan(box.width, 40, thing)
            let result = LookComparison.compare(try LookBitmap(try XCTUnwrap(b.cropping(to: box))), try LookBitmap(try XCTUnwrap(a.cropping(to: box))))
            XCTAssertTrue(result.passes, "\(thing) drawn ten times its written size is not the art written at that size: \(result)")
        }
    }

    func testALoftDrawnLargeLooksAsOneWrittenLarge() throws {
        let small = try load("small-10x.liven"), large = try load("large-1x.liven")
        // The whole member, its outline with it. The rim is a slab and no loft: a band about it is left out.
        let drawn = try surfaces(large, at: 0)
        let skull = try XCTUnwrap(drawn.first { $0.name == "head/skull" }).drawn, rim = try XCTUnwrap(drawn.first { $0.name == "head/rim" }).drawn
        let box = CGRect(x: skull.transform.tx - skull.w / 2, y: skull.transform.ty - skull.h / 2, width: skull.w, height: skull.h).insetBy(dx: -8, dy: -8).integral
        XCTAssertGreaterThan(box.height, 480)
        let middle = CGPoint(x: rim.transform.tx - box.minX, y: rim.transform.ty - box.minY), outer = max(rim.w, rim.h) / 2 + 6, inner = outer - 30
        func member(_ s: Scene) throws -> LookBitmap {
            let whole = try LookBitmap(try XCTUnwrap(try s.image(at: 0, scale: 1, ground: true).cropping(to: box)))
            var bytes = whole.bytes
            for y in 0 ..< whole.height {
                for x in 0 ..< whole.width {
                    let d = hypot(Double(x) + 0.5 - middle.x, Double(y) + 0.5 - middle.y)
                    if d > inner, d < outer { for k in 0 ..< 4 { bytes[(y * whole.width + x) * 4 + k] = 0 } }
                }
            }
            return LookBitmap(width: whole.width, height: whole.height, bytes: bytes)
        }
        let result = LookComparison.compare(try member(large), try member(small))
        XCTAssertTrue(result.passes, "the head drawn ten times its written size is not the head written at that size: \(result)")
        // By numbers, which a look's tolerance does not hold: a chord round the head's widest ring, 18 px from its
        // axis as written and drawn at ten times that, stands within a quarter px of the picture of its arc.
        guard case .shape(let n)? = small.named["head/skull"] else { return XCTFail("no skull") }
        let step = small.drawnStep(of: n, at: 0, lens: small.formLens(at: 0))
        let around = try XCTUnwrap(small.sized(n, step: step)).loft.spec.around
        XCTAssertLessThanOrEqual(18 * 10 * (1 - cos(Double.pi / Double(around))), 0.25, "\(around) round the head at step \(step)")
        XCTAssertGreaterThan(18 * 10 * (1 - cos(Double.pi / 32)), 0.25, "the written 32 would not hold it")
        // And it is sampled finer than it is written: more round a ring than the 32 it is written with.
        let sized = try surfaces(small, at: 0).first { $0.name == "head/skull" }
        XCTAssertGreaterThan(try XCTUnwrap(sized?.drawn.surface).mesh.positions.count, try XCTUnwrap(try surfaces(try load("small-1x.liven"), at: 0).first { $0.name == "head/skull" }?.drawn.surface).mesh.positions.count)
    }

    /// A slab is cut once, at a tolerance of its own path's, and that cut holds a ring written with curves round at
    /// ten times its written size: nothing of a slab is cut again for the size it is drawn at.
    func testASlabDrawnLargeLooksAsOneWrittenLarge() throws {
        let small = try load("small-10x.liven"), large = try load("large-1x.liven")
        let a = try small.image(at: 0, scale: 1, ground: true), b = try large.image(at: 0, scale: 1, ground: true)
        let rim = try XCTUnwrap(try surfaces(large, at: 0).first { $0.name == "head/rim" }).drawn
        let box = CGRect(x: rim.transform.tx - rim.w / 2, y: rim.transform.ty - rim.h / 2, width: rim.w, height: rim.h).insetBy(dx: -8, dy: -8).integral
        XCTAssertGreaterThan(box.width, 140)
        let result = LookComparison.compare(try LookBitmap(try XCTUnwrap(b.cropping(to: box))), try LookBitmap(try XCTUnwrap(a.cropping(to: box))))
        XCTAssertTrue(result.passes, "the rim drawn ten times its written size is not the rim written at that size: \(result)")
        // By numbers: round the rim's outer wall, 7 px from its middle as written, no chord's middle stands a
        // quarter px of the picture inside the circle, and no two neighboring walls part by a crease.
        let mesh = try XCTUnwrap(try XCTUnwrap(try surfaces(small, at: 0).first { $0.name == "head/rim" }).drawn.surface).mesh
        var wall: [SIMD2<Double>] = []
        for (p, n) in zip(mesh.positions, mesh.normals) where n.z == 0 && p.z > 0 && hypot(p.x, p.y) > 6.3 {
            let q = SIMD2(Double(p.x), Double(p.y))
            if !wall.contains(where: { simd_distance($0, q) < 1e-6 }) { wall.append(q) }
        }
        wall.sort { atan2($0.y, $0.x) < atan2($1.y, $1.x) }
        XCTAssertGreaterThan(wall.count, 30)
        for i in wall.indices {
            let p = wall[i], q = wall[(i + 1) % wall.count], r = wall[(i + 2) % wall.count]
            XCTAssertLessThanOrEqual((7 - simd_length((p + q) / 2)) * 10, 0.25, "the chord after \(i) of \(wall.count)")
            let turn = acos(min(1, simd_dot(simd_normalize(q - p), simd_normalize(r - q)))) * 180 / .pi
            XCTAssertLessThan(turn, ExtrusionSpec.creaseAngle, "the turn after \(i) of \(wall.count)")
        }
    }

    func testATurnAtOneStepMakesNothingOnceWarm() throws {
        let s = try load("small-10x.liven")
        _ = try s.image(at: 0, scale: 1, ground: true)
        let made = SurfaceCache.shared.made
        let timing = PaintTiming()
        _ = try PaintTiming.during(timing) { try s.image(at: 0.5, scale: 1, ground: true) }
        let picture = try XCTUnwrap(timing.pictures.first)
        XCTAssertGreaterThan(picture.surfaces, 0)
        XCTAssertEqual(picture.surfacesMade, 0, "a second picture at the same step made a surface")
        XCTAssertEqual(SurfaceCache.shared.made, made)
    }

    func testAPushAcrossAStepPaintsWarmAsCold() throws {
        let warm = try load("push.liven"), cold = try load("push.liven")
        let art = try ["head/skull", "head/eye", "head/mouth"].map { name -> Int in
            guard case .shape(let n)? = warm.named[name] else { throw LivenError("no `\(name)`") }
            return n
        }
        func item(_ plan: FramePlan, _ n: Int) -> FramePlan.Item? {
            plan.items.first { if case .shape(n) = $0.source { true } else { false } }
        }
        func vertices(_ item: FramePlan.Item) -> Int {
            item.ops.reduce(0) { sum, op in if case .surface(let mesh, _) = op { sum + mesh.positions.count } else { sum } }
        }
        // A member in depth stirs with its camera, so through the push it is planned afresh in each frame, at that
        // frame's step, and once the camera has stopped it is kept at the step it stopped on.
        var steps: Set<Int> = [], kept = 0, last: CGImage?
        let frames = warm.frames - 1
        for f in 0...frames {
            let t = Double(f) / warm.env.fps
            let now = try warm.plan(at: t, scale: 1, ground: true, store: warm.paintStore)
            let alone = try cold.plan(at: t, scale: 1, ground: true)
            for n in art {
                let mine = try XCTUnwrap(item(now, n), "frame \(f): shape \(n) is not planned"), its = try XCTUnwrap(item(alone, n))
                let step = warm.drawnStep(of: n, at: t, lens: warm.formLens(at: t))
                steps.insert(step)
                if mine.stored {
                    kept += 1
                    XCTAssertEqual(mine.keep?.step, step, "frame \(f): shape \(n) is kept at another step")
                } else {
                    XCTAssertEqual(vertices(mine), vertices(its), "frame \(f): shape \(n) is not cut as a cold picture cuts it")
                    XCTAssertGreaterThan(vertices(mine), 0)
                }
            }
            last = try warm.image(at: t, scale: 1, ground: true)
        }
        XCTAssertGreaterThan(steps.count, 1, "the push crosses a step")
        XCTAssertGreaterThan(kept, 0, "the art is kept once the camera has stopped")
        let alone = try cold.image(at: Double(frames) / cold.env.fps, scale: 1, ground: true)
        let result = LookComparison.compare(try LookBitmap(alone), try LookBitmap(try XCTUnwrap(last)))
        XCTAssertTrue(result.passes, "the last frame of the push painted warm is not the frame painted cold: \(result)")
    }
}
