import XCTest
@testable import LivenKit

/// The cast members Liven carries: found by name after the scene's own, drawn in the underlay's colors in any look, and their
/// name drawn under a use that asks for it.
final class BuiltInCastMembersTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-builtin-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    /// A scene in `style` using the flamingo at `size` px, with `extra` keys on the use, beside `scratch`.
    private func scene(style: String = "liven", size: Double = 320, use extra: String = "", more: String = "") throws -> Scene {
        let text = "size = [960, 540]\nend = 1\n[style]\nname = \"\(style)\"\n\(more)\n[[shape]]\ncast-member = \"flamingo\"\nat = [480, 270]\nsize = \(size)\n\(extra)"
        return try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene)
    }

    private func words(_ s: Scene) -> [String] {
        s.actors.compactMap { ($0.shape as? Word)?.text }
    }

    /// No built-in redraws an outline by morphing its `d`: a moving thing is redrawn by the style's wobble.
    func testNoBuiltInFakesAWobbleByMorphing() throws {
        func movesSettingD(_ v: Any, _ path: String) -> [String] {
            if let t = v as? [String: Any] {
                var out: [String] = []
                if let move = t["move"] {
                    let acts = (move as? [[String: Any]]) ?? [(move as? [String: Any]) ?? [:]]
                    if acts.contains(where: { $0["d"] != nil }) { out.append(path) }
                }
                for (k, sub) in t where k != "move" { out += movesSettingD(sub, "\(path).\(k)") }
                return out
            }
            if let a = v as? [Any] { return a.enumerated().flatMap { movesSettingD($0.element, "\(path)[\($0.offset)]") } }
            return []
        }
        // The walk finds a morph where one is written, in a list of acts or a lone one.
        let faked = try SceneFile(text: "[template.body]\nkind = \"path\"\nmove = [{ at = 0, dur = 0.1, d = \"M 0 0 L 1 1\" }]\n\n[[shape]]\nkind = \"path\"\nmove = { at = 0, dur = 1, d = \"M 0 0 L 2 2\" }\n")
        XCTAssertEqual(movesSettingD(try XCTUnwrap(faked.value(at: try SceneFile.Address(parsing: "template"))), "template"), ["template.body"])
        XCTAssertEqual(movesSettingD(try XCTUnwrap(faked.value(at: try SceneFile.Address(parsing: "shape"))), "shape"), ["shape[0]"])
        var checked = 0
        for name in BuiltInCastMembers.names {
            let file = try SceneFile(text: try XCTUnwrap(BuiltInCastMembers.text(name)))
            for key in ["shape", "template", "form", "group"] {
                guard let v = file.value(at: try SceneFile.Address(parsing: key)) else { continue }
                XCTAssertEqual(movesSettingD(v, key), [], name)
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, BuiltInCastMembers.names.count, "every built-in's shapes and templates were read")
    }

    func testABuiltInIsFoundFromASceneWithNoCastMembersFolder() throws {
        XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("props").path))
        // Neomod's flamingo, the fallback chain's, in `liven`, which has no cast of its own.
        let s = try scene(style: "liven")
        XCTAssertGreaterThan(s.actors.filter { $0.shape != nil }.count, 1, "Neomod's flamingo, its shapes drawn at 320 px")
        // Every built-in reads as a cast member file and loads in each built-in look.
        for name in BuiltInCastMembers.names {
            let castMember = try CastMemberFile(name: name, text: try XCTUnwrap(BuiltInCastMembers.text(name)))
            XCTAssertNotNil(castMember.about, name)
            XCTAssertNotNil(castMember.label, name)
            for look in Style.builtIn {
                let text = "size = [400, 400]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\ncast-member = \"\(name)\"\nat = [200, 200]\nlabel = true\n"
                XCTAssertNoThrow(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")), "\(name) in \(look)")
            }
        }
    }

    /// A cast member and a shape kind may share a name, as `star` does: a scene writes the member as `cast-member = "star"`
    /// and the shape as `kind = "star"`, two keys that never meet, so one scene draws both, each as itself.
    func testAMemberAndAShapeKindShareTheNameStar() throws {
        XCTAssertTrue(BuiltInCastMembers.names.contains("star"))
        XCTAssertTrue(ShapeKinds.all.contains { $0.name == "star" })
        for look in ["neomod"] {
            let text = "size = [600, 300]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\ncast-member = \"star\"\nat = [150, 150]\nsize = 240\n[[shape]]\nkind = \"star\"\npoints = 5\ncolor = \"blue\"\nat = [450, 150]\nsize = [200, 200]\n"
            let s = try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene, look)
            let shapes = s.actors.compactMap(\.shape)
            XCTAssertEqual(shapes.filter { $0 is StarShape }.count, 1, "the one shape of kind `star` in \(look)")
            XCTAssertGreaterThan(shapes.count, 1, "the member `star` draws its own shapes too in \(look)")
        }
    }

    /// `play` is a member's name and the key a use plays a gesture by; the two never meet, since a use names its member
    /// by `cast-member`, so a use of the member `play` plays its own `press` in every style.
    func testAMemberNamedPlayPlaysItsGestures() throws {
        XCTAssertTrue(BuiltInCastMembers.names.contains("play"))
        for look in ["neomod"] {
            let text = "size = [300, 300]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\ncast-member = \"play\"\nid = \"button\"\nat = [150, 150]\nsize = 240\nplay = [{ gesture = \"press\", at = 0.2 }]\n"
            let s = try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene, look)
            XCTAssertEqual(s.rigNotes, [], look)
            func board(at t: Double) throws -> Double {
                try XCTUnwrap(s.layout(at: t).items.first { $0.kind == .group("button/board") }?.outline, "the board in \(look)").y
            }
            XCTAssertGreaterThan(try board(at: 0.4), try board(at: 0.1) + 4, "`press` sinks the cap in \(look)")
        }
    }

    func testTheScenesOwnCastMemberOfTheNameWins() throws {
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "height = 100\n[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"#00ff00\"\nat = [0, 0]\nsize = 100\n"
            .write(to: props.appendingPathComponent("flamingo.toml"), atomically: true, encoding: .utf8)
        let s = try scene(size: 100)
        XCTAssertEqual(s.actors.filter { $0.shape != nil }.count, 1)
    }

    func testAMissNamesBothPlaces() {
        let text = "size = [400, 400]\nend = 1\n[[shape]]\ncast-member = \"my-unicorn\"\nat = [200, 200]\n"
        let said = message { _ = try loadDrawing(text: text, at: self.scratch.appendingPathComponent("scene.liven")) }
        XCTAssertTrue(said.contains("no cast member `my-unicorn`"), said)
        XCTAssertTrue(said.contains(scratch.appendingPathComponent("props/my-unicorn.toml").path), said)
        XCTAssertTrue(said.contains("and in the cast of style `tug` and its fallbacks: " + BuiltInCastMembers.names.joined(separator: ", ")), said)
        // The names are listed in order.
        XCTAssertEqual(BuiltInCastMembers.names, BuiltInCastMembers.names.sorted())
    }

    /// In a look without the underlay's colors, a built-in takes them from under the style: Neomod's, and Tooled's
    /// former roles under them; a style's own color wins.
    func testABuiltInBorrowsTheUnderlaysColorsAndTheStylesOwnWin() throws {
        for look in ["liven", "tug"] {
            let s = try scene(style: look)
            XCTAssertEqual(try s.env.style.hex("hide"), "#d39a55", look)
            XCTAssertEqual(try s.env.style.hex("peony"), "#f5a8c8", look)
            // On a dark ground the borrowed letters are Neomod's, and the light edge Tooled's former one.
            XCTAssertEqual(try s.env.style.hex("edge"), "#b48c5a", look)
            XCTAssertEqual(try s.env.style.hex("letter"), Style.underlay["letter"], look)
            XCTAssertEqual(try s.env.style.hex("brass"), Style.underlay["brass"], look)
            // The look's own roles are not touched.
            XCTAssertEqual(try s.env.style.hex("blue"), try Style.load(name: look, dir: nil, overrides: [:]).hex("blue"), look)
            XCTAssertNil(s.env.style.palette["hide"], "a borrowed color is not the palette's")
        }
        let own = try scene(more: "[style.palette]\npeony = \"#00ff00\"\n")
        XCTAssertEqual(try own.env.style.hex("peony"), "#00ff00")
        // Tooled, from the preset, borrows only the roles it lacks, Neomod's own among them.
        let tooled = try scene(style: TooledPreset.name).env.style
        XCTAssertEqual(Set(tooled.borrowed.keys), Set(Style.underlay.keys).subtracting(tooled.palette.keys))
        XCTAssertTrue(tooled.borrowed.keys.contains("brass"))
        XCTAssertNil(tooled.borrowed["hide"], "Tooled's own `hide` is its palette's")
    }

    /// A cast member of the user's own drawn in Tooled's colors, from before Tooled was retired, loads in any look,
    /// with no built-in beside it: the colors
    /// are every style's, under its own. (Before, such a cast member was refused unless the scene also used a built-in
    /// member; the rule was reversed, since New Cast Member… and the assistant write members in these colors.) A color
    /// neither the style nor the underlay has is refused as ever.
    func testAUserCastMemberInTooledsColorsDrawsInAnyLookAndAnUnknownColorIsRefused() throws {
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"hide\"\nat = [0, 0]\nsize = 40\n"
            .write(to: props.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 400]\nend = 1\n[style]\nname = \"liven\"\n[[shape]]\ncast-member = \"spot\"\nat = [200, 200]\n"
        let drawn = try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene)
        XCTAssertEqual(try drawn.env.style.hex("hide"), "#d39a55")
        XCTAssertNil(drawn.env.style.palette["hide"], "a borrowed color is not the palette's")
        try "[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"mauve\"\nat = [0, 0]\nsize = 40\n"
            .write(to: props.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let said = message { _ = try loadDrawing(text: text, at: self.scratch.appendingPathComponent("scene.liven")) }
        XCTAssertTrue(said.contains("no color or gradient `mauve` in style `liven`"), said)
    }

    /// A copy of a built-in member beside the scene, edited, still draws in a look without Neomod's colors.
    func testAnEditedCopyOfABuiltInDrawsInAnyLook() throws {
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        let edited = try XCTUnwrap(BuiltInCastMembers.text("lock")) + "\n# edited\n"
        try edited.write(to: props.appendingPathComponent("lock.toml"), atomically: true, encoding: .utf8)
        for look in ["liven", "tug", "neomod"] {
            let text = "size = [400, 400]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\ncast-member = \"lock\"\nat = [200, 200]\n"
            XCTAssertNoThrow(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")), look)
            XCTAssertNoThrow(try loadDrawing(castMember: props.appendingPathComponent("lock.toml"), style: look), "alone in \(look)")
        }
    }

    /// A use inside a scaled group is drawn that much smaller, which counts toward the form it takes. Drawn in Tooled,
    /// from the preset, whose flamingo sheds its feathers below 160 px.
    func testAUseInAScaledGroupTakesTheFormOfTheHeightItIsDrawnAt() throws {
        func shapes(_ scale: String) throws -> Int {
            let text = "size = [960, 540]\nend = 1\n[style]\nname = \"\(TooledPreset.name)\"\n[group.row]\nat = [480, 270]\n\(scale)\n[[shape]]\ncast-member = \"flamingo\"\nin = \"row\"\nat = [0, 0]\nsize = 320\n"
            return try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene).actors.filter { $0.shape != nil }.count
        }
        let small = try scene(style: TooledPreset.name, size: 48).actors.filter { $0.shape != nil }.count
        XCTAssertEqual(try shapes(""), 21, "the full form in an unscaled group")
        XCTAssertNotEqual(small, 21)
        XCTAssertEqual(try shapes("scale = 0.15"), small, "320 px in a group at 0.15 is 48 px in the frame: the small form")
    }

    /// A built-in member's file, in its style's cast in the engine's bundle, reads as the member through the engine's
    /// own readers of a cast member file; a file of the same name beside a scene is no member.
    func testAMemberFileReadsAsTheMember() throws {
        let file = BuiltInCastMembers.file(named: "clock")
        XCTAssertEqual(BuiltInCastMembers.name(of: file), "clock")
        XCTAssertNil(BuiltInCastMembers.name(of: scratch.appendingPathComponent("props/clock.toml")))
        XCTAssertNil(BuiltInCastMembers.name(of: BuiltInCastMembers.folder.appendingPathComponent("my-unicorn.toml")))
        XCTAssertEqual(try CastMemberFile(contentsOf: file).label, "clock")
        XCTAssertNoThrow(try loadDrawing(castMember: file))
    }

    /// The name is drawn under a use that asks for it at 96 px and up, in capitals, in `letter`, and never below.
    func testTheNameIsDrawnOnRequestAt96PxAndUp() throws {
        XCTAssertEqual(words(try scene()), [], "no label unless the use asks")
        XCTAssertEqual(words(try scene(use: "label = true")), ["FLAMINGO"])
        XCTAssertEqual(words(try scene(size: 96, use: "label = true")), ["FLAMINGO"])
        XCTAssertEqual(words(try scene(size: 95, use: "label = true")), [])
        XCTAssertEqual(words(try scene(size: 48, use: "label = true")), [])
        // It stands under Tooled's flamingo's foot, not over it: the foot is 150 px below the cast member's origin at 320 px.
        let s = try scene(style: TooledPreset.name, use: "label = true")
        let label = try XCTUnwrap(s.actors.first { $0.shape is Word })
        XCTAssertGreaterThan(label.y, 150)
        XCTAssertLessThan(label.y, 200)
        // A cast member that carries no word cannot be asked for one.
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "[params]\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 40\n".write(to: props.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 400]\nend = 1\n[[shape]]\ncast-member = \"spot\"\nat = [200, 200]\nlabel = true\n"
        XCTAssertTrue(message { _ = try loadDrawing(text: text, at: self.scratch.appendingPathComponent("scene.liven")) }.contains("carries no `label`"))
    }

    /// A shape's `at` places its pivot, so the label stands under the foot of a bar stood on its foot, as
    /// `bar-chart`'s bars are, not half the bar's height below it; and a pivot named through `like` counts too.
    func testTheNameStandsUnderAPivotedShapesRealFoot() throws {
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        let bar = "label = \"bar\"\n[params]\n[template.bar]\nkind = \"rect\"\npivot = \"bottom\"\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n[[shape]]\nlike = \"bar\"\nat = [0, 40]\nsize = [20, 160]\n"
        try bar.write(to: props.appendingPathComponent("bar.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 400]\nend = 1\n[[shape]]\ncast-member = \"bar\"\nat = [200, 200]\nlabel = true\n"
        let s = try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene)
        let label = try XCTUnwrap(s.actors.first { $0.shape is Word })
        // In the use's own space: the foot stands 40 px below the cast member's origin.
        XCTAssertGreaterThan(label.y, 40, "under the bar's foot")
        XCTAssertLessThan(label.y, 100, "not under a foot 80 px lower, where a box centered on `at` would reach")
    }

    /// Every member loads at 96, 48 and 24 px in each built-in look, and its size picks the form the manner names
    /// under the rule of two forms: the full form at 96, the small form under 80 where the member has one and the
    /// full form where it does not, and at 24 the mark the file still carries, else the small form, else the full,
    /// each at the height the file the look draws gives it. Only the full form is required of a member; a small form
    /// serves every height under 80 and a kept mark under 32.
    func testEveryMemberLoadsAtEverySizeInEveryLookAndPicksItsForm() throws {
        for name in BuiltInCastMembers.names {
            for look in ["tug", "neomod"] {
                // The member the look draws: its own folder's where it has one, else the fallback chain's.
                let file = try XCTUnwrap(StyleCast.of(look: look, styles: nil).file(named: name), "\(name) in \(look)")
                let castMember = try CastMemberFile(contentsOf: file)
                let full = try XCTUnwrap(castMember.height, name)
                let small = castMember.forms.first { $0.name == "small" }
                let mark = castMember.forms.first { $0.name == "mark" }
                if let small { XCTAssertEqual(small.under, 80, "\(name) in \(look): a small form serves every height under 80") }
                if let mark { XCTAssertEqual(mark.under, 32, "\(name) in \(look): a kept mark serves under 32") }
                XCTAssertEqual(Set(castMember.forms.map(\.name)).subtracting(["small", "mark"]), [], "\(name) in \(look): no form but small and mark")
                let at48 = small?.height ?? full
                let at24 = mark?.height ?? at48
                for (size, height) in [(96.0, full), (48.0, at48), (24.0, at24)] {
                    let scene = "size = [960, 540]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\ncast-member = \"\(name)\"\nat = [480, 270]\nsize = \(size)\n"
                    let s = try XCTUnwrap(try loadDrawing(text: scene, at: scratch.appendingPathComponent("scene.liven")) as? Scene, "\(name) at \(size) in \(look)")
                    // The use's own group, which stands in the scene; a rigged member's parts and slots stand in it.
                    XCTAssertEqual(s.groups.filter { $0.parent == nil }.compactMap { $0.lines?.height }, [height], "\(name) at \(size) in \(look)")
                    XCTAssertFalse(s.actors.filter { $0.shape != nil }.isEmpty, "\(name) at \(size) in \(look) draws nothing")
                }
            }
        }
    }

    /// Drawn alone, as `liven still flamingo` draws it, a built-in brings its colors too.
    func testABuiltInDrawnAloneBorrowsItsColors() throws {
        let s = try loadDrawing(castMember: scratch.appendingPathComponent("flamingo.toml"), text: BuiltInCastMembers.text("flamingo"), style: "tug")
        XCTAssertEqual(try s.env.style.hex("hide"), "#d39a55")
    }
}
