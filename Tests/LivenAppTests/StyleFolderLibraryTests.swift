import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// A style kept whole as a folder in the library, `styles/ink/` with its looks and its cast: a preset installs and
/// removes it whole, the Style pop-up offers its looks, its day and night are twins named by look, and a scene in it
/// lists its cast as Built In, falling back to the carried cast for a member it lacks.
final class StyleFolderLibraryTests: XCTestCase {
    var scratch: URL!
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }
    var styles: URL { library.folder(.styles) }
    var project: URL { scratch.appendingPathComponent("project", isDirectory: true) }

    let day = "twin = \"ink-night\"\n[ground]\ncolor = \"#f4f1ea\"\n"
    let night = "twin = \"ink\"\n[ground]\ncolor = \"#1a1a1a\"\n"
    let document = "label = \"document\"\n[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"#00ff00\"\nat = [0, 0]\nsize = 40\n"

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-style-folder-library-\(UUID().uuidString)", isDirectory: true).resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// `ink` as a folder in the library's `styles/`, its two looks and its one member.
    func writeInk() throws {
        try write(day, to: styles.appendingPathComponent("ink/style.toml"))
        try write(night, to: styles.appendingPathComponent("ink/style-night.toml"))
        try write(document, to: styles.appendingPathComponent("ink/props/document.toml"))
    }

    /// A scene in `style` beside `project`.
    func scene(_ style: String) throws -> URL {
        let url = project.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"\(style)\"\n", to: url)
        return url
    }

    func testAPresetsStyleFolderInstallsWhole() throws {
        let folder = scratch.appendingPathComponent("ink-preset", isDirectory: true)
        try write("name = \"Ink\"\n", to: folder.appendingPathComponent("preset.toml"))
        try write(day, to: folder.appendingPathComponent("styles/ink/style.toml"))
        try write(document, to: folder.appendingPathComponent("styles/ink/props/document.toml"))
        let preset = try Preset(folder: folder)
        XCTAssertEqual(preset.files, ["styles/ink/props/document.toml", "styles/ink/style.toml"])

        try preset.install(into: library).perform()
        XCTAssertTrue(FileManager.default.fileExists(atPath: styles.appendingPathComponent("ink/style.toml").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: styles.appendingPathComponent("ink/props/document.toml").path))
        XCTAssertEqual(StyleFolder.folders(in: styles).map(\.name), ["ink"])

        let removal = preset.removal(from: library)
        XCTAssertEqual(removal.removed.map(\.lastPathComponent).sorted(), ["document.toml", "style.toml"])
        try removal.perform()
        XCTAssertFalse(FileManager.default.fileExists(atPath: styles.appendingPathComponent("ink/style.toml").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: styles.appendingPathComponent("ink/props/document.toml").path))
    }

    func testTheStylePopUpOffersAFoldersLooks() throws {
        try writeInk()
        let choices = Styling.choices(in: styles)
        let ink = try XCTUnwrap(choices.first { $0.name == "ink" })
        XCTAssertEqual(ink.title, "ink")
        XCTAssertEqual(ink.file?.path, styles.appendingPathComponent("ink/style.toml").path)
        XCTAssertEqual(choices.first { $0.name == "ink-night" }?.file?.path, styles.appendingPathComponent("ink/style-night.toml").path)
        XCTAssertEqual(library.styles.filter { $0.file != nil }.map(\.name), ["ink", "ink-night"])
    }

    func testAFolderLooksTwinIsNamed() throws {
        try writeInk()
        var file = try SceneFile(contentsOf: try scene("ink"))
        XCTAssertEqual(Styling.twins(in: file, styles: styles), Styling.Twins(current: "ink", twin: "ink-night", currentIsDay: true))
        let edit = try XCTUnwrap(Styling.switchToTwin(in: file, styles: styles))
        try edit.make(&file)
        XCTAssertEqual(file.value(at: "style.name") as? String, "ink-night")
        // And back: the night's twin is the day, named by its look too.
        XCTAssertEqual(Styling.twins(in: file, styles: styles), Styling.Twins(current: "ink-night", twin: "ink", currentIsDay: false))
    }

    func testBuiltInIsTheScenesStylesCast() throws {
        try writeInk()
        let scene = try scene("ink")
        try write("[params]\n", to: project.appendingPathComponent("props/x.toml"))
        let members = Cast.builtIns(besides: scene, styles: styles)
        let document = try XCTUnwrap(members.first { $0.name == "document" })
        XCTAssertEqual(document.file.path, styles.appendingPathComponent("ink/props/document.toml").path)
        let cat = try XCTUnwrap(members.first { $0.name == "cat" })
        XCTAssertEqual(cat.file, BuiltInCastMembers.file(named: "cat"))
        XCTAssertEqual(Cast.builtInName(of: document.file), "document")
        XCTAssertEqual(Cast.builtInName(of: cat.file), "cat")
        XCTAssertFalse(members.contains { $0.name == "x" })
        XCTAssertNil(Cast.builtInName(of: project.appendingPathComponent("props/x.toml")))
        // The library's styles folder is read where none is given, and Insert ▸ Cast Member and the cast list agree.
        XCTAssertEqual(CastList.read(scene: scene, library: library).entries.first { $0.name == "document" }?.file?.path, document.file.path)
        XCTAssertEqual(Inserting.castMembers(scene: scene, library: library).last?.first { $0.name == "document" }?.file.path, document.file.path)
        // A use of `document` reads its params from ink's member.
        XCTAssertEqual(Params.source(of: "document", sceneAt: scene, styles: styles).path, document.file.path)
        // In `tooled` the same name is tooled's own member, not the fallback's.
        let tooled = try self.scene("tooled")
        let tooleds = StyleFolder.carried.first { $0.name == "tooled" }?.member("document")
        XCTAssertNotNil(tooleds)
        XCTAssertEqual(Cast.builtIns(besides: tooled, styles: styles).first { $0.name == "document" }?.file, tooleds)
        // Taking the name answers that it is used by name.
        XCTAssertTrue(try Cast.take("document", into: try self.scene("ink"), library: library).hasPrefix("`document` is a built-in cast member"))
    }
}
