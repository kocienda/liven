import XCTest
@testable import LivenKit

/// `vel` of any thing and `stretch`: a thing's speed read from its place a fixed short step ago against its place
/// now, the share its material lengthens by at that speed, and what a formula that reads either stirs.
final class SpeedReadTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-speed-read-\(UUID().uuidString)")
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

    func head(fps: Int = 30, more: String = "") -> String {
        "size = [1400, 1000]\nfps = \(fps)\nend = 4\n\(more)[style]\nname = \"neomod\"\n"
    }

    /// A ball that crosses by `move`, and a marker whose `opacity` reads it.
    func movie(fps: Int = 30, more: String = "", material: String? = "rubber",
               move: String = "{ at = 1, dur = 1, to = [800, 500], ease = \"linear\" }", marker: String = "= 1 - stretch('ball')") -> String {
        head(fps: fps, more: more) + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [200, 500]\nsize = 40\n"
            + (material.map { "material = \"\($0)\"\n" } ?? "") + "move = \(move)\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"\(marker)\" }\n"
    }

    func value(_ s: Scene, _ what: String, at t: Double) throws -> Bingo.Value {
        let kept = try XCTUnwrap(s.actor(try XCTUnwrap(s.named["marker"])).frame["opacity"]?.last)
        return try s.read(Bingo.Read(what: what, name: "ball", copy: nil, offset: 0), for: kept, parent: nil, at: t)
    }

    func vel(_ s: Scene, at t: Double) throws -> (x: Double, y: Double) {
        guard case .point(let x, let y) = try value(s, "vel", at: t) else { XCTFail("vel is a point"); return (.nan, .nan) }
        return (x, y)
    }

    func stretch(_ s: Scene, at t: Double) throws -> Double {
        guard case .number(let n) = try value(s, "stretch", at: t) else { XCTFail("stretch is a number"); return .nan }
        return n
    }

    // MARK: - `vel`

    func testVelOfAThingOnASteadyMoveIsItsDistanceOverItsTime() throws {
        let s = try scene(movie())
        let v = try vel(s, at: 1.5)
        XCTAssertEqual(v.x, 600, accuracy: 1e-6)
        XCTAssertEqual(v.y, 0, accuracy: 1e-9)
        // At rest before and after, and one short step past its end it is at rest again.
        for t in [0, 0.5, 2 + Stretch.step + 1e-6, 3] {
            let still = try vel(s, at: t)
            XCTAssertEqual(still.x, 0, accuracy: 1e-9, "at \(t)")
            XCTAssertEqual(still.y, 0, accuracy: 1e-9, "at \(t)")
        }
    }

    func testVelDoesNotChangeWithTheMoviesRateOrTheSimulations() throws {
        // On a curve whose speed changes, so a longer step would read another speed.
        let move = "{ at = 1, dur = 1, to = [800, 500], ease = \"in-cubic\" }"
        let slow = try scene(movie(fps: 24, move: move)), fast = try scene(movie(fps: 60, move: move))
        let fine = try scene(movie(fps: 30, more: "[physics]\nrate = 480\n", move: move))
        for t in [1.25, 1.5, 1.9, 2.0] {
            let a = try vel(slow, at: t), b = try vel(fast, at: t), c = try vel(fine, at: t)
            XCTAssertEqual(a.x, b.x, accuracy: 1e-9, "at \(t)")
            XCTAssertEqual(a.x, c.x, accuracy: 1e-9, "at \(t)")
            // Its place a 120th of a second ago against its place now.
            func place(_ u: Double) -> Double { 200 + 600 * pow(u - 1, 3) }
            XCTAssertEqual(a.x, (place(t) - place(t - 1.0 / 120)) * 120, accuracy: 1e-6, "at \(t)")
        }
    }

    // MARK: - `stretch`

    func testStretchIsGiveTimesSpeedOverTheReferenceHeldToItsCap() throws {
        // Rubber gives 0.06: at 600 px a second, 0.06 · 600 / 2000.
        let rubber = try scene(movie())
        XCTAssertEqual(try stretch(rubber, at: 1.5), 0.06 * 600 / 2000, accuracy: 1e-9)
        XCTAssertEqual(try stretch(rubber, at: 0.5), 0)
        XCTAssertEqual(try stretch(rubber, at: 3), 0)
        // Jelly gives 0.25: at 3000 px a second it would lengthen by 0.375, and is held to 0.3.
        let jelly = try scene(movie(material: "jelly", move: "{ at = 1, dur = 0.4, to = [1400, 500], ease = \"linear\" }"))
        XCTAssertEqual(try stretch(jelly, at: 1.2), Stretch.cap, accuracy: 1e-12)
        XCTAssertEqual(Stretch.cap, 0.3)
        XCTAssertEqual(Stretch.referenceSpeed, 2000)
        // Metal does not give, and a thing with no material does not stretch.
        XCTAssertEqual(try stretch(try scene(movie(material: "metal")), at: 1.5), 0)
        XCTAssertEqual(try stretch(try scene(movie(material: nil)), at: 1.5), 0)
        // The dial does not multiply it: what reads it does.
        XCTAssertEqual(try stretch(try scene(movie(more: "jaunt = 0\n")), at: 1.5), 0.06 * 600 / 2000, accuracy: 1e-9)
    }

    // MARK: - What a reader stirs

    func testAReaderStirsWhileTheThingMovesAndAShortStepAfter() throws {
        let s = try scene(movie(marker: "= 1 - stretch('ball') * 10"))
        let x = try XCTUnwrap(s.named["marker"])
        let marker = s.actor(x)
        let stirs = try XCTUnwrap(s.stirs(of: marker), "it does not stir the whole movie")
        XCTAssertEqual(stirs.map(\.lowerBound).min() ?? .nan, 1, accuracy: 1e-9)
        XCTAssertEqual(stirs.map(\.upperBound).max() ?? .nan, 2 + Stretch.step, accuracy: 1e-9)
        XCTAssertFalse(s.rests(x))
        // The movie rests before the move and after it: one picture for each of those stretches.
        let keys = s.frameKeys
        XCTAssertEqual(keys.count, 121)
        XCTAssertEqual(Set(keys[0..<30]), [0], "resting before")
        XCTAssertEqual(Set(keys[62...]).count, 1, "resting after")
        XCTAssertLessThanOrEqual(Set(keys).count, 34)
        XCTAssertGreaterThanOrEqual(Set(keys).count, 30)
        // Its drawn opacity follows the speed at each frame, and is whole again once the thing has stopped.
        for k in [0, 15, 31, 45, 59, 61, 62, 90, 120] {
            let t = Double(k) / 30
            let pose = try XCTUnwrap(s.framePose(marker, t)?.0)
            XCTAssertEqual(pose.alpha, 1 - (try stretch(s, at: t)) * 10, accuracy: 1e-9, "frame \(k)")
        }
        XCTAssertEqual(try XCTUnwrap(s.framePose(marker, 1.5)?.0).alpha, 1 - 0.18, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.framePose(marker, 3)?.0).alpha, 1)
        // `vel` stirs the same, and a reader of a thing that never moves never stirs.
        let read = try scene(movie(marker: "= 1 - vel('ball')[0] / 1000"))
        let other = try XCTUnwrap(read.stirs(of: read.actor(try XCTUnwrap(read.named["marker"]))))
        XCTAssertEqual(other.map(\.upperBound).max() ?? .nan, 2 + Stretch.step, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(read.framePose(read.actor(try XCTUnwrap(read.named["marker"])), 1.5)?.0).alpha, 0.4, accuracy: 1e-6)
        let quiet = try scene(movie(move: "[]"))
        XCTAssertEqual(try XCTUnwrap(quiet.stirs(of: quiet.actor(try XCTUnwrap(quiet.named["marker"])))), [])
    }

    func testAReaderOfASimulatedThingsSpeedStirsTheWholeMovie() throws {
        let text = head(more: "[physics]\ngravity = [0, 2000]\n")
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 200]\nsize = 40\nmaterial = \"rubber\"\nphysics = {}\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - stretch('ball')\" }\n"
        let s = try scene(text)
        let x = try XCTUnwrap(s.named["marker"])
        XCTAssertNil(s.stirs(of: s.actor(x)))
        XCTAssertFalse(s.rests(x))
        // The bake's speed: after half a second of falling, 1000 px a second, so rubber's 0.06 · 1000 / 2000.
        XCTAssertEqual(try stretch(s, at: 0.5), 0.03, accuracy: 1e-3)
    }

    func testAThingMayReadItsOwnSpeed() throws {
        // The ball lengthens along its way by its own stretch: its speed is its acts', which read none of its formulas.
        let text = head() + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [200, 500]\nsize = 40\nmaterial = \"jelly\"\n"
            + "move = { at = 1, dur = 1, to = [800, 500], ease = \"linear\" }\n"
            + "frame = { scale = \"= [1 + stretch('ball'), 1 / (1 + stretch('ball'))]\" }\n"
        let s = try scene(text)
        let x = try XCTUnwrap(s.named["ball"])
        let ball = s.actor(x)
        let share = 0.25 * 600 / 2000
        let going = try XCTUnwrap(s.framePose(ball, 1.5)?.0)
        XCTAssertEqual(going.sx, 1 + share, accuracy: 1e-9)
        XCTAssertEqual(going.sy, 1 / (1 + share), accuracy: 1e-9)
        for t in [0.5, 3.0] {
            let still = try XCTUnwrap(s.framePose(ball, t)?.0)
            XCTAssertEqual(still.sx, 1); XCTAssertEqual(still.sy, 1)
        }
        let stirs = try XCTUnwrap(s.stirs(of: ball))
        XCTAssertEqual(stirs.map(\.lowerBound).min() ?? .nan, 1, accuracy: 1e-9)
        XCTAssertEqual(stirs.map(\.upperBound).max() ?? .nan, 2 + Stretch.step, accuracy: 1e-9)
        XCTAssertEqual(Set(s.frameKeys[62...]).count, 1, "resting after")
    }

    /// A speed read at a frame's time finds the moments `carry` and `accel` read back from it on its thing's track,
    /// and each slot stands at exactly the moment those readers named before the track, `Carry.onGrid` of the frame's
    /// time less their steps: so a velocity read off the track is the one worked out at that moment, bit for bit, at
    /// every common rate across ten minutes.
    func testATracksSlotsStandAtTheMomentsCarryAndAccelRead() {
        let back = Int((Carry.step / Stretch.step).rounded())
        for fps in [24, 30, 60, 120] {
            for k in 0..<(600 * fps) {
                let t = Double(k) / Double(fps)
                guard let i = SpeedSamples.slot(t) else { return XCTFail("frame \(k) at \(fps) fps is off the grid") }
                XCTAssertEqual(SpeedSamples.slotTime(i - 1).bitPattern, Carry.onGrid(t - Stretch.step).bitPattern, "accel at \(t)")
                for j in 1...Carry.samples where SpeedSamples.slotTime(i - back * j).bitPattern != Carry.onGrid(t - Double(j) * Carry.step).bitPattern {
                    return XCTFail("carry's moment \(j) back from \(t) at \(fps) fps")
                }
            }
        }
        XCTAssertNil(SpeedSamples.slot(1.0 / 25), "a frame at 25 fps off the grid reads as it did")
    }

    /// A slot of a track is worked out once, read again from the run that holds it, and a run is found across
    /// slots before 0 as after.
    func testATracksSlotIsWorkedOutOnceAndReadAfter() {
        let samples = SpeedSamples()
        var made: [Double] = []
        func make(_ u: Double) -> (x: Double, y: Double) { made.append(u); return (u, -u) }
        let first = samples.answers(.shape(3), acts: true, slots: stride(from: 300, through: -300, by: -2), make)
        let again = samples.answers(.shape(3), acts: true, slots: stride(from: 300, through: -300, by: -2), make)
        XCTAssertEqual(made.count, 301)
        XCTAssertEqual(first.map(\.x), again.map(\.x))
        XCTAssertEqual(first.map(\.x), stride(from: 300, through: -300, by: -2).map { SpeedSamples.slotTime($0) })
        XCTAssertEqual(samples.answer(.shape(3), acts: true, slot: -257, make).x, SpeedSamples.slotTime(-257))
        XCTAssertEqual(samples.answer(.shape(3), acts: true, slot: -258, make).x, SpeedSamples.slotTime(-258))
        XCTAssertEqual(made.count, 302, "-258 was kept, -257 was not")
        _ = samples.answer(.shape(3), acts: false, slot: 0, make)
        XCTAssertEqual(made.count, 303, "a thing's acts and its frame are two tracks")
    }
}
