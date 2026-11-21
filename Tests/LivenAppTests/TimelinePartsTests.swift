import LivenKit
import XCTest
@testable import LivenAppCore

/// What Delete and the arrows do to the act or beat the timeline selected, against the text of real scenes; and a
/// template's act, which is shown and not changed.
final class TimelinePartsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var chirpURL: URL { package.appendingPathComponent("Examples/chirp.toml") }

    private func chirp() throws -> (text: String, file: SceneFile, rows: [TimelineRow]) {
        let text = try String(contentsOf: chirpURL, encoding: .utf8)
        let file = try SceneFile(text: text)
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: chirpURL) as? Scene)
        return (text, file, TimelineRows.make(scene.schedule, file: file))
    }

    private func act(_ thing: String, _ act: String, entry: Int? = nil) -> TimelinePart {
        .act(thing: SceneFile.Address(stringLiteral: thing), act: act, entry: entry)
    }

    func testDeleteRemovesTheActAndKeepsTheShape() throws {
        let (text, file, _) = try chirp()
        let edit = try TimelineParts.remove(act("shape[12]", "blink"), in: file).get()
        XCTAssertEqual(edit.name, "Remove Blink")
        var f = file
        try edit.make(&f)
        XCTAssertNil(f.value(at: "shape[12].blink"))
        XCTAssertNotNil(f.value(at: "shape[12].appear"))
        XCTAssertEqual((f.value(at: "shape") as? [Any])?.count, (file.value(at: "shape") as? [Any])?.count)
        // One line went, and only it.
        XCTAssertEqual(text.components(separatedBy: "\n").count - 1, f.text.components(separatedBy: "\n").count)
        XCTAssertNoThrow(try loadDrawing(text: f.text, at: chirpURL))
    }

    func testDeleteAndTheArrowsActOnASelectedStill() throws {
        let (_, file, rows) = try chirp()
        var marked = file
        try Stills.add("poster", at: 2).make(&marked)
        let nudge = try TimelineParts.nudge(.still("poster"), by: TimelineParts.step(shift: true), rows: rows, in: marked).get()
        XCTAssertEqual(nudge.name, "Move Still")
        var moved = marked
        try nudge.make(&moved)
        XCTAssertEqual(moved.value(at: "stills.poster") as? Double, 2.1)
        let remove = try TimelineParts.remove(.still("poster"), in: moved).get()
        XCTAssertEqual(remove.name, "Remove Still")
        try remove.make(&moved)
        XCTAssertNil(moved.value(at: "stills.poster"))
        XCTAssertNoThrow(try loadDrawing(text: moved.text, at: chirpURL))
        XCTAssertThrowsError(try TimelineParts.remove(.still("poster"), in: file).get())
        XCTAssertThrowsError(try TimelineParts.nudge(.still("poster"), by: 0.01, rows: rows, in: file).get())
        // The part is kept while the scene keeps the still, and dropped with it.
        let stills = [SceneSchedule.Still(name: "poster", time: 2)]
        XCTAssertEqual(TimelinePart.still("poster").resolved(rows: rows, beats: [], stills: stills, selection: Selection()), .still("poster"))
        XCTAssertNil(TimelinePart.still("poster").resolved(rows: rows, beats: [], stills: [], selection: Selection()))
        var part: TimelinePart? = .beat("land")
        TimelinePicking.still("poster", part: &part)
        XCTAssertEqual(part, .still("poster"))
    }

    func testDeleteRemovesABeatAndTheEngineRefusesOneStillNamed() throws {
        let (_, file, _) = try chirp()
        var withSpare = file
        try TimelineBeats.add("spare", at: 5).make(&withSpare)
        let edit = try TimelineParts.remove(.beat("spare"), in: withSpare).get()
        XCTAssertEqual(edit.name, "Remove Beat")
        var f = withSpare
        try edit.make(&f)
        XCTAssertEqual(f.text, file.text)
        // `chirp` times the screen lighting: without it the scene does not read, in the engine's words.
        var g = file
        try TimelineParts.remove(.beat("chirp"), in: file).get().make(&g)
        XCTAssertThrowsError(try loadDrawing(text: g.text, at: chirpURL)) { error in
            XCTAssertTrue("\(error)".contains("names the beat `chirp`, which `[beats]` does not have"), "\(error)")
        }
    }

    func testTheArrowsMoveTheActOrTheBeatByAHundredthOrATenth() throws {
        let (_, file, rows) = try chirp()
        XCTAssertEqual(TimelineParts.step(shift: false), 0.01)
        XCTAssertEqual(TimelineParts.step(shift: true), 0.1)
        var f = file
        try TimelineParts.nudge(act("shape[11]", "type"), by: 0.01, rows: rows, in: file).get().make(&f)
        XCTAssertEqual(f.value(at: "shape[11].type.at") as? String, "telnet+1.61")
        f = file
        try TimelineParts.nudge(act("group.cable", "fly"), by: -0.1, rows: rows, in: file).get().make(&f)
        XCTAssertEqual(f.value(at: "group.cable.fly.land") as? String, "plug-0.1")
        f = file
        let beat = try TimelineParts.nudge(.beat("plug"), by: 0.1, rows: rows, in: file).get()
        XCTAssertEqual(beat.name, "Move Beat")
        try beat.make(&f)
        XCTAssertEqual(f.value(at: "beats.plug") as? Double, 1.3)
    }

    func testATemplatesActIsMarkedAndRefusedAndAPartlyTemplatedOneIsTheThings() throws {
        let scene = """
        end = 3

        [template.pop]
        kind = "rect"
        appear = { at = 1 }

        [[shape]]
        like = "pop"
        at = [0, 0]
        size = [10, 10]
        """
        let url = package.appendingPathComponent("Examples/timeline-parts-test.toml")
        let file = try SceneFile(text: scene)
        let drawn = try XCTUnwrap(try loadDrawing(text: scene, at: url) as? Scene)
        let row = try XCTUnwrap(TimelineRows.make(drawn.schedule, file: file).first)
        XCTAssertEqual(row.bars[0].template, "pop")
        let part = TimelinePart.of(row.bars[0], on: row)
        for result in [TimelineParts.remove(part, in: file), TimelineParts.nudge(part, by: 0.1, rows: [row], in: file)] {
            guard case .failure(let refusal) = result else { return XCTFail("a template's act changed") }
            XCTAssertEqual(refusal.message, "The `appear` is from template `pop`: change it there, in the text")
        }
        // The TIME popup writes its own `tuck` and takes the rest of its keys from its template: it is the shape's.
        let statusURL = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids/short-status.toml")
        let status = try SceneFile(contentsOf: statusURL)
        let statusScene = try XCTUnwrap(try loadDrawing(text: status.text, at: statusURL, lenient: true) as? Scene)
        let popup = try XCTUnwrap(TimelineRows.make(statusScene.schedule, file: status).first { $0.caption == "shape[0]" })
        let tuck = try XCTUnwrap(popup.bars.first { $0.act == "tuck" })
        XCTAssertNil(tuck.template)
    }

    func testAPileAndAJsonSceneSayWhyTheyHaveNothingToChange() {
        XCTAssertEqual(TimelineParts.note(isScene: false, writable: false), "A pile has no rows: its windows land at `lands`, in the text")
        XCTAssertEqual(TimelineParts.note(isScene: true, writable: false), "A .json scene is read, not written: change it in its text")
        XCTAssertNil(TimelineParts.note(isScene: true, writable: true))
    }
}
