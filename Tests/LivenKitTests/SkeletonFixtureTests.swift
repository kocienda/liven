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

    /// Under the camera, a `z` written on the pelvis's block sets it in front of the thighs that grow from it: at
    /// 4.9 s, as the figure comes toward the viewer, no pixel of either thigh is drawn over the pelvis. The thighs are
    /// told apart by drawing the scene twice with them in two colors; a pixel that differs is a thigh's.
    func testAPelvisWithAZAboveItsThighsShowsNoThighOverIt() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-pelvis-z-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        try FileManager.default.copyItem(at: folder, to: scratch)
        let member = scratch.appendingPathComponent("props/skeleton-figure.toml")
        let written = try String(contentsOf: member, encoding: .utf8)
        let t = 4.9
        func picture(thighs color: String) throws -> (Scene, [UInt8]) {
            var text = written.replacingOccurrences(of: "id = \"pelvis-block\"\n", with: "id = \"pelvis-block\"\nz = 1\n")
            for side in ["left", "right"] {
                let ends = "from = \"thigh-\(side)\"\nto = \"shin-\(side)\"\n"
                XCTAssertTrue(text.contains(ends))
                text = text.replacingOccurrences(of: ends, with: ends + "color = \"\(color)\"\n")
            }
            try Data(text.utf8).write(to: member)
            let s = try XCTUnwrap(try loadDrawing(scene: scratch.appendingPathComponent("scene.liven")) as? Scene)
            let image = try s.image(at: t, scale: 1, ground: true)
            var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
            let context = try XCTUnwrap(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return (s, bytes)
        }
        let (s, magenta) = try picture(thighs: "#ff00ff")
        let (_, green) = try picture(thighs: "#00ff00")
        guard case .shape(let n)? = s.named["man/pelvis-block"] else { return XCTFail("no shape `man/pelvis-block`") }
        let p = try XCTUnwrap(s.framePose(s.actors[n], t)).0
        let drawn = try XCTUnwrap(s.formDrawn(n, p, at: t, lens: s.formLens(at: t)), "the pelvis is not drawn")
        var onPicture = drawn.transform
        let pelvis = try XCTUnwrap(drawn.path?.copy(using: &onPicture), "the pelvis is drawn by no outline")
        let width = Int(s.env.width)
        let box = pelvis.boundingBoxOfPath.integral
        var inside = 0, over = 0, thigh = 0
        for y in max(0, Int(box.minY))..<min(Int(s.env.height), Int(box.maxY)) {
            for x in max(0, Int(box.minX))..<min(width, Int(box.maxX)) {
                let c = CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5)
                // Well inside the pelvis's outline, clear of its antialiased edge.
                guard [(-1.5, 0.0), (1.5, 0), (0, -1.5), (0, 1.5), (0, 0)].allSatisfy({ pelvis.contains(CGPoint(x: c.x + $0.0, y: c.y + $0.1)) }) else { continue }
                inside += 1
                let i = (y * width + x) * 4
                if (0..<3).contains(where: { magenta[i + $0] != green[i + $0] }) { over += 1 }
            }
        }
        for i in Swift.stride(from: 0, to: magenta.count, by: 4) where (0..<3).contains(where: { magenta[i + $0] != green[i + $0] }) { thigh += 1 }
        XCTAssertGreaterThan(inside, 200, "the pelvis is too small to read")
        XCTAssertGreaterThan(thigh, 200, "the thighs are not drawn")
        XCTAssertEqual(over, 0, "thigh pixels drawn over the pelvis")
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
        // The load sweeps every frame's formulas; then every frame's skeleton is read once. On one worker this takes
        // about 0.7 s of processor time; the bound is several times that, so only a cost of a worse order fails it.
        // The load is held to one worker because processor time is summed over threads: split across the cores the
        // same sweep is charged about 4 s for the same work, which measures the split and not the order of the work.
        let (worked, seconds) = try cpuSeconds { () -> Int in
            let s = try Cores.splitting(workers: 1) { try self.load("scene.liven") }
            guard case .group(let use)? = s.named["man"] else { return 0 }
            var count = 0
            for f in 0..<s.frames where s.skeleton(of: use, at: Double(f) / s.env.fps) != nil { count += 1 }
            return count
        }
        XCTAssertEqual(worked, 391)
        XCTAssertLessThan(seconds, 4)
    }
}
