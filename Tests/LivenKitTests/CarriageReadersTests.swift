import XCTest
@testable import LivenKit

/// The readers carriage reads a thing's motion by: `accel`, its change of speed; `carry`, where its soft body carries
/// on past its motion by its material's `give` and `ring`; `rolled`, how far it has turned rolling; and the fixed read
/// `hang`, which way it hangs from its pivot. Each by number, and what a formula that reads one stirs.
final class CarriageReadersTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-carriage-readers-\(UUID().uuidString)")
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

    func head(fps: Int = 30, end: Double = 4) -> String {
        "size = [1400, 1000]\nfps = \(fps)\nend = \(end)\n[style]\nname = \"neomod\"\n"
    }

    /// A ball of `material` and `size` moved by `acts`, and a marker whose `opacity` reads it.
    func movie(_ acts: String, material: String = "jelly", size: Int = 40) -> String {
        head() + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [200, 500]\nsize = \(size)\nmaterial = \"\(material)\"\n" + acts
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1\" }\n"
    }

    func value(_ s: Scene, _ what: String, at t: Double) throws -> Bingo.Value {
        let kept = try XCTUnwrap(s.actor(try XCTUnwrap(s.named["marker"])).frame["opacity"]?.last)
        return try s.read(Bingo.Read(what: what, name: "ball", copy: nil, offset: 0), for: kept, parent: nil, at: t)
    }

    func point(_ s: Scene, _ what: String, at t: Double) throws -> (x: Double, y: Double) {
        guard case .point(let x, let y) = try value(s, what, at: t) else { XCTFail("\(what) is a point"); return (.nan, .nan) }
        return (x, y)
    }

    // MARK: - `accel`

    func testAccelIsNoneOnASteadyMoveAndAlongThenAgainstAnEasedOne() throws {
        let steady = try scene(movie("move = { at = 1, dur = 1, to = [800, 500], ease = \"linear\" }\n"))
        let a = try point(steady, "accel", at: 1.5)
        XCTAssertEqual(a.x, 0, accuracy: 1e-6); XCTAssertEqual(a.y, 0, accuracy: 1e-6)
        let eased = try scene(movie("move = { at = 1, dur = 1, to = [800, 500], ease = \"in-out-cubic\" }\n"))
        XCTAssertGreaterThan(try point(eased, "accel", at: 1.25).x, 0, "speeding up along its way")
        XCTAssertLessThan(try point(eased, "accel", at: 1.75).x, 0, "slowing down against it")
        XCTAssertEqual(try point(eased, "accel", at: 1.25).y, 0, accuracy: 1e-6)
        // At rest well before and after, none.
        XCTAssertEqual(try point(eased, "accel", at: 0.5).x, 0)
        XCTAssertEqual(try point(eased, "accel", at: 3).x, 0)
    }

    // MARK: - `carry`

    /// A ball at 1000 px/s across from 0 until it stops at once at 1.
    let stop = "move = { at = 0, dur = 1, to = [1200, 500], ease = \"linear\" }\n"

    func testCarryOfASuddenStopIsGiveTimesSpeedOverTheReferenceAlongItsWay() throws {
        let jelly = try scene(movie(stop))
        let c = try point(jelly, "carry", at: 1 + Carry.step)
        XCTAssertEqual(c.x, 0.25 * 1000 / Stretch.referenceSpeed, accuracy: 1e-9)
        XCTAssertEqual(c.y, 0, accuracy: 1e-12)
        // Metal does not give, so it carries on by nothing.
        let metal = try scene(movie(stop, material: "metal"))
        XCTAssertEqual(try point(metal, "carry", at: 1 + Carry.step).x, 0)
        // At a steady speed it is true, and once it has settled it is true again.
        XCTAssertEqual(try point(jelly, "carry", at: 0.9).x, 0, accuracy: 1e-9)
        XCTAssertEqual(try point(jelly, "carry", at: 1 + Squash.time + Carry.step + 0.01).x, 0, accuracy: 1e-12)
        // A landing on an `in-` curve carries on along its way.
        let landing = try scene(movie("fly = { land = 1, from = [-600, 0], flight = 0.5, ease = \"in-cubic\" }\n"))
        XCTAssertGreaterThan(try point(landing, "carry", at: 1 + Carry.step).x, 0)
    }

    func testCarryCrossesTrueAboutFourTimesRingTimes() throws {
        // Jelly's ring is 1: it crosses true about four times as it settles.
        let s = try scene(movie(stop))
        var crossings = 0
        var last: Double?
        var t = 1 + Carry.step
        while t < 1 + Squash.time {
            let x = try point(s, "carry", at: t).x
            if abs(x) > 1e-9 {
                if let l = last, (l > 0) != (x > 0) { crossings += 1 }
                last = x
            }
            t += 1.0 / 240
        }
        XCTAssertEqual(crossings, 4)
    }

    func testCarryStirsForItsSettleAndNoLonger() throws {
        let text = head() + "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [200, 500]\nsize = 40\nmaterial = \"jelly\"\njaunt = 1\n"
            + stop + "frame = { skew = \"= [carry()[0] * 30, 0]\" }\n"
        let s = try scene(text)
        let keys = s.frameKeys
        let settled = keys.indices.filter { Double($0) / 30 > 1 + Squash.time + Carry.step }
        XCTAssertFalse(settled.isEmpty)
        XCTAssertEqual(Set(settled.map { keys[$0] }).count, 1, "one quiet span once it has settled")
        // It skews while it settles.
        let disc = s.actors[0]
        XCTAssertNotEqual(try XCTUnwrap(s.framePose(disc, 1 + 1.0 / 30)?.0).skewX, 0)
    }

    func testTenCarryingThingsOverThreeHundredFramesStayCheap() throws {
        var text = head(fps: 60, end: 5)
        for k in 0..<10 {
            text += "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [100, \(80 + 80 * k)]\nsize = 40\nmaterial = \"jelly\"\n"
                + "move = [{ at = \(0.3 * Double(k)), dur = 1, to = [1200, \(80 + 80 * k)], ease = \"in-out-cubic\" }, { at = 3, dur = 0.5, to = [300, \(80 + 80 * k)], ease = \"in-cubic\" }]\n"
                + "frame = { skew = \"= [carry()[0] * 30, 0]\", scale = \"= [1 + carry()[0], 1]\" }\n"
        }
        let (s, seconds) = try cpuSeconds { try scene(text) }
        XCTAssertEqual(s.frames, 301)
        // About a quarter of a second alone; the bound is set well over that, against a cost that grows by its order.
        XCTAssertLessThan(seconds, 3, "ten carrying things over 300 frames")
    }

    // MARK: - `rolled`

    func testRolledIsHowFarItHasGoneOverHalfItsHeight() throws {
        let s = try scene(movie("move = { at = 1, dur = 1, to = [\(200 + 100 * Double.pi), 500], ease = \"linear\" }\n", size: 100))
        guard case .number(let first) = try value(s, "rolled", at: 0), case .number(let end) = try value(s, "rolled", at: 3),
              case .number(let half) = try value(s, "rolled", at: 1.5) else { return XCTFail("rolled is a number") }
        XCTAssertEqual(first, 0)
        XCTAssertEqual(end, 360, accuracy: 1e-6)
        XCTAssertEqual(half, 180, accuracy: 1e-6)
    }

    // MARK: - `hang`

    func testHangSaysWhichWayAPartHangsFromItsJoint() throws {
        let s = try scene(head() + "\n[[shape]]\ncast-member = \"gal\"\nid = \"g\"\nat = [700, 500]\nsize = 400\n")
        let head = s.hang(of: try XCTUnwrap(s.named["g/head"]))
        let arm = s.hang(of: try XCTUnwrap(s.named["g/arm-left"]))
        XCTAssertLessThan(head.y, 0, "a head stands above its neck")
        XCTAssertGreaterThan(arm.y, 0, "an arm hangs below its shoulder")
    }

    func testAStillFormulaReadingHangGivesEachThingItsOwn() throws {
        // Two discs of one pose and one formula, pivoted at their foot and their head.
        let text = head() + "\n[[shape]]\nkind = \"disc\"\nid = \"up\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 100\npivot = \"bottom\"\nframe = { at = \"= pose + hang()\" }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"down\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 100\npivot = \"top\"\nframe = { at = \"= pose + hang()\" }\n"
        let s = try scene(text)
        let up = try XCTUnwrap(s.framePose(s.actor(try XCTUnwrap(s.named["up"])), 1)?.0)
        let down = try XCTUnwrap(s.framePose(s.actor(try XCTUnwrap(s.named["down"])), 1)?.0)
        XCTAssertEqual(up.y, 450, accuracy: 1e-9)
        XCTAssertEqual(down.y, 550, accuracy: 1e-9)
        XCTAssertEqual(up.x, 500, accuracy: 1e-9)
    }
}
