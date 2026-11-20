import LivenAppCore
import LivenKit
import XCTest

/// How the app opens a scene: what it holds for one that reads, and the engine's words for one that does not.
final class SceneLoadTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testAScenesOpensWithItsFileBesideItsDrawing() throws {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let loaded = try SceneLoad.load(url).get()
        XCTAssertEqual(loaded.file?.url, url)
        XCTAssertEqual(loaded.file?.text, try String(contentsOf: url, encoding: .utf8))
        XCTAssertEqual(loaded.drawing.frames, 208)
        XCTAssertEqual(loaded.drawing.env.width, 1920)
        XCTAssertEqual(loaded.drawing.env.height, 1080)
    }

    func testAJSONSceneOpensWithNoSceneFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-app-\(UUID().uuidString).json")
        try Data(#"{"size": [200, 100], "end": 1, "shape": [{"kind": "rect", "color": "blue", "at": [100, 50], "size": [40, 40]}]}"#.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let loaded = try SceneLoad.load(url).get()
        XCTAssertNil(loaded.file)
        XCTAssertEqual(loaded.drawing.env.width, 200)
    }

    func testAPropOrStyleOpenedAsASceneIsRefusedInTheEnginesWords() {
        for (path, key) in [("Examples/props/phone.toml", "params"), ("Tests/LivenKitTests/Fixtures/vids/style-tug.toml", "ground")] {
            switch SceneLoad.load(package.appendingPathComponent(path)) {
            case .success: XCTFail("\(path) opened as a scene")
            case .failure(let failure): XCTAssertTrue(failure.description.hasPrefix("`\(key)` is not a key here"), failure.description)
            }
        }
    }

    func testAFileThatDoesNotParseSaysItsLine() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-app-\(UUID().uuidString).toml")
        try Data("size = [200, 100]\nend = \n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        guard case .failure(let failure) = SceneLoad.load(url) else { return XCTFail("a broken file opened") }
        XCTAssertTrue(failure.description.hasPrefix("TOML, line 2:"), failure.description)
    }
}
