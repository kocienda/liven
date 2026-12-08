import XCTest
@testable import LivenKit

/// The moves a thing makes where it stands, `pop`, `grow`, `shrink`, `burst`, `pulse`, `press` and `jiggle`, and what
/// they are built from: a wind before any curve, an accent's own `ease`, and a move's arithmetic reading what its
/// thing is made of. Each winds by its thing's jaunt and settles by its material, and at `jaunt` 0 does neither.
final class InPlaceMovesTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/in-place-moves.toml")

    /// A one-rect movie at `jaunt`, its rect made of `material` with `act` on it.
    func movie(_ act: String, jaunt: Double, material: String) -> String {
        "size = [400, 400]\nfps = 30\nend = 4\njaunt = \(jaunt)\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nmaterial = \"\(material)\"\n\(act)\n"
    }

    func load(_ act: String, jaunt: Double = 1, material: String = "jelly") throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: movie(act, jaunt: jaunt, material: material), at: url) as? Scene)
    }

    func testAWindGoesBeforeAnyCurve() throws {
        let wound = try XCTUnwrap(try Curve.read(["anticipate": 0.1, "then": "in-cubic"], at: "ease"))
        let base = try XCTUnwrap(Curve.named("in-cubic"))
        XCTAssertEqual(wound.value(0), 0, accuracy: 1e-12)
        // At its deepest when the wind is over, a quarter of the way through, and from there on the curve it names.
        XCTAssertEqual(wound.value(0.25), -0.1, accuracy: 1e-12)
        XCTAssertEqual(wound.value(0.625), -0.1 + 1.1 * base.value(0.5), accuracy: 1e-12)
        XCTAssertEqual(wound.value(1), 1, accuracy: 1e-12)
        XCTAssertEqual(wound.written as? [String: AnyHashable], ["anticipate": 0.1, "then": "in-cubic"])
        // It strikes where its curve does, later and harder.
        XCTAssertEqual(wound.strikes.map(\.at), [1])
        XCTAssertEqual(wound.strikes[0].speed, 3 * 1.1 / 0.75, accuracy: 1e-12)
        // With no wind it is the curve it names.
        XCTAssertEqual(try Curve.read(["anticipate": 0, "then": "out-quart"], at: "ease"), Curve.named("out-quart"))
        XCTAssertThrowsError(try Curve.read(["anticipate-back": 0.1, "then": "linear"], at: "ease")) { XCTAssertTrue("\($0)".contains("goes with `anticipate`"), "\($0)") }
        XCTAssertThrowsError(try Curve.read(["anticipate": 0.1, "then": "no-such"], at: "ease")) { XCTAssertTrue("\($0)".contains("ease.then"), "\($0)") }
    }

    func testAnAccentRunsItsWaveOnItsEase() throws {
        func x(_ act: String, _ t: Double) throws -> Double {
            let s = try load(act)
            return try XCTUnwrap(s.pose(s.actors[0], t)?.0).x - 200
        }
        let plain = "accent = { at = 1, dur = 1, by = [100, 0] }"
        let eased = "accent = { at = 1, dur = 1, by = [100, 0], ease = \"in-out-cubic\" }"
        // A bump leaves at speed; eased, it leaves from rest, and peaks where it did.
        XCTAssertEqual(try x(plain, 1.05), 100 * sin(.pi * 0.05), accuracy: 1e-9)
        XCTAssertLessThan(try x(eased, 1.05), 1)
        XCTAssertEqual(try x(eased, 1.5), 100, accuracy: 1e-9)
        XCTAssertLessThan(try x(eased, 1.95), 1)
        // A curve that goes back first takes the bump the other way first, and one that passes its mark through true.
        XCTAssertLessThan(try x("accent = { at = 1, dur = 1, by = [100, 0], ease = { anticipate = 0.1, then = \"linear\" } }", 1.2), -20)
        XCTAssertLessThan(try x("accent = { at = 1, dur = 1, by = [100, 0], ease = \"back\" }", 1.7), -10)
        XCTAssertGreaterThan(try x("accent = { at = 1, dur = 1, by = [100, 0], count = 2, ease = { anticipate = 0.1, then = \"linear\" } }", 1.5), 0)
    }

    func testAMovesArithmeticReadsWhatItsThingIsMadeOf() throws {
        let jelly = try XCTUnwrap(Style().material("jelly"))
        XCTAssertEqual(try Move.worked("= material('give') + material('ring')", move: "m", jaunt: 1, material: jelly) as? Double, jelly.give + jelly.ring)
        XCTAssertEqual(try Move.worked("= material('give')", move: "m") as? Double, 0)
        // Another thing's material is a frame's to read.
        XCTAssertThrowsError(try Move.worked("= material('ball', 'give')", move: "m"))
        XCTAssertThrowsError(try Bingo.evaluate("= material('give')", in: Bingo.Scope()))
    }

    func testAMovesCurveMayBeWrittenWithArithmetic() throws {
        let move = try XCTUnwrap(MotionCatalog.builtIn.first { $0.name == "shrink" })
        XCTAssertEqual(move.curveName, "in-cubic")
        XCTAssertEqual(try XCTUnwrap(MotionCatalog.builtIn.first { $0.name == "pop" }).curveName, "back")
        XCTAssertTrue(move.drawn().contains("ease = \"in-cubic\""), move.drawn())
        let lively = try XCTUnwrap(try load("leave = { move = \"shrink\", at = 1 }", jaunt: 2).actors[0].exit?.ease)
        XCTAssertEqual(lively, .wound(share: 0.16, base: try XCTUnwrap(Curve.named("in-cubic"))))
        XCTAssertEqual(try load("leave = { move = \"shrink\", at = 1 }", jaunt: 0).actors[0].exit?.ease, Curve.named("in-cubic"))
        // A use's own curve is the curve, and has no wind.
        XCTAssertEqual(try load("leave = { move = \"shrink\", at = 1, ease = \"linear\" }").actors[0].exit?.ease, .linear)
    }

    func testAThingWindsBeforeItChangesSize() throws {
        func width(_ act: String, _ t: Double, jaunt: Double) throws -> Double {
            let s = try load(act, jaunt: jaunt, material: "metal")
            return try XCTUnwrap(s.pose(s.actors[0], t)?.0).w
        }
        // It swells before it shrinks, dips before it bursts or swells, and swells before it is pressed; at
        // `jaunt` 0 it only goes.
        XCTAssertGreaterThan(try width("leave = { move = \"shrink\", at = 1 }", 1.08, jaunt: 1), 102)
        XCTAssertLessThanOrEqual(try width("leave = { move = \"shrink\", at = 1 }", 1.08, jaunt: 0), 100)
        XCTAssertLessThan(try width("leave = { move = \"burst\", at = 1 }", 1.07, jaunt: 1), 99.5)
        XCTAssertGreaterThanOrEqual(try width("leave = { move = \"burst\", at = 1 }", 1.07, jaunt: 0), 100)
        XCTAssertLessThan(try width("accent = { move = \"pulse\", at = 1 }", 1.1, jaunt: 1), 99)
        XCTAssertGreaterThan(try width("accent = { move = \"pulse\", at = 1 }", 1.1, jaunt: 0), 100)
        XCTAssertGreaterThan(try width("accent = { move = \"press\", at = 1 }", 1.06, jaunt: 1), 100.5)
        XCTAssertLessThan(try width("accent = { move = \"press\", at = 1 }", 1.06, jaunt: 0), 100)
        // Pressed, it is at its smallest early and eases back.
        XCTAssertEqual(try width("accent = { move = \"press\", at = 1 }", 1.0722, jaunt: 0), 92, accuracy: 0.1)
    }

    func testASoftThingSettlesAndAHardOneStops() throws {
        for (act, own) in [("enter = { move = \"pop\", at = 1 }", 0), ("enter = { move = \"grow\", at = 1 }", 0), ("accent = { move = \"pulse\", at = 1 }", 1), ("accent = { move = \"press\", at = 1 }", 1)] {
            let soft = try load(act).actors[0].accents
            XCTAssertEqual(soft.count, own + 1, act)
            let settle = try XCTUnwrap(soft.last)
            // Jelly rings: it crosses true four times in 0.8 s, wider and taller in turn with its area kept.
            XCTAssertTrue(settle.swing && settle.decay, act)
            XCTAssertEqual(settle.count, 2, act)
            XCTAssertEqual(settle.dur, 0.8, accuracy: 1e-12, act)
            let k = try XCTUnwrap(settle.stretch)
            XCTAssertGreaterThan(k[0], 1.05, act)
            XCTAssertEqual(k[0] * k[1], 1, accuracy: 1e-12, act)
            // It starts as the thing reaches its size.
            if own == 0 { XCTAssertEqual(settle.at, 1 + 1.2 * (act.contains("pop") ? 0.45 : 0.5), accuracy: 1e-12, act) }
            XCTAssertEqual(try load(act, material: "metal").actors[0].accents.count, own, act)
            XCTAssertEqual(try load(act, jaunt: 0).actors[0].accents.count, own, act)
            XCTAssertGreaterThan(try XCTUnwrap(try load(act, jaunt: 2).actors[0].accents.last?.stretch)[0], k[0], act)
        }
    }

    func testAJiggleRingsByItsMaterial() throws {
        func jiggle(jaunt: Double, material: String) throws -> Scene.Accent {
            try XCTUnwrap(try load("accent = { move = \"jiggle\", at = 1 }", jaunt: jaunt, material: material).actors[0].accents.first)
        }
        let hard = try jiggle(jaunt: 1, material: "metal"), soft = try jiggle(jaunt: 1, material: "jelly")
        XCTAssertEqual(try XCTUnwrap(hard.stretch)[0], 1.04, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(soft.stretch)[0], 1.12, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(try jiggle(jaunt: 0, material: "jelly").stretch)[0], 1.04, accuracy: 1e-12)
        XCTAssertEqual([hard.count, soft.count], [2, 5])
        XCTAssertEqual(hard.dur, 0.6, accuracy: 1e-12)
        XCTAssertEqual(soft.dur, 0.9, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(soft.stretch).reduce(1, *), 1, accuracy: 1e-12)
    }
}
