import CoreGraphics
import XCTest
@testable import LivenKit

/// The poses kept from the moment a thing has stopped (`RestPoses`): every frame and every layout drawn from them is
/// the one worked out with none kept, and the work split across the cores gives what one worker gives.
final class RestPoseTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ body: String, style: String = "neomod", end: Double = 4) throws -> Scene {
        let text = "size = [400, 300]\nfps = 10\nend = \(end)\n[style]\nname = \"\(style)\"\n" + body
        return try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func example(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples").appendingPathComponent(name)) as? Scene)
    }

    func rect(_ keys: String = "", at: String = "[10, 10]") -> String {
        "\n[[shape]]\nkind = \"rect\"\ncolor = \"#ff0000\"\nshadow = false\nat = \(at)\nsize = [20, 20]\n\(keys)\n"
    }

    /// The pictures of a kept pose and a worked one: a pixel matched within 12 levels, and no 16 px tile with two
    /// pixels off or a tone shifted by more than one level.
    static let hair = LookTolerance(radius: 1, color: 12, tile: 16, count: 2, toneTile: 64, tone: 1)

    func testEveryFrameAndLayoutIsTheOneWorkedOutWithNothingKept() throws {
        var compared = 0
        let lock = NSLock()
        try eachAtOnce(ChangeSpanTests.sweep) { name in
            let n = try assertKeptIsWorked(try example(name), try example(name), name)
            lock.lock()
            compared += n
            lock.unlock()
        }
        XCTAssertGreaterThan(compared, 0)
    }

    /// Every twelfth of `kept`'s frames and layouts is the one `bare`, the same movie with its rest poses dropped, works
    /// out; the count of frames compared.
    func assertKeptIsWorked(_ kept: Scene, _ bare: Scene, _ name: String, file: StaticString = #filePath, line: UInt = #line) throws -> Int {
        bare.dropRestPoses()
        XCTAssertNotNil(kept.restPoses, name, file: file, line: line)
        var compared = 0
        let fps = kept.env.fps
        let step = max(1, kept.frames / 12)
        for f in stride(from: 0, to: kept.frames, by: step) {
            let t = Double(f) / fps
            // A kept pose may differ from the one worked out by a rounding's hair, which the GPU's coverage of
            // an edge pixel can show by a few levels; the outlines below are held exactly.
            let ia = try kept.image(at: t, panels: []), ib = try bare.image(at: t, panels: [])
            XCTAssertTrue(LookComparison.compare(try LookBitmap(ia), try LookBitmap(ib), tolerance: Self.hair).passes, "\(name): frame \(f)", file: file, line: line)
            let la = kept.layout(at: t), lb = bare.layout(at: t)
            XCTAssertEqual(la.items.count, lb.items.count, "\(name): frame \(f)", file: file, line: line)
            for (x, y) in zip(la.items, lb.items) {
                XCTAssertEqual(x.address, y.address, "\(name): frame \(f)", file: file, line: line)
                XCTAssertEqual(x.outline, y.outline, "\(name): frame \(f)", file: file, line: line)
                XCTAssertEqual(x.drawn, y.drawn, "\(name): frame \(f)", file: file, line: line)
            }
            compared += 1
        }
        return compared
    }

    /// A thing whose formula reads only a resting thing rests, and one that reads a moving thing does not; both are
    /// drawn in every frame as they are worked out with nothing kept.
    func testAReaderOfARestingThingRests() throws {
        let body = rect("id = \"still\"") + rect("id = \"mover\"\nmove = { at = 1, dur = 1, tilt = 90 }", at: "[60, 10]")
            + rect("id = \"calm\"\nframe = { tilt = \"= tilt('still') + 10\" }", at: "[110, 10]")
            + rect("id = \"follower\"\nframe = { tilt = \"= tilt('mover')\" }", at: "[160, 10]")
        let s = try scene(body)
        let calm = try XCTUnwrap(s.actors.firstIndex { $0.frame["tilt"]?.first?.text.contains("still") == true })
        let follower = try XCTUnwrap(s.actors.firstIndex { $0.frame["tilt"]?.first?.text.contains("mover") == true })
        XCTAssertFalse(s.actors[calm].rests, "rests only through what it reads")
        XCTAssertTrue(s.rests(.shape(calm)))
        XCTAssertFalse(s.rests(.shape(follower)))
        XCTAssertGreaterThan(try assertKeptIsWorked(try scene(body), try scene(body), "readers"), 0)
    }

