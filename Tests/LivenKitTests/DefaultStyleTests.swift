import XCTest
@testable import LivenKit

/// `default`, the built-in look Liven's own scenes are drawn in, and `liven`, the old look it was before it was
/// redrawn, carried so the scenes drawn for it still draw as they did, and never offered.
final class DefaultStyleTests: XCTestCase {
    override func setUpWithError() throws { try requireCarried("default", "liven") }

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
        XCTAssertEqual(style.ground.color, "#66524E")
        XCTAssertEqual(style.ground.pattern, "plain", "Default's ground is one flat color, unruled")
        XCTAssertEqual(style.ground.second, "#cfd6dd", "and a light second ground a scene may take")
        XCTAssertEqual(try Style.load(name: "default", dir: nil, overrides: ["ground": ["use": "second"]]).ground.color, "#cfd6dd")
        let palette = [
            "paper": "#fbfcfd", "steel": "#9ca5b1", "graphite": "#363d48", "letter": "#363d48", "signal": "#2f6bd8",
            "blue": "#2f6bd8", "blue-dark": "#2252a8", "teal": "#1a9e9a", "green": "#2a9a5c", "amber": "#f0a531",
            "amber-dark": "#b97a17", "yellow": "#f2c530", "orange": "#e8722c", "red": "#dd4338", "pink": "#de5682",
            "violet": "#7457d8", "white": "#fbfcfd", "gray": "#9ca5b1", "ink": "#363d48",
            // A person's skin is the yellow unless a sprite says otherwise, the user's choice on the darker ground.
            "skin-gray": "#9ca5b1", "skin-yellow": "#f7c23e", "skin": "#f7c23e",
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
        // The names read on each ground: `paper` on the taupe, `letter` on the light second ground.
        XCTAssertEqual(style.label.color, "paper")
        XCTAssertEqual(style.label.second, "letter")
        XCTAssertEqual(try Style.load(name: "default", dir: nil, overrides: ["ground": ["use": "second"]]).label.color, "letter")
        for (ground, role) in [(style.ground.color, style.label.color), (try XCTUnwrap(style.ground.second), "letter")] {
            XCTAssertGreaterThan(abs(Style.lightness(ground) - Style.lightness(try style.hex(role))), 0.4, "the label in `\(role)` reads on \(ground)")
        }
        XCTAssertEqual(style.label.least, 96)
        XCTAssertEqual(style.label.type(at: 240), 19)
        XCTAssertEqual(style.label.type(at: 96), 10)
        // Its ground is the darker warm taupe the user chose on 2026-11-27, in place of the light gray, which is its second.
        XCTAssertLessThan(Style.lightness(style.ground.color), 0.5)
        XCTAssertGreaterThanOrEqual(Style.lightness(try XCTUnwrap(style.ground.second)), 0.5)
        XCTAssertFalse(style.toml.contains("twin = "))
    }

