import LivenAppCore
import LivenKit
import XCTest

/// Presets: the Tug preset kept in this repo under `Presets/`, reading a manifest, the folders Add Preset… remembers,
/// what Install copies and replaces, what Remove takes and leaves, and which presets are installed.
final class PresetsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var defaults: UserDefaults!
    var suite: String!

    var tugFolder: URL { package.appendingPathComponent("Presets/tug", isDirectory: true) }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-presets-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        suite = "liven-presets-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
        defaults.removePersistentDomain(forName: suite)
    }

    func tug() throws -> Preset {
        try Preset(folder: tugFolder)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testTheTugPresetNamesItsKindsAndChoreographyAndBringsTheTwoOvertureStyles() throws {
        let preset = try tug()
        XCTAssertEqual(preset.name, "Tug")
        XCTAssertEqual(preset.kinds, ["pill", "mark", "wave"])
        XCTAssertEqual(preset.choreographies, ["pile"])
        XCTAssertEqual(preset.files, ["styles/paper.toml", "styles/tug.toml"])
        for kind in preset.kinds { XCTAssertTrue(ShapeKinds.all.contains { $0.name == kind }, kind) }
    }

    func testTheOvertureStylesAreTheFixturesUnedited() throws {
        let preset = try tug()
        let fixtures = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids")
        for name in ["tug", "paper"] {
            XCTAssertTrue(FileManager.default.contentsEqual(
                atPath: preset.folder.appendingPathComponent("styles/\(name).toml").path,
                andPath: fixtures.appendingPathComponent("style-\(name).toml").path), name)
        }
    }

    func testTheTugStyleFileLoadsToTheBuiltInLook() throws {
        let preset = try tug()
        let file = try Style.load(name: "tug", dir: preset.folder.appendingPathComponent("styles"), overrides: [:])
        let built = Style()
        XCTAssertNotNil(file.file)
        XCTAssertEqual(file.name, built.name)
        XCTAssertEqual(file.palette, built.palette)
        XCTAssertEqual(file.font, built.font)
        XCTAssertEqual([file.ground.color, file.ground.line, file.ground.pattern], [built.ground.color, built.ground.line, built.ground.pattern])
        XCTAssertEqual([file.ground.pitch, file.ground.lineAlpha, file.ground.lineWidth], [built.ground.pitch, built.ground.lineAlpha, built.ground.lineWidth])
        XCTAssertEqual(file.ground.to, built.ground.to)
        XCTAssertEqual([file.shadow.dy, file.shadow.blur, file.shadow.alpha], [built.shadow.dy, built.shadow.blur, built.shadow.alpha])
        XCTAssertEqual([file.motion.flight, file.motion.tuck, file.motion.clear, file.motion.move, file.motion.spin],
                       [built.motion.flight, built.motion.tuck, built.motion.clear, built.motion.move, built.motion.spin])
    }

    func testAPresetsMovesAreInstalledWithIt() throws {
        XCTAssertTrue(Library.Section.allCases.contains(.moves))
        let folder = scratch.appendingPathComponent("presets/motion", isDirectory: true)
        try write("name = \"Motion\"\n", to: folder.appendingPathComponent("preset.toml"))
        try write("role = \"accent\"\nsummary = \"Nods.\"\ndur = 0.4\n\n[acts]\naccent = { at = \"$at\", dur = \"$dur\", tilt = 6 }\n", to: folder.appendingPathComponent("moves/nod.toml"))
        let preset = try Preset(folder: folder)
        XCTAssertEqual(preset.files, ["moves/nod.toml"])
        try Settings(defaults).install(preset.install(into: library))
        XCTAssertTrue(FileManager.default.fileExists(atPath: library.folder(.moves).appendingPathComponent("nod.toml").path))
    }

    func testAPresetsTemplatesFolderIsNotInstalled() throws {
        let folder = scratch.appendingPathComponent("presets/old", isDirectory: true)
        try write("name = \"Old\"\n", to: folder.appendingPathComponent("preset.toml"))
        try write("size = [10, 10]\n", to: folder.appendingPathComponent("templates/x.liven"))
        try write("role = \"accent\"\nsummary = \"Nods.\"\ndur = 0.4\n\n[acts]\naccent = { at = \"$at\", dur = \"$dur\", tilt = 6 }\n", to: folder.appendingPathComponent("moves/nod.toml"))
        let preset = try Preset(folder: folder)
        XCTAssertEqual(preset.files, ["moves/nod.toml"])
        try Settings(defaults).install(preset.install(into: library))
        XCTAssertFalse(FileManager.default.fileExists(atPath: library.folder.appendingPathComponent("templates").path))
    }

    func testAPresetsBehaviorsAndBingoAreInstalledWithIt() throws {
        let folder = scratch.appendingPathComponent("presets/motion", isDirectory: true)
        try write("name = \"Motion\"\n", to: folder.appendingPathComponent("preset.toml"))
        try write("summary = \"Sways.\"\n\n[frame]\ntilt = \"= pose + 5 * sin(turn(t))\"\n", to: folder.appendingPathComponent("behaviors/x.toml"))
        try write("fn twice(v) = 2 * v\n", to: folder.appendingPathComponent("bingo/y.bingo"))
        let preset = try Preset(folder: folder)
        XCTAssertEqual(preset.files, ["behaviors/x.toml", "bingo/y.bingo"])
        try Settings(defaults).install(preset.install(into: library))
        XCTAssertTrue(FileManager.default.fileExists(atPath: library.folder(.behaviors).appendingPathComponent("x.toml").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: library.folder(.bingo).appendingPathComponent("y.bingo").path))
    }

    func testAManifestThatDoesNotReadIsNoPreset() throws {
        let folder = scratch.appendingPathComponent("presets", isDirectory: true)
        try write("name = \"Good\"\nkinds = [\"rect\"]\n", to: folder.appendingPathComponent("good/preset.toml"))
        try write("about = \"no name\"\n", to: folder.appendingPathComponent("nameless/preset.toml"))
        try write("name = \"Odd\"\ncolour = \"red\"\n", to: folder.appendingPathComponent("odd/preset.toml"))
        try write("name = \"Bad\"\nkinds = \"rect\"\n", to: folder.appendingPathComponent("bad/preset.toml"))
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("empty"), withIntermediateDirectories: true)
        let settings = Settings(defaults)
        for name in ["nameless", "odd", "bad", "empty", "nowhere"] {
            XCTAssertThrowsError(try settings.addPreset(folder.appendingPathComponent(name)), name)
        }
        XCTAssertEqual(settings.presetFolders, [])
        XCTAssertEqual(try settings.addPreset(folder.appendingPathComponent("good")).id, "good")
        XCTAssertEqual(settings.presets.map(\.name), ["Good"])
        XCTAssertThrowsError(try Preset(folder: folder.appendingPathComponent("odd"))) { error in
            XCTAssertEqual("\(error)", "`colour` is not a key of a preset (it has: about, choreographies, kinds, name)")
        }
    }

    // MARK: The folders Add Preset… remembers

    func testTheAppKnowsNoPresetUntilOneIsAdded() {
        let settings = Settings(defaults)
        XCTAssertEqual(settings.presetFolders, [])
        XCTAssertEqual(settings.addedPresets, [])
        XCTAssertEqual(settings.presets, [])
        XCTAssertEqual(settings.offering().withheld, ["pill", "mark", "wave"])
    }

    func testAnAddedFolderIsRememberedAndItsPresetInstallsAndRemoves() throws {
        let settings = Settings(defaults)
        let preset = try settings.addPreset(tugFolder)
        XCTAssertEqual(preset.name, "Tug")
        XCTAssertEqual(settings.presetFolders.map(\.path), [tugFolder.standardizedFileURL.path])
        XCTAssertEqual(settings.addedPresets, [.found(preset)])
        XCTAssertEqual(Settings(defaults).presets, [preset])
        // Added is not installed: its kinds are still withheld.
        XCTAssertFalse(settings.offering().offers("pill"))

        try settings.install(preset.install(into: library))
        XCTAssertTrue(settings.offering().offers("pill"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: library.folder.appendingPathComponent("styles/tug.toml").path))

        try settings.remove(preset.removal(from: library))
        XCTAssertFalse(settings.offering().offers("pill"))
        XCTAssertEqual(settings.presets, [preset])
    }

    func testAddingAFolderOfTheSameNameAgainReplacesIt() throws {
        let settings = Settings(defaults)
        try settings.addPreset(tugFolder)
        try settings.addPreset(tugFolder)
        XCTAssertEqual(settings.presetFolders.count, 1)
        let moved = scratch.appendingPathComponent("elsewhere/tug", isDirectory: true)
        try FileManager.default.createDirectory(at: moved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: tugFolder, to: moved)
        try settings.addPreset(moved)
        XCTAssertEqual(settings.presetFolders.map(\.path), [moved.standardizedFileURL.path])
    }

    func testAFolderThatIsGoneShowsAsMissingAndBringsNothing() throws {
        let folder = scratch.appendingPathComponent("tug", isDirectory: true)
        try FileManager.default.copyItem(at: tugFolder, to: folder)
        let settings = Settings(defaults)
        let preset = try settings.addPreset(folder)
        try settings.install(preset.install(into: library))
        XCTAssertTrue(settings.offering().offers("wave"))

        try FileManager.default.removeItem(at: folder)
        XCTAssertEqual(settings.addedPresets, [.missing(folder.standardizedFileURL)])
        XCTAssertEqual(settings.presets, [])
        XCTAssertEqual(settings.installedPresets, ["tug"])
        XCTAssertEqual(settings.offering().withheld, ["pill", "mark", "wave"])
        XCTAssertFalse(settings.offering().offers(choreography: "pile"))
        XCTAssertEqual(SettingsText.missingLine(folder.standardizedFileURL), "Missing: \(folder.standardizedFileURL.path). It brings nothing until the folder is back.")

        // Forget drops the folder and its installed mark, and leaves the library's files.
        settings.forget(settings.addedPresets[0])
        XCTAssertEqual(settings.presetFolders, [])
        XCTAssertEqual(settings.installedPresets, [])
        XCTAssertTrue(FileManager.default.fileExists(atPath: library.folder.appendingPathComponent("styles/tug.toml").path))
    }

    func testInstallIntoAnEmptyLibraryCopiesEveryFileAndKeepsItInstalled() throws {
        let preset = try tug()
        let settings = Settings(defaults)
        XCTAssertFalse(settings.isInstalled(preset))
        let install = preset.install(into: library)
        XCTAssertEqual(install.differing, [])
        try settings.install(install)
        XCTAssertTrue(settings.isInstalled(preset))
        XCTAssertEqual(settings.installedPresets, ["tug"])
        for path in preset.files {
            XCTAssertTrue(FileManager.default.contentsEqual(atPath: preset.folder.appendingPathComponent(path).path,
                                                            andPath: library.folder.appendingPathComponent(path).path), path)
        }
        XCTAssertEqual(library.styles.map(\.name).filter { ["tug", "paper"].contains($0) }.sorted(), ["paper", "tug"])
    }

    func testInstallOverADifferingFileNamesItFirstAndReplacesIt() throws {
        let preset = try tug()
        let mine = library.folder.appendingPathComponent("styles/paper.toml")
        try write("[ground]\ncolor = \"#ffffff\"\n", to: mine)
        let same = library.folder.appendingPathComponent("styles/tug.toml")
        try FileManager.default.copyItem(at: preset.folder.appendingPathComponent("styles/tug.toml"), to: same)
        let install = preset.install(into: library)
        XCTAssertEqual(install.differing, [mine])
        try install.perform()
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: mine.path, andPath: preset.folder.appendingPathComponent("styles/paper.toml").path))
        XCTAssertEqual(preset.install(into: library).differing, [])
    }

    func testRemoveTakesOnlyWhatIsUnchangedAndNamesWhatItLeaves() throws {
        let preset = try tug()
        let settings = Settings(defaults)
        try settings.install(preset.install(into: library))
        let changed = library.folder.appendingPathComponent("styles/paper.toml")
        try write("# mine now\n", to: changed)
        let other = library.folder.appendingPathComponent("styles/mine.toml")
        try write("[ground]\ncolor = \"#000000\"\n", to: other)
        let removal = preset.removal(from: library)
        XCTAssertEqual(removal.removed, [library.folder.appendingPathComponent("styles/tug.toml")])
        XCTAssertEqual(removal.left, [changed])
        try settings.remove(removal)
        XCTAssertFalse(settings.isInstalled(preset))
        XCTAssertFalse(FileManager.default.fileExists(atPath: library.folder.appendingPathComponent("styles/tug.toml").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: changed.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
    }

    func testRemoveFromALibraryThatNeverHadItTakesNothing() throws {
        let removal = try tug().removal(from: library)
        XCTAssertEqual(removal.removed, [])
        XCTAssertEqual(removal.left, [])
    }

    func testTheTugKindsAreOfferedOnlyWhileTheTugPresetIsInstalled() throws {
        let preset = try tug()
        let settings = Settings(defaults)
        let without = settings.offering([preset])
        XCTAssertEqual(without.offered(Inserting.shapeKinds), ["page", "crop", "window", "laptop", "rect", "disc", "line", "limb", "arc", "polygon", "star"])
        XCTAssertEqual(without.offered(ShapeKinds.all.map(\.name)).count, ShapeKinds.all.count - 3)
        for kind in ["pill", "mark", "wave"] { XCTAssertFalse(without.offers(kind), kind) }
        for kind in Inserting.ownButtons { XCTAssertTrue(without.offers(kind), kind) }

        try settings.install(preset.install(into: library))
        let with = settings.offering([preset])
        XCTAssertEqual(with.offered(Inserting.shapeKinds), Inserting.shapeKinds)
        XCTAssertEqual(with.offered(ShapeKinds.all.map(\.name)), ShapeKinds.all.map(\.name))

        try settings.remove(preset.removal(from: library))
        XCTAssertFalse(settings.offering([preset]).offers("pill"))
    }

    func testWithNoPresetTheMarkedKindsAndThePileAreWithheld() {
        let none = Settings(defaults).offering([])
        let all = ShapeKinds.all.map(\.name)
        XCTAssertEqual(none.withheld, ["pill", "mark", "wave"])
        XCTAssertEqual(none.offered(all), all.filter { !["pill", "mark", "wave"].contains($0) })
        XCTAssertFalse(none.offers(choreography: "pile"))
        XCTAssertTrue(none.offers(choreography: "movie"))
        XCTAssertEqual(none.title("Pill", of: "pill"), "Pill")
    }

    func testAPresetKnownButNotInstalledBringsNothing() throws {
        let offering = Settings(defaults).offering([try tug()])
        XCTAssertEqual(offering.withheld, ["pill", "mark", "wave"])
        XCTAssertFalse(offering.offers(choreography: "pile"))
        XCTAssertNil(offering.preset(of: "pill"))
    }

    func testAWithheldKindInUseKeepsItsFieldsUnderItsPlainTitle() throws {
        let preset = try tug()
        let settings = Settings(defaults)
        let without = settings.offering([preset])
        for kind in preset.kinds {
            XCTAssertFalse(without.offers(kind), kind)
            XCTAssertFalse(ShapeFields.of(kind).isEmpty, kind)
        }
        XCTAssertEqual(without.title("Pill", of: "pill"), "Pill")

        try settings.install(preset.install(into: library))
        let with = settings.offering([preset])
        XCTAssertEqual(with.withheld, [])
        XCTAssertTrue(with.offers(choreography: "pile"))
        XCTAssertEqual(with.title("Pill", of: "pill"), "Pill · Tug")
        XCTAssertEqual(with.title("Rect", of: "rect"), "Rect")
        for kind in preset.kinds { XCTAssertEqual(with.preset(of: kind), preset) }
    }

    func testAnInstalledPresetNamingAnUnmarkedKindDoesNotClaimIt() throws {
        let folder = scratch.appendingPathComponent("odd", isDirectory: true)
        try write("name = \"Odd\"\nkinds = [\"rect\", \"pill\"]\n", to: folder.appendingPathComponent(Preset.manifest))
        let odd = try Preset(folder: folder)
        let offering = Offering(presets: [odd], installed: ["odd"])
        XCTAssertNil(offering.preset(of: "rect"))
        XCTAssertEqual(offering.title("Rect", of: "rect"), "Rect")
        XCTAssertEqual(offering.title("Pill", of: "pill"), "Pill · Odd")
        XCTAssertEqual(offering.withheld, ["mark", "wave"])
    }

    func testTheAssistantIsToldWhichKindsAreWithheldAndNoTugStyle() {
        let scene = URL(fileURLWithPath: "/tmp/a.liven")
        let checker = URL(fileURLWithPath: "/bin/liven")
        let told = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: checker, withheld: ["pill", "mark", "wave"])
        XCTAssertTrue(told.contains("The app does not offer the kinds of shape `pill`, `mark` and `wave`, though the engine draws them. Never use one unless the movie already has one."))
        XCTAssertFalse(told.contains("`tug`"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: checker).contains("does not offer"))
        let api = AnthropicAPI.system(reference: nil, withheld: ["wave"]).compactMap { $0["text"] as? String }.joined()
        XCTAssertTrue(api.contains("The app does not offer the kind of shape `wave`, though the engine draws it. Never use it unless the movie already has one."))
        let none = AnthropicAPI.system(reference: nil).compactMap { $0["text"] as? String }.joined()
        XCTAssertFalse(none.contains("does not offer"))
        // Nothing withheld leaves no empty paragraph where the withholding would stand.
        XCTAssertTrue(none.contains("\(ClaudeCode.arrangingStates)\n\nAfter each change"))
    }

    func testTheAssistantIsToldThePileIsWithheldUntilAPresetBringsIt() throws {
        let without = Settings(defaults).offering([try tug()])
        XCTAssertEqual(without.withheldChoreographies, ["pile"])
        let told = ClaudeCode.withholding(without.withheld, choreographies: without.withheldChoreographies) ?? ""
        XCTAssertTrue(told.contains("Nor does it offer the choreography `pile`: never write `choreography` as it unless the movie already does."))
        let scene = URL(fileURLWithPath: "/tmp/a.liven")
        XCTAssertTrue(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil, choreographies: ["pile"]).contains("choreography `pile`"))
        let api = AnthropicAPI.system(reference: nil, choreographies: ["pile"]).compactMap { $0["text"] as? String }.joined()
        XCTAssertTrue(api.contains("choreography `pile`"))

        let settings = Settings(defaults)
        try settings.install(try tug().install(into: library))
        XCTAssertEqual(settings.offering([try tug()]).withheldChoreographies, [])
    }
}
