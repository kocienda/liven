import XCTest
@testable import LivenKit

/// The moves a thing makes under its own power: `hop-in`, `dart-in` and `rise`, `hop-out`, `dart-out` and `sink`,
/// `hop`, `dart` and `step-aside`, and the accents `nod`, `wiggle`, `jump`, `lean` and `take`. Each winds by its
/// thing's jaunt, a soft thing crouching besides, travels an arc, a hop lands still coming down, and each settles by
/// what its thing is made of. At `jaunt` 0 none of that is there.
final class OwnPowerMovesTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/own-power-moves.toml")

    /// A one-rect movie at `jaunt`, its rect made of `material` with `act` on it, 100 by 60 at the frame's middle.
    func movie(_ act: String, jaunt: Double, material: String) -> String {
        "size = [400, 400]\nfps = 30\nend = 6\njaunt = \(jaunt)\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nmaterial = \"\(material)\"\n\(act)\n"
    }

    func load(_ act: String, jaunt: Double = 1, material: String = "jelly") throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: movie(act, jaunt: jaunt, material: material), at: url) as? Scene)
    }

    func pose(_ s: Scene, _ t: Double) throws -> Scene.Pose {
        try XCTUnwrap(s.pose(s.actors[0], t)?.0)
    }

    func testABezierWrittenToEndAtSpeedStrikesWhereItLands() throws {
        XCTAssertEqual(Curve.bezier(0.3, 0, 0.7, 0.85).strikes.map(\.at), [1])
        XCTAssertEqual(Curve.bezier(0.3, 0, 0.7, 0.85).strikes[0].speed, 0.5, accuracy: 1e-12)
        // One that ends at rest, or upright, strikes nothing.
        XCTAssertTrue(Curve.bezier(0.3, 0, 0.7, 1).strikes.isEmpty)
        XCTAssertTrue(Curve.bezier(0.3, 0, 1, 0.5).strikes.isEmpty)
        // A wind before it leaves its strike where its landing is.
        let wound = try XCTUnwrap(try Curve.read(["anticipate": 0.04, "then": [0.3, 0, 0.7, 0.85]], at: "ease"))
        XCTAssertEqual(wound.strikes.map(\.at), [1])
    }

    func testEveryMoveOfTheWayIsOfferedUnderItsRole() throws {
        let roles: [Move.Role: [String]] = [
            .enter: ["hop-in", "dart-in", "rise"], .leave: ["hop-out", "dart-out", "sink"],
            .travel: ["hop", "dart", "step-aside"], .accent: ["nod", "wiggle", "jump", "lean", "take"],
        ]
        let offered = MotionCatalog(folders: []).moves
        for (role, names) in roles {
            for name in names { XCTAssertEqual(offered.first { $0.name == name }?.move?.role, role, name) }
        }
    }

    func testAHopArcsLandsStillComingDownAndSettles() throws {
        let act = "travel = { move = \"hop\", to = [350, 200], at = 1 }"
        let s = try load(act)
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.dur, Jaunt.tripTime(dur: 0.5, distance: 150, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(move.arc, 0.15 * 150, accuracy: 1e-9)
        // It backs away and digs in before it goes, and is over the ground at the middle of its way.
        let wound = try pose(s, 1 + move.dur * 0.15)
        XCTAssertLessThan(wound.x, 200)
        XCTAssertGreaterThan(wound.y, 200)
        var highest = 200.0
        for k in 0...40 { highest = min(highest, try pose(s, 1 + move.dur * Double(k) / 40).y) }
        XCTAssertLessThan(highest, 200 - 0.9 * move.arc)
        // It is struck where it lands, along the way it was coming down, at half its trip's mean speed across.
        let strike = try XCTUnwrap(s.actStrikes[try XCTUnwrap(s.actors[0].target)]?.first)
        XCTAssertEqual(strike.when, 1 + move.dur, accuracy: 1e-9)
        XCTAssertGreaterThan(strike.vx, 0)
        XCTAssertGreaterThan(strike.vy, 0)
        // A soft thing crouches as it winds, gives as it lands, and stands true where it was sent once it has settled.
        XCTAssertGreaterThan(try pose(s, 1 + move.dur * 0.15).sx, 1.05)
        let landed = try pose(s, 1 + move.dur + 0.05)
        XCTAssertTrue(landed.sx != 1 || landed.skewX != 0, "\(landed)")
        let rest = try pose(s, 4)
        XCTAssertEqual(rest.x, 350, accuracy: 1e-9)
        XCTAssertEqual(rest.y, 200, accuracy: 1e-9)
        XCTAssertEqual(rest.sx, 1, accuracy: 1e-9)
        XCTAssertEqual(rest.sy, 1, accuracy: 1e-9)
        XCTAssertEqual(rest.skewX, 0, accuracy: 1e-9)
        XCTAssertLessThan(try XCTUnwrap(s.stirs(of: s.actors[0])?.map(\.upperBound).max()), 3)
        // Metal hops the same way and keeps its shape.
        let hard = try load(act, material: "metal")
        XCTAssertTrue(hard.actors[0].accents.isEmpty)
        for k in 0...20 {
            let p = try pose(hard, 1 + 2 * Double(k) / 20)
            XCTAssertEqual(p.sx, 1, accuracy: 1e-9)
            XCTAssertEqual(p.sy, 1, accuracy: 1e-9)
            XCTAssertEqual(p.skewX, 0, accuracy: 1e-9)
        }
    }

    func testAtNoJauntAHopIsAStraightEasedTrip() throws {
        let s = try load("travel = { move = \"hop\", to = [350, 200], at = 1 }", jaunt: 0)
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.dur, 0.5)
        XCTAssertEqual(move.arc, 0)
        XCTAssertEqual(move.ease, .bezier(0.3, 0, 0.7, 1))
        XCTAssertTrue(s.actors[0].accents.isEmpty)
        XCTAssertNil(s.actStrikes[try XCTUnwrap(s.actors[0].target)])
        for k in 0...20 {
            let p = try pose(s, 1 + 0.5 * Double(k) / 20)
            XCTAssertEqual(p.y, 200, accuracy: 1e-9)
            XCTAssertGreaterThanOrEqual(p.x, 200 - 1e-9)
            XCTAssertEqual(p.sx, 1, accuracy: 1e-9)
        }
    }

    func testAHopInAndAHopOutCrossTheFrameOnAnArc() throws {
        guard case .fly(let fly) = try load("enter = { move = \"hop-in\", at = 1 }").actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(fly.flight, Jaunt.tripTime(dur: 0.6, distance: 400, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(fly.land - fly.flight, 1, accuracy: 1e-12)
        XCTAssertEqual(fly.arc, 60, accuracy: 1e-9)
        XCTAssertEqual(fly.ease, .bezier(0.3, 0, 0.7, 0.85))
        let out = try XCTUnwrap(try load("leave = { move = \"hop-out\", at = 1, side = \"left\" }").actors[0].exit)
        XCTAssertEqual(out.by, [-400, 0])
        XCTAssertEqual(out.arc, 60, accuracy: 1e-9)
        XCTAssertEqual(out.ease, .wound(share: 0.04, base: .bezier(0.3, 0, 0.75, 0.75)))
        XCTAssertEqual(try load("leave = { move = \"hop-out\", at = 1 }", jaunt: 0).actors[0].exit?.arc, 0)
    }

    func testADartWindsBackFarPassesItsMarkAndComesBack() throws {
        let s = try load("travel = { move = \"dart\", to = [350, 200], at = 1 }", material: "metal")
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.ease, .anticipate(share: 0.12, back: true))
        XCTAssertEqual(move.arc, 0.05 * 150, accuracy: 1e-9)
        var least = 200.0, most = 200.0
        for k in 0...100 {
            let x = try pose(s, 1 + move.dur * Double(k) / 100).x
            least = min(least, x)
            most = max(most, x)
        }
        XCTAssertLessThan(least, 200 - 0.1 * 150)
        XCTAssertGreaterThan(most, 351)
        XCTAssertEqual(try pose(s, 1 + move.dur).x, 350, accuracy: 1e-9)
        // In from beyond an edge it has no wind, which nothing would see, and out past one it does.
        guard case .fly(let fly) = try load("enter = { move = \"dart-in\", at = 1 }").actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(fly.ease, .back)
        XCTAssertEqual(try load("leave = { move = \"dart-out\", at = 1 }").actors[0].exit?.ease, .wound(share: 0.12, base: try XCTUnwrap(Curve.named("in-cubic"))))
    }

    func testAStepAsideIsAShortLowStep() throws {
        let s = try load("travel = { move = \"step-aside\", to = [260, 200], at = 1 }")
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.arc, 0.08 * 60, accuracy: 1e-9)
        XCTAssertEqual(move.dur, Jaunt.tripTime(dur: 0.4, distance: 60, weight: 1, jaunt: 1), accuracy: 1e-12)
        // It eases to a stop, so nothing strikes it.
        XCTAssertNil(s.actStrikes[try XCTUnwrap(s.actors[0].target)])
        XCTAssertEqual(try pose(s, 4).x, 260, accuracy: 1e-9)
    }

    func testARiseAndASinkTakeTheTimeOfTheirShortTrip() throws {
        guard case .fly(let fly) = try load("enter = { move = \"rise\", at = 1 }").actors[0].enter else { return XCTFail("no fly") }
        XCTAssertEqual(fly.flight, Jaunt.tripTime(dur: 0.6, distance: 120, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(fly.land - fly.flight, 1, accuracy: 1e-12)
        XCTAssertEqual(fly.fade, fly.flight * 0.6, accuracy: 1e-12)
        XCTAssertEqual(fly.arc, 0)
        XCTAssertEqual(fly.ease, .wound(share: 0.08, base: try XCTUnwrap(Curve.named("out-quart"))))
        let out = try XCTUnwrap(try load("leave = { move = \"sink\", at = 1 }").actors[0].exit)
        XCTAssertEqual(out.by, [0, 120])
        XCTAssertTrue(out.fade)
        XCTAssertEqual(out.dur, Jaunt.tripTime(dur: 0.5, distance: 120, weight: 1, jaunt: 1), accuracy: 1e-12)
        let plain = try XCTUnwrap(try load("leave = { move = \"sink\", at = 1 }", jaunt: 0).actors[0].exit)
        XCTAssertEqual(plain.dur, 0.5)
        XCTAssertEqual(plain.ease, Curve.named("in-quart"))
    }

    func testAJumpDipsBeforeItHopsAndASoftThingCrouchesAndWobbles() throws {
        let act = "accent = { move = \"jump\", at = 1 }"
        // At no jaunt it is the one accent it was; with jaunt a soft thing has its crouch and its wobble besides.
        XCTAssertEqual(try load(act, jaunt: 0).actors[0].accents.count, 1)
        XCTAssertEqual(try load(act, material: "metal").actors[0].accents.count, 1)
        let s = try load(act)
        XCTAssertEqual(s.actors[0].accents.count, 3)
        XCTAssertGreaterThan(try pose(s, 1.1).y, 201)
        XCTAssertGreaterThan(try pose(s, 1.1).sx, 1.05)
        var highest = 200.0
        for k in 0...40 { highest = min(highest, try pose(s, 1 + 0.8 * Double(k) / 40).y) }
        XCTAssertLessThan(highest, 200 - 30)
        XCTAssertNotEqual(try pose(s, 1.9).sx, 1)
        XCTAssertEqual(try pose(s, 4).sx, 1)
    }

    func testANodDipsAndTipsAndComesBack() throws {
        let s = try load("accent = { move = \"nod\", at = 1 }", jaunt: 0)
        var lowest = 200.0, tip = 0.0, when = 0.0
        for k in 0...100 {
            let p = try pose(s, 1 + 0.5 * Double(k) / 100)
            if p.y > lowest { (lowest, tip, when) = (p.y, p.tilt, Double(k) / 100) }
        }
        XCTAssertEqual(lowest, 214, accuracy: 0.05)
        XCTAssertEqual(tip, 5, accuracy: 0.05)
        XCTAssertLessThan(when, 0.3)
        XCTAssertEqual(try pose(s, 1.5).y, 200, accuracy: 1e-9)
        // With jaunt it lifts before it dips.
        XCTAssertLessThan(try pose(try load("accent = { move = \"nod\", at = 1 }", jaunt: 2), 1.08).y, 199)
    }

    func testALeanTipsTowardASideAndHolds() throws {
        let s = try load("accent = { move = \"lean\", at = 1, toward = \"left\" }", jaunt: 0)
        // Most of the way over for the middle half of its time, and upright at both ends.
        for u in [0.25, 0.4, 0.5, 0.6, 0.75] {
            let p = try pose(s, 1 + 1.2 * u)
            XCTAssertLessThan(p.tilt, -8 * 0.85, "u = \(u)")
            XCTAssertLessThan(p.x, 200 - 6 * 0.85, "u = \(u)")
        }
        XCTAssertEqual(try pose(s, 2.2).tilt, 0, accuracy: 1e-9)
        XCTAssertGreaterThan(try pose(try load("accent = { move = \"lean\", at = 1 }", jaunt: 0), 1.6).tilt, 7.9)
        // With jaunt it tips away first.
        XCTAssertGreaterThan(try pose(try load("accent = { move = \"lean\", at = 1, toward = \"left\" }", jaunt: 2), 1.15).tilt, 0.5)
    }

    func testATakeRecoilsThenStretchesUp() throws {
        // The recoil is the move's own, so it is there at no jaunt.
        let plain = try load("accent = { move = \"take\", at = 1 }", jaunt: 0)
        XCTAssertEqual(plain.actors[0].accents.count, 1)
        XCTAssertGreaterThan(try pose(plain, 1 + 0.7 * 0.2).y, 205)
        var highest = 200.0
        for k in 0...100 { highest = min(highest, try pose(plain, 1 + 0.7 * Double(k) / 100).y) }
        XCTAssertEqual(highest, 200 - 18, accuracy: 0.05)
        XCTAssertEqual(try pose(plain, 1.7).y, 200, accuracy: 1e-9)
        // A soft thing flattens as it ducks and is taller and narrower at the top of its rise.
        let s = try load("accent = { move = \"take\", at = 1 }")
        let ducked = try pose(s, 1 + 0.7 * 0.2)
        XCTAssertGreaterThan(ducked.sx, 1.05)
        XCTAssertLessThan(ducked.sy, 0.95)
        var tallest = 1.0, narrowest = 1.0
        for k in 0...100 {
            let p = try pose(s, 1 + 0.7 * Double(k) / 100)
            if p.sy > tallest { (tallest, narrowest) = (p.sy, p.sx) }
        }
        XCTAssertEqual(tallest, 1 + 1.5 * 0.25, accuracy: 0.01)
        XCTAssertEqual(narrowest * tallest, 1, accuracy: 0.01)
    }

    func testAWiggleRocksAsItDidAndASoftThingWobblesAsItStills() throws {
        let act = "accent = { move = \"wiggle\", at = 1 }"
        XCTAssertEqual(try load(act, jaunt: 0).actors[0].accents.count, 1)
        XCTAssertEqual(try load(act, material: "metal").actors[0].accents.count, 1)
        let s = try load(act)
        XCTAssertEqual(s.actors[0].accents.count, 2)
        for t in [1.1, 1.3, 1.5] { XCTAssertEqual(try pose(s, t).tilt, try pose(try load(act, jaunt: 0), t).tilt, accuracy: 1e-9) }
        XCTAssertNotEqual(try pose(s, 1.7).sx, 1)
    }
}
