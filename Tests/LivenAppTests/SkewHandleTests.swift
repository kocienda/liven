import LivenKit
import XCTest
@testable import LivenAppCore

/// The skew handle beside the tilt handle: where it stands, what a press there hits, the skew a drag to a point sets,
/// and what it writes, at Rest as the inspector's Skew field writes and in a state into the state.
final class SkewHandleTests: XCTestCase {
    let text = """
        size = [800, 600]

        [state.focus]
        card = { tilt = 10 }

        [[shape]]
        kind = "rect"
        id = "card"
        at = [100, 300]
        size = [80, 60]

        [[shape]]
        kind = "rect"
        at = [400, 300]
        size = [40, 40]
        skew = [10, 5]

        [[shape]]
        kind = "line"
        from = [10, 10]
        to = [50, 50]

        [[shape]]
        kind = "rect"
        at = [600, 300]
        size = [40, 40]
        lock = true

        """

    let url = FileManager.default.temporaryDirectory.appendingPathComponent("skew-handle.liven")
    let lift = 22.0

    func layout(_ text: String, picture: String? = nil) throws -> SceneLayout {
        try XCTUnwrap(try loadDrawing(text: text, at: url, picture: picture) as? Scene).layout(at: 0)
    }

    func outline(_ address: SceneFile.Address, in l: SceneLayout) throws -> SceneLayout.Outline {
        try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: address))].outline)
    }

    func skewed(_ x: Double, _ address: SceneFile.Address, on text: String? = nil) throws -> SceneFile {
        let t = text ?? self.text
        var file = try SceneFile(text: t)
        let edit = try Placing.edit(.skew(x: x), of: [address], in: try layout(t), file: file).get()
        try edit.make(&file)
        _ = try loadDrawing(text: file.text, at: url)
        return file
    }

    func testTheSkewHandleStandsBesideTheTiltHandle() throws {
        let o = try outline("shape[0]", in: try layout(text))
        let tilt = Handle.tilt.point(on: o, lift: lift), skew = Handle.skew.point(on: o, lift: lift)
        XCTAssertEqual(tilt.x, 100, accuracy: 1e-9)
        XCTAssertEqual(tilt.y, 248, accuracy: 1e-9)
        XCTAssertEqual(skew.x, 122, accuracy: 1e-9)
        XCTAssertEqual(skew.y, 248, accuracy: 1e-9)
        XCTAssertFalse(Handle.skew.sizes)
        XCTAssertFalse(Handle.skew.isCorner)
    }

    func testAPressOnTheSkewHandleHitsIt() throws {
        let o = try outline("shape[0]", in: try layout(text))
        XCTAssertEqual(Handle.hit(x: 122, y: 248, on: o, radius: 5, lift: lift), .skew)
        XCTAssertEqual(Handle.hit(x: 100, y: 248, on: o, radius: 5, lift: lift), .tilt)
        XCTAssertEqual(Handle.hit(x: 100, y: 270, on: o, radius: 5, lift: lift), .top)
        XCTAssertNil(Handle.hit(x: 140, y: 248, on: o, radius: 5, lift: lift))
    }

    /// The handle follows the pointer: dragged to where a 20° skew would lean it, it sets 20°, and on a box skewed
    /// that far it stands at that very point.
    func testADragSetsTheSkewTheHandleLeansTo() throws {
        let o = try outline("shape[0]", in: try layout(text))
        let k = 20.0 * .pi / 180
        let x = 100 + lift - tan(k) * (30 + lift)
        XCTAssertEqual(Handle.skew(o, to: 122, 248, lift: lift, steps: false), 0)
        XCTAssertEqual(Handle.skew(o, to: x, 248, lift: lift, steps: false), 20)
        XCTAssertEqual(Handle.skew(o, to: x, 248, lift: lift, steps: true), 15)
        XCTAssertEqual(Handle.skew(o, to: -10000, 248, lift: lift, steps: false), 89)

        let leaned = try outline("shape[0]", in: try layout(try skewed(20, "shape[0]").text))
        let p = Handle.skew.point(on: leaned, lift: lift)
        XCTAssertEqual(p.x, x, accuracy: 0.01)
        XCTAssertEqual(Handle.skew(leaned, to: p.x, p.y, lift: lift, steps: false), 20)
    }

    func testADragAtRestWritesSkewAsTheInspectorDoes() throws {
        let file = try skewed(20, "shape[0]")
        XCTAssertEqual(file.value(at: "shape[0].skew") as? [Int], [20, 0])
        // Its skew along its height is kept; and no skew at all takes the key away.
        XCTAssertEqual(try skewed(-30, "shape[1]").value(at: "shape[1].skew") as? [Int], [-30, 5])
        XCTAssertNil(try skewed(0, "shape[0]", on: file.text).value(at: "shape[0].skew"))
        var inspector = try SceneFile(text: file.text)
        try Measuring.setSkew([0, 0], of: "shape[0]").make(&inspector)
        XCTAssertEqual(try skewed(0, "shape[0]", on: file.text).text, inspector.text)
    }

    func testADragInAStateWritesTheState() throws {
        let shown = StateEditing.shown(try SceneFile(text: text), in: "focus")
        let l = try XCTUnwrap(try loadDrawing(text: shown.text, at: url, picture: "rest") as? Scene).layout(at: 0)
        let edit = try Placing.edit(.skew(x: 15), of: ["shape[0]"], in: l, file: shown).get()
        var file = try SceneFile(text: text)
        try StateEditing.redirect(edit, into: "focus").make(&file)
        XCTAssertTrue(StateEditing.same(file.value(at: "state.focus.card.skew"), [15, 0]))
        XCTAssertTrue(StateEditing.same(file.value(at: "state.focus.card.tilt"), 10))
        XCTAssertNil(file.value(at: "shape[0].skew"))
        _ = try loadDrawing(text: file.text, at: url)
    }

    /// A thing written skewed, unskewed in a state: the state holds `[0, 0]`, since its absence would mean the
    /// written skew.
    func testUnskewingInAStateWritesAZeroSkew() throws {
        let text = self.text.replacingOccurrences(of: "card = { tilt = 10 }", with: "rect-1 = { tilt = 10 }")
            .replacingOccurrences(of: "kind = \"rect\"\nat = [400, 300]", with: "kind = \"rect\"\nid = \"rect-1\"\nat = [400, 300]")
        let shown = StateEditing.shown(try SceneFile(text: text), in: "focus")
        let l = try XCTUnwrap(try loadDrawing(text: shown.text, at: url, picture: "rest") as? Scene).layout(at: 0)
        let edit = try Placing.edit(.skew(x: 0), of: ["shape[1]"], in: l, file: shown).get()
        var file = try SceneFile(text: text)
        try StateEditing.redirect(edit, into: "focus").make(&file)
        XCTAssertTrue(StateEditing.same(file.value(at: "state.focus.rect-1.skew"), [0, 5]))
        XCTAssertEqual(file.value(at: "shape[1].skew") as? [Int], [10, 5])
    }

    func testASkewIsRefusedWhereATiltIs() throws {
        let file = try SceneFile(text: text)
        let l = try layout(text)
        for (address, why) in [("shape[2]", "a line placed by `from` and `to`"), ("shape[3]", "is locked")] as [(SceneFile.Address, String)] {
            guard case .failure(let refusal) = Placing.edit(.skew(x: 10), of: [address], in: l, file: file) else { return XCTFail("\(address) not refused") }
            XCTAssertTrue(refusal.message.contains(why), refusal.message)
            guard case .failure(let turn) = Placing.edit(.turn(by: 10), of: [address], in: l, file: file) else { return XCTFail("\(address) turned") }
            XCTAssertEqual(turn.message, refusal.message)
        }
    }
}
