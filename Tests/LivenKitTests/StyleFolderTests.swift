import XCTest
@testable import LivenKit

/// The carried style folders, `default` and `tooled`, as they ship in the engine's resource bundle beside the fonts:
/// each look file the look it was written from, each member file its member, the manner the reference's copy, and
/// the starter a prop that loads.
final class StyleFolderTests: XCTestCase {
    /// The repository's root, for the reference the manner is copied from.
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The bundle's `Styles/`, found beside the fonts, so the styles and the fonts ship in the one bundle.
    func styles() throws -> URL {
        try XCTUnwrap(FontCatalog.builtInFolder, "the engine's resource bundle").deletingLastPathComponent().appendingPathComponent("Styles", isDirectory: true)
    }

    func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// The carried cast is the 21 members, each a file of `tooled`'s `props/`.
    func testTheCarriedCastIsTwentyOneFiles() throws {
        let props = try styles().appendingPathComponent("tooled/props", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(atPath: props.path).sorted()
        let names = ["arrow", "baker", "cat", "check", "chip", "clock", "code", "cross", "document", "dog", "face", "flamingo", "folder", "heart", "kid", "laptop", "lock", "neighbor", "robot", "rooster", "uncle"]
        XCTAssertEqual(files, names.map { "\($0).toml" })
        XCTAssertEqual(BuiltInProps.names, names)
    }

    /// A styles folder's style folder is read by the same path as a carried one: its looks are named by the folder,
    /// and a flat file of the same name beside it still wins.
    func testALookInAStylesFolderFolder() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-style-folders-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let ink = dir.appendingPathComponent("ink", isDirectory: true)
        try FileManager.default.createDirectory(at: ink, withIntermediateDirectories: true)
        try "name = \"other\"\ntwin = \"ink-night\"\n[ground]\ncolor = \"#f0f0f0\"\n".write(to: ink.appendingPathComponent("style.toml"), atomically: true, encoding: .utf8)
        try "twin = \"ink\"\n[ground]\ncolor = \"#101010\"\n".write(to: ink.appendingPathComponent("style-night.toml"), atomically: true, encoding: .utf8)
        for (look, file, ground) in [("ink", "style.toml", "#f0f0f0"), ("ink-night", "style-night.toml", "#101010")] {
            let style = try Style.load(name: look, dir: dir, overrides: [:])
            XCTAssertEqual(style.name, look, "a folder's look is named by its folder, whatever its file says")
            XCTAssertEqual(style.folder?.name, "ink")
            XCTAssertEqual(style.file?.lastPathComponent, file)
            XCTAssertEqual(style.ground.color, ground)
            // By path too, as `liven style <file>` reads it.
            XCTAssertEqual(try Style.resolve(ink.appendingPathComponent(file).path, styles: nil).name, look)
            XCTAssertEqual(try Style.load(name: ink.appendingPathComponent(file).path, dir: nil, overrides: [:]).name, look)
        }
        let folder = try XCTUnwrap(StyleFolder(url: ink))
        XCTAssertEqual(folder.looks, ["ink", "ink-night"])
        XCTAssertEqual(folder.day, "ink")
        XCTAssertEqual(folder.night, "ink-night")
        try "[ground]\ncolor = \"#ff0000\"\n".write(to: dir.appendingPathComponent("ink.toml"), atomically: true, encoding: .utf8)
        let flat = try Style.load(name: "ink", dir: dir, overrides: [:])
        XCTAssertEqual(flat.ground.color, "#ff0000")
        XCTAssertNil(flat.folder)
    }

    func testBuiltInOrder() {
        XCTAssertEqual(Style.builtIn, ["default", "tooled", "tooled-night", "tug"])
        XCTAssertEqual(StyleFolder.carried.map(\.name), ["default", "tooled"])
        XCTAssertEqual(StyleCast.fallbackFolder?.name, "tooled")
    }

    /// The roles laid under every style are the fallback cast's, its night look's on `tug`'s dark ground.
    func testUnderlayIsTooledsPalette() throws {
        let tug = try Style.load(name: "tug", dir: nil, overrides: [:])
        XCTAssertEqual(try tug.hex("hide"), "#d39a55")
        XCTAssertEqual(try tug.hex("letter"), "#f6efe0")
        XCTAssertEqual(Style.underlay(night: false)["letter"], "#55300f")
        XCTAssertEqual(Style.underlay(night: false)["edge"], "#f7dcaa")
        XCTAssertEqual(Style.underlay(night: true)["edge"], "#9a7448")
    }

    func testMannerIsTheDocsCopy() throws {
        let tooled = try styles().appendingPathComponent("tooled", isDirectory: true)
        XCTAssertEqual(try text(tooled.appendingPathComponent("manner.md")), try text(root.appendingPathComponent("docs/tooled.md")))
        let manner = try TOML.parse(try text(tooled.appendingPathComponent("manner.toml")))
        XCTAssertEqual(Set(manner.keys), ["name", "rules", "shape"])
        XCTAssertEqual(manner["name"] as? String, "Tooled")
        // `ClaudeCode.tooledRules` and `ClaudeCode.builtInShape` as they read today, copied here since these tests
        // do not import LivenAppCore.
        XCTAssertEqual(manner["rules"] as? String, "with every line a cut in `line`, the outer outline carrying `edge = true`, parts bare `hide` or one flat paint, texture as marks struck in rows, outlines true at rest, and no put-on cheer")
        XCTAssertEqual(manner["shape"] as? String, "a prop with `height` and `lines = \"scale\"`, its shapes from `path`, `rect`, `disc` and the figures with `stroke_width = \"line\"` or `\"detail\"`, its marks shed by `shed_below`, and a `[form.small]` and `[form.mark]` where it is used small")
    }

    func testStarterLoadsAsAProp() throws {
        let starter = try text(try styles().appendingPathComponent("tooled/starter.toml"))
        XCTAssertTrue(starter.contains("label = \"{{name}}\""))
        let prop = try PropFile(name: "lamp", text: starter.replacingOccurrences(of: "{{name}}", with: "lamp"))
        XCTAssertEqual(prop.label, "lamp")
    }
}
