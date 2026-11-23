import XCTest
@testable import LivenKit

/// The fireworks example, its sparks written as a rule with `each` and a `bingo` block, against the same firework
/// with every spark written out by hand (`Fixtures/fireworks-baked/`, copied unedited). The baked points were
/// rounded half to even, so the two are compared by layout within a pixel, not frame for frame.
///
/// The comparison reads the rule as it was written when every value was worked out once, at load
/// (`Fixtures/fireworks-load/`, copied unedited): the example's sparks now fall under a `frame` formula, a
/// parabola where the baked sparks eased to a point, so the guarantee that the load-time rule draws what the baked
/// sparks draw is held against the files it was made for. The example's own fall is tested on its own.
final class FireworksTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var examples: URL { package.appendingPathComponent("Examples") }
    var baked: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/fireworks-baked") }
    var atLoad: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/fireworks-load") }

    func testTheRuleDrawsTheFireworkTheBakedSparksDraw() throws {
        let rule = try loadDrawing(prop: atLoad.appendingPathComponent("props/firework.toml"), scene: atLoad.appendingPathComponent("fireworks.liven"), use: "shape[0]")
        let hand = try loadDrawing(prop: baked.appendingPathComponent("props/firework.toml"), scene: baked.appendingPathComponent("fireworks.liven"), use: "shape[0]")
        XCTAssertEqual(rule.schedule.length, hand.schedule.length)
        XCTAssertEqual(rule.schedule.length, 7)
        for k in 0..<15 {
            let t = 7 * Double(k) / 14
            let a = rule.layout(at: t).items, b = hand.layout(at: t).items
            XCTAssertEqual(a.count, 26)
            XCTAssertEqual(a.count, b.count)
            XCTAssertEqual(a.map(\.kind), b.map(\.kind), "the same shapes in the same order at \(t)")
            for (n, (x, y)) in zip(a, b).enumerated() {
                XCTAssertEqual(x.drawn, y.drawn, "item \(n) at \(t)")
                XCTAssertEqual(x.outline == nil, y.outline == nil, "item \(n) at \(t)")
                guard let p = x.outline, let q = y.outline else { continue }
                XCTAssertEqual(p.x, q.x, accuracy: 1.0, "item \(n) at \(t)")
                XCTAssertEqual(p.y, q.y, accuracy: 1.0, "item \(n) at \(t)")
                XCTAssertEqual(p.w, q.w, accuracy: 0.5, "item \(n) at \(t)")
            }
        }
    }

    func testTheWholeSceneHasTheSameLength() throws {
        let rule = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent("fireworks.liven")) as? Scene)
        let hand = try XCTUnwrap(try loadDrawing(scene: baked.appendingPathComponent("fireworks.liven")) as? Scene)
        XCTAssertEqual(rule.schedule.length, hand.schedule.length)
        XCTAssertEqual(rule.actors.count, hand.actors.count)
    }

    func testTheRuleIsShort() throws {
        let rule = try String(contentsOf: examples.appendingPathComponent("props/firework.toml"), encoding: .utf8)
        let hand = try String(contentsOf: baked.appendingPathComponent("props/firework.toml"), encoding: .utf8)
        XCTAssertLessThan(rule.split(separator: "\n", omittingEmptySubsequences: false).count, 80)
        XCTAssertEqual(hand.split(separator: "\n", omittingEmptySubsequences: false).count, 298, "297 lines and the last line's end")
    }

    /// A spark falls under `frame.at`: `s` seconds into its fall it stands `[0, 130·s²]` below where the fall began.
    func testTheSparksFallUnderTheFormula() throws {
        let firework = try loadDrawing(prop: examples.appendingPathComponent("props/firework.toml"), scene: examples.appendingPathComponent("fireworks.liven"), use: "shape[0]")
        let start = 0.9 + 0.55
        let begun = try XCTUnwrap(firework.layout(at: start).items[2].outline, "outer-spark-1 is in the frame as it starts to fall")
        for s in [0.1, 0.4, 0.8] {
            let now = try XCTUnwrap(firework.layout(at: start + s).items[2].outline)
            XCTAssertEqual(now.x - begun.x, 0, accuracy: 0.01, "s = \(s)")
            XCTAssertEqual(now.y - begun.y, 130 * s * s, accuracy: 0.01, "s = \(s)")
        }
    }
}
