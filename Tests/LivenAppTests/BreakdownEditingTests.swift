@testable import LivenAppCore
import LivenKit
import XCTest

/// The Breakdown tab's edits, each made on a copy of the example and read back by the engine: what the file says
/// after it, and what the breakdown then is.
final class BreakdownEditingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("breakdown-editing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("breakdown.liven")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.liven"), to: scene)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.words.json"), to: FolderExport.wordsFile(for: scene))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: SceneFile { get throws { try SceneFile(contentsOf: scene) } }

    private func breakdown() throws -> Breakdown { try XCTUnwrap(try loadDrawing(scene: scene).breakdown) }

    private func lane() throws -> NarrationLane {
        try XCTUnwrap(NarrationLane.read(scene: scene, file: try file, map: TakeMap(try breakdown())))
    }

    /// `edit` made on the scene file through the app's one edit path, which saves it, and the scene read again: the
    /// file, the breakdown the engine reads from it, and the one undo step.
    @discardableResult
    private func made(_ edit: Edit, line: UInt = #line) throws -> (file: SceneFile, breakdown: Breakdown, step: UndoStep) {
        let before = try file
        guard case .saved(let saved, let step) = Editing.perform(edit, on: before) else {
            XCTFail("the edit was not saved", line: line)
            throw CancellationError()
        }
        XCTAssertEqual(step.name, edit.name, line: line)
        XCTAssertEqual(step.before, before.text, line: line)
        XCTAssertEqual(step.after, saved.text, line: line)
        return (saved, try breakdown(), step)
    }

    private func write(_ text: String) throws { try text.write(to: scene, atomically: true, encoding: .utf8) }

    private func shot(_ name: String, in file: SceneFile) -> [String: Any] {
        (file.value(at: SceneFile.Address([.key("shot"), .key(name)])) as? [String: Any]) ?? [:]
    }

    private func message<T>(_ result: Result<T, Placing.Refusal>) -> String? {
        if case .failure(let refusal) = result { return refusal.message }
        return nil
    }

    // MARK: a shot's own keys

    func testAKindChangeTakesOutWhatTheNewKindMayNotSay() throws {
        let (changed, after, _) = try made(try BreakdownEditing.setKind(.scene, of: "numbers", in: try file).get())
        XCTAssertEqual(shot("numbers", in: changed)["kind"] as? String, "full")
        XCTAssertNil(shot("numbers", in: changed)["side"])
        XCTAssertEqual(after.shots[2].kind, .scene)
        XCTAssertNil(after.shots[2].side)
        // An overlay's own scrim goes the same way.
        var scrimmed = try file
        try scrimmed.set(["opacity": 0.4], at: "shot.quiet.scrim")
        try write(scrimmed.text)
        let (plain, then, _) = try made(try BreakdownEditing.setKind(.scene, of: "quiet", in: try file).get())
        XCTAssertNil(shot("quiet", in: plain)["scrim"])
        XCTAssertEqual(then.shots[3].kind, .scene)
        XCTAssertEqual(message(BreakdownEditing.setKind(.scene, of: "nowhere", in: try file)), "The file has no shot `nowhere`")
    }

    func testAKindChangeTakesOutAPipsWindowAndRefusesAShotWithSpritesNothingToHold() throws {
        // The quiet overlay: made a pip, given a window, then made a scene again.
        let (pip, asPip, _) = try made(try BreakdownEditing.setKind(.pip, of: "quiet", in: try file).get())
        XCTAssertEqual(shot("quiet", in: pip)["kind"] as? String, "pip")
        XCTAssertNil(shot("quiet", in: pip)["scrim"], "a pip has no scrim")
        XCTAssertEqual(asPip.shots[3].pip, .standard)
        try made(try BreakdownEditing.setCorner(.topLeft, of: "quiet", in: try file).get())
        try made(try BreakdownEditing.setInset(0.2, of: "quiet", in: try file).get())
        try made(try BreakdownEditing.setWindow(.disc, of: "quiet", in: try file).get())
        let (scene, after, _) = try made(try BreakdownEditing.setKind(.scene, of: "quiet", in: try file).get())
        for key in ["corner", "inset", "window"] { XCTAssertNil(shot("quiet", in: scene)[key], key) }
        XCTAssertNil(after.shots[3].pip)
        // Footage holds nothing: a camera shot that holds nothing becomes one, and a shot that holds sprites is
        // refused it, as it is a camera shot.
        let (footage, then, _) = try made(try BreakdownEditing.setKind(.footage, of: "hello", in: try file).get())
        XCTAssertEqual(shot("hello", in: footage)["kind"] as? String, "footage")
        XCTAssertEqual(then.shots[1].kind, .footage)
        XCTAssertEqual(message(BreakdownEditing.setKind(.footage, of: "numbers", in: try file)),
                       "`numbers` holds sprites, and a footage shot holds none: remove them first")
        XCTAssertEqual(message(BreakdownEditing.setKind(.camera, of: "open", in: try file)),
                       "`open` holds sprites, and a camera shot holds none: remove them first")
    }

    func testAPipsWindowIsWrittenOnlyWhereItIsNotTheVideos() throws {
        try made(try BreakdownEditing.setKind(.pip, of: "quiet", in: try file).get())
        // Each key is written, then taken out again when it is set back to the video's.
        let (corner, a, step) = try made(try BreakdownEditing.setCorner(.topRight, of: "quiet", in: try file).get())
        XCTAssertEqual(step.name, "Shot Corner")
        XCTAssertEqual(shot("quiet", in: corner)["corner"] as? String, "top-right")
        XCTAssertEqual(a.shots[3].pip?.corner, .topRight)
        let (inset, b, _) = try made(try BreakdownEditing.setInset(0.25, of: "quiet", in: try file).get())
        XCTAssertEqual(shot("quiet", in: inset)["inset"] as? Double, 0.25)
        XCTAssertEqual(b.shots[3].pip?.inset, 0.25)
        let (window, c, _) = try made(try BreakdownEditing.setWindow(.disc, of: "quiet", in: try file).get())
        XCTAssertEqual(shot("quiet", in: window)["window"] as? String, "disc")
        XCTAssertEqual(c.shots[3].pip, Breakdown.PiP(corner: .topRight, inset: 0.25, window: .disc))
        try made(try BreakdownEditing.setCorner(.bottomRight, of: "quiet", in: try file).get())
        try made(try BreakdownEditing.setInset(0.3, of: "quiet", in: try file).get())
        let (back, d, _) = try made(try BreakdownEditing.setWindow(.rect, of: "quiet", in: try file).get())
        for key in ["corner", "inset", "window"] { XCTAssertNil(shot("quiet", in: back)[key], key) }
        XCTAssertEqual(d.shots[3].pip, .standard)
        // Where `[breakdown]` gives a corner, the shot writes one only where it differs from that, and setting it
        // back to that takes it out.
        var given = try file
        try given.set("top-left", at: "breakdown.corner")
        try write(given.text)
        let (other, e, _) = try made(try BreakdownEditing.setCorner(.bottomRight, of: "quiet", in: try file).get())
        XCTAssertEqual(shot("quiet", in: other)["corner"] as? String, "bottom-right")
        XCTAssertEqual(e.shots[3].pip?.corner, .bottomRight)
        let (same, f, _) = try made(try BreakdownEditing.setCorner(.topLeft, of: "quiet", in: try file).get())
        XCTAssertNil(shot("quiet", in: same)["corner"])
        XCTAssertEqual(f.shots[3].pip?.corner, .topLeft)
        // The refusals: another kind, an inset out of range.
        XCTAssertEqual(message(BreakdownEditing.setCorner(.topLeft, of: "open", in: try file)), "Only a pip shot has a window")
        XCTAssertEqual(message(BreakdownEditing.setWindow(.disc, of: "numbers", in: try file)), "Only a pip shot has a window")
        XCTAssertEqual(message(BreakdownEditing.setInset(0.6, of: "quiet", in: try file)),
                       "A window's inset is its height as a share of the frame's, from 0.1 to 0.5")
        XCTAssertEqual(message(BreakdownEditing.setInset(0.3, of: "nowhere", in: try file)), "The file has no shot `nowhere`")
    }

    func testAnOverlaysScrimIsWrittenOnlyWhereItIsNotTheVideos() throws {
        // The example's video gives every overlay a scrim at 0.6; a lower third is one at 0.
        let (clear, a, step) = try made(try BreakdownEditing.setScrim(opacity: 0, of: "quiet", in: try file).get())
        XCTAssertEqual(step.name, "Shot Scrim")
        XCTAssertEqual((shot("quiet", in: clear)["scrim"] as? [String: Any])?["opacity"] as? Int, 0)
        XCTAssertEqual(a.shots[3].scrim?.opacity, 0)
        XCTAssertEqual(a.shots[3].scrim?.color, a.scrim.color, "the color is still the video's")
        let (half, b, _) = try made(try BreakdownEditing.setScrim(opacity: 0.35, of: "quiet", in: try file).get())
        XCTAssertEqual((shot("quiet", in: half)["scrim"] as? [String: Any])?["opacity"] as? Double, 0.35)
        XCTAssertEqual(b.shots[3].scrim?.opacity, 0.35)
        // Set back to the video's, the table is left with nothing and is taken out.
        let (back, c, _) = try made(try BreakdownEditing.setScrim(opacity: 0.6, of: "quiet", in: try file).get())
        XCTAssertNil(shot("quiet", in: back)["scrim"])
        XCTAssertEqual(c.shots[3].scrim?.opacity, 0.6)
        // A scrim with a color of its own keeps it.
        var colored = try file
        try colored.set(["color": "white", "opacity": 0.2], at: "shot.quiet.scrim")
        try write(colored.text)
        let (kept, _, _) = try made(try BreakdownEditing.setScrim(opacity: 0.6, of: "quiet", in: try file).get())
        XCTAssertEqual(shot("quiet", in: kept)["scrim"] as? [String: String], ["color": "white"])
        XCTAssertEqual(message(BreakdownEditing.setScrim(opacity: 0, of: "open", in: try file)), "Only an overlay shot has a scrim")
        XCTAssertEqual(message(BreakdownEditing.setScrim(opacity: 1.5, of: "quiet", in: try file)), "A scrim's opacity is a number from 0 to 1")
    }

    func testASplitTakesTheTopAndTheBottom() throws {
        let (top, a, _) = try made(try BreakdownEditing.setSide(.top, of: "numbers", in: try file).get())
        XCTAssertEqual(shot("numbers", in: top)["side"] as? String, "top")
        XCTAssertEqual(a.shots[2].side, .top)
        let (bottom, b, _) = try made(try BreakdownEditing.setSide(.bottom, of: "numbers", in: try file).get())
        XCTAssertEqual(shot("numbers", in: bottom)["side"] as? String, "bottom")
        XCTAssertEqual(b.shots[2].side, .bottom)
    }

    func testANoteIsSetAndCleared() throws {
        let (changed, after, step) = try made(try BreakdownEditing.setNote("  Waving hello  ", of: "hello", in: try file).get())
        XCTAssertEqual(step.name, "Shot Note")
        XCTAssertEqual(shot("hello", in: changed)["note"] as? String, "Waving hello")
        XCTAssertEqual(after.shots[1].note, "Waving hello")
        let (cleared, then, _) = try made(try BreakdownEditing.setNote("", of: "hello", in: try file).get())
        XCTAssertNil(shot("hello", in: cleared)["note"])
        XCTAssertNil(then.shots[1].note)
    }

    func testASideIsWrittenAndTakenOutAtTheVideos() throws {
        // `[breakdown]` writes no side, so every split is on the right unless it says otherwise.
        let (changed, after, _) = try made(try BreakdownEditing.setSide(.right, of: "numbers", in: try file).get())
        XCTAssertNil(shot("numbers", in: changed)["side"])
        XCTAssertEqual(after.shots[2].side, .right)
        let (back, then, _) = try made(try BreakdownEditing.setSide(.left, of: "numbers", in: try file).get())
        XCTAssertEqual(shot("numbers", in: back)["side"] as? String, "left")
        XCTAssertEqual(then.shots[2].side, .left)
        XCTAssertEqual(message(BreakdownEditing.setSide(.left, of: "hello", in: try file)), "Only a split shot has a side")
    }

    func testALengthIsSetOnAShotThatAddsTime() throws {
        let (changed, after, _) = try made(try BreakdownEditing.setLength(4.126, of: "open", in: try file).get())
        XCTAssertEqual(shot("open", in: changed)["length"] as? Double, 4.13)
        XCTAssertEqual(try XCTUnwrap(after.shots[0].given), 4.13, accuracy: 1e-9)
        XCTAssertEqual(after.shots[1].start, 4.13, accuracy: 1e-9)
        XCTAssertEqual(message(BreakdownEditing.setLength(0, of: "open", in: try file)), "A shot's length is seconds above 0")
        XCTAssertEqual(message(BreakdownEditing.setLength(2, of: "hello", in: try file)),
                       "`hello` runs from its words to the next shot's: drag its marker on the Score")
    }

    // MARK: names

    func testARenameLeavesAnotherShotsOwnThingOfTheName() throws {
        // `numbers` has a group `column` its texts are `in`; a shot named `column` too is another thing altogether.
        try made(try BreakdownEditing.rename("quiet", to: "column", in: try file).get().edit)
        let (changed, after, _) = try made(try BreakdownEditing.rename("column", to: "calm", in: try file).get().edit)
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "numbers", "calm", "back", "close"])
        XCTAssertTrue(changed.text.contains("[shot.numbers.group.column]"))
        for i in 0..<3 {
            XCTAssertEqual(changed.value(at: ShapeList(shot: "numbers").entry(i) + "in") as? String, "column", "the text stays in its shot's own group")
        }
        XCTAssertTrue(after.shots[2].holds && after.shots[3].holds)
    }

    func testARenameCarriesTheNameToEverythingThatReadsIt() throws {
        // A thing of another shot timed to the shot's marker, a formula that reads its length, and the scene's end.
        var written = try file
        try written.set(["at": "numbers+0.5"], at: "shot.quiet.shape[0].appear")
        try written.set(["opacity": "=shot_length('numbers') * 0 + 0.9"], at: "shot.quiet.shape[0].frame")
        try written.set(["opacity": "=shot_length('numbers') * 0 + 1"], at: "shot.numbers.shape[2].frame")
        try write(written.text)
        _ = try breakdown()

        let (edit, name) = try BreakdownEditing.rename("numbers", to: " figures ", in: try file).get()
        XCTAssertEqual(name, "figures")
        XCTAssertEqual(edit.name, "Rename Shot")
        let (changed, after, _) = try made(edit)
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "figures", "quiet", "back", "close"])
        for old in ["shot.numbers", "'numbers'", "numbers+"] {
            XCTAssertFalse(changed.text.contains(old), "no header, time or formula still says the old name")
        }
        XCTAssertTrue(changed.text.contains("[shot.figures]"))
        XCTAssertEqual(changed.text.components(separatedBy: "[[shot.figures.shape]]").count - 1, 3)
        XCTAssertTrue(changed.text.contains("[shot.figures.group.column]"))
        XCTAssertEqual((changed.value(at: "shot.quiet.shape[0].appear") as? [String: Any])?["at"] as? String, "figures+0.5")
        XCTAssertEqual(changed.value(at: "shot.quiet.shape[0].frame.opacity") as? String, "=shot_length('figures') * 0 + 0.9")
        XCTAssertEqual(changed.value(at: "shot.figures.shape[2].frame.opacity") as? String, "=shot_length('figures') * 0 + 1")
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "figures", "quiet", "back", "close"])
        XCTAssertTrue(after.shots[2].holds)
        XCTAssertEqual(changed.value(at: "scene.story.from") as? String, "figures", "the scene it opens still opens on it")
        XCTAssertEqual(after.scenes.map(\.shots), [0..<2, 2..<4, 4..<6])

        XCTAssertEqual(message(BreakdownEditing.rename("figures", to: "quiet", in: try file)), "There is a shot named `quiet` already")
        XCTAssertEqual(message(BreakdownEditing.rename("figures", to: "wrap", in: try file)), "There is a scene named `wrap`, and a shot is named apart from the scenes")
        XCTAssertEqual(message(BreakdownEditing.rename("figures", to: "cut", in: try file)), "`cut` is a shot's end inside it: name the shot otherwise")
        XCTAssertEqual(message(BreakdownEditing.rename("figures", to: "forty", in: try file)),
                       "There is a marker named `forty` already, and a shot's start is a marker of its name")
        XCTAssertEqual(message(BreakdownEditing.rename("figures", to: "two words", in: try file)), "A shot's name is letters, digits, `_` and `-`")
        XCTAssertEqual(message(BreakdownEditing.rename("figures", to: " ", in: try file)), "A shot needs a name")
        XCTAssertNil(BreakdownEditing.refusal(ofName: "figures", in: try file, renaming: "figures"))
        XCTAssertNil(BreakdownEditing.refusal(ofName: "take-2_b", in: try file))
    }

    // MARK: adding and removing

    /// `script` names no shot, since `#script` in a prompt names the script; a new shot is never given it.
    func testScriptIsNoShotsName() throws {
        XCTAssertEqual(message(BreakdownEditing.rename("numbers", to: "script", in: try file)), "`script` names the script.")
        XCTAssertNotNil(BreakdownEditing.refusal(ofName: "script", in: try file))
        XCTAssertNil(BreakdownEditing.refusal(ofName: "scripts", in: try file))
        XCTAssertTrue(BreakdownEditing.freshName(in: try file).hasPrefix("shot"))
    }

    func testAShotIsAddedAfterAShotAndAfterTheLast() throws {
        let (edit, name) = try BreakdownEditing.add(after: "hello", hasWords: true, in: try file).get()
        XCTAssertEqual(name, "shot1")
        let (changed, after, step) = try made(edit)
        XCTAssertEqual(step.name, "Add Shot")
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "shot1", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(shot("shot1", in: changed)["kind"] as? String, "camera")
        XCTAssertEqual(shot("shot1", in: changed)["length"] as? Int, 3)
        XCTAssertEqual(after.shots[2].given, 3)
        XCTAssertFalse(after.shots[2].holds)
        XCTAssertEqual(after.gaps.count, 3)
        // With no shot chosen it follows the last, under the next free name.
        let (second, last) = try BreakdownEditing.add(after: nil, hasWords: true, in: try file).get()
        XCTAssertEqual(last, "shot2")
        let (more, then, _) = try made(second)
        XCTAssertEqual(more.keys(at: "shot")?.last, "shot2")
        XCTAssertEqual(then.shots.count, 8)
        XCTAssertEqual(message(BreakdownEditing.add(after: "nowhere", hasWords: true, in: try file)), "The file has no shot `nowhere`")
    }

    func testTheFirstShotOfAFileWithNoneRunsToTheWordsEndOrAddsItsOwnTime() throws {
        // Words and no shots: the shot runs to the words' end and says no length.
        try write("size = [1080, 1920]\nfps = 30\n\n[narration]\nscript = \"breakdown.txt\"\nrate = 150\n")
        XCTAssertNil(try loadDrawing(scene: scene).breakdown)
        let (edit, name) = try BreakdownEditing.add(after: nil, hasWords: true, in: try file).get()
        let (changed, after, _) = try made(edit)
        XCTAssertEqual(name, "shot1")
        XCTAssertEqual(shot("shot1", in: changed)["kind"] as? String, "camera")
        XCTAssertNil(shot("shot1", in: changed)["length"])
        XCTAssertEqual(after.shots.count, 1)
        XCTAssertNil(after.shots[0].given)
        XCTAssertGreaterThan(after.shots[0].end, 30)

        // No words, no shots and no `end`: three seconds of its own, and a scene where there is no camera.
        try FileManager.default.removeItem(at: FolderExport.wordsFile(for: scene))
        try write("size = [1080, 1920]\nfps = 30\n\n[breakdown]\nshoot = \"voice-over\"\n")
        let (silent, _) = try BreakdownEditing.add(after: nil, hasWords: false, in: try file).get()
        let (bare, alone, _) = try made(silent)
        XCTAssertEqual(shot("shot1", in: bare)["kind"] as? String, "full")
        XCTAssertEqual(shot("shot1", in: bare)["length"] as? Int, 3)
        XCTAssertEqual(alone.shots.map(\.length), [3])

        // An `end` and no words: the shot runs to it.
        try write("size = [1080, 1920]\nfps = 30\nend = 5\n")
        let (ended, _) = try BreakdownEditing.add(after: nil, hasWords: false, in: try file).get()
        let (toEnd, whole, _) = try made(ended)
        XCTAssertNil(shot("shot1", in: toEnd)["length"])
        XCTAssertEqual(whole.shots.map(\.end), [5])
    }

    func testRemovingAShotTakesItsSectionAndTheNewFirstShotGivesUpItsCue() throws {
        XCTAssertEqual(BreakdownEditing.question(removing: ["numbers"], in: try file), "Remove “numbers” and the 3 sprites in it?")
        XCTAssertEqual(BreakdownEditing.question(removing: ["quiet"], in: try file), "Remove “quiet” and the sprite in it?")
        XCTAssertEqual(BreakdownEditing.question(removing: ["open", "numbers"], in: try file), "Remove 2 shots and the 5 sprites in them?")
        XCTAssertNil(BreakdownEditing.question(removing: ["hello", "back"], in: try file))

        // A middle shot: the one before it runs on to the next.
        let before = try breakdown()
        let (changed, after, step) = try made(try BreakdownEditing.remove(["numbers"], in: try file).get())
        XCTAssertEqual(step.name, "Remove Shot")
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "quiet", "back", "close"])
        XCTAssertFalse(changed.text.contains("shot.numbers"))
        XCTAssertEqual(after.shots[1].end, before.shots[3].start, accuracy: 1e-9)
        XCTAssertEqual(changed.value(at: "scene.story.from") as? String, "quiet", "its scene opens on the next shot")
        XCTAssertEqual(after.scenes.map(\.shots), [0..<2, 2..<3, 3..<5])

        // The first: `hello` is first now and starts at 0, so its cue goes.
        let (first, then, _) = try made(try BreakdownEditing.remove(["open"], in: try file).get())
        XCTAssertEqual(first.keys(at: "shot"), ["hello", "quiet", "back", "close"])
        XCTAssertNil(shot("hello", in: first)["cue"])
        XCTAssertEqual(shot("hello", in: first)["note"] as? String, "Hello to camera")
        XCTAssertEqual(then.shots[0].start, 0)
        XCTAssertFalse(then.shots[0].cued)
        XCTAssertEqual(then.gaps.count, 1, "the title's time went with it")
        XCTAssertEqual(first.value(at: "scene.opening.from") as? String, "hello")

        // Several at once are one step.
        let (two, last, both) = try made(try BreakdownEditing.remove(["quiet", "back"], in: try file).get())
        XCTAssertEqual(both.name, "Remove Shots")
        XCTAssertEqual(two.keys(at: "shot"), ["hello", "close"])
        XCTAssertEqual(last.shots.count, 2)
        // `story` had only `quiet` left, so it goes; `wrap` opened on `back` and opens on `close` now.
        XCTAssertEqual(last.scenes.map(\.name), ["opening", "wrap"])
        XCTAssertEqual(two.value(at: "scene.wrap.from") as? String, "close")
        XCTAssertNil(two.value(at: "scene.story"))
        XCTAssertEqual(message(BreakdownEditing.remove(["nowhere"], in: try file)), "The file has no shot `nowhere`")
    }

    // MARK: splitting

    func testASplitWritesANewShotCuedOnThePlayheadsWord() throws {
        let lane = try lane()
        let before = try breakdown()
        let numbers = before.shots[2]
        let inside = lane.words.indices.filter { lane.words[$0].start >= numbers.start - 1e-9 && lane.words[$0].start < numbers.end - 1e-9 }
        XCTAssertGreaterThan(inside.count, 6)
        // The playhead a little before the shot's fifth word: that word starts the new shot.
        let target = inside[4]
        let word = try BreakdownEditing.word(at: lane.words[target].start - 0.05, in: numbers, lane: lane).get()
        XCTAssertEqual(word, target)
        XCTAssertEqual(try BreakdownEditing.word(at: lane.words[target].start, in: numbers, lane: lane).get(), target)

        let (edit, name) = try BreakdownEditing.split("numbers", atWord: word, lane: lane, in: try file).get()
        XCTAssertEqual(name, "shot1")
        let (changed, after, step) = try made(edit)
        XCTAssertEqual(step.name, "Split Shot")
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "numbers", "shot1", "quiet", "back", "close"])
        let quote = try XCTUnwrap(lane.quote(of: target))
        XCTAssertEqual(shot("shot1", in: changed)["kind"] as? String, "split")
        XCTAssertEqual(shot("shot1", in: changed)["cue"] as? String, quote.cue)
        XCTAssertEqual(shot("shot1", in: changed)["on"] as? String, quote.on)
        XCTAssertNil(shot("shot1", in: changed)["shape"])
        // The new shot starts on the word and runs to where the split one ended; the things stay in the first half.
        XCTAssertEqual(after.shots[3].start, lane.words[target].start, accuracy: 1e-9)
        XCTAssertEqual(after.shots[3].end, numbers.end, accuracy: 1e-9)
        XCTAssertEqual(after.shots[2].end, lane.words[target].start, accuracy: 1e-9)
        XCTAssertTrue(after.shots[2].holds)
        XCTAssertFalse(after.shots[3].holds)
        XCTAssertEqual(BreakdownList.rows(of: after)[3].stage, .proposed)

        // On the shot's first word, past its last, in a shot with no words and in a scene with none.
        XCTAssertEqual(message(BreakdownEditing.word(at: numbers.start, in: numbers, lane: lane)),
                       "`numbers` starts on that word: move the playhead later in the shot")
        XCTAssertEqual(message(BreakdownEditing.word(at: lane.words[inside.last!].start + 0.05, in: numbers, lane: lane)),
                       "No word of `numbers` starts at or after the playhead")
        XCTAssertEqual(message(BreakdownEditing.word(at: 1, in: before.shots[0], lane: lane)), "No word of `open` starts at or after the playhead")
        XCTAssertEqual(message(BreakdownEditing.word(at: 1, in: numbers, lane: nil)),
                       "A shot is split at a word of the Sound channel, and this movie has no words yet")
    }

    // MARK: moving

    func testMovingExchangesTwoNeighborsAndLeavesTheStartsWhereTheyStand() throws {
        let before = try breakdown()
        let (changed, after, step) = try made(try BreakdownEditing.move(["quiet"], by: -1, in: try file).get())
        XCTAssertEqual(step.name, "Move Shot Up")
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "quiet", "numbers", "back", "close"])
        // The two places keep their starts; the names, kinds, notes and things changed places.
        XCTAssertEqual(after.shots.map(\.start), before.shots.map(\.start))
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "quiet", "numbers", "back", "close"])
        XCTAssertEqual(after.shots[2].kind, .overlay)
        XCTAssertEqual(after.shots[3].kind, .split)
        XCTAssertEqual(shot("quiet", in: changed)["cue"] as? String, "three numbers tell")
        XCTAssertEqual(shot("numbers", in: changed)["cue"] as? String, "a thought worth stopping")
        XCTAssertEqual(shot("numbers", in: changed)["side"] as? String, "left")
        XCTAssertEqual((shot("numbers", in: changed)["shape"] as? [Any])?.count, 3)
        XCTAssertEqual((shot("quiet", in: changed)["shape"] as? [Any])?.count, 1)
        // And back down again restores the file.
        let (back, _, down) = try made(try BreakdownEditing.move(["quiet"], by: 1, in: try file).get())
        XCTAssertEqual(down.name, "Move Shot Down")
        XCTAssertEqual(back.keys(at: "shot"), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(try breakdown().shots.map(\.start), before.shots.map(\.start))
        XCTAssertEqual(shot("quiet", in: back)["cue"] as? String, "a thought worth stopping")
    }

    func testMovingAShotToTheFirstPlaceGivesItTheFirstShotsStart() throws {
        let before = try breakdown()
        let (changed, after, _) = try made(try BreakdownEditing.move(["hello"], by: -1, in: try file).get())
        XCTAssertEqual(changed.keys(at: "shot"), ["hello", "open", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(shot("hello", in: changed)["length"] as? Double, 2.5)
        XCTAssertNil(shot("hello", in: changed)["cue"])
        XCTAssertEqual(shot("open", in: changed)["cue"] as? String, "Every video starts")
        XCTAssertNil(shot("open", in: changed)["length"])
        XCTAssertEqual(after.shots.map(\.start), before.shots.map(\.start))
        XCTAssertEqual(after.shots[0].kind, .camera)
        XCTAssertEqual(after.shots[1].kind, .scene)
        XCTAssertTrue(after.shots[1].holds)

        // The ends of the list do not move past them, and a run of shots moves together.
        XCTAssertEqual(message(BreakdownEditing.move(["hello"], by: -1, in: try file)), "The first shot cannot move up")
        XCTAssertEqual(message(BreakdownEditing.move(["close"], by: 1, in: try file)), "The last shot cannot move down")
        XCTAssertFalse(BreakdownEditing.canMove(["hello", "numbers"], by: -1, in: try file))
        XCTAssertTrue(BreakdownEditing.canMove(["open", "numbers"], by: -1, in: try file))
        XCTAssertFalse(BreakdownEditing.canMove([], by: 1, in: try file))
        let (run, then, _) = try made(try BreakdownEditing.move(["numbers", "quiet"], by: 1, in: try file).get())
        XCTAssertEqual(run.keys(at: "shot"), ["hello", "open", "back", "numbers", "quiet", "close"])
        XCTAssertEqual(then.shots.dropLast().map(\.start), before.shots.dropLast().map(\.start))
    }

    func testADropTakesAShotAcrossSeveralPlacesInOneStep() throws {
        let before = try breakdown()
        let (changed, after, step) = try made(try BreakdownEditing.move("numbers", to: 5, in: try file).get())
        XCTAssertEqual(step.name, "Move Shot")
        XCTAssertEqual(changed.keys(at: "shot"), ["open", "hello", "quiet", "back", "close", "numbers"])
        // Every place keeps its start, as Move Shot Down taken three times would leave it.
        XCTAssertEqual(after.shots.map(\.start), before.shots.map(\.start))
        XCTAssertEqual(after.shots[5].kind, .split)
        XCTAssertEqual(shot("numbers", in: changed)["length"] as? Int, 3)
        // And back to its place.
        let (back, _, _) = try made(try BreakdownEditing.move("numbers", to: 2, in: try file).get())
        XCTAssertEqual(back.keys(at: "shot"), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(try breakdown().shots.map(\.start), before.shots.map(\.start))
        XCTAssertEqual(message(BreakdownEditing.move("numbers", to: 2, in: try file)), "`numbers` stands there already")
        XCTAssertEqual(message(BreakdownEditing.move("gone", to: 2, in: try file)), "The file has no shot `gone`")
    }

    // MARK: the board frame

    private func board(_ name: String) throws -> Storyboard.Board {
        try XCTUnwrap(try XCTUnwrap(try loadDrawing(scene: scene).storyboard).boards.first { $0.name == name })
    }

    func testABoardFrameIsSetAtSecondsAtAMarkerAndTakenOut() throws {
        let worked = try board("numbers")
        XCTAssertEqual(worked.pin, .worked)

        // Seconds in the shot's own time, one undo step back to the file as it was.
        let (seconds, _, set) = try made(try BreakdownEditing.setBoard(.seconds(1.25), of: "numbers", in: try file).get())
        XCTAssertEqual(set.name, "Set Board Frame")
        XCTAssertEqual(shot("numbers", in: seconds)["board"] as? Double, 1.25)
        var pinned = try board("numbers")
        XCTAssertEqual(pinned.pin, .pinned)
        XCTAssertEqual(try XCTUnwrap(pinned.ownTime), 1.25, accuracy: 0.5 / 30 + 1e-9)

        // A marker's name, over the seconds: the board stands on the marker.
        let (marker, _, _) = try made(try BreakdownEditing.setBoard(.marker("forty"), of: "numbers", in: try file).get())
        XCTAssertEqual(shot("numbers", in: marker)["board"] as? String, "forty")
        pinned = try board("numbers")
        XCTAssertEqual(pinned.pin, .pinned)
        let forty = try XCTUnwrap(pinned.markers.first { $0.name == "forty" })
        XCTAssertEqual(try XCTUnwrap(pinned.ownTime), forty.time, accuracy: 1 / 30.0)

        // Taken out, the default comes back; taking it out again is refused.
        let (removed, _, remove) = try made(try BreakdownEditing.setBoard(nil, of: "numbers", in: try file).get())
        XCTAssertEqual(remove.name, "Remove Board Frame")
        XCTAssertNil(shot("numbers", in: removed)["board"])
        XCTAssertEqual(try board("numbers"), worked)
        XCTAssertEqual(message(BreakdownEditing.setBoard(nil, of: "numbers", in: try file)), "`numbers` shows the frame Liven chooses already")

        // A camera shot's board is its card, and a time before the shot's start is none.
        XCTAssertEqual(message(BreakdownEditing.setBoard(.seconds(1), of: "hello", in: try file)),
                       "`hello` is a camera shot, whose board is its card: it has no frame to set")
        XCTAssertEqual(message(BreakdownEditing.setBoard(.seconds(-1), of: "numbers", in: try file)),
                       "A board frame is seconds in the shot's own time, from 0")
        XCTAssertEqual(message(BreakdownEditing.setBoard(.seconds(1), of: "gone", in: try file)), "The file has no shot `gone`")
    }

    func testABoardFrameTravelsWithItsShotThroughAMoveAndARename() throws {
        try made(try BreakdownEditing.setBoard(.marker("six"), of: "numbers", in: try file).get())
        let (renamed, _, _) = try made(try BreakdownEditing.rename("numbers", to: "digits", in: try file).get().edit)
        XCTAssertEqual(shot("digits", in: renamed)["board"] as? String, "six")
        XCTAssertEqual(try board("digits").pin, .pinned)
        // Moved, the key goes with the shot's table and not with the place, which keeps only its start.
        let (moved, _, _) = try made(try BreakdownEditing.move(["digits"], by: 1, in: try file).get())
        XCTAssertEqual(shot("digits", in: moved)["board"] as? String, "six")
        XCTAssertNil(shot("quiet", in: moved)["board"])
    }

    func testASplitKeepsABoardFrameWithTheHalfItShows() throws {
        let lane = try lane()
        let numbers = try breakdown().shots[2]
        let inside = lane.words.indices.filter { lane.words[$0].start >= numbers.start - 1e-9 && lane.words[$0].start < numbers.end - 1e-9 }

        // Before the cut, the board stays with the first half as written.
        try made(try BreakdownEditing.setBoard(.seconds(0.5), of: "numbers", in: try file).get())
        let (kept, _, _) = try made(try BreakdownEditing.split("numbers", atWord: inside[4], lane: lane, start: numbers.start, in: try file).get().edit)
        XCTAssertEqual(shot("numbers", in: kept)["board"] as? Double, 0.5)
        XCTAssertNil(shot("shot1", in: kept)["board"])
        XCTAssertEqual(try board("numbers").pin, .pinned)
    }

    func testASplitCarriesABoardFramePastTheCutToTheNewShot() throws {
        let lane = try lane()
        let numbers = try breakdown().shots[2]
        let inside = lane.words.indices.filter { lane.words[$0].start >= numbers.start - 1e-9 && lane.words[$0].start < numbers.end - 1e-9 }
        let cut = lane.words[inside[4]].start - numbers.start
        let past = ((cut + 0.5) * 100).rounded(.down) / 100

        // Past the cut, the board goes with the second half, in its own time, and the scene still reads.
        try made(try BreakdownEditing.setBoard(.seconds(past), of: "numbers", in: try file).get())
        let (carried, after, _) = try made(try BreakdownEditing.split("numbers", atWord: inside[4], lane: lane, start: numbers.start, in: try file).get().edit)
        XCTAssertNil(shot("numbers", in: carried)["board"])
        XCTAssertEqual(try XCTUnwrap(Placing.number(shot("shot1", in: carried)["board"])), past - cut, accuracy: 0.006)
        XCTAssertEqual(after.shots[3].name, "shot1")
        XCTAssertEqual(try board("shot1").pin, .pinned)
        XCTAssertEqual(try board("numbers").pin, .worked)
    }
}
