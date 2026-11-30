import LivenKit
import XCTest
@testable import LivenAppCore

/// The app's rules for a thing an `each` copies and for a value written as a formula: copies are picked and selected
/// as the one thing the file writes, a drag that would move one copy or overwrite a formula is refused, the timeline
/// folds a thing's copies under its written row, a formula is typed as text, and a rename carries a copy's name.
final class CopiesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let url = URL(fileURLWithPath: "/tmp/copies-scene.toml")
    let head = "size = [800, 800]\nend = 4\n\n"

    /// A ring of 16 sparks, the written shape at `shape[1]`, over a backdrop at `shape[0]`.
    var ring: String {
        head + """
        [[shape]]
        kind = "rect"
        color = "ink"
        size = [800, 800]
        at = [400, 400]

        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        size = 20
        each = 16
        at = "= [400, 400] + polar(300, turn(i / n))"
        appear = { at = "= i * 0.1", dur = 0.2 }
        """
    }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
    }

    func refusal<T>(_ result: Result<T, Placing.Refusal>, line: UInt = #line) -> String {
        guard case .failure(let r) = result else { XCTFail("not refused", line: line); return "" }
        return r.message
    }

    // MARK: - Selection

    func testSelectingACopiedShapeSelectsEveryCopy() throws {
        let layout = try scene(ring).layout(at: 3)
        XCTAssertEqual(Selection(["shape[1]"]).indices(in: layout).count, 16)
        XCTAssertEqual(Selection(["shape[0]", "shape[1]"]).indices(in: layout).count, 17)
        // A click on the seventh copy, at its own place, selects the shape the file writes.
        let seventh = try XCTUnwrap(layout.items[layout.indices(of: "shape[1]")[6]].outline)
        var s = Selection()
        s.click(x: seventh.x, y: seventh.y, shift: false, in: layout)
        XCTAssertEqual(s.addresses, ["shape[1]"])
    }

    // MARK: - Refusals

    func testADragOnACopiedThingIsRefused() throws {
        let text = ring
        let layout = try scene(text).layout(at: 3)
        let file = try SceneFile(text: text)
        let message = "`shape[1]` is drawn 16 times by its `each`: a drag would move one copy, so change its values in the Property Inspector, where an edit changes every copy"
        XCTAssertEqual(refusal(Placing.edit(.move(dx: 10, dy: 0), of: ["shape[1]"], in: layout, file: file)), message)
        XCTAssertNil(Placing.refusal("shape[0]", in: layout))

        // Inside a repeated group, the group's `each` is named.
        let grouped = head + "[group.ring]\nat = \"= [200 + 400 * i, 400]\"\neach = 3\n\n[[shape]]\nkind = \"disc\"\nin = \"ring\"\ncolor = \"blue\"\nsize = 20\nat = [0, 0]\n"
        XCTAssertEqual(Placing.refusal("shape[0]", in: try scene(grouped).layout(at: 1))?.message,
                       "`shape[0]` is in `group.ring`, which its `each` draws 3 times: a drag would move one copy, so change its values in the Property Inspector, where an edit changes every copy")

        // A copied path has no points to edit, for the same reason.
        let paths = head + "[[shape]]\nkind = \"path\"\nd = \"M 0 0 L 40 0 L 40 40 Z\"\ncolor = \"blue\"\nsize = [40, 40]\neach = 2\nat = \"= [200 + 200 * i, 400]\"\n"
        let s = try scene(paths)
        XCTAssertEqual(PointEditing.refusal("shape[0]", in: s, layout: s.layout(at: 1), file: try SceneFile(text: paths), at: 1)?.message,
                       "`shape[0]` is drawn 2 times by its `each`: a drag would move one copy, so change its values in the Property Inspector, where an edit changes every copy")
    }

    func testAKeyWrittenAsAFormulaIsNotOverwritten() throws {
        let whole = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = \"= polar(100, 45) + [400, 400]\"\n"
        XCTAssertThrowsError(try Placing.free("shape[0].at", try SceneFile(text: whole))) { error in
            XCTAssertEqual("\(error)", "`shape[0].at` is the formula `= polar(100, 45) + [400, 400]`: change it in the Property Inspector, where it is edited as text")
        }
        let element = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [\"= 10 * 40\", 400]\n"
        XCTAssertThrowsError(try Placing.free("shape[0].at", try SceneFile(text: element))) { error in
            XCTAssertEqual("\(error)", "`shape[0].at` is the formula `= 10 * 40`: change it in the Property Inspector, where it is edited as text")
        }
        let file = try SceneFile(text: whole)
        XCTAssertTrue(refusal(Placing.edit(.move(dx: 5, dy: 0), of: ["shape[0]"], in: try scene(whole).layout(at: 1), file: file)).contains("is the formula"))
        XCTAssertNoThrow(try Placing.free("shape[0].size", file))

        // A timeline drag of a bar whose `at` is a formula.
        let timed = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [400, 400]\nappear = { at = \"= 0.5 + 0.5\", dur = 0.2 }\n"
        let bar = try XCTUnwrap(TimelineRows.make(try scene(timed).schedule, file: try SceneFile(text: timed))[0].bars.first)
        XCTAssertEqual(refusal(TimelineDragging.move(.act(thing: "shape[0]", act: "appear", entry: nil), bar: bar, by: 0.5, in: try SceneFile(text: timed))),
                       "`shape[0].appear.at` is the formula `= 0.5 + 0.5`: change it in the Property Inspector, where it is edited as text")
    }

    func testABeatWrittenAsAFormulaDoesNotMoveOnTheRuler() throws {
        let text = head + "[beats]\nintro = 1\nsnap = \"= intro + 2\"\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [400, 400]\n"
        let file = try SceneFile(text: text)
        XCTAssertEqual(refusal(TimelineBeats.move("snap", to: 2.5, in: file)), "`beats.snap` is the formula `= intro + 2`: change it in the text")
        XCTAssertEqual(refusal(TimelineParts.nudge(.beat("snap"), by: 0.1, rows: [], in: file)), "`beats.snap` is the formula `= intro + 2`: change it in the text")
        var moved = file
        try TimelineBeats.move("intro", to: 1.25, in: file).get().make(&moved)
        XCTAssertEqual(moved.value(at: "beats.intro") as? Double, 1.25)
    }

    // MARK: - The timeline

    func testATimelineFoldsAThingsCopiesUnderItsWrittenRow() throws {
        let text = ring
        let s = try scene(text)
        let rows = TimelineRows.make(s.schedule, file: try SceneFile(text: text))
        XCTAssertEqual(rows.count, 1 + 1 + 16)
        let written = rows[1]
        XCTAssertEqual(written.address, "shape[1]")
        XCTAssertEqual(written.name, "spark")
        XCTAssertTrue(written.opens)
        XCTAssertNil(written.copy)
        let copies = Array(rows[2...])
        XCTAssertEqual(copies.map(\.name), (1...16).map { "spark-\($0)" })
        XCTAssertEqual(copies.map(\.copy), (0..<16).map { $0 })
        XCTAssertTrue(copies.allSatisfy { $0.address == "shape[1]" && $0.depth == 1 })
        XCTAssertEqual(written.bars, copies[0].bars, "the written row draws copy 0's bars")
        XCTAssertNotEqual(copies[0].bars, copies[15].bars, "each copy draws its own")
        XCTAssertEqual(written.arrives, copies.map(\.arrives).min())
        XCTAssertEqual(written.leaves, copies.map(\.leaves).max())
        XCTAssertEqual(TimelineRows.foldedAtFirst(rows), ["shape[1]"])
        XCTAssertEqual(TimelineRows.visible(rows, closed: TimelineRows.foldedAtFirst(rows)).count, 2)
        // A copy's row does not move in the draw order.
        XCTAssertEqual(refusal(TimelineReordering.move(copies[3], to: .before("shape[0]"), rows: rows, in: try SceneFile(text: text))),
                       "a copy stands where its written shape does: drag the written shape's row")
        XCTAssertNil(TimelineReordering.place(of: copies[3], at: 0, in: rows))

        // A copy with no `id` is numbered.
        let plain = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\neach = 2\nat = \"= [200 + 200 * i, 400]\"\n"
        let unnamed = TimelineRows.make(try scene(plain).schedule, file: try SceneFile(text: plain))
        XCTAssertEqual(unnamed.map(\.name), ["disc", "disc #1", "disc #2"])
    }

    func testTheFireworksCastMemberFoldsBothRings() throws {
        let examples = package.appendingPathComponent("Examples")
        let castMember = examples.appendingPathComponent("props/firework.toml")
        let s = try loadDrawing(castMember: castMember, scene: examples.appendingPathComponent("fireworks.liven"), use: "shape[0]")
        let rows = TimelineRows.make(s.schedule, file: try SceneFile(contentsOf: castMember))
        XCTAssertEqual(rows.count, 2 + 1 + 16 + 1 + 8)
        let outer = try XCTUnwrap(rows.firstIndex { $0.name == "outer-spark" })
        XCTAssertEqual(rows[outer].address, "shape[2]")
        XCTAssertEqual(rows[(outer + 1)...(outer + 16)].map(\.name), (1...16).map { "outer-spark-\($0)" })
        XCTAssertEqual(rows[(outer + 1)...(outer + 16)].map(\.copy), (0..<16).map { $0 })
        XCTAssertEqual(rows[outer + 17].name, "inner-spark")
        XCTAssertEqual(TimelineRows.foldedAtFirst(rows), ["shape[2]", "shape[3]"])
    }

    func testAGroupsCopiesShowItsChildrenOnce() throws {
        let text = head + "[group.ring]\nat = \"= [200 + 400 * i, 400]\"\neach = 2\n\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\nin = \"ring\"\ncolor = \"blue\"\nsize = 20\nat = [0, 0]\n"
        let rows = TimelineRows.make(try scene(text).schedule, file: try SceneFile(text: text))
        XCTAssertEqual(rows.map(\.name), ["ring", "ring-1", "ring-2", "dot"])
        XCTAssertEqual(rows.map(\.depth), [0, 1, 1, 1])
        XCTAssertEqual(TimelineRows.foldedAtFirst(rows), ["group.ring"])
    }

    // MARK: - Formulas typed as text

    func testAFormulaIsTypedAsText() throws {
        guard case .failure(let broken) = FieldValue.typedExpression("= polar(3, 4") else { return XCTFail("not refused") }
        XCTAssertEqual(broken.message, "`= polar(3, 4` is not a formula: `)` at offset 12", "the offset is the string's end, where the `)` is missing")
        XCTAssertEqual(try FieldValue.typedExpression(" = polar(3, 4) ").get() as? String, "= polar(3, 4)")
        XCTAssertEqual(try FieldValue.typedExpression("12").get() as? Int, 12)
        XCTAssertEqual(try FieldValue.typedExpression("2.5").get() as? Double, 2.5)
        XCTAssertNotNil(refusal(FieldValue.typedExpression("twelve")))

        XCTAssertEqual(FieldValue.expression("= i * 40"), "= i * 40")
        XCTAssertEqual(FieldValue.expression([0, "= i * 40"]), "= i * 40")
        XCTAssertNil(FieldValue.expression("== 4"))
        XCTAssertNil(FieldValue.expression(12))

        // One element written, the other as it was.
        let text = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [100, 400]\n"
        var file = try SceneFile(text: text)
        try FieldValue.setExpression("at", named: "Move", to: "= 40 * 3", of: "shape[0]", element: 0).make(&file)
        XCTAssertEqual(file.text, text.replacingOccurrences(of: "at = [100, 400]", with: "at = [\"= 40 * 3\", 400]"))
        XCTAssertEqual(try scene(file.text).layout(at: 1).items[0].outline?.x, 120)
    }

    func testTheInspectorFindsTheFormulaThatHoldsAMeasure() throws {
        let whole = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = \"= [100, 200] * 2\"\ntilt = \"= 15 * 2\"\n"
        let layout = try scene(whole).layout(at: 1), file = try SceneFile(text: whole)
        let x = try XCTUnwrap(Measuring.expression(.x, of: "shape[0]", in: layout, file: file))
        XCTAssertEqual(x.text, "= [100, 200] * 2")
        XCTAssertEqual(x.key, "shape[0].at")
        XCTAssertNil(x.element, "a whole-point formula is written whole from either field")
        XCTAssertEqual(Measuring.expression(.y, of: "shape[0]", in: layout, file: file)?.text, "= [100, 200] * 2")
        XCTAssertEqual(Measuring.expression(.angle, of: "shape[0]", in: layout, file: file)?.key, "shape[0].tilt")
        XCTAssertNil(Measuring.expression(.width, of: "shape[0]", in: layout, file: file))

        let element = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [\"= 10 * 40\", 300]\n"
        let l2 = try scene(element).layout(at: 1), f2 = try SceneFile(text: element)
        XCTAssertEqual(Measuring.expression(.x, of: "shape[0]", in: l2, file: f2)?.element, 0)
        XCTAssertNil(Measuring.expression(.y, of: "shape[0]", in: l2, file: f2))
    }

    // MARK: - Renaming

    func testARenameCarriesACopysName() throws {
        let text = head + """
        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        size = 20
        each = 4
        at = "= [100 + 100 * i, 400]"

        [[shape]]
        kind = "rect"
        color = "ink"
        size = [10, 10]
        at = [400, 400]
        clip = "spark-3"
        """
        var file = try SceneFile(text: text)
        try Renaming.rename("shape[0]", to: "ember", in: file).make(&file)
        XCTAssertEqual(file.value(at: "shape[0].id") as? String, "ember")
        XCTAssertEqual(file.value(at: "shape[1].clip") as? String, "ember-3")
        XCTAssertNoThrow(try scene(file.text))
    }

    func testAnActFieldTakesAFormulaAsText() throws {
        let to = try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "to" })
        let at = try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "at" })
        XCTAssertEqual(try Acting.value("= fall(outer)", for: to) as? String, "= fall(outer)")
        let pair = try XCTUnwrap(try Acting.value("= i * 40, 0", for: to) as? [Any])
        XCTAssertEqual(pair.first as? String, "= i * 40")
        XCTAssertEqual(pair.last as? Int, 0)
        XCTAssertEqual(try Acting.value("= intro + i * 0.1", for: at) as? String, "= intro + i * 0.1")
        XCTAssertThrowsError(try Acting.value("= polar(3, 4", for: to)) { XCTAssertTrue($0 is Placing.Refusal) }
        // a pair of plain numbers reads as it always has
        XCTAssertEqual((try Acting.value("10 20", for: to) as? [Any])?.count, 2)
    }
}
