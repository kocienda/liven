import XCTest
@testable import LivenKit

final class LivenKitTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A scene written to a temporary file, loaded.
    func drawing(_ toml: String, bindings: Bindings = Bindings(), lenient: Bool = false) throws -> Drawing {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-test-\(UUID().uuidString).toml")
        try toml.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        return try loadDrawing(scene: url, bindings: bindings, lenient: lenient)
    }

    func message(_ body: () throws -> Void) -> String {
        do { try body() } catch { return "\(error)" }
        return ""
    }

    func testTOMLReadsWhatAScenesIsWrittenIn() throws {
        let t = try TOML.parse("""
        # a comment
        size = [1080, 1920]   # trailing
        end = 4.2
        name = "a \\"quoted\\" word"
        literal = 'C:\\path'
        on = true

        [beats]
        snap = 5
        late = 1_000

        [template.block]
        fly = { land = 0.3, from = [-10, 2.5] }
        list = [
          1,
          2,   # with a comment
        ]

        [[shape]]
        kind = "rect"
        [[shape]]
        kind = "disc"
        tuck.cell = "a.b"
        """)
        XCTAssertEqual(t["size"] as? [Int], [1080, 1920])
        XCTAssertEqual(t["end"] as? Double, 4.2)
        XCTAssertEqual(t["name"] as? String, "a \"quoted\" word")
        XCTAssertEqual(t["literal"] as? String, "C:\\path")
        XCTAssertEqual(t["on"] as? Bool, true)
        XCTAssertEqual((t["beats"] as? [String: Any])?["late"] as? Int, 1000)
        let block = (t["template"] as? [String: Any])?["block"] as? [String: Any]
        XCTAssertEqual((block?["fly"] as? [String: Any])?["land"] as? Double, 0.3)
        XCTAssertEqual((block?["list"] as? [Any])?.count, 2)
        let shapes = t["shape"] as? [[String: Any]]
        XCTAssertEqual(shapes?.map { $0["kind"] as? String }, ["rect", "disc"])
        XCTAssertEqual((shapes?[1]["tuck"] as? [String: Any])?["cell"] as? String, "a.b")
    }

    func testTOMLSaysWhichLineIsWrong() {
        XCTAssertTrue(message { _ = try TOML.parse("a = 1\nb = nonsense\n") }.contains("line 2"))
        XCTAssertTrue(message { _ = try TOML.parse("a = 1\na = 2\n") }.contains("set twice"))
    }

    func testAJSONZeroIsANumberNotABoolean() throws {
        let any = try JSONSerialization.jsonObject(with: Data("[0, 1, 2.5, true]".utf8)) as! [Any]
        XCTAssertEqual(any.map { Table.double($0) }, [0, 1, 2.5, nil])
    }

    func testTheExampleSceneLoadsAndDraws() throws {
        let d = try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
        XCTAssertEqual(d.until, 4.2)
        XCTAssertEqual(d.frames, 127)
        XCTAssertNil(d.fadeOut)
        let image = try d.image(at: 2.7, panels: [])
        XCTAssertEqual(image.width, 1080)
        XCTAssertEqual(image.height, 1920)
    }

    func testAShapeFliesRestsMovesAndTucks() throws {
        var bindings = Bindings()
        bindings.cells["row"] = [100, 200, 300, 40]
        let d = try drawing("""
        [beats]
        part = 2.0
        snap = 4.0
        [[shape]]
        kind = "page"
        at = [500, 600]
        size = [360, 460]
        tilt = -9
        fly = { land = 1.0, from_at = [-360, 200] }
        move = { at = "part", dur = 0.5, to = [540, 266], size = [820, 132], morph = true }
        tuck = { cell = "row" }
        """, bindings: bindings) as! Scene
        let a = d.actors[0]
        XCTAssertNil(d.pose(a, 0.5))                              // not yet in flight (flight is 0.4 s)
        let flying = try XCTUnwrap(d.pose(a, 0.8))
        XCTAssertNil(flying.1)                                    // in flight: no time at rest
        XCTAssertLessThan(flying.0.x, 500)
        let resting = try XCTUnwrap(d.pose(a, 1.5))
        XCTAssertEqual(resting.0.x, 500)
        XCTAssertEqual(resting.0.tilt, -9)
        XCTAssertEqual(resting.1, 0.5)
        let sorted = try XCTUnwrap(d.pose(a, 3.0))
        XCTAssertEqual([sorted.0.x, sorted.0.y, sorted.0.w, sorted.0.h, sorted.0.tilt, sorted.0.morph], [540, 266, 820, 132, 0, 1])
        let tucking = try XCTUnwrap(d.pose(a, 4.49))
        XCTAssertEqual(tucking.0.x, 250, accuracy: 1)            // nearly on the cell's center
        XCTAssertEqual(tucking.0.w, 300, accuracy: 1)
        XCTAssertLessThan(tucking.0.alpha, 0.1)                  // and fading onto it
        XCTAssertNil(d.pose(a, 4.5))                              // gone when the tuck (0.5 s) is over
        XCTAssertEqual(d.until, 4.5)
        XCTAssertEqual(d.groundAlpha(3.9), 1)
        XCTAssertEqual(d.groundAlpha(4.2), 0.5, accuracy: 1e-9)   // the ground clears from the snap over 0.4 s
    }

    func testStaggerCountsFromTheShapesPlaceInTheFile() throws {
        let d = try drawing("""
        end = 3
        [template.b]
        kind = "rect"
        size = [10, 10]
        at = [0, 0]
        move = { at = 1.0, stagger = 0.25, to = [5, 5], gone = true }
        [[shape]]
        like = "b"
        [[shape]]
        like = "b"
        [[shape]]
        like = "b"
        """) as! Scene
        XCTAssertEqual(d.actors.map { Scene.gone($0, groups: d.groups) }, [1.3, 1.55, 1.8])
    }

    func testASceneOverridesItsStyleAndAStyleNamesItsColors() throws {
        let d = try drawing("""
        end = 1
        [style.palette]
        amber = "#f5b400"
        [style.shadow]
        alpha = 0.5
        [[shape]]
        kind = "disc"
        color = "amber"
        at = [0, 0]
        size = 10
        """)
        XCTAssertEqual(try d.env.style.hex("amber"), "#f5b400")
        XCTAssertEqual(try d.env.style.hex("blue"), "#3b82f6")     // the rest of the look is untouched
        XCTAssertEqual(d.env.style.shadow.alpha, 0.5)
        XCTAssertEqual(d.env.style.shadow.blur, 30)
        XCTAssertEqual(try d.env.style.hex("#123456"), "#123456")
        XCTAssertTrue(message { _ = try d.env.style.hex("mauve") }.contains("no color `mauve`"))
    }

    func testTheLivenLookIsBuiltInWithEveryRoleOfTugsPalette() throws {
        let liven = try Style.load(name: "liven", dir: nil, overrides: [:])
        let tug = try Style.load(name: "tug", dir: nil, overrides: [:])
        // `liven` is the old look, carried under its own name (the brief's B03 reverses its being `default`'s
        // first name).
        XCTAssertEqual(liven.name, "liven")
        XCTAssertNil(liven.file)
        XCTAssertEqual(Set(liven.palette.keys), Set(tug.palette.keys))
        for role in tug.palette.keys { XCTAssertNotEqual(try liven.hex(role), try tug.hex(role), role) }
        XCTAssertEqual(liven.ground.pattern, "dots")
        // Its type is IBM Plex Sans Bold from the engine's own file, never Apple's system face.
        XCTAssertEqual(liven.font, "IBMPlexSans-Bold")
        XCTAssertEqual(liven.type(20).fontName, "IBMPlexSans-Bold")
        XCTAssertNotEqual(liven.type(20).fontName, NSFont.boldSystemFont(ofSize: 20).fontName)
        // `tug` is still this type's own values, and a name that is neither is still refused.
        XCTAssertEqual(tug.font, Style().font)
        XCTAssertEqual(tug.palette, Style().palette)
        XCTAssertTrue(message { _ = try Style.load(name: "lively", dir: nil, overrides: [:]) }.contains("no style `lively`"))

        // A scene that names it draws in it, under its own overrides; every shape kind draws in it.
        var shapes = ""
        for (i, kind) in ShapeKinds.all.map(\.name).enumerated() where !["crop", "picture"].contains(kind) && !ShapeKinds.uninserted.contains(kind) {
            // A line is placed by its ends; every other kind by `at` and `size`.
            if kind == "line" {
                shapes += "[[shape]]\nkind = \"line\"\nfrom = [\(i * 60 - 325), 0]\nto = [\(i * 60 - 275), 0]\n"
            } else if kind == "limb" {
                shapes += "[[shape]]\nkind = \"limb\"\nfrom = [\(i * 60 - 325), 0]\nto = [\(i * 60 - 275), 0]\nwidth = [20, 10]\n"
            } else {
                shapes += "[[shape]]\nkind = \"\(kind)\"\nat = [\(i * 60 - 300), 0]\nsize = 50\n"
            }
            if kind == "symbol" { shapes += "name = \"star\"\n" }
            if kind == "text" { shapes += "text = \"A\"\n" }
            if kind == "mark" { shapes += "state = \"working\"\n" }
            if kind == "path" { shapes += "d = \"M 0 0 L 20 10\"\n" }
            if kind == "arc" { shapes += "angles = [0, 180]\n" }
            if kind == "polygon" { shapes += "sides = 5\n" }
            if kind == "star" { shapes += "points = 5\n" }
        }
        let d = try drawing("size = [800, 200]\nend = 1\n\n[style]\nname = \"liven\"\n[style.palette]\nblue = \"#123456\"\n\n" + shapes)
        XCTAssertEqual(d.env.style.name, "liven")
        XCTAssertEqual(try d.env.style.hex("blue"), "#123456")
        XCTAssertEqual(try d.env.style.hex("green"), try liven.hex("green"))
        XCTAssertEqual(d.env.style.ground.color, liven.ground.color)
        XCTAssertNoThrow(try d.image(at: 0, panels: []))
    }

    func testAFileNamedLivenIsTheOneRead() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-styles-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try "[ground]\ncolor = \"#ff0000\"\n".write(to: dir.appendingPathComponent("liven.toml"), atomically: true, encoding: .utf8)
        let style = try Style.load(name: "liven", dir: dir, overrides: [:])
        XCTAssertEqual(style.ground.color, "#ff0000")
        XCTAssertNotNil(style.file)
    }

    func testAMistakeInASceneIsNamed() {
        let shape = "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n" + shape + "colour = \"blue\"\n") }.contains("`shape[0].colour` is not a key here"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[[shape]]\nkind = \"blob\"\n") }.contains("no shape kind `blob`"))
        // A shape with no act at all is a still, one frame, and needs no `end`; one that arrives and never leaves does.
        XCTAssertTrue(message { _ = try self.drawing(shape + "fly = { land = 1, from = [-100, 0] }\n") }.contains("never leaves"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n" + shape + "exit = { at = \"later\" }\n") }.contains("names the beat `later`"))
        XCTAssertTrue(message { _ = try self.drawing("[beats]\nsnap = 1\n" + shape + "tuck = { cell = \"a.b\" }\n") }.contains("names `a.b`, which the bindings do not have"))
    }

    func testCheckNotesTheCellsASceneNeeds() throws {
        let d = try drawing("[beats]\nsnap = 1\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ntuck = { cell = \"a.b\" }\n", lenient: true)
        XCTAssertEqual(d.env.needs, ["a.b"])
        XCTAssertTrue(d.report.contains("\"needs\":[\"a.b\"]"))
    }

    func testThePileReportsTheFadeItsComposerApplies() throws {
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let d = try drawing("choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\nfade = 0.35\n", bindings: bindings)
        XCTAssertEqual(d.frames, 204)
        XCTAssertEqual(d.fadeOut?.at, 6.4)
        XCTAssertEqual(d.fadeOut?.dur, 0.35)
        XCTAssertEqual(try d.image(at: 5, panels: []).width, 1080)
    }

    // MARK: Groups

    func testAChildGoesWhereItsGroupGoes() throws {
        let d = try drawing("""
        end = 3
        [group.body]
        at = [1000, 500]
        fly = { land = 1.0, from = [400, 0], flight = 0.5 }
        [[shape]]
        in = "body"
        kind = "rect"
        at = [30, -40]
        size = [100, 60]
        """) as! Scene
        let a = d.actors[0]
        XCTAssertNil(d.framePose(a, 0.4))                         // the group's flight starts at 0.5
        let flying = try XCTUnwrap(d.framePose(a, 0.75))
        let group = try XCTUnwrap(d.pose(d.groups[0], 0.75))
        XCTAssertGreaterThan(group.0.x, 1000)
        XCTAssertEqual(flying.0.x, group.0.x + 30)                // it has moved by what the group has
        XCTAssertEqual(flying.0.y, 460)
        XCTAssertNil(flying.1)                                    // and is not at rest while its group flies
        let resting = try XCTUnwrap(d.framePose(a, 2))
        XCTAssertEqual([resting.0.x, resting.0.y, resting.0.w, resting.0.h, resting.0.tilt, resting.0.alpha], [1030, 460, 100, 60, 0, 1])
        XCTAssertEqual(resting.1, 2)
    }

    func testAGroupScalesAndTurnsItsChildren() throws {
        let d = try drawing("""
        end = 1
        [group.body]
        at = [500, 500]
        scale = 2
        tilt = 90
        [[shape]]
        in = "body"
        kind = "rect"
        at = [100, 0]
        size = [40, 30]
        tilt = 5
        """) as! Scene
        let p = try XCTUnwrap(d.framePose(d.actors[0], 0.5)).0
        XCTAssertEqual(p.x, 500, accuracy: 1e-9)
        XCTAssertEqual(p.y, 700, accuracy: 1e-9)
        XCTAssertEqual([p.w, p.h, p.tilt], [80, 60, 95])
        XCTAssertEqual(d.restScale(d.actors[0]), 2)
    }

    func testANestedGroupComposes() throws {
        let d = try drawing("""
        end = 1
        [group.desk]
        at = [100, 200]
        scale = 2
        [group.phone]
        in = "desk"
        at = [10, 20]
        scale = 3
        [[shape]]
        in = "phone"
        kind = "rect"
        at = [1, 2]
        size = [5, 7]
        """) as! Scene
        let p = try XCTUnwrap(d.framePose(d.actors[0], 0.5)).0
        // The phone's origin is at 100 + 2·10, 200 + 2·20; the child is 6 times its offset from there.
        XCTAssertEqual([p.x, p.y, p.w, p.h], [126, 252, 30, 42])
        XCTAssertTrue(d.summary.contains("  group phone (in desk): there from 0"))
        XCTAssertTrue(d.summary.contains("  rect 1 (in phone): there from 0"))
    }

    func testAGroupDrawsWhatItsShapesPlacedOneByOneDraw() throws {
        let look = """
        size = [640, 360]
        end = 2
        [template.part]
        shadow = false
        """
        let flat = try drawing(look + """

        fly = { land = 1.0, from = [300, 40], flight = 0.5 }
        [[shape]]
        like = "part"
        kind = "rect"
        color = "blue"
        radius = 20
        at = [300, 180]
        size = [200, 240]
        [[shape]]
        like = "part"
        kind = "disc"
        color = "orange"
        at = [300, 120]
        size = [60, 60]
        [[shape]]
        like = "part"
        kind = "rect"
        color = "white"
        radius = 4
        at = [330, 250]
        size = [90, 16]
        """)
        let grouped = try drawing(look + """

        [group.body]
        at = [300, 180]
        fly = { land = 1.0, from = [300, 40], flight = 0.5 }
        [[shape]]
        like = "part"
        in = "body"
        kind = "rect"
        color = "blue"
        radius = 20
        at = [0, 0]
        size = [200, 240]
        [[shape]]
        like = "part"
        in = "body"
        kind = "disc"
        color = "orange"
        at = [0, -60]
        size = [60, 60]
        [[shape]]
        like = "part"
        in = "body"
        kind = "rect"
        color = "white"
        radius = 4
        at = [30, 70]
        size = [90, 16]
        """)
        for t in [0.2, 0.6, 0.8, 1.0, 1.5] {
            let a = try flat.image(at: t, panels: []), b = try grouped.image(at: t, panels: [])
            XCTAssertEqual(a.width, b.width)
            XCTAssertEqual(a.height, b.height)
            XCTAssertEqual(a.dataProvider?.data as Data?, b.dataProvider?.data as Data?, "at \(t) s")
        }
    }

    func testAMistakeInAGroupIsNamed() {
        let shape = "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[group.a]\nat = [0, 0]\n" + shape + "in = \"b\"\n") }
            .contains("`shape[0].in` names the group `b`, which `[group]` does not have (it has: a)"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[group.a]\nat = [0, 0]\nin = \"b\"\n[group.b]\nat = [0, 0]\nin = \"a\"\n" + shape) }
            .contains("`group.a` is inside itself (a → b → a)"))
        XCTAssertTrue(message { _ = try self.drawing("[beats]\nsnap = 1\n[group.a]\nat = [0, 0]\n" + shape + "in = \"a\"\ntuck = { cell = [0, 0, 1, 1] }\n") }
            .contains("a shape in a group cannot `tuck`"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[group.a]\nat = [0, 0]\nmove = { at = 0.5, size = [2, 2] }\n" + shape) }
            .contains("`group.a.move.size` is not a key here"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[group.a]\nat = [0, 0]\ncorner = [0, 0]\n" + shape) }
            .contains("`group.a.corner` is not a key here"))
    }

    func testASceneEndsWhenItsGroupLeaves() throws {
        let d = try drawing("""
        [group.body]
        at = [0, 0]
        exit = { at = 2.0, dur = 0.5, by = [0, 900] }
        [[shape]]
        in = "body"
        kind = "rect"
        at = [0, 0]
        size = [10, 10]
        """) as! Scene
        XCTAssertEqual(d.until, 2.5)
        XCTAssertEqual(Scene.gone(d.actors[0], groups: d.groups), 2.5)
        XCTAssertNotNil(d.framePose(d.actors[0], 2.4))
        XCTAssertNil(d.framePose(d.actors[0], 2.5))
    }

    // MARK: Anchors

    let mac = """
    end = 1
    [[shape]]
    id = "mac"
    kind = "laptop"
    tip = 0.26
    at = [560, 520]

    """

    func testAGroupIsPlacedOnAPartOfAShape() throws {
        // The screen of a laptop 860 by 600 with tip 0.26 is x 241.8 to 878.2, y 245.8 to 638.2: center (560, 442).
        let on = try drawing(mac + "size = [860, 600]\n[group.term]\non = \"mac.screen\"\n") as! Scene
        XCTAssertEqual(on.groups[0].x, 560, accuracy: 1e-9)
        XCTAssertEqual(on.groups[0].y, 442, accuracy: 1e-9)
        XCTAssertEqual(on.groups[0].w, 1)
        let offset = try drawing(mac + "size = [860, 600]\n[group.term]\non = \"mac.screen\"\nat = [10, -5]\n") as! Scene
        XCTAssertEqual(offset.groups[0].x, 570, accuracy: 1e-9)
        XCTAssertEqual(offset.groups[0].y, 437, accuracy: 1e-9)
    }

    func testFitScalesAGroupToThePartItIsOn() throws {
        let group = "[group.term]\non = \"mac.screen\"\nfit = 318.2\n[[shape]]\nin = \"term\"\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        let small = try drawing(mac + "size = [860, 600]\n" + group) as! Scene
        XCTAssertEqual(small.groups[0].w, 2, accuracy: 1e-9)
        XCTAssertEqual(small.groups[0].h, 2, accuracy: 1e-9)
        let large = try drawing(mac + "size = [1720, 1200]\n" + group) as! Scene
        XCTAssertEqual(large.groups[0].w, 4, accuracy: 1e-9)
        // Twice the laptop about the same center: the lid's top is at −80 and the hinge at 808, so the screen's
        // center is at 364.
        XCTAssertEqual(large.groups[0].x, 560, accuracy: 1e-9)
        XCTAssertEqual(large.groups[0].y, 364, accuracy: 1e-9)
        let child = try XCTUnwrap(large.framePose(large.actors[1], 0.5)).0
        XCTAssertEqual(child.w, 40, accuracy: 1e-9)
    }

    func testAShapeIsPlacedOnABoxOrAWindowsBody() throws {
        // Written before its target, which is further down the file.
        let d = try drawing("""
        end = 1
        [[shape]]
        kind = "disc"
        on = "mac"
        size = 20
        [[shape]]
        kind = "disc"
        on = "win.body"
        at = [3, 4]
        size = 20
        [[shape]]
        id = "mac"
        kind = "laptop"
        at = [560, 520]
        size = [860, 600]
        [[shape]]
        id = "win"
        kind = "window"
        at = [1000, 400]
        size = [400, 300]
        """) as! Scene
        XCTAssertEqual([d.actors[0].x, d.actors[0].y], [560, 520])
        // A window 300 tall has a bar of 36, so its body's center is 18 below its box's.
        XCTAssertEqual([d.actors[1].x, d.actors[1].y], [1003, 422])
    }

    func testAnAnchorComesThroughTheGroupItsTargetIsIn() throws {
        let d = try drawing("""
        end = 1
        [group.desk]
        at = [100, 50]
        scale = 2
        [group.note]
        on = "card"
        fit = 30
        [[shape]]
        in = "desk"
        id = "card"
        kind = "rect"
        at = [200, 100]
        size = [60, 40]
        """) as! Scene
        let note = d.groups[1]
        XCTAssertEqual(note.name, "note")
        XCTAssertEqual([note.x, note.y, note.w], [500, 250, 4])   // 100 + 2·200, 50 + 2·100; 60 wide is 120 in the frame
    }

    func testAMistakeInAnAnchorIsNamed() {
        let mac = self.mac + "size = [860, 600]\n"
        let dot = "[[shape]]\nkind = \"disc\"\nsize = 10\n"
        XCTAssertTrue(message { _ = try self.drawing(mac + dot + "on = \"pc\"\n") }.contains("`shape[1].on` names `pc`, which no shape's `id` is (there are: mac)"))
        XCTAssertTrue(message { _ = try self.drawing(mac + dot + "on = \"mac.lid\"\n") }.contains("a `laptop` has no part `lid` (it has: box, screen)"))
        XCTAssertTrue(message { _ = try self.drawing(mac + "[group.g]\nat = [0, 0]\n" + dot + "on = \"mac\"\nin = \"g\"\n") }.contains("`shape[1].on` beside `in`"))
        XCTAssertTrue(message { _ = try self.drawing(mac + "[group.g]\non = \"mac\"\nfit = 10\nscale = 2\n") }.contains("`group.g.fit` beside `scale`"))
        XCTAssertTrue(message { _ = try self.drawing(mac + "[group.g]\nat = [0, 0]\nfit = 10\n") }.contains("`group.g.fit` needs `on`"))
        XCTAssertTrue(message { _ = try self.drawing(mac + dot + "on = \"mac\"\nfit = 10\n") }.contains("`shape[1].fit`: only a group can `fit`"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[group.g]\non = \"x\"\n[[shape]]\nid = \"x\"\nin = \"g\"\nkind = \"disc\"\nat = [0, 0]\nsize = 10\n") }
            .contains("`group.g` is placed on `x`, which is inside it"))
        XCTAssertTrue(message { _ = try self.drawing(mac + dot + "id = \"mac\"\nat = [0, 0]\n") }.contains("`mac` is already a group's name or another shape's `id`"))
        XCTAssertTrue(message { _ = try self.drawing(mac + "[group.mac]\nat = [0, 0]\n") }.contains("`mac` is already a group's name or another shape's `id`"))
        XCTAssertTrue(message { _ = try self.drawing(mac + dot + "id = \"a.b\"\nat = [0, 0]\n") }.contains("`shape[1].id` cannot have a dot"))
    }

    // MARK: blink and type-on

    func bytes(_ d: Drawing, _ t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    func testABlinkIsDarkForOffAndLitForOn() throws {
        let shape = "[[shape]]\nkind = \"rect\"\nat = [50, 50]\nsize = [10, 10]\n"
        let d = try drawing("end = 4\n" + shape + "blink = { at = 1, on = 0.5, off = 0.4, count = 2 }\n") as! Scene
        let a = d.actors[0]
        for t in [0.5, 0.99, 1.41, 1.89, 2.31, 3.0, 100] { XCTAssertFalse(d.dark(a, t), "lit at \(t)") }
        for t in [1.01, 1.39, 1.91, 2.29] { XCTAssertTrue(d.dark(a, t), "dark at \(t)") }
        XCTAssertTrue(d.summary.contains { $0.contains("rect 1: there from 0, blinks 1.00") })

        // The defaults: on 0.5, off 0.4, three times, and lit afterwards.
        let plain = try drawing("end = 4\n" + shape + "blink = { at = 1 }\n") as! Scene
        for t in [1.2, 2.1, 3.0] { XCTAssertTrue(plain.dark(plain.actors[0], t), "dark at \(t)") }
        for t in [1.6, 2.5, 3.4, 3.9] { XCTAssertFalse(plain.dark(plain.actors[0], t), "lit at \(t)") }

        // With `stay = false` the last dark never ends, and that is the shape leaving.
        let goes = try drawing(shape + "blink = { at = 1, on = 0.5, off = 0.4, count = 2, stay = false }\n") as! Scene
        for t in [1.01, 1.39, 1.91, 2.29, 2.31, 50] { XCTAssertTrue(goes.dark(goes.actors[0], t), "dark at \(t)") }
        for t in [1.41, 1.89] { XCTAssertFalse(goes.dark(goes.actors[0], t), "lit at \(t)") }
        XCTAssertEqual(goes.until, 1.9, accuracy: 1e-9)
    }

    func testABlinkingGroupDarkensItsChildren() throws {
        let stays = """
        size = [320, 200]
        end = 3
        [[shape]]
        kind = "disc"
        color = "orange"
        shadow = false
        at = [60, 60]
        size = [40, 40]
        """
        let with = try drawing(stays + """

        [group.lamp]
        at = [200, 100]
        blink = { at = 1, on = 0.5, off = 0.4, count = 2 }
        [[shape]]
        in = "lamp"
        kind = "rect"
        color = "blue"
        at = [0, 0]
        size = [80, 60]
        [[shape]]
        in = "lamp"
        kind = "text"
        text = "on"
        at = [0, 0]
        size = [60, 30]
        """)
        let without = try drawing(stays)
        XCTAssertEqual(try bytes(with, 1.2), try bytes(without, 1.2))
        XCTAssertEqual(try bytes(with, 2.0), try bytes(without, 2.0))
        XCTAssertNotEqual(try bytes(with, 0.5), try bytes(without, 0.5))
        XCTAssertNotEqual(try bytes(with, 1.6), try bytes(without, 1.6))
        XCTAssertEqual(try bytes(with, 1.6), try bytes(with, 2.6))
    }

    let typing = """
    size = [640, 200]
    end = 3
    [[shape]]
    kind = "disc"
    color = "orange"
    shadow = false
    at = [40, 40]
    size = [30, 30]
    """
    func line(_ text: String, _ more: String = "") -> String {
        "\n[[shape]]\nkind = \"text\"\ntext = \"\(text)\"\nshadow = false\nat = [320, 110]\nsize = [500, 60]\n" + more
    }

    func testALineTypesOnACharacterAtATime() throws {
        let d = try drawing(typing + line("abcdefghij", "type = { at = 1, cps = 10 }\n")) as! Scene
        let a = d.actors[1]
        XCTAssertNil(d.typed(d.actors[0], 1.2))
        for (t, n) in [(0.5, 0), (0.99, 0), (1.0, 1), (1.05, 1), (1.45, 5), (1.85, 9), (1.95, 10), (2.5, 10), (99, 10)] {
            XCTAssertEqual(d.typed(a, t), n, "at \(t) s")
        }
        XCTAssertTrue(d.summary.contains { $0.contains("text 2: there from 0, types 1.00") })

        // Nothing of the line before its first character; then more of it with each.
        let bare = try drawing(typing)
        XCTAssertEqual(try bytes(d, 0.99), try bytes(bare, 0.99))
        XCTAssertNotEqual(try bytes(d, 1.0), try bytes(bare, 1.0))
        XCTAssertNotEqual(try bytes(d, 1.05), try bytes(d, 1.45))
        XCTAssertNotEqual(try bytes(d, 1.85), try bytes(d, 1.95))

        // `dur` is the whole line's time; the default is 20 characters a second.
        let over = try drawing(typing + line("abcdefghij", "type = { at = 1, dur = 0.5 }\n")) as! Scene
        XCTAssertEqual(over.typed(over.actors[1], 1.12), 3)
        XCTAssertEqual(over.typed(over.actors[1], 1.47), 10)
        XCTAssertEqual(over.typed(over.actors[1], 1.5), 10)
        let usual = try drawing(typing + line("abcdefghij", "type = { at = 1 }\n")) as! Scene
        XCTAssertEqual(usual.typed(usual.actors[1], 1.12), 3)
    }

    func testATypedLineOnceWholeIsAnUntypedLine() throws {
        let typed = try drawing(typing + line("$ telnet iphone", "type = { at = 1, cps = 30 }\n"))
        let whole = try drawing(typing + line("$ telnet iphone"))
        XCTAssertEqual(try bytes(typed, 1.6), try bytes(whole, 1.6))
        XCTAssertEqual(try bytes(typed, 2.9), try bytes(whole, 2.9))
        XCTAssertNotEqual(try bytes(typed, 1.2), try bytes(whole, 1.2))
    }

    func testTheStartOfATypedLineStandsWhereItStandsInTheWholeLine() throws {
        let typed = try drawing(typing + line("ab", "type = { at = 1, cps = 2 }\n"))
        let one = try typed.image(at: 1.2, panels: []), two = try typed.image(at: 2.0, panels: [])
        let none = try typed.image(at: 0.5, panels: [])
        let a = try XCTUnwrap(one.dataProvider?.data as Data?), b = try XCTUnwrap(two.dataProvider?.data as Data?)
        let e = try XCTUnwrap(none.dataProvider?.data as Data?)
        let row = one.bytesPerRow, px = one.bitsPerPixel / 8
        func column(_ data: Data, _ x: Int) -> [UInt8] {
            var out: [UInt8] = []
            for y in 0..<one.height { out.append(contentsOf: data[(y * row + x * px)..<(y * row + (x + 1) * px)]) }
            return out
        }
        // The first character's ink: the columns the one-character frame has and the empty frame does not.
        let ink = (0..<one.width).filter { column(a, $0) != column(e, $0) }
        let first = try XCTUnwrap(ink.first), last = try XCTUnwrap(ink.last)
        XCTAssertGreaterThan(last - first, 10)
        XCTAssertLessThan(last, one.width / 2, "the first of two characters is left of the line's middle")
        for x in 0...last { XCTAssertEqual(column(a, x), column(b, x), "column \(x)") }
        XCTAssertNotEqual(a, b)
    }

    func testAMistakeInABlinkOrATypeIsNamed() {
        let shape = "end = 2\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        let text = "end = 2\n[[shape]]\nkind = \"text\"\ntext = \"hi\"\nat = [0, 0]\nsize = [10, 10]\n"
        XCTAssertTrue(message { _ = try self.drawing(shape + "type = { at = 1 }\n") }.contains("`shape[0].type`: only a `text` shape can `type`"))
        XCTAssertTrue(message { _ = try self.drawing(text + "type = { at = 1, cps = 10, dur = 1 }\n") }.contains("one of `cps`, `dur`"))
        XCTAssertTrue(message { _ = try self.drawing(text + "type = { cps = 10 }\n") }.contains("`shape[0].type.at`"))
        XCTAssertTrue(message { _ = try self.drawing(shape + "blink = { at = 1, count = 0 }\n") }.contains("`shape[0].blink.count` is a whole number, at least 1"))
        XCTAssertTrue(message { _ = try self.drawing(shape + "blink = { at = 1, off = 0 }\n") }.contains("`shape[0].blink.off` is more than 0"))
        XCTAssertTrue(message { _ = try self.drawing(shape + "blink = { at = 1, on = -1 }\n") }.contains("`shape[0].blink.on` is more than 0"))
        XCTAssertTrue(message { _ = try self.drawing("end = 2\n[group.g]\nat = [0, 0]\ntype = { at = 1 }\n" + shape.dropFirst(8)) }.contains("`group.g.type` is not a key here"))
    }

    // MARK: cast members

    /// A scene in a fresh folder with its cast members beside it in `props/` (or in `elsewhere/`, handed to the loader).
    func staged(_ toml: String, props: [String: String], elsewhere: [String: String] = [:]) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        for (folder, files) in [("props", props), ("elsewhere", elsewhere)] where !files.isEmpty {
            let at = dir.appendingPathComponent(folder)
            try FileManager.default.createDirectory(at: at, withIntermediateDirectories: true)
            for (name, text) in files { try text.write(to: at.appendingPathComponent("\(name).toml"), atomically: true, encoding: .utf8) }
        }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("scene.toml")
        try toml.write(to: url, atomically: true, encoding: .utf8)
        return try loadDrawing(scene: url, props: elsewhere.isEmpty ? nil : dir.appendingPathComponent("elsewhere")) as! Scene
    }

    let lamp = """
    [params]
    lit = 1
    glass = "blue"

    [template.part]
    shadow = false

    [[shape]]
    like = "part"
    kind = "rect"
    color = "white"
    at = [0, 40]
    size = [20, 80]

    [[shape]]
    like = "part"
    kind = "disc"
    color = "$glass"
    at = [0, -20]
    size = [60, 60]
    appear = { at = "$lit", dur = 0.2, scale = 1.0 }

    [[shape]]
    like = "part"
    kind = "text"
    text = "$ ls"
    at = [0, 90]
    size = [60, 20]
    appear = { at = "$lit+0.15", dur = 0.2 }
    """

    func testACastMembersUseBecomesAGroupOfItsShapes() throws {
        let d = try staged("""
        size = [640, 360]
        end = 3
        [[shape]]
        cast-member = "lamp"
        at = [300, 150]
        """, props: ["lamp": lamp])
        XCTAssertEqual(d.groups.map(\.name), ["lamp#1"])
        XCTAssertEqual(d.groups[0].castMember, "lamp")
        XCTAssertEqual(d.actors.count, 3)
        XCTAssertTrue(d.actors.allSatisfy { $0.parent == 0 })
        let post = try XCTUnwrap(d.framePose(d.actors[0], 2.5)?.0), bulb = try XCTUnwrap(d.framePose(d.actors[1], 2.5)?.0)
        XCTAssertEqual([post.x, post.y, post.w, post.h], [300, 190, 20, 80])
        XCTAssertEqual([bulb.x, bulb.y], [300, 130])
        XCTAssertEqual(d.actors[0].shadow, false, "the cast member's own template reached its shape")
        XCTAssertTrue(d.summary.contains { $0.hasPrefix("  group lamp#1 (sprite of lamp): ") })
    }

    func testACastMembersParamsAreItsDefaultsOrWhatTheUseGives() throws {
        func appears(_ a: Scene.Actor) -> Double? { if case .appear(let e) = a.enter { return e.at } else { return nil } }
        let plain = try staged("end = 5\n[[shape]]\ncast-member = \"lamp\"\nat = [0, 0]\n", props: ["lamp": lamp])
        XCTAssertEqual(appears(plain.actors[1]), 1)
        XCTAssertEqual(try XCTUnwrap(appears(plain.actors[2])), 1.15, accuracy: 1e-12)

        let given = try staged("""
        end = 5
        [beats]
        chirp = 2.5
        [[shape]]
        cast-member = "lamp"
        at = [0, 0]
        with = { lit = "chirp", glass = "orange" }
        [[shape]]
        cast-member = "lamp"
        at = [0, 0]
        with = { lit = 3 }
        """, props: ["lamp": lamp])
        XCTAssertEqual(appears(given.actors[1]), 2.5)
        XCTAssertEqual(try XCTUnwrap(appears(given.actors[2])), 2.65, accuracy: 1e-12)
        XCTAssertEqual(appears(given.actors[4]), 3)
        XCTAssertEqual(try XCTUnwrap(appears(given.actors[5])), 3.15, accuracy: 1e-12)

        // A color param reaches the shape, and a `$` no name follows is a `$`.
        let blue = try XCTUnwrap(plain.actors[1].shape as? Block), orange = try XCTUnwrap(given.actors[1].shape as? Block)
        guard case .color(let bluePaint) = blue.paint.fill, case .color(let orangePaint) = orange.paint.fill else { return XCTFail("not colors") }
        XCTAssertEqual(bluePaint, try plain.env.style.color("blue"))
        XCTAssertEqual(orangePaint, try given.env.style.color("orange"))
        XCTAssertEqual((plain.actors[2].shape as? Word)?.text, "$ ls")

        // The two ways a `$name` is answered.
        let params: [String: Any] = ["lit": 2, "water": "blue", "half": 0.5]
        func sub(_ s: String) throws -> Any { try CastMembers.substitute(s, params) { LivenError("no \($0)") } }
        XCTAssertEqual(try sub("$lit") as? Int, 2)
        XCTAssertEqual(try sub("$water") as? String, "blue")
        XCTAssertEqual(try sub("$lit+0.15") as? String, "2+0.15")
        XCTAssertEqual(try sub("$half-$lit") as? String, "0.5-2")
        XCTAssertEqual(try sub("$water2") as? String, "blue2")
        XCTAssertEqual(try sub("costs $5, $ and $") as? String, "costs $5, $ and $")
        XCTAssertThrowsError(try sub("$nope"))
    }

    func testTwoUsesOfACastMemberStandApartAndAUseCanBeNamed() throws {
        let d = try staged("""
        end = 5
        [[shape]]
        cast-member = "lamp"
        at = [100, 100]
        [[shape]]
        cast-member = "lamp"
        id = "desk"
        at = [400, 100]
        scale = 2
        [[shape]]
        cast-member = "lamp"
        at = [700, 100]
        with = { glass = "orange" }
        [[shape]]
        in = "desk"
        kind = "rect"
        at = [10, 0]
        size = [4, 4]
        """, props: ["lamp": lamp])
        XCTAssertEqual(d.groups.map(\.name), ["desk", "lamp#1", "lamp#2"])
        XCTAssertTrue(d.summary.contains { $0.hasPrefix("  group lamp#1 (sprite of lamp)") })
        XCTAssertTrue(d.summary.contains { $0.hasPrefix("  group lamp#2 (sprite of lamp)") })
        XCTAssertTrue(d.summary.contains { $0.hasPrefix("  group desk (sprite of lamp)") })
        let first = try XCTUnwrap(d.framePose(d.actors[0], 4)?.0), named = try XCTUnwrap(d.framePose(d.actors[3], 4)?.0)
        let third = try XCTUnwrap(d.framePose(d.actors[6], 4)?.0), guest = try XCTUnwrap(d.framePose(d.actors[9], 4)?.0)
        XCTAssertEqual([first.x, first.y, first.w], [100, 140, 20])
        XCTAssertEqual([named.x, named.y, named.w], [400, 180, 40])
        XCTAssertEqual([third.x, third.y], [700, 140])
        XCTAssertEqual([guest.x, guest.y, guest.w], [420, 100, 8])
    }

    func testACastMembersShapesAreDrawnWhereItsUseStands() throws {
        let dot = "[[shape]]\nkind = \"disc\"\nat = [5, 5]\nsize = [4, 4]\n"
        let d = try staged("end = 5\n" + dot + "[[shape]]\ncast-member = \"lamp\"\nat = [0, 0]\n" + dot.replacingOccurrences(of: "disc", with: "page"), props: ["lamp": lamp])
        XCTAssertEqual(d.actors.map(\.name), ["disc 1", "rect 2", "disc 3", "text 4", "page 5"])
        XCTAssertEqual(d.actors.map(\.index), [0, 1, 2, 3, 4])
    }

    func testTheCastMembersFolderGivenWinsOverTheOneBesideTheScene() throws {
        let scene = "end = 5\n[[shape]]\ncast-member = \"lamp\"\nat = [0, 0]\n"
        let one = "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [1, 1]\n"
        XCTAssertEqual(try staged(scene, props: ["lamp": lamp]).actors.count, 3)
        XCTAssertEqual(try staged(scene, props: ["lamp": lamp], elsewhere: ["lamp": one]).actors.count, 1)
    }

    func testAMistakeInACastMemberIsNamed() {
        let use = "end = 5\n[[shape]]\ncast-member = \"lamp\"\nat = [0, 0]\n"
        let shape = "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [1, 1]\n"
        // `my-lamp` is a name no member of the built-in cast can take: a `my-` name is kept for the tests' own cast members.
        let missing = use.replacingOccurrences(of: "\"lamp\"", with: "\"my-lamp\"")
        let none = message { _ = try self.staged(missing, props: ["other": self.lamp]) }
        XCTAssertTrue(none.contains("`shape[0].cast-member`: no cast member `my-lamp` (looked for /"), none)
        XCTAssertTrue(none.contains("/props/my-lamp.toml, and in the cast of style `tug` and its fallbacks: "), none)
        XCTAssertTrue(message { _ = try self.staged(use + "with = { lid = 2 }\n", props: ["lamp": self.lamp]) }
            .contains("`shape[0].with.lid` is not a param of the cast member `lamp` (it has: glass, lit)"))
        XCTAssertTrue(message { _ = try self.staged(use, props: ["lamp": "[params]\nlit = 1\n" + shape + "color = \"$tint\"\n"]) }
            .contains("`cast member lamp: shape[0].color` asks for `$tint`, which is not a param of the cast member `lamp` (it has: lit)"))
        // A cast member's shape may name itself, its `id` its own in each use; where it stands belongs to the scene, but
        // for the part of its own rig it is `in`.
        XCTAssertTrue(message { _ = try self.staged(use, props: ["lamp": shape + "on = \"x\"\n"]) }
            .contains("`cast member lamp: shape[0].on` is not a key here: a cast member's shape cannot have `on` or `tuck`"))
        XCTAssertTrue(message { _ = try self.staged(use, props: ["lamp": shape + "in = \"x\"\n"]) }
            .contains("`cast member lamp: shape[0].in` names `x`, which is no part of the cast member `lamp` (it has none)"))
        XCTAssertNoThrow(try self.staged(use, props: ["lamp": shape + "id = \"x\"\n"]))
        XCTAssertTrue(message { _ = try self.staged(use, props: ["lamp": "end = 2\n" + shape]) }
            .contains("cast member `lamp`: `end` is not a key here (known: about, bingo, category, drawn, face, form, gesture, group, haze, height, label, light, lines, look, mark, material, mm, params, pose, reach, shape, slot, template, view)"))
        XCTAssertTrue(message { _ = try self.staged(use + "kind = \"rect\"\n", props: ["lamp": shape]) }.contains("`shape[0].kind` is not a key here"))
        XCTAssertTrue(message { _ = try self.staged(use, props: ["lamp": shape + "radius = \"big\"\n"]) }.contains("`cast member lamp: shape[0].radius`"))
        XCTAssertTrue(message { _ = try self.staged(use + "id = \"g\"\n[group.g]\nat = [0, 0]\n", props: ["lamp": shape]) }
            .contains("`shape[0].id`: `g` is already a group's name or another shape's `id`"))
        // A time is a beat or a number before an offset, and still says so when it is neither.
        XCTAssertTrue(message { _ = try self.drawing("end = 5\n" + shape + "appear = { at = \"soon+1\" }\n") }.contains("names the beat `soon`"))
        // A number may stand where a beat does, but only one written in digits: these are beats nobody declared.
        for word in ["inf", "nan", "0x10", "infinity+1"] {
            XCTAssertTrue(message { _ = try self.drawing("end = 5\n" + shape + "appear = { at = \"\(word)\" }\n") }.contains("names the beat"), word)
        }
        XCTAssertTrue(message { _ = try self.drawing("end = \"inf\"\n" + shape) }.contains("names the beat `inf`"))
    }

    // MARK: chirp, restated

    /// `Examples/chirp.toml` is the original `chirp` (the fixture, never edited) written on groups, a cast member, an
    /// anchor, blink and type-on. It must draw the original's picture: every frame before the first terminal line
    /// and the last frame byte for byte, and in between differ only inside the terminal's page, where typed lines
    /// and a blinking cursor are meant to look unlike three fades and four rects.
    func testChirpRewrittenDrawsTheOriginal() throws {
        let flat = try loadDrawing(scene: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/chirp-flat.toml"))
        let made = try loadDrawing(scene: package.appendingPathComponent("Examples/chirp.toml"))
        XCTAssertEqual(flat.frames, 208)
        XCTAssertEqual(made.frames, 208)
        let page = (x: 296..<824, y: 325..<591)
        var differing = 0
        var failures: [String] = []
        for f in 0...207 {
            try autoreleasepool {
                let t = Double(f) / 30
                let a = try flat.image(at: t, panels: []), b = try made.image(at: t, panels: [])
                let da = try XCTUnwrap(a.dataProvider?.data as Data?), db = try XCTUnwrap(b.dataProvider?.data as Data?)
                XCTAssertEqual(da.count, db.count)
                XCTAssertEqual(a.bitsPerPixel, 32)
                if da == db { return }
                let whole = f <= 77 || f == 207
                if !whole { differing += 1 }
                let row = a.bytesPerRow
                var outside = 0
                var first: (x: Int, y: Int)?
                da.withUnsafeBytes { (pa: UnsafeRawBufferPointer) in
                    db.withUnsafeBytes { (pb: UnsafeRawBufferPointer) in
                        for y in 0..<a.height where memcmp(pa.baseAddress! + y * row, pb.baseAddress! + y * row, a.width * 4) != 0 {
                            for x in 0..<a.width where pa.loadUnaligned(fromByteOffset: y * row + x * 4, as: UInt32.self) != pb.loadUnaligned(fromByteOffset: y * row + x * 4, as: UInt32.self) {
                                if whole || !page.x.contains(x) || !page.y.contains(y) {
                                    outside += 1
                                    if first == nil { first = (x, y) }
                                }
                            }
                        }
                    }
                }
                if let first {
                    failures.append("frame \(f) (\(String(format: "%.3f", t)) s): \(outside) pixel(s) differ \(whole ? "where none may" : "outside the page"), the first at (\(first.x), \(first.y))")
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) frame(s):\n" + failures.prefix(12).joined(separator: "\n"))
        XCTAssertGreaterThan(differing, 0, "typing and blinking changed no frame, so they did nothing")
    }
}
