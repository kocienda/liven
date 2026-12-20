import XCTest
@testable import LivenKit

/// The `frame` keys beyond place, size, tilt and opacity: which things take each, what a key a thing does not take
/// and a value of the wrong kind are refused with, and that each formula's value is kept beside the pose.
final class FrameKeysTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/frame-keys-scene.toml")
    let head = "size = [1000, 1000]\nfps = 30\nend = 2\n"

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: text, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func shape(_ kind: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\nid = \"it\"\nat = [100, 200]\nsize = 40\n\(keys)\n"
    }

    /// Each slot a pose's values are written and read by is its key's place in the table, and every place fits the
    /// mask that says which are set.
    func testEachSlotIsItsKeysPlace() {
        let slots: [(String, Int)] = [
            ("at", FrameSlot.at), ("size", FrameSlot.size), ("tilt", FrameSlot.tilt), ("opacity", FrameSlot.opacity),
            ("scale", FrameSlot.scale), ("skew", FrameSlot.skew), ("color", FrameSlot.color), ("stroke", FrameSlot.stroke),
            ("stroke_width", FrameSlot.strokeWidth), ("radius", FrameSlot.radius), ("draw", FrameSlot.draw),
            ("text", FrameSlot.text), ("z", FrameSlot.z), ("from", FrameSlot.from), ("to", FrameSlot.to),
            ("width", FrameSlot.width), ("swell", FrameSlot.swell), ("through", FrameSlot.through),
            ("depth", FrameSlot.depth), ("turn", FrameSlot.turn), ("travel", FrameSlot.travel), ("glow", FrameSlot.glow),
            ("press", FrameSlot.press), ("rise", FrameSlot.rise), ("points", FrameSlot.points),
        ]
        XCTAssertEqual(slots.map(\.0), Scene.frameKeys, "a slot for every key, in the table's order")
        for (name, slot) in slots { XCTAssertEqual(Scene.frameKeys[slot], name) }
        XCTAssertLessThanOrEqual(Scene.frameKeys.count, 64, "a key past 64 needs a wider mask")
    }

    /// A pose's values answer as a table by name did: set, set again, taken out, and listed in the order first set.
    func testFrameValuesAnswerByPlaceAndByName() {
        var v = FrameValues()
        XCTAssertTrue(v.isEmpty)
        v[slot: FrameSlot.z] = .number(1)
        v[slot: FrameSlot.color] = .word("red")
        v[slot: FrameSlot.z] = .number(2)
        XCTAssertEqual(v["z"], .number(2))
        XCTAssertEqual(v[slot: FrameSlot.color], .word("red"))
        XCTAssertNil(v["glow"])
        XCTAssertEqual(v.keys, ["z", "color"])
        v[slot: FrameSlot.z] = nil
        XCTAssertEqual(v.keys, ["color"])
        XCTAssertNil(v[slot: FrameSlot.z])
    }

    func testTheOldKeysKeepTheirPlaceInTheOrder() {
        XCTAssertEqual(Array(Scene.frameKeys.prefix(4)), ["at", "size", "tilt", "opacity"])
        XCTAssertEqual(Array(Scene.frameKeys.prefix(13)), ["at", "size", "tilt", "opacity", "scale", "skew", "color", "stroke", "stroke_width", "radius", "draw", "text", "z"])
        XCTAssertEqual(Scene.frameKeys, ["at", "size", "tilt", "opacity", "scale", "skew", "color", "stroke", "stroke_width", "radius", "draw", "text", "z", "from", "to", "width", "swell", "through", "depth", "turn", "travel", "glow", "press", "rise", "points"])
    }

    func testEachKindTakesTheKeysItHas() {
        XCTAssertEqual(Scene.frameKeys(group: true, kind: nil), ["at", "tilt", "opacity", "scale", "skew", "z", "depth"])
        // A part or a use of a member in depth turns in depth as well, and a use travels along a route; no shape does.
        XCTAssertEqual(Scene.frameKeys(group: true, kind: nil, depth: true), ["at", "tilt", "opacity", "scale", "skew", "z", "depth", "turn", "travel"])
        XCTAssertFalse(Scene.frameKeys(group: false, kind: "rect", depth: true).contains("turn"))
        XCTAssertFalse(Scene.frameKeys(group: false, kind: "rect", depth: true).contains("travel"))
        XCTAssertEqual(Scene.frameKeys(group: false, kind: "rect"), ["at", "size", "tilt", "opacity", "scale", "skew", "color", "stroke", "stroke_width", "radius", "draw", "z", "depth", "glow"])
        XCTAssertEqual(Scene.frameKeys(group: false, kind: "disc"), ["at", "size", "tilt", "opacity", "scale", "skew", "color", "stroke", "stroke_width", "draw", "z", "depth", "glow"])
        XCTAssertEqual(Scene.frameKeys(group: false, kind: "line"), ["at", "size", "tilt", "opacity", "scale", "skew", "stroke", "stroke_width", "draw", "z", "from", "to", "depth", "glow"])
        XCTAssertEqual(Array(Scene.frameKeys(group: false, kind: "limb").suffix(6)), ["from", "to", "width", "swell", "depth", "glow"])
        XCTAssertEqual(Scene.frameKeys(group: false, kind: "text"), ["at", "size", "tilt", "opacity", "scale", "skew", "color", "stroke", "stroke_width", "draw", "text", "z", "depth", "glow"])
        XCTAssertEqual(Scene.frameKeys(group: false, kind: "symbol"), ["at", "size", "tilt", "opacity", "scale", "skew", "color", "z", "depth", "glow"])
        for kind in ["polygon", "star", "path"] {
            XCTAssertTrue(Scene.frameKeys(group: false, kind: kind).contains("radius"), kind)
        }
    }

    func testEachNewKeyIsReadWhereItsKindHasIt() throws {
        let rect = try scene(head + shape("rect", """
        color = "blue"
        stroke = "red"
        stroke_width = 2
        radius = 6
        frame = { scale = "= pose * 2", skew = "= [t * 10, 0]", color = '= mix("blue", "red", 0.5)', stroke = '= "#00ff00"', stroke_width = "= pose + 1", radius = "= pose * 2", draw = "= t / 2" }
        """))
        XCTAssertEqual(Set(rect.actors[0].frame.keys), ["scale", "skew", "color", "stroke", "stroke_width", "radius", "draw"])
        let text = try scene(head + shape("text", "text = \"0\"\nframe = { text = \"= round(t * 10)\" }"))
        XCTAssertEqual(Array(text.actors[0].frame.keys), ["text"])
        let group = try scene(head + "\n[group.box]\nat = [500, 500]\nframe = { scale = \"= 1 + t\", skew = \"= [0, t]\" }\n" + shape("disc", "in = \"box\"\ncolor = \"blue\""))
        XCTAssertEqual(Set(group.groups[0].frame.keys), ["scale", "skew"])
    }

    func testAKeyTheKindDoesNotHaveIsRefused() {
        let text = refusal(head + shape("rect", "color = \"blue\"\nframe = { text = \"= 1\" }"))
        XCTAssertTrue(text.contains("`shape[0].frame.text`: a `rect` has no `text` a formula sets, so its `frame` takes at, size, tilt, opacity, scale, skew, color, stroke, stroke_width, radius, draw"), text)
        let radius = refusal(head + shape("disc", "color = \"blue\"\nframe = { radius = \"= 4\" }"))
        XCTAssertTrue(radius.contains("`shape[0].frame.radius`: a `disc` has no `radius` a formula sets"), radius)
        let color = refusal(head + "\n[group.box]\nat = [500, 500]\nframe = { color = '= \"red\"' }\n" + shape("disc", "in = \"box\"\ncolor = \"blue\""))
        XCTAssertTrue(color.contains("`group.box.frame.color`: a group has no `color` a formula sets, so its `frame` takes at, tilt, opacity, scale, skew"), color)
        let draw = refusal(head + shape("symbol", "name = \"star\"\nframe = { draw = \"= t\" }"))
        XCTAssertTrue(draw.contains("`shape[0].frame.draw`: a `symbol` has no `draw` a formula sets"), draw)
    }

    func testAValueOfTheWrongKindIsRefused() {
        let color = refusal(head + shape("disc", "color = \"blue\"\nframe = { color = \"= 3\" }"))
        XCTAssertTrue(color.contains("a color word for `frame.color`, not a number (3)"), color)
        let text = refusal(head + shape("text", "text = \"0\"\nframe = { text = \"= [1, 2]\" }"))
        XCTAssertTrue(text.contains("a word or a number for `frame.text`, not a point"), text)
        let scale = refusal(head + shape("disc", "color = \"blue\"\nframe = { scale = '= \"big\"' }"))
        XCTAssertTrue(scale.contains("a number or a point for `frame.scale`, not a word"), scale)
        let draw = refusal(head + shape("disc", "color = \"blue\"\nframe = { draw = \"= [t, t]\" }"))
        XCTAssertTrue(draw.contains("a number for `frame.draw`, not a point"), draw)
    }

    func testAFormulasValueIsKeptFromWhatTheActsGive() throws {
        let s = try scene(head + shape("rect", """
        color = "#0000ff"
        stroke_width = 3
        radius = 5
        frame = { scale = "= pose * 2", color = "= pose", stroke_width = "= pose + t", radius = "= pose", draw = "= pose * t" }
        """))
        let at1 = try XCTUnwrap(try s.posed(s.actors[0], 1, strict: true, frames: true)).0
        XCTAssertEqual(at1.framed["scale"], .point(2, 2))
        XCTAssertEqual(at1.framed["color"], .word("#0000ff"))
        XCTAssertEqual(at1.framed["stroke_width"], .number(4))
        XCTAssertEqual(at1.framed["radius"], .number(5))
        XCTAssertEqual(at1.framed["draw"], .number(1))
        let run = try XCTUnwrap(s.run(of: .named("it"), key: "stroke_width"))
        XCTAssertEqual(run.value(at: 0.5), .number(3.5))
        XCTAssertNil(s.run(of: .named("it"), key: "text"), "a rect has no text")
        XCTAssertEqual(try ValueText.eval("pose", scene: s, at: 0, thing: "it", key: "color"), "'#0000ff'")
        XCTAssertThrowsError(try ValueText.eval("pose", scene: s, thing: "it", key: "text")) { error in
            XCTAssertTrue("\(error)".contains("`it` is a `rect`, which has no `text` a formula sets"), "\(error)")
        }
    }

    func testAPlainSceneKeepsNothingBeside() throws {
        let s = try scene(head + shape("disc", "color = \"blue\"\nframe = { at = \"= pose + [t, 0]\" }"))
        XCTAssertTrue(try XCTUnwrap(try s.posed(s.actors[0], 1, strict: true, frames: true)).0.framed.isEmpty)
    }

    // MARK: - The keys the pose already holds

    /// The frame at `t` of a scene of `body`, as bytes.
    func bytes(_ body: String, at t: Double = 1, line: UInt = #line) throws -> Data {
        let d = try loadDrawing(text: "size = [400, 300]\nfps = 30\nend = 2\n" + body, at: url)
        return try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?, line: line)
    }

    func rect(_ keys: String, at: String = "[200, 150]") -> String {
        "\n[[shape]]\nkind = \"rect\"\nshadow = false\nat = \(at)\nsize = [120, 60]\nradius = 0\ncolor = \"blue\"\nstroke = \"green\"\nstroke_width = 4\n\(keys)\n"
    }

    /// A frame drawn by a formula is the frame a move that reached the same value draws.
    func assertSame(_ formula: String, _ move: String, at t: Double = 1, line: UInt = #line) throws {
        let byFormula = try bytes(formula, at: t, line: line)
        XCTAssertEqual(byFormula, try bytes(move, at: t, line: line), line: line)
        XCTAssertNotEqual(byFormula, try bytes(rect(""), at: t, line: line), "the formula changes the frame", line: line)
    }

    func testScaleAndSkewDrawAsAMovesDo() throws {
        try assertSame(rect("frame = { scale = \"= [2, 1]\" }"), rect("move = { at = 0, dur = 0.5, scale = [2, 1] }"))
        try assertSame(rect("frame = { scale = \"= 1.5\" }"), rect("move = { at = 0, dur = 0.5, scale = [1.5, 1.5] }"))
        try assertSame(rect("frame = { skew = \"= [20, 0]\" }"), rect("move = { at = 0, dur = 0.5, skew = [20, 0] }"))
        let group = "\n[group.box]\nat = [200, 150]\n"
        let member = rect("in = \"box\"", at: "[0, 0]")
        try assertSame(group + "frame = { scale = \"= 1.5\" }\n" + member, group + "move = { at = 0, dur = 0.5, scale = 1.5 }\n" + member)
    }

    func testPaintDrawsAsAMovesDoes() throws {
        try assertSame(rect("frame = { color = '= \"red\"' }"), rect("move = { at = 0, dur = 0.5, color = \"red\" }"))
        try assertSame(rect("frame = { color = '= \"#ff8800\"' }"), rect("move = { at = 0, dur = 0.5, color = \"#ff8800\" }"))
        try assertSame(rect("frame = { stroke = '= \"red\"' }"), rect("move = { at = 0, dur = 0.5, stroke = \"red\" }"))
        try assertSame(rect("frame = { stroke_width = \"= 9\" }"), rect("move = { at = 0, dur = 0.5, stroke_width = 9 }"))
        let none = "\n[[shape]]\nkind = \"rect\"\nshadow = false\nat = [200, 150]\nsize = [120, 60]\nradius = 0\ncolor = \"blue\"\n"
        XCTAssertEqual(try bytes(rect("frame = { stroke_width = \"= -3\" }")), try bytes(none), "a negative width is held to 0, which draws no stroke")
    }

    func testPoseIsWhatTheActsGaveAndAChainLinksThroughIt() throws {
        // A behavior's link comes first in the chain, and the thing's own reads what it gave as `pose`.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-frame-keys-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("behaviors"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("summary = \"Doubles a thing's scale.\"\n\n[frame]\nscale = \"= pose * 2\"\n".utf8).write(to: folder.appendingPathComponent("behaviors/double.toml"))
        let text = head + shape("rect", """
        color = "blue"
        move = { at = 0, dur = 0.5, color = "#ff0000", scale = [2, 3] }
        behave = "double"
        frame = { scale = "= pose + [1, 0]", color = "= pose" }
        """)
        guard let s = try loadDrawing(text: text, at: folder.appendingPathComponent("scene.liven")) as? Scene else { return XCTFail("not a scene") }
        let p = try XCTUnwrap(try s.posed(s.actors[0], 1, strict: true, frames: true)).0
        XCTAssertEqual([p.sx, p.sy], [5, 6], "the move's [2, 3], doubled, then one more across")
        XCTAssertEqual(p.framed["color"], .word("#ff0000"), "the color the move reached")
        let g = try scene(head + "\n[group.box]\nat = [500, 500]\nscale = 2\nframe = { scale = \"= pose + [1, 0]\" }\n" + shape("disc", "in = \"box\"\ncolor = \"blue\""))
        let q = try XCTUnwrap(try g.posed(g.groups[0], 1, strict: true, frames: true)).0
        XCTAssertEqual([q.w, q.h], [3, 2], "a group's scale is its box")
    }

    func testAColorWordThatNamesNoColorIsRefused() {
        let role = refusal(head + shape("disc", "color = \"blue\"\nframe = { color = '= \"nope\"' }"))
        XCTAssertTrue(role.contains("a color for `frame.color` is a role of the palette, `#rrggbb` or `#rrggbbaa`, or a `mix` of two, not 'nope'"), role)
        let hex = refusal(head + shape("rect", "color = \"blue\"\nframe = { stroke = '= \"#12\"' }"))
        XCTAssertTrue(hex.contains("a color for `frame.stroke`"), hex)
    }

    // MARK: - Radius and draw

    func figure(_ kind: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\nshadow = false\nat = [200, 150]\nsize = [120, 80]\ncolor = \"blue\"\nstroke = \"green\"\nstroke_width = 4\n\(keys)\n"
    }

    func testRadiusDrawsAsTheSameRadiusWritten() throws {
        XCTAssertEqual(try bytes(figure("rect", "radius = 0\nframe = { radius = \"= 20\" }")), try bytes(figure("rect", "radius = 20")))
        XCTAssertEqual(try bytes(figure("polygon", "sides = 5\nframe = { radius = \"= 12\" }")), try bytes(figure("polygon", "sides = 5\nradius = 12")))
        XCTAssertEqual(try bytes(figure("star", "points = 5\nframe = { radius = \"= 6\" }")), try bytes(figure("star", "points = 5\nradius = 6")))
        XCTAssertEqual(try bytes(figure("path", "d = \"M 0 0 L 100 0 L 100 100 Z\"\nframe = { radius = \"= 10\" }")), try bytes(figure("path", "d = \"M 0 0 L 100 0 L 100 100 Z\"\nradius = 10")))
        XCTAssertEqual(try bytes(figure("rect", "radius = 10\nframe = { radius = \"= -5\" }")), try bytes(figure("rect", "radius = 0")), "held to 0 from below")
        let s = try scene(head + shape("rect", "radius = 7\nframe = { radius = \"= pose * 2\" }"))
        XCTAssertEqual(try XCTUnwrap(try s.posed(s.actors[0], 1, strict: true, frames: true)).0.radius, 14, "`pose` is the written radius")
    }

    func testDrawDrawsAsADrawActAtTheSameShare() throws {
        XCTAssertEqual(try bytes(figure("rect", "radius = 0\nframe = { draw = \"= 0.4\" }")), try bytes(figure("rect", "radius = 0\ndraw = { at = 0, dur = 0.5, from = 0, to = 0.4 }")))
        let line = "\n[[shape]]\nkind = \"line\"\nshadow = false\nfrom = [50, 50]\nto = [350, 250]\nstroke = \"green\"\nstroke_width = 6\n"
        XCTAssertEqual(try bytes(line + "frame = { draw = \"= t / 2\" }\n"), try bytes(line + "draw = { at = 0, dur = 0.5, from = 0, to = 0.5 }\n"), "a line grows by formula")
        let word = "\n[[shape]]\nkind = \"text\"\nshadow = false\ntext = \"Grow\"\nat = [200, 150]\nsize = 80\ncolor = \"blue\"\n"
        XCTAssertEqual(try bytes(word + "frame = { draw = \"= 0.6\" }\n"), try bytes(word + "draw = { at = 0, dur = 0.5, from = 0, to = 0.6 }\n"), "a text fills its letters as the share passes them")
        XCTAssertEqual(try bytes(figure("rect", "radius = 0\nframe = { draw = \"= 2\" }")), try bytes(figure("rect", "radius = 0")), "held to 1 from above")
        let bare = "\n[[shape]]\nkind = \"rect\"\nshadow = false\nat = [200, 150]\nsize = [120, 80]\ncolor = \"blue\"\nradius = 0\n"
        XCTAssertEqual(try bytes(figure("rect", "radius = 0\nframe = { draw = \"= -1\" }")), try bytes(bare), "held to 0 from below: no stroke")
    }

    func testDrawsPoseIsTheActsShareOrTheWhole() throws {
        let acted = try scene(head + shape("rect", "color = \"blue\"\nstroke = \"red\"\ndraw = { at = 0, dur = 1, from = 0, to = 0.8, ease = \"linear\" }\nframe = { draw = \"= pose / 2\" }"))
        XCTAssertEqual(try XCTUnwrap(try XCTUnwrap(try acted.posed(acted.actors[0], 0.5, strict: true, frames: true)).0.draw), 0.2, accuracy: 1e-9)
        let whole = try scene(head + shape("rect", "color = \"blue\"\nstroke = \"red\"\nframe = { draw = \"= pose\" }"))
        XCTAssertEqual(try XCTUnwrap(try whole.posed(whole.actors[0], 0.5, strict: true, frames: true)).0.draw, 1)
    }

    // MARK: - Text

    func word(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"text\"\nid = \"count\"\nshadow = false\nat = [200, 150]\nsize = 60\ncolor = \"blue\"\n\(keys)\n"
    }

    /// What a `frame.text` formula sets the line to at `t`, and the line drawn.
    func line(_ s: Scene, at t: Double, line: UInt = #line) throws -> String {
        let p = try XCTUnwrap(try s.posed(s.actors[0], t, strict: true, frames: true), line: line).0
        let drawn = try XCTUnwrap(s.framedShape(s.actors[0], p) as? Word, line: line).text
        XCTAssertEqual(p.framed["text"], .word(p.text ?? ""), line: line)
        return drawn
    }

    func testACounterSetsItsLineInEachFrame() throws {
        let counter = try scene(head + word("text = \"0\"\nframe = { text = \"= floor(t * 10)\" }"))
        XCTAssertEqual(try line(counter, at: 0), "0")
        XCTAssertEqual(try line(counter, at: 0.25), "2")
        XCTAssertEqual(try line(counter, at: 1.5), "15", "a number as Bingo writes it, a whole one with no `.0`")
        let formatted = try scene(head + word("text = \"0\"\nframe = { text = \"= format(t * 1000, 'count')\" }"))
        XCTAssertEqual(try line(formatted, at: 1.5), "1,500")
        let worded = try scene(head + word("text = \"0\"\ncase = \"upper\"\nframe = { text = '= join(\"score \", floor(t))' }"))
        XCTAssertEqual(try line(worded, at: 1.5), "SCORE 1", "set in the text's `case`")
        let posed = try scene(head + word("text = \"Hi\"\nframe = { text = '= join(pose, \"!\")' }"))
        XCTAssertEqual(try line(posed, at: 1), "Hi!", "`pose` is the text as written")
        // The frame is the frame the same line written draws.
        XCTAssertEqual(try bytes(word("text = \"0\"\nframe = { text = \"= floor(t * 10)\" }"), at: 1.5), try bytes(word("text = \"15\"")))
    }

    func testALineLongerThanTheWrittenOneIsDrawnWhole() throws {
        // A line far longer than the written one is drawn whole, not cut to the written line's box.
        XCTAssertEqual(try bytes(word("text = \"1\"\nframe = { text = \"= '1,000,000'\" }")), try bytes(word("text = \"1,000,000\"")))
    }

    func testAFramedTextRefusesWhatRevealsOneFixedLine() {
        let formula = "frame = { text = \"= floor(t)\" }"
        XCTAssertTrue(refusal(head + word("text = \"0\"\ntype = { at = 0 }\n" + formula)).contains("a text with a `frame.text` takes no `type`, which reveals the letters of one fixed line"))
        XCTAssertTrue(refusal(head + word("text = \"0\"\ndraw = { at = 0, dur = 1 }\n" + formula)).contains("a text with a `frame.text` takes no `draw`, its own or a move's"))
        XCTAssertTrue(refusal(head + word("text = \"0\"\nenter = \"handwrite\"\n" + formula)).contains("takes no `draw`, its own or a move's"))
        XCTAssertTrue(refusal(head + word("text = \"0\"\nframe = { text = \"= floor(t)\", draw = \"= t\" }")).contains("a text with a `frame.text` takes no `frame.draw`"))
    }

    func testConvertingAFramedTextIsRefused() throws {
        let text = head + word("text = \"0\"\nframe = { text = \"= floor(t)\" }")
        let file = try SceneFile(text: text)
        let s = try scene(text)
        let why = "`shape[0]` sets its line again in each frame by its `frame.text`"
        XCTAssertThrowsError(try TextPaths("shape[0]", in: file, drawing: s, embedding: { _ in .installable })) { error in
            XCTAssertTrue("\(error)".hasPrefix(why + ": Convert to Paths writes the letters of one fixed line, and this text has none"), "\(error)")
        }
        XCTAssertThrowsError(try PenPaths("shape[0]", in: file, drawing: s, embedding: { _ in .installable })) { error in
            XCTAssertTrue("\(error)".hasPrefix(why + ": \(PenPaths.name) writes the letters"), "\(error)")
        }
    }

    // MARK: - Seeing them

    var seen: String {
        head + shape("rect", "color = \"blue\"\nframe = { scale = \"= 1 + t\", color = '= if t < 1 then \"red\" else \"blue\"', radius = \"= t * 4\", draw = \"= t / 2\" }")
            + "\n[[shape]]\nkind = \"text\"\nid = \"count\"\ntext = \"0\"\nat = [500, 500]\nsize = 60\nframe = { text = \"= floor(t * 10)\" }\n"
    }

    func testARunAnswersForEachNewKey() throws {
        let s = try scene(seen)
        XCTAssertEqual(s.runKeys(of: .named("it"))?.formulas, ["scale", "color", "radius", "draw"])
        XCTAssertEqual(s.run(of: .named("it"), key: "scale")?.value(at: 1), .number(2))
        XCTAssertEqual(s.run(of: .named("it"), key: "color")?.value(at: 0.5), .word("red"))
        XCTAssertEqual(s.run(of: .named("it"), key: "radius")?.value(at: 1), .number(4))
        XCTAssertEqual(s.run(of: .named("it"), key: "draw")?.value(at: 1), .number(0.5))
        XCTAssertEqual(s.run(of: .named("count"), key: "text")?.value(at: 1.5), .word("15"))
        // A key the thing takes and no formula sets is its acts': a rect's `draw` with no act is the whole.
        XCTAssertEqual(s.run(of: .named("count"), key: "draw")?.value(at: 1), .number(1))
        XCTAssertNil(s.run(of: .named("it"), key: "text"), "a rect has no text")
    }

    func testTraceAndEvalPrintTheNewKeys() throws {
        let s = try scene(seen)
        XCTAssertEqual(try ValueText.trace(s, thing: "it", every: 1), [
            "it: scale, color, radius, draw every 1 s to 2 s",
            "0.00  scale 1  color 'red'  radius 0  draw 0",
            "1.00  scale 2  color 'blue'  radius 4  draw 0.5",
            "2.00  scale 3  color 'blue'  radius 8  draw 1",
        ])
        XCTAssertEqual(try ValueText.trace(s, thing: "count", every: 1), ["count: text every 1 s to 2 s", "0.00  text '0'", "1.00  text '10'", "2.00  text '20'"])
        XCTAssertEqual(try ValueText.eval("= join(pose, '!')", scene: s, at: 1, thing: "count", key: "text"), "'0!'", "`pose` is the text as written")
        XCTAssertEqual(try ValueText.eval("= pose", scene: s, at: 1, thing: "it", key: "draw"), "1")
        XCTAssertEqual(try ValueText.eval("= pose", scene: s, at: 1, thing: "it", key: "scale"), "[1, 1]")
    }

    // MARK: - Behaviors and echo

    /// A scene of `text` read beside a `behaviors/` folder holding `files`, by name.
    func behaved(_ text: String, _ files: [String: String]) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-frame-keys-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("behaviors"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for (name, body) in files { try Data(body.utf8).write(to: folder.appendingPathComponent("behaviors/\(name).toml")) }
        guard let s = try loadDrawing(text: text, at: folder.appendingPathComponent("scene.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func testABehaviorSetsTheNewKeysUnderTheThingsOwnFormula() throws {
        let tint = "summary = \"Paints a thing red and doubles its scale.\"\n\n[frame]\ncolor = '= \"red\"'\nscale = \"= pose * 2\"\n"
        let s = try behaved(head + shape("rect", """
        color = "blue"
        behave = "tint"
        frame = { color = '= if pose == "red" then "green" else "blue"', scale = "= pose + [1, 0]" }
        """), ["tint": tint])
        let p = try XCTUnwrap(try s.posed(s.actors[0], 1, strict: true, frames: true)).0
        XCTAssertEqual(p.framed["color"], .word("green"), "the thing's own formula read the behavior's red as `pose`")
        XCTAssertEqual([p.sx, p.sy], [3, 2], "[1, 1] doubled by the behavior, then one more across")
        // A key the kind lacks is refused as a formula written on the thing is.
        let words = "summary = \"Writes a line.\"\n\n[frame]\ntext = '= \"hi\"'\n"
        var byBehavior = ""
        do { _ = try behaved(head + shape("rect", "color = \"blue\"\nbehave = \"words\""), ["words": words]) } catch { byBehavior = "\(error)" }
        XCTAssertEqual(byBehavior, refusal(head + shape("rect", "color = \"blue\"\nframe = { text = '= \"hi\"' }")))
        XCTAssertTrue(byBehavior.contains("a `rect` has no `text` a formula sets"), byBehavior)
    }

    func testAnEchoDrawsEachEarlierSelfWithItsValuesThen() throws {
        let formulas = "frame = { draw = \"= t / 2\", color = '= if t < 1 then \"red\" else \"blue\"', at = \"= [100 + t * 100, 150]\" }"
        let echoed = try bytes(rect(formulas + "\necho = { count = 1, gap = 0.5, fade = false }"), at: 1.2)
        // The copy is the thing as it stood half a second before: drawn to 0.35, red and 50 px back, behind it
        // drawn to 0.6 and blue. It stands apart, so the thing does not cover it.
        let written = rect("frame = { draw = \"= 0.35\", color = '= \"red\"' }", at: "[170, 150]") + rect("frame = { draw = \"= 0.6\", color = '= \"blue\"' }", at: "[220, 150]")
        XCTAssertEqual(echoed, try bytes(written, at: 1.2))
        XCTAssertNotEqual(echoed, try bytes(rect(formulas), at: 1.2), "the echo draws something")
    }

    // MARK: - The example

    /// `Examples/frame-keys.liven`: a counter that ticks up to 1,000, a line that grows and a disc whose color and
    /// scale follow the same value.
    func testTheExample() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
        let s = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent("frame-keys.liven")) as? Scene)
        XCTAssertEqual(try ValueText.trace(s, thing: "counter", every: 1), ["counter: text every 1 s to 4 s", "0.00  text '0'", "1.00  text '167'", "2.00  text '500'", "3.00  text '833'", "4.00  text '1,000'"])
        XCTAssertEqual(s.run(of: .named("bar"), key: "draw")?.value(at: 0), .number(0))
        XCTAssertEqual(s.run(of: .named("bar"), key: "draw")?.value(at: 2), .number(0.5))
        XCTAssertEqual(s.run(of: .named("dot"), key: "scale")?.value(at: 4), .number(1))
        let teal = try s.env.style.hex("teal"), violet = try s.env.style.hex("violet")
        XCTAssertEqual(s.run(of: .named("dot"), key: "color")?.value(at: 0).map(ValueText.short), "'\(teal)'")
        XCTAssertEqual(s.run(of: .named("dot"), key: "color")?.value(at: 4).map(ValueText.short), "'\(violet)'")
    }

    func testAGradientShapeTakesAFormulasColorAsAMovesEnd() throws {
        let gradient = "color = { stops = [[0, \"red\"], [1, \"blue\"]] }"
        let body = "\n[[shape]]\nkind = \"rect\"\nshadow = false\nat = [200, 150]\nsize = [120, 60]\nradius = 0\n\(gradient)\n"
        XCTAssertEqual(try bytes(body + "frame = { color = '= \"green\"' }\n"), try bytes(body + "move = { at = 0, dur = 0.5, color = \"green\" }\n"))
    }
}
