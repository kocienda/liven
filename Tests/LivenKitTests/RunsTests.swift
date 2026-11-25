import XCTest
@testable import LivenKit

/// A thing's value over the whole scene: what the load's sweep of the `frame` formulas found, what the bake keeps of
/// a simulated thing, and what the acts give any other thing, each the very value a frame is drawn from.
final class RunsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-runs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func example(_ name: String, bake: BakeExtent = .whole) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)"), bake: bake) as? Scene)
    }

    func scene(_ text: String, bake: BakeExtent = .whole) throws -> Scene {
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        return try XCTUnwrap(try loadDrawing(scene: at, bake: bake) as? Scene)
    }

    /// Every formula of every window of the nudge, at every frame, is the pose a frame is drawn from.
    func testFormulasRunAsTheyArePosed() throws {
        let s = try example("nudge.liven")
        for w in 1...6 {
            let thing = RunThing.named("window-\(w)")
            let keys = try XCTUnwrap(s.runKeys(of: thing))
            XCTAssertEqual(keys.formulas, w == 6 ? [] : ["at", "tilt"], "window-\(w)")
            XCTAssertFalse(keys.simulated)
            for key in ["at", "size", "tilt", "opacity"] {
                let run = try XCTUnwrap(s.run(of: thing, key: key))
                XCTAssertEqual(run.values.count, s.frames)
                XCTAssertEqual(run.fps, 30)
                for (k, value) in run.values.enumerated() {
                    let p = s.pose(s.actors[w - 1], Double(k) / 30)?.0
                    XCTAssertEqual(value, p.flatMap { SweptPose($0).value(key) }, "window-\(w).\(key) at frame \(k)")
                }
            }
        }
        // Found by where the scene file writes it as well as by its name.
        XCTAssertEqual(s.run(of: .address("shape[2]", copy: nil), key: "at"), s.run(of: .named("window-3"), key: "at"))
        XCTAssertNil(s.run(of: .named("window-9"), key: "at"))
        XCTAssertNil(s.runKeys(of: .named("window-9")))
        XCTAssertNil(s.run(of: .named("window-1"), key: "velocity"), "a thing not simulated has no velocity")
    }

    /// A ball of the bounce is where the bake has it and as fast, at every frame; its formula's opacity is the
    /// sweep's; and its touches are the bake's record, the floor's among them.
    func testSimulatedRunIsTheBake() throws {
        let s = try example("bounce.liven")
        let ball = RunThing.named("ball-3")
        let keys = try XCTUnwrap(s.runKeys(of: ball))
        XCTAssertEqual(keys.formulas, ["opacity"])
        XCTAssertTrue(keys.simulated)
        XCTAssertEqual(keys.keys, ["opacity", "place", "velocity"])
        let floor = try XCTUnwrap(keys.hits.first { $0.with == "floor" })
        XCTAssertGreaterThan(floor.at, 0)
        XCTAssertLessThan(floor.at, s.until)
        XCTAssertEqual(keys.hits.map(\.at), keys.hits.map(\.at).sorted())

        let i = try XCTUnwrap(s.target(ball).flatMap { s.actor($0).simulation })
        let place = try XCTUnwrap(s.run(of: ball, key: "place"))
        let velocity = try XCTUnwrap(s.run(of: ball, key: "velocity"))
        let store = try XCTUnwrap(s.store)
        for k in 0..<s.frames {
            let t = Double(k) / 30
            let p = try XCTUnwrap(store.place(i, at: t)), v = try XCTUnwrap(store.velocity(i, at: t))
            XCTAssertEqual(place.values[k], .point(p.x, p.y), "place at frame \(k)")
            XCTAssertEqual(velocity.values[k], .point(v.x, v.y), "velocity at frame \(k)")
        }
        // Its opacity dims once it has touched the floor, as its formula says.
        let opacity = try XCTUnwrap(s.run(of: ball, key: "opacity"))
        XCTAssertEqual(opacity.value(at: floor.at - 0.1), .number(1))
        XCTAssertEqual(opacity.value(at: floor.at + 0.1), .number(0.6))
    }

    /// A thing with neither a formula nor a simulation answers from its acts, and has nothing of its own to show.
    func testActsAloneAnswer() throws {
        let s = try example("bounce.liven")
        let paddle = RunThing.named("paddle")
        let keys = try XCTUnwrap(s.runKeys(of: paddle))
        XCTAssertTrue(keys.isEmpty)
        XCTAssertEqual(keys.keys, [])
        let at = try XCTUnwrap(s.run(of: paddle, key: "at"))
        XCTAssertEqual(at.values.first, .point(240, 620))
        XCTAssertEqual(at.values.last, .point(240, 620))
        XCTAssertEqual(at.value(at: 2.2), .point(840, 620))
        XCTAssertNil(s.run(of: paddle, key: "place"))
    }

    /// A `state` value runs as each step left it, and a scene baked only part way answers for the frames it has.
    func testStatesAndAPartBake() throws {
        let text = """
        size = [400, 400]
        fps = 30
        end = 2

        [[shape]]
        kind = "disc"
        id = "dot"
        color = "blue"
        at = [200, 100]
        size = 20
        physics = { from = 0.5, gravity = [0, 0], state = { ticks = 0 }, step = { ticks = "= ticks + 1" } }
        """
        let s = try scene(text)
        XCTAssertEqual(s.runKeys(of: .named("dot"))?.states, ["ticks"])
        XCTAssertEqual(s.runKeys(of: .named("dot"))?.keys, ["place", "velocity", "ticks"])
        let n = try XCTUnwrap(s.run(of: .named("dot"), key: "ticks"))
        XCTAssertNil(n.values[0], "before its handover it has no state")
        // Handed over at step 60 with no ticks; each step after adds one, so at 1 s, step 120, it has 60.
        XCTAssertEqual(n.value(at: 0.5), .number(0))
        XCTAssertEqual(n.value(at: 1), .number(60))
        XCTAssertNil(s.run(of: .named("dot"), key: "m"))

        let part = try scene(text, bake: .later)
        XCTAssertEqual(part.run(of: .named("dot"), key: "place")?.values.compactMap { $0 }, [])
        try part.bake(through: 1)
        let place = try XCTUnwrap(part.run(of: .named("dot"), key: "place"))
        XCTAssertEqual(place.values[30], .point(200, 100))
        XCTAssertNotNil(place.values[30])
        XCTAssertNil(place.values[31], "past the bake's reach")
        XCTAssertEqual(part.run(of: .named("dot"), key: "ticks")?.value(at: 1), .number(60))
        XCTAssertNil(part.run(of: .named("dot"), key: "at")?.values[45], "its acts are not where it is past the bake")
    }
}
