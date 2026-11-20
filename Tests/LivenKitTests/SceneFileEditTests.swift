import XCTest
@testable import LivenKit

/// Edits over the real files. Each expected file is the original with one span written differently, so a test says
/// both what the edit wrote and that every byte outside it is the original's.
final class SceneFileEditTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func original(_ path: String) throws -> String {
        try String(contentsOf: package.appendingPathComponent(path), encoding: .utf8)
    }

    /// `text` with its one occurrence of `old` written as `new`.
    func written(_ text: String, _ old: String, _ new: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        XCTAssertEqual(text.components(separatedBy: old).count, 2, "`\(old)` is not in the file exactly once", file: file, line: line)
        return text.replacingOccurrences(of: old, with: new)
    }

    /// The edit made to the file at `path` gives the original with `old` written as `new`, and reads back.
    @discardableResult
    func edit(_ path: String, _ old: String, _ new: String, file: StaticString = #filePath, line: UInt = #line,
              _ change: (inout SceneFile) throws -> Void) throws -> SceneFile {
        let text = try original(path)
        var f = try SceneFile(text: text)
        try change(&f)
        XCTAssertEqual(f.text, written(text, old, new, file: file, line: line), file: file, line: line)
        XCTAssertNoThrow(try SceneFile(text: f.text), file: file, line: line)
        return f
    }

    let chirp = "Examples/chirp.toml"
    let hello = "Examples/hello.toml"
    let shell = "Tests/LivenKitTests/Fixtures/vids/short-shell.toml"

    // MARK: set

    func testSetReplacesALeafAndLeavesItsNeighbours() throws {
        let f = try edit(chirp, "fly = { land = \"plug\", from = [0, 420], flight = 0.5 }",
                                "fly = { land = 2.5, from = [0, 420], flight = 0.5 }") { try $0.set(2.5, at: "group.cable.fly.land") }
        XCTAssertEqual(f.value(at: "group.cable.fly.land") as? Double, 2.5)

        let g = try edit(shell, "{ at = 0.48, dur = 0.17, to = [290, 440] }",
                                "{ at = 0.48, dur = 0.2, to = [290, 440] }") { try $0.set(0.2, at: "shape[0].move[1].dur") }
        XCTAssertEqual(g.value(at: "shape[0].move[1].dur") as? Double, 0.2)

        try edit(chirp, "from = [0, 420]", "from = [0, 380]") { try $0.set(380, at: "group.cable.fly.from[1]") }
        try edit(shell, "\n[beats]\npart = 1.5\n", "\n[beats]\npart = \"hit\"\n") { try $0.set("hit", at: "beats.part") }
    }

    func testAValueIsWrittenInItsPlainestForm() throws {
        try edit(chirp, "size = [1920, 1080]", "size = [1280, 720]") { try $0.set([1280.0, 720.0], at: "size") }
        try edit(chirp, "from = [0, 420]", "from = []") { try $0.set([Int](), at: "group.cable.fly.from") }
        try edit(chirp, "end = 6.9", "end = 0.1") { try $0.set(0.1, at: "end") }
        try edit(chirp, "name = \"tug\"", "name = \"say \\\"hi\\\"\\n\"") { try $0.set("say \"hi\"\n", at: "style.name") }
        try edit(chirp, "fly = { land = \"plug\", from = [0, 420], flight = 0.5 }",
                        "fly = { land = { at = 1, by = [0, -2] }, from = [0, 420], flight = 0.5 }") {
            try $0.set([("at", 1 as Any), ("by", [0, -2] as Any)], at: "group.cable.fly.land")
        }
    }

    func testAValueSetToWhatItIsChangesNothing() throws {
        let text = try original(chirp)
        var f = try SceneFile(text: text)
        try f.set(1.2, at: "beats.plug")
        try f.set([1400.0, 862.0], at: "group.cable.at")
        // A whole float keeps its spelling when it is set to itself.
        try f.set(1.0, at: "shape[12].appear.scale")
        XCTAssertEqual(f.text, text)
    }

    func testATrailingCommentKeepsItsColumnWhileTheLineFits() throws {
        try edit(chirp, "pattern = \"plain\"          # \"none\"", "pattern = \"grid\"           # \"none\"") {
            try $0.set("grid", at: "style.ground.pattern")
        }
        try edit(chirp, "pattern = \"plain\"          # \"none\"", "pattern = \"abcdefghijklmnop\" # \"none\"") {
            try $0.set("abcdefghijklmnop", at: "style.ground.pattern")
        }
    }

    func testSettingAKeyTheTableLacksAddsIt() throws {
        try edit(chirp, "telnet = 2.1\n", "telnet = 2.1\nend-of-it = 6.5\n") { try $0.set(6.5, at: "beats.end-of-it") }
        try edit(shell, "tuck = { cell = \"rows.0\", dur = 0.4 }", "tuck = { cell = \"rows.0\", dur = 0.4, ease = \"out\" }") {
            try $0.set("out", at: "shape[0].tuck.ease")
        }
        // A key of a shape goes after its last key line, before the blank line that ends it.
        try edit(hello, "fly = { land = 0.3, from = [-1000, -80] }\n", "fly = { land = 0.3, from = [-1000, -80] }\nid = \"first\"\n") {
            try $0.set("first", at: "shape[0].id")
        }
        // A root key goes after the root's last key line.
        try edit(hello, "end = 4.2\n", "end = 4.2\nlenient = true\n") { try $0.set(true, at: "lenient") }
        // A table with no header of its own is reached by a dotted key from the nearest one that has.
        var f = try SceneFile(text: "a = 1\n\n[style.ground]\npattern = \"plain\"\n")
        try f.set("tug", at: "style.name")
        XCTAssertEqual(f.text, "a = 1\nstyle.name = \"tug\"\n\n[style.ground]\npattern = \"plain\"\n")
        var e = try SceneFile(text: "x = {}\ny = [ ]")
        try e.set(1, at: "x.k")
        try e.insert(2, at: 0, in: "y")
        XCTAssertEqual(e.text, "x = { k = 1 }\ny = [2]")
    }

    // MARK: remove

    func testRemoveTakesAKeyLineWithItsComment() throws {
        try edit(chirp, "font = \"Menlo-Bold\"        # the terminal's lines\n", "") { try $0.remove(at: "style.type.font") }
    }

    func testRemoveTakesAnElementWithItsComma() throws {
        try edit(chirp, "from = [0, 420]", "from = [420]") { try $0.remove(at: "group.cable.fly.from[0]") }
        try edit(chirp, "from = [0, 420]", "from = [0]") { try $0.remove(at: "group.cable.fly.from[1]") }
        try edit(chirp, "fly = { land = \"plug\", from = [0, 420], flight = 0.5 }", "fly = { land = \"plug\", from = [0, 420] }") {
            try $0.remove(at: "group.cable.fly.flight")
        }
        try edit(chirp, "fly = { land = \"plug\", from = [0, 420], flight = 0.5 }", "fly = { from = [0, 420], flight = 0.5 }") {
            try $0.remove(at: "group.cable.fly.land")
        }
        try edit(shell, "tuck = { cell = \"rows.0\", dur = 0.4 }", "tuck = { cell = \"rows.0\" }") { try $0.remove(at: "shape[0].tuck.dur") }
        var f = try SceneFile(text: "a = { b = 1 }\nc = [ 2 ]\n")
        try f.remove(at: "a.b")
        try f.remove(at: "c[0]")
        XCTAssertEqual(f.text, "a = {}\nc = []\n")
    }

    func testRemoveTakesAnElementOnItsOwnLineWithItsLine() throws {
        let f = try edit(shell, "  { at = 0.4, dur = 0.08, to = [290, 458] },\n  { at = 0.48, dur = 0.17, to = [290, 440] },\n",
                                "  { at = 0.4, dur = 0.08, to = [290, 458] },\n") { try $0.remove(at: "shape[0].move[1]") }
        XCTAssertEqual((f.value(at: "shape[0].move") as? [Any])?.count, 2)
    }

    // MARK: insert

    func testInsertMatchesTheArraysLayout() throws {
        try edit(chirp, "size = [1920, 1080]", "size = [1920, 1080, 3]") { try $0.insert(3, at: 2, in: "size") }
        try edit(chirp, "size = [1920, 1080]", "size = [3, 1920, 1080]") { try $0.insert(3, at: 0, in: "size") }
        try edit(shell, "  { at = 0.4, dur = 0.08, to = [290, 458] },\n  { at = 0.48,",
                        "  { at = 0.4, dur = 0.08, to = [290, 458] },\n  { at = 0.45, dur = 0.01 },\n  { at = 0.48,") {
            try $0.insert([("at", 0.45 as Any), ("dur", 0.01 as Any)], at: 1, in: "shape[0].move")
        }
        try edit(shell, "to = [540, 400], size = [860, 190] },\n]\ntuck = { cell = \"rows.0\"",
                        "to = [540, 400], size = [860, 190] },\n  { at = 3 },\n]\ntuck = { cell = \"rows.0\"") {
            try $0.insert([("at", 3 as Any)], at: 3, in: "shape[0].move")
        }
        var f = try SceneFile(text: "a = [\n    1,\n    2\n]\n")
        try f.insert(3, at: 2, in: "a")
        XCTAssertEqual(f.text, "a = [\n    1,\n    2,\n    3\n]\n")
    }

    // MARK: append, delete, move

    func testAppendAddsAnEntryAfterTheLastWithABlankLine() throws {
        let text = try original(hello)
        var g = try SceneFile(text: text)
        try g.append([("kind", "rect"), ("at", [540, 1500]), ("size", [10, 10])], to: "shape")
        XCTAssertEqual(g.text, text + "\n[[shape]]\nkind = \"rect\"\nat = [540, 1500]\nsize = [10, 10]\n")
        XCTAssertEqual(g.value(at: "shape[5].kind") as? String, "rect")

        var h = try SceneFile(text: "a = 1")
        try h.append([("k", 1)], to: "shape")
        XCTAssertEqual(h.text, "a = 1\n\n[[shape]]\nk = 1")
    }

    /// The numeral of hello: a shape with a note above it, a blank line before that.
    let numeral = """
    # The numeral stands on the middle block; the check mark takes its place.
    [[shape]]
    kind = "text"
    text = "3"
    color = "ink"
    shadow = false
    at = [540, 820]
    size = [200, 200]
    appear = { at = "count" }
    move = { at = "answer", fade = 0, gone = true }

    """

    func testDeleteTakesAnEntryWithItsNote() throws {
        let f = try edit(hello, numeral + "\n", "") { try $0.delete(at: "shape[3]") }
        XCTAssertEqual((f.value(at: "shape") as? [Any])?.count, 4)
        XCTAssertEqual(f.value(at: "shape[3].kind") as? String, "symbol")
        // The last entry goes with the blank line before it.
        let text = try original(hello)
        var g = try SceneFile(text: text)
        try g.delete(at: "shape[4]")
        XCTAssertTrue(text.hasPrefix(g.text) && g.text.hasSuffix("gone = true }\n"))
    }

    func testASectionRuleStaysWhereItIs() throws {
        let text = try original(chirp)
        var f = try SceneFile(text: text)
        XCTAssertEqual(f.value(at: "shape[6].id") as? String, "mac")
        XCTAssertNil(f.note(at: "shape[6]"))
        try f.delete(at: "shape[6]")
        let mac = "[[shape]]\nid = \"mac\"\nkind = \"laptop\"\ncolor = \"gray\"\nscreen = \"blue-dark\"\ntip = 0.26\nat = [560, 520]\nsize = [860, 600]\n\n"
        XCTAssertEqual(f.text, written(text, mac, ""))
        XCTAssertTrue(f.text.contains("# ---- the MacBook, there from frame 0."))
    }

    func testMoveCarriesTheNoteAndChangesTheDrawOrder() throws {
        let text = try original(hello)
        var f = try SceneFile(text: text)
        try f.move("shape[3]", to: 0)
        let first = text.range(of: "[[shape]]")!.lowerBound
        var expected = text
        expected.removeSubrange(expected.range(of: numeral + "\n")!)
        expected.insert(contentsOf: numeral + "\n", at: expected.index(expected.startIndex, offsetBy: text.distance(from: text.startIndex, to: first)))
        XCTAssertEqual(f.text, expected)
        XCTAssertEqual(f.value(at: "shape[0].text") as? String, "3")
        XCTAssertEqual(f.note(at: "shape[0]"), "The numeral stands on the middle block; the check mark takes its place.")
        try f.move("shape[0]", to: 3)
        XCTAssertEqual(f.text, text)
        // To the end and back.
        try f.move("shape[1]", to: 4)
        XCTAssertEqual(f.value(at: "shape[4].color") as? String, "amber")
        try f.move("shape[4]", to: 1)
        XCTAssertEqual(f.text, text)
        // A shape with a trailing-comment note.
        let c = try original(chirp)
        var g = try SceneFile(text: c)
        try g.move("shape[0]", to: 2)
        XCTAssertEqual(g.note(at: "shape[2]"), "the USB plug in the MacBook's right side (its inner end is behind the deck)")
        try g.move("shape[2]", to: 0)
        XCTAssertEqual(g.text, c)
    }

    func testDuplicateAppendsTheEntryAsWrittenNoteAndAll() throws {
        let text = try original(hello)
        var f = try SceneFile(text: text)
        try f.duplicate("shape[3]")
        XCTAssertEqual(f.text, text + "\n" + numeral)
        XCTAssertEqual(f.note(at: "shape[5]"), f.note(at: "shape[3]"))
        // An entry with a trailing-comment note, copied to the end of a file with sections and props.
        let c = try original(chirp)
        var g = try SceneFile(text: c)
        try g.duplicate("shape[1]")
        let plug = "[[shape]]                  # out from the plug\nlike = \"cable\"\nat = [-370, -122]\nsize = [76, 16]\n"
        XCTAssertEqual(g.text, c + "\n" + plug)
        XCTAssertEqual((g.value(at: "shape") as? [Any])?.count, 15)
        // Deleting the copy gives the file back.
        try g.delete(at: "shape[14]")
        XCTAssertEqual(g.text, c)
    }

    // MARK: notes

    func testANoteIsTheCommentAboveAndTheHeadersOwn() throws {
        let f = try SceneFile(text: try original(chirp))
        XCTAssertEqual(f.note(at: "shape[1]"), "out from the plug")
        XCTAssertNil(f.note(at: "group.cable"))
        XCTAssertEqual(try SceneFile(text: "# one\n# two\n[[shape]] # three\na = 1\n").note(at: "shape[0]"), "one\ntwo\nthree")
    }

    func testSetNoteKeepsTheNotesShapeWhereItCan() throws {
        try edit(chirp, "[[shape]]                  # out from the plug", "[[shape]]                  # the plug's lead") {
            try $0.setNote("the plug's lead", at: "shape[1]")
        }
        try edit(chirp, "\n[[shape]]                  # out from the plug", "\n# the plug's lead\n# in two lines\n[[shape]]") {
            try $0.setNote("the plug's lead\nin two lines", at: "shape[1]")
        }
        try edit(hello, "# The numeral stands on the middle block; the check mark takes its place.\n", "") {
            try $0.setNote(nil, at: "shape[3]")
        }
        try edit(hello, "fly = { land = 0.6, from = [1000, 0] }\n\n[[shape]]\n", "fly = { land = 0.6, from = [1000, 0] }\n\n# Green.\n#\n# The last block.\n[[shape]]\n") {
            try $0.setNote("Green.\n\nThe last block.", at: "shape[2]")
        }
    }

    // MARK: save

    func testASaveWritesOnlyOverWhatItRead() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("scenefile-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("hello.toml")
        try original(hello).write(to: url, atomically: true, encoding: .utf8)

        var f = try SceneFile(contentsOf: url)
        try f.set(5, at: "end")
        try f.save()
        try f.set(30, at: "fps")
        try f.save()  // over its own last save
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), f.text)
        // The engine reads what was saved.
        XCTAssertEqual(try loadDrawing(scene: url).frames, 151)

        // Somebody else writes the file: the next save is refused and says what is there.
        let theirs = f.text.replacingOccurrences(of: "fps = 30", with: "fps = 60")
        try theirs.write(to: url, atomically: true, encoding: .utf8)
        try f.set(6, at: "end")
        XCTAssertThrowsError(try f.save()) { error in
            XCTAssertEqual((error as? SceneFile.ChangedOnDisk)?.text, theirs)
        }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), theirs)

        // A file read from text saves to a new place, and never over a file it did not read.
        var g = try SceneFile(text: "a = 1\n")
        XCTAssertThrowsError(try g.save())
        XCTAssertThrowsError(try g.save(to: url)) { XCTAssertTrue($0 is SceneFile.ChangedOnDisk) }
        let fresh = dir.appendingPathComponent("fresh.toml")
        try g.save(to: fresh)
        XCTAssertEqual(try String(contentsOf: fresh, encoding: .utf8), "a = 1\n")
        try FileManager.default.removeItem(at: fresh)
        XCTAssertThrowsError(try g.save()) { XCTAssertNil(($0 as? SceneFile.ChangedOnDisk)?.text) }
    }

    // MARK: refusals

    func testAnEditThatCannotBeMadeNamesItsAddress() throws {
        var f = try SceneFile(text: try original(chirp))
        let before = f.text
        func message(_ body: () throws -> Void) -> String {
            do { try body(); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(message { try f.set(1, at: "beats") }.contains("`beats`"))
        XCTAssertTrue(message { try f.set(1, at: "nope.deeper") }.contains("`nope.deeper`"))
        XCTAssertTrue(message { try f.set(1, at: "shape.x") }.contains("`shape.x`"))
        XCTAssertTrue(message { try f.remove(at: "beats.nope") }.contains("`beats.nope`"))
        XCTAssertTrue(message { try f.insert(1, at: 5, in: "size") }.contains("`size`"))
        XCTAssertTrue(message { try f.insert(1, at: 0, in: "end") }.contains("`end`"))
        XCTAssertTrue(message { try f.delete(at: "beats") }.contains("`beats`"))
        XCTAssertTrue(message { try f.move("shape[0]", to: 99) }.contains("`shape[0]`"))
        XCTAssertTrue(message { try f.setNote("x", at: "end") }.contains("`end`"))
        XCTAssertEqual(f.text, before)
    }
}
