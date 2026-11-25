import XCTest
@testable import LivenKit

/// `default`, the built-in look Liven's own scenes are drawn in, and `liven`, the old look it was before it was
/// redrawn, carried so the scenes drawn for it still draw as they did, and never offered.
final class DefaultStyleTests: XCTestCase {
    /// Reverses "`liven` is `default`'s first name" (the brief's B03): `liven` is now a look of its own.
    func testLivenLoadsTheOldLookByName() throws {
        let liven = try Style.load(name: "liven", dir: nil, overrides: [:])
        XCTAssertEqual(liven.name, "liven")
        XCTAssertEqual(liven.folder?.name, "liven")
        XCTAssertNil(liven.file, "a carried look has no file, so the app marks it built in")
        XCTAssertEqual(liven.ground.color, "#1c1c1e")
        XCTAssertEqual(liven.ground.pattern, "dots")
        XCTAssertEqual(liven.palette["blue"], "#0a84ff")
        XCTAssertFalse(Style.builtIn.contains("liven"), "the old look is carried but never offered")

        // A styles folder's own `liven.toml` still wins.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-default-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try "[ground]\ncolor = \"#ff0000\"\n".write(to: dir.appendingPathComponent("liven.toml"), atomically: true, encoding: .utf8)
        let own = try Style.load(name: "liven", dir: dir, overrides: [:])
        XCTAssertEqual(own.name, "liven")
        XCTAssertEqual(own.ground.color, "#ff0000")
    }

    /// `default` is the approved light look, one look with no twin, its values those of the spike the user approved
    /// (the brief's B01 and B02).
    func testDefaultIsTheApprovedLook() throws {
        let style = try Style.load(name: "default", dir: nil, overrides: [:])
        XCTAssertEqual(style.name, "default")
        XCTAssertEqual(style.ground.color, "#dde1e6")
        XCTAssertEqual(style.ground.line, "#cdd2d9")
        XCTAssertEqual(style.ground.pattern, "grid")
        XCTAssertEqual(style.ground.pitch, 60)
        XCTAssertEqual(style.ground.lineAlpha, 1)
        let palette = [
            "paper": "#fbfcfd", "steel": "#9ca5b1", "graphite": "#363d48", "letter": "#363d48", "signal": "#2f6bd8",
            "blue": "#2f6bd8", "blue-dark": "#2252a8", "teal": "#1a9e9a", "green": "#2a9a5c", "amber": "#f0a531",
            "amber-dark": "#b97a17", "yellow": "#f2c530", "orange": "#e8722c", "red": "#dd4338", "pink": "#de5682",
            "violet": "#7457d8", "white": "#fbfcfd", "gray": "#9ca5b1", "ink": "#363d48",
        ]
        for (role, hex) in palette { XCTAssertEqual(style.palette[role], hex, role) }
        XCTAssertNil(style.twin)
        XCTAssertEqual(StyleFolder.carried.first { $0.name == "default" }?.looks, ["default"])
        XCTAssertEqual(style.shadow.alpha, 0)
        XCTAssertEqual(style.font, "IBMPlexSans-Bold")
        XCTAssertEqual(style.drawing.wobble, 0)
        XCTAssertEqual(style.drawing.height, 240)
        XCTAssertEqual(style.label.wordCase, .upper)
        XCTAssertEqual(style.label.tracking, 160)
        XCTAssertEqual(style.label.color, "letter")
        XCTAssertEqual(style.label.least, 96)
        XCTAssertEqual(style.label.type(at: 240), 19)
        XCTAssertEqual(style.label.type(at: 96), 10)
        XCTAssertGreaterThanOrEqual(Style.lightness(style.ground.color), 0.5)
        XCTAssertFalse(style.toml.contains("twin = "))
    }

    /// A prop drawn in default's own roles, `paper`, `steel`, `graphite` and `signal`, loads in any look, each role
    /// at default's one value whatever the ground (the brief's B04; there is no dark-ground pair), and a style's own
    /// role of the name still wins.
    func testAPropInDefaultsRolesLoadsInAnyLook() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("default-roles-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let roles = ["paper": "#fbfcfd", "steel": "#9ca5b1", "graphite": "#363d48", "signal": "#2f6bd8"]
        var prop = "[params]\n"
        for (i, role) in roles.keys.sorted().enumerated() {
            prop += "[[shape]]\nkind = \"disc\"\ncolor = \"\(role)\"\nat = [\(i * 50), 0]\nsize = 40\n"
        }
        try prop.write(to: dir.appendingPathComponent("props/pieces.toml"), atomically: true, encoding: .utf8)
        func scene(_ style: String, more: String = "") -> String {
            "size = [400, 200]\nend = 1\n[style]\nname = \"\(style)\"\n\(more)[[shape]]\nprop = \"pieces\"\nat = [100, 100]\n"
        }
        let at = dir.appendingPathComponent("scene.liven")
        for (style, styles) in [("tug", nil), ("tooled", nil), ("liven", nil), ("paper", root.appendingPathComponent("Presets/tug/styles"))] as [(String, URL?)] {
            let drawing = try loadDrawing(text: scene(style), at: at, styles: styles)
            XCTAssertEqual(drawing.env.style.name, style)
            for (role, hex) in roles { XCTAssertEqual(try drawing.env.style.hex(role), hex, "\(role) in \(style)") }
        }
        let tug = try loadDrawing(text: scene("tug"), at: at)
        XCTAssertLessThan(Style.lightness(tug.env.style.ground.color), 0.5)
        XCTAssertEqual(try tug.env.style.hex("graphite"), "#363d48", "no dark-ground pair")
        let own = try loadDrawing(text: scene("tug", more: "[style.palette]\ngraphite = \"#112233\"\n"), at: at)
        XCTAssertEqual(try own.env.style.hex("graphite"), "#112233")
    }

    /// The example that shows the manner, the rocket and the gear at three sizes, draws in `default`.
    func testTheExampleDrawsInDefault() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let drawing = try loadDrawing(scene: root.appendingPathComponent("Examples/default.liven"))
        XCTAssertEqual(drawing.env.style.name, "default")
        XCTAssertEqual(try drawing.image(at: 0, panels: []).width, 1920)
    }

    /// The fixtures are never edited, so those that name `liven` name it still, and each loads in the old look.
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
            XCTAssertEqual(drawing.env.style.name, "liven", url.path)
            XCTAssertEqual(drawing.env.style.ground.color, "#1c1c1e", url.path)
        }
    }
}
