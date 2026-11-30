import XCTest
@testable import LivenKit

/// A use's label is drawn by its style's `[label]` table: how the word is set, its tracking and color, the least
/// height it is drawn at, and its type's height by the drawn height. With no table the label is drawn as it always
/// was: in capitals, tracked 180, in `letter`, from 96 px up, 19 px tall at 240 and 10 at 96.
final class LabelRuleTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-label-rule-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func testTheDefaultIsTodaysRule() {
        let rule = Style().label
        XCTAssertEqual([300, 240, 168, 96, 50].map(rule.type(at:)), [19, 19, 14.5, 10, 10])
        // Bit for bit the rule `CastMembers.label` drew by before the table: the same operations in the same order.
        for h in stride(from: 90.0, through: 250, by: 0.37) {
            XCTAssertEqual(rule.type(at: h), h >= 240 ? 19 : h <= 96 ? 10 : 10 + 9 * (h - 96) / 144, "\(h)")
        }
        XCTAssertEqual(rule.wordCase, .upper)
        XCTAssertEqual(rule.tracking, 180)
        XCTAssertEqual(rule.color, "letter")
        XCTAssertEqual(rule.least, 96)
        // Tooled's look file writes the default out.
        XCTAssertEqual(try Style.load(name: "tooled", dir: nil, overrides: [:]).label, rule)
    }

    func testAStylesTableChangesTheLabel() throws {
        let styles = scratch.appendingPathComponent("styles", isDirectory: true)
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        try "[label]\ncase = \"none\"\ncolor = \"#ff0000\"\n\n[[label.size]]\nheight = 96\ntype = 30\n"
            .write(to: styles.appendingPathComponent("plain.toml"), atomically: true, encoding: .utf8)
        let style = try Style.load(name: "plain", dir: styles, overrides: [:])
        let label = CastMembers.label("boy", drawn: 240, scale: 1, below: [], style: style, group: "g")
        XCTAssertEqual(label["text"] as? String, "boy")
        XCTAssertEqual(label["color"] as? String, "#ff0000")
        XCTAssertEqual((label["size"] as? [Double])?.last, 30)

        let text = "size = [400, 400]\nend = 1\n[style]\nname = \"plain\"\n[[shape]]\ncast-member = \"boy\"\nat = [200, 200]\nlabel = true\n"
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven"), styles: styles) as? Scene)
        XCTAssertEqual(scene.actors.compactMap { ($0.shape as? Word)?.text }, ["boy"])
    }

    /// A style of two grounds names the label's color on each: `second` paints it on the second ground, and a style
    /// with one ground keeps `color` whichever ground a scene asks for.
    func testTheSecondGroundTakesTheSecondColor() throws {
        let styles = scratch.appendingPathComponent("styles", isDirectory: true)
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        try "[ground]\ncolor = \"#222222\"\nsecond = \"#eeeeee\"\n\n[label]\ncolor = \"#ffffff\"\nsecond = \"#000000\"\n"
            .write(to: styles.appendingPathComponent("two.toml"), atomically: true, encoding: .utf8)
        try "[label]\ncolor = \"#ffffff\"\nsecond = \"#000000\"\n"
            .write(to: styles.appendingPathComponent("one.toml"), atomically: true, encoding: .utf8)
        let first = try Style.load(name: "two", dir: styles, overrides: [:])
        XCTAssertEqual(CastMembers.label("boy", drawn: 240, scale: 1, below: [], style: first, group: "g")["color"] as? String, "#ffffff")
        let second = try Style.load(name: "two", dir: styles, overrides: ["ground": ["use": "second"]])
        XCTAssertEqual(CastMembers.label("boy", drawn: 240, scale: 1, below: [], style: second, group: "g")["color"] as? String, "#000000")
        XCTAssertEqual(try Style.load(name: "one", dir: styles, overrides: ["ground": ["use": "second"]]).label.color, "#ffffff")
        XCTAssertTrue(first.label.lines { String($0) }.contains("second = \"#000000\""))
        // Read on its second ground, the style still writes the color of its first, and reads back the same.
        XCTAssertTrue(second.label.lines { String($0) }.contains("color = \"#ffffff\""))
        let again = try Style(Table(TOML.parse(second.toml), path: "style"))
        XCTAssertEqual(again.label.color, "#000000")
        XCTAssertEqual(again.label.first, "#ffffff")
    }

    func testRefusals() {
        func refusal(_ table: String) -> String {
            do { _ = try Style(Table(TOML.parse(table), path: "style")); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal("[label]\ncase = \"shout\"\n").contains("`style.label.case`"))
        XCTAssertTrue(refusal("[label]\ntracking = \"wide\"\n").contains("tracking"))
        XCTAssertTrue(refusal("[label]\nleast = -1\n").contains("`style.label.least`"))
        XCTAssertTrue(refusal("[label]\n[[label.size]]\nheight = 0\ntype = 10\n").contains("height"))
        XCTAssertTrue(refusal("[label]\n[[label.size]]\nheight = 96\ntype = 0\n").contains("type"))
        XCTAssertTrue(refusal("[label]\n[[label.size]]\nheight = 96\ntype = 10\n[[label.size]]\nheight = 96\ntype = 12\n").contains("`style.label.size[1].height`"))
        XCTAssertTrue(refusal("[label]\nsize = []\n").contains("`style.label.size`"))
        XCTAssertTrue(refusal("[label]\nsize_of = 3\n").contains("size_of"))
    }
}
