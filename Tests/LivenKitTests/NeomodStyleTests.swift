import XCTest
@testable import LivenKit

/// `neomod`, the third carried style: the mid-century console look, one look with no twin, carried as a style folder
/// and found, loaded and offered with no code naming it.
final class NeomodStyleTests: XCTestCase {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func folder() throws -> StyleFolder { try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" }) }
    private func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// The folder is carried, its one look is built in, and it is not in the fallback chain, so its cast is drawn only
    /// by a scene in it.
    func testTheFolderIsCarriedAndOffered() throws {
        XCTAssertEqual(try folder().looks, ["neomod"])
        XCTAssertTrue(Style.builtIn.contains("neomod"))
        XCTAssertFalse(Style.withheld.contains("neomod"))
        XCTAssertFalse(StyleCast.fallbacks.contains("neomod"))
    }

    /// The look is the one the spike settled: a flat slate ground, the palette by role, one hard shadow straight down,
    /// Plex Sans Condensed Bold, wobble 0 and the engraved label.
    func testTheLookLoadsWithItsPalette() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        XCTAssertEqual(style.name, "neomod")
        XCTAssertEqual(style.folder?.name, "neomod")
        XCTAssertNil(style.file, "a carried look has no file, so the app marks it built in")
        XCTAssertEqual(style.ground.color, "#5f7b86")
        XCTAssertEqual(style.ground.pattern, "plain")
        let palette = [
            "panel": "#5f7b86", "hood": "#283846", "plate": "#d9d2bd", "cream": "#f7ecd7", "steel": "#8d8e88",
            "black": "#1d1b18", "brass": "#c9a24a", "orange": "#f89a2b", "red": "#e2262c", "amber": "#f2b332",
            "yellow": "#e9c531", "green": "#3a8a58", "navy": "#2b3f63", "maroon": "#4b1a38", "pink": "#ff5d86",
            "turquoise": "#3fd0c2", "blue": "#1f5f9c", "letter": "#f4efe2", "skin": "#9ca5b1",
            "skin-gray": "#9ca5b1", "skin-yellow": "#ffcc4d",
            "white": "#f7ecd7", "gray": "#8d8e88", "ink": "#1d1b18",
        ]
        for (role, hex) in palette { XCTAssertEqual(try style.hex(role), hex, role) }
        XCTAssertNil(style.twin)
        XCTAssertFalse(style.toml.contains("twin = "))
        // It carries a second ground, which a scene takes with `use`: the same look, the ground alone changed.
        XCTAssertEqual(style.ground.second, "#2f4f5a")
        XCTAssertEqual(style.ground.use, "first")
        let second = try Style.load(name: "neomod", dir: nil, overrides: ["ground": ["use": "second"]])
        XCTAssertEqual(second.ground.color, "#2f4f5a")
        XCTAssertEqual(second.ground.first, "#5f7b86")
        XCTAssertEqual(try second.hex("hood"), try style.hex("hood"))
        XCTAssertEqual(try Style.load(name: "tooled", dir: nil, overrides: ["ground": ["use": "second"]]).ground.color, "#2f3d33")
        // A style with one ground is drawn on it whichever is asked for.
        let one = try Style.load(name: "default", dir: nil, overrides: ["ground": ["use": "second"]])
        XCTAssertEqual(one.ground.color, try Style.load(name: "default", dir: nil, overrides: [:]).ground.color)
        XCTAssertThrowsError(try Style.load(name: "neomod", dir: nil, overrides: ["ground": ["use": "third"]]))
        XCTAssertEqual(style.shadow.dy, -6)
        XCTAssertEqual(style.shadow.blur, 0)
        XCTAssertEqual(style.shadow.alpha, 0.28)
        XCTAssertEqual(style.font, "IBMPlexSansCond-Bold")
        XCTAssertEqual(style.drawing.wobble, 0)
        XCTAssertEqual(style.drawing.height, 240)
        XCTAssertEqual(style.label.wordCase, .upper)
        XCTAssertEqual(style.label.tracking, 240)
        XCTAssertEqual(style.label.color, "letter")
        XCTAssertEqual(style.label.least, 96)
        XCTAssertEqual(style.label.type(at: 240), 19)
        XCTAssertEqual(style.label.type(at: 96), 10)
    }

