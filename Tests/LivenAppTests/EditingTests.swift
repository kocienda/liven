import LivenAppCore
import LivenKit
import XCTest

/// The one path the app changes a scene by: edits, one guarded save, the change made again on a file somebody else
/// saved or dropped, and undo by the same save. Each is run on a copy of `Examples/chirp.toml`, before and after.
final class EditingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var folder: URL!
    var url: URL!
    var original: String!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-editing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/props"), to: folder.appendingPathComponent("props"))
        url = folder.appendingPathComponent("chirp.toml")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/chirp.toml"), to: url)
        // The app edits a file only in today's names: one in older names is saved upgraded, or closed, first.
        var (current, _) = try SceneFile.upgraded(contentsOf: url)
        try current.save()
        original = try String(contentsOf: url, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    var disk: String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }

    /// The MacBook moved, as a canvas drag writes it.
    func move(_ x: Int, _ y: Int) -> Edit {
        Edit("Move", needs: ["shape[6]"]) { try $0.set([x, y], at: "shape[6].at") }
    }

    /// The check the app makes before a save: the edited text draws.
    func draws(_ file: SceneFile) throws { _ = try SceneLoad.draw(file, with: OpenOptions()).get() }

    /// The lines of `a` and `b` that differ, which must line up one for one.
    func changedLines(_ a: String, _ b: String) -> [String] {
        let x = a.components(separatedBy: "\n"), y = b.components(separatedBy: "\n")
        XCTAssertEqual(x.count, y.count)
        return zip(x, y).filter { $0 != $1 }.map { $1 }
    }

    func testAChangeIsSavedAtOnceChangingOneValueAndNothingElse() throws {
        let held = try SceneFile(contentsOf: url)
        guard case .saved(let file, let step) = Editing.perform(move(600, 520), on: held, check: draws) else { return XCTFail("not saved") }
        XCTAssertEqual(disk, file.text)
        XCTAssertEqual(changedLines(original, disk), ["at = [600, 520]"])
        XCTAssertEqual(step, UndoStep(name: "Move", before: original, after: disk))
        // The file held after the save is the one a next change is guarded by.
        guard case .saved = Editing.perform(move(610, 520), on: file, check: draws) else { return XCTFail("the next change was not saved") }
        XCTAssertEqual(changedLines(original, disk), ["at = [610, 520]"])
    }

    func testADragIsDrawnFromTheEditedTextWithoutSaving() throws {
        let held = try SceneFile(contentsOf: url)
        let edited = try Editing.preview(move(600, 520), on: held)
        XCTAssertEqual(disk, original)
        let drawn = try SceneLoad.draw(edited, with: OpenOptions()).get()
        let layout = try XCTUnwrap(drawn.drawing as? Scene).layout(at: 3)
        let mac = try XCTUnwrap(layout.index(of: "shape[6]"))
        XCTAssertEqual(layout.items[mac].outline?.x, 600)
        // The phone's cast member is found beside the file the text is drawn as.
        XCTAssertEqual(layout.items[layout.index(of: "shape[13]")!].kind, .castMember(group: "phone", castMember: "phone"))
    }

    func testAChangeThatSetsWhatIsThereOrDoesNotDrawSavesNothing() throws {
        let held = try SceneFile(contentsOf: url)
        guard case .unchanged = Editing.perform(move(560, 520), on: held, check: draws) else { return XCTFail("not unchanged") }
        let broken = Edit("Kind", needs: ["shape[6]"]) { try $0.set("teapot", at: "shape[6].kind") }
        guard case .refused(let why) = Editing.perform(broken, on: held, check: draws) else { return XCTFail("not refused") }
        XCTAssertTrue(why.contains("teapot"), why)
        XCTAssertEqual(disk, original)
    }

    func testAnUndoGivesTheOriginalBytesBackAndARedoTheChange() throws {
        let held = try SceneFile(contentsOf: url)
        guard case .saved(let moved, let step) = Editing.perform(move(600, 520), on: held, check: draws) else { return XCTFail("not saved") }
        let after = disk
        guard case .saved(let undone, let redo) = Editing.undo(step, on: moved, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try Data(contentsOf: url), Data(original.utf8))
        XCTAssertEqual(redo, step.reversed)
        guard case .saved(_, let again) = Editing.undo(redo, on: undone, check: draws) else { return XCTFail("not redone") }
        XCTAssertEqual(disk, after)
        XCTAssertEqual(again, step)
    }

    func testAChangeToAFileSomebodyElseSavedIsMadeAgainOnWhatIsThere() throws {
        let held = try SceneFile(contentsOf: url)
        let theirs = original.replacingOccurrences(of: "end = 6.9", with: "end = 7.5")
        try theirs.write(to: url, atomically: true, encoding: .utf8)
        guard case .reapplied(let file, let step) = Editing.perform(move(600, 520), on: held, check: draws) else { return XCTFail("not made again") }
        XCTAssertEqual(disk, file.text)
        XCTAssertEqual(changedLines(theirs, disk), ["at = [600, 520]"])
        XCTAssertEqual(step.before, theirs)
        XCTAssertTrue(disk.contains("end = 7.5"))
    }

    func testAChangeWhoseShapeIsGoneFromTheFileIsDroppedSayingWhy() throws {
        let held = try SceneFile(contentsOf: url)
        var theirs = try SceneFile(contentsOf: url)
        try theirs.delete(at: "shape[13]")
        try theirs.save()
        let phone = Edit("Move", needs: ["shape[13]"]) { try $0.set([1300, 500], at: "shape[13].at") }
        guard case .dropped(let file, let why) = Editing.perform(phone, on: held, check: draws) else { return XCTFail("not dropped") }
        XCTAssertEqual(file?.text, theirs.text)
        XCTAssertEqual(disk, theirs.text)
        XCTAssertEqual(why, "Move was not saved: chirp.toml changed, and has no `shape[13]` now")
    }

    func testAnUndoIsNeverMadeAgainOnAFileThatChanged() throws {
        let held = try SceneFile(contentsOf: url)
        guard case .saved(let moved, let step) = Editing.perform(move(600, 520), on: held, check: draws) else { return XCTFail("not saved") }
        let theirs = disk.replacingOccurrences(of: "end = 6.9", with: "end = 7.5")
        try theirs.write(to: url, atomically: true, encoding: .utf8)
        guard case .dropped(_, let why) = Editing.undo(step, on: moved, check: draws) else { return XCTFail("not dropped") }
        XCTAssertEqual(disk, theirs)
        XCTAssertEqual(why, "Undo Move was not saved: chirp.toml changed since it was read")
    }

    func testTheAppsOwnSaveComingBackChangesNothing() throws {
        let held = try SceneFile(contentsOf: url)
        guard case .saved(let file, _) = Editing.perform(move(600, 520), on: held, check: draws) else { return XCTFail("not saved") }
        XCTAssertEqual(Editing.seen(sceneOnDisk: disk, held: file, othersChanged: false), .nothing)
        XCTAssertEqual(Editing.seen(sceneOnDisk: disk, held: file, othersChanged: true), .others)
        XCTAssertEqual(Editing.seen(sceneOnDisk: original, held: file, othersChanged: false), .outside)
        XCTAssertEqual(Editing.seen(sceneOnDisk: nil, held: file, othersChanged: false), .outside)
        XCTAssertEqual(Editing.seen(sceneOnDisk: disk, held: nil, othersChanged: false), .outside)
        // A scene that does not read holds the text it was read with: another file's change keeps the undo steps.
        XCTAssertEqual(Editing.seen(sceneOnDisk: disk, read: disk, othersChanged: true), .others)
        XCTAssertEqual(Editing.seen(sceneOnDisk: original, read: disk, othersChanged: true), .outside)
        XCTAssertEqual(Editing.seen(sceneOnDisk: disk, read: nil, othersChanged: true), .outside)
    }

    func testAWholeTextPutBackIsStillAGuardedSave() throws {
        var file = try SceneFile(contentsOf: url)
        try file.setText(original.replacingOccurrences(of: "end = 6.9", with: "end = 8"))
        XCTAssertEqual(file.url, url)
        try "# somebody else\n".appending(original).write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try file.save()) { XCTAssertTrue($0 is SceneFile.ChangedOnDisk) }
        XCTAssertThrowsError(try file.setText("size = [")) // a text that does not read is refused
    }
}
