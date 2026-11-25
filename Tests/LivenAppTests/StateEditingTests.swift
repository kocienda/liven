import LivenKit
import XCTest
@testable import LivenAppCore

/// An edit made while a state is chosen: made on the scene as it stands in the state and written into
/// `[state.<name>]`, the shapes' own keys left byte for byte as they were, as one edit and so one undo step.
final class StateEditingTests: XCTestCase {
    let text = """
        size = [800, 600]

        [state.focus]
        card = { at = [200, 300], tilt = 10 }

        [group.row]
        at = [400, 100]

        [[shape]]
        kind = "rect"
        id = "card"
        at = [100, 300]
        size = [80, 60]
        color = "#ff0000"

        [[shape]]
        kind = "rect"
        at = [600, 300]
        size = [40, 40]

        [[shape]]
        kind = "path"
        id = "mark"
        at = [400, 400]
        size = [100, 100]
        d = "M 0 0 L 100 0 L 100 100 Z"

        """

    let url = FileManager.default.temporaryDirectory.appendingPathComponent("state-editing.liven")

    /// The layout the canvas measures a gesture in while `state` is chosen: the shown file drawn as it stands.
    func layout(_ file: SceneFile, in state: String) throws -> SceneLayout {
        let shown = StateEditing.shown(file, in: state)
        return try XCTUnwrap(try loadDrawing(text: shown.text, at: url, picture: "rest") as? Scene).layout(at: 0)
    }

    /// The text `edit` leaves when made in `state` on `text`, checked to draw.
    func after(_ edit: Edit, in state: String = "focus", on text: String? = nil) throws -> String {
        var file = try SceneFile(text: text ?? self.text)
        try StateEditing.redirect(edit, into: state).make(&file)
        _ = try loadDrawing(text: file.text, at: url)
        return file.text
    }

    func gesture(_ g: Gesture, _ a: SceneFile.Address, in state: String = "focus", on text: String? = nil) throws -> String {
        let file = try SceneFile(text: text ?? self.text)
        let shown = StateEditing.shown(file, in: state)
        let edit = try Placing.edit(g, of: [a], in: try layout(file, in: state), file: shown).get()
        return try after(edit, in: state, on: text)
    }

    /// The part of the text before `[state.focus]`'s end, and after it: everything a state's edit must leave alone.
    func shapes(_ text: String) -> String { String(text[text.range(of: "[group.row]")!.lowerBound...]) }

    func value(_ text: String, _ address: SceneFile.Address) throws -> Any? { try SceneFile(text: text).value(at: address) }

    func testTheShownFileHasTheStatesValuesOnItsThings() throws {
        let shown = StateEditing.shown(try SceneFile(text: text), in: "focus")
        XCTAssertTrue(StateEditing.same(shown.value(at: "shape[0].at"), [200, 300]))
        XCTAssertTrue(StateEditing.same(shown.value(at: "shape[0].tilt"), 10))
        XCTAssertTrue(StateEditing.same(shown.value(at: "shape[0].size"), [80, 60]))
    }

