import XCTest
import LivenKit
@testable import LivenAppCore

/// What the app does with a file in names Liven no longer writes: it holds the file upgraded, says what was renamed,
/// and writes nothing until Save or Save As… is chosen. These tests write the old key on purpose.
final class UpgradingTests: XCTestCase {
    var scratch: URL!

    let dot = "[params]\ntint = \"#ff0000\"\n\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 80\ncolor = \"$tint\"\n"
    let old = "size = [200, 200]\nend = 1\n\n# The dot.\n[[shape]]\nprop = \"dot\"   # from props/\nat = [100, 100]\nwith = { tint = \"#00ff00\" }\n"
    var new: String { old.replacingOccurrences(of: "\nprop = ", with: "\ncast-member = ") }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-upgrading-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try dot.write(to: scratch.appendingPathComponent("props/dot.toml"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    @discardableResult
    func write(_ text: String, _ name: String) throws -> URL {
        let url = scratch.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func disk(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func report(_ addresses: [String]) -> Upgrade.Report {
        Upgrade.Report(renamed: addresses.map { .init(address: $0, old: "prop", new: "cast-member") })
    }

    // MARK: The sheet's words

    func testTheSheetSaysWhatWasRenamed() {
        XCTAssertEqual(Upgrading.title("old.liven"), "old.liven uses names Liven no longer writes")
        XCTAssertEqual(Upgrading.lines(report(["shape[0]"])), ["`prop` is now `cast-member` (shape[0])"])
        XCTAssertEqual(Upgrading.text(report(["shape[0]", "template.maya"])),
                       "`prop` is now `cast-member` (shape[0], template.maya)\n\nSave writes the new names over the file. Close leaves it as it is.")
    }

    func testALineListsSixAddressesAndCountsTheRest() {
        let eight = report((0..<8).map { "shape[\($0)]" })
        XCTAssertEqual(Upgrading.lines(eight), ["`prop` is now `cast-member` (shape[0], shape[1], shape[2], shape[3], shape[4], shape[5], and 2 more)"])
    }

    func testTheButtonsAreSaveSaveAsAndClose() {
        XCTAssertEqual(Upgrading.buttons(saveAs: true), ["Save", "Save As…", "Close"])
        XCTAssertEqual(Upgrading.buttons(saveAs: false), ["Save", "Close"], "a cast member has no Save As…")
    }

    // MARK: Opening

    func testAnOldSceneOpensUpgradedAndTheDiskIsUntouched() throws {
        let url = try write(old, "old.liven")
        let loaded = try SceneLoad.open(url, with: OpenOptions()).get()
        XCTAssertEqual(loaded.file?.text, new)
        XCTAssertEqual(loaded.upgrade, report(["shape[0]"]))
        XCTAssertEqual(loaded.asRead, old)
        XCTAssertEqual(Upgrading.pending(loaded), Upgrading.Pending(report: report(["shape[0]"]), asRead: old))
        // A document opened and never saved leaves the file's bytes as they were.
        XCTAssertEqual(try Data(contentsOf: url), Data(old.utf8))
    }

    func testASceneInTodaysNamesWaitsOnNothing() throws {
        let loaded = try SceneLoad.open(try write(new, "new.liven"), with: OpenOptions()).get()
        XCTAssertTrue(loaded.upgrade.isEmpty)
        XCTAssertNil(loaded.asRead)
        XCTAssertNil(Upgrading.pending(loaded))
    }

    func testAnOldJSONSceneIsDrawnAndOffersNothing() throws {
        let url = try write(#"{"size": [200, 200], "end": 1, "shape": [{"prop": "dot", "at": [100, 100]}]}"#, "old.json")
        let loaded = try SceneLoad.open(url, with: OpenOptions()).get()
        XCTAssertNil(loaded.file)
        XCTAssertTrue(loaded.upgrade.isEmpty)
        XCTAssertNil(Upgrading.pending(loaded), "there is nothing the app could write")
        XCTAssertEqual(loaded.drawing.env.width, 200)
    }

    func testASceneThatMixesTheKeysDoesNotOpen() throws {
        let url = try write(new + "prop = \"dot\"\n", "mix.liven")
        guard case .failure(let why) = SceneLoad.open(url, with: OpenOptions()) else { return XCTFail("a mix opened") }
        XCTAssertEqual(why.description, "`shape[0]` writes both `prop`, the old name, and `cast-member`; keep `cast-member`")
    }

    func testAnOldCastMemberOpenedAsADocumentCarriesItsReport() throws {
        let member = try write("[params]\n\n[template.x]\nprop = \"dot\"\n\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 40\ncolor = \"#0000ff\"\n", "props/pair.toml")
        let loaded = try CastMemberDocument.open(member, in: CastMemberDocument.Setting()).get()
        XCTAssertEqual(loaded.upgrade, Upgrade.Report(renamed: [.init(address: "template.x", old: "prop", new: "cast-member")]))
        XCTAssertEqual(loaded.file?.value(at: "template.x.cast-member") as? String, "dot")
        XCTAssertEqual(loaded.asRead, try disk(member))
    }

    // MARK: Save and Save As…

    func testSaveWritesTheUpgradedBytes() throws {
        let url = try write(old, "old.liven")
        let loaded = try SceneLoad.open(url, with: OpenOptions()).get()
        let saved = try Upgrading.save(try XCTUnwrap(loaded.file))
        XCTAssertEqual(try disk(url), new)
        XCTAssertEqual(saved.text, new)
        // The file is the document's now: an edit saves over it, and it opens waiting on nothing.
        guard case .saved = Editing.perform(Edit("Move") { try $0.set([10, 10], at: "shape[0].at") }, on: saved) else { return XCTFail("not saved") }
        XCTAssertNil(Upgrading.pending(try SceneLoad.open(url, with: OpenOptions()).get()))
    }

    func testSaveIsRefusedWhereTheFileChangedOnDisk() throws {
        let url = try write(old, "old.liven")
        let loaded = try SceneLoad.open(url, with: OpenOptions()).get()
        try (old + "# theirs\n").write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try Upgrading.save(try XCTUnwrap(loaded.file)))
        XCTAssertEqual(try disk(url), old + "# theirs\n")
    }

    func testSaveAsWritesANewFileWithWhatItUsesAndLeavesTheOld() throws {
        let url = try write(old, "old.liven")
        let bindings = "{}\n"
        try bindings.write(to: SceneBindings.file(for: url), atomically: true, encoding: .utf8)
        let to = scratch.appendingPathComponent("elsewhere/fresh.liven")
        let made = try XCTUnwrap(try Upgrading.saveAs(url, to: to, styles: nil))
        XCTAssertEqual(try disk(to), new)
        XCTAssertEqual(made.file.text, new)
        XCTAssertEqual(made.left, [])
        XCTAssertEqual(try disk(scratch.appendingPathComponent("elsewhere/props/dot.toml")), dot)
        XCTAssertEqual(try disk(SceneBindings.file(for: to)), bindings)
        XCTAssertEqual(try Data(contentsOf: url), Data(old.utf8), "the old file is untouched")
        XCTAssertNoThrow(try loadDrawing(scene: to))
    }

    func testSaveAsDeclinedWritesNothing() throws {
        let url = try write(old, "old.liven")
        let to = scratch.appendingPathComponent("elsewhere/fresh.liven")
        XCTAssertNil(try Upgrading.saveAs(url, to: to, styles: nil) { _ in false })
        XCTAssertFalse(FileManager.default.fileExists(atPath: to.path))
    }

    // MARK: The watch

    func testTheDiskStandingAsReadIsNothingNew() {
        let pending = Upgrading.Pending(report: report(["shape[0]"]), asRead: old)
        XCTAssertEqual(Upgrading.seen(sceneOnDisk: old, pending: pending, othersChanged: false), .nothing)
        XCTAssertEqual(Upgrading.seen(sceneOnDisk: old, pending: pending, othersChanged: true), .others)
        XCTAssertEqual(Upgrading.seen(sceneOnDisk: new, pending: pending, othersChanged: false), .outside)
        XCTAssertEqual(Upgrading.seen(sceneOnDisk: old + "\n", pending: pending, othersChanged: true), .outside)
        XCTAssertEqual(Upgrading.seen(sceneOnDisk: nil, pending: pending, othersChanged: false), .outside)
        // Without the rule, the held text would never equal the disk's, and every watch event would be an outside change.
        XCTAssertEqual(Editing.seen(sceneOnDisk: old, held: try? SceneFile(text: new), othersChanged: false), .outside)
    }

    // MARK: An edit made again

    func testAnEditIsDroppedWhereTheFileCameBackInOldNames() throws {
        let url = try write(new, "scene.liven")
        let held = try SceneFile(contentsOf: url)
        try old.write(to: url, atomically: true, encoding: .utf8)
        guard case .dropped(_, let why) = Editing.perform(Edit("Move") { try $0.set([10, 10], at: "shape[0].at") }, on: held) else { return XCTFail("not dropped") }
        XCTAssertEqual(why, "Move was not saved: scene.liven changed and is written in old names; it will be offered for upgrade")
        XCTAssertEqual(try disk(url), old)
    }

    // MARK: Other files, read through the step and edited as written

    func testAParamRenameLeavesAnOldScenesKeyAsWritten() throws {
        let url = try write(old, "old.liven")
        let change = try XCTUnwrap(try CastMemberDocument.renamedUses(of: "dot", "tint", "shade", in: url))
        XCTAssertEqual(change.before, old)
        XCTAssertEqual(change.after, old.replacingOccurrences(of: "with = { tint = ", with: "with = { shade = "))
        XCTAssertTrue(change.after.contains("\nprop = \"dot\""))
    }

    func testAnOldScenesCastMembersAreFound() throws {
        let url = try write(old, "old.liven")
        try write("[template.star]\nprop = \"dot\"\n\n[[shape]]\nlike = \"star\"\nat = [10, 10]\n", "cast.liven")
        XCTAssertEqual(CastMemberDocument.scenes(using: scratch.appendingPathComponent("props/dot.toml")).map(\.lastPathComponent), ["old.liven"])
        // Save As…'s scan carries the member an old scene uses, and the one an old template casts.
        for scene in [url, scratch.appendingPathComponent("cast.liven")] {
            let copy = try TemplateCopy.saveAs(scene, to: scratch.appendingPathComponent("away/\(scene.lastPathComponent)"), styles: nil)
            XCTAssertTrue(copy.files.contains { $0.to.lastPathComponent == "dot.toml" }, scene.lastPathComponent)
            XCTAssertEqual(copy.left, [])
        }
    }
}
