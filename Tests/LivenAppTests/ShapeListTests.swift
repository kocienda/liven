@testable import LivenAppCore
import CoreGraphics
import LivenKit
import XCTest

/// The list of shapes an edit works in, and the Stage's edits inside a shot of the example: a new thing goes into the
/// playhead's shot, arranging and naming stay inside one shot, and a shot's own group is never what is selected.
final class ShapeListTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("shape-list-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("breakdown.liven")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.liven"), to: scene)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.words.json"), to: FolderExport.wordsFile(for: scene))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: SceneFile { get throws { try SceneFile(contentsOf: scene) } }

    private func drawing() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: scene) as? Scene) }

    /// `edit` made on the scene file, which is saved, and the scene read again by the engine.
    @discardableResult
    private func made(_ edit: Edit) throws -> (file: SceneFile, scene: Scene) {
        var changed = try file
        try edit.make(&changed)
        try changed.text.write(to: scene, atomically: true, encoding: .utf8)
        return (changed, try drawing())
    }

    private func ids(_ shot: String, in file: SceneFile) -> [String] {
        ShapeList(shot: shot).shapes(in: file).map { ($0["id"] as? String) ?? ($0["kind"] as? String) ?? ($0["cast-member"] as? String) ?? "" }
    }

    private func message<T>(_ result: Result<T, Placing.Refusal>) -> String? {
        if case .failure(let refusal) = result { return refusal.message }
        return nil
    }

    private let numbers = ShapeList(shot: "numbers")

    // MARK: the list

    func testAnAddressIsAnEntryOfTheRootsListOrAShots() {
        XCTAssertEqual(ShapeList.of("shape[3]")?.list, .root)
        XCTAssertEqual(ShapeList.of("shape[3]")?.index, 3)
        XCTAssertEqual(ShapeList.of("shot.numbers.shape[2]")?.list, numbers)
        XCTAssertEqual(ShapeList.of("shot.numbers.shape[2]")?.index, 2)
        XCTAssertNil(ShapeList.of("group.cable"))
        XCTAssertNil(ShapeList.of("shot.numbers.group.column"))
        XCTAssertNil(ShapeList.of("shot.numbers"))
        XCTAssertNil(ShapeList.of("shape[3].appear"), "an entry, and nothing under it")
        XCTAssertEqual(ShapeList.under("shot.numbers.shape[2].appear.at")?.rest.count, 2)
        XCTAssertEqual(ShapeList.root.address.description, "shape")
        XCTAssertEqual(numbers.address.description, "shot.numbers.shape")
        XCTAssertEqual(numbers.entry(1).description, "shot.numbers.shape[1]")
        XCTAssertEqual(numbers.group("column").description, "shot.numbers.group.column")
        XCTAssertEqual(ShapeList.list(of: "shot.numbers.group.column"), numbers)
        XCTAssertEqual(ShapeList.list(of: "group.cable"), .root)
    }

    func testAGroupAndAShotAreToldApart() {
        XCTAssertTrue(ShapeList.isGroup("group.a"))
        XCTAssertTrue(ShapeList.isGroup("shot.a.group.b"))
        XCTAssertFalse(ShapeList.isGroup("shot.a"))
        XCTAssertFalse(ShapeList.isGroup("shot.a.shape[0]"))
        XCTAssertTrue(ShapeList.isShot("shot.a"))
        XCTAssertFalse(ShapeList.isShot("group.a"))
        XCTAssertFalse(ShapeList.isShot("shot.a.group.b"))
        XCTAssertFalse(ShapeList.isShot("shot.a.shape[0]"))
    }

    func testTheListsOfTheExampleAreTheRootsAndEachShots() throws {
        let file = try file
        XCTAssertEqual(ShapeList.all(in: file).map(\.shot), [nil, "open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(numbers.count(in: file), 3)
        XCTAssertEqual(ShapeList.root.count(in: file), 0)
        XCTAssertEqual(numbers.things(in: file).map(\.description),
                       ["shot.numbers.shape[0]", "shot.numbers.shape[1]", "shot.numbers.shape[2]", "shot.numbers.group.column"])
        XCTAssertEqual(ShapeList.all(in: file.values).first { $0.list == numbers }?.shapes.count, 3)
    }

    func testANewThingGoesIntoThePlayheadsShot() throws {
        let breakdown = try XCTUnwrap(try drawing().breakdown)
        let file = try file
        XCTAssertEqual(try ShapeList.target(in: file, breakdown: breakdown, at: 1).get(), ShapeList(shot: "open"))
        XCTAssertEqual(try ShapeList.target(in: file, breakdown: breakdown, at: breakdown.shots[2].start + 1).get(), numbers)
        XCTAssertEqual(message(ShapeList.target(in: file, breakdown: breakdown, at: breakdown.shots[1].start + 1)),
                       "`hello` is a camera shot, which Liven draws nothing for: make it a scene, a split, an overlay or a pip in the Breakdown.")
        // A scene with no shots has the one list.
        let plain = try SceneFile(text: "size = [100, 100]\n\n[[shape]]\nkind = \"rect\"\n")
        XCTAssertEqual(try ShapeList.target(in: plain, breakdown: nil, at: 0).get(), .root)
        // A footage shot draws nothing, so nothing goes into it.
        var footage = try file
        try footage.set("footage", at: "shot.hello.kind")
        try footage.text.write(to: scene, atomically: true, encoding: .utf8)
        let changed = try XCTUnwrap(try drawing().breakdown)
        XCTAssertEqual(message(ShapeList.target(in: footage, breakdown: changed, at: changed.shots[1].start + 1)),
                       "`hello` is a footage shot, whose picture comes from elsewhere and which Liven draws nothing for: make it a scene, a split, an overlay or a pip in the Breakdown.")
    }

    func testAShotsSpaceStartsAtItsHalfsCorner() throws {
        let breakdown = try XCTUnwrap(try drawing().breakdown)
        var right = breakdown.shots[2]
        right.side = .right
        XCTAssertEqual(ShapeList.origin(of: right, width: 1080, height: 1920).x, 540)
        XCTAssertEqual(ShapeList.origin(of: right, width: 1080, height: 1920).y, 0)
        XCTAssertEqual(ShapeList.origin(of: breakdown.shots[2], width: 1080, height: 1920).x, 0, "the example's split is on the left")
        XCTAssertEqual(ShapeList.origin(of: breakdown.shots[0], width: 1080, height: 1920).x, 0)
        XCTAssertEqual(ShapeList.origin(of: nil, width: 1080, height: 1920).x, 0)
        // A vertical frame's split takes the top or the bottom half: the bottom's space starts halfway down.
        var top = breakdown.shots[2], bottom = breakdown.shots[2]
        top.side = .top
        bottom.side = .bottom
        XCTAssertTrue(ShapeList.origin(of: top, width: 1080, height: 1920) == (0, 0))
        XCTAssertTrue(ShapeList.origin(of: bottom, width: 1080, height: 1920) == (0, 960))
        XCTAssertTrue(ShapeList.center(of: top, width: 1080, height: 1920) == (540, 480))
        XCTAssertTrue(ShapeList.center(of: bottom, width: 1080, height: 1920) == (540, 480))
        // A pip's things stand on the full frame.
        var pip = breakdown.shots[0]
        pip.kind = .pip
        pip.pip = .standard
        XCTAssertTrue(ShapeList.origin(of: pip, width: 1080, height: 1920) == (0, 0))
        XCTAssertTrue(ShapeList.center(of: pip, width: 1080, height: 1920) == (540, 960))
        // Insert's place is the middle of that space: a split's half, or the frame.
        XCTAssertEqual(ShapeList.center(of: right, width: 1080, height: 1920).x, 270)
        XCTAssertEqual(ShapeList.center(of: breakdown.shots[0], width: 1080, height: 1920).x, 540)
        XCTAssertEqual(ShapeList.center(of: nil, width: 1080, height: 1920).y, 960)
    }

    // MARK: inserting

    func testInsertADropAndThePenWriteIntoTheShotAndNoEnd() throws {
        let before = try drawing()
        let (insert, at) = try XCTUnwrap(Inserting.edit("rect", in: try file, width: 1080, height: 1920, until: before.until, frames: before.frames,
                                                        still: false, list: numbers, center: (270, 960)))
        XCTAssertEqual(at.description, "shot.numbers.shape[3]")
        var (changed, after) = try made(insert)
        XCTAssertEqual(ids("numbers", in: changed), ["words", "seconds", "shots", "rect"])
        XCTAssertEqual(changed.value(at: "shot.numbers.shape[3].at") as? [Int], [270, 960])
        XCTAssertNil(changed.value(at: "end"))
        XCTAssertNil(changed.value(at: "shape"))
        XCTAssertEqual(after.until, before.until)

        // A cast member dropped at a point of the shot's space.
        let (use, used) = Dropping.use(of: "arrow", at: (200, 400), in: try file, until: after.until, frames: after.frames, still: false, motion: nil, list: numbers)
        XCTAssertEqual(used.description, "shot.numbers.shape[4]")
        (changed, after) = try made(use)
        XCTAssertEqual(changed.value(at: "shot.numbers.shape[4].cast-member") as? String, "arrow")
        XCTAssertNil(changed.value(at: "end"))

        // The pen's path, written in the shot's space.
        var pen = Pen()
        for (x, y) in [(100.0, 100.0), (200.0, 100.0), (200.0, 160.0)] { _ = pen.press(x: x, y: y, clicks: 1, radius: 5) }
        let (drawn, path) = try XCTUnwrap(pen.edit(in: try file, until: after.until, frames: after.frames, still: false, list: numbers))
        XCTAssertEqual(path.description, "shot.numbers.shape[5]")
        (changed, after) = try made(drawn)
        XCTAssertEqual(changed.value(at: "shot.numbers.shape[5].kind") as? String, "path")
        XCTAssertNil(changed.value(at: "end"))
        XCTAssertNil(changed.value(at: "shape"))
        XCTAssertEqual(try XCTUnwrap(after.breakdown).shots.count, 6)
    }

    func testAShotThatHoldsNothingTakesItsFirstShape() throws {
        // `hello` made a scene, which holds nothing yet.
        try made(try BreakdownEditing.setKind(.scene, of: "hello", in: try file).get())
        let hello = ShapeList(shot: "hello")
        XCTAssertEqual(hello.count(in: try file), 0)
        let before = try drawing()
        let (insert, at) = try XCTUnwrap(Inserting.edit("disc", in: try file, width: 1080, height: 1920, until: before.until, frames: before.frames,
                                                        still: false, list: hello, center: (540, 960)))
        XCTAssertEqual(at.description, "shot.hello.shape[0]")
        let (changed, after) = try made(insert)
        XCTAssertEqual(hello.count(in: changed), 1)
        XCTAssertTrue(try XCTUnwrap(after.breakdown).shots[1].holds)
        // The shot's section is still in one piece, so the list's edits still work on it.
        var moved = changed
        XCTAssertNoThrow(try moved.moveTable(at: "shot.hello", after: "shot.numbers"))
        XCTAssertEqual(moved.keys(at: "shot"), ["open", "numbers", "hello", "quiet", "back", "close"])
    }

    // MARK: arranging

    func testArrangeDuplicateAndDeleteWorkInsideOneShot() throws {
        let (front, moved) = try Arranging.arrange(.bringToFront, ["shot.numbers.shape[0]"], in: try file).get()
        XCTAssertEqual(moved.map(\.description), ["shot.numbers.shape[2]"])
        var (changed, _) = try made(front)
        XCTAssertEqual(ids("numbers", in: changed), ["seconds", "shots", "words"])
        XCTAssertEqual(ids("open", in: changed), ["title", "subtitle"])

        let (copy, copies) = try Arranging.duplicate(["shot.open.shape[1]"], in: try file).get()
        XCTAssertEqual(copies.map(\.description), ["shot.open.shape[2]"])
        (changed, _) = try made(copy)
        XCTAssertEqual(ShapeList(shot: "open").count(in: changed), 3)
        XCTAssertNil(changed.value(at: "shot.open.shape[2].id"))

        // Draw order is one list's: two shots' things are not arranged or copied together.
        let across: [SceneFile.Address] = ["shot.open.shape[0]", "shot.numbers.shape[0]"]
        XCTAssertEqual(message(Arranging.arrange(.sendToBack, across, in: try file)), "These sprites are in different shots: arrange one shot's at a time.")
        XCTAssertEqual(message(Arranging.duplicate(across, in: try file)), "These sprites are in different shots: arrange one shot's at a time.")
        XCTAssertNil(Arranging.entries(across))
        XCTAssertEqual(Arranging.entries(["shot.numbers.shape[2]", "shot.numbers.shape[0]"]), [0, 2])
        // Delete takes each from its own list.
        (changed, _) = try made(try Arranging.delete(across + ["shot.open.shape[2]"]).get())
        XCTAssertEqual(ids("open", in: changed), ["subtitle"])
        XCTAssertEqual(ids("numbers", in: changed), ["shots", "words"])
    }

    func testARowIsReorderedAmongItsShotsRows() throws {
        let scene = try drawing()
        let rows = TimelineRows.make(scene.schedule, file: try file, breakdown: scene.breakdown)
        let dragged = try XCTUnwrap(rows.first { $0.address == "shot.numbers.shape[2]" })
        let (edit, moved) = try TimelineReordering.move(dragged, to: .before("shot.numbers.shape[0]"), rows: rows, in: try file).get()
        XCTAssertEqual(moved.description, "shot.numbers.shape[0]")
        let (changed, _) = try made(edit)
        XCTAssertEqual(ids("numbers", in: changed), ["shots", "words", "seconds"])
        XCTAssertEqual(ids("open", in: changed), ["title", "subtitle"])
        // A shot's own row does not drag: the shots' order is the Breakdown's.
        let shot = try XCTUnwrap(rows.first { $0.address == "shot.numbers" })
        XCTAssertNil(TimelineReordering.place(of: shot, at: 0, in: rows))
    }

    // MARK: selecting

    func testAShotsOwnGroupIsNeverSelected() throws {
        let scene = try drawing()
        let breakdown = try XCTUnwrap(scene.breakdown)
        // Late in `numbers`, with its three texts up: a click on one takes their group, not the shot's.
        let late = scene.layout(at: breakdown.shots[2].end - 0.2)
        var selection = Selection()
        selection.click(x: 270, y: 660, shift: false, in: late)
        XCTAssertEqual(selection.addresses.map(\.description), ["shot.numbers.group.column"])
        XCTAssertNil(selection.scope)
        // A double-click goes into that group, and Escape comes back out to the top and never to the shot.
        selection.doubleClick(x: 270, y: 660, in: late)
        XCTAssertEqual(selection.addresses.map(\.description), ["shot.numbers.shape[0]"])
        XCTAssertEqual(selection.scope?.description, "shot.numbers.group.column")
        selection.escape(in: late)
        XCTAssertEqual(selection.addresses.map(\.description), ["shot.numbers.group.column"])
        XCTAssertNil(selection.scope)
        // A rectangle over the frame, and Select All, take the shot's things and not the shot.
        selection.select(in: CGRect(x: 0, y: 0, width: 1080, height: 1920), shift: false, in: late)
        XCTAssertEqual(selection.addresses.map(\.description), ["shot.numbers.group.column"])
        selection.selectAll(in: late)
        XCTAssertFalse(selection.addresses.contains("shot.numbers"))

        // In `open` the title is in no group of the file's, so it is itself what a click takes.
        let early = scene.layout(at: 1)
        var title = Selection()
        title.click(x: 540, y: 900, shift: false, in: early)
        XCTAssertEqual(title.addresses.map(\.description), ["shot.open.shape[0]"])
        title.select(in: CGRect(x: 0, y: 0, width: 1080, height: 1920), shift: false, in: early)
        XCTAssertEqual(Set(title.addresses.map(\.description)), ["shot.open.shape[0]", "shot.open.shape[1]"])
        // A row of the Score chosen under a shot's row is at the top level too.
        title.choose("shot.open.shape[1]", at: "shot.open", shift: false)
        XCTAssertNil(title.scope)
    }

    // MARK: naming

    func testARenameInAShotCarriesTheBareNameInsideAndTheScopedNameOutside() throws {
        // A thing of another shot reads the group by its scoped name.
        var written = try file
        try written.set(["opacity": "=tilt('numbers/column') * 0 + 1"], at: "shot.quiet.shape[0].frame")
        try written.text.write(to: scene, atomically: true, encoding: .utf8)
        _ = try drawing()

        XCTAssertEqual(Renaming.name(of: "shot.numbers.group.column", in: try file), "column")
        XCTAssertEqual(Renaming.name(of: "shot.numbers.shape[1]", in: try file), "seconds")
        XCTAssertEqual(Renaming.names(in: try file, list: numbers), ["column", "words", "seconds", "shots"])
        let (edit, now) = try Renaming.command("shot.numbers.group.column", to: "stack", in: try file).get()
        XCTAssertEqual(now.map(\.description), ["shot.numbers.group.stack"])
        let (changed, _) = try made(edit)
        XCTAssertTrue(changed.text.contains("[shot.numbers.group.stack]"))
        XCTAssertEqual(numbers.shapes(in: changed).map { $0["in"] as? String }, ["stack", "stack", "stack"])
        XCTAssertEqual(changed.value(at: "shot.quiet.shape[0].frame.opacity") as? String, "=tilt('numbers/stack') * 0 + 1")

        // A shape's name is its shot's own: one another shot uses is free, and one its own shot uses is not.
        let (free, _) = try Renaming.command("shot.quiet.shape[0]", to: "title", in: try file).get()
        let (named, _) = try made(free)
        XCTAssertEqual(named.value(at: "shot.quiet.shape[0].id") as? String, "title")
        XCTAssertEqual(message(Renaming.command("shot.numbers.shape[0]", to: "seconds", in: try file)), "`seconds` is already the name of another thing in the shot.")
        XCTAssertEqual(message(Renaming.command("shot.numbers.shape[0]", to: "a/b", in: try file)),
                       "A name in a shot cannot have a slash: the shot's things are known as `numbers/<name>`.")
    }

    func testANewStateIsRefusedInABreakdown() throws {
        var changed = try file
        XCTAssertThrowsError(try StateCommands.new("lit").make(&changed)) { error in
            XCTAssertEqual((error as? Placing.Refusal)?.message, "States are not in a breakdown yet: a state names the scene's own sprites.")
        }
        XCTAssertEqual(changed.text, try file.text)
        var plain = try SceneFile(text: "size = [100, 100]\n\n[[shape]]\nkind = \"rect\"\n")
        XCTAssertNoThrow(try StateCommands.new("lit").make(&plain))
    }
}
