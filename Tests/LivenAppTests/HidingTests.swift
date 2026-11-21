@testable import LivenAppCore
import LivenKit
import XCTest

/// The eye and the lock in the names column, over `Examples/chirp.toml`: what each click writes, what a locked thing
/// refuses on the canvas and the timeline, and what an export says it leaves out.
final class HidingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var chirpURL: URL { package.appendingPathComponent("Examples/chirp.toml") }

    private func chirp() throws -> SceneFile { try SceneFile(contentsOf: chirpURL) }

    private func scene(_ file: SceneFile) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: file.text, at: chirpURL) as? Scene)
    }

    /// The file after a click, and the undo step's name.
    private func click(_ key: Hiding.Key, _ address: SceneFile.Address, _ file: SceneFile) throws -> (SceneFile, String) {
        let edit = try Hiding.toggle(key, of: address, in: file).get()
        var after = file
        try edit.make(&after)
        return (after, edit.name)
    }

    private func setting(_ pairs: [(SceneFile.Address, String)]) throws -> SceneFile {
        var f = try chirp()
        for (address, key) in pairs { try f.set(true, at: SceneFile.Address(address.steps + [.key(key)])) }
        return f
    }

    // MARK: the clicks

    func testTheEyeHidesAndShowsAndTheLockLocksAndUnlocks() throws {
        let start = try chirp()
        let (hidden, hide) = try click(.hide, "shape[6]", start)
        XCTAssertEqual(hide, "Hide")
        XCTAssertEqual(hidden.value(at: "shape[6].hide") as? Bool, true)
        XCTAssertTrue(try XCTUnwrap(try scene(hidden).schedule.item(at: "shape[6]")).hidden)
        let (shown, show) = try click(.hide, "shape[6]", hidden)
        XCTAssertEqual(show, "Show")
        XCTAssertEqual(shown.text, start.text, "Show takes the key away and leaves the file as it was")

        let (locked, lock) = try click(.lock, "group.cable", start)
        XCTAssertEqual(lock, "Lock")
        XCTAssertEqual(locked.value(at: "group.cable.lock") as? Bool, true)
        let (unlocked, unlock) = try click(.lock, "group.cable", locked)
        XCTAssertEqual(unlock, "Unlock")
        XCTAssertEqual(unlocked.text, start.text)
    }

    func testAThingHiddenOrLockedByItsGroupIsShownOrUnlockedByTheGroup() throws {
        let f = try setting([("group.terminal", "hide"), ("group.cable", "lock")])
        let terminal = try scene(f).schedule.items.first { $0.parent == "group.terminal" }
        let child = try XCTUnwrap(terminal).address
        XCTAssertThrowsError(try Hiding.toggle(.hide, of: child, in: f).get()) { error in
            XCTAssertEqual("\(error)", "`\(child)` is hidden with `group.terminal`: show the group")
        }
        XCTAssertThrowsError(try Hiding.toggle(.lock, of: "shape[3]", in: f).get()) { error in
            XCTAssertEqual("\(error)", "`shape[3]` is locked with `group.cable`: unlock the group")
        }
        // The other key is the thing's own to write.
        XCTAssertNoThrow(try Hiding.toggle(.lock, of: child, in: f).get())
    }

    func testATemplatesHideIsAnsweredByTheThingsOwnFalse() throws {
        let text = """
        end = 1

        [template.ghost]
        kind = "rect"
        hide = true

        [[shape]]
        like = "ghost"
        at = [0, 0]
        size = [10, 10]

        """
        let start = try SceneFile(text: text)
        XCTAssertTrue(Hiding.says(.hide, "shape[0]", in: start))
        let (shown, show) = try click(.hide, "shape[0]", start)
        XCTAssertEqual(show, "Show")
        XCTAssertEqual(shown.value(at: "shape[0].hide") as? Bool, false)
        XCTAssertFalse(Hiding.says(.hide, "shape[0]", in: shown))
        let (hidden, hide) = try click(.hide, "shape[0]", shown)
        XCTAssertEqual(hide, "Hide")
        XCTAssertEqual(hidden.text, start.text)
    }

    // MARK: what a locked thing refuses

    func testTheRowsSayHiddenAndLockedAsTheirGroupsDo() throws {
        let f = try setting([("group.terminal", "lock"), ("shape[13]", "hide")])
        let rows = TimelineRows.make(try scene(f).schedule, file: f)
        let terminal = rows.filter { $0.address == "group.terminal" || $0.parent == "group.terminal" }
        XCTAssertGreaterThan(terminal.count, 1)
        XCTAssertTrue(terminal.allSatisfy(\.locked))
        XCTAssertEqual(rows.filter(\.hidden).map(\.caption), ["shape[13]"])
        XCTAssertEqual(rows.filter(\.locked).count, terminal.count)
    }

    func testTheTimelineDoesNotPickOrDragALockedThing() throws {
        let f = try setting([("group.terminal", "lock")])
        let rows = TimelineRows.make(try scene(f).schedule, file: f)
        let row = try XCTUnwrap(rows.first { $0.parent == "group.terminal" && !($0.bars + $0.gates).isEmpty })
        let bar = try XCTUnwrap((row.bars + row.gates).first)
        var selection = Selection(["shape[6]"]), part: TimelinePart? = .beat("plug")
        XCTAssertNotNil(TimelinePicking.row(row, shift: false, selection: &selection, part: &part))
        XCTAssertNotNil(TimelinePicking.bar(bar, on: row, selection: &selection, part: &part))
        XCTAssertEqual(selection, Selection(["shape[6]"]))
        XCTAssertEqual(part, .beat("plug"))
        // Its acts are not moved, by a drag of the body, of a dot, or by the arrows.
        let act = TimelinePart.of(bar, on: row)
        for result in [TimelineDragging.move(act, bar: bar, by: 0.1, in: f),
                       TimelineDragging.drag(act, bar: bar, dot: bar.dots[0], to: bar.start + 0.1, in: f),
                       TimelineParts.nudge(act, by: 0.1, rows: rows, in: f)] {
            XCTAssertThrowsError(try result.get()) { error in XCTAssertEqual("\(error)", "`\(row.address)` is locked: unlock it on the timeline to change it") }
        }
        // Unlocked, the same row is picked.
        let open = TimelineRows.make(try scene(try chirp()).schedule, file: try chirp()).first { $0.address == row.address }!
        XCTAssertNil(TimelinePicking.row(open, shift: false, selection: &selection, part: &part))
        XCTAssertEqual(selection.addresses, [row.address])
    }

    func testTheCanvasClicksThroughALockedThingAndDoesNotMoveIt() throws {
        let f = try setting([("group.cable", "lock"), ("shape[6]", "lock")])
        let layout = try scene(f).layout(at: 3)
        var s = Selection()
        s.click(x: 1230, y: 962, shift: false, in: layout)   // the cable's piece along the desk
        XCTAssertFalse(s.addresses.contains("group.cable"))
        s.click(x: 200, y: 780, shift: false, in: layout)    // the MacBook, left of the terminal
        XCTAssertFalse(s.addresses.contains("shape[6]"))
        s.select(in: CGRect(x: 0, y: 0, width: 4000, height: 4000), shift: false, in: layout)
        XCTAssertFalse(s.addresses.contains("group.cable"))
        XCTAssertFalse(s.addresses.contains("shape[6]"))
        XCTAssertTrue(s.addresses.contains("shape[13]"))
        // Selected before it was locked, it is neither dragged nor nudged, and has no handles.
        XCTAssertThrowsError(try Placing.edit(.move(dx: 10, dy: 0), of: ["shape[6]"], in: layout, file: f).get()) { error in
            XCTAssertEqual("\(error)", "`shape[6]` is locked: unlock it on the timeline to change it")
        }
        XCTAssertNotNil(Placing.refusal("shape[6]", in: layout))
        XCTAssertNil(Placing.refusal("shape[13]", in: layout))
        // Nor deleted or moved in the draw order, a thing in a locked group with it.
        XCTAssertEqual(Hiding.refusal(changing: ["shape[13]", "shape[6]"], in: f)?.message, "`shape[6]` is locked: unlock it on the timeline to change it")
        XCTAssertEqual(Hiding.refusal(changing: ["shape[3]"], in: f)?.message, "`shape[3]` is locked: unlock it on the timeline to change it")
        XCTAssertNil(Hiding.refusal(changing: ["shape[13]"], in: f))
    }

    // MARK: what an export leaves out

    func testAnExportSaysHowManyHiddenThingsItLeavesOut() throws {
        XCTAssertEqual(try scene(try chirp()).schedule.hiddenCount, 0)
        // A hidden group is one thing, however much is in it.
        let f = try setting([("group.terminal", "hide"), ("shape[13]", "hide")])
        XCTAssertEqual(try scene(f).schedule.hiddenCount, 2)
        XCTAssertNil(Hiding.exportNote(hidden: [0]))
        XCTAssertEqual(Hiding.exportNote(hidden: [1]), "1 hidden thing is left out.")
        XCTAssertEqual(Hiding.exportNote(hidden: [2]), "2 hidden things are left out.")
        XCTAssertNil(Hiding.exportNote(hidden: [0, 0]))
        XCTAssertEqual(Hiding.exportNote(hidden: [0, 2, 1]), "3 hidden things are left out, in 2 scenes.")
        XCTAssertEqual(Hiding.exportNote(hidden: [1, 0]), "1 hidden thing is left out, in 1 scene.")
    }

    func testAFolderExportCountsEachScenesHiddenThings() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("hiding-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let shape = "\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        try ("end = 1\n" + shape + "hide = true\n" + shape + shape + "hide = true\n").write(to: folder.appendingPathComponent("a.toml"), atomically: true, encoding: .utf8)
        try ("end = 1\n" + shape).write(to: folder.appendingPathComponent("b.toml"), atomically: true, encoding: .utf8)
        let export = try FolderExport(folder: folder, out: folder.appendingPathComponent("out"), what: .frames)
        XCTAssertEqual(export.jobs.map(\.scene.lastPathComponent), ["a.toml", "b.toml"])
        XCTAssertEqual(export.jobs.map(\.hidden), [2, 0])
        XCTAssertEqual(Hiding.exportNote(hidden: export.jobs.map(\.hidden)), "2 hidden things are left out, in 1 scene.")
    }
}
