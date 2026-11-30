import LivenKit
import XCTest
@testable import LivenAppCore

/// What the ruler writes, against the text of real scenes: a beat moved, added and renamed with every time naming it
/// following, the refusals, and the end.
final class TimelineBeatsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func text(_ path: String) throws -> String {
        try String(contentsOf: package.appendingPathComponent(path), encoding: .utf8)
    }

    /// The lines an edit changed, before then after, with the file's line count kept.
    private func changed(_ edit: Edit, on text: String) throws -> (file: SceneFile, lines: [String]) {
        var f = try SceneFile(text: text)
        try edit.make(&f)
        let before = text.components(separatedBy: "\n"), after = f.text.components(separatedBy: "\n")
        guard before.count == after.count else { return (f, after.filter { !before.contains($0) }) }
        return (f, zip(before, after).filter { $0 != $1 }.flatMap { [$0, $1] })
    }

    func testAMovedBeatWritesItsSecondsAndTheActsTimedToItFollow() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        let moved = try changed(TimelineBeats.move("telnet", to: 2.4567, in: file).get(), on: chirp)
        XCTAssertEqual(moved.lines, ["telnet = 2.1", "telnet = 2.46"])
        XCTAssertEqual(try TimelineBeats.move("telnet", to: 2.4567, in: file).get().name, "Move Marker")
        XCTAssertEqual(try changed(TimelineBeats.move("plug", to: -1, in: file).get(), on: chirp).lines.last, "plug = 0")
        // The engine reads the file again: the first line types 0.36 s later.
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let scene = try XCTUnwrap(try loadDrawing(text: moved.file.text, at: url) as? Scene)
        let first = try XCTUnwrap(TimelineRows.make(scene.schedule, file: moved.file).first { $0.caption == "shape[9]" })
        XCTAssertEqual(first.gates[0].start, 2.46 + 0.5, accuracy: 1e-9)
    }

    func testAddBeatNamesItBeatThenBeat2AndStartsTheTable() throws {
        let chirp = try text("Examples/chirp.toml")
        var f = try SceneFile(text: chirp)
        XCTAssertEqual(TimelineBeats.freshName(in: f), "beat")
        let add = TimelineBeats.add("beat", at: 3.3333)
        XCTAssertEqual(add.name, "Add Marker")
        try add.make(&f)
        XCTAssertTrue(f.text.contains("telnet = 2.1\nbeat = 3.33\n"))
        XCTAssertEqual(TimelineBeats.freshName(in: f), "beat2")
        try TimelineBeats.add("beat2", at: 4).make(&f)
        XCTAssertEqual(TimelineBeats.freshName(in: f), "beat3")
        // A file with no `[beats]` gains one.
        var g = try SceneFile(text: try text("Examples/hello.toml").replacingOccurrences(of: "[beats]\ncount = 1.4\nanswer = 2.1\nout = 3.5\n\n", with: "")
                                .replacingOccurrences(of: "\"count", with: "\"1.4").replacingOccurrences(of: "\"answer", with: "\"2.1").replacingOccurrences(of: "\"out", with: "\"3.5"))
        XCTAssertNil(g.value(at: "beats"))
        try TimelineBeats.add("beat", at: 1).make(&g)
        XCTAssertEqual(g.value(at: "beats.beat") as? Int, 1)
        XCTAssertTrue(g.text.contains("end = 4.2\n\n[beats]\nbeat = 1\n\n"))
    }

    func testANameIsLettersDigitsAndUnderscoreAndNotTaken() throws {
        let file = try SceneFile(text: try text("Examples/chirp.toml"))
        XCTAssertNil(TimelineBeats.refusal(of: "drop_2", in: file))
        XCTAssertEqual(TimelineBeats.refusal(of: "drop+1", in: file)?.message,
                       "A marker's name is letters, digits and `_`: a `+` or `-` would be read as an offset")
        XCTAssertNotNil(TimelineBeats.refusal(of: "two words", in: file))
        XCTAssertEqual(TimelineBeats.refusal(of: "", in: file)?.message, "A marker needs a name")
        XCTAssertEqual(TimelineBeats.refusal(of: "chirp", in: file)?.message, "There is a marker named `chirp` already")
        XCTAssertNil(TimelineBeats.refusal(of: "chirp", in: file, renaming: "chirp"))
        var f = file
        XCTAssertThrowsError(try TimelineBeats.add("plug", at: 1).make(&f))
        XCTAssertEqual(f.text, file.text)
        guard case .failure(let refusal) = TimelineBeats.rename("plug", to: "plug-in", in: file) else { return XCTFail("renamed") }
        XCTAssertTrue(refusal.message.hasPrefix("A marker's name"))
    }

    func testARenamedBeatTakesEveryTimeThatNamesItWithIt() throws {
        let chirp = try text("Examples/chirp.toml")
        let edit = try TimelineBeats.rename("telnet", to: "zq9", in: try SceneFile(text: chirp)).get()
        XCTAssertEqual(edit.name, "Rename Marker")
        let (f, lines) = try changed(edit, on: chirp)
        // The key in place, and each time, its offset kept; nothing else.
        XCTAssertTrue(lines.contains("zq9 = 2.1"))
        XCTAssertTrue(lines.contains(#"type = { at = "zq9+1.6", cps = 30 }"#))
        XCTAssertFalse(f.text.contains("\"telnet"), "every time that named it follows")
        XCTAssertEqual(f.text.replacingOccurrences(of: "zq9", with: "telnet"), chirp)
        // It still draws, and draws the same.
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let before = try XCTUnwrap(try loadDrawing(text: chirp, at: url) as? Scene)
        let after = try XCTUnwrap(try loadDrawing(text: f.text, at: url) as? Scene)
        XCTAssertEqual(TimelineRows.make(after.schedule, file: f).flatMap { $0.bars.map(\.start) + $0.gates.map(\.start) },
                       TimelineRows.make(before.schedule, file: try SceneFile(text: chirp)).flatMap { $0.bars.map(\.start) + $0.gates.map(\.start) })
    }

    func testRenamingSnapNamesWhatReadItSilently() throws {
        let status = try text("Tests/LivenKitTests/Fixtures/vids/short-status.toml")
        let file = try SceneFile(text: status)
        XCTAssertNotNil(file.value(at: "beats.snap"))
        var f = file
        try TimelineBeats.rename("snap", to: "turn", in: file).get().make(&f)
        XCTAssertNil(f.value(at: "beats.snap"))
        XCTAssertNil(file.value(at: "clear"))
        XCTAssertEqual(f.value(at: "clear") as? String, "turn")
        XCTAssertEqual(f.value(at: "template.popup.tuck.at") as? String, "turn")
        // The TIME popup's template gives the tuck its `at`; the shape's own tuck has none and is covered by it.
        XCTAssertNil(f.value(at: "shape[0].tuck.at"))
        // It draws, and draws the same.
        let url = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids/short-status.toml")
        let before = try XCTUnwrap(try loadDrawing(text: status, at: url, lenient: true) as? Scene)
        let after = try XCTUnwrap(try loadDrawing(text: f.text, at: url, lenient: true) as? Scene)
        XCTAssertEqual(after.until, before.until)
        XCTAssertEqual(TimelineRows.make(after.schedule, file: f).flatMap { $0.bars.map(\.start) },
                       TimelineRows.make(before.schedule, file: file).flatMap { $0.bars.map(\.start) })
    }

    func testTheEndDragsOnlyWhereTheFileSaysIt() throws {
        let chirp = try text("Examples/chirp.toml")
        let file = try SceneFile(text: chirp)
        XCTAssertTrue(TimelineBeats.endDrags(in: file))
        let end = try changed(try TimelineBeats.moveEnd(by: 0.4, from: 6.9, in: file).get(), on: chirp)
        XCTAssertEqual(end.lines, ["end = 6.9", "end = 7.3"])
        XCTAssertEqual(try changed(try TimelineBeats.moveEnd(by: -9, from: 6.9, in: file).get(), on: chirp).lines.last, "end = 0.01")
        // A beat's offset stays one.
        let timed = try SceneFile(text: "end = \"out+0.5\"\n\n[beats]\nout = 3\n")
        var t = timed
        try TimelineBeats.moveEnd(by: 0.25, from: 3.5, in: timed).get().make(&t)
        XCTAssertEqual(t.value(at: "end") as? String, "out+0.75")
        // With no `end`, the length is the shapes' and does not drag.
        let none = try SceneFile(text: "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [1, 1]\nappear = { at = 1 }\n")
        XCTAssertFalse(TimelineBeats.endDrags(in: none))
        guard case .failure = TimelineBeats.moveEnd(by: 1, from: 1.36, in: none) else { return XCTFail("an end the file does not say dragged") }
    }

    func testARenamedBeatIsCarriedIntoAShotsThings() throws {
        // The example's numbers land on quoted markers, each named by an act of a thing in a shot.
        let file = try SceneFile(text: try text("Examples/breakdown.liven"))
        XCTAssertTrue(TimelineBeats.things(in: file).map(\.description).contains("shot.numbers.shape[1]"))
        XCTAssertTrue(TimelineBeats.things(in: file).map(\.description).contains("shot.numbers.group.column"))
        let (renamed, _) = try changed(try TimelineBeats.rename("forty", to: "seconds", in: file).get(), on: file.text)
        XCTAssertEqual(renamed.keys(at: "beats"), ["hundred", "seconds", "six"])
        XCTAssertEqual((renamed.value(at: "shot.numbers.shape[1].appear") as? [String: Any])?["at"] as? String, "seconds")
        XCTAssertEqual((renamed.value(at: "shot.numbers.shape[0].appear") as? [String: Any])?["at"] as? String, "hundred")
        XCTAssertFalse(renamed.text.contains("forty ="))
    }
}
