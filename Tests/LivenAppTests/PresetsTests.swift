import LivenAppCore
import LivenKit
import XCTest

/// Presets: the Tug preset shipped under `App/Presets/`, reading a manifest, what Install copies and replaces,
/// what Remove takes and leaves, and which presets are installed.
final class PresetsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var defaults: UserDefaults!
    var suite: String!

    var shipped: URL { package.appendingPathComponent("App/Presets", isDirectory: true) }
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
        try XCTUnwrap(Preset.all(in: shipped).first { $0.id == "tug" })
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

    func testAManifestThatDoesNotReadIsNoPreset() throws {
        let folder = scratch.appendingPathComponent("presets", isDirectory: true)
        try write("name = \"Good\"\nkinds = [\"rect\"]\n", to: folder.appendingPathComponent("good/preset.toml"))
        try write("about = \"no name\"\n", to: folder.appendingPathComponent("nameless/preset.toml"))
        try write("name = \"Odd\"\ncolour = \"red\"\n", to: folder.appendingPathComponent("odd/preset.toml"))
        try write("name = \"Bad\"\nkinds = \"rect\"\n", to: folder.appendingPathComponent("bad/preset.toml"))
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("empty"), withIntermediateDirectories: true)
        XCTAssertEqual(Preset.all(in: folder).map(\.id), ["good"])
        XCTAssertThrowsError(try Preset(folder: folder.appendingPathComponent("odd"))) { error in
            XCTAssertEqual("\(error)", "`colour` is not a key of a preset (it has: about, choreographies, kinds, name)")
        }
        XCTAssertEqual(Preset.all(in: nil), [])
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
        XCTAssertEqual(without.offered(Inserting.shapeKinds), ["page", "crop", "window", "laptop", "rect", "disc"])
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

    func testWithNoPresetShippedEveryKindIsOffered() {
        let none = Settings(defaults).offering([])
        XCTAssertEqual(none.offered(ShapeKinds.all.map(\.name)), ShapeKinds.all.map(\.name))
        XCTAssertEqual(none.title("Pill", of: "pill"), "Pill")
    }

    func testAPresetKindInUseKeepsItsFieldsAndWearsItsPresetsName() throws {
        let preset = try tug()
        let offering = Settings(defaults).offering([preset])
        XCTAssertFalse(offering.offers("pill"))
        XCTAssertEqual(offering.title("Pill", of: "pill"), "Pill · Tug")
        XCTAssertEqual(offering.title("Rect", of: "rect"), "Rect")
        for kind in preset.kinds {
            XCTAssertFalse(ShapeFields.of(kind).isEmpty, kind)
            XCTAssertEqual(offering.preset(of: kind), preset)
        }
    }
}
