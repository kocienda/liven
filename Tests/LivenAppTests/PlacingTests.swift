import LivenAppCore
import LivenKit
import XCTest

/// What a drag writes, over `Examples/chirp.toml` at 3 s, when everything in it stands still: each gesture's edit is
/// made on the text, the text is drawn again, and the thing is found where the gesture put it, with nothing in the
/// file changed but the values the gesture names.
final class PlacingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/chirp.toml") }
    var original: String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }

    func layout(_ text: String, at t: Double = 3) throws -> SceneLayout {
        try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene).layout(at: t)
    }

    /// The text a gesture on `addresses` leaves, made on `text` as the canvas makes it.
    func after(_ g: Gesture, _ addresses: [SceneFile.Address], on text: String, at t: Double = 3) throws -> String {
        var file = try SceneFile(text: text)
        let edit = try Placing.edit(g, of: addresses, in: try layout(text, at: t), file: file).get()
        try edit.make(&file)
        return file.text
    }

    /// The lines of `b` that differ from `a`'s, which must line up one for one.
    func changed(_ a: String, _ b: String) -> [String] {
        let x = a.components(separatedBy: "\n"), y = b.components(separatedBy: "\n")
        XCTAssertEqual(x.count, y.count)
        return zip(x, y).filter { $0 != $1 }.map { $1 }
    }

    func outline(_ a: SceneFile.Address, in text: String) throws -> SceneLayout.Outline {
        let l = try layout(text)
        return try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: a))].outline)
    }

    func assertNear(_ a: SceneLayout.Outline, _ b: SceneLayout.Outline, within e: Double = 0.51, file: StaticString = #filePath, line: UInt = #line) {
        for (x, y) in [(a.x, b.x), (a.y, b.y), (a.w, b.w), (a.h, b.h), (a.tilt, b.tilt)] {
            XCTAssertEqual(x, y, accuracy: e, "\(a) is not \(b)", file: file, line: line)
        }
    }

    // MARK: moving

    func testAMoveWritesAtWholeAndNothingElse() throws {
        let text = try after(.move(dx: 40.4, dy: -20.2), ["shape[6]"], on: original)
        XCTAssertEqual(changed(original, text), ["at = [600, 500]"])
    }

    func testAChildOfAGroupIsWrittenInTheGroupsSpaceAndNeverOnItsTemplate() throws {
        let text = try after(.move(dx: 10, dy: 5), ["shape[3]"], on: original)
        XCTAssertEqual(changed(original, text), ["at = [-160, 105]"])
        XCTAssertTrue(text.contains("[template.cable]\nin = \"cable\"\nkind = \"rect\""))

        // In a group turned a quarter and drawn twice the size, a move across the frame is a smaller one up the group.
        let turned = original.replacingOccurrences(of: "[group.cable]\nat = [1400, 862]\n", with: "[group.cable]\nat = [1400, 862]\ntilt = 90\nscale = 2\n")
        let before = try outline("shape[3]", in: turned)
        let moved = try after(.move(dx: 20, dy: 0), ["shape[3]"], on: turned)
        XCTAssertEqual(changed(turned, moved), ["at = [-170, 90]"])
        var want = before
        want.x += 20
        assertNear(try outline("shape[3]", in: moved), want)
    }

    func testAGroupAndACastMembersUseMoveByTheirAt() throws {
        let cable = try after(.move(dx: -100, dy: 3), ["group.cable"], on: original)
        XCTAssertEqual(changed(original, cable), ["at = [1300, 865]"])
        let phone = try after(.move(dx: 0, dy: -50), ["shape[13]"], on: original)
        XCTAssertEqual(changed(original, phone), ["at = [1400, 450]"])
        // Several selected things move together, in one edit.
        let both = try after(.move(dx: 5, dy: 5), ["group.cable", "shape[6]"], on: original)
        XCTAssertEqual(changed(original, both), ["at = [1405, 867]", "at = [565, 525]"])
    }

    func testAThingPlacedOnAPartIsWrittenAsItsOffset() throws {
        // The terminal stands on the MacBook's screen with no `at`: a move gives it one, the offset from the screen.
        let before = try outline("group.terminal", in: original)
        let text = try after(.move(dx: 30, dy: -12), ["group.terminal"], on: original)
        XCTAssertTrue(text.contains("[group.terminal]\non = \"mac.screen\"\nat = [30, -12]\n"), text)
        var want = before
        want.x += 30
        want.y -= 12
        assertNear(try outline("group.terminal", in: text), want)
        // Moved again, the offset is added to.
        XCTAssertTrue(try after(.move(dx: 1, dy: 1), ["group.terminal"], on: text).contains("at = [31, -11]"))
    }

    func testAShapePlacedByItsCornerKeepsItsCorner() throws {
        let cornered = original.replacingOccurrences(of: "at = [560, 520]\nsize = [860, 600]", with: "corner = [130, 220]\nsize = [860, 600]")
        let moved = try after(.move(dx: 10, dy: 0), ["shape[6]"], on: cornered)
        XCTAssertEqual(changed(cornered, moved), ["corner = [140, 220]"])
        // Sized from the right, its left edge stays and so does its corner.
        let o = try outline("shape[6]", in: cornered)
        let grown = Handle.right.resize(o, to: o.x + o.w / 2 + 100, o.y, keepAspect: false)
        let sized = try after(.size(grown), ["shape[6]"], on: cornered)
        XCTAssertEqual(changed(cornered, sized), ["size = [960, 600]"])
        // From the top left, the corner goes with the handle.
        let up = Handle.topLeft.resize(o, to: o.x - o.w / 2 - 40, o.y - o.h / 2 - 20, keepAspect: false)
        XCTAssertEqual(changed(cornered, try after(.size(up), ["shape[6]"], on: cornered)), ["corner = [90, 200]", "size = [900, 620]"])
    }

    // MARK: sizing

    func testASizeIsWrittenInTheFormTheShapeHas() throws {
        let o = try outline("shape[6]", in: original)
        let grown = Handle.right.resize(o, to: o.x + o.w / 2 + 100, o.y, keepAspect: false)
        let text = try after(.size(grown), ["shape[6]"], on: original)
        XCTAssertEqual(changed(original, text), ["at = [610, 520]", "size = [960, 600]"])
        assertNear(try outline("shape[6]", in: text), grown)
        XCTAssertFalse(Placing.keepsAspect("shape[6]", in: try layout(original), file: try SceneFile(text: original)))

        // A size of one number stays one number, and keeps the shape's proportions whatever the handle.
        let one = original.replacingOccurrences(of: "size = [860, 600]", with: "size = 860")
        let file = try SceneFile(text: one)
        XCTAssertTrue(Placing.keepsAspect("shape[6]", in: try layout(one), file: file))
        let p = try outline("shape[6]", in: one)
        let wider = Handle.right.resize(p, to: p.x + p.w / 2 + 86, p.y, keepAspect: true)
        XCTAssertEqual(changed(one, try after(.size(wider), ["shape[6]"], on: one)), ["at = [603, 520]", "size = 946"])
    }

    func testAGroupIsSizedByItsScaleAboutWhatItDraws() throws {
        let o = try outline("group.cable", in: original)
        XCTAssertTrue(Placing.keepsAspect("group.cable", in: try layout(original), file: try SceneFile(text: original)))
        // The bottom right corner dragged out to double the size: the top left of what it draws stays put.
        let grown = Handle.bottomRight.resize(o, to: o.x + 1.5 * o.w, o.y + 1.5 * o.h, keepAspect: true)
        XCTAssertEqual(grown.w, o.w * 2, accuracy: 0.001)
        let text = try after(.size(grown), ["group.cable"], on: original)
        XCTAssertTrue(text.contains("[group.cable]\nat = [1860, 999]\nfly = { land = \"plug\", from = [0, 420], flight = 0.5 }\nscale = 2\n"), text)
        assertNear(try outline("group.cable", in: text), grown, within: 1)
    }

    /// A scene using the cast member `bar`, 240 tall as written, at `size = 120`, in a folder of its own; its text and
    /// where it is.
    static func sizedUse() throws -> (text: String, url: URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-sized-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try "height = 240\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [120, 240]\n"
            .write(to: folder.appendingPathComponent("props/bar.toml"), atomically: true, encoding: .utf8)
        let text = "size = [800, 800]\n\n[[shape]]\nprop = \"bar\"\nat = [400, 400]\nsize = 120\n"
        return (text, folder.appendingPathComponent("scene.toml"))
    }

    func testResizingASizedUseWritesItsSize() throws {
        let (text, scene) = try Self.sizedUse()
        defer { try? FileManager.default.removeItem(at: scene.deletingLastPathComponent()) }
        func layout(_ text: String) throws -> SceneLayout { try XCTUnwrap(try loadDrawing(text: text, at: scene) as? Scene).layout(at: 0) }
        let l = try layout(text)
        let o = try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: "shape[0]"))].outline)
        XCTAssertEqual(o.h, 120, accuracy: 0.5)
        let grown = Handle.bottomRight.resize(o, to: o.x + 1.5 * o.w, o.y + 1.5 * o.h, keepAspect: true)
        var file = try SceneFile(text: text)
        try Placing.edit(.size(grown), of: ["shape[0]"], in: l, file: file).get().make(&file)
        XCTAssertTrue(file.text.contains("size = 240\n"), file.text)
        XCTAssertFalse(file.text.contains("scale"), file.text)
        let after = try layout(file.text)
        XCTAssertEqual(try XCTUnwrap(after.items[try XCTUnwrap(after.index(of: "shape[0]"))].outline).h, 240, accuracy: 0.5)
    }

    // MARK: lines

    static let lined = "size = [800, 800]\n\n[[shape]]\nkind = \"line\"\nfrom = [100, 100]\nto = [300, 200]\nstroke = \"ink\"\n"

    func testMovingALineMovesItsEnds() throws {
        let text = try after(.move(dx: 10.4, dy: -20), ["shape[0]"], on: Self.lined, at: 0)
        XCTAssertEqual(changed(Self.lined, text), ["from = [110, 80]", "to = [310, 180]"])
        // In a group drawn twice the size, a move is half as far in its space.
        let grouped = "size = [800, 800]\n\n[group.g]\nat = [0, 0]\nscale = 2\n\n[[shape]]\nkind = \"line\"\nin = \"g\"\nfrom = [100, 100]\nto = [300, 200]\n"
        XCTAssertEqual(changed(grouped, try after(.move(dx: 20, dy: 40), ["shape[0]"], on: grouped, at: 0)), ["from = [110, 120]", "to = [310, 220]"])
    }

    func testResizingALineIsRefused() throws {
        let l = try layout(Self.lined, at: 0)
        let o = try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: "shape[0]"))].outline)
        let file = try SceneFile(text: Self.lined)
        let want = "`shape[0]` is a line placed by `from` and `to`: change them in the Property Inspector"
        for g in [Gesture.size(Handle.right.resize(o, to: o.x + o.w, o.y, keepAspect: false)), .turn(by: 15)] {
            switch Placing.edit(g, of: ["shape[0]"], in: l, file: file) {
            case .success: XCTFail("\(g) was not refused")
            case .failure(let r): XCTAssertEqual(r.message, want)
            }
        }
        XCTAssertNil(Measuring.reading(of: "shape[0]", in: l, file: file))
    }

    // MARK: turning

    func testATurnWritesTiltOnTheShapeWhereItsTemplateGivesOne() throws {
        let tilted = original.replacingOccurrences(of: "[template.cable]\nin = \"cable\"\n", with: "[template.cable]\nin = \"cable\"\ntilt = 5\n")
        let text = try after(.turn(by: 10), ["shape[1]"], on: tilted)
        XCTAssertTrue(text.contains("size = [76, 16]\ntilt = 15\n"), text)
        XCTAssertTrue(text.contains("[template.cable]\nin = \"cable\"\ntilt = 5\n"))
        XCTAssertEqual(try outline("shape[1]", in: text).tilt, 15)
    }

    func testAGroupTurnsAboutWhatItDraws() throws {
        let before = try outline("group.cable", in: original)
        let text = try after(.turn(by: 30), ["group.cable"], on: original)
        let after = try outline("group.cable", in: text)
        XCTAssertEqual(after.tilt, 30)
        XCTAssertEqual(after.x, before.x, accuracy: 1)
        XCTAssertEqual(after.y, before.y, accuracy: 1)
    }

    func testTheTiltHandleTurnsInWholeDegreesOrStepsOfFifteen() {
        let o = SceneLayout.Outline(x: 100, y: 100, w: 40, h: 40, tilt: 0)
        // Straight up is no turn; to the right is a quarter turn clockwise.
        XCTAssertEqual(Handle.turn(o, to: 100, 0, steps: false), 0)
        XCTAssertEqual(Handle.turn(o, to: 200, 100, steps: false), 90)
        XCTAssertEqual(Handle.turn(o, to: 200, 90, steps: false), 84)
        XCTAssertEqual(Handle.turn(o, to: 200, 90, steps: true), 90)
        // The shorter way round from a tilt near a half turn.
        let back = SceneLayout.Outline(x: 100, y: 100, w: 40, h: 40, tilt: 170)
        XCTAssertEqual(Handle.turn(back, to: 90, 200, steps: false), 16)
        // The tilt handle is found before the top edge's, above it.
        XCTAssertEqual(Handle.hit(x: 100, y: 60, on: o, radius: 6, lift: 20), .tilt)
        XCTAssertEqual(Handle.hit(x: 100, y: 80, on: o, radius: 6, lift: 20), .top)
        XCTAssertEqual(Handle.hit(x: 120, y: 120, on: o, radius: 6, lift: 20), .bottomRight)
        XCTAssertNil(Handle.hit(x: 100, y: 100, on: o, radius: 6, lift: 20))
    }

    // MARK: at the end of a move

    /// The MacBook with a move after which it stands somewhere else, larger and turned.
    var moving: String {
        original.replacingOccurrences(of: "at = [560, 520]\nsize = [860, 600]\n", with: "at = [560, 520]\nsize = [860, 600]\nmove = { at = 0.5, dur = 0.5, to = [700, 500], size = [430, 300], tilt = 10 }\n")
    }

    func testAShapeAtTheEndOfAMoveWritesTheMove() throws {
        let text = try after(.move(dx: 10, dy: 10), ["shape[6]"], on: moving)
        XCTAssertEqual(changed(moving, text), ["move = { at = 0.5, dur = 0.5, to = [710, 510], size = [430, 300], tilt = 10 }"])
        let turned = try after(.turn(by: -4), ["shape[6]"], on: moving)
        XCTAssertEqual(changed(moving, turned), ["move = { at = 0.5, dur = 0.5, to = [700, 500], size = [430, 300], tilt = 6 }"])
        let o = try outline("shape[6]", in: moving)
        let grown = SceneLayout.Outline(x: o.x, y: o.y, w: o.w + 20, h: o.h + 10, tilt: o.tilt)
        XCTAssertEqual(changed(moving, try after(.size(grown), ["shape[6]"], on: moving)), ["move = { at = 0.5, dur = 0.5, to = [700, 500], size = [450, 310], tilt = 10 }"])

        // Before the move it stands at rest, and a move there writes `at`.
        XCTAssertEqual(changed(moving, try after(.move(dx: 1, dy: 0), ["shape[6]"], on: moving, at: 0.2)), ["at = [561, 520]"])
    }

    func testAShapeAtTheEndOfAMoveAlongAPathIsNotDraggedOffIt() throws {
        let along = original.replacingOccurrences(of: "at = [560, 520]\nsize = [860, 600]\n", with: "at = [560, 520]\nsize = [860, 600]\nmove = { at = 0.5, dur = 0.5, along = \"M 0 0 L 100 0\" }\n")
        let l = try layout(along)
        guard case .failure(let r) = Placing.edit(.move(dx: 1, dy: 1), of: ["shape[6]"], in: l, file: try SceneFile(text: along)) else { return XCTFail("dragged off its path") }
        XCTAssertEqual(r.message, "`shape[6]` stands at the end of a move along a path, which ends where the path does: move the path")
    }

    func testAThingAStateHoldsIsNotDraggedAndThePanesSayWhy() throws {
        let text = "size = [400, 300]\nend = 4\n\n[state.focus]\ncard = { at = [250, 120] }\n\n[[go]]\nto = \"focus\"\nat = 0.5\ndur = 0.5\n\n[[shape]]\nkind = \"rect\"\nid = \"card\"\nat = [100, 100]\nsize = [40, 20]\n"
        let l = try layout(text, at: 2)
        let why = "`shape[0]` stands where `go[0]` takes it, in the state `focus`: change `[state.focus]` in the text"
        guard case .failure(let r) = Placing.edit(.move(dx: 1, dy: 1), of: ["shape[0]"], in: l, file: try SceneFile(text: text)) else { return XCTFail("dragged what a state holds") }
        XCTAssertEqual(r.message, why)
        XCTAssertEqual(Measuring.held("shape[0]", in: l), why)
        XCTAssertNil(Measuring.reading(of: "shape[0]", in: l, file: try SceneFile(text: text)))
        // Before the go, it stands at rest and is dragged as ever.
        XCTAssertTrue(try after(.move(dx: 10, dy: 0), ["shape[0]"], on: text, at: 0.2).contains("at = [110, 100]"))
    }

    func testAPathBuiltFromOtherShapesIsNotDragged() throws {
        let operands = "\n[[shape]]\nkind = \"rect\"\nid = \"left-half\"\nat = [100, 100]\nsize = [50, 50]\nhide = true\n\n[[shape]]\nkind = \"rect\"\nid = \"right-half\"\nat = [140, 100]\nsize = [50, 50]\nhide = true\n"
        let built = original + operands + "\n[[shape]]\nkind = \"path\"\nop = \"union\"\nof = [\"left-half\", \"right-half\"]\n"
        let file = try SceneFile(text: built)
        let address = try XCTUnwrap(file.values["shape"] as? [Any]).count - 1
        guard case .failure(let r) = Placing.edit(.move(dx: 1, dy: 1), of: [SceneFile.Address([.key("shape"), .index(address)])], in: try layout(built), file: file) else { return XCTFail("dragged a boolean") }
        XCTAssertEqual(r.message, "`shape[\(address)]` is built by `op` from the shapes in its `of`, and stands where they do: move them")
    }

    func testAThingInMotionCanBeSelectedAndNotDragged() throws {
        let file = try SceneFile(text: moving)
        let l = try layout(moving, at: 0.75)
        guard case .failure(let r) = Placing.edit(.move(dx: 1, dy: 1), of: ["shape[6]"], in: l, file: file) else { return XCTFail("dragged in motion") }
        XCTAssertEqual(r.message, "`shape[6]` is in motion at this time: it can be dragged where it stands still")
        // The terminal is in no motion of its own; the phone in flight is.
        let early = try layout(original, at: 0.2)
        XCTAssertNotNil(Placing.refusal("shape[13]", in: early))
        XCTAssertNil(Placing.refusal("shape[6]", in: early))
        // A child of a group in flight is in motion with it.
        XCTAssertNotNil(Placing.refusal("shape[3]", in: try layout(original, at: 1.0)))
    }

    // MARK: a frame formula

    /// A drag on a measure a `frame` formula decides is refused unless the formula reads `pose`, which moves with
    /// what the drag writes.
    func testADragOnAMeasureAFormulaDecidesWithoutPoseIsRefused() throws {
        let head = "size = [1000, 1000]\nfps = 30\nend = 3\n\n[[shape]]\nkind = \"disc\"\nid = \"other\"\nat = [100, 100]\nsize = 50\n\n[[shape]]\nkind = \"disc\"\nid = \"me\"\nat = [500, 500]\nsize = 50\n"
        let reads = head + "frame = { at = \"= at('other')\" }\n"
        let file = try SceneFile(text: reads)
        guard case .failure(let r) = Placing.edit(.move(dx: 20, dy: 0), of: ["shape[1]"], in: try layout(reads, at: 1), file: file) else {
            return XCTFail("not refused")
        }
        XCTAssertEqual(r.message, "`shape[1]`'s place is the formula `frame.at = at('other')`, which does not read `pose`: change it in the Property Inspector")

        let posed = head + "frame = { at = \"= pose + [10, 0]\" }\n"
        let moved = try after(.move(dx: 20, dy: 0), ["shape[1]"], on: posed, at: 1)
        XCTAssertEqual(changed(posed, moved), ["at = [520, 500]"])

        let turning = head + "frame = { tilt = \"= t * 90\" }\n"
        guard case .failure(let t) = Placing.edit(.turn(by: 15), of: ["shape[1]"], in: try layout(turning, at: 1), file: try SceneFile(text: turning)) else {
            return XCTFail("not refused")
        }
        XCTAssertTrue(t.message.contains("tilt is the formula `frame.tilt = t * 90`"), t.message)
        // A formula on one measure leaves the others to the drag.
        XCTAssertNoThrow(try Placing.edit(.move(dx: 5, dy: 5), of: ["shape[1]"], in: try layout(turning, at: 1), file: try SceneFile(text: turning)).get())
    }
}
