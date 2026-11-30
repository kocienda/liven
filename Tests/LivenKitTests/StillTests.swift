import XCTest
@testable import LivenKit

/// What a scene says about standing still: the moments it keeps by name under `[stills]`, whether anything in it
/// has an act, the one frame a scene with no acts and no `end` is, and where a style named by path is read from.
final class StillTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-stills-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws -> URL {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func scene(_ toml: String, props: URL? = nil, bindings: Bindings = Bindings()) throws -> Scene {
        let url = try write(toml, "\(UUID().uuidString).toml")
        let drawing = try loadDrawing(scene: url, props: props, bindings: bindings)
        return try XCTUnwrap(drawing as? Scene)
    }

    func message(_ body: () throws -> Void) -> String {
        do { try body() } catch { return "\(error)" }
        return ""
    }

    let rect = "[[shape]]\nkind = \"rect\"\nat = [100, 100]\nsize = [80, 40]\n"

    // MARK: Named moments

    func testStillsAreNamedTimesGivenInTheScheduleEarliestFirst() throws {
        let d = try scene("""
        end = 3
        [beats]
        land = 1
        [stills]
        late = "land+0.25"
        first = 0.5
        on_beat = "land"
        before = "land-0.75"
        """ + "\n" + rect)
        XCTAssertEqual(d.schedule.stills, [
            .init(name: "before", time: 0.25), .init(name: "first", time: 0.5), .init(name: "on_beat", time: 1), .init(name: "late", time: 1.25),
        ])
        XCTAssertEqual(try scene("end = 3\n" + rect).schedule.stills, [])
    }

    func testAStillChangesNoFrameAndNoLength() throws {
        let body = "[beats]\nland = 1\n" + rect + "fly = { land = \"land\", from = [-300, 0] }\nexit = { at = 2 }\n"
        let plain = try scene(body), marked = try scene("[stills]\nmid = 0.8\nlate = 9\n" + body)
        XCTAssertEqual(plain.until, marked.until)
        XCTAssertEqual(plain.isStill, marked.isStill)
        for t in [0.0, 0.8, 1.0, 2.2] {
            let a = try XCTUnwrap(try plain.image(at: t, panels: []).dataProvider?.data as Data?)
            let b = try XCTUnwrap(try marked.image(at: t, panels: []).dataProvider?.data as Data?)
            XCTAssertEqual(a, b, "t = \(t)")
        }
    }

    func testAMistakeInAStillIsNamed() throws {
        XCTAssertTrue(message { _ = try self.scene("end = 1\n[stills]\nmid = \"later\"\n") }.contains("`stills.mid` names the beat `later`"))
        XCTAssertTrue(message { _ = try self.scene("end = 1\n[stills]\nmid = true\n") }.contains("`stills.mid` is a time"))
        XCTAssertTrue(message { _ = try self.scene("end = 1\n[stills]\n\"the end\" = 1\n") }.contains("a still's name is letters, digits and `_`"))
        // A pile keeps none.
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let pile = try write("choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\n[stills]\nmid = 1\n", "pile.toml")
        XCTAssertTrue(message { _ = try loadDrawing(scene: pile, bindings: bindings) }.contains("`stills` is not a key here"))
    }

    // MARK: Stillness

    func testASceneInWhichNothingHasAnActIsAStill() throws {
        XCTAssertTrue(try scene("").isStill)
        XCTAssertTrue(try scene(rect).isStill)
        XCTAssertTrue(try scene("end = 4\n" + rect).isStill, "`end` does not enter into it")
        XCTAssertTrue(try scene("[group.pair]\nat = [10, 10]\n" + rect + "in = \"pair\"\n").isStill)
        XCTAssertTrue(try scene("[beats]\nland = 1\n[stills]\nmid = \"land\"\n" + rect).isStill, "a beat and a still are not acts")

        let acts = [
            "fly = { land = 1, from = [-300, 0] }", "appear = { at = 1 }", "move = { at = 1, to = [200, 200] }", "exit = { at = 1 }",
            "blink = { at = 1, on = 0.2, off = 0.2, count = 2 }", "tuck = { cell = [0, 0, 50, 50], at = 1 }",
        ]
        for act in acts { XCTAssertFalse(try scene("end = 4\n" + rect + act + "\n").isStill, act) }
        let line = "[[shape]]\nkind = \"text\"\ntext = \"hello\"\nat = [100, 100]\nsize = [200, 40]\n"
        XCTAssertTrue(try scene(line).isStill)
        XCTAssertFalse(try scene("end = 4\n" + line + "type = { at = 1 }\n").isStill)
        // A group's act moves what is in it.
        XCTAssertFalse(try scene("end = 4\n[group.pair]\nat = [10, 10]\nblink = { at = 1, on = 0.2, off = 0.2, count = 2 }\n" + rect + "in = \"pair\"\n").isStill)
        // The ground clearing is the scene moving, whether `clear` says so or a beat named `snap` does.
        XCTAssertFalse(try scene("clear = 1\n" + rect + "exit = { at = 2 }\n").isStill)
        XCTAssertFalse(try scene("clear = 1\n").isStill)
        XCTAssertFalse(try scene("end = 4\n[beats]\nsnap = 1\n" + rect).isStill)
    }

