import XCTest
@testable import LivenKit

/// The carried style folder, `neomod`, as it ships in the engine's resource bundle beside the fonts, and Tooled's,
/// retired to the preset `Presets/tooled/`:
/// each look file the look it was written from, each member file its member, the manner the reference's copy, and
/// the starter a cast member that loads.
final class StyleFolderTests: XCTestCase {
    /// The repository's root, for the reference the manner is copied from.
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The bundle's `Styles/`, found beside the fonts, so the styles and the fonts ship in the one bundle.
    func styles() throws -> URL {
        try XCTUnwrap(FontCatalog.builtInFolder, "the engine's resource bundle").deletingLastPathComponent().appendingPathComponent("Styles", isDirectory: true)
    }

    func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// The carried cast is the built-in members, each a file of `neomod`'s `props/`, and the built-in names are
    /// those files' names, in order.
    func testTheCarriedCastIsItsFiles() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: styles().appendingPathComponent("neomod/props").path)
            .filter { $0.hasSuffix(".toml") }.map { String($0.dropLast(5)) }.sorted()
        XCTAssertFalse(names.isEmpty)
        XCTAssertEqual(BuiltInCastMembers.names, names)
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
        XCTAssertEqual(Style.builtIn, ["neomod", "tug"], "Neomod, the fallback look, is offered first")
        XCTAssertEqual(StyleFolder.carried.map(\.name), ["neomod", "liven"], "Tooled is a preset, not carried")
        // The fallback cast's folder is `neomod`'s, the first of the chain with a `props/`.
        XCTAssertEqual(StyleCast.fallbackFolder?.name, "neomod")
    }

    /// The roles laid under every style hold Neomod's one palette, whatever the ground: on a dark ground as it is.
    /// Under it lie the roles of Tooled's that Neomod lacks (`Style.formerRoles`), so a member from before Tooled
    /// was retired still loads in any look.
    func testUnderlayIsNeomodsOnePaletteThenTheFormerRoles() throws {
        XCTAssertFalse(Style.underlay.isEmpty)
        // Neomod's own palette, as its file writes it: a loaded look also holds `tug`'s roles its file leaves out.
        let neomod = try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" }).palette(of: "neomod")
        XCTAssertFalse(neomod.isEmpty)
        for (role, hex) in neomod { XCTAssertEqual(Style.underlay[role], hex, role) }
        XCTAssertEqual(Set(Style.underlay.keys), Set(neomod.keys).union(Style.formerRoles.keys))
        XCTAssertTrue(Set(neomod.keys).isDisjoint(with: Style.formerRoles.keys), "a former role never displaces Neomod's")
        // The former roles are Tooled's, as the preset's look file writes them.
        let tooled = try TooledPreset.folder.palette(of: "tooled")
        for (role, hex) in Style.formerRoles { XCTAssertEqual(tooled[role], hex, role) }
        for name in ["tug", "liven"] {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            XCTAssertLessThan(Style.lightness(style.ground.color), 0.5, name)
            XCTAssertEqual(try style.hex("hide"), "#d39a55", name)
            XCTAssertEqual(try style.hex("letter"), neomod["letter"], name)
            XCTAssertEqual(try style.hex("edge"), "#b48c5a", name)
            XCTAssertEqual(try style.hex("cobalt"), "#4a78f0", name)
            XCTAssertEqual(try style.hex("brass"), neomod["brass"], name)
        }
    }

    /// The manner and the cast fall back together: a style with no manner of its own is told the manner of the
    /// folder its uses draw their members from.
    func testTheFallbackMannerIsTheFallbackCastsFolders() {
        XCTAssertEqual(Manner.fallback?.folder.name, StyleCast.fallbackFolder?.name)
        XCTAssertEqual(Manner.fallback?.folder.name, "neomod", "the fallback is Neomod, whose folder holds the fallback cast")
    }

    /// On a light ground the underlay gives a dark pair, so a name and a light edge read: `letter` in the cut and
    /// `edge` in cream. Every other role is the underlay's own, and a style's own `letter` or `edge` still wins.
    func testALightGroundBorrowsTheDarkPair() throws {
        let light = try Style(Table(try TOML.parse("[ground]\ncolor = \"#f4f1ea\"\n"), path: "style"))
        XCTAssertGreaterThanOrEqual(Style.lightness(light.ground.color), 0.5)
        XCTAssertEqual(try light.hex("letter"), "#2a1708")
        XCTAssertEqual(try light.hex("edge"), Style.underlay["cream"])
        XCTAssertEqual(light.borrowed["letter"], "#2a1708")
        XCTAssertEqual(light.borrowed["edge"], Style.underlay["cream"])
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
        XCTAssertEqual(try paper.hex("edge"), Style.underlay["cream"])
    }

    /// The Tooled preset's style folder carries its manner, a copy of the preset's `docs/tooled.md`.
    func testTheTooledPresetsMannerIsItsDocsCopy() throws {
        let tooled = TooledPreset.styles.appendingPathComponent("tooled", isDirectory: true)
        XCTAssertEqual(try text(tooled.appendingPathComponent("manner.md")), try text(root.appendingPathComponent("Presets/tooled/docs/tooled.md")))
        let manner = try TOML.parse(try text(tooled.appendingPathComponent("manner.toml")))
        XCTAssertEqual(Set(manner.keys), ["name", "rules", "shape"])
        XCTAssertEqual(manner["name"] as? String, "Tooled")
        // `ClaudeCode.tooledRules` and `ClaudeCode.builtInShape` as they read today, copied here since these tests
        // do not import LivenAppCore.
        XCTAssertEqual(manner["rules"] as? String, "with every line a cut in `line`, the outer outline carrying `edge = true`, parts bare `hide` or one flat paint, texture as marks struck in rows, outlines true at rest, and no put-on cheer")
        XCTAssertEqual(manner["shape"] as? String, "a cast member with `height` and `lines = \"scale\"`, its shapes from `path`, `rect`, `disc` and the figures with `stroke_width = \"line\"` or `\"detail\"`, its marks shed by `shed_below`, and a `[form.small]` and `[form.mark]` where it is used small")
    }

    func testStarterLoadsAsACastMember() throws {
        let starter = try text(try styles().appendingPathComponent("neomod/starter.toml"))
        XCTAssertTrue(starter.contains("label = \"{{name}}\""))
        let castMember = try CastMemberFile(name: "lamp", text: starter.replacingOccurrences(of: "{{name}}", with: "lamp"))
        XCTAssertEqual(castMember.label, "lamp")
    }

    /// A look with a manner of its own is told it; one without is told the fallback's, Neomod's.
    func testMannerByStyle() throws {
        let neomod = try XCTUnwrap(Manner.resolve(style: "neomod", styles: nil))
        XCTAssertEqual(neomod.manner.name, "Neomod")
        XCTAssertTrue(neomod.own)
        for style in ["tug", "liven"] {
            let resolved = try XCTUnwrap(Manner.resolve(style: style, styles: nil))
            XCTAssertEqual(resolved.manner.name, "Neomod", "\(style) has no manner of its own and is told the fallback's, Neomod's")
            XCTAssertFalse(resolved.own, style)
        }
        // Tooled, retired, has its manner again where a library holds the preset's style folder, and Neomod's where not.
        let tooled = try XCTUnwrap(Manner.resolve(style: "tooled", styles: TooledPreset.styles))
        XCTAssertEqual(tooled.manner.name, "Tooled")
        XCTAssertTrue(tooled.own)
        XCTAssertEqual(Manner.resolve(style: "tooled", styles: nil)?.manner.name, "Neomod")
    }
}
