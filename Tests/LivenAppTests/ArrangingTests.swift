import LivenAppCore
import LivenKit
import XCTest

/// Delete, Duplicate, Arrange and snapping over `Examples/chirp.toml`: each command's edit made on the text, which
/// must still draw, with the entries where the command put them and nothing else in the file changed.
final class ArrangingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/chirp.toml") }
    var original: String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }

    func scene(_ text: String) throws -> Scene { try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene) }

    func made(_ edit: Edit, on text: String) throws -> String {
        var file = try SceneFile(text: text)
        try edit.make(&file)
        _ = try scene(file.text)
        return file.text
    }

    /// The kinds of the scene file's entries in order: a shape's `kind`, or `cast-member` for a cast member's use.
    func kinds(_ text: String) throws -> [String] {
        let shapes = try XCTUnwrap(try SceneFile(text: text).value(at: "shape") as? [[String: Any]])
        return shapes.map { ($0["kind"] as? String) ?? ($0["cast-member"] != nil ? "cast member" : ($0["like"] as? String) ?? "?") }
    }

    // MARK: delete

    /// Arrange and a row's drag move an entry in the file; a thing with a `z` is still drawn where its `z` puts it,
    /// and the app says so, naming it by its `id`, its group's name or its address.
    func testTheDepthNoteNamesAThingWithAZ() throws {
        let text = """
        [group.stack]
        at = [0, 0]
        z = 2

        [[shape]]
        kind = "disc"
        id = "plain"

        [[shape]]
        kind = "disc"
        id = "back"
        z = 1

        [[shape]]
        kind = "disc"
        frame = { z = "= t" }
        """
        let file = try SceneFile(text: text)
        XCTAssertNil(Arranging.depthNote(["shape[0]"], in: file), "no `z`, so the file's order is the draw order")
        XCTAssertEqual(Arranging.depthNote(["shape[0]", "shape[1]"], in: file),
                       "`back` is drawn in front or behind by its `z`: its entry moved in the file, and its `z` still decides where it is drawn")
        XCTAssertTrue(try XCTUnwrap(Arranging.depthNote(["shape[2]"], in: file)).hasPrefix("`shape[2]` is drawn"), "a `frame.z`, and no id")
        XCTAssertTrue(try XCTUnwrap(Arranging.depthNote(["group.stack"], in: file)).hasPrefix("`stack` is drawn"))
        XCTAssertNil(Arranging.depthNote(["shape[0]", "shape[3]", "group.cable"], in: try SceneFile(text: original)), "chirp writes no `z`")
    }

    func testDeleteRemovesTheShapesWithTheirNotes() throws {
        let text = try made(try Arranging.delete(["shape[12]"]).get(), on: original)
        XCTAssertFalse(text.contains("# the cursor:"))
        XCTAssertFalse(text.contains("blink = "))
        XCTAssertEqual(try kinds(text).count, 13)

        // Several at once, whatever order they were selected in.
        let two = try made(try Arranging.delete(["shape[3]", "shape[1]"]).get(), on: original)
        XCTAssertFalse(two.contains("out from the plug"))
        XCTAssertFalse(two.contains("along the desk"))
        XCTAssertTrue(two.contains("down to the desk"))
        XCTAssertEqual(try kinds(two).count, 12)
    }

    func testAGroupIsNotTakenByTheEntryCommands() throws {
        guard case .failure(let r) = Arranging.delete(["group.cable", "shape[6]"]) else { return XCTFail("a group was deleted") }
        XCTAssertEqual(r.message, "`group.cable` is a group: Delete, Duplicate and Arrange take shapes, which are `[[shape]]` entries")
        XCTAssertNil(Arranging.entries(["group.terminal"]))
        XCTAssertNil(Arranging.entries([]))
        XCTAssertEqual(Arranging.entries(["shape[13]", "shape[2]"]), [2, 13])
    }

    // MARK: duplicate

    func testDuplicateAppendsCopiesWithoutTheirIds() throws {
        let file = try SceneFile(text: original)
        let (edit, copies) = try Arranging.duplicate(["shape[13]", "shape[6]"], in: file).get()
        XCTAssertEqual(copies, ["shape[14]", "shape[15]"])
        let text = try made(edit, on: original)
        XCTAssertTrue(text.hasPrefix(original))
        XCTAssertEqual(try kinds(text).suffix(2), ["laptop", "cast member"])
        let copy = try SceneFile(text: text)
        XCTAssertNil(copy.value(at: "shape[14].id"))
        XCTAssertNil(copy.value(at: "shape[15].id"))
        XCTAssertEqual(copy.value(at: "shape[15].at") as? [Int], [1400, 500])
        // The copies are drawn: two MacBooks and two phones, the copies over everything.
        let layout = try scene(text).layout(at: 3)
        XCTAssertEqual(layout.items.filter { $0.kind == .shape("laptop") }.count, 2)
        XCTAssertEqual(layout.items.filter { if case .castMember = $0.kind { return true } else { return false } }.count, 2)
    }

    // MARK: arrange

    func testArrangeMovesEntriesInTheFile() throws {
        let file = try SceneFile(text: original)
        let before = try kinds(original)

        let (front, a) = try Arranging.arrange(.bringToFront, ["shape[0]"], in: file).get()
        XCTAssertEqual(a, ["shape[13]"])
        let fronted = try made(front, on: original)
        XCTAssertEqual(try SceneFile(text: fronted).note(at: "shape[13]"), "the USB plug in the MacBook's right side (its inner end is behind the deck)")
        XCTAssertEqual(try kinds(fronted), Array(before.dropFirst()) + [before[0]])
        // Back again, the file is as it was.
        let (back, b) = try Arranging.arrange(.sendToBack, a, in: try SceneFile(text: fronted)).get()
        XCTAssertEqual(b, ["shape[0]"])
        XCTAssertEqual(try made(back, on: fronted), original)

        // Forward, two together: each passes the one after it that is not selected.
        let (forward, c) = try Arranging.arrange(.bringForward, ["shape[6]", "shape[5]"], in: file).get()
        XCTAssertEqual(c, ["shape[6]", "shape[7]"])
        let forwarded = try made(forward, on: original)
        XCTAssertEqual(try SceneFile(text: forwarded).value(at: "shape[5].kind") as? String, "window")
        XCTAssertEqual(try SceneFile(text: forwarded).value(at: "shape[7].id") as? String, "mac")

        // The first entry cannot go further back: nothing changes.
        let (backward, d) = try Arranging.arrange(.sendBackward, ["shape[0]"], in: file).get()
        XCTAssertEqual(d, ["shape[0]"])
        XCTAssertEqual(try made(backward, on: original), original)
    }

    // MARK: snapping

    func testADragSnapsToTheFrameAndToOtherThingsButNotToItsOwn() throws {
        let layout = try scene(original).layout(at: 3)
        let mac = try XCTUnwrap(layout.index(of: "shape[6]"))
        let box = Selection.bounds(layout.items[mac].outline!)   // 130 … 990 across, 220 … 820 down
        // The frame's lines alone, with everything in the scene dragged.
        let frame = Snapping.lines(in: layout, except: Array(layout.items.indices))
        XCTAssertEqual(frame.xs, [0, 960, 1920])
        XCTAssertEqual(frame.ys, [0, 540, 1080])

        // Its left edge brought within reach of the frame's left edge goes onto it.
        let s = Snapping.move(box, dx: -127, dy: 41, to: frame, reach: 6)
        XCTAssertEqual(s.dx, -130)
        XCTAssertEqual(s.dy, 41)
        XCTAssertEqual(s.guides, [Snapping.Guide(.x, 0)])
        // Its center onto the frame's center line, the nearer of two that are in reach.
        let c = Snapping.move(box, dx: 398, dy: -222, to: frame, reach: 6)
        XCTAssertEqual(c.dx, 400)
        XCTAssertEqual(c.dy, -220)
        XCTAssertEqual(c.guides, [Snapping.Guide(.x, 960), Snapping.Guide(.y, 0)])
        // Out of reach, the move is as given.
        let free = Snapping.move(box, dx: 40, dy: 37, to: frame, reach: 6)
        XCTAssertEqual(free.dx, 40)
        XCTAssertEqual(free.dy, 37)
        XCTAssertTrue(free.guides.isEmpty)
        // A sizing handle snaps as a point.
        let p = Snapping.point(x: 1917, y: 541, to: frame, reach: 6)
        XCTAssertEqual(p.x, 1920)
        XCTAssertEqual(p.y, 540)
        XCTAssertEqual(p.guides, [Snapping.Guide(.x, 1920), Snapping.Guide(.y, 540)])

        // Other things' edges and centers are lines: three on each axis for each thing drawn but the one dragged.
        let drawn = layout.items.indices.filter { layout.items[$0].drawn && layout.items[$0].outline != nil }
        XCTAssertEqual(Snapping.lines(in: layout, except: [mac]).xs.count, 3 + 3 * (drawn.count - 1))
        // A piece of the cable snaps to its neighbors, not to the cable's box, which holds it.
        let piece = try XCTUnwrap(layout.index(of: "shape[3]"))
        XCTAssertEqual(Snapping.lines(in: layout, except: [piece]).xs.count, 3 + 3 * (drawn.count - 2))
        // Dragging the cable, nothing inside it is snapped to: not its six pieces.
        let cable = try XCTUnwrap(layout.index(of: "group.cable"))
        XCTAssertEqual(Snapping.lines(in: layout, except: [cable]).ys.count, 3 + 3 * (drawn.count - 7))
        // Nor, dragging the phone, the cast member's own shapes.
        let phone = try XCTUnwrap(layout.index(of: "shape[13]"))
        let inPhone = layout.items.indices.filter { layout.items[$0].use == phone && layout.items[$0].drawn }
        XCTAssertFalse(inPhone.isEmpty)
        XCTAssertEqual(Snapping.lines(in: layout, except: [phone]).ys.count, 3 + 3 * (drawn.count - 1 - inPhone.count))
    }
}