    func testAMoveInAStateWritesTheStatesAtAndLeavesTheShapeAlone() throws {
        let out = try gesture(.move(dx: 30, dy: -20), "shape[0]")
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.card.at"), [230, 280]))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.card.tilt"), 10))
    }

    func testAResizeInAStateWritesTheStatesSize() throws {
        let file = try SceneFile(text: text)
        let l = try layout(file, in: "focus")
        var o = try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: "shape[0]"))].outline)
        o.w = 160
        o.h = 120
        let out = try gesture(.size(o), "shape[0]")
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.card.size"), [160, 120]))
    }

    func testATurnInAStateWritesTheStatesTilt() throws {
        let out = try gesture(.turn(by: 15), "shape[0]")
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.card.tilt"), 25))
    }

    func testATypedNumberInAStateWritesTheState() throws {
        let file = try SceneFile(text: text)
        let out = try after(Measuring.set(.x, to: 250, of: "shape[0]", in: try layout(file, in: "focus")))
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.card.at"), [250, 300]))
    }

    func testAPaintInAStateWritesTheState() throws {
        let out = try after(Painting.set("color", named: "Fill", to: .color("#0000ff"), of: "shape[0]"))
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertEqual(try value(out, "state.focus.card.color") as? String, "#0000ff")
    }

    func testAPathsPointsInAStateWriteTheStatesD() throws {
        // A drag of a path's points writes its whole `d` with one set, as `PointEditing.edit` does.
        let d = "M 0 0 L 120 0 L 100 100 Z"
        let edit = Edit("Move Point", needs: ["shape[2]"]) { file in try file.set(d, at: "shape[2].d") }
        let out = try after(edit)
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertEqual(try value(out, "state.focus.mark.d") as? String, d)
    }

    func testAShapeWithNoIdIsGivenOneInTheSameEdit() throws {
        let out = try gesture(.move(dx: 10, dy: 0), "shape[1]")
        XCTAssertEqual(try value(out, "shape[1].id") as? String, "rect-1")
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.rect-1.at"), [610, 300]))
        // Nothing of the shape but its new `id` changed.
        XCTAssertTrue(StateEditing.same(try value(out, "shape[1].at"), [600, 300]))
        XCTAssertEqual(try SceneFile(text: out).keys(at: "shape[1]"), ["kind", "at", "size", "id"])
    }

    func testAGroupIsWrittenUnderItsName() throws {
        let out = try after(Measuring.setOpacity(0.5, of: "group.row"))
        XCTAssertEqual(shapes(out), shapes(text))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.row.opacity"), 0.5))
    }

    func testAnOverrideMovedBackToTheWrittenValueIsTakenOut() throws {
        let out = try gesture(.move(dx: -100, dy: 0), "shape[0]")
        XCTAssertNil(try value(out, "state.focus.card.at"))
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.card.tilt"), 10))
        // And the thing's table with its last key.
        let back = try gesture(.turn(by: -10), "shape[0]", on: out)
        XCTAssertNil(try value(back, "state.focus.card"))
        XCTAssertEqual(shapes(back), shapes(text))
    }

    /// A shape placed by its `corner` is moved in a state by the `at` it stands at, the key a state gives it: its
    /// pivot's place, which is its center where it has none.
    func testAShapePlacedByItsCornerIsMovedInAStateByItsAt() throws {
        let cornered = """
            size = [800, 600]

            [state.focus]

            [[shape]]
            kind = "rect"
            id = "box"
            corner = [100, 200]
            size = [80, 60]

            [[shape]]
            kind = "rect"
            id = "hinge"
            corner = [400, 200]
            size = [80, 60]
            pivot = "top-left"

            """
        let file = try SceneFile(text: cornered)
        let rest = try XCTUnwrap(try loadDrawing(text: cornered, at: url) as? Scene)
        let places = StateEditing.places(of: rest, in: file)
        XCTAssertEqual(places["shape[0]"], [140, 230])
        XCTAssertEqual(places["shape[1]"], [400, 200])
        // The shown file draws every shape where the scene as written does.
        let shown = StateEditing.shown(file, in: "focus", places: places)
        let drawn = try XCTUnwrap(try loadDrawing(text: shown.text, at: url, picture: "rest") as? Scene)
        for a: SceneFile.Address in ["shape[0]", "shape[1]"] {
            XCTAssertEqual(drawn.layout(at: 0).items[try XCTUnwrap(drawn.layout(at: 0).index(of: a))].outline,
                           rest.layout(at: 0).items[try XCTUnwrap(rest.layout(at: 0).index(of: a))].outline)
        }

        func moved(_ a: SceneFile.Address, by dx: Double, on text: String) throws -> String {
            let file = try SceneFile(text: text)
            let shown = StateEditing.shown(file, in: "focus", places: places)
            let l = try XCTUnwrap(try loadDrawing(text: shown.text, at: url, picture: "rest") as? Scene).layout(at: 0)
            let edit = try Placing.edit(.move(dx: dx, dy: 10), of: [a], in: l, file: shown).get()
            var out = file
            try StateEditing.redirect(edit, into: "focus", places: places).make(&out)
            _ = try loadDrawing(text: out.text, at: url)
            return out.text
        }
        let out = try moved("shape[0]", by: 20, on: cornered)
        XCTAssertTrue(StateEditing.same(try value(out, "state.focus.box.at"), [160, 240]))
        XCTAssertTrue(StateEditing.same(try value(out, "shape[0].corner"), [100, 200]))
        XCTAssertNil(try value(out, "shape[0].at"))
        let hinged = try moved("shape[1]", by: 20, on: cornered)
        XCTAssertTrue(StateEditing.same(try value(hinged, "state.focus.hinge.at"), [420, 210]))
        // Moved back to where it stands as written, the override is taken out.
        let back = try XCTUnwrap(try? SceneFile(text: out))
        var undone = back
        let l = try XCTUnwrap(try loadDrawing(text: StateEditing.shown(back, in: "focus", places: places).text, at: url, picture: "rest") as? Scene).layout(at: 0)
        let edit = try Placing.edit(.move(dx: -20, dy: -10), of: ["shape[0]"], in: l, file: StateEditing.shown(back, in: "focus", places: places)).get()
        try StateEditing.redirect(edit, into: "focus", places: places).make(&undone)
        XCTAssertNil(undone.value(at: "state.focus.box"))
    }

    func testAnEditThatChangesWhatAStateDoesNotHoldIsRefused() throws {
        let edit = Edit("Kind") { file in try file.set("disc", at: "shape[0].kind") }
        var file = try SceneFile(text: text)
        XCTAssertThrowsError(try StateEditing.redirect(edit, into: "focus").make(&file)) { error in
            XCTAssertEqual((error as? Placing.Refusal)?.message, StateEditing.refusal)
        }
    }

    func testResetToRestTakesOutEveryOverrideOfTheSelection() throws {
        var file = try SceneFile(text: text)
        try StateEditing.reset(["shape[0]", "shape[1]"], in: "focus").make(&file)
        XCTAssertNil(file.value(at: "state.focus.card"))
        XCTAssertEqual(shapes(file.text), shapes(text))
        _ = try loadDrawing(text: file.text, at: url)
    }

    func testTheThingsAStateOverridesAreMarked() throws {
        let file = try SceneFile(text: text)
        XCTAssertEqual(StateEditing.overridden(in: file, state: "focus"), ["shape[0]"])
        XCTAssertEqual(StateEditing.overridden(in: file, state: "gone"), [])
    }

    /// A state edit is one edit, so the document's one edit path saves it as one undo step, which puts the text back.
    func testAnEditInAStateIsOneUndoStep() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let scene = dir.appendingPathComponent("s.liven")
        try text.write(to: scene, atomically: true, encoding: .utf8)
        let held = try SceneFile(contentsOf: scene)
        let edit = StateEditing.redirect(Measuring.setOpacity(0.25, of: "shape[0]"), into: "focus")
        guard case .saved(let saved, let step) = Editing.perform(edit, on: held) else { return XCTFail("not saved") }
        XCTAssertTrue(StateEditing.same(saved.value(at: "state.focus.card.opacity"), 0.25))
        guard case .saved(let undone, _) = Editing.undo(step, on: saved) else { return XCTFail("not undone") }
        XCTAssertEqual(undone.text, text)
    }
}
