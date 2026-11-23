import XCTest
@testable import LivenKit

/// The fireworks example, its sparks written as a rule with `each` and a `bingo` block, against the same firework
/// with every spark written out by hand (`Fixtures/fireworks-baked/`, copied unedited). The baked points were
/// rounded half to even, so the two are compared by layout within a pixel, not frame for frame.
final class FireworksTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var examples: URL { package.appendingPathComponent("Examples") }
    var baked: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/fireworks-baked") }

    func testTheRuleDrawsTheFireworkTheBakedSparksDraw() throws {
        let rule = try loadDrawing(prop: examples.appendingPathComponent("props/firework.toml"), scene: examples.appendingPathComponent("fireworks.liven"), use: "shape[0]")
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
}
