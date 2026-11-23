import LivenAppCore
import LivenKit
import XCTest

/// What the canvas and the inspector write for a thing with a pivot, a skew or an uneven group: a gesture is worked
/// in the box's own space and writes the `at` that puts the pivot where the new box has it, and Skew and Pivot are
/// read and written as one edit each.
final class AffinePlacingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
    }

    func outline(_ a: SceneFile.Address, in text: String) throws -> SceneLayout.Outline {
        let l = try scene(text).layout(at: 0)
        return try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: a))].outline)
    }

    /// The text a gesture leaves, made as the canvas makes it.
    func after(_ g: Gesture, _ a: SceneFile.Address, on text: String) throws -> String {
        var file = try SceneFile(text: text)
        try Placing.edit(g, of: [a], in: try scene(text).layout(at: 0), file: file).get().make(&file)
        return file.text
    }

    func made(_ edit: Edit, on text: String) throws -> String {
        var file = try SceneFile(text: text)
        try edit.make(&file)
        return file.text
    }

    let head = "size = [400, 300]\n"
    let sign = "\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\npivot = \"bottom\"\n"

    // MARK: Placing

    func testADragInAGroupScaledTwiceAcrossMovesTheChildByTheDraggedAmountOnScreen() throws {
        let text = head + "[group.rig]\nat = [200, 150]\nscale = [2, 1]\n\n[[shape]]\nkind = \"rect\"\nin = \"rig\"\nat = [0, 0]\nsize = [20, 20]\n"
        let before = try outline("shape[0]", in: text)
        let moved = try after(.move(dx: 40, dy: 10), "shape[0]", on: text)
        XCTAssertTrue(moved.contains("at = [20, 10]"), moved)
        let now = try outline("shape[0]", in: moved)
        XCTAssertEqual(now.x - before.x, 40, accuracy: 1e-9)
        XCTAssertEqual(now.y - before.y, 10, accuracy: 1e-9)
    }

    func testResizingAShapeHungAtItsBottomFromItsTopKeepsItsBottomEdge() throws {
        let text = head + sign
        let o = try outline("shape[0]", in: text)
        XCTAssertEqual(o.corners[2].y, 200, accuracy: 1e-9)
        let sized = Handle.top.resize(o, to: 200, 120, keepAspect: false)
        let written = try after(.size(sized), "shape[0]", on: text)
        XCTAssertTrue(written.contains("size = [100, 80]"), written)
        XCTAssertTrue(written.contains("at = [200, 200]"), written)
        let now = try outline("shape[0]", in: written)
        XCTAssertEqual(now.corners[2].y, 200, accuracy: 1e-9)
        XCTAssertEqual(now.corners[0].y, 120, accuracy: 1e-9)
    }

    func testTurningAPivotedShapeWritesTiltAndKeepsItsBoxsCentre() throws {
        let text = head + sign
        let o = try outline("shape[0]", in: text)
        let written = try after(.turn(by: 90), "shape[0]", on: text)
        XCTAssertTrue(written.contains("tilt = 90"), written)
        XCTAssertTrue(written.contains("at = [170, 170]"), written)
        let now = try outline("shape[0]", in: written)
        XCTAssertEqual(now.x, o.x, accuracy: 1e-9)
        XCTAssertEqual(now.y, o.y, accuracy: 1e-9)
    }

    func testResizingAGroupScaledUnevenlyMultipliesBothNumbers() throws {
        let text = head + "[group.rig]\nat = [200, 150]\nscale = [2, 1]\n\n[[shape]]\nkind = \"rect\"\nin = \"rig\"\nat = [0, 0]\nsize = [20, 20]\n"
        var o = try outline("group.rig", in: text)
        o.w *= 1.5
        o.h *= 1.5
        let written = try after(.size(o), "group.rig", on: text)
        XCTAssertTrue(written.contains("scale = [3, 1.5]"), written)
    }

    // MARK: Measuring

    func testSkewIsReadAndWrittenAndNoneTakesTheKeyAway() throws {
        let text = head + "\n[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\n"
        let skewed = try made(Measuring.setSkew([12.4, -3], of: "shape[0]"), on: text)
        XCTAssertTrue(skewed.contains("skew = [12, -3]"), skewed)
        XCTAssertEqual(Measuring.skew(of: "shape[0]", in: try SceneFile(text: skewed)), [12, -3])
        let none = try made(Measuring.setSkew([0, 0], of: "shape[0]"), on: skewed)
        XCTAssertEqual(none, text)
        XCTAssertEqual(Measuring.skew(of: "shape[0]", in: try SceneFile(text: text)), [0, 0])
    }

    func testSettingAPivotKeepsTheBoxWhereItStood() throws {
        let text = head + "\n[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\n"
        let rest = try XCTUnwrap(try scene(text).rest(at: "shape[0]"))
        let pivoted = try made(Measuring.setPivot("bottom", of: "shape[0]", rest: rest), on: text)
        XCTAssertTrue(pivoted.contains("at = [200, 180]") && pivoted.contains("pivot = \"bottom\""), pivoted)
        XCTAssertEqual(Measuring.pivot(of: "shape[0]", in: try SceneFile(text: pivoted)), "bottom")
        let o = try outline("shape[0]", in: pivoted)
        XCTAssertEqual([o.x, o.y], [200, 150])
        // And back: no pivot, and the box still where it was.
        let back = try made(Measuring.setPivot(nil, of: "shape[0]", rest: try XCTUnwrap(try scene(pivoted).rest(at: "shape[0]"))), on: pivoted)
        XCTAssertEqual(back, text)
    }
}
