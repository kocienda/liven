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

    /// The carried cast is the built-in members, each a file of `tooled`'s `props/`.
    func testTheCarriedCastIsItsFiles() throws {
        let props = try styles().appendingPathComponent("tooled/props", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(atPath: props.path).sorted()
        let names = ["adult", "app-tile", "archive", "arrow", "bar-chart", "battery", "bed", "bell", "bolt", "book", "boy", "braces", "brain", "branch", "browser", "bug", "building", "bulb", "bush", "bust", "butterfly", "button", "cactus", "calendar", "camera", "card", "cart", "cat", "chat", "check", "chip", "clapperboard", "clipboard", "clock", "cloud", "clownfish", "code", "coffee", "coin", "controller", "crate", "cross", "crow", "crowd", "cursor", "database", "desk-worker", "desktop", "display", "document", "dog", "duck", "dude", "earbuds", "elder", "envelope", "eye", "face", "fern", "file-stack", "fireplace", "flag", "flame", "flamingo", "flower", "folder", "frog", "gal", "gear", "gent", "girl", "globe", "goggles", "grandma", "grandpa", "grass", "hammer", "handset", "headphones", "heart", "horse", "hourglass", "house", "hummingbird", "key", "keyboard", "kid", "lady", "lamp", "laptop", "leaf", "line-chart", "link", "lock", "magnifier", "megaphone", "memory-stick", "menu", "microphone", "moon", "mouse", "mushroom", "music-note", "neighbor", "neighbor-man", "neighbor-woman", "notebook", "notification", "owl", "palm", "paper-plane", "phone", "photo", "pin", "pine", "play", "plug", "plus", "pointing-hand", "potted-plant", "printer", "progress", "puzzle", "question", "rabbit", "relative", "robot", "rocket", "rooster", "rose", "router", "seaweed", "server", "shield", "snake", "sofa", "sparkle", "speaker", "sprout", "star", "stopwatch", "sun", "sunflower", "switch", "table", "tablet", "target", "terminal", "text-field", "thought", "thread", "thumbs-up", "trash", "tree", "tulip", "turtle", "wallaby", "wand", "warning", "watch", "waving-hand", "webcam", "window", "wrench"]
        XCTAssertEqual(files, names.map { "\($0).toml" }.sorted())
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
        XCTAssertEqual(Style.builtIn, ["default", "neomod", "tooled", "tug"])
        XCTAssertEqual(StyleFolder.carried.map(\.name), ["default", "liven", "neomod", "tooled"])
        // The fallback cast's folder is `default`'s, the first of the chain with a `props/`.
        XCTAssertEqual(StyleCast.fallbackFolder?.name, "default")
    }

    /// The roles laid under every style hold Tooled's one palette, whatever the ground and whichever folder holds the
    /// fallback cast: on a dark ground as it is, cream names and the dim light edge.
    func testUnderlayIsTooledsOnePaletteOnADarkGround() throws {
        XCTAssertFalse(Style.underlay.isEmpty)
        // Tooled's own palette, as its file writes it: a loaded look also holds `tug`'s roles its file leaves out.
        let tooled = try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" }).palette(of: "tooled")
        XCTAssertFalse(tooled.isEmpty)
        for (role, hex) in tooled { XCTAssertEqual(Style.underlay[role], hex, role) }
        for name in ["tug", "liven"] {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            XCTAssertLessThan(Style.lightness(style.ground.color), 0.5, name)
            XCTAssertEqual(try style.hex("hide"), "#d39a55", name)
            XCTAssertEqual(try style.hex("letter"), "#f6efe0", name)
            XCTAssertEqual(try style.hex("edge"), "#b48c5a", name)
            XCTAssertEqual(try style.hex("cobalt"), "#4a78f0", name)
        }
    }

    /// After Tooled's palette, the underlay adds the roles that are default's own and no other style's, so a member
    /// drawn in default's neutrals and signal loads in any look; no role Tooled or `tug` has moves (the brief's B04).
    func testUnderlayAddsDefaultsOwnRolesAfterTooleds() throws {
        let tooled = try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" }).palette(of: "tooled")
        XCTAssertEqual(Set(Style.underlay.keys), Set(tooled.keys).union(["paper", "steel", "graphite", "signal"]))
        XCTAssertEqual(Style.underlay["graphite"], "#363d48")
        XCTAssertEqual(Style.underlay["paper"], "#fbfcfd")
        XCTAssertEqual(Style.underlay["steel"], "#9ca5b1")
        XCTAssertEqual(Style.underlay["signal"], "#2f6bd8")
        XCTAssertEqual(Style.underlay["letter"], tooled["letter"])
        XCTAssertEqual(Style.underlay["blue"], tooled["blue"])
    }

    /// The manner and the cast fall back together: a style with no manner of its own is told the manner of the
    /// folder its uses draw their members from.
    func testTheFallbackMannerIsTheFallbackCastsFolders() {
        XCTAssertEqual(Manner.fallback?.folder.name, StyleCast.fallbackFolder?.name)
        XCTAssertEqual(Manner.fallback?.folder.name, "default", "the fallback is Default, whose folder holds the fallback cast")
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
        XCTAssertEqual(manner["shape"] as? String, "a cast member with `height` and `lines = \"scale\"`, its shapes from `path`, `rect`, `disc` and the figures with `stroke_width = \"line\"` or `\"detail\"`, its marks shed by `shed_below`, and a `[form.small]` and `[form.mark]` where it is used small")
    }

    func testStarterLoadsAsAProp() throws {
        let starter = try text(try styles().appendingPathComponent("tooled/starter.toml"))
        XCTAssertTrue(starter.contains("label = \"{{name}}\""))
        let prop = try PropFile(name: "lamp", text: starter.replacingOccurrences(of: "{{name}}", with: "lamp"))
        XCTAssertEqual(prop.label, "lamp")
    }

    /// Default's manner is `docs/default.md`, carried byte for byte, with the name, rules and shape the assistant is
    /// told in a sentence.
    func testDefaultsMannerIsTheDocsCopy() throws {
        let folder = try styles().appendingPathComponent("default", isDirectory: true)
        let text = try text(folder.appendingPathComponent("manner.md"))
        XCTAssertEqual(text, try self.text(root.appendingPathComponent("docs/default.md")))
        let manner = try TOML.parse(try self.text(folder.appendingPathComponent("manner.toml")))
        XCTAssertEqual(Set(manner.keys), ["name", "rules", "shape"])
        XCTAssertEqual(manner["name"] as? String, "Default")
        XCTAssertEqual(manner["rules"] as? String, "with every thing a true silhouette of flat color at its real proportions, one body whose parts touch and are told apart by tone, an even gap of ground only between separate things (6 px at 240 px and never under 2 px on screen), no line, no light edge, no shadow and no gradient, a neutral body in `paper`, `steel` and `graphite` with one signal color to a thing and a living thing in its own colors, features few and plain, pieces true moving and at rest, and each moving part a piece of its own")
        XCTAssertEqual(manner["shape"] as? String, "a cast member with `height = 240` and `lines = \"scale\"`, its body from `path`, `rect` with a `radius`, `disc` and the figures, each with `shadow = false` and no stroke, and a `[form.small]` under 80 where its full form fails shrunk to 48 px, drawn in the full form's 240 units as the same silhouette cut down with its gaps widened")
        // The manner is one text: nothing in it still describes the tile-and-grid manner it replaced.
        for old in ["60 px grid", "quarter round", "whole cells"] { XCTAssertFalse(text.contains(old), "manner.md still says `\(old)`") }
        let carried = try XCTUnwrap(StyleFolder.carried.first { $0.name == "default" })
        XCTAssertNotNil(Manner(folder: carried))
        XCTAssertTrue(text.contains("\n## Known gaps in the engine\n"), "the assistant's copy is cut at this heading")
    }

    /// Default's starter is a prop that New Prop… can write: with its name put in, it loads, and a scene using it
    /// draws in `default` and in `tug`, since its roles are laid under every style.
    func testDefaultsStarterLoadsAsAProp() throws {
        let starter = try text(try styles().appendingPathComponent("default/starter.toml"))
        XCTAssertTrue(starter.contains("label = \"{{name}}\""))
        let filled = starter.replacingOccurrences(of: "{{name}}", with: "tag")
        XCTAssertEqual(try PropFile(name: "tag", text: filled).label, "tag")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("default-starter-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try filled.write(to: dir.appendingPathComponent("props/tag.toml"), atomically: true, encoding: .utf8)
        for style in ["default", "tug"] {
            let scene = "size = [480, 480]\nend = 1\n[style]\nname = \"\(style)\"\n[[shape]]\nprop = \"tag\"\nsize = 240\nat = [240, 240]\n"
            let drawing = try loadDrawing(text: scene, at: dir.appendingPathComponent("scene.liven"))
            XCTAssertEqual(drawing.env.style.name, style)
            XCTAssertEqual(try drawing.image(at: 0, panels: []).width, 480, style)
        }
    }

    /// A look with a manner of its own is told it; one without is told the fallback's, Tooled's.
    func testMannerByStyle() throws {
        let def = try XCTUnwrap(Manner.resolve(style: "default", styles: nil))
        XCTAssertEqual(def.manner.name, "Default")
        XCTAssertTrue(def.own)
        for style in ["tug", "liven"] {
            let resolved = try XCTUnwrap(Manner.resolve(style: style, styles: nil))
            XCTAssertEqual(resolved.manner.name, "Default", "\(style) has no manner of its own and is told the fallback's, Default's")
            XCTAssertFalse(resolved.own, style)
        }
        let tooled = try XCTUnwrap(Manner.resolve(style: "tooled", styles: nil))
        XCTAssertEqual(tooled.manner.name, "Tooled")
        XCTAssertTrue(tooled.own)
    }
}
