import LivenAppCore
import LivenKit
import XCTest

/// Renaming a shape, a group or a cast member's use: the name and every `in` and `on` that names it, as one saved edit
/// that one undo takes back to the original bytes, over a real scene file with the example phone cast member beside it.
final class RenamingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var folder: URL!
    var scene: URL!

    let original = """
        size = [800, 600]
        end = 2

        # the dice, which roll in together
        [group.d]
        at = [400, 300]
        appear = { at = 0.5 }

        [group.d.move]
        at = 1
        to = [420, 300]

        [group.pair]
        at = [0, 0]
        in = "d"

        [[shape]]                  # the first die
        kind = "rect"
        id = "a"
        color = "blue"
        at = [0, 0]
        size = [40, 40]
        in = "d"

        [[shape]]
        kind = "disc"
        color = "red"
        size = 10
        on = "a.box"
        appear = { at = 1 }

        [[shape]]
        kind = "rect"
        color = "green"
        size = [20, 20]
        at = [10, 10]
        in = "pair"

        [[shape]]
        cast-member = "phone"
        at = [200, 300]
        scale = 0.2

        [[shape]]
        cast-member = "phone"
        at = [600, 300]
        scale = 0.2

        [[shape]]
        kind = "rect"
        color = "ink"
        size = [10, 10]
        at = [0, 0]
        in = "phone#2"

        """

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-rename-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/props/phone.toml"), to: folder.appendingPathComponent("props/phone.toml"))
        scene = folder.appendingPathComponent("dice.toml")
        try Data(original.utf8).write(to: scene)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func held() throws -> SceneFile { try SceneFile(contentsOf: scene) }
    /// A rename that was not saved, which fails the test that asked for it, saying what came of it instead.
    struct NotSaved: Error { let result: String }
    func draws(_ file: SceneFile) throws { _ = try SceneLoad.draw(file, with: OpenOptions()).get() }

    /// The rename saved, after checking the scene still draws; the file it leaves and its undo step.
    func renamed(_ address: SceneFile.Address, to name: String, in file: SceneFile? = nil) throws -> (SceneFile, UndoStep) {
        let file = try file ?? held()
        let edit = try Renaming.rename(address, to: name, in: file)
        let result = Editing.perform(edit, on: file, check: draws)
        guard case .saved(let saved, let step) = result else { throw NotSaved(result: "\(result)") }
        XCTAssertEqual(step.name, "Rename")
        return (saved, step)
    }

    func testTheScenesNamesAreReadAsTheTimelineShowsThem() throws {
        let file = try held()
        XCTAssertEqual(Renaming.name(of: "group.d", in: file), "d")
        XCTAssertEqual(Renaming.name(of: "shape[0]", in: file), "a")
        XCTAssertNil(Renaming.name(of: "shape[1]", in: file))
        XCTAssertEqual(Renaming.name(of: "shape[3]", in: file), "phone#1")
        XCTAssertEqual(Renaming.name(of: "shape[4]", in: file), "phone#2")
        XCTAssertNil(Renaming.name(of: "shape[9]", in: file))
        XCTAssertEqual(Renaming.names(in: file), ["d", "pair", "a", "phone#1", "phone#2"])
        try draws(file)
    }

    /// A shape's `id` and every `on` that places a thing on one of its parts.
    func testAShapeIsRenamedWithTheOnThatNamesItsPart() throws {
        let (file, step) = try renamed("shape[0]", to: "ivory-die")
        XCTAssertEqual(file.value(at: "shape[0].id") as? String, "ivory-die")
        XCTAssertEqual(file.value(at: "shape[1].on") as? String, "ivory-die.box")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original
            .replacingOccurrences(of: "id = \"a\"", with: "id = \"ivory-die\"")
            .replacingOccurrences(of: "on = \"a.box\"", with: "on = \"ivory-die.box\""))
        guard case .saved(_, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
    }

    /// A path's `id` and every `clip` that masks with it, every `trace` drawn under it, every move's `along` that
    /// travels it, one move or a list, and every place in a boolean path's `of` that names it.
    func testAShapeIsRenamedWithTheClipsAndTracksThatNameIt() throws {
        let text = """
            size = [800, 600]
            end = 2

            [group.g]
            at = [0, 0]
            clip = "road"

            [[shape]]
            kind = "path"
            id = "road"
            d = "M 0 0 H 100 V 100 H 0 Z"
            at = [400, 300]
            size = [100, 100]
            hide = true

            [[shape]]
            kind = "rect"
            at = [400, 300]
            size = [40, 40]
            clip = "road"
            trace = "road"
            move = { at = 1, along = "road" }

            [[shape]]
            kind = "disc"
            at = [350, 250]
            size = 10
            move = [{ at = 0.5, to = [350, 250] }, { at = 1, along = "road" }]

            [[shape]]
            kind = "path"
            op = "subtract"
            of = ["road", "road"]
            hide = true

            """
        try Data(text.utf8).write(to: scene)
        let (file, step) = try renamed("shape[0]", to: "lane")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text.replacingOccurrences(of: "\"road\"", with: "\"lane\""))
        guard case .saved(_, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text)
    }

    /// A floor's `id` and every `floor` that stands a thing on it, a shape's, a group's and a use's, and a part's
    /// `id` and the cast shade's `cast` and `onto` that name it.
    func testAFloorAndACastShadesPartsAreRenamedWithWhatNamesThem() throws {
        let text = """
            size = [800, 600]
            end = 2

            [light]
            sky = "#b9dfea"

            [group.g]
            at = [300, 300]
            floor = "ground"

            [[shape]]
            kind = "rect"
            id = "ground"
            at = [400, 500]
            size = [800, 200]
            color = "#e0b07a"

            [[shape]]
            kind = "rect"
            id = "chest"
            in = "g"
            at = [0, 0]
            size = [100, 100]
            color = "red"

            [[shape]]
            kind = "path"
            in = "g"
            cast = "arm"
            onto = "chest"
            reach = 10

            [[shape]]
            kind = "limb"
            id = "arm"
            in = "g"
            from = [-20, -40]
            to = [20, 0]
            width = [20, 16]
            color = "cream"
            floor = "ground"

            [[shape]]
            cast-member = "phone"
            at = [600, 300]
            floor = "ground"

            """
        try Data(text.utf8).write(to: scene)
        let (file, step) = try renamed("shape[0]", to: "boards")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text.replacingOccurrences(of: "\"ground\"", with: "\"boards\""))
        guard case .saved(let undone, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text)
        let (again, _) = try renamed("shape[1]", to: "trunk", in: undone)
        XCTAssertEqual(again.value(at: "shape[2].onto") as? String, "trunk")
        let (third, _) = try renamed("shape[3]", to: "sleeve", in: again)
        XCTAssertEqual(third.value(at: "shape[2].cast") as? String, "sleeve")
    }

    /// A shape with no `id` is given one, and nothing else moves.
    func testAnUnnamedShapeIsGivenAnId() throws {
        let (file, _) = try renamed("shape[1]", to: "pip")
        XCTAssertEqual(file.value(at: "shape[1].id") as? String, "pip")
        XCTAssertEqual(Renaming.name(of: "shape[1]", in: file), "pip")
        XCTAssertEqual(file.text.components(separatedBy: "\n").count, original.components(separatedBy: "\n").count + 1)
    }

    /// A group's table key, every header and dotted key under it, and every `in` of a child, group or shape.
    func testAGroupIsRenamedWithItsTablesAndItsChildren() throws {
        let (file, step) = try renamed("group.d", to: "dice")
        let text = try String(contentsOf: scene, encoding: .utf8)
        XCTAssertTrue(text.contains("[group.dice]\nat = [400, 300]"))
        XCTAssertTrue(text.contains("[group.dice.move]\nat = 1"))
        XCTAssertFalse(text.contains("group.d]") || text.contains("group.d."))
        XCTAssertEqual(file.value(at: "group.pair.in") as? String, "dice")
        XCTAssertEqual(file.value(at: "shape[0].in") as? String, "dice")
        XCTAssertEqual((file.value(at: "group.dice.move") as? [String: Any])?["at"] as? Int, 1)
        // The comment above it and the rest of the file are as they were.
        XCTAssertTrue(text.contains("# the dice, which roll in together\n[group.dice]"))
        XCTAssertEqual(text, original
            .replacingOccurrences(of: "[group.d]", with: "[group.dice]")
            .replacingOccurrences(of: "[group.d.move]", with: "[group.dice.move]")
            .replacingOccurrences(of: "in = \"d\"", with: "in = \"dice\""))
        guard case .saved(_, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
    }

    /// A group written as dotted keys under `[group]` is renamed in each of them.
    func testAGroupWrittenAsDottedKeysIsRenamed() throws {
        let dotted = "size = [200, 200]\nend = 1\n\n[group]\nd.at = [100, 100]\nd.appear = { at = 0.5 }\n\n[[shape]]\nkind = \"rect\"\nid = \"die\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [20, 20]\nin = \"d\"\n"
        try Data(dotted.utf8).write(to: scene)
        _ = try renamed("group.d", to: "dice")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), dotted
            .replacingOccurrences(of: "\nd.", with: "\ndice.")
            .replacingOccurrences(of: "in = \"d\"", with: "in = \"dice\""))
    }

    /// A group written as one inline table under `[group]` has its one key renamed in place.
    func testAGroupWrittenInlineIsRenamed() throws {
        let inline = "size = [200, 200]\nend = 1\n\n[group]\nd = { at = [100, 100], appear = { at = 0.5 } }   # the dice\n\n[[shape]]\nkind = \"rect\"\nid = \"die\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [20, 20]\nin = \"d\"\n"
        try Data(inline.utf8).write(to: scene)
        _ = try renamed("group.d", to: "dice")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), inline
            .replacingOccurrences(of: "\nd = {", with: "\ndice = {")
            .replacingOccurrences(of: "in = \"d\"", with: "in = \"dice\""))
    }

    /// A cast member's use with no `id` is given one, and what named it, or a later use of the same cast member, by number is
    /// carried: the second phone becomes the first once the first has a name of its own.
    func testACastMembersUseIsRenamedAndTheLaterUsesNumbersAreCarried() throws {
        let (file, step) = try renamed("shape[3]", to: "left-phone")
        XCTAssertEqual(file.value(at: "shape[3].id") as? String, "left-phone")
        XCTAssertEqual(Renaming.name(of: "shape[4]", in: file), "phone#1")
        XCTAssertEqual(file.value(at: "shape[5].in") as? String, "phone#1")

        let (again, second) = try renamed("shape[4]", to: "right-phone", in: file)
        XCTAssertEqual(again.value(at: "shape[5].in") as? String, "right-phone")
        // Each rename is one step; undone latest first, they give the original bytes back.
        guard case .saved(let once, _) = Editing.undo(second, on: again, check: draws) else { return XCTFail("not undone") }
        guard case .saved = Editing.undo(step, on: once, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
    }

    /// As a command, a group's rename puts the selection on its new address, and a shape's leaves it where it is.
    func testTheCommandSaysWhereTheThingIsOnceRenamed() throws {
        let file = try held()
        guard case .success(let (_, group)) = Renaming.command("group.d", to: " dice ", in: file) else { return XCTFail("refused") }
        XCTAssertEqual(group, ["group.dice"])
        guard case .success(let (_, shape)) = Renaming.command("shape[0]", to: "ivory-die", in: file) else { return XCTFail("refused") }
        XCTAssertEqual(shape, ["shape[0]"])
        guard case .failure(let refusal) = Renaming.command("shape[0]", to: "a.b", in: file) else { return XCTFail("not refused") }
        XCTAssertEqual(refusal.message, "A name cannot have a dot, which `on` reads as the start of a part.")
    }

    func testANameThatCannotBeOneIsRefusedSayingWhy() throws {
        let file = try held()
        func refusal(_ address: SceneFile.Address, _ name: String) -> String? {
            do { _ = try Renaming.rename(address, to: name, in: file); return nil }
            catch let refused as Placing.Refusal { return refused.message }
            catch { return "\(error)" }
        }
        XCTAssertEqual(refusal("shape[0]", "   "), "A name cannot be empty.")
        XCTAssertEqual(refusal("shape[0]", "ivory.die"), "A name cannot have a dot, which `on` reads as the start of a part.")
        XCTAssertEqual(refusal("shape[0]", "pair"), "`pair` is already the name of another thing in the movie.")
        XCTAssertEqual(refusal("group.d", "a"), "`a` is already the name of another thing in the movie.")
        XCTAssertEqual(refusal("shape[1]", "phone#2"), "`phone#2` is already the name of another thing in the movie.")
        XCTAssertEqual(refusal("shape[9]", "x"), "There is nothing there to rename.")
        XCTAssertEqual(refusal("beats.snap", "x"), "There is nothing there to rename.")
        // The name it has already is no change, and saves nothing.
        guard case .unchanged = Editing.perform(try Renaming.rename("shape[0]", to: " a ", in: file), on: file, check: draws) else { return XCTFail("not unchanged") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
    }

    /// The quoted names a `frame` formula and the `bingo` block read, whole or as a cast member use's shape, and nothing
    /// outside quotes or in a comment.
    func testAFormulasQuotedNamesAreCarried() throws {
        try Data("[[shape]]\nkind = \"disc\"\nid = \"core\"\nat = [0, 0]\nsize = 10\n".utf8).write(to: folder.appendingPathComponent("props/spark.toml"))
        let text = #"""
            size = [800, 600]
            end = 2
            bingo = """
            # where 'flash' stands, read in each frame
            let flash_k = 0
            fn near(p) = p + at('flash') - at("flash")
            """

            [[shape]]
            cast-member = "spark"
            id = "flash"
            at = [400, 300]

            [[shape]]
            kind = "disc"
            id = "flashy"
            at = [100, 100]
            size = 10

            [[shape]]
            kind = "disc"
            at = [200, 200]
            size = 10
            frame = { at = "= near(pose) + at('flash/core') - at('flash/core') + at('flashy') - at('flashy')", tilt = "= flash_k * land(\"flash\")" }

            """#
        try Data(text.utf8).write(to: scene)
        let (file, step) = try renamed("shape[0]", to: "burst")
        let want = text
            .replacingOccurrences(of: "id = \"flash\"", with: "id = \"burst\"")
            .replacingOccurrences(of: "at('flash')", with: "at('burst')")
            .replacingOccurrences(of: "at(\"flash\")", with: "at(\"burst\")")
            .replacingOccurrences(of: "'flash/core'", with: "'burst/core'")
            .replacingOccurrences(of: "land(\\\"flash\\\")", with: "land(\\\"burst\\\")")
        XCTAssertNotEqual(want, text)
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), want)
        XCTAssertTrue(want.contains("# where 'flash' stands") && want.contains("let flash_k") && want.contains("at('flashy')"))
        guard case .saved(_, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text)
    }

    /// A use whose cast member has parts and poses: a go to one of its poses names the use, and a scene's thing put `in`
    /// one of its parts names the use's part as `<use>/<part>`; both take the new name.
    func testAUseIsRenamedWithItsGosAndThePartsThingsAreIn() throws {
        try Data("""
            [group.inside]
            joint = [0, 0]

            [pose.open]
            inside = { tilt = 20 }

            [[shape]]
            kind = "rect"
            size = [60, 40]
            at = [0, 0]
            in = "inside"

            """.utf8).write(to: folder.appendingPathComponent("props/folder.toml"))
        let text = """
            size = [800, 600]
            end = 2

            [[go]]
            use = "folder-b"
            to = "open"
            at = 1

            [[shape]]
            cast-member = "folder"
            id = "folder-b"
            at = [400, 300]

            [[shape]]
            kind = "disc"
            size = 10
            at = [0, 0]
            in = "folder-b/inside"

            """
        try Data(text.utf8).write(to: scene)
        let (file, step) = try renamed("shape[0]", to: "folder-red")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text.replacingOccurrences(of: "folder-b", with: "folder-red"))
        guard case .saved(_, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text)
    }

    /// A thing named for a curve: its rename carries every reader that names it, and no `ease` that names the curve.
    func testARenameLeavesAnEasesCurveAlone() throws {
        let text = #"""
            size = [800, 600]
            end = 2
            bingo = """
            let bounced = ease('back', 0.5) + x(at('back'))
            """

            [[shape]]
            kind = "disc"
            id = "back"
            at = [400, 300]
            size = 10

            [[shape]]
            kind = "disc"
            at = [200, 200]
            size = 10
            frame = { at = "= at('back') + [ease('back', t / 2) * 100, bounced * 0]" }

            """#
        try Data(text.utf8).write(to: scene)
        let (file, step) = try renamed("shape[0]", to: "front")
        let want = text
            .replacingOccurrences(of: "id = \"back\"", with: "id = \"front\"")
            .replacingOccurrences(of: "at('back')", with: "at('front')")
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), want)
        XCTAssertTrue(want.contains("ease('back', 0.5)") && want.contains("ease('back', t / 2)"))
        guard case .saved(_, _) = Editing.undo(step, on: file, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text)
    }

    /// A behavior's use names a thing by its `thing` and `place` params, one use or each of a list; a choice's
    /// option and a time that happen to share the old name are left as they are, since the catalog says what each is.
    func testABehaviorsThingAndPlaceParamsAreCarried() throws {
        let behaviors = folder.appendingPathComponent("behaviors", isDirectory: true)
        try FileManager.default.createDirectory(at: behaviors, withIntermediateDirectories: true)
        let lean = """
            summary = "Leans one way from a moment."
            [params]
            side = "left"
            from = { kind = "time", default = 0 }
            [choices.side.left]
            lean = -10
            [choices.side.ball]
            lean = 10
            [frame]
            tilt = "= pose + (if t > $from then $lean else 0)"
            """
        try Data(lean.utf8).write(to: behaviors.appendingPathComponent("lean.toml"))
        let catalog = BehaviorCatalog(folders: [behaviors])
        let text = """
            size = [800, 600]
            end = 2

            [beats]
            ball = 1

            [[shape]]
            kind = "disc"
            id = "ball"
            at = [100, 100]
            size = 20

            [[shape]]
            kind = "disc"
            id = "tail"
            at = [0, 0]
            size = 10
            behave = { use = "follow", of = "ball" }

            [[shape]]
            kind = "disc"
            id = "moon"
            at = [0, 0]
            size = 10
            behave = [{ use = "orbit", around = "ball", radius = 40 }, { use = "lean", side = "ball", from = "ball" }]

            """
        var file = try SceneFile(text: text)
        try Renaming.rename("shape[0]", to: "orb", in: file, behaviors: catalog).make(&file)
        XCTAssertEqual(file.value(at: "shape[1].behave.of") as? String, "orb")
        XCTAssertEqual(file.value(at: "shape[2].behave[0].around") as? String, "orb")
        XCTAssertEqual(file.value(at: "shape[2].behave[1].side") as? String, "ball", "a choice's option")
        XCTAssertEqual(file.value(at: "shape[2].behave[1].from") as? String, "ball", "a time, the beat's name")
        XCTAssertEqual(file.value(at: "shape[0].id") as? String, "orb")
    }
}
