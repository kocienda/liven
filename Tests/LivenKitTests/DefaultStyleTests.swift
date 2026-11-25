import XCTest
@testable import LivenKit

/// `default`, the built-in look Liven's own scenes are drawn in, and `liven`, its first name, which still loads.
final class DefaultStyleTests: XCTestCase {
    func testLivenLoadsAsDefault() throws {
        let liven = try Style.load(name: "liven", dir: nil, overrides: [:])
        let def = try Style.load(name: "default", dir: nil, overrides: [:])
        XCTAssertEqual(liven.name, "default")
        XCTAssertEqual(liven.toml, def.toml)
        XCTAssertEqual(liven.folder?.name, "default")
        XCTAssertNil(liven.file, "a carried look has no file, so the app marks it built in")
        XCTAssertFalse(Style.builtIn.contains("liven"), "a former name is never offered")

        // A styles folder's own `liven.toml` still wins.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-default-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try "[ground]\ncolor = \"#ff0000\"\n".write(to: dir.appendingPathComponent("liven.toml"), atomically: true, encoding: .utf8)
        let own = try Style.load(name: "liven", dir: dir, overrides: [:])
        XCTAssertEqual(own.name, "liven")
        XCTAssertEqual(own.ground.color, "#ff0000")
    }

    /// The fixtures are never edited, so those that name `liven` name it still, and each loads in `default`.
    func testFixturesNamingLivenStillLoad() throws {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: fixtures, includingPropertiesForKeys: nil))
        var naming: [URL] = []
        for case let url as URL in walker where url.pathExtension == "liven" || url.pathExtension == "toml" {
            guard let text = try? String(contentsOf: url, encoding: .utf8), text.contains("name = \"liven\"") else { continue }
            naming.append(url)
        }
        XCTAssertFalse(naming.isEmpty)
        for url in naming {
            let drawing = try loadDrawing(scene: url)
            XCTAssertEqual(drawing.env.style.name, "default", url.path)
        }
    }
}