    /// Neomod's manner is `docs/neomod.md`, carried byte for byte, with the name, rules and shape the assistant is told
    /// in a sentence, and its known gaps under the heading the assistant's copy is cut at.
    func testTheMannerIsTheDocsCopy() throws {
        let url = try folder().url
        let text = try text(url.appendingPathComponent("manner.md"))
        XCTAssertEqual(text, try self.text(root.appendingPathComponent("docs/neomod.md")))
        XCTAssertTrue(text.contains("\n## Known gaps in the engine\n"))
        let manner = try TOML.parse(try self.text(url.appendingPathComponent("manner.toml")))
        XCTAssertEqual(Set(manner.keys), ["name", "rules", "shape"])
        XCTAssertEqual(manner["name"] as? String, "Neomod")
        let resolved = try XCTUnwrap(Manner.resolve(style: "neomod", styles: nil))
        XCTAssertEqual(resolved.manner.name, "Neomod")
        XCTAssertTrue(resolved.own)
        XCTAssertNotNil(resolved.manner.starter)
    }

    /// The starter is a prop New Prop… can write: with its name put in, it checks, and drawn on the look's ground it
    /// takes its full form at 240, its small form at 48 and its mark at 24, each with fewer parts.
    func testTheStarterDrawsInItsThreeForms() throws {
        let starter = try text(try folder().url.appendingPathComponent("starter.toml"))
        XCTAssertTrue(starter.contains("label = \"{{name}}\""))
        let filled = starter.replacingOccurrences(of: "{{name}}", with: "plate")
        XCTAssertEqual(try PropFile(name: "plate", text: filled).label, "plate")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("neomod-starter-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("props/plate.toml")
        try filled.write(to: file, atomically: true, encoding: .utf8)
        var counts: [Int] = []
        for size in [240.0, 48, 24] {
            let drawing = try loadDrawing(prop: file, style: "neomod", size: size)
            XCTAssertEqual(drawing.env.style.name, "neomod")
            XCTAssertNotNil(try drawing.image(at: 0, panels: []), "\(size)")
            counts.append(drawing.layout(at: 0).items.count)
        }
        XCTAssertGreaterThan(counts[0], counts[1])
        XCTAssertGreaterThan(counts[1], counts[2])
    }

    /// The example that shows the manner, five of the cast at three sizes with one light coming on, draws in
    /// `neomod`: the pilot lamp is out at the start and lit by the end.
    func testTheExampleDrawsInNeomod() throws {
        let drawing = try loadDrawing(scene: root.appendingPathComponent("Examples/neomod.liven"))
        XCTAssertEqual(drawing.env.style.name, "neomod")
        XCTAssertEqual(try drawing.image(at: 0, panels: []).width, 1920)
        for id in ["lamp", "halo"] {
            let run = try XCTUnwrap(drawing.run(of: .named(id), key: "opacity"), id)
            XCTAssertEqual(run.value(at: 0)?.description, "0", id)
            XCTAssertEqual(run.value(at: 1.5)?.description, "1", id)
        }
        // Each member it uses is Neomod's own: a prop of the name beside the example would be drawn in its place.
        let scene = try text(root.appendingPathComponent("Examples/neomod.liven"))
        let used = Set(scene.split(separator: "\n").filter { $0.hasPrefix("prop = \"") }.map { String($0.dropFirst(8).dropLast()) })
        XCTAssertEqual(used, ["lock", "clock", "robot", "lady", "dog"])
        for name in used {
            XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("Examples/props/\(name).toml").path), "\(name) is shadowed beside the example")
            XCTAssertEqual(StyleFolder.holding(member: try XCTUnwrap(StyleCast.of(look: "neomod", styles: nil).file(named: name)))?.name, "neomod", name)
        }
    }

    static let cast = ["adult", "arrow", "boy", "butterfly", "cat", "chat", "check", "chip", "clock", "clownfish", "code", "cross", "crow", "document", "dog", "duck", "dude", "elder", "face", "flamingo", "folder", "frog", "gal", "gear", "gent", "girl", "grandma", "grandpa", "heart", "horse", "hummingbird", "kid", "lady", "laptop", "lock", "neighbor", "neighbor-man", "neighbor-woman", "owl", "rabbit", "relative", "robot", "rocket", "rooster", "snake", "turtle", "wallaby"]

    /// The scene in `style` using the member `name` at `size` px, with no label.
    private func use(_ name: String, in style: String, size: Double = 240) throws -> Scene {
        let text = "size = [960, 540]\nend = 1\n[style]\nname = \"\(style)\"\n[[shape]]\nprop = \"\(name)\"\nat = [480, 270]\nsize = \(size)\n"
        let at = FileManager.default.temporaryDirectory.appendingPathComponent("neomod-\(UUID().uuidString)/scene.liven")
        return try XCTUnwrap(try loadDrawing(text: text, at: at) as? Scene, "\(name) in \(style)")
    }

    /// The style's cast is the members its folder holds, each a prop with its label, a note, `height = 240`,
    /// `lines = "scale"` and its small and mark forms, under 80 and 32.
    func testTheCastIsItsFoldersMembers() throws {
        let folder = try folder()
        XCTAssertEqual(folder.members.sorted(), Self.cast)
        for name in Self.cast {
            let file = try XCTUnwrap(folder.member(name))
            let prop = try PropFile(name: name, text: try text(file))
            XCTAssertEqual(prop.label, name)
            let about = try XCTUnwrap(prop.about, name)
            XCTAssertTrue(about.hasPrefix("a ") || about.hasPrefix("an "), name)
            XCTAssertTrue(try XCTUnwrap(prop.about, name).contains(" in the Neomod manner: "), name)
            XCTAssertEqual(Dictionary(uniqueKeysWithValues: prop.forms.map { ($0.name, $0.under) }), ["small": 80, "mark": 32], name)
            XCTAssertEqual(prop.forms.map(\.height), [240, 240], name)
            XCTAssertTrue(try text(file).contains("\nheight = 240\nlines = \"scale\"\n"), name)
        }
    }

    /// Every member loads in `neomod` at 240, 96, 48 and 24 px and takes the form its size calls for: the full form,
    /// less what `shed_below` leaves out, at 240 and 96, the small form at 48 and the mark at 24, counted by the
    /// shapes each form writes. Each shape drawn says what box holds it.
    func testEveryMemberTakesItsFormAtEachSize() throws {
        for name in Self.cast {
            let text = try text(try XCTUnwrap(try folder().member(name)))
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            // The shapes a form writes: one for each header, or `each` of them where the header's table says so.
            func count(_ header: String) -> Int {
                var total = 0, inForm = false
                for line in lines {
                    if line.hasPrefix("[") { inForm = line.hasPrefix(header); if inForm { total += 1 } }
                    if inForm, line.hasPrefix("each = "), let n = Int(line.dropFirst(7)) { total += n - 1 }
                }
                return total
            }
            // A full-form shape's `shed_below`, read from the lines after its header up to the next header.
            var shed: [Double] = []
            var inFull = false
            for line in lines {
                if line.hasPrefix("[") { inFull = line.hasPrefix("[[shape]]") }
                if inFull, line.hasPrefix("shed_below = "), let v = Double(line.dropFirst(13).prefix { $0.isNumber || $0 == "." }) { shed.append(v) }
            }
            let expected: [(Double, Int)] = [
                (240, count("[[shape]]") - shed.filter { $0 > 240 }.count),
                (96, count("[[shape]]") - shed.filter { $0 > 96 }.count),
                (48, count("[[form.small.shape]]")),
                (24, count("[[form.mark.shape]]")),
            ]
            for (size, shapes) in expected {
                let s = try use(name, in: "neomod", size: size)
                let drawn = s.actors.compactMap(\.shape)
                XCTAssertEqual(drawn.count, shapes, "\(name) at \(size)")
                let frame = ShapeFrame(w: 100, h: 100, alpha: 1, morph: 0, sinceLand: 0, t: 0, land: 0, gone: .infinity, restW: 100, typed: nil)
                for shape in drawn { XCTAssertNotNil(shape.extent(frame, s.env), "\(name) at \(size) has a shape with no extent") }
                XCTAssertNotNil(try s.image(at: 0, panels: []), "\(name) at \(size)")
            }
        }
    }

    /// A scene in `neomod` draws the style's own member for each of its names, which cover every built-in name; a
    /// scene in `tooled` or `default` draws its own folder's, or the fallback chain's, and never Neomod's.
    func testAStylesOwnMemberWinsOverTheFallbacks() throws {
        let neomod = StyleCast.of(look: "neomod", styles: nil)
        XCTAssertEqual(neomod.folders.map(\.name), ["neomod", "default", "tooled"], "its own, then the fallback chain's folders that hold a cast")
        for name in Self.cast { XCTAssertEqual(StyleFolder.holding(member: try XCTUnwrap(neomod.file(named: name)))?.name, "neomod", name) }
        func chainHolder(_ name: String) -> String? { StyleCast.fallback.folders.first { $0.member(name) != nil }?.name }
        // Neomod holds every name of the fallback cast, so a Neomod scene draws none of the built-in names from the
        // chain: each is Neomod's own and draws.
        for name in BuiltInProps.names {
            XCTAssertEqual(StyleFolder.holding(member: try XCTUnwrap(neomod.file(named: name)))?.name, "neomod", name)
            XCTAssertFalse(try use(name, in: "neomod").actors.compactMap(\.shape).isEmpty, name)
        }
        // Neomod's members do not leak into other looks: a look draws its own folder's member where it has one, else
        // the fallback chain's.
        for look in ["tooled", "default", "tug"] {
            let cast = StyleCast.of(look: look, styles: nil)
            XCTAssertFalse(cast.folders.contains { $0.name == "neomod" }, look)
            for name in ["clock", "document", "folder", "lock", "robot"] {
                let own = StyleFolder.carried.first { $0.name == look }?.member(name) != nil ? look : nil
                let holder = try XCTUnwrap(own ?? chainHolder(name), "\(name) in \(look)")
                XCTAssertEqual(StyleFolder.holding(member: try XCTUnwrap(cast.file(named: name)))?.name, holder, "\(name) in \(look)")
                XCTAssertEqual(try use(name, in: look).actors.compactMap(\.shape).count, try use(name, in: holder).actors.compactMap(\.shape).count, "\(name) in \(look)")
            }
        }
        XCTAssertFalse(BuiltInProps.names.contains("rocket"), "the fallback cast is unchanged")
    }

    /// The three of Neomod's members no other style holds, each rigged by its kind: the chat a sign whose bubble is a
    /// `face` slot with a stand-in, the gear a wheel that turns, the rocket a flame that goes out and is lit again.
    static let ownRigs: [(name: String, params: [String], parts: [String], slots: [String], poses: [String], gestures: [String])] = [
        ("chat", ["stand_in"], ["board", "content"], ["face"], [], ["pulse", "shake"]),
        ("gear", [], ["wheel"], [], [], ["turn"]),
        ("rocket", [], ["flame"], [], ["off"], ["flicker"]),
    ]

    /// Each carries its rig's names; each pose draws alone; a scene that takes each use to each pose and back and
    /// plays each gesture loads with no rig note; and the chat's `stand_in = 0` hides its bulbs at the full form alone.
    func testTheStylesOwnMembersAreRiggedByTheirKind() throws {
        var scene = "size = [1920, 1080]\nfps = 30\nend = 6\n[style]\nname = \"neomod\"\n"
        for (i, rig) in Self.ownRigs.enumerated() {
            let url = try XCTUnwrap(try folder().member(rig.name))
            let prop = try PropFile(contentsOf: url)
            XCTAssertEqual(prop.params.sorted(), rig.params, rig.name)
            XCTAssertEqual(prop.parts.sorted(), rig.parts, rig.name)
            XCTAssertEqual(prop.slots.map(\.name).sorted(), rig.slots, rig.name)
            XCTAssertEqual(prop.poses.sorted(), rig.poses, rig.name)
            XCTAssertEqual(prop.gestures.sorted(), rig.gestures, rig.name)
            for pose in ["rest"] + rig.poses {
                XCTAssertNotNil(try loadDrawing(prop: url, style: "neomod", size: 240, pose: pose).image(at: 0, panels: []), "\(rig.name) at \(pose)")
            }
            let plays = rig.gestures.enumerated().map { "{ gesture = \"\($1)\", at = \(3.0 + Double($0) * 0.8) }" }
            scene += "\n[[shape]]\nprop = \"\(rig.name)\"\nid = \"\(rig.name)-use\"\nat = [\(300 + i * 500), 400]\nsize = 240\nplay = [\(plays.joined(separator: ", "))]\n"
            for pose in rig.poses {
                scene += "\n[[go]]\nuse = \"\(rig.name)-use\"\nto = \"\(pose)\"\nat = 0.2\ndur = 0.5\n"
                scene += "\n[[go]]\nuse = \"\(rig.name)-use\"\nto = \"rest\"\nat = 1.2\ndur = 0.5\n"
            }
        }
        scene += "\n[[shape]]\nkind = \"text\"\nin = \"chat-use/face\"\ntext = \"Hi\"\nat = [0, 0]\nsize = 40\n"
        let at = FileManager.default.temporaryDirectory.appendingPathComponent("neomod-rigs-\(UUID().uuidString)/scene.liven")
        let s = try XCTUnwrap(try loadDrawing(text: scene, at: at) as? Scene)
        XCTAssertEqual(s.rigNotes, [])
        XCTAssertNotNil(try s.image(at: 3.2, panels: []))
        // The chat's stand-in hides by its param at the full form, and stays in its smaller forms.
        let chat = try XCTUnwrap(try folder().member("chat"))
        func showing(_ s: Scene) throws -> Int { try s.actors.filter { try XCTUnwrap(s.pose($0, 0)).0.opacity > 0 }.count }
        let full = try showing(loadDrawing(prop: chat, style: "neomod", size: 240))
        let blank = try showing(loadDrawing(prop: chat, style: "neomod", size: 240, with: ["stand_in": 0]))
        XCTAssertGreaterThan(blank, 0)
        XCTAssertLessThan(blank, full)
        XCTAssertEqual(try showing(loadDrawing(prop: chat, style: "neomod", size: 48, with: ["stand_in": 0])), try showing(loadDrawing(prop: chat, style: "neomod", size: 48)))
    }
}
