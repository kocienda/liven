import LivenAppCore
import LivenKit
import XCTest

/// What the Style pop-up and the Style section write, against the text of real scenes before and after, and the style
/// file Save as New Style leaves, against the frames the scene drew before it.
final class StylingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-styling-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func original(_ path: String) throws -> String {
        try String(contentsOf: package.appendingPathComponent(path), encoding: .utf8)
    }

    @discardableResult
    private func write(_ text: String, _ path: String) throws -> URL {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// The edit made on `text`, as the edit path makes it before it saves.
    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    /// The look `text` is drawn in, as a scene beside nothing.
    private func look(_ text: String, styles: URL? = nil) throws -> Style {
        try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.toml"), styles: styles, lenient: true).env.style
    }

    /// A styles folder holding the style folder `ink`, two looks that are each other's twin: `ink` on a light plain
    /// ground and `ink-night` on a dark dotted one.
    private func inkFolder() throws -> URL {
        try write("twin = \"ink-night\"\n[ground]\ncolor = \"#f0f0f0\"\npattern = \"plain\"\n", "styles/ink/style.toml")
        try write("twin = \"ink\"\n[ground]\ncolor = \"#101010\"\npattern = \"dots\"\n", "styles/ink/style-night.toml")
        return scratch.appendingPathComponent("styles")
    }

    private func field(_ section: StyleSection, _ key: String) throws -> StyleField {
        try XCTUnwrap(Styling.field(section, key))
    }

    let chirp = "Examples/chirp.toml"
    let language = "Tests/LivenKitTests/Fixtures/vids/short-language.toml"
    let paper = "Tests/LivenKitTests/Fixtures/vids/style-paper.toml"

    // MARK: Choosing

    func testTheStylesAFolderOffers() throws {
        let looks = ["default · built-in", "neomod · built-in", "tooled · built-in"]
        XCTAssertEqual(Styling.choices(in: nil), [StyleChoice(name: "default", title: "default · built-in", file: nil),
                                                  StyleChoice(name: "neomod", title: "neomod · built-in", file: nil),
                                                  StyleChoice(name: "tooled", title: "tooled · built-in", file: nil)])
        XCTAssertEqual(Styling.choices(in: scratch.appendingPathComponent("none")).map(\.title), looks)
        // The engine's fallback is offered as built in only to a scene that names it or is drawn in it.
        XCTAssertEqual(Styling.choices(in: nil, current: "tug").map(\.title), looks + ["tug · built-in"])
        // A former name is never offered, even to a scene that names it.
        XCTAssertEqual(Styling.choices(in: nil, current: "liven").map(\.name), ["default", "neomod", "tooled"])
        XCTAssertEqual(Styling.choices(in: nil, current: "tooled-night").map(\.name), ["default", "neomod", "tooled"])
        XCTAssertEqual(Styling.builtIn(), ["default", "neomod", "tooled"])

        let styles = scratch.appendingPathComponent("styles")
        let paperFile = try write(try original(paper), "styles/paper.toml")
        try write("[shadow]\nblur = 4\n", "styles/Flat.toml")
        try write("size = [100, 100]\n", "styles/a-scene.toml")        // a scene is not a style
        try write("[shadow\n", "styles/broken.toml")
        try write("notes", "styles/readme.txt")
        let offered = Styling.choices(in: styles)
        XCTAssertEqual(offered.map(\.title), looks + ["Flat", "paper"])
        XCTAssertEqual(offered.map(\.name), ["default", "neomod", "tooled", "Flat", "paper"])
        XCTAssertEqual(offered.last?.file?.path, paperFile.path)
        XCTAssertNil(offered.first?.file)

        // With a `tug.toml`, as an installed preset leaves, the folder's own is offered, to every scene, and only
        // `default`, Neomod's one and Tooled's one are called built-in.
        try write("[shadow]\nblur = 31\n", "styles/tug.toml")
        XCTAssertEqual(Styling.choices(in: styles).map(\.title), looks + ["Flat", "paper", "tug"])
        XCTAssertEqual(Styling.choices(in: styles, current: "tug").map(\.title), looks + ["Flat", "paper", "tug"])
    }

    // MARK: Day and night

    /// A style folder's two looks are twins, the day the lighter ground; Tooled has one look, and so no twin.
    func testAFoldersTwinIsFoundAndTheDayIsTheLighterGround() throws {
        let styles = try inkFolder()
        let day = try XCTUnwrap(Styling.twins(in: try SceneFile(text: "size = [100, 100]\n[style]\nname = \"ink\"\n"), styles: styles))
        XCTAssertEqual(day, Styling.Twins(current: "ink", twin: "ink-night", currentIsDay: true))
        let night = try XCTUnwrap(Styling.twins(in: try SceneFile(text: "size = [100, 100]\n[style]\nname = \"ink-night\"\n"), styles: styles))
        XCTAssertEqual(night.day, "ink")
        XCTAssertEqual(night.night, "ink-night")
        XCTAssertFalse(night.currentIsDay)
        // `liven`, `tug`, Tooled and its former night name have none, and so no switch.
        for name in ["liven", "tug", "tooled", "tooled-night"] {
            let file = try SceneFile(text: "size = [100, 100]\n[style]\nname = \"\(name)\"\n")
            XCTAssertNil(Styling.twins(in: file, styles: nil), name)
            XCTAssertNil(Styling.switchToTwin(in: file, styles: nil), name)
        }
        XCTAssertNil(Styling.twins(in: try SceneFile(text: "size = [100, 100]\n"), styles: nil))
    }

    /// A scene that names `liven`, the old look, carried and never offered, loads in it under that name and keeps
    /// the name it wrote until another style is chosen; choosing `default` writes it.
    func testASceneNamingLivenLoadsAndKeepsItsName() throws {
        let text = "size = [100, 100]\n[style]\nname = \"liven\"\n"
        var file = try SceneFile(text: text)
        XCTAssertEqual(Styling.current(in: file), "liven")
        let drawing = try loadDrawing(text: text, at: scratch.appendingPathComponent("old.liven"), styles: nil)
        XCTAssertEqual(drawing.env.style.name, "liven")
        try Styling.choose("default").make(&file)
        XCTAssertEqual(Styling.current(in: file), "default")
        XCTAssertEqual(file.text, "size = [100, 100]\n[style]\nname = \"default\"\n")
    }

    func testAUserPairOfStyleFilesIsFoundInTheStylesFolderAndBesideEachOther() throws {
        let styles = scratch.appendingPathComponent("styles")
        try write("twin = \"dusk\"\n[ground]\ncolor = \"#f0f0f0\"\n", "styles/dawn.toml")
        try write("twin = \"dawn\"\n[ground]\ncolor = \"#101010\"\n", "styles/dusk.toml")
        let inFolder = try XCTUnwrap(Styling.twins(in: try SceneFile(text: "size = [100, 100]\n[style]\nname = \"dusk\"\n"), styles: styles))
        XCTAssertEqual(inFolder, Styling.Twins(current: "dusk", twin: "dawn", currentIsDay: false))
        // A pair named by path beside the scene, with no styles folder, finds its twin beside its own file.
        try write("twin = \"low\"\n[ground]\ncolor = \"#ffffff\"\n", "looks/high.toml")
        try write("twin = \"high\"\n[ground]\ncolor = \"#000000\"\n", "looks/low.toml")
        let scene = try write("size = [100, 100]\n[style]\nname = \"looks/high.toml\"\n", "scene.liven")
        let byPath = try XCTUnwrap(Styling.twins(in: try SceneFile(contentsOf: scene), styles: nil))
        XCTAssertEqual(byPath.twin, "looks/low.toml")
        XCTAssertTrue(byPath.currentIsDay)
        // A twin named that is found nowhere is no twin.
        try write("twin = \"nowhere\"\n", "styles/lonely.toml")
        XCTAssertNil(Styling.twins(in: try SceneFile(text: "size = [100, 100]\n[style]\nname = \"lonely\"\n"), styles: styles))
    }

    /// The switch writes `style.name` alone, keeps the scene's overrides, and is one edit, undone as one.
    func testTheSwitchWritesTheNameAndKeepsTheOverrides() throws {
        let styles = try inkFolder()
        let text = "size = [100, 100]\n\n[style]\nname = \"ink\"\nshadow.blur = 7\n\n[style.palette]\nhide = \"#c08040\"\n"
        let file = try SceneFile(text: text)
        let edit = try XCTUnwrap(Styling.switchToTwin(in: file, styles: styles))
        XCTAssertEqual(edit.name, "Switch to Night")
        let after = try made(edit, on: text)
        XCTAssertEqual(after, text.replacingOccurrences(of: "name = \"ink\"", with: "name = \"ink-night\""))
        let drawn = try look(after, styles: styles)
        XCTAssertEqual(drawn.name, "ink-night")
        XCTAssertEqual(drawn.shadow.blur, 7)
        XCTAssertEqual(drawn.palette["hide"], "#c08040")
        XCTAssertEqual(drawn.ground.pattern, "dots")
        // And back, to the text as it was.
        let back = try XCTUnwrap(Styling.switchToTwin(in: try SceneFile(text: after), styles: styles))
        XCTAssertEqual(back.name, "Switch to Day")
        XCTAssertEqual(try made(back, on: after), text)
        // Asking for the half the scene is in already writes nothing.
        XCTAssertNil(Styling.switchTo(day: true, in: file, styles: styles))
        XCTAssertNotNil(Styling.switchTo(day: false, in: file, styles: styles))
    }

    func testChoosingWritesTheNameAndNothingElse() throws {
        let text = try original(chirp)
        XCTAssertEqual(Styling.current(in: try SceneFile(text: text)), "tug")
        XCTAssertEqual(try made(Styling.choose("paper"), on: text), text.replacingOccurrences(of: "[style]\nname = \"tug\"\n", with: "[style]\nname = \"paper\"\n"))
        XCTAssertEqual(try made(Styling.choose("tug"), on: text), text)
        XCTAssertEqual(Styling.choose("paper").name, "Style")

        // A scene that names none is drawn in `tug`: choosing it writes nothing, and another starts `[style]`.
        let bare = "size = [960, 1080]\nfps = 30\n"
        XCTAssertEqual(Styling.current(in: try SceneFile(text: bare)), "tug")
        XCTAssertEqual(try made(Styling.choose("tug"), on: bare), bare)
        XCTAssertEqual(try made(Styling.choose("paper"), on: bare), bare + "\n[style]\nname = \"paper\"\n")

        // A scene that overrides without naming gains the name beside its overrides.
        let after = try made(Styling.choose("paper"), on: try original(language))
        XCTAssertEqual(Styling.current(in: try SceneFile(text: after)), "paper")
        XCTAssertEqual(Styling.overrides(.palette, in: try SceneFile(text: after)), ["amber", "green"])
    }

    // MARK: The fields

    func testEveryFieldIsAKeyTheEngineReadsAndGivesBack() throws {
        XCTAssertEqual(Set(Styling.fields.map(\.section)), [.ground, .shadow, .motion, .type])
        for field in Styling.fields {
            let edit: Edit
            let expected: Any
            switch field.control {
            case .number(let range, _, _):
                let x = ((range.lowerBound + range.upperBound) / 2 * 100).rounded() / 100 + 0.25
                (edit, expected) = (Styling.set(field, to: x), x)
            case .color, .optionalColor: (edit, expected) = (Styling.set(field, to: "A1B2C3"), "#a1b2c3")
            case .choice(let words): (edit, expected) = (Styling.set(field, to: words.last!), words.last!)
            case .font: (edit, expected) = (Styling.set(field, to: "Menlo-Bold"), "Menlo-Bold")
            }
            let text = try made(edit, on: "size = [200, 100]\n")
            XCTAssertTrue(Styling.overridden(field.section, field.key, in: try SceneFile(text: text)), field.name)
            let value = Styling.value(field, in: try look(text))
            XCTAssertEqual(value as? Double, expected as? Double, field.name)
            XCTAssertEqual(value as? String, expected as? String, field.name)
            // And the look with nothing written holds a value for it, but for the gradient's second color.
            XCTAssertEqual(Styling.value(field, in: Style()) == nil, field.key == "to", field.name)
        }
    }

    func testAFieldWritesOneKeyUnderTheScenesStyle() throws {
        let blur = try field(.shadow, "blur"), color = try field(.ground, "color"), flight = try field(.motion, "flight")
        XCTAssertEqual(blur.name, "Shadow Blur")
        XCTAssertEqual(color.name, "Ground Color")

        // A scene with no `[style]` gains it, with the section's table in it; a second key joins the first.
        let bare = "size = [960, 1080]\nfps = 30\n"
        let one = try made(Styling.set(blur, to: 12), on: bare)
        XCTAssertEqual(one, bare + "\n[style]\nshadow = { blur = 12 }\n")
        let two = try made(Styling.set(try field(.shadow, "alpha"), to: 0.3), on: one)
        XCTAssertEqual(two, bare + "\n[style]\nshadow = { blur = 12, alpha = 0.3 }\n")
        XCTAssertEqual(try made(Styling.set(blur, to: 12), on: one), one)

        // A scene with the section's own table gains or changes a line of it, and nothing else moves.
        let text = try original(chirp)
        XCTAssertEqual(try made(Styling.set(color, to: "#202428"), on: text),
                       text.replacingOccurrences(of: "[style.ground]\npattern = \"plain\"          # \"none\" leaves the frames transparent, to lay the drawing over the camera\n",
                                                 with: "[style.ground]\npattern = \"plain\"          # \"none\" leaves the frames transparent, to lay the drawing over the camera\ncolor = \"#202428\"\n"))
        XCTAssertEqual(try made(Styling.set(try field(.ground, "pattern"), to: "dots"), on: text), text.replacingOccurrences(of: "pattern = \"plain\"   ", with: "pattern = \"dots\"    "))
        XCTAssertEqual(try made(Styling.set(try field(.type, "font"), to: "Menlo-Regular"), on: text), text.replacingOccurrences(of: "font = \"Menlo-Bold\"        #", with: "font = \"Menlo-Regular\"     #"))
        // A section it has none of starts under its `[style]`.
        XCTAssertEqual(try made(Styling.set(blur, to: 12), on: text), text.replacingOccurrences(of: "[style]\nname = \"tug\"\n", with: "[style]\nname = \"tug\"\nshadow = { blur = 12 }\n"))

        // A scene whose overrides stand under headers with no `[style]` above them, and with no key of its own at
        // the top, takes a new section as a key above its first table, and reads.
        let short = try original(language)
        let moved = try made(Styling.set(flight, to: 0.6), on: short)
        XCTAssertEqual(moved, short.replacingOccurrences(of: "\n[beats]\nsnap = 3.6\n", with: "\nstyle.motion = { flight = 0.6 }\n\n[beats]\nsnap = 3.6\n"))
        XCTAssertEqual(try look(moved).motion.flight, 0.6)
        XCTAssertEqual(try look(moved).shadow.alpha, 0.5)
        // Reset takes the key's line and leaves the blank line that set it apart; Undo is what gives the file back.
        XCTAssertEqual(try made(Styling.reset(.motion), on: moved), short.replacingOccurrences(of: "\n[beats]\nsnap = 3.6\n", with: "\n\n[beats]\nsnap = 3.6\n"))
        XCTAssertEqual(try made(Styling.set(try field(.shadow, "alpha"), to: 0.4), on: short), short.replacingOccurrences(of: "[style.shadow]\nalpha = 0.5\n", with: "[style.shadow]\nalpha = 0.4\n"))

        // An inline `style` takes it in its braces.
        XCTAssertEqual(try made(Styling.set(blur, to: 12), on: "style = { name = \"tug\" }\n"), "style = { name = \"tug\", shadow = { blur = 12 } }\n")
    }

    func testAValueIsHeldToWhatTheEngineCanDraw() throws {
        let bare = "size = [200, 100]\n"
        XCTAssertEqual(try look(try made(Styling.set(try field(.ground, "pitch"), to: 0), on: bare)).ground.pitch, 4)
        XCTAssertEqual(try look(try made(Styling.set(try field(.motion, "clear"), to: -1), on: bare)).motion.clear, 0.01)
        XCTAssertEqual(try look(try made(Styling.set(try field(.shadow, "alpha"), to: 7), on: bare)).shadow.alpha, 1)
        // What is no color, no word of the list and no font writes nothing.
        XCTAssertEqual(try made(Styling.set(try field(.ground, "color"), to: "blue"), on: bare), bare)
        XCTAssertEqual(try made(Styling.set(try field(.ground, "pattern"), to: "stripes"), on: bare), bare)
        XCTAssertEqual(try made(Styling.set(try field(.type, "font"), to: "  "), on: bare), bare)
        XCTAssertEqual(Styling.hex(" #A1b2C3 "), "#a1b2c3")
        XCTAssertEqual(Styling.hex("a1b2c3"), "#a1b2c3")
        for bad in ["", "#fff", "#a1b2c3d4", "#a1b2cg", "blue"] { XCTAssertNil(Styling.hex(bad), bad) }
    }

    func testTheGradientsSecondColorIsSetAndEmptiedAway() throws {
        let to = try field(.ground, "to")
        let bare = "size = [200, 100]\n"
        let set = try made(Styling.set(to, to: "#102030"), on: bare)
        XCTAssertEqual(try look(set).ground.to, "#102030")
        XCTAssertEqual(try made(Styling.set(to, to: ""), on: set), bare)
        XCTAssertEqual(try made(Styling.set(to, to: ""), on: bare), bare)
    }

    // MARK: Overrides

    func testWhatASceneOverridesIsWhatItsStyleTableWrites() throws {
        let file = try SceneFile(text: try original(chirp))
        XCTAssertEqual(Styling.overrides(.ground, in: file), ["pattern"])
        XCTAssertEqual(Styling.overrides(.type, in: file), ["font"])
        XCTAssertEqual(Styling.overrides(.shadow, in: file), [])
        XCTAssertTrue(Styling.overridden(.ground, "pattern", in: file))
        XCTAssertFalse(Styling.overridden(.ground, "color", in: file))
        XCTAssertTrue(Styling.hasOverrides(in: file))
        XCTAssertFalse(Styling.hasOverrides(in: try SceneFile(text: try original("Examples/hello.toml"))))
        XCTAssertFalse(Styling.hasOverrides(in: try SceneFile(text: "[style]\nname = \"paper\"\n")), "the name is not an override")
        let short = try SceneFile(text: try original(language))
        XCTAssertEqual(Styling.overrides(.palette, in: short), ["amber", "green"])
        XCTAssertEqual(Styling.overrides(.shadow, in: short), ["alpha"])
    }

    func testResetRemovesASectionsOverridesAndRevertRemovesThemAll() throws {
        let text = try original(chirp)
        let ground = "[style.ground]\npattern = \"plain\"          # \"none\" leaves the frames transparent, to lay the drawing over the camera\n\n"
        let type = "[style.type]\nfont = \"Menlo-Bold\"        # the terminal's lines\n\n"
        XCTAssertTrue(text.contains(ground + type))
        XCTAssertEqual(try made(Styling.reset(.ground), on: text), text.replacingOccurrences(of: ground, with: ""))
        XCTAssertEqual(try made(Styling.reset(.type), on: text), text.replacingOccurrences(of: type, with: ""))
        XCTAssertEqual(try made(Styling.reset(.shadow), on: text), text)
        XCTAssertEqual(try made(Styling.reset(try field(.ground, "pattern")), on: text), text.replacingOccurrences(of: ground, with: ""))
        XCTAssertEqual(try made(Styling.reset(try field(.ground, "color")), on: text), text)
        let reverted = try made(Styling.revert(), on: text)
        XCTAssertEqual(reverted, text.replacingOccurrences(of: ground + type, with: ""))
        XCTAssertTrue(reverted.contains("[style]\nname = \"tug\"\n\n[beats]"))
        XCTAssertEqual(Styling.reset(.ground).name, "Reset Ground")
        XCTAssertEqual(Styling.revert().name, "Revert to Style")

        // A table that keeps a key keeps its header; one that started as the edit wrote it goes whole, `[style]` too.
        let bare = "size = [960, 1080]\nfps = 30\n"
        let blur = try field(.shadow, "blur"), alpha = try field(.shadow, "alpha")
        let two = try made(Styling.set(alpha, to: 0.3), on: try made(Styling.set(blur, to: 12), on: bare))
        XCTAssertEqual(try made(Styling.reset(blur), on: two), bare + "\n[style]\nshadow = { alpha = 0.3 }\n")
        XCTAssertEqual(try made(Styling.reset(.shadow), on: two), bare)
        XCTAssertEqual(try made(Styling.revert(), on: two), bare)
        XCTAssertEqual(try made(Styling.revert(), on: "style = { name = \"paper\", shadow = { blur = 12 } }\n"), "style = { name = \"paper\" }\n")

        // The headers of a posted Short's overrides go with their notes, and the scene reads as the style alone.
        let short = try original(language)
        let plain = try made(Styling.revert(), on: short)
        XCTAssertFalse(plain.contains("[style"))
        XCTAssertFalse(plain.contains("This Short's own tones"))
        XCTAssertEqual(try look(plain).shadow.alpha, Style().shadow.alpha)
        XCTAssertTrue(plain.contains("[beats]\nsnap = 3.6\n\n# Centres, two rows of three"))
    }

    // MARK: The palette

    func testThePaletteIsRowedWithEachDarkToneBesideItsRole() throws {
        let rows = Styling.palette(of: Style())
        XCTAssertEqual(rows.map(\.role), ["blue", "amber", "green", "red", "gray", "white", "ink", "orange", "yellow", "teal", "violet", "pink"])
        XCTAssertEqual(rows[0], PaletteRow(role: "blue", hex: "#3b82f6", dark: "#1d4fb8"))
        XCTAssertEqual(rows[1].dark, "#b56a06")
        XCTAssertNil(rows[2].dark)
        // Roles a scene adds follow by name; a `-dark` with no role of its own is a row.
        let more = try look("[style.palette]\nzinc = \"#777777\"\nlime = \"#88cc00\"\nlime-dark = \"#557700\"\nsky-dark = \"#003366\"\n")
        XCTAssertEqual(Styling.palette(of: more).dropFirst(12).map(\.role), ["lime", "sky-dark", "zinc"])
        XCTAssertEqual(Styling.palette(of: more)[12].dark, "#557700")
    }

    func testARoleIsRecoloredAddedAndRemovedOnlyWhereTheSceneAddedIt() throws {
        let short = try original(language)
        XCTAssertEqual(try made(Styling.setRole("amber", to: "#F0A000"), on: short), short.replacingOccurrences(of: "amber = \"#f5b400\"", with: "amber = \"#f0a000\""))
        let added = try made(Styling.addRole("lime", "88cc00"), on: short)
        XCTAssertEqual(added, short.replacingOccurrences(of: "green = \"#2fbf5b\"\n", with: "green = \"#2fbf5b\"\nlime = \"#88cc00\"\n"))
        XCTAssertEqual(try made(Styling.setRole("blue-dark", to: "#001122"), on: "size = [9, 9]\n"), "size = [9, 9]\n\n[style]\npalette = { blue-dark = \"#001122\" }\n")
        XCTAssertEqual(try made(Styling.addRole("lime", "green"), on: short), short, "not a color")

        let file = try SceneFile(text: added)
        let base = Styling.base(of: file, styles: nil)
        XCTAssertEqual(base?.palette["amber"], "#f59e0b", "the style's own, without the scene's override")
        XCTAssertTrue(Styling.removable("lime", in: file, base: base))
        XCTAssertFalse(Styling.removable("amber", in: file, base: base), "the style has it: an override cannot take it away")
        XCTAssertFalse(Styling.removable("blue", in: file, base: base))
        XCTAssertEqual(try made(Styling.removeRole("lime"), on: added), short)
        XCTAssertEqual(Styling.addRole("x", "#000000").name, "Add Role")
        XCTAssertEqual(Styling.removeRole("x").name, "Remove Role")
        XCTAssertEqual(Styling.setRole("x", to: "#000000").name, "Palette Color")

        XCTAssertEqual(Styling.roleName(" lime-dark "), "lime-dark")
        XCTAssertEqual(Styling.roleName("tone_2"), "tone_2")
        for bad in ["", "  ", "#88cc00", "two words", "né"] { XCTAssertNil(Styling.roleName(bad), bad) }
    }

    func testTheBaseIsTheNamedStyleWhereverTheSceneNamesItFrom() throws {
        let styles = scratch.appendingPathComponent("styles")
        try write(try original(paper), "styles/paper.toml")
        let named = try write("[style]\nname = \"paper\"\npalette = { blue = \"#000000\" }\n", "work/named.toml")
        XCTAssertEqual(Styling.base(of: try SceneFile(contentsOf: named), styles: styles)?.palette["blue"], "#2456c9")
        XCTAssertNil(Styling.base(of: try SceneFile(contentsOf: named), styles: nil), "no folder, no `paper`")
        try write("[palette]\nblue = \"#111111\"\n", "work/looks/mine.toml")
        let pathed = try write("[style]\nname = \"looks/mine.toml\"\n", "work/pathed.toml")
        XCTAssertEqual(Styling.base(of: try SceneFile(contentsOf: pathed), styles: styles)?.palette["blue"], "#111111")
    }

    // MARK: Fonts

    func testAFaceIsAFamilyAndATypefaceAndAMissingOneIsSaid() throws {
        XCTAssertTrue(Styling.families().contains("Menlo"))
        let faces = Styling.faces(of: "Menlo")
        XCTAssertTrue(faces.contains { $0.face == "Bold" && $0.postScript == "Menlo-Bold" })
        XCTAssertTrue(faces.contains { $0.face == "Regular" && $0.postScript == "Menlo-Regular" })
        let bold = try XCTUnwrap(Styling.face(of: "Menlo-Bold"))
        XCTAssertEqual(bold.family, "Menlo")
        XCTAssertEqual(bold.face, "Bold")
        XCTAssertNil(Styling.missingFont("Menlo-Bold"))
        XCTAssertNil(Styling.face(of: "NoSuchFace-Bold"))
        XCTAssertEqual(Styling.missingFont("NoSuchFace-Bold"), "This Mac has no font named NoSuchFace-Bold. It is drawn in IBM Plex Sans Bold.")
        XCTAssertEqual(Styling.faces(of: "No Such Family").count, 0)
    }

    // MARK: Save as New Style

    func testASavedStyleHoldsEveryKeyOfAllFiveTables() throws {
        XCTAssertEqual(Styling.text(of: Style(), named: "mine", from: "chirp.toml"), """
        # mine — saved in Liven from chirp.toml.

        [ground]
        use = "first"
        color = "#16181c"
        pattern = "grid"
        pitch = 48
        line = "#32353a"
        line_alpha = 0.6
        line_width = 1

        [palette]
        blue = "#3b82f6"
        blue-dark = "#1d4fb8"
        amber = "#f59e0b"
        amber-dark = "#b56a06"
        green = "#22b45a"
        red = "#ff5f57"
        gray = "#c9cdd3"
        white = "#f4f5f7"
        ink = "#0e0f12"
        orange = "#ff6b2c"
        yellow = "#ffc93c"
        teal = "#19d3a2"
        violet = "#a66bff"
        pink = "#ff4f8b"

        [shadow]
        dy = -10
        blur = 30
        alpha = 0.55

        [motion]
        flight = 0.4
        tuck = 0.5
        clear = 0.4
        move = 0.3
        spin = 3

        [type]
        font = "IBMPlexSans-Bold"

        [drawing]
        height = 240
        line = 6
        detail = 4
        fine = 3
        edge = 4
        edge_offset = [3, 3.5]
        edge_tone = 1

        [[drawing.size]]
        height = 96
        line = 4
        edge = 2.5
        edge_offset = [2, 2.5]
        edge_tone = 0.85

        [[drawing.size]]
        height = 48
        line = 1.5
        edge = 1
        edge_offset = [0.75, 1]
        edge_tone = 0.7

        [[drawing.size]]
        height = 24
        line = 1
        edge = 0.75
        edge_offset = [0.5, 0.75]
        edge_tone = 0.6

        """)
        // Read back as a style, it is the look it was written from, the gradient's second color included.
        let styles = scratch.appendingPathComponent("styles")
        let scene = "[style]\nground = { to = \"#203040\", pitch = 36.5 }\nmotion = { spin = 2.25 }\ndrawing = { line = 8 }\npalette = { lime = \"#88cc00\", \"odd role\" = \"#010101\" }\n"
        let before = try look(scene)
        try write(Styling.text(of: before, named: "kept", from: "scene.toml"), "styles/kept.toml")
        let after = try Style.load(name: "kept", dir: styles, overrides: [:])
        XCTAssertEqual(after.palette, before.palette)
        XCTAssertEqual(after.ground.to, "#203040")
        XCTAssertEqual(before.drawing.line, 8)
        XCTAssertEqual(after.drawing, before.drawing)
        for field in Styling.fields {
            XCTAssertEqual(Styling.value(field, in: after) as? Double, Styling.value(field, in: before) as? Double, field.name)
            XCTAssertEqual(Styling.value(field, in: after) as? String, Styling.value(field, in: before) as? String, field.name)
        }
    }

    func testASavedStyleIsNamedBareInTheStylesFolderAndByPathAnywhereElse() {
        let styles = URL(fileURLWithPath: "/Users/me/styles"), scene = URL(fileURLWithPath: "/Users/me/work/shorts/scene.toml")
        func reference(_ path: String, styles: URL? = styles) -> String {
            Styling.reference(to: URL(fileURLWithPath: path), from: scene, styles: styles)
        }
        XCTAssertEqual(reference("/Users/me/styles/mine.toml"), "mine")
        XCTAssertEqual(reference("/Users/me/styles/my.look.toml"), "my.look")
        XCTAssertEqual(reference("/Users/me/styles/deep/mine.toml"), "../../styles/deep/mine.toml", "under the folder is not in it")
        XCTAssertEqual(reference("/Users/me/styles/mine.toml", styles: nil), "../../styles/mine.toml")
        XCTAssertEqual(reference("/Users/me/work/shorts/mine.toml"), "mine.toml")
        XCTAssertEqual(reference("/Users/me/work/shorts/looks/mine.toml"), "looks/mine.toml")
        XCTAssertEqual(reference("/Users/me/work/looks/mine.toml"), "../looks/mine.toml")
        XCTAssertEqual(reference("/Volumes/Shared/looks/mine.toml"), "/Volumes/Shared/looks/mine.toml", "nothing shared above the root")
    }

    func testAdoptNamesTheStyleAndRemovesTheOverridesAsOneEdit() throws {
        let text = try original(chirp)
        let ground = "[style.ground]\npattern = \"plain\"          # \"none\" leaves the frames transparent, to lay the drawing over the camera\n\n"
        let type = "[style.type]\nfont = \"Menlo-Bold\"        # the terminal's lines\n\n"
        XCTAssertEqual(try made(Styling.adopt("terminal"), on: text),
                       text.replacingOccurrences(of: "[style]\nname = \"tug\"\n\n" + ground + type, with: "[style]\nname = \"terminal\"\n\n"))
        XCTAssertEqual(Styling.adopt("terminal").name, "Save as New Style")
        XCTAssertEqual(try made(Styling.adopt("looks/mine.toml"), on: "size = [9, 9]\n\n[style]\nshadow = { blur = 12 }\n"), "size = [9, 9]\n\n[style]\nname = \"looks/mine.toml\"\n")
        let short = try made(Styling.adopt("tones"), on: try original(language))
        XCTAssertEqual(Styling.current(in: try SceneFile(text: short)), "tones")
        XCTAssertFalse(Styling.hasOverrides(in: try SceneFile(text: short)))
    }

    /// The frames of the scene at `url`, every `step`th, as their pixels.
    private func frames(_ url: URL, styles: URL?, every step: Int) throws -> [Data] {
        let drawing = try loadDrawing(scene: url, styles: styles, lenient: true)
        return try stride(from: 0, to: drawing.frames, by: step).map { f in
            try XCTUnwrap(try drawing.image(at: Double(f) / drawing.env.fps, panels: []).dataProvider?.data as Data?)
        }
    }

    /// Save as New Style as the app makes it: the look the scene is drawn in written to `saved`, and the scene
    /// adopting it through the edit path.
    private func saveAsNewStyle(_ scene: URL, to saved: URL, styles: URL?) throws {
        let drawing = try loadDrawing(scene: scene, styles: styles, lenient: true)
        let name = saved.deletingPathExtension().lastPathComponent
        try FileManager.default.createDirectory(at: saved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Styling.text(of: drawing.env.style, named: name, from: scene.lastPathComponent).write(to: saved, atomically: true, encoding: .utf8)
        let reference = Styling.reference(to: saved, from: scene, styles: styles)
        guard case .saved = Editing.perform(Styling.adopt(reference), on: try SceneFile(contentsOf: scene)) else { return XCTFail("the edit was not saved") }
    }

    func testASceneDrawsTheSameFramesAfterSaveAsNewStyle() throws {
        let fm = FileManager.default
        let styles = scratch.appendingPathComponent("styles")
        try write(try original(paper), "styles/paper.toml")

        // The worked example, with its ground and font overridden, saved into the styles folder.
        let scene = try write(try original(chirp), "work/chirp.toml")
        try fm.copyItem(at: package.appendingPathComponent("Examples/props"), to: scratch.appendingPathComponent("work/props"))
        let before = try frames(scene, styles: styles, every: 12)
        try saveAsNewStyle(scene, to: styles.appendingPathComponent("terminal.toml"), styles: styles)
        let file = try SceneFile(contentsOf: scene)
        XCTAssertEqual(Styling.current(in: file), "terminal")
        XCTAssertFalse(Styling.hasOverrides(in: file))
        XCTAssertEqual(try frames(scene, styles: styles, every: 12), before)
        XCTAssertGreaterThan(before.count, 10)

        // A scene drawn in another style with a palette, a shadow and a motion of its own, saved beside itself.
        let toned = try write("""
        size = [600, 400]
        clear = 1

        [style]
        name = "paper"
        palette = { blue = "#123456", lime = "#88cc00" }
        shadow = { alpha = 0.6, blur = 12 }
        motion = { flight = 0.7, clear = 0.9 }
        ground = { to = "#d0c8b0" }

        [[shape]]
        kind = "rect"
        color = "blue"
        at = [200, 200]
        size = [160, 90]
        fly = { land = 0.8, from = [-400, 0] }
        exit = { at = 1.4 }

        [[shape]]
        kind = "pill"
        color = "lime"
        word = "toned"
        at = [400, 200]
        size = [200, 80]
        appear = { at = 0.3 }
        exit = { at = 1.4 }
        """, "work/toned.toml")
        let tonedBefore = try frames(toned, styles: styles, every: 3)
        try saveAsNewStyle(toned, to: scratch.appendingPathComponent("work/looks/toned.toml"), styles: styles)
        XCTAssertEqual(try String(contentsOf: toned, encoding: .utf8).components(separatedBy: "\n\n")[1], "[style]\nname = \"looks/toned.toml\"")
        XCTAssertEqual(try frames(toned, styles: styles, every: 3), tonedBefore)
        // The new file stands alone: it draws the same with no styles folder at all.
        XCTAssertEqual(try frames(toned, styles: nil, every: 3), tonedBefore)
    }

    /// A scene whose shapes name a gradient of its own draws the same after Save as New Style, which writes the
    /// gradient into the new file and takes it out of the scene, and after Embed Style, which keeps it in the scene.
    func testGradientsSurviveSaveAsNewStyleAndEmbedStyle() throws {
        let styles = scratch.appendingPathComponent("styles")
        let text = """
        size = [400, 300]

        [style]
        palette = { lime = "#88cc00" }

        [style.gradient.dusk]
        stops = [[0, "lime"], [0.5, "white"], [1, "violet"]]
        angle = 45

        [[shape]]
        kind = "rect"
        color = "dusk"
        stroke = { from = "red", to = "blue", radial = true }
        at = [200, 150]
        size = [300, 200]

        """
        let scene = try write(text, "work/dusk.toml")
        let before = try frames(scene, styles: styles, every: 1)
        try saveAsNewStyle(scene, to: styles.appendingPathComponent("dusk.toml"), styles: styles)
        let saved = try String(contentsOf: styles.appendingPathComponent("dusk.toml"), encoding: .utf8)
        XCTAssertTrue(saved.hasSuffix("\n[gradient.dusk]\nstops = [[0, \"lime\"], [0.5, \"white\"], [1, \"violet\"]]\nangle = 45\n"), saved)
        let file = try SceneFile(contentsOf: scene)
        XCTAssertNil(file.value(at: "style.gradient"))
        XCTAssertFalse(Styling.hasOverrides(in: file))
        XCTAssertEqual(try frames(scene, styles: styles, every: 1), before)

        // Embedded, the style's gradient is the scene's own, and the scene draws the same with no styles folder.
        let style = try loadDrawing(scene: scene, styles: styles, lenient: true).env.style
        let embedded = try made(Styling.embed(style), on: try String(contentsOf: scene, encoding: .utf8))
        let alone = try write(embedded, "elsewhere/dusk.toml")
        XCTAssertEqual(try frames(alone, styles: nil, every: 1), before)
        XCTAssertTrue(Styling.hasOverrides(in: try SceneFile(text: embedded)))
        // Revert to Style takes the scene's gradients with its other overrides.
        XCTAssertNil(try SceneFile(text: try made(Styling.revert(), on: embedded)).value(at: "style.gradient"))
    }
}
