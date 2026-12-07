import XCTest
@testable import LivenKit

/// What `liven bingo --eval` and `liven trace` print, over the examples.
final class ValueTextTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func example(_ name: String) throws -> Drawing {
        try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)"))
    }

    func refusal(_ make: () throws -> Any) -> String {
        do {
            _ = try make()
            XCTFail("not refused")
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// Plain arithmetic needs no scene; `t` needs a time, and a reader a scene; a formula that breaks says where.
    func testAFormulaAlone() throws {
        XCTAssertEqual(try ValueText.eval("= 1 + 2"), "3")
        XCTAssertEqual(try ValueText.eval("len([3, 4])"), "5", "the `=` may be left off")
        XCTAssertEqual(try ValueText.eval("= t * 2", at: 1.5), "3")
        XCTAssertTrue(refusal { try ValueText.eval("= t * 2") }.contains("`t`"))
        XCTAssertEqual(refusal { try ValueText.eval("= t + ") }, "`--eval` is `= t + `: a number, a name or `(` at offset 6")
        XCTAssertTrue(refusal { try ValueText.eval("= at('ball')", at: 1) }.contains("give `--scene`"))
        XCTAssertTrue(refusal { try ValueText.eval("= 1", thing: "ball") }.contains("give `--scene` too"))
    }

    /// With a scene, its block's functions and its things are in scope, and a thing's own formula reads its `pose`.
    func testAFormulaOverAScene() throws {
        let bounce = try example("bounce.liven")
        let place = try XCTUnwrap(bounce.run(of: .named("ball-3"), key: "place")?.value(at: 1))
        XCTAssertEqual(try ValueText.eval("= at('ball', 2)", scene: bounce, at: 1), place.description)
        let nudge = try example("nudge.liven")
        XCTAssertEqual(try ValueText.eval("= pose + [1, 0]", scene: nudge, at: 2, thing: "window-1"), "[331, 520]")
        XCTAssertEqual(try ValueText.eval("= pose", scene: nudge, at: 2, thing: "window-1", key: "tilt"), "-9")
        XCTAssertEqual(try ValueText.eval("= amp(land('window-2'))", scene: nudge, at: 1), "7", "the movie's own `fn` at the moment it lands")
        XCTAssertTrue(refusal { try ValueText.eval("= 1", scene: nudge, thing: "window-9") }.hasPrefix("no thing `window-9` in the movie"))
        XCTAssertTrue(refusal { try ValueText.eval("= 1", scene: nudge, key: "place") }.contains("`--key` for `--eval`"))
    }

    /// `ago` and `at_time` read the scene as it stood at their moment; with no scene, only `t` moves.
    func testAFormulaAtAnotherMoment() throws {
        XCTAssertEqual(try ValueText.eval("ago(1, t)", at: 3), "2")
        XCTAssertTrue(refusal { try ValueText.eval("= ago(1, at('ball'))", at: 3) }.contains("give `--scene`"))
        let nudge = try example("nudge.liven")
        XCTAssertEqual(try ValueText.eval("ago(1, at('window-1'))", scene: nudge, at: 2), try ValueText.eval("at('window-1')", scene: nudge, at: 1))
        XCTAssertEqual(try ValueText.eval("at_time(1, pose)", scene: nudge, at: 2, thing: "window-1"), try ValueText.eval("pose", scene: nudge, at: 1, thing: "window-1"))
        let bounce = try example("bounce.liven")
        XCTAssertEqual(try ValueText.eval("ago(0.5, at('ball', 2))", scene: bounce, at: 1.5), try ValueText.eval("at('ball', 2)", scene: bounce, at: 1))
    }

    /// A trace is a header, a line every `every` seconds from 0 to the end, then each touch.
    func testATrace() throws {
        let bounce = try example("bounce.liven")
        let lines = try ValueText.trace(bounce, thing: "ball-3", every: 1)
        XCTAssertEqual(lines[0], "ball-3, simulated: opacity, place, velocity every 1 s to 6 s")
        XCTAssertEqual(lines[1], "0.00  opacity 1  place [370, 160]  velocity [0, 0]")
        XCTAssertEqual(lines.filter { $0.first?.isNumber == true }.count, 7)
        XCTAssertTrue(lines.contains { $0.hasPrefix("hit floor at ") })
        XCTAssertEqual(try ValueText.trace(bounce, thing: "shape[0]", key: "at", every: 3), ["floor: at every 3 s to 6 s", "0.00  at [540, 1000]", "3.00  at [540, 979.26]", "6.00  at [540, 860]"])

        let nudge = try example("nudge.liven")
        let window = try ValueText.trace(nudge, thing: "window-2", key: "at", every: 0.5)
        XCTAssertEqual(window[1], "0.00  at —", "not in the frame before it flies in")
        XCTAssertEqual(window[3], "1.00  at [760, 1330]")

        XCTAssertEqual(refusal { try ValueText.trace(bounce, thing: "ball-3", key: "fish") }, "`ball-3` has no `fish` to trace (it has: at, size, tilt, opacity, scale, skew, color, stroke, stroke_width, draw, z, depth, place, velocity)")
        XCTAssertTrue(refusal { try ValueText.trace(bounce, thing: "ball-3", every: 0) }.contains("above 0"))
        XCTAssertTrue(refusal { try ValueText.trace(bounce, thing: "ball-3", every: 0.0001) }.contains("at most 10,000"))
    }

    func testShortValues() {
        XCTAssertEqual(ValueText.short(.number(1.23456)), "1.23")
        XCTAssertEqual(ValueText.short(.number(-0.001)), "0")
        XCTAssertEqual(ValueText.short(.point(2, 3.5)), "[2, 3.5]")
        XCTAssertEqual(ValueText.short(.word("accent")), "'accent'")
    }

    /// A word is printed in quotes; a scene that reads a thing by a quoted name reads it as before.
    func testAWord() throws {
        XCTAssertEqual(try ValueText.eval("= 'accent'"), "'accent'")
        XCTAssertEqual(try ValueText.eval("join('Score: ', 1204)"), "'Score: 1204'")
        XCTAssertEqual(try ValueText.eval("= if t > 1 then 'late' else 'early'", at: 1.5), "'late'")
        XCTAssertTrue(refusal { try ValueText.eval("= 'a' + 1") }.contains("a word cannot be added to a number"))
        let nudge = try example("nudge.liven")
        XCTAssertEqual(try ValueText.eval("= if x(at('window-1')) == x(at('window-1')) then 'same' else 'other'", scene: nudge, at: 2), "'same'")
        let place = try XCTUnwrap(nudge.run(of: .named("window-1"), key: "at")?.value(at: 2))
        XCTAssertEqual(try ValueText.eval("= at('window-1')", scene: nudge, at: 2), place.description)
    }
}