    func assertKept(_ a: [RestPoses.Kept??], _ b: [RestPoses.Kept??], _ s: Scene, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.count, b.count, what, file: file, line: line)
        for (i, (x, y)) in zip(a, b).enumerated() {
            switch (x, y) {
            case (nil, nil), (.some(nil), .some(nil)): continue
            case (.some(.some(let p)), .some(.some(let q))):
                XCTAssertEqual(s.outline(of: p.pose), s.outline(of: q.pose), "\(what) \(i)", file: file, line: line)
                XCTAssertEqual(p.pose.alpha, q.pose.alpha, "\(what) \(i)", file: file, line: line)
                XCTAssertEqual(p.landing, q.landing, "\(what) \(i)", file: file, line: line)
            default: XCTFail("\(what) \(i): \(String(describing: x)) against \(String(describing: y))", file: file, line: line)
            }
        }
    }

    func assertOneWorkerIsMany(_ s: Scene, _ name: String) {
        s.dropRestPoses()
        let one = RestPoses.make(for: s, workers: 1)
        s.dropRestPoses()
        let many = RestPoses.make(for: s, workers: max(2, Cores.performance))
        XCTAssertEqual(one.shapeOwn, many.shapeOwn, name)
        XCTAssertEqual(one.shapeFrame, many.shapeFrame, name)
        XCTAssertEqual(one.groupOwn, many.groupOwn, name)
        XCTAssertEqual(one.groupFrame, many.groupFrame, name)
        assertKept(one.shapeLocal, many.shapeLocal, s, "\(name) shape local")
        assertKept(one.shapeInFrame, many.shapeInFrame, s, "\(name) shape in frame")
        assertKept(one.groupLocal, many.groupLocal, s, "\(name) group local")
        assertKept(one.groupInFrame, many.groupInFrame, s, "\(name) group in frame")
        XCTAssertEqual(one.outlines.count, many.outlines.count, name)
        for (i, (x, y)) in zip(one.outlines, many.outlines).enumerated() {
            XCTAssertEqual(x??.path, y??.path, "\(name) outline \(i)")
            XCTAssertEqual(x??.rule, y??.rule, "\(name) outline \(i)")
            XCTAssertEqual(x == nil, y == nil, "\(name) outline \(i)")
        }
        XCTAssertEqual(one.lineScales.count, many.lineScales.count, name)
        for (i, (x, y)) in zip(one.lineScales, many.lineScales).enumerated() {
            XCTAssertEqual(x?.frame, y?.frame, "\(name) lines \(i)")
            XCTAssertEqual(x?.handed, y?.handed, "\(name) lines \(i)")
            XCTAssertEqual(x?.geometry, y?.geometry, "\(name) lines \(i)")
            XCTAssertEqual(x?.edge, y?.edge, "\(name) lines \(i)")
            XCTAssertEqual(x?.offset, y?.offset, "\(name) lines \(i)")
            XCTAssertEqual(x?.tone, y?.tone, "\(name) lines \(i)")
        }
    }

    func testTheCoresGiveWhatOneWorkerGives() throws {
        assertOneWorkerIsMany(try example("rig.liven"), "rig.liven")
        assertOneWorkerIsMany(try example("expressions.liven"), "expressions.liven")
        // 3,000 shapes in 300 groups that appear in turn: past the threshold, so the work is split.
        var body = ""
        for g in 0..<300 {
            body += "\n[group.g\(g)]\nat = [\(g % 20 * 20), \(g / 20 * 20)]\nappear = { at = \(Double(g) * 0.01), dur = 0.2 }\n"
        }
        for n in 0..<3000 { body += rect("in = \"g\(n / 10)\"", at: "[\(n % 10), 0]") }
        let big = try scene(body)
        XCTAssertGreaterThanOrEqual(big.groups.count + big.actors.count, RestPoses.parallelThreshold)
        assertOneWorkerIsMany(big, "3,000 shapes")
    }

    func testAThingSettlesWhenItAndTheGroupsAboveItHaveStopped() throws {
        let s = try scene("\n[group.page]\nat = [100, 100]\nappear = { at = 1, dur = 0.5 }\n" + rect("in = \"page\"") + rect("in = \"page\"\nmove = { at = 2, dur = 1, to = [50, 10] }"))
        let rest = try XCTUnwrap(s.restPoses)
        XCTAssertEqual(rest.groupOwn[0], 1 + 0.5 * 1.2, accuracy: 1e-9)
        XCTAssertEqual(rest.shapeOwn[0], -.infinity)
        XCTAssertEqual(rest.shapeFrame[0], 1 + 0.5 * 1.2, accuracy: 1e-9)
        XCTAssertEqual(rest.shapeOwn[1], 3, accuracy: 1e-9)
        XCTAssertEqual(rest.shapeFrame[1], 3, accuracy: 1e-9)
        // What is kept answers once the thing has settled, and nothing is kept for an earlier time.
        XCTAssertNotNil(rest.inFrame(s.actors[0], 2) as Any?)
        XCTAssertNil(rest.inFrame(s.actors[0], 1.2) as Any?)
        XCTAssertNotNil(rest.local(s.actors[0], 0.5) as Any?)
    }

    func testAKeptPoseKeepsItsLandingNotItsTimeAtRest() throws {
        let s = try scene(rect())
        XCTAssertNotNil(s.restPoses?.inFrame(s.actors[0], 1) as Any?)
        for t in [0.5, 1.5, 3.0] {
            XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[0], t)?.1), t, accuracy: 1e-12)
        }

        let clocked = try scene("\n[group.c]\nat = [0, 0]\nclock = { start = 1, speed = 2 }\n" + rect("in = \"c\""))
        let a = clocked.actors[0]
        XCTAssertNotNil(clocked.restPoses?.inFrame(a, 2) as Any?)
        var kept: [Double] = []
        for t in [1.5, 2.0, 3.5] {
            let since = try XCTUnwrap(clocked.framePose(a, t)?.1)
            XCTAssertEqual(since, clocked.ownTime(a, t), accuracy: 1e-12)
            kept.append(since)
        }
        clocked.dropRestPoses()
        for (t, since) in zip([1.5, 2.0, 3.5], kept) {
            XCTAssertEqual(try XCTUnwrap(clocked.framePose(a, t)?.1), since, accuracy: 1e-12)
        }
    }

    func testThePerformanceCoresAreCounted() {
        XCTAssertGreaterThanOrEqual(Cores.performance, 1)
        XCTAssertLessThanOrEqual(Cores.performance, ProcessInfo.processInfo.activeProcessorCount)
    }
}
