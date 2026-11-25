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
        XCTAssertEqual(try Style.load(name: "ink", dir: dir, overrides: [:]).twin, "ink-night")
        XCTAssertEqual(try Style.load(name: "ink-night", dir: dir, overrides: [:]).twin, "ink")
        try "[ground]\ncolor = \"#ff0000\"\n".write(to: dir.appendingPathComponent("ink.toml"), atomically: true, encoding: .utf8)
        let flat = try Style.load(name: "ink", dir: dir, overrides: [:])
        XCTAssertEqual(flat.ground.color, "#ff0000")
        XCTAssertNil(flat.folder)
    }

    func testBuiltInOrder() {
        XCTAssertEqual(Style.builtIn, ["default", "tooled", "tug"])
        XCTAssertEqual(StyleFolder.carried.map(\.name), ["default", "tooled"])
        XCTAssertEqual(StyleCast.fallbackFolder?.name, "tooled")
    }

    /// The roles laid under every style are the fallback cast's one palette, whatever the ground: on a dark ground
    /// as it is, cream names and the dim light edge.
    func testUnderlayIsTooledsOnePaletteOnADarkGround() throws {
        let tooled = try Style.load(name: "tooled", dir: nil, overrides: [:])
        XCTAssertFalse(Style.underlay.isEmpty)
        for (role, hex) in Style.underlay { XCTAssertEqual(tooled.palette[role], hex, role) }
        for name in ["tug", "default"] {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            XCTAssertLessThan(Style.lightness(style.ground.color), 0.5, name)
            XCTAssertEqual(try style.hex("hide"), "#d39a55", name)
            XCTAssertEqual(try style.hex("letter"), "#f6efe0", name)
            XCTAssertEqual(try style.hex("edge"), "#b48c5a", name)
            XCTAssertEqual(try style.hex("cobalt"), "#4a78f0", name)
        }
    }

    /// On a light ground the underlay gives a dark pair, so a name and a light edge read: `letter` in the cut and
    /// `edge` in cream. Every other role is the underlay's own, and a style's own `letter` or `edge` still wins.
    func testALightGroundBorrowsTheDarkPair() throws {
        let light = try Style(Table(try TOML.parse("[ground]\ncolor = \"#f4f1ea\"\n"), path: "style"))
        XCTAssertGreaterThanOrEqual(Style.lightness(light.ground.color), 0.5)
        XCTAssertEqual(try light.hex("letter"), "#2a1708")
        XCTAssertEqual(try light.hex("edge"), "#fbf4e6")
        XCTAssertEqual(light.borrowed["letter"], "#2a1708")
        XCTAssertEqual(light.borrowed["edge"], "#fbf4e6")
        let dark = try Style.load(name: "tug", dir: nil, overrides: [:])
        for role in Style.underlay.keys where Style.lightPair[role] == nil && light.palette[role] == nil && dark.palette[role] == nil {
            XCTAssertEqual(try light.hex(role), try dark.hex(role), role)
        }
        let own = try Style(Table(try TOML.parse("[ground]\ncolor = \"#f4f1ea\"\n[palette]\nletter = \"#112233\"\nedge = \"#445566\"\n"), path: "style"))
        XCTAssertEqual(try own.hex("letter"), "#112233")
        XCTAssertEqual(try own.hex("edge"), "#445566")
        XCTAssertNil(own.borrowed["letter"])
    }

    /// `paper`, the one light style the presets carry, says no `letter` or `edge` of its own, so it takes the pair.
    func testPaperTakesTheDarkPair() throws {
        let presets = root.appendingPathComponent("Presets/tug/styles", isDirectory: true)
        let paper = try Style.load(name: "paper", dir: presets, overrides: [:])
        XCTAssertNil(paper.palette["letter"])
        XCTAssertNil(paper.palette["edge"])
        XCTAssertEqual(try paper.hex("letter"), "#2a1708")
        XCTAssertEqual(try paper.hex("edge"), "#fbf4e6")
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
