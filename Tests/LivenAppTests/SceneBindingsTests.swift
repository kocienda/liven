import LivenAppCore
import LivenKit
import XCTest

/// A scene's bindings are the `<scene>.bind.json` beside it: what a scene opens with and watches, what Choose and
/// Remove Bindings write, and the one-time offer of a file an older Liven remembered in its defaults.
final class SceneBindingsTests: XCTestCase {
    var scratch: URL!
    var defaults: UserDefaults!
    var suite: String!

    var scene: URL { scratch.appendingPathComponent("s.toml") }
    var beside: URL { scratch.appendingPathComponent("s.bind.json") }
    var elsewhere: URL { scratch.appendingPathComponent("elsewhere/cells.json") }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-bindings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: elsewhere.deletingLastPathComponent(), withIntermediateDirectories: true)
        suite = "liven-bindings-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        try Data("size = [200, 100]\nend = 1\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ntuck = { cell = \"row.a\", at = 0.5 }\n".utf8).write(to: scene)
        try Data(#"{"cells": {"row.a": [10, 20, 30, 40]}}"#.utf8).write(to: elsewhere)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
        defaults.removePersistentDomain(forName: suite)
    }

    func cell(_ options: OpenOptions) throws -> [Double]? {
        try SceneLoad.open(scene, with: options).get().drawing.env.bindings.cells["row.a"]
    }

    func testASceneOpensWithTheBindingsBesideItAndWatchesThemComingAndGoing() throws {
        let options = Settings(defaults).options(for: scene)
        XCTAssertEqual(options.bindings, beside)
        // Nothing beside it: the cell is unbound, drawn as the lenient stand-in, and the path is watched all the same,
        // as the scene's data beside it is.
        XCTAssertNil(try cell(options))
        let watched = Reload.watched(scene: scene, sources: nil, also: options.watched)
        XCTAssertEqual(watched, [scene, beside, FolderExport.dataFile(for: scene), FolderExport.wordsFile(for: scene)])
        var detector = ChangeDetector(ChangeDetector.read(watched))
        // The file appearing is a change, seen once it has held for two readings.
        try FileManager.default.copyItem(at: elsewhere, to: beside)
        XCTAssertFalse(detector.observe(ChangeDetector.read(watched)))
        XCTAssertTrue(detector.observe(ChangeDetector.read(watched)))
        XCTAssertEqual(try cell(options), [10, 20, 30, 40])
        // And its going away is one too.
        try FileManager.default.removeItem(at: beside)
        XCTAssertFalse(detector.observe(ChangeDetector.read(watched)))
        XCTAssertTrue(detector.observe(ChangeDetector.read(watched)))
        XCTAssertNil(try cell(options))
    }

    func testChoosingCopiesTheFileIntoPlaceAndAsksOnlyOverBindingsThatDiffer() throws {
        XCTAssertFalse(SceneBindings.present(for: scene))
        XCTAssertEqual(SceneBindings.choosing(elsewhere, for: scene), .place)
        try SceneBindings.place(elsewhere, for: scene)
        XCTAssertEqual(try Data(contentsOf: beside), try Data(contentsOf: elsewhere))
        XCTAssertTrue(FileManager.default.fileExists(atPath: elsewhere.path), "the chosen file is copied, not moved")
        // The same bytes again, or the file beside the scene itself, need nothing done.
        XCTAssertEqual(SceneBindings.choosing(elsewhere, for: scene), .same)
        XCTAssertEqual(SceneBindings.choosing(beside, for: scene), .same)
        try SceneBindings.place(beside, for: scene)
        XCTAssertEqual(try Data(contentsOf: beside), try Data(contentsOf: elsewhere))
        // A file that differs from the one there is asked about, and replaces it when placed.
        let other = scratch.appendingPathComponent("elsewhere/other.json")
        try Data(#"{"cells": {"row.a": [1, 2, 3, 4]}}"#.utf8).write(to: other)
        XCTAssertEqual(SceneBindings.choosing(other, for: scene), .replace)
        try SceneBindings.place(other, for: scene)
        XCTAssertEqual(try cell(Settings(defaults).options(for: scene)), [1, 2, 3, 4])
    }

    func testRemovingDeletesTheFileBesideTheScene() throws {
        try SceneBindings.place(elsewhere, for: scene)
        try SceneBindings.remove(for: scene)
        XCTAssertFalse(SceneBindings.present(for: scene))
        XCTAssertTrue(FileManager.default.fileExists(atPath: elsewhere.path))
        XCTAssertNil(try cell(Settings(defaults).options(for: scene)))
        // Removing what is not there is nothing.
        XCTAssertNoThrow(try SceneBindings.remove(for: scene))
    }

    /// The defaults an older Liven wrote: one bindings path per scene path, under `Bindings`.
    func remember(_ files: [URL: URL]) {
        defaults.set(Dictionary(uniqueKeysWithValues: files.map { ($0.key.standardizedFileURL.path, $0.value.path) }), forKey: "Bindings")
    }

    func testARememberedFileIsOfferedOnceAndTheEntryDroppedWhateverIsAnswered() throws {
        let other = scratch.appendingPathComponent("t.toml")
        remember([scene: elsewhere, other: elsewhere])
        XCTAssertEqual(Settings(defaults).takeRememberedBindings(for: scene), elsewhere)
        // Taken once: the next open, declined or not, is offered nothing, and nothing was copied by the taking.
        XCTAssertNil(Settings(defaults).takeRememberedBindings(for: scene))
        XCTAssertFalse(SceneBindings.present(for: scene))
        // The other scene's entry is kept until that scene is opened, and the key is gone after it.
        XCTAssertEqual(Settings(defaults).takeRememberedBindings(for: other), elsewhere)
        XCTAssertNil(defaults.object(forKey: "Bindings"))
    }

    func testNothingIsOfferedWhereBindingsAreBesideTheSceneOrTheRememberedFileIsGone() throws {
        try SceneBindings.place(elsewhere, for: scene)
        remember([scene: scratch.appendingPathComponent("elsewhere/older.json")])
        try Data("{}".utf8).write(to: scratch.appendingPathComponent("elsewhere/older.json"))
        XCTAssertNil(Settings(defaults).takeRememberedBindings(for: scene))
        XCTAssertNil(defaults.object(forKey: "Bindings"), "the entry is dropped though nothing was offered")
        try SceneBindings.remove(for: scene)
        remember([scene: scratch.appendingPathComponent("elsewhere/missing.json")])
        XCTAssertNil(Settings(defaults).takeRememberedBindings(for: scene))
        XCTAssertNil(defaults.object(forKey: "Bindings"))
    }
}
