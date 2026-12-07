import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The depth mannequin's scene on the engine's skeleton (`Fixtures/skeleton/`): a planted heel holds its place on the
/// picture, a warm load after an edit to the figure draws what a cold one does, one worker loads what many do, and
/// reading the whole scene costs no more than its order allows.
final class SkeletonFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/skeleton")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// The figure's stride and how much of it a foot is down, as `props/skeleton-figure.toml` and the scene give them.
    let stride = 110.0, duty = 0.6

    func testAPlantedHeelHoldsItsPlaceOnThePicture() throws {
        let s = try load("scene.liven")
        guard case .group(let use)? = s.named["man"] else { return XCTFail("no use `man`") }
        // Each foot's phase is offset as its reach's target is: down while its phase in the stride is under `duty`.
        for (side, offset) in [("left", 0.8), ("right", 0.3)] {
            let name = "man/heel-\(side)"
            guard case .group(let heel)? = s.named[name] else { return XCTFail("no part `\(name)`") }
            var last: (step: Double, at: CGPoint)?
            var compared = 0, worst = 0.0
            for f in 0..<s.frames {
                let t = Double(f) / s.env.fps
                let travel = try XCTUnwrap(s.pose(s.groups[use], t)).0.travel
                let phase = travel / stride + offset
                guard phase - phase.rounded(.down) < duty else { last = nil; continue }
                let read = Bingo.Read(what: "joint_seen", name: name, copy: nil, offset: 0)
                guard case .point(let x, let y) = try s.jointValue(read, .group(heel), parent: nil, at: t) else {
                    return XCTFail("`joint_seen('\(name)')` is no point")
                }
                let step = phase.rounded(.down), here = CGPoint(x: x, y: y)
                if let last, last.step == step {
                    worst = max(worst, hypot(here.x - last.at.x, here.y - last.at.y))
                    compared += 1
                }
                last = (step, here)
            }
            XCTAssertLessThanOrEqual(worst, 0.3, "the \(side) heel moves while it is down")
            // Most of the scene's frames are walked with one foot or the other down.
            XCTAssertGreaterThan(compared, 100, "the \(side) heel")
        }
    }

    func testAWarmLoadAfterAnEditToTheFigureEqualsACold() throws {
        let url = folder.appendingPathComponent("scene.liven")
        let memory = LoadMemory()
        let text = try String(contentsOf: url, encoding: .utf8)
        _ = try loadDrawing(text: text, at: url, memory: memory)
        // The figure's first number param, its stride, made 1 larger.
        let edit = try LoadReading.edit(text)
        XCTAssertEqual(edit.what, "shape[2].with.stride + 1")
        let warm = try XCTUnwrap(try loadDrawing(text: edit.text, at: url, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: edit.text, at: url) as? Scene)
        XCTAssertGreaterThan(memory.carried, 0)
        try assertSame(warm, cold, "skeleton scene", every: 30)
    }

    func testOneWorkerLoadsWhatManyDo() throws {
        for name in ["scene.liven", "turnaround.liven"] {
            let url = folder.appendingPathComponent(name)
            let one = try Cores.splitting(workers: 1) { try loadDrawing(scene: url) }
            let many = try Cores.splitting(workers: 8, ignoringFloors: true) { try loadDrawing(scene: url) }
            try assertSame(try XCTUnwrap(one as? Scene), try XCTUnwrap(many as? Scene), name, every: 30)
        }
    }

    func testReadingEveryFrameCostsItsOrder() throws {
        // The load sweeps every frame's formulas; then every frame's skeleton is read once. Alone this takes about
        // 0.4 s of processor time; the bound is several times that, so only a cost of a worse order fails it.
        let (worked, seconds) = try cpuSeconds { () -> Int in
            let s = try load("scene.liven")
            guard case .group(let use)? = s.named["man"] else { return 0 }
            var count = 0
            for f in 0..<s.frames where s.skeleton(of: use, at: Double(f) / s.env.fps) != nil { count += 1 }
            return count
        }
        XCTAssertEqual(worked, 391)
        XCTAssertLessThan(seconds, 4)
    }
}
