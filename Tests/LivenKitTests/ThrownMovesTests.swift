import XCTest
@testable import LivenKit

/// The moves of a thing thrown or dropped: `drop`, `toss-in` and `roll-in`, `fall`, `toss-out` and `roll-out`, and
/// `toss` and `roll`. None winds, since something else threw it; a toss turns on an arc, lands hard and bounces by
/// what its thing is made of, and a roll turns as far as it travels. At `jaunt` 0 none of that is there.
final class ThrownMovesTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/thrown-moves.toml")

    /// A one-rect movie at `jaunt`, its rect made of `material` with `act` on it, 100 by 60 at the frame's middle.
    func movie(_ act: String, jaunt: Double, material: String) -> String {
        "size = [400, 400]\nfps = 30\nend = 6\njaunt = \(jaunt)\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nmaterial = \"\(material)\"\n\(act)\n"
    }

    func load(_ act: String, jaunt: Double = 1, material: String = "rubber") throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: movie(act, jaunt: jaunt, material: material), at: url) as? Scene)
    }

    func pose(_ s: Scene, _ t: Double) throws -> Scene.Pose {
        try XCTUnwrap(s.pose(s.actors[0], t)?.0)
    }

    func testEveryMoveOfTheWayIsOfferedUnderItsRole() throws {
        let roles: [Move.Role: [String]] = [
            .enter: ["drop", "toss-in", "roll-in"], .leave: ["fall", "toss-out", "roll-out"], .travel: ["toss", "roll"],
        ]
        let offered = MotionCatalog(folders: []).moves
        for (role, names) in roles {
            for name in names { XCTAssertEqual(offered.first { $0.name == name }?.move?.role, role, name) }
        }
    }

    func testAMoveSpinsAsItGoesAndKeepsNoneOfIt() throws {
        let s = try load("tilt = 10\nmove = [{ at = 1, dur = 1, to = [300, 200], tilt = 10, spin = 360, ease = \"linear\" }, { at = 3, dur = 1, to = [200, 200], tilt = 10, ease = \"linear\" }]")
        XCTAssertEqual(try pose(s, 1.25).tilt, 100, accuracy: 1e-9)
        XCTAssertEqual(try pose(s, 1.5).tilt, 190, accuracy: 1e-9)
        XCTAssertEqual(try pose(s, 2.5).tilt.truncatingRemainder(dividingBy: 360), 10, accuracy: 1e-9)
        // The move after it starts from the tilt it was sent to, and turns back through none of the spin.
        XCTAssertEqual(try pose(s, 3.5).tilt, 10, accuracy: 1e-9)
    }

    func testATossTurnsOnAnArcLandsHardAndBounces() throws {
        let act = "travel = { move = \"toss\", to = [350, 200], at = 1 }"
        let s = try load(act)
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.dur, Jaunt.tripTime(dur: 0.5, distance: 150, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(move.arc, 0.15 * 150, accuracy: 1e-9)
        XCTAssertEqual(move.spin, 360)
        XCTAssertEqual(move.ease, .bezier(0.3, 0.3, 0.7, 0.7))
        // It has no wind: it never backs away, and is on its way from its first frame.
        for k in 0...40 { XCTAssertGreaterThanOrEqual(try pose(s, 1 + move.dur * Double(k) / 40).x, 200 - 1e-9) }
        XCTAssertGreaterThan(try pose(s, 1 + move.dur * 0.1).x, 200 + 0.09 * 150)
        // Half way it is half turned and over the ground.
        let middle = try pose(s, 1 + move.dur * 0.5)
        XCTAssertEqual(middle.tilt, 180, accuracy: 1)
        XCTAssertLessThan(middle.y, 200 - 0.9 * move.arc)
        // It is struck where it lands at its trip's mean speed across, twice a hop's.
        let strike = try XCTUnwrap(s.actStrikes[try XCTUnwrap(s.actors[0].target)]?.first)
        XCTAssertEqual(strike.when, 1 + move.dur, accuracy: 1e-9)
        XCTAssertEqual(strike.vx, 150 / move.dur, accuracy: 1e-6)
        // Rubber hops where it landed, lower each time, and stands true where it was sent.
        let bounce = try XCTUnwrap(s.actors[0].accents.first)
        XCTAssertEqual(bounce.at, 1 + move.dur, accuracy: 1e-9)
        XCTAssertEqual(bounce.by[1], -0.85 * 0.85 * 0.15 * 150, accuracy: 1e-9)
        XCTAssertEqual(bounce.count, 3)
        XCTAssertTrue(bounce.decay)
        var highest = 200.0
        for k in 1..<20 { highest = min(highest, try pose(s, bounce.at + bounce.dur * Double(k) / 20).y) }
        XCTAssertLessThan(highest, 200 + 0.5 * bounce.by[1])
        let rest = try pose(s, 4)
        XCTAssertEqual(rest.x, 350, accuracy: 1e-9)
        XCTAssertEqual(rest.y, 200, accuracy: 1e-9)
        XCTAssertEqual(rest.tilt.truncatingRemainder(dividingBy: 360), 0, accuracy: 1e-9)
        XCTAssertEqual(rest.sx, 1, accuracy: 1e-9)
        XCTAssertEqual(rest.skewX, 0, accuracy: 1e-9)
        XCTAssertLessThan(try XCTUnwrap(s.stirs(of: s.actors[0])?.map(\.upperBound).max()), 3.5)
        // Going left it turns the other way, and clay lands and stays.
        XCTAssertEqual(try load("travel = { move = \"toss\", to = [50, 200], at = 1 }").actors[0].moves.first?.spin, -360)
        XCTAssertTrue(try load(act, material: "clay").actors[0].accents.isEmpty)
    }

    func testAtNoJauntATossIsAStraightTripThatEasesToRest() throws {
        let s = try load("travel = { move = \"toss\", to = [350, 200], at = 1 }", jaunt: 0)
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.dur, 0.5)
        XCTAssertEqual(move.arc, 0)
        XCTAssertEqual(move.ease, .bezier(0.3, 0.3, 0.7, 1))
        XCTAssertTrue(s.actors[0].accents.isEmpty)
        XCTAssertNil(s.actStrikes[try XCTUnwrap(s.actors[0].target)])
        for k in 0...20 {
            let p = try pose(s, 1 + 0.5 * Double(k) / 20)
            XCTAssertEqual(p.y, 200, accuracy: 1e-9)
            XCTAssertEqual(p.sx, 1, accuracy: 1e-9)
        }
    }

    func testATossInAndATossOutCrossTheFrameTurning() throws {
        let s = try load("enter = { move = \"toss-in\", at = 1 }")
        guard case .fly(let fly) = s.actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(fly.flight, Jaunt.tripTime(dur: 0.6, distance: 400, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(fly.land - fly.flight, 1, accuracy: 1e-12)
        XCTAssertEqual(fly.arc, 60, accuracy: 1e-9)
        XCTAssertEqual(fly.spin, -180)
        XCTAssertEqual(fly.ease, .bezier(0.3, 0.3, 0.7, 0.7))
        XCTAssertEqual(s.actStrikes[try XCTUnwrap(s.actors[0].target)]?.first?.when ?? 0, fly.land, accuracy: 1e-9)
        let bounce = try XCTUnwrap(s.actors[0].accents.first)
        XCTAssertEqual(bounce.at, fly.land, accuracy: 1e-9)
        XCTAssertEqual(bounce.by[1], -0.85 * 0.85 * 60, accuracy: 1e-9)
        guard case .fly(let right) = try load("enter = { move = \"toss-in\", at = 1, side = \"right\", turn = 90 }").actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(right.spin, 90)
        let out = try XCTUnwrap(try load("leave = { move = \"toss-out\", at = 1, side = \"left\" }").actors[0].exit)
        XCTAssertEqual(out.by, [-400, 0])
        XCTAssertEqual(out.arc, 60, accuracy: 1e-9)
        XCTAssertEqual(out.spin, -180)
        // At speed from its first frame, by its jaunt; from rest with none.
        XCTAssertEqual(out.ease, .bezier(0.3, 0.3, 0.7, 0.7))
        let plain = try XCTUnwrap(try load("leave = { move = \"toss-out\", at = 1 }", jaunt: 0).actors[0].exit)
        XCTAssertEqual(plain.ease, .bezier(0.3, 0, 0.7, 0.7))
        XCTAssertEqual(plain.arc, 0)
    }

    func testARollTurnsAsFarAsItTravelsAndSlowsToAStop() throws {
        let s = try load("travel = { move = \"roll\", to = [350, 200], at = 1 }", material: "metal")
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.dur, Jaunt.tripTime(dur: 0.7, distance: 150, weight: 4, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(move.arc, 0)
        XCTAssertEqual(move.ease, .bezier(0.3, 0.3, 0.5, 1))
        // On the ground all the way, turning clockwise going right, more the farther it has gone, and it keeps the
        // turn it stopped at.
        var last = 0.0
        for k in 1...20 {
            let p = try pose(s, 1 + move.dur * Double(k) / 20)
            XCTAssertEqual(p.y, 200, accuracy: 1e-9)
            XCTAssertGreaterThanOrEqual(p.tilt, last - 1e-6)
            last = p.tilt
        }
        XCTAssertGreaterThan(last, 90)
        XCTAssertEqual(try pose(s, 4).tilt, last, accuracy: 1)
        XCTAssertEqual(try pose(s, 4).x, 350, accuracy: 1e-9)
        // It eases to a stop, so nothing strikes it.
        XCTAssertNil(s.actStrikes[try XCTUnwrap(s.actors[0].target)])
        // Going left it turns the other way.
        let back = try load("travel = { move = \"roll\", to = [50, 200], at = 1 }", material: "metal")
        XCTAssertLessThan(try pose(back, 4).tilt, -90)
    }

    func testARollInAndARollOutCrossTheFrameOnTheGround() throws {
        let s = try load("enter = { move = \"roll-in\", at = 1 }", material: "metal")
        guard case .fly(let fly) = s.actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(fly.flight, Jaunt.tripTime(dur: 0.7, distance: 400, weight: 4, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(fly.arc, 0)
        XCTAssertEqual(fly.ease, .bezier(0.3, 0.3, 0.5, 1))
        XCTAssertGreaterThan(try pose(s, 5).tilt, 180)
        let leaving = try load("leave = { move = \"roll-out\", at = 1 }", material: "metal")
        let out = try XCTUnwrap(leaving.actors[0].exit)
        XCTAssertEqual(out.by, [400, 0])
        XCTAssertEqual(out.arc, 0)
        XCTAssertEqual(out.ease, .bezier(0.3, 0.3, 0.7, 0.7))
        XCTAssertGreaterThan(try pose(leaving, 1 + out.dur * 0.9).tilt, 180)
    }

    func testADropTakesTheTimeOfItsFallAndGivesAtEachLanding() throws {
        let s = try load("enter = { move = \"drop\", at = 1 }", material: "jelly")
        guard case .fly(let fly) = s.actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(fly.flight, Jaunt.tripTime(dur: 0.7, distance: 400, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(fly.land - fly.flight, 1, accuracy: 1e-12)
        XCTAssertEqual(fly.ease, Curve.named("bounce"))
        // Struck at each of its curve's four landings. A drop no longer brings `stretch`, a decision reversed on
        // purpose when the built-in moves' carriage was trimmed, so a soft thing falls true and gives only as it
        // stills, by the move's own accent; a thing that writes `stretch` as its own carriage gives at each landing.
        XCTAssertEqual(s.actStrikes[try XCTUnwrap(s.actors[0].target)]?.count, 4)
        func widest(_ s: Scene) throws -> Double {
            try (0...60).reduce(1.0) { max($0, try pose(s, 1 + fly.flight * Double($1) / 60).sx) }
        }
        XCTAssertEqual(try widest(s), 1, accuracy: 1e-9)
        let stretched = try load("enter = { move = \"drop\", at = 1 }\ncarriage = [{ use = \"stretch\", amount = 0.5 }]", material: "jelly")
        XCTAssertGreaterThan(try widest(stretched), 1.02)
        XCTAssertGreaterThan(try (0...30).reduce(1.0) { max($0, try pose(s, fly.land + Double($1) / 60).sx) }, 1.02, "it still gives as it stills")
        XCTAssertEqual(s.actors[0].accents.first?.at ?? 0, fly.land, accuracy: 1e-9)
        XCTAssertEqual(try pose(s, 5).sx, 1, accuracy: 1e-9)
        XCTAssertEqual(try pose(s, 5).y, 200, accuracy: 1e-9)
    }

    func testAFallTakesTheTimeOfItsFallOnGravitysCurve() throws {
        let out = try XCTUnwrap(try load("leave = { move = \"fall\", at = 1 }").actors[0].exit)
        XCTAssertEqual(out.dur, Jaunt.tripTime(dur: 0.7, distance: 400, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(out.by, [0, 400])
        XCTAssertEqual(out.spin, 25)
        XCTAssertEqual(out.ease, Curve.named("in-quad"))
        XCTAssertEqual(try load("leave = { move = \"fall\", at = 1 }", jaunt: 0).actors[0].exit?.dur, 0.7)
    }
}