    func testAShapeThatMovesWhileItStandsMakesNoStill() throws {
        func mark(_ state: String) -> String { "[[shape]]\nkind = \"mark\"\nstate = \"\(state)\"\nat = [100, 100]\nsize = 80\n" }
        let wave = "[[shape]]\nkind = \"wave\"\nat = [100, 100]\nsize = 80\n"
        // A live mark pulses and a wave loops with no act written, so a scene holding one plays.
        for state in ["working", "awaiting", "background"] {
            XCTAssertFalse(try scene("end = 4\n" + mark(state)).isStill, state)
            XCTAssertTrue(ShapeKinds.moves("mark", ["state": state]), state)
        }
        for state in ["done", "idle", "error"] {
            XCTAssertTrue(try scene(mark(state)).isStill, state)
            XCTAssertFalse(ShapeKinds.moves("mark", ["state": state]), state)
        }
        XCTAssertFalse(try scene("end = 4\n" + wave).isStill)
        XCTAssertTrue(ShapeKinds.moves("wave", [:]))
        XCTAssertTrue(ShapeKinds.moves("crop", [:]))
        XCTAssertFalse(ShapeKinds.moves("rect", [:]))
        // It never leaves, so as any scene that moves it must say its `end`.
        XCTAssertTrue(message { _ = try self.scene(wave) }.contains("never leaves"))
        XCTAssertEqual(try scene("end = 4\n" + wave).frames, 121)
    }

    func testACastMembersShapesCount() throws {
        let props = scratch.appendingPathComponent("props")
        _ = try write("[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [40, 40]\n", "props/block.toml")
        _ = try write("[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [40, 40]\nappear = { at = 1 }\n", "props/arriving.toml")
        let use = "[[shape]]\ncast-member = \"%@\"\nat = [200, 200]\n"
        XCTAssertTrue(try scene(String(format: use, "block"), props: props).isStill)
        let moving = try scene("end = 2\n" + String(format: use, "arriving"), props: props)
        XCTAssertFalse(moving.isStill)
        // The scene file writes no act of it, so the schedule alone would not say.
        XCTAssertTrue(moving.schedule.items.allSatisfy { $0.acts.isEmpty })
    }

    func testAPileIsNeverAStill() throws {
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let pile = try write("choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\n", "pile.toml")
        XCTAssertFalse(try loadDrawing(scene: pile, bindings: bindings).isStill)
    }

    /// A still with guides of a scene with no path and no move along one, and of a pile, is the still without them.
    func testGuidesOverNothingToGuideChangeNoPixel() throws {
        let d = try scene("end = 1\n" + rect + "move = { at = 0, dur = 1, to = [300, 100] }\n")
        XCTAssertEqual(try d.image(at: 0.5, scale: 1, ground: true, guides: true).dataProvider?.data,
                       try d.image(at: 0.5, scale: 1, ground: true).dataProvider?.data)
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let pile = try loadDrawing(scene: try write("choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\n", "pile.toml"), bindings: bindings)
        XCTAssertEqual(pile.guides(at: 1), Guides())
        XCTAssertEqual(try pile.image(at: 1, scale: 0.5, ground: true, guides: true).dataProvider?.data,
                       try pile.image(at: 1, scale: 0.5, ground: true).dataProvider?.data)
    }

