import XCTest
@testable import LivenKit

/// `impact` and `squash`: the bake's record of how hard each body was struck, and the one curve of how a thing gives
/// after a strike, by its material's `give` and `ring`.
final class StrikeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-strike-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    let floor = "\n[[shape]]\nkind = \"rect\"\nid = \"floor\"\ncolor = \"white\"\nat = [500, 900]\nsize = [1000, 40]\nmaterial = \"metal\"\nphysics = { pushed = false, collide = true }\n"

    /// A ball of `material` (none where nil) dropped onto a metal floor, with `extra` after it.
    func drop(_ material: String?, extra: String = "") -> String {
        "size = [1000, 1000]\nfps = 30\nend = 4\n[style]\nname = \"neomod\"\n\n[physics]\ngravity = [0, 2000]\n" + floor
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 200]\nsize = 40\n"
            + (material.map { "material = \"\($0)\"\n" } ?? "") + "physics = { from = 0, collide = true }\n" + extra
    }

    /// The reader `formula` of the ball, as the last thing's `opacity` formula reads it at `t`.
    func value(_ s: Scene, _ formula: String, at t: Double) throws -> Bingo.Value {
        let kept = try XCTUnwrap(s.actor(try XCTUnwrap(s.named["marker"])).frame["opacity"]?.last)
        return try s.read(Bingo.Read(what: formula, name: "ball", copy: nil, offset: 0), for: kept, parent: nil, at: t)
    }

    func number(_ v: Bingo.Value, line: UInt = #line) throws -> Double {
        guard case .number(let n) = v else { XCTFail("not a number: \(v)", line: line); return .nan }
        return n
    }

    // MARK: - The curve

    func testTheCurveByNumbers() {
        let rubber = (give: 0.06, ring: 0.4), clay = (give: 0.2, ring: 0.0), jelly = (give: 0.25, ring: 1.0)
        let speed = 1000.0
        func run(_ m: (give: Double, ring: Double)) -> [Double] {
            stride(from: 0.0, through: Squash.time * 1.2, by: Squash.time / 200).map { Squash.share(give: m.give, ring: m.ring, speed: speed, since: $0) }
        }
        func crossings(_ v: [Double]) -> Int { zip(v, v.dropFirst()).filter { $0 > 0 && $1 < 0 || $0 < 0 && $1 > 0 }.count }
        XCTAssertEqual(Squash.share(give: 0.06, ring: 0.4, speed: speed, since: 0), 0.06, accuracy: 1e-12, "struck at the reference speed it gives its whole give")
        XCTAssertEqual(Squash.share(give: 0.25, ring: 1, speed: 1e6, since: 0), Squash.cap, "held to the cap")
        XCTAssertEqual(run(rubber).last, 0, "a rubber thing returns to true")
        XCTAssertEqual(Squash.share(give: 0.06, ring: 0.4, speed: speed, since: Squash.time), 0, "and is true once the time has passed")
        XCTAssertEqual(crossings(run(clay)), 0, "clay eases back without crossing true")
        XCTAssertTrue(run(clay).allSatisfy { $0 >= 0 })
        XCTAssertGreaterThan(crossings(run(jelly)), 1, "jelly crosses true more than once")
        XCTAssertEqual(Squash.share(give: 0, ring: 1, speed: speed, since: 0.1), 0, "a material that does not give gives nothing")
        XCTAssertEqual(Squash.share(give: 0.2, ring: 0, speed: speed, since: -0.1), 0, "nothing before the strike")
    }

    // MARK: - The readers

    func testImpactAndSquashReadTheBakesRecord() throws {
        let marker = "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - squash('ball') + 0 * impact('ball')[1]\" }\n"
        let s = try scene(drop("rubber", extra: marker))
        let impacts = try XCTUnwrap(s.store?.last.impacts[0])
        let first = try XCTUnwrap(impacts.first, "the bake found the ball struck")
        let when = Double(first.step) / Double(s.physics.rate)
        XCTAssertGreaterThan(first.speed, 0)
        // Before the first strike: the movie's end plus one second, and nothing given.
        guard case .list(let before) = try value(s, "impact", at: when / 2) else { return XCTFail("impact is a list") }
        XCTAssertEqual(try number(before[0]), s.until + 1)
        XCTAssertEqual(try number(before[1]), 0)
        XCTAssertEqual(try number(try value(s, "squash", at: when / 2)), 0)
        // At it, its time and speed, and the ball flattened by its material.
        guard case .list(let at) = try value(s, "impact", at: when) else { return XCTFail("impact is a list") }
        XCTAssertEqual(try number(at[0]), when, accuracy: 1e-9)
        XCTAssertEqual(try number(at[1]), first.speed, accuracy: 1e-9)
        let struck = try number(try value(s, "squash", at: when))
        XCTAssertEqual(struck, min(0.06 * first.speed / Squash.referenceSpeed, Squash.cap), accuracy: 1e-9)
        XCTAssertGreaterThan(struck, 0)
        // The marker's formula reads it, at the first frame at or after the strike.
        let frame = (when * s.env.fps).rounded(.up) / s.env.fps
        let pose = try XCTUnwrap(s.framePose(s.actor(try XCTUnwrap(s.named["marker"])), frame)?.0)
        XCTAssertEqual(pose.alpha, 1 - (try number(try value(s, "squash", at: frame))), accuracy: 1e-6)
        XCTAssertLessThan(pose.alpha, 1)
    }

    func testAThingWithNoMaterialOrNoGiveSquashesNothing() throws {
        let marker = "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - squash('ball')\" }\n"
        for material in [nil, "metal"] {
            let s = try scene(drop(material, extra: marker))
            let first = try XCTUnwrap(s.store?.last.impacts[0].first, "struck, \(material ?? "no material")")
            let when = Double(first.step) / Double(s.physics.rate)
            for t in stride(from: 0.0, through: 3.9, by: 0.05) + [when] {
                XCTAssertEqual(try number(try value(s, "squash", at: t)), 0, "\(material ?? "no material") at \(t)")
            }
        }
    }

    func testAStepFormulaReadsTheStrikesFoundByTheStepBefore() throws {
        // The ball counts its strikes in a state value from `impact`'s time, read at the step before.
        let s = try scene(drop("rubber").replacingOccurrences(of: "physics = { from = 0, collide = true }",
            with: "physics = { from = 0, collide = true, state = { seen = 0 }, step = { seen = \"= if impact('ball')[0] <= t then 1 else 0\" } }"))
        let store = try XCTUnwrap(s.store)
        let first = try XCTUnwrap(store.last.impacts[0].first)
        XCTAssertEqual(store.last.values[0]["seen"], .number(1))
        XCTAssertGreaterThan(first.step, 0)
    }

    func testReadingTheRecordChangesNothingTheBakeDoes() throws {
        let marker = "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - squash('ball')\" }\n"
        let read = try scene(drop("jelly", extra: marker)), alone = try scene(drop("jelly"))
        let a = try XCTUnwrap(read.store), b = try XCTUnwrap(alone.store)
        XCTAssertEqual(a.frontier, b.frontier)
        let start = try XCTUnwrap(a.start[0])
        XCTAssertEqual(b.start[0], start)
        for k in start...a.frontier {
            let p = a.state(0, step: k), q = b.state(0, step: k)
            XCTAssertEqual(p.x, q.x); XCTAssertEqual(p.y, q.y); XCTAssertEqual(p.vx, q.vx); XCTAssertEqual(p.vy, q.vy)
        }
    }

    func testThePusherMayNotReadWhatTheBakeWorksOut() {
        let text = drop("rubber").replacingOccurrences(of: "physics = { pushed = false, collide = true }",
            with: "frame = { tilt = \"= squash('ball')\" }\nphysics = { pushed = false, collide = true }")
        let refused = refusal(text)
        XCTAssertTrue(refused.contains("`floor` pushes the simulated things"), refused)
    }
}
