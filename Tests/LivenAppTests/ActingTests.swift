import LivenAppCore
import LivenKit
import XCTest

/// The acts the inspector shows and what adding, removing and changing one writes, against the text of the examples.
final class ActingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func example(_ name: String) throws -> String {
        try String(contentsOf: package.appendingPathComponent("Examples/\(name).toml"), encoding: .utf8)
    }

    func testTheActThatMakesAStillMoveWritesEndWhereTheFileHasNone() throws {
        let url = package.appendingPathComponent("Examples/still.toml")
        let still = "size = [1080, 1080]\nfps = 30\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [540, 540]\nsize = [400, 240]\n"
        let drawing = try loadDrawing(text: still, at: url)
        XCTAssertTrue(drawing.isStill)
        let end = try XCTUnwrap(Acting.end(for: drawing))
        XCTAssertEqual(end as? Int, 4)
        // Without it the scene would not read: a shape that arrives and never leaves, and no `end`.
        XCTAssertThrowsError(try loadDrawing(text: try made(Acting.add("fly", to: "shape[0]", at: 0, cells: []), on: still), at: url))
        let moving = try made(Acting.add("fly", to: "shape[0]", at: 0, cells: [], end: end), on: still)
        XCTAssertEqual(moving, "size = [1080, 1080]\nfps = 30\nend = 4\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [540, 540]\nsize = [400, 240]\nfly = { land = 0, from = [-400, 0] }\n")
        let after = try loadDrawing(text: moving, at: url)
        XCTAssertFalse(after.isStill)
        XCTAssertEqual(after.until, 4)
        // A scene that moves already is given nothing, and a still that says `end` keeps what it says.
        XCTAssertNil(Acting.end(for: after))
        XCTAssertNil(Acting.end(for: nil))
        let held = "end = 2.5\n" + still
        let heldDrawing = try loadDrawing(text: held, at: url)
        XCTAssertEqual(Acting.end(for: heldDrawing) as? Double, 2.5)
        let heldMoving = try made(Acting.add("exit", to: "shape[0]", at: 1, cells: [], end: Acting.end(for: heldDrawing)), on: held)
        XCTAssertEqual(heldMoving, held + "exit = { at = 1 }\n")
        // An act that cannot be added writes no `end` either.
        XCTAssertThrowsError(try made(Acting.add("tuck", to: "shape[0]", at: 1, cells: [], end: end), on: still))
    }

    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    /// `text` with its one occurrence of `old` written as `new`.
    private func written(_ text: String, _ old: String, _ new: String, line: UInt = #line) -> String {
        XCTAssertEqual(text.components(separatedBy: old).count, 2, "`\(old)` is not in the file exactly once", line: line)
        return text.replacingOccurrences(of: old, with: new)
    }

    func testEveryActsKeysAreTheOnesTheEngineReads() throws {
        // `Scene.init`'s `only` lists, act by act.
        let engine: [String: [String]] = [
            "fly": ["land", "from", "from_at", "flight", "spin", "scale", "fade", "ease"],
            "appear": ["at", "dur", "scale", "spin", "ease"],
            "move": ["at", "stagger", "dur", "to", "size", "scale", "tilt", "skew", "opacity", "color", "stroke", "stroke_width", "morph", "fade", "gone", "arc", "ease", "d", "along", "orient"],
            "accent": ["at", "stagger", "dur", "scale", "by", "tilt", "fade", "color", "wave", "count", "decay"],
            "draw": ["at", "stagger", "dur", "from", "to", "ease"],
            "tuck": ["cell", "at", "stagger", "dur", "fit", "light", "ease"],
            "exit": ["at", "dur", "by", "fade", "ease", "scale", "spin"],
            "blink": ["at", "on", "off", "count", "stay"],
            "type": ["at", "cps", "dur"],
        ]
        XCTAssertEqual(Set(Acting.names), Set(engine.keys))
        for act in Acting.names {
            XCTAssertEqual(Acting.keys(of: act).map(\.name).sorted(), engine[act]!.sorted(), act)
            XCTAssertEqual(Acting.keys(of: act).first?.required, true, act)
        }
        XCTAssertEqual(Acting.keys(of: "move", group: true).map(\.name), ["at", "dur", "to", "scale", "tilt", "skew", "opacity", "fade", "gone", "arc", "ease", "along", "orient"])
        // A skew is two numbers; a scale one or two, every act's alike.
        XCTAssertEqual(Acting.keys(of: "move").first { $0.name == "skew" }?.holds, .pair)
        for act in ["fly", "appear", "move", "accent", "exit"] { XCTAssertEqual(Acting.keys(of: act).first { $0.name == "scale" }?.holds, .size, act) }
        XCTAssertEqual(try Acting.value("-1, 1", for: try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "scale" })) as? [Int], [-1, 1])
        XCTAssertEqual(try Acting.value("0.5", for: try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "scale" })) as? Double, 0.5)
        // A move's and an accent's color are chosen from the palette, and a group, which draws nothing, has none.
        XCTAssertEqual(Acting.keys(of: "move").first { $0.name == "stroke" }?.holds, .color)
        XCTAssertEqual(Acting.keys(of: "accent").first { $0.name == "color" }?.holds, .color)
        XCTAssertEqual(try Acting.value("teal", for: try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "color" })) as? String, "teal")
        XCTAssertEqual(Acting.keys(of: "accent", group: true).map(\.name), ["at", "dur", "scale", "by", "tilt", "fade", "wave", "count", "decay"])
        // A duration the file leaves out is the style's.
        var style = Style()
        style.motion.move = 0.25
        let dur = try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "dur" })
        XCTAssertEqual(Acting.placeholder(dur, style: style), "0.25")
        XCTAssertEqual(Acting.placeholder(dur, style: nil), "0.3")
        XCTAssertEqual(Acting.placeholder(try XCTUnwrap(Acting.keys(of: "blink").first { $0.name == "count" }), style: style), "3")
    }

    func testAnEaseFieldReadsACurveInEachForm() throws {
        let exit = try XCTUnwrap(Acting.keys(of: "exit").first { $0.name == "ease" })
        XCTAssertEqual(exit.fallback, "in-cubic")
        XCTAssertEqual(Acting.keys(of: "fly").first { $0.name == "ease" }?.fallback, "out-cubic")
        XCTAssertEqual(Acting.keys(of: "move").first { $0.name == "ease" }?.fallback, "in-out-cubic")
        XCTAssertEqual(try Acting.value("spring", for: exit) as? String, "spring")
        let bezier = try XCTUnwrap(try Acting.value("0.3, 0, 0.2, 1", for: exit) as? [Any])
        XCTAssertEqual(bezier.compactMap { ($0 as? NSNumber)?.doubleValue }, [0.3, 0, 0.2, 1])
        let spring = try XCTUnwrap(try Acting.value("spring 0.3", for: exit) as? [String: [String: Any]])
        XCTAssertEqual((spring["spring"]?["bounce"] as? NSNumber)?.doubleValue, 0.3)
        XCTAssertThrowsError(try Acting.value("wobble", for: exit)) { XCTAssertTrue($0 is Placing.Refusal) }
        XCTAssertThrowsError(try Acting.value("spring 2", for: exit)) { XCTAssertTrue($0 is Placing.Refusal) }
        // What the field shows for each, as the file writes it.
        let file = try SceneFile(text: "[[shape]]\nkind = \"rect\"\nexit = { at = 1, ease = { spring = { bounce = 0.3 } } }\n")
        let row = try XCTUnwrap(Acting.rows(of: "shape[0]", in: file).first)
        XCTAssertEqual(Acting.text(exit, of: row, in: file), "spring 0.3")
    }

    func testAThingsActsAreRowsInTheEnginesOrder() throws {
        let hello = try SceneFile(text: try example("hello"))
        let numeral = Acting.rows(of: "shape[3]", in: hello)
        XCTAssertEqual(numeral.map { Acting.head($0, in: hello) }, ["appear · count", "move · answer"])
        XCTAssertEqual(numeral.map(\.template), [nil, nil])
        // A block's exit is its template's.
        let block = Acting.rows(of: "shape[0]", in: hello)
        XCTAssertEqual(block.map { Acting.head($0, in: hello) }, ["fly · 0.3", "exit · out"])
        XCTAssertEqual(block.map(\.template), [nil, "block"])
        XCTAssertEqual(block[1].address, "template.block.exit")

        let chirp = try SceneFile(text: try example("chirp"))
        XCTAssertEqual(Acting.rows(of: "group.cable", in: chirp).map { Acting.head($0, in: chirp) }, ["fly · plug"])
        XCTAssertEqual(Acting.rows(of: "group.terminal", in: chirp).count, 0)

        // Several moves are several rows, numbered in file order.
        let two = try SceneFile(text: "end = 4\n[[shape]]\nkind = \"rect\"\nmove = [{ at = 1 }, { at = \"hit+0.2\", to = [1, 2] }]\n")
        let moves = Acting.rows(of: "shape[0]", in: two)
        XCTAssertEqual(moves.map { Acting.head($0, in: two) }, ["move 1 · 1", "move 2 · hit+0.2"])
        XCTAssertEqual(moves.map(\.id), ["move#0", "move#1"])
        XCTAssertEqual(Acting.text(Acting.keys(of: "move")[3], of: moves[1], in: two), "1, 2")
    }

    func testWhatAThingMayStillTake() throws {
        let hello = try SceneFile(text: try example("hello"))
        // A text with an appear and a move: no fly beside the appear, a tuck only where there are cells, and a
        // draw, which writes its letters on.
        XCTAssertEqual(Acting.addable(to: "shape[3]", in: hello, cells: []), ["move", "travel", "accent", "draw", "exit", "leave", "blink", "type"])
        XCTAssertEqual(Acting.addable(to: "shape[3]", in: hello, cells: ["a"]), ["move", "travel", "accent", "draw", "tuck", "exit", "leave", "blink", "type"])
        // A rect whose template gives the exit: nothing types but a text.
        XCTAssertEqual(Acting.addable(to: "shape[0]", in: hello, cells: ["a"]), ["move", "travel", "accent", "draw", "tuck", "blink"])
        let chirp = try SceneFile(text: try example("chirp"))
        XCTAssertEqual(Acting.addable(to: "group.cable", in: chirp, cells: ["a"]), ["move", "travel", "accent", "exit", "leave", "blink"])
        XCTAssertEqual(Acting.addable(to: "group.terminal", in: chirp, cells: ["a"]), ["fly", "appear", "enter", "move", "travel", "accent", "exit", "leave", "blink"])
        // A shape in a group does not tuck; `shape[7]` is the window in the terminal.
        XCTAssertEqual(FieldValue.written("in", of: "shape[7]", in: chirp) as? String, "terminal")
        XCTAssertFalse(Acting.addable(to: "shape[7]", in: chirp, cells: ["a"]).contains("tuck"))
        // A move its template gives is the template's: a second is not added on the shape, which would be read into
        // the template's move and not after it.
        let given = "end = 4\n\n[template.card]\nkind = \"rect\"\nsize = [10, 10]\nmove = { at = 1, to = [5, 5] }\n\n[[shape]]\nlike = \"card\"\nat = [0, 0]\n"
        XCTAssertFalse(Acting.addable(to: "shape[0]", in: try SceneFile(text: given), cells: []).contains("move"))
        XCTAssertThrowsError(try made(Acting.add("move", to: "shape[0]", at: 2, cells: []), on: given))
    }

    func testEachActStartsWithWhatItNeedsAtThePlayhead() throws {
        let scene = "size = [1080, 1080]\nend = 4\n\n[[shape]]\nkind = \"text\"\ntext = \"Hi\"\nat = [540, 540]\nsize = [400, 120]\n"
        let expected: [String: String] = [
            "fly": "fly = { land = 1.23, from = [-400, 0] }",
            "appear": "appear = { at = 1.23 }",
            "move": "move = { at = 1.23 }",
            "accent": "accent = { at = 1.23, scale = 1.1 }",
            "tuck": "tuck = { cell = \"bar\", at = 1.23 }",
            "exit": "exit = { at = 1.23 }",
            "blink": "blink = { at = 1.23 }",
            "type": "type = { at = 1.23 }",
        ]
        // A text has no outline to draw; `draw` has its own test.
        for act in Acting.names where act != "draw" {
            let edit = Acting.add(act, to: "shape[0]", at: 1.2345, cells: ["popup", "bar"])
            XCTAssertEqual(edit.name, "Add " + Acting.title(act))
            let text = try made(edit, on: scene)
            XCTAssertEqual(text, scene + expected[act]! + "\n", act)
            // The scene reads with the act, against bindings that have the cell.
            var bindings = Bindings()
            bindings.cells = ["bar": [0, 0, 400, 40], "popup": [0, 0, 100, 80]]
            XCTAssertNoThrow(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/new.toml"), bindings: bindings), act)
            // And taken away again, the file is as it was.
            let file = try SceneFile(text: text)
            let row = try XCTUnwrap(Acting.rows(of: "shape[0]", in: file).first)
            XCTAssertEqual(Acting.remove(row, of: "shape[0]").name, "Remove " + Acting.title(act))
            XCTAssertEqual(try made(Acting.remove(row, of: "shape[0]"), on: text), scene, act)
        }
        // A whole second is written whole, and a group takes its acts the same way.
        let chirp = try example("chirp")
        let grouped = try made(Acting.add("exit", to: "group.terminal", at: 3, cells: []), on: chirp)
        XCTAssertEqual(Acting.rows(of: "group.terminal", in: try SceneFile(text: grouped)).map(\.act), ["exit"])
        XCTAssertEqual(try SceneFile(text: grouped).value(at: "group.terminal.exit.at") as? Int, 3)
        XCTAssertEqual(grouped.count, chirp.count + "exit = { at = 3 }\n".count)
        let moved = try made(Acting.add("move", to: "group.cable", at: 2.5, cells: []), on: chirp)
        XCTAssertEqual(moved, written(chirp, "fly = { land = \"plug\", from = [0, 420], flight = 0.5 }\n",
                                      "fly = { land = \"plug\", from = [0, 420], flight = 0.5 }\nmove = { at = 2.5 }\n"))
        // What a thing may not take is refused.
        XCTAssertThrowsError(try made(Acting.add("tuck", to: "shape[0]", at: 1, cells: []), on: scene))
        XCTAssertThrowsError(try made(Acting.add("tuck", to: "group.cable", at: 1, cells: ["a"]), on: chirp))
        XCTAssertThrowsError(try made(Acting.add("appear", to: "group.cable", at: 1, cells: []), on: chirp))
    }

    func testADrawIsAddedToAnOutlineWithAStrokeToTrim() throws {
        let url = package.appendingPathComponent("Examples/new.toml")
        let head = "size = [1080, 1080]\nend = 4\n\n[[shape]]\n"
        // A path with no color is stroked in `ink` already: the draw alone is written.
        let line = head + "kind = \"path\"\nd = \"M 0 0 L 10 10\"\nat = [540, 540]\nsize = [100, 100]\n"
        let drawn = try made(Acting.add("draw", to: "shape[0]", at: 0.5, cells: []), on: line)
        XCTAssertEqual(drawn, line + "draw = { at = 0.5 }\n")
        XCTAssertNoThrow(try loadDrawing(text: drawn, at: url))
        let row = try XCTUnwrap(Acting.rows(of: "shape[0]", in: try SceneFile(text: drawn)).first)
        XCTAssertEqual(row.act, "draw")
        XCTAssertEqual(try made(Acting.set(Acting.keys(of: "draw")[4], to: "0.5", in: row, of: "shape[0]"), on: drawn), line + "draw = { at = 0.5, to = 0.5 }\n")
        // A filled rect has no stroke: the draw brings one in `ink`, so the scene reads.
        let filled = head + "kind = \"rect\"\ncolor = \"blue\"\nat = [540, 540]\nsize = [100, 100]\n"
        let outlined = try made(Acting.add("draw", to: "shape[0]", at: 1, cells: []), on: filled)
        XCTAssertEqual(outlined, filled + "stroke = \"ink\"\ndraw = { at = 1 }\n")
        XCTAssertNoThrow(try loadDrawing(text: outlined, at: url))
        // One with `fill = false` is stroked in `ink`, and one with a stroke keeps it.
        for given in ["fill = false\n", "stroke = \"teal\"\n"] {
            XCTAssertEqual(try made(Acting.add("draw", to: "shape[0]", at: 1, cells: []), on: filled + given), filled + given + "draw = { at = 1 }\n")
        }
        // A second draw goes after the first, as a move does. A text takes one and needs no stroke for it; a
        // symbol and a group take none.
        let twice = try made(Acting.add("draw", to: "shape[0]", at: 2, cells: []), on: drawn)
        XCTAssertEqual(twice, line + "draw = [{ at = 0.5 }, { at = 2 }]\n")
        let word = head + "kind = \"text\"\ntext = \"hi\"\nat = [540, 540]\nsize = 100\n"
        let written = try made(Acting.add("draw", to: "shape[0]", at: 1, cells: []), on: word)
        XCTAssertEqual(written, word + "draw = { at = 1 }\n")
        XCTAssertNoThrow(try loadDrawing(text: written, at: url))
        XCTAssertFalse(Acting.addable(to: "shape[4]", in: try SceneFile(text: try example("hello")), cells: []).contains("draw"))
        XCTAssertFalse(Acting.addable(to: "group.cable", in: try SceneFile(text: try example("chirp")), cells: []).contains("draw"))
    }

    func testAMoveTravelsAlongAPathAndTurnsWithIt() throws {
        let url = package.appendingPathComponent("Examples/new.toml")
        let text = "size = [1080, 1080]\nend = 4\n\n[[shape]]\nkind = \"path\"\nid = \"road\"\nd = \"M 0 0 L 100 0\"\nat = [540, 540]\nsize = [400, 100]\n\n[[shape]]\nkind = \"disc\"\nat = [340, 540]\nsize = [20, 20]\nmove = { at = 1 }\n"
        let row = try XCTUnwrap(Acting.rows(of: "shape[1]", in: try SceneFile(text: text)).first)
        let keys = Acting.keys(of: "move")
        let along = try XCTUnwrap(keys.first { $0.name == "along" })
        XCTAssertEqual(along.holds, .track)
        let traveling = try made(Acting.set(along, to: "road", in: row, of: "shape[1]"), on: text)
        let orient = try XCTUnwrap(keys.first { $0.name == "orient" })
        let turning = try made(Acting.set(orient, on: true, in: row, of: "shape[1]"), on: traveling)
        XCTAssertTrue(turning.hasSuffix("move = { at = 1, along = \"road\", orient = true }\n"), turning)
        XCTAssertNoThrow(try loadDrawing(text: turning, at: url))
        XCTAssertEqual(Acting.text(along, of: row, in: try SceneFile(text: turning)), "road")
        // Path data is written as typed, and the move's `d` morphs a path's outline.
        let data = try made(Acting.set(along, to: "M 0 0 L 50 50", in: row, of: "shape[1]"), on: text)
        XCTAssertTrue(data.hasSuffix("move = { at = 1, along = \"M 0 0 L 50 50\" }\n"), data)
        let morph = try XCTUnwrap(keys.first { $0.name == "d" })
        let bending = text.replacingOccurrences(of: "size = [400, 100]\n", with: "size = [400, 100]\nmove = { at = 1 }\n")
        let bend = try XCTUnwrap(Acting.rows(of: "shape[0]", in: try SceneFile(text: bending)).first)
        let bent = try made(Acting.set(morph, to: "M 0 0 L 100 100", in: bend, of: "shape[0]"), on: bending)
        XCTAssertTrue(bent.contains("move = { at = 1, d = \"M 0 0 L 100 100\" }\n"), bent)
        XCTAssertNoThrow(try loadDrawing(text: bent, at: url))
    }

    func testASecondMoveWrapsTheFirstAndGoesAfterIt() throws {
        let hello = try example("hello")
        let lone = "move = { at = \"answer\", fade = 0, gone = true }"
        let two = try made(Acting.add("move", to: "shape[3]", at: 3, cells: []), on: hello)
        XCTAssertEqual(two, written(hello, lone, "move = [{ at = \"answer\", fade = 0, gone = true }, { at = 3 }]"))
        let three = try made(Acting.add("move", to: "shape[3]", at: 3.456, cells: []), on: two)
        XCTAssertEqual(three, written(hello, lone, "move = [{ at = \"answer\", fade = 0, gone = true }, { at = 3 }, { at = 3.46 }]"))
        XCTAssertNoThrow(try loadDrawing(text: three, at: package.appendingPathComponent("Examples/hello.toml")))

        // A move of several is taken from the list; the last one left takes the key with it.
        let file = try SceneFile(text: three)
        let rows = Acting.rows(of: "shape[3]", in: file)
        XCTAssertEqual(rows.map { Acting.head($0, in: file) }, ["appear · count", "move 1 · answer", "move 2 · 3", "move 3 · 3.46"])
        XCTAssertEqual(try made(Acting.remove(rows[3], of: "shape[3]"), on: three), two)
        let one = try made(Acting.remove(rows[2], of: "shape[3]"), on: two)
        XCTAssertEqual(one, written(hello, lone, "move = [{ at = \"answer\", fade = 0, gone = true }]"))
        let last = try XCTUnwrap(Acting.rows(of: "shape[3]", in: try SceneFile(text: one)).last)
        XCTAssertEqual(last.name, "move")
        XCTAssertEqual(try made(Acting.remove(last, of: "shape[3]"), on: one), written(hello, lone + "\n", ""))

        // A move under a header of its own is left to the text.
        let headed = "end = 4\n[[shape]]\nkind = \"rect\"\n\n[shape.move]\nat = 1\n"
        XCTAssertThrowsError(try made(Acting.add("move", to: "shape[0]", at: 2, cells: []), on: headed)) {
            XCTAssertTrue("\($0)".contains("in the text"), "\($0)")
        }
    }

    func testANamedMovesUseIsARowAmongTheActsItBecomes() throws {
        let file = try SceneFile(text: "size = [400, 400]\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\naccent = [\"pulse\", { at = 2, tilt = 5 }]\n")
        let rows = Acting.rows(of: "shape[0]", in: file)
        XCTAssertEqual(rows.map(\.act), ["accent", "accent"])
        XCTAssertEqual(rows.map(\.move), ["pulse", nil])
        XCTAssertEqual(rows.map(\.name), ["pulse", "accent 2"])
        XCTAssertEqual(rows[1].index, 1)
        XCTAssertEqual(rows[1].address.description, "shape[0].accent[1]")
        // `enter` with the arrivals, the accent among the accents, `leave` with the exits.
        let uses = try SceneFile(text: "[[shape]]\nkind = \"rect\"\nleave = \"fade-out\"\naccent = \"pulse\"\nmove = { at = 1 }\nenter = { move = \"pop\", at = 0.5 }\n")
        let named = Acting.rows(of: "shape[0]", in: uses)
        XCTAssertEqual(named.map(\.act), ["enter", "move", "accent", "leave"])
        XCTAssertEqual(named.map { Acting.head($0, in: uses) }, ["pop · 0.5", "move · 1", "pulse", "fade-out"])
        XCTAssertEqual(named.map(\.address.description), ["shape[0].enter", "shape[0].move", "shape[0].accent", "shape[0].leave"])
    }

    func testAMoveIsAddedAsAUseAtThePlayhead() throws {
        let scene = "size = [400, 400]\nend = 4\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\n"
        XCTAssertEqual(try made(Acting.addMove("pop", role: .enter, to: "shape[0]", at: 1.234), on: scene), scene + "enter = { move = \"pop\", at = 1.23 }\n")
        let edit = Acting.addMove("pop", role: .enter, to: "shape[0]", at: 0)
        XCTAssertEqual(edit.name, "Add Pop")
        // A thing that flies already arrives one way.
        let flying = scene + "fly = { land = 1, from = [-400, 0] }\n"
        XCTAssertFalse(Acting.addable(to: "shape[0]", in: try SceneFile(text: flying), cells: []).contains("enter"))
        XCTAssertThrowsError(try made(Acting.addMove("pop", role: .enter, to: "shape[0]", at: 0), on: flying))
        // Accents go after the thing's others; a leave beside no exit.
        let pulsed = try made(Acting.addMove("pulse", role: .accent, to: "shape[0]", at: 1), on: flying)
        let shaken = try made(Acting.addMove("shake", role: .accent, to: "shape[0]", at: 2), on: pulsed)
        XCTAssertTrue(shaken.contains("accent = [{ move = \"pulse\", at = 1 }, { move = \"shake\", at = 2 }]"), shaken)
        XCTAssertTrue(try made(Acting.addMove("fade-out", role: .leave, to: "shape[0]", at: 3), on: shaken).hasSuffix("leave = { move = \"fade-out\", at = 3 }\n"))
        let url = package.appendingPathComponent("Examples/moves-test.toml")
        XCTAssertNoThrow(try loadDrawing(text: shaken, at: url))
    }

    func testATripIsAddedWithWhereItEndsAndIsARowAmongTheMoves() throws {
        let catalog = MotionCatalog(folders: [])
        let scene = "size = [800, 400]\nend = 4\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\n"
        // A trip ends somewhere: to the right of where the thing is written, for the To field to set.
        let hopped = try made(Acting.addMove("hop", role: .travel, to: "shape[0]", at: 1.234), on: scene)
        XCTAssertEqual(hopped, scene + "travel = { move = \"hop\", at = 1.23, to = [500, 200] }\n")
        XCTAssertNoThrow(try loadDrawing(text: hopped, at: package.appendingPathComponent("Examples/moves-test.toml")))
        // A second goes after the first, as a second move does.
        let twice = try made(Acting.addMove("glide", role: .travel, to: "shape[0]", at: 2), on: hopped)
        XCTAssertTrue(twice.contains("travel = [{ move = \"hop\", at = 1.23, to = [500, 200] }, { move = \"glide\", at = 2, to = [500, 200] }]"), twice)
        let file = try SceneFile(text: twice + "move = { at = 3 }\n")
        let rows = Acting.rows(of: "shape[0]", in: file)
        XCTAssertEqual(rows.map { Acting.head($0, in: file) }, ["move · 3", "hop · 1.23", "glide · 2"])
        XCTAssertEqual(rows.map(\.act), ["move", "travel", "travel"])
        XCTAssertEqual(rows[2].address.description, "shape[0].travel[1]")

        // Its fields: the move among the trips, its time, where it ends, its length and curve, then its params.
        let toss = try XCTUnwrap(try catalog.move(named: "toss"))
        let keys = Acting.keys(forMove: toss, catalog: catalog)
        XCTAssertEqual(keys.map(\.name), ["move", "at", "to", "dur", "ease", "turns"])
        XCTAssertEqual(keys[0].holds, .choice(["glide", "hop", "dart", "step-aside", "toss", "roll"]))
        XCTAssertEqual(keys[2].holds, .pair)
        XCTAssertTrue(keys[2].required)
        let moved = try made(Acting.set(keys[2], to: "640, 120", in: rows[1], of: "shape[0]"), on: twice)
        XCTAssertTrue(moved.contains("{ move = \"hop\", at = 1.23, to = [640, 120] }"), moved)
        // Another trip keeps where it ends.
        let darted = try made(Acting.setMove(to: "dart", in: rows[1], of: "shape[0]", catalog: catalog), on: twice)
        XCTAssertTrue(darted.contains("{ move = \"dart\", at = 1.23, to = [500, 200] }"), darted)
        XCTAssertThrowsError(try made(Acting.setMove(to: "pop", in: rows[1], of: "shape[0]", catalog: catalog), on: twice))

        // A use that rides a route has a `travel` of its own, how far along it stands: no trip is offered it, and
        // its number is no act.
        let riding = "size = [800, 400]\nend = 4\n\n[[shape]]\ncast-member = \"figure\"\nat = [200, 200]\nroute = \"way\"\ntravel = 120\n"
        let rider = try SceneFile(text: riding)
        XCTAssertFalse(Acting.addable(to: "shape[0]", in: rider, cells: []).contains("travel"))
        XCTAssertEqual(Acting.rows(of: "shape[0]", in: rider).count, 0)
        XCTAssertThrowsError(try made(Acting.addMove("hop", role: .travel, to: "shape[0]", at: 1), on: riding))
    }

    func testAddActListsItsMovesARoleAtATimeAndAWayWithinIt() throws {
        let moves = MotionCatalog(folders: []).moves.compactMap(\.move)
        let all = Acting.moveMenus(moves, addable: ["move", "travel", "accent", "enter", "leave"])
        XCTAssertEqual(all.map(\.key), ["enter", "leave", "travel", "accent"])
        XCTAssertEqual(all.map(\.title), ["Enter", "Leave", "Travel", "Emphasis"])
        XCTAssertEqual(all[2].ways, [
            Acting.MoveMenu.Way(heading: "On a track", moves: ["glide"]),
            Acting.MoveMenu.Way(heading: "Own power", moves: ["hop", "dart", "step-aside"]),
            Acting.MoveMenu.Way(heading: "Thrown or dropped", moves: ["toss", "roll"]),
        ])
        XCTAssertEqual(all[0].ways.map(\.heading), ["In place", "On a track", "Own power", "Thrown or dropped", "Built or drawn"])
        XCTAssertEqual(all[0].ways[0].moves, ["fade-in", "pop", "grow"])
        XCTAssertEqual(all.flatMap { $0.ways.flatMap(\.moves) }.count, 45)
        // Only the roles the thing may take, and a move whose file says no way under Other.
        XCTAssertEqual(Acting.moveMenus(moves, addable: ["move", "accent"]).map(\.key), ["accent"])
        let plain = try Move(name: "plain", text: "role = \"travel\"\nsummary = \"x\"\ndur = 0.5\n[acts]\nmove = { at = \"$at\", dur = \"$dur\", to = \"$to\" }\n", at: nil)
        XCTAssertEqual(Acting.moveMenus(moves + [plain], addable: ["travel"])[0].ways.last, Acting.MoveMenu.Way(heading: "Other", moves: ["plain"]))
    }

    func testAMovesFieldsAreItsTimesItsCurveAndItsParams() throws {
        let catalog = MotionCatalog(folders: [])
        let moveIn = try XCTUnwrap(try catalog.move(named: "slide-in"))
        let keys = Acting.keys(forMove: moveIn, catalog: catalog)
        XCTAssertEqual(keys.map(\.name), ["move", "at", "dur", "ease", "side"])
        XCTAssertEqual(keys[0].holds, .choice(["fade-in", "slide-in", "swing-in", "pop", "grow", "hop-in", "dart-in", "drop", "toss-in", "roll-in", "rise", "build", "draw-on", "write-on", "handwrite"]))
        XCTAssertEqual(keys.map(\.fallback), [nil, "0", "0.6", "out-cubic", "left"])
        XCTAssertEqual(keys[4].holds, .choice(["bottom", "left", "right", "top"]))
        let fade = try XCTUnwrap(try catalog.move(named: "fade-out"))
        XCTAssertEqual(Acting.keys(forMove: fade, catalog: catalog)[1].fallback, "snap")
        let pop = try XCTUnwrap(try catalog.move(named: "pop"))
        XCTAssertEqual(Acting.keys(forMove: pop, catalog: catalog).last?.holds, .number)

        // A use written as a name becomes a table when a key is set.
        let scene = "size = [400, 400]\nend = 4\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"slide-in\"\n"
        let file = try SceneFile(text: scene)
        let row = try XCTUnwrap(Acting.rows(of: "shape[0]", in: file).first)
        XCTAssertEqual(row.move, "slide-in")
        XCTAssertEqual(Acting.text(keys[0], of: row, in: file), "slide-in")
        let side = try made(Acting.set(keys[4], to: "top", in: row, of: "shape[0]"), on: scene)
        XCTAssertEqual(side, written(scene, "enter = \"slide-in\"", "enter = { move = \"slide-in\", side = \"top\" }"))
        XCTAssertThrowsError(try made(Acting.set(keys[4], to: "middle", in: row, of: "shape[0]"), on: scene))
        let edit = Acting.set(keys[4], to: "top", in: row, of: "shape[0]")
        XCTAssertEqual(edit.name, "Enter Side")

        // Another move keeps the time and the length and drops the params it does not take.
        let timed = written(side, "side = \"top\"", "at = 1, dur = 0.8, side = \"top\"")
        let tabled = try XCTUnwrap(Acting.rows(of: "shape[0]", in: try SceneFile(text: timed)).first)
        let popped = try made(Acting.setMove(to: "pop", in: tabled, of: "shape[0]", catalog: catalog), on: timed)
        XCTAssertEqual(popped, written(scene, "enter = \"slide-in\"", "enter = { move = \"pop\", at = 1, dur = 0.8 }"))
        XCTAssertEqual(try made(Acting.setMove(to: "pop", in: row, of: "shape[0]", catalog: catalog), on: scene), written(scene, "\"slide-in\"", "\"pop\""))
        // A move of another role is refused.
        XCTAssertThrowsError(try made(Acting.setMove(to: "fade-out", in: row, of: "shape[0]", catalog: catalog), on: scene))
        // Taking the use away takes the key.
        XCTAssertEqual(try made(Acting.remove(row, of: "shape[0]"), on: scene), written(scene, "enter = \"slide-in\"\n", ""))
    }

    func testAccentsAreAddedAnyNumberOfTimesAndListedInTheEnginesOrder() throws {
        let hello = try example("hello")
        let url = package.appendingPathComponent("Examples/hello.toml")
        XCTAssertTrue(Acting.addable(to: "shape[3]", in: try SceneFile(text: hello), cells: []).contains("accent"))
        let one = try made(Acting.add("accent", to: "shape[3]", at: 1.5, cells: []), on: hello)
        let two = try made(Acting.add("accent", to: "shape[3]", at: 2.5, cells: []), on: one)
        XCTAssertTrue(two.contains("accent = [{ at = 1.5, scale = 1.1 }, { at = 2.5, scale = 1.1 }]"), two)
        XCTAssertNoThrow(try loadDrawing(text: two, at: url))
        let file = try SceneFile(text: two)
        XCTAssertTrue(Acting.addable(to: "shape[3]", in: file, cells: []).contains("accent"))
        // After the moves and before the exit, as the engine plays them.
        XCTAssertEqual(Acting.rows(of: "shape[3]", in: file).map(\.name), ["appear", "move", "accent 1", "accent 2"])
    }

    func testAKeyIsWrittenAsItsFieldReadsIt() throws {
        let hello = try example("hello")
        let file = try SceneFile(text: hello)
        let move = try XCTUnwrap(Acting.rows(of: "shape[3]", in: file).last)
        func key(_ name: String, of act: String = "move") throws -> Acting.Key { try XCTUnwrap(Acting.keys(of: act).first { $0.name == name }) }
        func set(_ name: String, _ typed: String) throws -> String {
            let edit = Acting.set(try key(name), to: typed, in: move, of: "shape[3]")
            return try made(edit, on: hello)
        }
        let lone = "move = { at = \"answer\", fade = 0, gone = true }"
        XCTAssertEqual(Acting.set(try key("to"), to: "", in: move, of: "shape[3]").name, "Move To")
        // A time is a number when the text is one, and otherwise the beat as typed.
        XCTAssertEqual(try set("at", "2.5"), written(hello, lone, "move = { at = 2.5, fade = 0, gone = true }"))
        XCTAssertEqual(try set("at", " answer+0.3 "), written(hello, lone, "move = { at = \"answer+0.3\", fade = 0, gone = true }"))
        // A required key emptied stays; an optional one goes, and one added goes last.
        XCTAssertEqual(try set("at", ""), hello)
        XCTAssertEqual(try set("fade", ""), written(hello, lone, "move = { at = \"answer\", gone = true }"))
        XCTAssertEqual(try set("to", "540 900"), written(hello, lone, "move = { at = \"answer\", fade = 0, gone = true, to = [540, 900] }"))
        XCTAssertEqual(try set("size", "300"), written(hello, lone, "move = { at = \"answer\", fade = 0, gone = true, size = 300 }"))
        XCTAssertEqual(try set("size", "300, 200.5"), written(hello, lone, "move = { at = \"answer\", fade = 0, gone = true, size = [300, 200.5] }"))
        XCTAssertEqual(try set("dur", "0.45"), written(hello, lone, "move = { at = \"answer\", fade = 0, gone = true, dur = 0.45 }"))
        XCTAssertThrowsError(try set("dur", "soon"))
        XCTAssertThrowsError(try set("to", "540"))
        // A flag is written where it is not the engine's own word, and taken away where it is.
        XCTAssertTrue(Acting.flag(try key("gone"), of: move, in: file))
        XCTAssertFalse(Acting.flag(try key("morph"), of: move, in: file))
        XCTAssertEqual(try made(Acting.set(try key("gone"), on: false, in: move, of: "shape[3]"), on: hello), written(hello, lone, "move = { at = \"answer\", fade = 0 }"))
        XCTAssertEqual(try made(Acting.set(try key("morph"), on: true, in: move, of: "shape[3]"), on: hello),
                       written(hello, lone, "move = { at = \"answer\", fade = 0, gone = true, morph = true }"))
        let exit = try XCTUnwrap(Acting.rows(of: "shape[4]", in: file).last)
        XCTAssertTrue(Acting.flag(try key("fade", of: "exit"), of: exit, in: file))
        XCTAssertEqual(try made(Acting.set(try key("fade", of: "exit"), on: false, in: exit, of: "shape[4]"), on: hello),
                       written(hello, "name = \"checkmark.circle.fill\"\ncolor = \"white\"\nat = [540, 820]\nsize = [210, 210]\nappear = { at = \"answer\" }\nexit = { at = \"out\", by = [0, -1600], dur = 0.5 }",
                               "name = \"checkmark.circle.fill\"\ncolor = \"white\"\nat = [540, 820]\nsize = [210, 210]\nappear = { at = \"answer\" }\nexit = { at = \"out\", by = [0, -1600], dur = 0.5, fade = false }"))
        // A cell is a name or four numbers.
        XCTAssertEqual(try Acting.value("bar", for: try key("cell", of: "tuck")) as? String, "bar")
        XCTAssertEqual(try Acting.value("0, 0, 40, 20", for: try key("cell", of: "tuck")) as? [Double], [0, 0, 40, 20])

        // A template's act is not changed or removed here.
        let given = try XCTUnwrap(Acting.rows(of: "shape[0]", in: file).last)
        XCTAssertThrowsError(try made(Acting.set(try key("dur", of: "exit"), to: "1", in: given, of: "shape[0]"), on: hello)) {
            XCTAssertTrue("\($0)".contains("template `block`"), "\($0)")
        }
        XCTAssertThrowsError(try made(Acting.remove(given, of: "shape[0]"), on: hello))
    }
}