    func testAStillWithNoEndIsOneFrame() throws {
        let d = try scene(rect)
        XCTAssertEqual(d.until, 0)
        XCTAssertEqual(d.frames, 1)
        XCTAssertEqual(d.schedule.length, 0)
        XCTAssertEqual(d.schedule.items.map(\.leaves), [.infinity])
        XCTAssertEqual(try d.image(at: 0, panels: []).width, 1080)
        let dir = scratch.appendingPathComponent("frames")
        try writeFrames(d, to: dir)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path), ["frame-0000.png"])
        // With `end` it holds that long, every frame the same.
        let held = try scene("end = 4\n" + rect)
        XCTAssertEqual(held.frames, 121)
        let first = try XCTUnwrap(try held.image(at: 0, panels: []).dataProvider?.data as Data?)
        XCTAssertEqual(first, try XCTUnwrap(try held.image(at: 4, panels: []).dataProvider?.data as Data?))
        XCTAssertEqual(first, try XCTUnwrap(try d.image(at: 0, panels: []).dataProvider?.data as Data?))
    }

    func testASceneThatMovesAndNeverEndsIsStillRefused() {
        XCTAssertTrue(message { _ = try self.scene(self.rect + "fly = { land = 1, from = [-300, 0] }\n") }.contains("never leaves"))
        XCTAssertTrue(message { _ = try self.scene(self.rect + "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\nexit = { at = 1 }\n") }.contains("rect 1 never leaves"))
    }

    // MARK: A style by path

    let look = "[palette]\nblue = \"#010203\"\n"

    func testAStylePathASceneWritesIsReadFromTheScenesFolder() throws {
        let style = try write(look, "work/looks/mine.toml")
        let url = try write("[style]\nname = \"looks/mine.toml\"\n", "work/scene.toml")
        let d = try loadDrawing(scene: url)
        XCTAssertEqual(try d.env.style.hex("blue"), "#010203")
        XCTAssertEqual(d.sources.map(\.path), [url.path, style.path])
        // Up and across from the scene, and by an absolute path.
        let below = try write("[style]\nname = \"../looks/mine.toml\"\n", "work/deep/scene.toml")
        XCTAssertEqual(try loadDrawing(scene: below).sources.last?.path, style.path)
        let absolute = try write("[style]\nname = \"\(style.path)\"\n", "elsewhere/scene.toml")
        XCTAssertEqual(try loadDrawing(scene: absolute).env.style.hex("blue"), "#010203")
        // The scene's own overrides still win over the file.
        let over = try write("[style]\nname = \"looks/mine.toml\"\npalette = { blue = \"#0a0b0c\" }\n", "work/over.toml")
        XCTAssertEqual(try loadDrawing(scene: over).env.style.hex("blue"), "#0a0b0c")
        // A path with no file is drawn in the fallback look, and the note names where it looked.
        let missing = try write("[style]\nname = \"looks/none.toml\"\n", "work/missing.toml")
        let standIn = try loadDrawing(scene: missing).env.style
        XCTAssertEqual(standIn.missing, "looks/none.toml")
        XCTAssertTrue(try XCTUnwrap(standIn.missingNote).contains("looked for \(scratch.path)/work/looks/none.toml"), standIn.missingNote ?? "")
        // A bare name is still the styles folder's.
        let named = try write("[style]\nname = \"mine\"\n", "elsewhere/named.toml")
        XCTAssertEqual(try loadDrawing(scene: named, styles: scratch.appendingPathComponent("work/looks")).env.style.hex("blue"), "#010203")
    }

    func testAStylePathTheCallerGivesIsReadFromTheWorkingDirectory() throws {
        _ = try write(look, "here/mine.toml")
        let url = try write("", "work/scene.toml")
        let fm = FileManager.default
        let was = fm.currentDirectoryPath
        defer { _ = fm.changeCurrentDirectoryPath(was) }
        XCTAssertTrue(fm.changeCurrentDirectoryPath(scratch.appendingPathComponent("here").path))
        XCTAssertEqual(try loadDrawing(scene: url, style: "mine.toml").env.style.hex("blue"), "#010203")
        // Not from the scene's folder: the same name beside the scene is not what the caller named.
        _ = try write("[palette]\nblue = \"#0d0e0f\"\n", "work/mine.toml")
        XCTAssertEqual(try loadDrawing(scene: url, style: "mine.toml").env.style.hex("blue"), "#010203")
        XCTAssertEqual(try loadDrawing(scene: try write("[style]\nname = \"mine.toml\"\n", "work/own.toml")).env.style.hex("blue"), "#0d0e0f")
    }
}
