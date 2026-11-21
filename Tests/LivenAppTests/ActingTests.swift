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
            "fly": ["land", "from", "from_at", "flight", "spin", "scale", "fade"],
            "appear": ["at", "dur", "scale"],
            "move": ["at", "stagger", "dur", "to", "size", "scale", "tilt", "morph", "fade", "gone", "arc"],
            "tuck": ["cell", "at", "stagger", "dur", "fit", "light"],
            "exit": ["at", "dur", "by", "fade"],
            "blink": ["at", "on", "off", "count", "stay"],
            "type": ["at", "cps", "dur"],
        ]
        XCTAssertEqual(Set(Acting.names), Set(engine.keys))
        for act in Acting.names {
            XCTAssertEqual(Acting.keys(of: act).map(\.name).sorted(), engine[act]!.sorted(), act)
            XCTAssertEqual(Acting.keys(of: act).first?.required, true, act)
        }
        XCTAssertEqual(Acting.keys(of: "move", group: true).map(\.name), ["at", "dur", "to", "scale", "tilt", "fade", "gone", "arc"])
        // A duration the file leaves out is the style's.
        var style = Style()
        style.motion.move = 0.25
        let dur = try XCTUnwrap(Acting.keys(of: "move").first { $0.name == "dur" })
        XCTAssertEqual(Acting.placeholder(dur, style: style), "0.25")
        XCTAssertEqual(Acting.placeholder(dur, style: nil), "0.3")
        XCTAssertEqual(Acting.placeholder(try XCTUnwrap(Acting.keys(of: "blink").first { $0.name == "count" }), style: style), "3")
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
        // A text with an appear and a move: no fly beside the appear, and a tuck only where there are cells.
        XCTAssertEqual(Acting.addable(to: "shape[3]", in: hello, cells: []), ["move", "exit", "blink", "type"])
        XCTAssertEqual(Acting.addable(to: "shape[3]", in: hello, cells: ["a"]), ["move", "tuck", "exit", "blink", "type"])
        // A rect whose template gives the exit: nothing types but a text.
        XCTAssertEqual(Acting.addable(to: "shape[0]", in: hello, cells: ["a"]), ["move", "tuck", "blink"])
        let chirp = try SceneFile(text: try example("chirp"))
        XCTAssertEqual(Acting.addable(to: "group.cable", in: chirp, cells: ["a"]), ["move", "exit", "blink"])
        XCTAssertEqual(Acting.addable(to: "group.terminal", in: chirp, cells: ["a"]), ["fly", "appear", "move", "exit", "blink"])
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
            "tuck": "tuck = { cell = \"bar\", at = 1.23 }",
            "exit": "exit = { at = 1.23 }",
            "blink": "blink = { at = 1.23 }",
            "type": "type = { at = 1.23 }",
        ]
        for act in Acting.names {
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
