import LivenAppCore
import LivenKit
import XCTest

/// A scene's bindings are the `<scene>.bind.json` beside it: what a scene opens with and watches. Nothing in
/// the app writes the file.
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
}
