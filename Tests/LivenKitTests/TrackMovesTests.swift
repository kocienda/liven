import XCTest
@testable import LivenKit

/// The moves a thing makes on a track, `slide-in`, `slide-out`, `swing-in`, `swing-out`, `glide` and `nudge`, and the
/// one key they needed: a `hinge` for an `appear`'s and an `exit`'s `spin` to turn about. Each winds a little by
/// its thing's jaunt, takes the time its trip takes it, and stops true whatever it is made of.
final class TrackMovesTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/track-moves.toml")

    /// A one-rect movie at `jaunt`, its rect made of `material` with `act` on it, 100 by 60 at the frame's middle.
    func movie(_ act: String, jaunt: Double, material: String) -> String {
        "size = [400, 400]\nfps = 30\nend = 6\njaunt = \(jaunt)\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nmaterial = \"\(material)\"\n\(act)\n"
    }

    func load(_ act: String, jaunt: Double = 1, material: String = "plastic") throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: movie(act, jaunt: jaunt, material: material), at: url) as? Scene)
    }

    func pose(_ s: Scene, _ t: Double) throws -> Scene.Pose {
        try XCTUnwrap(s.pose(s.actors[0], t)?.0)
    }

    func testASpinTurnsAboutItsHinge() throws {
        // A quarter turn from the top-left corner: the corner stays, and the center goes round it.
        let s = try load("appear = { at = 0, dur = 1, scale = 1, spin = -90, hinge = \"top-left\", ease = \"linear\" }")
        let start = try pose(s, 0.3)
        XCTAssertEqual(start.tilt, -90, accuracy: 1e-9)
        // The corner is at (150, 170); the center, 50 right and 30 below it, turns to 30 right and 50 above.
        XCTAssertEqual(start.x, 180, accuracy: 1e-9)
        XCTAssertEqual(start.y, 120, accuracy: 1e-9)
        let rest = try pose(s, 1.3)
        XCTAssertEqual(rest.x, 200, accuracy: 1e-9)
        XCTAssertEqual(rest.y, 200, accuracy: 1e-9)
        XCTAssertEqual(rest.tilt, 0, accuracy: 1e-9)

        let out = try load("exit = { at = 1, dur = 1, spin = 90, hinge = \"bottom\", fade = false, ease = \"linear\" }")
        let half = try pose(out, 1.5)
        // Half of a quarter turn about the middle of its bottom edge, (200, 230): the center, 30 above it, goes right.
        XCTAssertEqual(half.x, 200 + 30 * sin(.pi / 4), accuracy: 1e-9)
        XCTAssertEqual(half.y, 230 - 30 * cos(.pi / 4), accuracy: 1e-9)

        // With no hinge a spin turns it where it stands.
        let plain = try pose(try load("appear = { at = 0, dur = 1, scale = 1, spin = -90, ease = \"linear\" }"), 0.3)
        XCTAssertEqual(plain.x, 200)
        XCTAssertEqual(plain.y, 200)
        XCTAssertThrowsError(try loadDrawing(text: movie("appear = { at = 0, dur = 1, spin = -90, hinge = \"corner\" }", jaunt: 1, material: "plastic"), at: url)) { XCTAssertTrue("\($0)".contains("hinge` is one of center, top-left"), "\($0)") }
    }

    func testASwingKeepsItsHingeStill() throws {
        let s = try load("enter = { move = \"swing-in\", at = 0.5 }\nleave = { move = \"swing-out\", at = 3, hinge = \"top-right\" }")
        /// Where the corner `dx`, `dy` from the center stands as the thing is posed.
        func corner(_ p: Scene.Pose, _ dx: Double, _ dy: Double) -> (x: Double, y: Double) {
            let r = p.tilt * .pi / 180
            return (p.x + dx * cos(r) - dy * sin(r), p.y + dx * sin(r) + dy * cos(r))
        }
        for t in [0.7, 0.8, 0.95, 1.2] {
            let c = corner(try pose(s, t), -50, -30)
            XCTAssertEqual(c.x, 150, accuracy: 1e-9, "t = \(t)")
            XCTAssertEqual(c.y, 170, accuracy: 1e-9, "t = \(t)")
        }
        XCTAssertEqual(try pose(s, 2).tilt, 0)
        for t in [3.1, 3.3, 3.45] {
            let c = corner(try pose(s, t), 50, -30)
            XCTAssertEqual(c.x, 250, accuracy: 1e-9, "t = \(t)")
            XCTAssertEqual(c.y, 170, accuracy: 1e-9, "t = \(t)")
            XCTAssertNotEqual(try pose(s, t).tilt, 0, "t = \(t)")
        }
    }

    func testASlideTakesTheTimeItsTripTakesIt() throws {
        func fly(_ jaunt: Double, _ material: String) throws -> Scene.Fly {
            guard case .fly(let f) = try load("enter = { move = \"slide-in\", at = 1 }", jaunt: jaunt, material: material).actors[0].enter else { return try XCTUnwrap(nil) }
            return f
        }
        // At no jaunt it is the move it was: its time its own, and its curve the plain ease.
        let plain = try fly(0, "metal")
        XCTAssertEqual(plain.flight, 0.6)
        XCTAssertEqual(plain.land, 1.6)
        XCTAssertEqual(plain.ease, .anticipate(share: 0, back: false))
        for u in [0.1, 0.5, 0.9] { XCTAssertEqual(plain.ease?.value(u), Curve.named("out-cubic")?.value(u)) }
        // It starts when asked; a 400 px trip is shorter than the law's 600, and a heavier thing takes longer over it.
        let light = try fly(1, "plastic"), heavy = try fly(1, "metal")
        XCTAssertEqual(light.land - light.flight, 1, accuracy: 1e-12)
        XCTAssertEqual(light.flight, Jaunt.tripTime(dur: 0.6, distance: 400, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertLessThan(light.flight, 0.6)
        XCTAssertGreaterThan(heavy.flight, light.flight)
        XCTAssertEqual(light.ease, .anticipate(share: 0.02, back: false))

        let out = try XCTUnwrap(try load("leave = { move = \"slide-out\", at = 1, side = \"top\" }").actors[0].exit)
        XCTAssertEqual(out.dur, Jaunt.tripTime(dur: 0.5, distance: 400, weight: 1, jaunt: 1), accuracy: 1e-12)
        XCTAssertEqual(out.by, [0, -400])
        XCTAssertEqual(out.ease, .wound(share: 0.02, base: try XCTUnwrap(Curve.named("in-cubic"))))
    }

    func testAGlideIsAStraightTripThatStopsTrue() throws {
        let s = try load("travel = { move = \"glide\", to = [320, 40], at = 1 }", material: "jelly")
        let move = try XCTUnwrap(s.actors[0].moves.first)
        XCTAssertEqual(move.dur, Jaunt.tripTime(dur: 0.6, distance: 200, weight: 1, jaunt: 1), accuracy: 1e-12)
        // It backs away from where it is going first, along its own line, and goes no further than its place.
        let wound = try pose(s, 1 + move.dur * 0.1)
        XCTAssertLessThan(wound.x, 200)
        XCTAssertGreaterThan(wound.y, 200)
        XCTAssertEqual((wound.x - 200) * -160, (wound.y - 200) * 120, accuracy: 1e-6)
        for k in 0...20 { XCTAssertLessThanOrEqual(try pose(s, 1 + move.dur * Double(k) / 20).x, 320 + 1e-9) }
        // However soft, it stops where it was sent and stays.
        for t in [1 + move.dur, 1 + move.dur + 0.1, 3] {
            let p = try pose(s, t)
            XCTAssertEqual(p.x, 320, accuracy: 1e-9)
            XCTAssertEqual(p.y, 40, accuracy: 1e-9)
            XCTAssertEqual(p.sx, 1)
            XCTAssertEqual(p.sy, 1)
        }
        let still = try XCTUnwrap(try load("travel = { move = \"glide\", to = [320, 40], at = 1 }", jaunt: 0).actors[0].moves.first)
        XCTAssertEqual(still.dur, 0.6)
        XCTAssertEqual(still.ease, Curve.named("in-out-cubic"))
    }

    func testANudgeShovesAndComesBack() throws {
        let s = try load("accent = { move = \"nudge\", at = 1, toward = \"top\" }", jaunt: 0)
        var most = 0.0, when = 0.0
        for k in 0...100 {
            let p = try pose(s, 1 + 0.5 * Double(k) / 100)
            XCTAssertEqual(p.x, 200)
            if 200 - p.y > most { (most, when) = (200 - p.y, Double(k) / 100) }
        }
        // Out by its amount early in its time, and home at the end.
        XCTAssertEqual(most, 24, accuracy: 0.05)
        XCTAssertLessThan(when, 0.3)
        XCTAssertEqual(try pose(s, 1.5).y, 200, accuracy: 1e-9)
        // With jaunt it pulls back the other way before it shoves.
        let lively = try load("accent = { move = \"nudge\", at = 1 }", jaunt: 2)
        XCTAssertLessThan(try pose(lively, 1.1).x, 197)
        XCTAssertGreaterThan(try pose(lively, 1.25).x, 215)
    }
}
