import XCTest
@testable import LivenKit

/// How the acts move: an act that names its own curve as `ease` draws what it draws with none, a different curve
/// moves it differently on the way and lands it in the same place at the same time, and a curve that is not one is
/// refused where it is written; a named move is the acts it writes, found beside the scene, in a library or built in.
final class MotionTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/motion.toml")

    /// A one-shape scene whose shape has `act`.
    func scene(_ act: String) -> String {
        "size = [400, 400]\nfps = 30\nend = 3\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\n\(act)\n"
    }

    /// The frame's bytes at `t`.
    func frame(_ text: String, _ t: Double) throws -> Data {
        let image = try loadDrawing(text: text, at: url).image(at: t, scale: 1, ground: true)
        return try XCTUnwrap(image.dataProvider?.data) as Data
    }

    func assertSameFrames(_ a: String, _ b: String, at times: [Double], line: UInt = #line) throws {
        for t in times { XCTAssertEqual(try frame(a, t), try frame(b, t), "t = \(t): \(b)", line: line) }
    }

    func testAnEaseThatNamesTheActsOwnCurveDrawsTheSameFrames() throws {
        try assertSameFrames(scene("fly = { land = 1, from = [-400, 0] }"),
                             scene("fly = { land = 1, from = [-400, 0], ease = \"out-cubic\" }"), at: [0.7, 0.8, 0.9, 1.0])
        try assertSameFrames(scene("appear = { at = 0.5 }"),
                             scene("appear = { at = 0.5, ease = \"out-cubic\" }"), at: [0.6, 0.7, 0.8, 0.9])
        try assertSameFrames(scene("move = { at = 0.5, to = [300, 250], scale = 1.4, tilt = 12 }"),
                             scene("move = { at = 0.5, to = [300, 250], scale = 1.4, tilt = 12, ease = \"in-out-cubic\" }"), at: [0.55, 0.6, 0.7, 0.8])
        try assertSameFrames(scene("exit = { at = 0.5, by = [0, 200] }"),
                             scene("exit = { at = 0.5, by = [0, 200], ease = \"in-cubic\" }"), at: [0.6, 0.7, 0.8, 0.9])
        // A throw travels steadily with no ease; with `linear` its one curve is that same steady travel.
        try assertSameFrames(scene("move = { at = 0.5, to = [300, 250], arc = 80 }"),
                             scene("move = { at = 0.5, to = [300, 250], arc = 80, ease = \"linear\" }"), at: [0.55, 0.6, 0.7, 0.8])
    }

    func testASpringMovesDifferentlyAndLandsTheSame() throws {
        let plain = scene("fly = { land = 1, from = [-400, 0] }")
        let spring = scene("fly = { land = 1, from = [-400, 0], ease = \"spring\" }")
        XCTAssertNotEqual(try frame(plain, 0.8), try frame(spring, 0.8))
        try assertSameFrames(plain, spring, at: [1.0, 1.2])
    }

    func testACurveThatIsNotOneIsRefusedWhereItIsWritten() {
        XCTAssertThrowsError(try loadDrawing(text: scene("fly = { land = 1, from = [-400, 0], ease = \"nope\" }"), at: url)) { error in
            XCTAssertTrue("\(error)".contains("shape[0].fly.ease"), "\(error)")
            XCTAssertTrue("\(error)".contains("out-cubic"), "\(error)")
        }
        XCTAssertThrowsError(try loadDrawing(text: scene("move = [{ at = 0.5, to = [300, 250] }, { at = 1, to = [100, 100], ease = [2, 0, 1, 1] }]"), at: url)) { error in
            XCTAssertTrue("\(error)".contains("shape[0].move[1].ease"), "\(error)")
        }
    }

    /// The bounds of what is drawn in a frame: its width in px, by the columns that hold any of the shape's blue.
    func inkWidth(_ text: String, _ t: Double) throws -> Int {
        let image = try loadDrawing(text: text, at: url).image(at: t, scale: 1, ground: false)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let bpr = image.bytesPerRow, bpp = image.bitsPerPixel / 8
        var cols = Set<Int>()
        for y in 0..<image.height { for x in 0..<image.width where data[y * bpr + x * bpp + 3] > 128 { cols.insert(x) } }
        return cols.count
    }

    func testAnExitCanShrinkAndWithoutScaleDrawsAsBefore() throws {
        let shrink = scene("exit = { at = 1, dur = 0.5, scale = 0.2, fade = false }")
        XCTAssertLessThan(try inkWidth(shrink, 1.4), try inkWidth(shrink, 1.1))
        try assertSameFrames(scene("exit = { at = 1, dur = 0.5 }"), scene("exit = { at = 1, dur = 0.5, scale = 1, spin = 0 }"), at: [1.1, 1.3, 1.45])
        // A spin turns it as it goes; an appear's spin turns it into its resting tilt.
        XCTAssertNotEqual(try frame(scene("exit = { at = 1, dur = 0.5, spin = 90 }"), 1.4), try frame(scene("exit = { at = 1, dur = 0.5 }"), 1.4))
        XCTAssertNotEqual(try frame(scene("appear = { at = 0.5, spin = -180 }"), 0.7), try frame(scene("appear = { at = 0.5 }"), 0.7))
        try assertSameFrames(scene("appear = { at = 0.5, spin = -180 }"), scene("appear = { at = 0.5 }"), at: [1.0])
    }

    func testAnAccentChangesNothingOutsideItsTime() throws {
        let plain = scene("")
        let accented = scene("accent = { at = 1, dur = 0.5, by = [40, 0] }")
        XCTAssertNotEqual(try frame(accented, 1.25), try frame(accented, 0.9))
        try assertSameFrames(plain, accented, at: [0.9, 1.0, 1.5, 1.6])
        for wave in ["accent = { at = 1, scale = 1.3, wave = \"swing\", count = 3, decay = true }", "accent = { at = 1, tilt = 10 }", "accent = { at = 1, fade = 1, count = 2 }"] {
            // Off every zero of the waves: with the style's move of 0.3 s, a three-swing passes rest at each sixth.
            XCTAssertNotEqual(try frame(scene(wave), 1.04), try frame(plain, 1.04), wave)
        }
    }

    func testAccentsAreScheduledWhereTheFileWritesThem() throws {
        let text = scene("accent = [{ at = 1, scale = 1.2 }, { at = 2, dur = 0.4, by = [0, -30], count = 2 }]")
        let drawing = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        let acts = try XCTUnwrap(drawing.schedule.items.first).acts
        XCTAssertEqual(acts.map(\.name), ["accent", "accent"])
        XCTAssertEqual(acts.map { $0.address?.description }, ["shape[0].accent[0]", "shape[0].accent[1]"])
        XCTAssertEqual(acts[1].start, 2)
        XCTAssertEqual(acts[1].end, 2.4, accuracy: 1e-12)
        XCTAssertFalse(drawing.isStill)
    }

    func testAnAccentThatChangesNothingOrIsMisspelledIsRefused() {
        let refusals = ["accent = { at = 1 }": "at least one of scale, by, tilt, fade",
                        "accent = { at = 1, scale = 1.2, wave = \"zig\" }": "bump or swing",
                        "accent = { at = 1, scale = 1.2, count = 1.5 }": "whole number",
                        "accent = { at = 1, scale = 1.2, easing = \"spring\" }": "easing",
                        "accent = { at = 1, scale = 1.2, ease = \"sprung\" }": "no curve `sprung`"]
        for (act, words) in refusals {
            XCTAssertThrowsError(try loadDrawing(text: scene(act), at: url), act) { error in
                XCTAssertTrue("\(error)".contains(words), "\(act): \(error)")
            }
        }
    }

    // MARK: named moves

    /// A one-shape scene the size of a Short whose shape, at the frame's center, has `act`.
    func tall(_ act: String, beats: String = "") -> String {
        "size = [1080, 1920]\nfps = 30\nend = 4\n\(beats)\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [540, 960]\nsize = [200, 120]\n\(act)\n"
    }

    func testEveryBuiltInMoveReadsAndBecomesItsActs() throws {
        XCTAssertEqual(MotionCatalog.builtIn.count, 46)
        for move in MotionCatalog.builtIn {
            XCTAssertFalse(move.summary.isEmpty, move.name)
            // A move that draws a stroke is used on a shape that has one.
            let stroke = move.act == "draw" ? "stroke = \"ink\"\n" : ""
            // A trip is sent somewhere.
            let to = move.role == .travel ? ", to = [300, 300]" : ""
            var text = tall(stroke + "\(move.role.rawValue) = { move = \"\(move.name)\", at = 1\(to) }")
            // `handwrite` writes letters, so it is used on a text.
            if move.name == "handwrite" { text = text.replacingOccurrences(of: "kind = \"rect\"", with: "kind = \"text\"\ntext = \"Hi\"") }
            let drawing = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene, move.name)
            let act = try XCTUnwrap(drawing.schedule.items.first?.acts.first, move.name)
            XCTAssertEqual(act.named?.move, move.name)
            XCTAssertEqual(act.named?.key, move.role.rawValue)
            _ = try drawing.image(at: 1.2, scale: 0.25, ground: true)
        }
    }

    func testPopIsTheAppearItWrites() throws {
        try assertSameFrames(scene("appear = { at = 0, dur = 0.45, scale = 0.5, ease = \"back\" }"), scene("enter = \"pop\""), at: [0.1, 0.2, 0.3, 0.45])
        let drawing = try XCTUnwrap(try loadDrawing(text: scene("enter = \"pop\""), at: url) as? Scene)
        let acts = try XCTUnwrap(drawing.schedule.items.first).acts
        XCTAssertEqual(acts.map(\.name), ["appear"])
        XCTAssertEqual(acts[0].named?.move, "pop")
        XCTAssertEqual(acts[0].named?.address?.description, "shape[0].enter")
    }

    func testAMovesChoiceAndArithmeticAreWorkedOut() throws {
        let drawing = try XCTUnwrap(try loadDrawing(text: tall("enter = { move = \"slide-in\", side = \"top\", at = 1 }"), at: url) as? Scene)
        guard case .fly(let f) = drawing.actors[0].enter else { return XCTFail("slide-in is a fly") }
        XCTAssertEqual([f.fromX, f.fromY], [540, 960 - 1920])
        XCTAssertEqual(f.land, 1.6, accuracy: 1e-12)
        XCTAssertEqual(f.flight, 0.6)
        let refusals = ["enter = { move = \"slide-in\", side = \"middle\" }": "bottom, left, right, top",
                        "leave = \"pop\"": "`pop` is a move to enter",
                        "enter = \"pop\"\nfly = { land = 1, from = [0, 100] }": "both here",
                        "enter = \"poop\"": "`shape[0].enter`: no move `poop`",
                        "enter = { move = \"pop\", size = 2 }": "known: at, dur, ease, from, move",
                        "enter = { move = \"pop\", ease = \"nope\" }": "shape[0].enter.ease"]
        for (act, words) in refusals {
            XCTAssertThrowsError(try loadDrawing(text: tall(act), at: url), act) { error in
                XCTAssertTrue("\(error)".contains(words), "\(act): \(error)")
            }
        }
    }

    func testAnAccentListMixesNamedMovesAndAccentsWrittenOut() throws {
        let drawing = try XCTUnwrap(try loadDrawing(text: scene("accent = [\"pulse\", { at = 2, dur = 0.3, tilt = 5 }]"), at: url) as? Scene)
        let acts = try XCTUnwrap(drawing.schedule.items.first).acts
        XCTAssertEqual(acts.map(\.name), ["accent", "accent"])
        XCTAssertEqual(acts[0].named, SceneSchedule.Named(key: "accent", index: 0, move: "pulse", address: "shape[0].accent[0]"))
        XCTAssertNil(acts[1].named)
        XCTAssertEqual(acts[1].address?.description, "shape[0].accent[1]")
        XCTAssertEqual(acts[0].end, 0.5)
    }

    func testALeaveWithNoAtLeavesAtSnap() throws {
        let drawing = try XCTUnwrap(try loadDrawing(text: tall("leave = \"fade-out\"", beats: "[beats]\nsnap = 2.5\n"), at: url) as? Scene)
        let act = try XCTUnwrap(drawing.schedule.items.first?.acts.first)
        XCTAssertEqual([act.start, act.end], [2.5, 2.9])
        XCTAssertThrowsError(try loadDrawing(text: tall("leave = \"fade-out\""), at: url)) { error in
            XCTAssertTrue("\(error)".contains("needs `at`, or a beat named `snap`"), "\(error)")
        }
    }

    /// A fresh folder for a scene and the moves beside it.
    func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("motion-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("moves"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    func testAMoveBesideTheSceneWinsOverTheBuiltIn() throws {
        let dir = try folder()
        let mine = dir.appendingPathComponent("moves/pop.toml")
        try BuiltInMoves.pop.replacingOccurrences(of: "dur = 0.45", with: "dur = 1").write(to: mine, atomically: true, encoding: .utf8)
        let sceneURL = dir.appendingPathComponent("s.liven")
        try scene("enter = \"pop\"").write(to: sceneURL, atomically: true, encoding: .utf8)
        let drawing = try XCTUnwrap(try loadDrawing(scene: sceneURL) as? Scene)
        XCTAssertEqual(try XCTUnwrap(drawing.schedule.items.first?.acts.first).end, 1.2, accuracy: 1e-12)
        XCTAssertTrue(drawing.env.sources.contains(mine))
        let pop = try XCTUnwrap(drawing.env.catalog.moves.first { $0.name == "pop" })
        XCTAssertEqual(pop.source, mine)
        XCTAssertEqual(pop.move?.dur, 1)
    }

    func testABrokenLibraryMoveFailsOnlyTheScenesThatUseIt() throws {
        let library = try folder().appendingPathComponent("moves")
        let broken = library.appendingPathComponent("broken.toml")
        try "role = \"enter\"\nsummary = \"x\"\n".write(to: broken, atomically: true, encoding: .utf8)
        XCTAssertNoThrow(try loadDrawing(text: scene("enter = \"pop\""), at: url, moves: library))
        XCTAssertThrowsError(try loadDrawing(text: scene("enter = \"broken\""), at: url, moves: library)) { error in
            XCTAssertTrue("\(error)".contains(broken.path), "\(error)")
        }
        let listed = MotionCatalog(folders: [library]).moves
        XCTAssertNotNil(listed.first { $0.name == "broken" }?.error)
    }

    // MARK: the strip and the listings

    func testAStripOfATallFrameIsSixColumnsOfLabeledCells() throws {
        let drawing = try loadDrawing(text: tall("enter = \"pop\""), at: url)
        let strip = try drawing.strip(from: 0, to: 1, count: 8)
        XCTAssertEqual([strip.width, strip.height], [6 * 203 + 7 * 8, 2 * (360 + 24) + 3 * 8])
        XCTAssertEqual([strip.width, strip.height], [1274, 792])
        XCTAssertThrowsError(try drawing.strip(from: 0, to: 1, count: 1))
        XCTAssertThrowsError(try drawing.strip(from: 0, to: 1, count: 25))
        XCTAssertThrowsError(try drawing.strip(from: 1, to: 1, count: 8))
        XCTAssertEqual(Strip.label(1.25), "1.25 s")
        XCTAssertEqual(Strip.label(2), "2 s")
    }

    func testTheListingsHoldEveryCurveAndEveryMoveUnderItsRole() throws {
        let curves = MotionCatalog.text()
        XCTAssertEqual(curves.count, Curve.names.count + 2)
        XCTAssertTrue(curves.contains("spring         Overshoots a little and settles, inside the act's time: lively, physical."))
        XCTAssertTrue(MotionCatalog.curves.allSatisfy { !$0.summary.isEmpty })
        let moves = MotionCatalog.text(moves: MotionCatalog(folders: []).moves)
        XCTAssertEqual(moves.filter { ["enter", "leave", "accent"].contains($0) }, ["enter", "leave", "accent"])
        // Every built-in but `spin-in`, which is offered nowhere.
        XCTAssertEqual(moves.filter { $0.hasPrefix("  ") && $0.contains(" s  ") }.count, 45)
        let enter = try XCTUnwrap(moves.firstIndex(of: "enter")), leave = try XCTUnwrap(moves.firstIndex(of: "leave"))
        let pop = try XCTUnwrap(moves.firstIndex { $0.hasPrefix("  pop ") })
        XCTAssertTrue(enter < pop && pop < leave)
        XCTAssertEqual(moves[pop], "  pop          0.45 s  Grows from half its size past full and settles: a cheerful arrival for something worth noticing, a badge, a number, an icon.")
        XCTAssertTrue(moves.contains("               params: side (left: bottom, left, right, top)"))
        XCTAssertTrue(moves.last!.hasPrefix("use: enter = \"pop\""))
    }

    /// The grid the catalog is listed by: each role's moves by way, in the listing's order.
    static let grid: [(role: String, ways: [(way: String, moves: [String])])] = [
        ("enter", [("In place", ["fade-in", "pop", "grow"]), ("On a track", ["slide-in", "swing-in"]), ("Own power", ["hop-in", "dart-in", "rise"]),
                   ("Thrown or dropped", ["drop", "toss-in", "roll-in"]), ("Built or drawn", ["build", "draw-on", "write-on", "handwrite"])]),
        ("leave", [("In place", ["fade-out", "shrink", "burst"]), ("On a track", ["slide-out", "swing-out"]), ("Own power", ["hop-out", "dart-out", "sink"]),
                   ("Thrown or dropped", ["fall", "toss-out", "roll-out"]), ("Built or drawn", ["take-apart", "draw-off"])]),
        ("travel", [("On a track", ["glide"]), ("Own power", ["hop", "dart", "step-aside"]), ("Thrown or dropped", ["toss", "roll"])]),
        ("accent", [("In place", ["pulse", "flash", "press", "jiggle"]), ("On a track", ["shake", "nudge"]), ("Own power", ["wiggle", "jump", "nod", "lean", "take"])]),
    ]

    func testTheMovesAreListedARoleAtATimeAndAWayWithinIt() throws {
        let moves = MotionCatalog.text(moves: MotionCatalog(folders: []).moves)
        // The headings and the names alone, in order: a role flush left, a way one space in, a move two.
        var listed: [(role: String, ways: [(way: String, moves: [String])])] = []
        for line in moves.dropLast(2) {
            if !line.hasPrefix(" ") {
                listed.append((line, []))
            } else if !line.hasPrefix("  ") {
                listed[listed.count - 1].ways.append((String(line.dropFirst()), []))
            } else if !line.hasPrefix("   ") {
                let name = String(line.dropFirst(2).prefix { $0 != " " })
                listed[listed.count - 1].ways[listed[listed.count - 1].ways.count - 1].moves.append(name)
            }
        }
        XCTAssertEqual(listed.map(\.role), MotionTests.grid.map(\.role))
        for (now, grid) in zip(listed, MotionTests.grid) {
            XCTAssertEqual(now.ways.map(\.way), grid.ways.map(\.way), now.role)
            for (a, b) in zip(now.ways, grid.ways) { XCTAssertEqual(a.moves, b.moves, "\(now.role), \(a.way)") }
        }
        XCTAssertEqual(MotionTests.grid.flatMap { $0.ways.flatMap(\.moves) }.count, 45)
        XCTAssertTrue(moves.contains("               laws: follow-through, anticipation"))
        XCTAssertTrue(moves[moves.count - 2].hasPrefix("a way is how that kind of thing moves"))
    }

    func testEveryBuiltInSaysItsWayItsLawsAndWhatItSuits() throws {
        for move in MotionCatalog.builtIn {
            XCTAssertNotNil(move.way, move.name)
            // What it is, then what it is for or suits, after a colon.
            XCTAssertTrue(move.summary.contains(": "), move.name)
            XCTAssertEqual(move.laws, move.laws.sorted { $0.number < $1.number }, move.name)
        }
        let by = Dictionary(uniqueKeysWithValues: MotionCatalog.builtIn.map { ($0.name, $0) })
        // A hop no longer brings `trail`, which was all of it that served overlapping action: the built-in moves'
        // carriage was trimmed to the least that makes each read, a decision reversed on purpose.
        XCTAssertEqual(by["hop"]?.laws.map(\.rawValue), ["squash-and-stretch", "follow-through", "anticipation", "arcs", "timing"])
        XCTAssertEqual(by["glide"]?.laws.map(\.rawValue), ["anticipation", "slow-in-and-slow-out", "timing"])
        // A thing on a track has no arc of its own and nothing thrown winds.
        for move in MotionCatalog.builtIn where move.way == .thrownOrDropped { XCTAssertFalse(move.laws.contains(.anticipation), move.name) }
        for move in MotionCatalog.builtIn where move.way == .onATrack { XCTAssertFalse(move.laws.contains(.squashAndStretch), move.name) }
        XCTAssertEqual(Move.Law.arcs.number, 6)
        XCTAssertEqual(Move.Way.thrownOrDropped.heading, "Thrown or dropped")
    }

    func testAMoveFilesWayAndLawsAreReadAndRefused() throws {
        let body = "dur = 0.5\n[acts]\nappear = { at = \"$at\", dur = \"$dur\" }\n"
        let plain = try Move(name: "plain", text: "role = \"enter\"\nsummary = \"x\"\n" + body, at: nil)
        XCTAssertNil(plain.way)
        XCTAssertEqual(plain.laws, [])
        let said = try Move(name: "said", text: "role = \"enter\"\nsummary = \"x\"\nway = \"own-power\"\nlaws = [\"timing\", \"arcs\", \"timing\"]\n" + body, at: nil)
        XCTAssertEqual(said.way, .ownPower)
        XCTAssertEqual(said.laws, [.arcs, .timing])
        XCTAssertThrowsError(try Move(name: "bad", text: "role = \"enter\"\nsummary = \"x\"\nway = \"sideways\"\n" + body, at: nil)) { error in
            XCTAssertTrue("\(error)".contains("in-place, on-a-track, own-power, thrown-or-dropped, built-or-drawn"), "\(error)")
        }
        XCTAssertThrowsError(try Move(name: "bad", text: "role = \"enter\"\nsummary = \"x\"\nlaws = [\"gravity\"]\n" + body, at: nil)) { error in
            XCTAssertTrue("\(error)".contains("`gravity`"), "\(error)")
        }
        XCTAssertThrowsError(try Move(name: "bad", text: "role = \"enter\"\nsummary = \"x\"\nlaws = \"timing\"\n" + body, at: nil))
        // A file that says no way is listed under Other, after its role's ways.
        let lines = MotionCatalog.text(moves: [MotionCatalog.Entry(name: "plain", source: nil, move: plain, error: nil), MotionCatalog.Entry(name: "said", source: nil, move: said, error: nil)])
        XCTAssertEqual(Array(lines.prefix(6)), ["enter", " Own power", "  said         0.5 s  x", "               laws: arcs, timing", " Other", "  plain        0.5 s  x"])
    }

    func testAMovesArithmeticIsNumbersAndTheFourOperations() throws {
        XCTAssertEqual(try Bingo.evaluate("= -1 * (1080 + 200)", in: Bingo.Scope()), .number(-1280))
        XCTAssertEqual(try Bingo.evaluate("= --40 / 2 - 1", in: Bingo.Scope()), .number(19))
        // A move that writes what Bingo cannot read is refused through its use, naming the move and the string.
        let library = try folder().appendingPathComponent("moves")
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        try "role = \"enter\"\nsummary = \"x\"\ndur = 0.5\n[acts]\nfly = { from = [\"= 2 ^ 3\", 0] }\n"
            .write(to: library.appendingPathComponent("power.toml"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(text: scene("enter = \"power\""), at: url, moves: library)) { error in
            XCTAssertTrue("\(error)".contains("`= 2 ^ 3`"), "\(error)")
            XCTAssertTrue("\(error)".contains("`power`"), "\(error)")
        }
    }
}
