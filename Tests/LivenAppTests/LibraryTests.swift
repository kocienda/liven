import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The library folder: the setting, what each section lists, a scene opened with the library's styles, and a cast member
/// copied between the library and a scene with the pictures it names.
final class LibraryTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var defaults: UserDefaults!
    var suite: String!

    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }
    var scene: URL { scratch.appendingPathComponent("project/scene.toml") }
    var phone: URL { package.appendingPathComponent("Examples/props/phone.toml") }

    let badge = """
    [params]
    art = "art/my-badge.png"

    [[shape]]
    kind = "picture"
    path = "$art"
    at = [0, 0]
    size = 80

    [[shape]]
    kind = "picture"
    path = "art/ring.png"
    at = [0, 0]
    size = 90
    """

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        suite = "liven-library-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        try write("size = [200, 200]\n", to: scene)
    }

    func testTheSidebarShowsTheAssistantAtFirstAndUseNoLibraryClearsTheOlderStylesFolderToo() {
        let settings = Settings(defaults)
        XCTAssertTrue(settings.sidebarShown)
        XCTAssertEqual(settings.sidebarTab, .assistant)
        settings.sidebarShown = false
        settings.sidebarTab = .cast
        XCTAssertFalse(settings.sidebarShown)
        XCTAssertEqual(settings.sidebarTab, .cast)
        // A dragged width stays within the sidebar's limits; the window keeps it, and a new one opens at its share.
        XCTAssertEqual(SidebarWidth.clamp(9_000), SidebarWidth.most)
        XCTAssertEqual(SidebarWidth.clamp(10), SidebarWidth.least)
        // At its narrowest the sidebar's status bar still shows STATE, TIME and CONTEXT.
        let tokens = UnderlingTokens.standard
        // The bar is the sidebar less its line, and shows its cells in its own width less 16 of margin.
        let bar = SidebarWidth.least - SidebarWidth.line
        XCTAssertGreaterThanOrEqual(bar, UnderlingStatusBarView.leastWidth(tokens))
        XCTAssertEqual(UnderlingStatusCell.shown(in: bar - 16, widths: tokens.cellWidths, zero: tokens.cellZero,
                                                 gap: tokens.cellGap), UnderlingStatusCell.allCases)
        settings.stylesFolder = scratch.appendingPathComponent("old-styles", isDirectory: true)
        settings.libraryFolder = library.folder
        XCTAssertEqual(settings.stylesFolder, library.folder(.styles))
        settings.clearLibrary()
        XCTAssertNil(settings.libraryFolder)
        XCTAssertNil(settings.stylesFolder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
        defaults.removePersistentDomain(forName: suite)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    /// The library's `my-badge` cast member with its two pictures beside it.
    func makeBadge(in folder: URL) throws -> URL {
        let castMember = folder.appendingPathComponent("my-badge.toml")
        try write(badge, to: castMember)
        try write("my-badge picture", to: folder.appendingPathComponent("art/my-badge.png"))
        try write("ring picture", to: folder.appendingPathComponent("art/ring.png"))
        return castMember
    }

    // MARK: The setting

    func testStylesAreTheLibrarysOnceOneIsChosenAndTheOlderFolderUntilThen() {
        let settings = Settings(defaults)
        XCTAssertNil(settings.libraryFolder)
        XCTAssertNil(settings.library)
        XCTAssertNil(settings.stylesFolder)

        // A styles folder chosen before there was a library keeps working.
        let older = URL(fileURLWithPath: "/tmp/older-styles", isDirectory: true)
        settings.stylesFolder = older
        XCTAssertEqual(Settings(defaults).stylesFolder, older)
        XCTAssertEqual(Settings(defaults).options(for: scene).styles, older)

        settings.libraryFolder = library.folder
        XCTAssertEqual(Settings(defaults).library, library)
        XCTAssertEqual(Settings(defaults).stylesFolder, library.folder(.styles))
        XCTAssertEqual(Settings(defaults).options(for: scene).styles, library.folder(.styles))
        XCTAssertEqual(Settings(defaults).options(for: scene).moves, library.folder(.moves))

        // With the library let go, the older folder is what is left.
        settings.libraryFolder = nil
        XCTAssertEqual(Settings(defaults).stylesFolder, older)
    }

    func testASceneOpensWithTheLibrarysStyles() throws {
        let settings = Settings(defaults)
        settings.libraryFolder = library.folder
        try write("size = [200, 200]\n\n[style]\nname = \"chalk\"\n", to: scene)
        // Nothing is in the library yet, so the style is not found: the scene opens in the fallback look, saying so.
        let standIn = try SceneLoad.open(scene, with: settings.options(for: scene)).get()
        XCTAssertEqual(standIn.drawing.env.style.missing, "chalk")
        XCTAssertEqual(standIn.drawing.env.style.name, Style.fallbackLook)
        try write("[ground]\ncolor = \"#102030\"\npattern = \"plain\"\n", to: library.folder(.styles).appendingPathComponent("chalk.toml"))
        let opened = try SceneLoad.open(scene, with: settings.options(for: scene)).get()
        XCTAssertEqual(opened.drawing.env.style.ground.color, "#102030")
        XCTAssertNil(opened.drawing.env.style.missing)
    }

    // MARK: The sections

    func testAnEmptyLibraryListsNothingAndMakesNothing() throws {
        XCTAssertEqual(library.castMembers, [])
        XCTAssertEqual(library.templates, [])
        XCTAssertEqual(library.styles, [StyleChoice(name: "default", title: "default · built-in", file: nil),
                                        StyleChoice(name: "neomod", title: "neomod · built-in", file: nil),
                                        StyleChoice(name: "tooled", title: "tooled · built-in", file: nil)])
        XCTAssertEqual(Library.castMembers(of: scene), [])
        XCTAssertFalse(exists(library.folder))
        XCTAssertEqual(library.watched(scene: scene).map(\.lastPathComponent), ["props", "pictures", "styles", "templates", "moves", "fonts", "behaviors", "bingo", "props", "pictures", "moves", "fonts", "behaviors", "bingo"])
        XCTAssertEqual(Array(library.watched(scene: scene).suffix(6)), [Library.propsFolder(of: scene), Cast.picturesFolder(of: scene), Library.movesFolder(of: scene), Cast.fontsFolder(of: scene), Library.behaviorsFolder(of: scene), Library.bingoFolder(of: scene)])
        XCTAssertEqual(library.watched(scene: nil).count, 8)

        // A section's folder is made when something is to be saved into it, and only that one.
        XCTAssertEqual(try library.make(.templates), library.folder(.templates))
        XCTAssertTrue(exists(library.folder(.templates)))
        XCTAssertFalse(exists(library.folder(.props)))
    }

    func testEachSectionListsWhatReadsAsItsKindByName() throws {
        let props = library.folder(.props), styles = library.folder(.styles), templates = library.folder(.templates)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: phone, to: props.appendingPathComponent("phone.toml"))
        _ = try makeBadge(in: props)
        // Not props: a scene, a file that does not parse, a name with a dot, a file of another kind.
        try write("size = [10, 10]\n", to: props.appendingPathComponent("scene.toml"))
        try write("= =\n", to: props.appendingPathComponent("torn.toml"))
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [0, 0]\nsize = 4\n", to: props.appendingPathComponent("a.b.toml"))
        try write("words", to: props.appendingPathComponent("notes.txt"))
        XCTAssertEqual(library.castMembers, [Library.Item(name: "my-badge", file: props.appendingPathComponent("my-badge.toml")), Library.Item(name: "phone", file: props.appendingPathComponent("phone.toml"))])

        try write("[ground]\npattern = \"plain\"\n", to: styles.appendingPathComponent("chalk.toml"))
        try write("[ground]\npattern = \"wavy\"\n", to: styles.appendingPathComponent("broken.toml"))
        XCTAssertEqual(library.styles.map(\.title), ["default · built-in", "neomod · built-in", "tooled · built-in", "chalk"])

        try FileManager.default.createDirectory(at: templates, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/hello.toml"), to: templates.appendingPathComponent("hello.toml"))
        try write(#"{"size": [10, 10]}"#, to: templates.appendingPathComponent("card.json"))
        try write("name = \"look\"\n", to: templates.appendingPathComponent("look.toml"))
        try write("size = [10, 10]\n", to: templates.appendingPathComponent("props/inner.toml"))
        XCTAssertEqual(library.templates.map(\.name), ["card", "hello"])

        // The scene's own cast members are listed apart.
        try FileManager.default.createDirectory(at: Library.propsFolder(of: scene), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: phone, to: Library.propsFolder(of: scene).appendingPathComponent("phone.toml"))
        XCTAssertEqual(Library.castMembers(of: scene).map(\.name), ["phone"])
        XCTAssertEqual(Library.castMembers(of: scene).first?.file, Library.propsFolder(of: scene).appendingPathComponent("phone.toml"))
    }

    // MARK: A cast member's copies

    func testTakingALibraryCastMemberCopiesItBesideTheSceneWithItsPictures() throws {
        let original = try makeBadge(in: library.folder(.props))
        let own = Library.propsFolder(of: scene)
        guard case .copy(let copy) = try Library.take(original, into: scene) else { return XCTFail("not a copy") }
        XCTAssertEqual(copy.name, "my-badge")
        XCTAssertEqual(copy.destination, own.appendingPathComponent("my-badge.toml"))
        // The cast member file, then the pictures it names: one through a param's default, one written out.
        XCTAssertEqual(copy.files.map(\.to), [own.appendingPathComponent("my-badge.toml"), own.appendingPathComponent("art/my-badge.png"), own.appendingPathComponent("art/ring.png")])
        XCTAssertEqual(copy.differing, [])
        XCTAssertEqual(copy.left, [])
        XCTAssertFalse(copy.isCurrent)
        // Saying what it would do wrote nothing.
        XCTAssertFalse(exists(own))

        try copy.perform()
        XCTAssertEqual(try read(own.appendingPathComponent("my-badge.toml")), badge)
        XCTAssertEqual(try read(own.appendingPathComponent("art/my-badge.png")), "my-badge picture")
        XCTAssertEqual(try read(own.appendingPathComponent("art/ring.png")), "ring picture")
        XCTAssertTrue(try CastMemberCopy(of: original, into: own).isCurrent)
    }

    func testALibrarysMoveIsCopiedBesideTheSceneAndTakenAwayByUndo() throws {
        let text = "role = \"accent\"\nsummary = \"Nods once.\"\ndur = 0.3\n\n[acts]\naccent = { at = \"$at\", dur = \"$dur\", tilt = 6 }\n"
        let file = library.folder(.moves).appendingPathComponent("nod.toml")
        try write(text, to: file)
        let catalog = MotionCatalog(folders: [Library.movesFolder(of: scene), library.folder(.moves)])
        let nod = try XCTUnwrap(try catalog.move(named: "nod"))
        let copy = try XCTUnwrap(MoveCopy.taking(nod, into: scene))
        XCTAssertEqual(copy.to, Library.movesFolder(of: scene).appendingPathComponent("nod.toml"))
        try copy.perform()
        XCTAssertEqual(try read(copy.to), text)
        // The scene's own is the one found now, and needs no copy; a built-in never does.
        let own = try XCTUnwrap(try MotionCatalog(folders: [Library.movesFolder(of: scene), library.folder(.moves)]).move(named: "nod"))
        XCTAssertNil(MoveCopy.taking(own, into: scene))
        XCTAssertNil(MoveCopy.taking(try XCTUnwrap(try catalog.move(named: "pop")), into: scene))
        copy.undo()
        XCTAssertFalse(exists(copy.to))
        // A copy changed since is the user's, and is kept.
        try copy.perform()
        try write("role = \"accent\"\n", to: copy.to)
        copy.undo()
        XCTAssertTrue(exists(copy.to))
    }

    func testTheLibraryHoldsBehaviorsAndBingo() {
        XCTAssertEqual(library.folder(.behaviors), library.folder.appendingPathComponent("behaviors", isDirectory: true))
        XCTAssertEqual(library.folder(.bingo), library.folder.appendingPathComponent("bingo", isDirectory: true))
        XCTAssertEqual([Library.Section.behaviors.title, Library.Section.bingo.title], ["Behaviors", "Bingo"])
        XCTAssertEqual(Library.behaviorsFolder(of: scene), scene.deletingLastPathComponent().appendingPathComponent("behaviors", isDirectory: true))
        XCTAssertEqual(Library.bingoFolder(of: scene), scene.deletingLastPathComponent().appendingPathComponent("bingo", isDirectory: true))
        let watched = library.watched(scene: scene)
        for folder in [library.folder(.behaviors), library.folder(.bingo), Library.behaviorsFolder(of: scene), Library.bingoFolder(of: scene)] {
            XCTAssertTrue(watched.contains(folder), folder.path)
        }
    }

    func testALibrarysBehaviorIsCopiedBesideTheScene() throws {
        let text = "summary = \"Sways.\"\n\n[frame]\ntilt = \"= pose + 5 * sin(turn(t))\"\n"
        try write(text, to: library.folder(.behaviors).appendingPathComponent("sway.toml"))
        let catalog = BehaviorCatalog(folders: [Library.behaviorsFolder(of: scene), library.folder(.behaviors)])
        let sway = try XCTUnwrap(try catalog.behavior(named: "sway"))
        let copy = try XCTUnwrap(MoveCopy.taking(behavior: sway, into: scene))
        XCTAssertEqual(copy.to, Library.behaviorsFolder(of: scene).appendingPathComponent("sway.toml"))
        try copy.perform()
        XCTAssertEqual(try read(copy.to), text)
        // The scene's own is the one found now, and needs no copy; a built-in never does.
        let own = try XCTUnwrap(try BehaviorCatalog(folders: [Library.behaviorsFolder(of: scene), library.folder(.behaviors)]).behavior(named: "sway"))
        XCTAssertNil(MoveCopy.taking(behavior: own, into: scene))
        XCTAssertNil(MoveCopy.taking(behavior: try XCTUnwrap(try catalog.behavior(named: "wiggle")), into: scene))
        copy.undo()
        XCTAssertFalse(exists(copy.to))
    }

    func testASceneThatHasACastMemberOfTheNameUsesItsOwn() throws {
        let original = try makeBadge(in: library.folder(.props))
        let own = Library.propsFolder(of: scene).appendingPathComponent("my-badge.toml")
        try write(badge + "\n# changed here\n", to: own)
        XCTAssertEqual(try Library.take(original, into: scene), .own(castMember: own, notice: "The scene has its own `my-badge`, which is the one used. Update from Shared replaces it."))
        XCTAssertEqual(try Library.take(original, into: scene).name, "my-badge")
        XCTAssertTrue(try read(own).hasSuffix("# changed here\n"), "nothing was replaced")

        // The same bytes, or the scene's own file itself, is used with nothing to say.
        try write(badge, to: own)
        XCTAssertEqual(try Library.take(original, into: scene), .own(castMember: own, notice: ""))
        XCTAssertEqual(try Library.take(own, into: scene), .own(castMember: own, notice: ""))
    }

    func testACopyThatWouldReplaceADifferentFileSaysWhich() throws {
        let original = try makeBadge(in: library.folder(.props))
        let own = Library.propsFolder(of: scene)
        // The scene has no `my-badge`, but a picture of its own stands where the cast member's would go.
        try write("the scene's own picture", to: own.appendingPathComponent("art/ring.png"))
        try write("my-badge picture", to: own.appendingPathComponent("art/my-badge.png"))
        guard case .copy(let copy) = try Library.take(original, into: scene) else { return XCTFail("not a copy") }
        XCTAssertEqual(copy.differing, [own.appendingPathComponent("art/ring.png")])
        // The caller asked and was told yes.
        try copy.perform()
        XCTAssertEqual(try read(own.appendingPathComponent("art/ring.png")), "ring picture")
    }

    func testAddToLibraryAndUpdateFromLibraryCopyEachWayWhenAsked() throws {
        let own = try makeBadge(in: Library.propsFolder(of: scene))
        XCTAssertNil(library.castMember(named: "my-badge"))
        XCTAssertNil(try library.update(own), "nothing to update from")

        // Add to Shared makes `props/` and carries the pictures.
        let add = try library.add(own)
        XCTAssertEqual(add.differing, [])
        try add.perform()
        let original = try XCTUnwrap(library.castMember(named: "my-badge"))
        XCTAssertEqual(original, library.folder(.props).appendingPathComponent("my-badge.toml"))
        XCTAssertEqual(try read(library.folder(.props).appendingPathComponent("art/ring.png")), "ring picture")
        XCTAssertNil(try library.update(own), "the two are the same")
        XCTAssertFalse(exists(library.folder(.styles)))

        // The scene's copy changes: nothing moves by itself, and adding again says it would replace the original.
        try write(badge + "\n# the scene's change\n", to: own)
        XCTAssertEqual(try read(original), badge)
        XCTAssertEqual(try library.add(own).differing, [original])

        // Update from Shared is offered, says what it replaces, and copies the other way.
        let update = try XCTUnwrap(try library.update(own))
        XCTAssertEqual(update.differing, [own])
        try update.perform()
        XCTAssertEqual(try read(own), badge)
        XCTAssertNil(try library.update(own))

        // A picture changed in the library alone is a difference too.
        try write("a new ring", to: library.folder(.props).appendingPathComponent("art/ring.png"))
        XCTAssertEqual(try XCTUnwrap(try library.update(own)).differing, [Library.propsFolder(of: scene).appendingPathComponent("art/ring.png")])
    }

    func testPicturesThatAreNotBesideTheCastMemberAreLeftAndSaid() throws {
        let castMember = library.folder(.props).appendingPathComponent("odd.toml")
        try write("""
        [[shape]]
        kind = "picture"
        path = "/tmp/whole.png"
        at = [0, 0]
        size = 10

        [[shape]]
        kind = "picture"
        path = "../outside.png"
        at = [0, 0]
        size = 10

        [[shape]]
        kind = "picture"
        path = "missing.png"
        at = [0, 0]
        size = 10
        """, to: castMember)
        let copy = try CastMemberCopy(of: castMember, into: Library.propsFolder(of: scene))
        XCTAssertEqual(copy.files.count, 1)
        XCTAssertEqual(copy.left, ["/tmp/whole.png is named whole, and is the same file from anywhere", "../outside.png is outside the cast member's folder", "missing.png is not there"])
    }

    func testACastMemberTakenFromTheLibraryDrawsInTheSceneWithNoPropsFolderGiven() throws {
        let props = library.folder(.props)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        // A name no member of the built-in cast has, so nothing draws it until it is taken.
        try FileManager.default.copyItem(at: phone, to: props.appendingPathComponent("pager.toml"))
        try write("size = [600, 900]\nend = 2\n\n[[shape]]\nprop = \"pager\"\nat = [300, 450]\n", to: scene)
        guard case .failure = SceneLoad.open(scene, with: OpenOptions()) else { return XCTFail("drew with no cast member beside it") }
        guard case .copy(let copy) = try Library.take(props.appendingPathComponent("pager.toml"), into: scene) else { return XCTFail("not a copy") }
        try copy.perform()
        XCTAssertNoThrow(try SceneLoad.open(scene, with: OpenOptions()).get())

        // What is no cast member is refused in the engine's words.
        XCTAssertThrowsError(try Library.take(scene, into: scene)) {
            XCTAssertTrue("\($0)".contains("`end` is not a key here"), "\($0)")
        }
    }
}