    /// A cast member drawn in default's own roles, `paper`, `steel`, `graphite` and `signal`, loads in any look, each role
    /// at default's one value whatever the ground (the brief's B04; there is no dark-ground pair), and a style's own
    /// role of the name still wins.
    func testACastMemberInDefaultsRolesLoadsInAnyLook() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("default-roles-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let roles = ["paper": "#fbfcfd", "steel": "#9ca5b1", "graphite": "#363d48", "signal": "#2f6bd8"]
        var castMember = "[params]\n"
        for (i, role) in roles.keys.sorted().enumerated() {
            castMember += "[[shape]]\nkind = \"disc\"\ncolor = \"\(role)\"\nat = [\(i * 50), 0]\nsize = 40\n"
        }
        try castMember.write(to: dir.appendingPathComponent("props/pieces.toml"), atomically: true, encoding: .utf8)
        func scene(_ style: String, more: String = "") -> String {
            "size = [400, 200]\nend = 1\n[style]\nname = \"\(style)\"\n\(more)[[shape]]\ncast-member = \"pieces\"\nat = [100, 100]\n"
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

    private func castFolder() throws -> StyleFolder { try XCTUnwrap(StyleFolder.carried.first { $0.name == "default" }) }

    /// `default`'s members, each cast member file of its `props/`.
    private func members() throws -> [URL] {
        let props = try XCTUnwrap(try castFolder().props, "default has a cast")
        let files = try FileManager.default.contentsOfDirectory(at: props, includingPropertiesForKeys: nil).filter { $0.pathExtension == "toml" }
        XCTAssertFalse(files.isEmpty)
        return files.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Each member of `default`'s cast is drawn in the Default manner by its text: its note says so, its full form
    /// is 240 with `lines = "scale"`, its small and mark forms are under 80 and 32 drawn in the same 240 units, and no
    /// piece has a line, a light edge or a shadow (every shape says `shadow = false` itself or through the template
    /// its `like` names).
    func testTheCastIsDrawnInTheManner() throws {
        for url in try members() {
            let name = url.lastPathComponent
            let text = try String(contentsOf: url, encoding: .utf8)
            let castMember = try CastMemberFile(contentsOf: url)
            XCTAssertTrue(castMember.about?.contains(" in the Default manner: ") == true, name)
            XCTAssertEqual(Dictionary(uniqueKeysWithValues: castMember.forms.map { ($0.name, $0.under) }), ["small": 80, "mark": 32], name)
            XCTAssertEqual(castMember.forms.map(\.height), [240, 240], name)
            XCTAssertTrue(text.contains("\nheight = 240\nlines = \"scale\""), name)
            XCTAssertFalse(text.contains("edge = true"), name)
            XCTAssertFalse(text.contains("stroke ="), name)
            // Each block's `like` and `shadow`, by its header.
            var templates: [String: Bool] = [:]
            var blocks: [(header: String, like: String?, flat: Bool)] = []
            var header = ""
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                let l = line.trimmingCharacters(in: .whitespaces)
                if l.hasPrefix("[") {
                    header = String(l.prefix { $0 != "#" }).trimmingCharacters(in: .whitespaces)
                    if header == "[[shape]]" || (header.hasPrefix("[[form.") && header.hasSuffix(".shape]]")) { blocks.append((header, nil, false)) }
                    continue
                }
                let flat = l.hasPrefix("shadow = false")
                if header.hasPrefix("[template.") {
                    let t = String(header.dropFirst(10).dropLast())
                    if flat { templates[t] = true }
                } else if !blocks.isEmpty, header == blocks[blocks.count - 1].header {
                    if flat { blocks[blocks.count - 1].flat = true }
                    if l.hasPrefix("like = \"") { blocks[blocks.count - 1].like = String(l.dropFirst(8).prefix { $0 != "\"" }) }
                }
            }
            XCTAssertFalse(blocks.isEmpty, name)
            for (i, b) in blocks.enumerated() {
                XCTAssertTrue(b.flat || b.like.map { templates[$0] == true } == true, "\(name): \(b.header) #\(i) says no `shadow = false`")
            }
        }
    }

    /// Every member of `default`'s cast takes its form at each size in `default`: every full-form shape at 240 and
    /// 96, its small form's at 48 and its mark form's at 24, each with a box and drawn.
    func testEveryMemberTakesItsFormAtEachSize() throws {
        for url in try members() {
            let name = url.deletingPathExtension().lastPathComponent
            let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false)
            // A block's shapes: one, or as many as its `each` makes.
            func count(_ header: String) -> Int {
                var n = 0
                var inBlock = false
                for line in lines {
                    if line.hasPrefix("[") { inBlock = line.hasPrefix(header); if inBlock { n += 1 }; continue }
                    if inBlock, line.hasPrefix("each = "), let each = Int(line.dropFirst(7).prefix { $0.isNumber }) { n += each - 1 }
                }
                return n
            }
            for (size, shapes) in [(240.0, count("[[shape]]")), (96, count("[[shape]]")), (48, count("[[form.small.shape]]")), (24, count("[[form.mark.shape]]"))] {
                let text = "size = [960, 540]\nend = 1\n[style]\nname = \"default\"\n[[shape]]\ncast-member = \"\(name)\"\nat = [480, 270]\nsize = \(size)\n"
                let at = FileManager.default.temporaryDirectory.appendingPathComponent("default-cast-\(UUID().uuidString)/scene.liven")
                let s = try XCTUnwrap(try loadDrawing(text: text, at: at) as? Scene, "\(name) at \(size)")
                let drawn = s.actors.compactMap(\.shape)
                XCTAssertEqual(drawn.count, shapes, "\(name) at \(size)")
                // Each shape in the frame the scene gives it at rest, which hands a path built by `op` its outline.
                for a in s.actors where a.shape != nil {
                    let (pose, since) = try XCTUnwrap(s.framePose(a, 0), "\(name) at \(size) has a shape not in the frame")
                    let frame = s.shapeFrame(a, pose, since: since, at: 0, shown: nil, scale: 1)
                    XCTAssertNotNil(a.shape?.extent(frame, s.env), "\(name) at \(size) has a shape with no extent")
                }
                XCTAssertNotNil(try s.image(at: 0, panels: []), "\(name) at \(size)")
            }
        }
    }
}
