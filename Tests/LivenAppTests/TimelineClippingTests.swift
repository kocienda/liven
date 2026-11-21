@testable import LivenAppCore
import LivenKit
import XCTest

/// Cut, copy and paste of a bar: the text Copy writes, what a pasted act writes on a row, and what is refused.
final class TimelineClippingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/timeline-clipping-test.toml") }

    let text = """
    end = 6

    [beats]
    go = 2

    [group.g]
    at = [0, 0]

    [[shape]]
    kind = "text"
    text = "hi"
    at = [0, 0]
    size = [100, 20]
    fly = { land = 1, from = [100, 0], flight = 0.5 }
    move = [{ at = 1.5, to = [5, 5] }, { at = 3, dur = 0.25, to = [9, 9] }]

    [[shape]]
    kind = "rect"
    in = "g"
    at = [0, 0]
    size = [10, 10]
    appear = { at = 1, dur = 0.5 }
    move = { at = 4, to = [1, 1] }

    """

    private func scene(_ text: String) throws -> Scene { try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene) }
    private func rows(_ file: SceneFile) throws -> [TimelineRow] { TimelineRows.make(try scene(file.text).schedule, file: file) }
    private func row(_ address: SceneFile.Address, _ file: SceneFile) throws -> TimelineRow { try XCTUnwrap(try rows(file).first { $0.address == address }) }

    /// The clip Copy makes of a row's act.
    private func copy(_ act: String, entry: Int? = nil, of thing: SceneFile.Address, in file: SceneFile) throws -> TimelineClipping.Clip {
        let r = try row(thing, file)
        let bar = try XCTUnwrap((r.bars + r.gates).first { $0.act == act && $0.entry == entry })
        return try TimelineClipping.copy(.of(bar, on: r), bar: bar, in: file).get()
    }

    /// The file after a paste at `time`, and the paste's note.
    private func paste(_ clip: TimelineClipping.Clip, on thing: SceneFile.Address, at time: Double, in file: SceneFile) throws -> (SceneFile, String?) {
        let s = try scene(file.text)
        let pasted = try TimelineClipping.paste(clip, on: try row(thing, file), at: time, beats: s.schedule.beats, fps: s.env.fps, in: file).get()
        XCTAssertEqual(pasted.edit.name, "Paste \(Acting.title(clip.act))")
        var after = file
        try pasted.edit.make(&after)
        _ = try scene(after.text)   // what it writes draws
        return (after, pasted.note)
    }

    // MARK: copy

    func testCopyWritesTheActsTableAsOneLineOfTOML() throws {
        let file = try SceneFile(text: text)
        let fly = try copy("fly", of: "shape[0]", in: file)
        XCTAssertEqual(fly, TimelineClipping.Clip(act: "fly", text: "fly = { land = 1, from = [100, 0], flight = 0.5 }", lead: 0.5))
        let second = try copy("move", entry: 1, of: "shape[0]", in: file)
        XCTAssertEqual(second, TimelineClipping.Clip(act: "move", text: "move = { at = 3, dur = 0.25, to = [9, 9] }", lead: 0))
        // The text reads back as the same act.
        XCTAssertEqual(try TimelineClipping.clip(text: second.text).get(), second)
    }

    func testTextFromAnEditorPastesWhenItReadsAsOneAct() throws {
        XCTAssertEqual(try TimelineClipping.clip(text: "[move]\nat = 2\nto = [5, 5]\n").get().text, "move = { at = 2, to = [5, 5] }")
        XCTAssertEqual(try TimelineClipping.clip(text: "move = [{ at = 2, to = [5, 5] }]").get().text, "move = { at = 2, to = [5, 5] }")
        // A fly from text leads by its flight.
        XCTAssertEqual(try TimelineClipping.clip(text: "fly = { land = 3, flight = 0.4 }").get().lead, 0.4)
        for bad in ["", "hello", "at = 2", "spin = { at = 1 }", "move = { at = 1 }\nexit = { at = 2 }"] {
            XCTAssertThrowsError(try TimelineClipping.clip(text: bad).get(), bad)
        }
        XCTAssertThrowsError(try TimelineClipping.clip(text: "move = [{ at = 1 }, { at = 2 }]").get()) { error in
            XCTAssertEqual("\(error)", "The pasteboard holds 2 moves: paste one act at a time")
        }
    }

    // MARK: paste

    func testAMoveJoinsTheRowsMovesInTimeOrderOnTheBeatOrInSeconds() throws {
        let file = try SceneFile(text: text)
        let clip = try TimelineClipping.clip(text: "move = { at = 0, dur = 0.5, to = [7, 7] }").get()
        // On the beat: written as the beat, between the first move and the second.
        let (onBeat, note) = try paste(clip, on: "shape[0]", at: 2, in: file)
        XCTAssertNil(note)
        XCTAssertEqual(onBeat.value(at: "shape[0].move[1].at") as? String, "go")
        XCTAssertEqual(onBeat.value(at: "shape[0].move[1].to") as? [Int], [7, 7])
        XCTAssertEqual(onBeat.value(at: "shape[0].move[2].at") as? Int, 3)
        // Off it, in seconds; and after the last.
        let (between, _) = try paste(clip, on: "shape[0]", at: 2.4, in: file)
        XCTAssertEqual(between.value(at: "shape[0].move[1].at") as? Double, 2.4)
        let (last, _) = try paste(clip, on: "shape[0]", at: 5, in: file)
        XCTAssertEqual(last.value(at: "shape[0].move[2].at") as? Int, 5)
        // A lone move becomes the first of a list, the pasted one before it by its time.
        let (wrapped, _) = try paste(clip, on: "shape[1]", at: 0.5, in: file)
        XCTAssertEqual((wrapped.value(at: "shape[1].move") as? [Any])?.count, 2)
        XCTAssertEqual(wrapped.value(at: "shape[1].move[0].at") as? Double, 0.5)
        XCTAssertEqual(wrapped.value(at: "shape[1].move[1].at") as? Int, 4)
    }

    func testAnActAThingHasOnceIsReplacedSayingSo() throws {
        let file = try SceneFile(text: text)
        let fly = try copy("fly", of: "shape[0]", in: file)
        // The fly lands its flight after the playhead's beat, and takes the appear's place, which the engine would not read.
        let (flown, note) = try paste(fly, on: "shape[1]", at: 2, in: file)
        XCTAssertEqual(note, "The pasted `fly` replaces `shape[1]`'s `appear`")
        XCTAssertNil(flown.value(at: "shape[1].appear"))
        XCTAssertEqual(flown.value(at: "shape[1].fly.land") as? String, "go+0.5")
        XCTAssertEqual(flown.value(at: "shape[1].fly.from") as? [Int], [100, 0])
        let row = try row("shape[1]", flown)
        XCTAssertEqual(try XCTUnwrap(row.bars.first { $0.act == "fly" }).start, 2, accuracy: 1e-9)
        // An exit on a row that has none is added, saying nothing; a second replaces it.
        let exit = try TimelineClipping.clip(text: "exit = { at = 0, dur = 0.3 }").get()
        let (once, quiet) = try paste(exit, on: "shape[0]", at: 4, in: file)
        XCTAssertNil(quiet)
        let (twice, said) = try paste(exit, on: "shape[0]", at: 5, in: once)
        XCTAssertEqual(said, "The pasted `exit` replaces `shape[0]`'s `exit`")
        XCTAssertEqual(twice.value(at: "shape[0].exit.at") as? Int, 5)
    }

    func testAGroupTakesAGroupsActsOnly() throws {
        let file = try SceneFile(text: text)
        let type = try TimelineClipping.clip(text: "type = { at = 1, cps = 10 }").get()
        XCTAssertThrowsError(try TimelineClipping.paste(type, on: try row("group.g", file), at: 1, beats: [], fps: 30, in: file).get()) { error in
            XCTAssertEqual("\(error)", "A group does not take a `type`: a `text` types its words")
        }
        XCTAssertThrowsError(try TimelineClipping.paste(type, on: try row("shape[1]", file), at: 1, beats: [], fps: 30, in: file).get()) { error in
            XCTAssertEqual("\(error)", "A `type` types a `text`'s words, and `shape[1]` is a `rect`")
        }
        // A shape's move pastes on a group without the keys a group's move does not take.
        let move = try TimelineClipping.clip(text: "move = { at = 1, stagger = 0.1, to = [3, 3], morph = true }").get()
        let (moved, _) = try paste(move, on: "group.g", at: 1, in: file)
        XCTAssertEqual(moved.value(at: "group.g.move.to") as? [Int], [3, 3])
        XCTAssertNil(moved.value(at: "group.g.move.stagger"))
        XCTAssertNil(moved.value(at: "group.g.move.morph"))
        // A type on a text is taken.
        let (typed, _) = try paste(type, on: "shape[0]", at: 1, in: file)
        XCTAssertEqual(typed.value(at: "shape[0].type.cps") as? Int, 10)
    }

    func testALockedRowTakesNoPaste() throws {
        var file = try SceneFile(text: text)
        try file.set(true, at: "shape[0].lock")
        let clip = try TimelineClipping.clip(text: "exit = { at = 1 }").get()
        XCTAssertThrowsError(try TimelineClipping.paste(clip, on: try row("shape[0]", file), at: 1, beats: [], fps: 30, in: file).get()) { error in
            XCTAssertEqual("\(error)", "`shape[0]` is locked: unlock it with its lock to paste on it")
        }
    }
}
