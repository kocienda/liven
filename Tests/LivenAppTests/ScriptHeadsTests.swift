import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The shots' heads in the Script: one a shot, at its first word, and a shot with no words before the next one's;
/// and New Shot and a head's drop, turned from a character of the script into a word of the narration.
final class ScriptHeadsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("script-heads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("shots.liven")
        for name in ["shots.liven", "shots.txt", "shots.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var text: String { get throws { try String(contentsOf: folder.appendingPathComponent("shots.txt"), encoding: .utf8) } }
    private var file: SceneFile { get throws { try SceneFile(contentsOf: scene) } }
    private func shots() throws -> Shots { try XCTUnwrap(try loadDrawing(scene: scene).shots) }

    private func place() throws -> ScriptPlace {
        ScriptPlace(places: Narration.scriptPlaces(script: try text), words: Transcribing.present(at: FolderExport.wordsFile(for: scene)),
                    shots: try shots())
    }

    private func heads() throws -> [ScriptHeads.Head] {
        let shots = try shots()
        return ScriptHeads.heads(shots: shots, rows: ShotRows.rows(of: shots), place: try place(),
                                 textLength: (try text as NSString).length)
    }

    func testOneHeadPerShotAtItsFirstWord() throws {
        let shots = try shots()
        let heads = try heads()
        XCTAssertEqual(heads.map(\.row.name), shots.shots.map(\.name))
        let script = try text as NSString
        for (shot, head) in zip(shots.shots, heads) where shot.cued {
            // The cue's first word, as the script writes it, at the head's place.
            let cue = try XCTUnwrap((file.value(at: SceneFile.Address([.key("shot"), .key(shot.name), .key("cue")])) as? String))
            let first = try XCTUnwrap(cue.split(separator: " ").first.map(String.init))
            let word = script.substring(with: NSRange(location: head.location, length: (first as NSString).length))
            XCTAssertEqual(Narration.comparable(word), Narration.comparable(first), shot.name)
            XCTAssertFalse(head.beforeNext)
        }
    }

    func testAddedTimeShotStandsBeforeTheNextHead() throws {
        let heads = try heads()
        let title = try XCTUnwrap(heads.first)
        XCTAssertNotNil(title.row.given)
        XCTAssertTrue(title.beforeNext)
        XCTAssertEqual(title.location, 0)
        XCTAssertEqual(heads[1].location, 0)
        let end = try XCTUnwrap(heads.last)
        XCTAssertNotNil(end.row.given)
        XCTAssertTrue(end.beforeNext)
        XCTAssertEqual(end.location, (try text as NSString).length)
    }

    func testSectionsTileTheScript() throws {
        let heads = try heads()
        let length = (try text as NSString).length
        let sections = heads.compactMap(\.section)
        XCTAssertFalse(sections.isEmpty)
        // From the top of the text to its end, each section starting where the one before ends.
        XCTAssertEqual(sections.first?.location, 0)
        XCTAssertEqual(sections.last.map(NSMaxRange), length)
        for (a, b) in zip(sections, sections.dropFirst()) { XCTAssertEqual(NSMaxRange(a), b.location) }
        // A section runs past its last word to the next shot's first, and holds its words.
        for head in heads {
            guard let section = head.section, let stretch = head.stretch else {
                XCTAssertNil(head.section, head.row.name)
                continue
            }
            XCTAssertEqual(NSUnionRange(section, stretch), section, head.row.name)
            XCTAssertEqual(head.standsAt, section.location)
        }
        // A shot with no words stands where the next section starts.
        let title = try XCTUnwrap(heads.first)
        XCTAssertNil(title.section)
        XCTAssertEqual(title.standsAt, heads[1].standsAt)
    }

    /// Each scene stands over its first shot's head with its name and note, and its bracket runs beside every
    /// section of its shots; the example's three scenes tile the script as their sections do.
    func testScenesStandOverTheirFirstShotAndBracketTheirSections() throws {
        let heads = try heads()
        let scenes = ScriptHeads.scenes(of: try shots(), heads: heads)
        XCTAssertEqual(scenes.map(\.name), ["opening", "story", "wrap"])
        XCTAssertEqual(scenes.map(\.firstShot), ["open", "numbers", "back"])
        XCTAssertEqual(scenes.map(\.note), ["The title, then hello", "The numbers and a thought", "Back to camera and the end card"])
        // The band stands where its first shot's head does: the title, with no words, at the top of the text.
        for scene in scenes {
            XCTAssertEqual(scene.standsAt, try XCTUnwrap(heads.first { $0.row.name == scene.firstShot }).standsAt, scene.name)
        }
        XCTAssertEqual(scenes[0].standsAt, 0)
        // The brackets run from the top of the text to its end, each starting where the one before ends, and each
        // holds the sections of its own shots and no other's.
        let ranges = try scenes.map { try XCTUnwrap($0.range, $0.name) }
        XCTAssertEqual(ranges.first?.location, 0)
        XCTAssertEqual(ranges.last.map(NSMaxRange), (try text as NSString).length)
        for (a, b) in zip(ranges, ranges.dropFirst()) { XCTAssertEqual(NSMaxRange(a), b.location) }
        let story = try XCTUnwrap(heads.first { $0.row.name == "numbers" }?.section)
        XCTAssertEqual(NSUnionRange(ranges[1], story), ranges[1])
        XCTAssertEqual(NSIntersectionRange(ranges[0], story).length, 0)
    }

    /// Shots before the first scene, and a movie that writes no scenes, stand under no bracket and no band.
    func testShotsBeforeTheFirstSceneHaveNone() throws {
        var file = try file
        try file.removeTable(at: SceneFile.Address([.key("scene"), .key("opening")]))
        try file.save()
        let laid = try heads()
        let scenes = ScriptHeads.scenes(of: try shots(), heads: laid)
        XCTAssertEqual(scenes.map(\.name), ["story", "wrap"])
        let hello = try XCTUnwrap(laid.first { $0.row.name == "hello" }?.section)
        XCTAssertFalse(scenes.contains { $0.range.map { NSIntersectionRange($0, hello).length > 0 } ?? false })
        for name in ["story", "wrap"] { try file.removeTable(at: SceneFile.Address([.key("scene"), .key(name)])) }
        try file.save()
        XCTAssertEqual(ScriptHeads.scenes(of: try shots(), heads: try heads()), [])
    }

    func testNewShotCuesTheCaretsWord() throws {
        let place = try place()
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        // The caret in the middle of "camera" in "You read it to camera".
        let script = try text as NSString
        let camera = script.range(of: "camera")
        let caret = camera.location + 3
        let word = try XCTUnwrap(ScriptHeads.narrationWord(atCharacter: caret, place: place))
        let holder = try XCTUnwrap(ScriptHeads.shot(holding: word, in: try shots()))
        guard case .success(let split) = ScriptHeads.split(atCharacter: caret, place: place, lane: lane, in: try file) else {
            return XCTFail("the split was refused")
        }
        guard case .saved = Editing.perform(split.edit, on: try file) else { return XCTFail("the split was not saved") }
        let after = try shots()
        let made = try XCTUnwrap(after.shots.first { $0.name == split.name })
        XCTAssertEqual(made.words?.first, word)
        let k = try XCTUnwrap(after.shots.firstIndex { $0.name == split.name })
        XCTAssertEqual(after.shots[k - 1].name, holder.name)
        // The new head stands at the caret's word.
        let heads = ScriptHeads.heads(shots: after, rows: ShotRows.rows(of: after),
                                      place: ScriptPlace(places: place.places, words: place.narration, shots: after),
                                      textLength: script.length)
        XCTAssertEqual(heads.first { $0.row.name == split.name }?.location, camera.location)
    }

    /// New Silent Shot at a caret, saved; answers its name and the shots after.
    private func silent(atCharacter caret: Int) throws -> (name: String, file: SceneFile, after: Shots) {
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        let made = try ScriptHeads.newSilentShot(atCharacter: caret, place: try place(), lane: lane, in: try file).get()
        XCTAssertEqual(made.edit.name, "New Silent Shot")
        guard case .saved(let saved, _) = Editing.perform(made.edit, on: try file) else { throw CancellationError() }
        return (made.name, saved, try shots())
    }

    private func table(_ shot: String, in file: SceneFile) -> [String: Any] {
        (file.value(at: ShotsEditing.address(shot)) as? [String: Any]) ?? [:]
    }

    func testNewSilentShotBetweenTwoShotsFollowsTheFirstsLastWord() throws {
        let before = try shots()
        let three = (try text as NSString).range(of: "three numbers")
        let made = try silent(atCharacter: three.location)
        XCTAssertEqual(made.file.keys(at: "shot"), ["open", "hello", made.name, "numbers", "quiet", "back", "close"])
        XCTAssertEqual(table(made.name, in: made.file)["edge"] as? String, "end")
        XCTAssertEqual(table(made.name, in: made.file)["kind"] as? String, "graphic")
        let shot = made.after.shots[2]
        XCTAssertTrue(shot.silent)
        XCTAssertEqual(shot.pauseAfter, before.shots[1].words.map { $0.upperBound - 1 })
        XCTAssertEqual(made.after.shots[3].words, before.shots[2].words)
    }

    func testNewSilentShotInsideAShotSplitsItAroundThePause() throws {
        let before = try shots()
        let script = try text as NSString
        let camera = script.range(of: "camera")
        let place = try place()
        let word = try XCTUnwrap(ScriptHeads.narrationWord(atCharacter: camera.location + 2, place: place))
        let made = try silent(atCharacter: camera.location + 2)
        let order = try XCTUnwrap(made.file.keys(at: "shot"))
        XCTAssertEqual(order.count, 8)
        XCTAssertEqual(Array(order.prefix(3)), ["open", "hello", made.name])
        let second = order[3]
        // The second half: hello's kind, cued on the caret's word; the silent shot between, after the word before.
        XCTAssertEqual(table(second, in: made.file)["kind"] as? String, "camera")
        XCTAssertNil(table(second, in: made.file)["edge"])
        let halves = made.after.shots
        XCTAssertEqual(halves[1].words?.upperBound, word)
        XCTAssertTrue(halves[2].silent)
        XCTAssertEqual(halves[2].pauseAfter, word - 1)
        XCTAssertEqual(halves[3].words?.first, word)
        XCTAssertEqual(halves[3].words?.upperBound, before.shots[1].words?.upperBound)
    }

    func testNewSilentShotBeforeTheFirstWordIsRefused() throws {
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        guard case .failure(let refusal) = ScriptHeads.newSilentShot(atCharacter: 0, place: try place(), lane: lane, in: try file) else {
            return XCTFail("a silent shot before the first word was made")
        }
        XCTAssertEqual(refusal.message, "A silent shot stands after a word: put the caret after the first")
    }

    // MARK: a silent shot's head

    func testASilentShotStandsAsASectionOfItsOwnBeforeTheNextShot() throws {
        let made = try silent(atCharacter: (try text as NSString).range(of: "three numbers").location)
        let heads = try heads()
        let i = try XCTUnwrap(heads.firstIndex { $0.row.name == made.name })
        let head = heads[i], next = heads[i + 1]
        XCTAssertTrue(head.silent)
        XCTAssertFalse(head.beforeNext)
        XCTAssertTrue(head.row.silent)
        XCTAssertNotNil(head.row.given)
        XCTAssertNil(head.stretch)
        // Between hello's section and numbers', holding no text.
        XCTAssertEqual(next.row.name, "numbers")
        XCTAssertEqual(head.location, next.location)
        XCTAssertEqual(head.section, NSRange(location: next.standsAt, length: 0))
        XCTAssertEqual(heads[i - 1].section.map(NSMaxRange), next.standsAt)
        // A plain `length` shot keeps its head at its place.
        XCTAssertTrue(heads[0].beforeNext)
        XCTAssertFalse(heads[0].silent)
        XCTAssertTrue(try XCTUnwrap(heads.last).beforeNext)
    }

    /// A silent shot after `hello`, before "three numbers", saved; answers its name.
    private func silentAfterHello() throws -> String {
        try silent(atCharacter: (try text as NSString).range(of: "three numbers").location).name
    }

    private func narrationWord(_ phrase: String) throws -> Int {
        try XCTUnwrap(ScriptHeads.narrationWord(atCharacter: (try text as NSString).range(of: phrase).location, place: try place()))
    }

    func testASilentShotDroppedOnAShotsFirstWordStandsInThePauseBeforeIt() throws {
        let name = try silentAfterHello()
        let back = try narrationWord("Back to camera")
        XCTAssertTrue(try change(name, on: "Back to camera").isEmpty)
        let edit = try dropResult(name, on: "Back to camera").get()
        XCTAssertEqual(edit.name, "Move Shot")
        guard case .saved = Editing.perform(edit, on: try file) else { throw NotSaved() }
        XCTAssertEqual(try file.keys(at: "shot"), ["open", "hello", "numbers", "quiet", name, "back", "close"])
        let table = table(name, in: try file)
        XCTAssertEqual(table["edge"] as? String, "end")
        XCTAssertEqual(Placing.number(table["length"]), 3)
        let after = try shots()
        let shot = try XCTUnwrap(after.shots.first { $0.name == name })
        XCTAssertTrue(shot.silent)
        XCTAssertEqual(shot.pauseAfter, back - 1)
        XCTAssertEqual(after.shots.first { $0.name == "back" }?.words?.first, back)
    }

    func testASilentShotDroppedInsideAShotSplitsItAroundThePause() throws {
        let name = try silentAfterHello()
        let forty = try narrationWord("forty seconds")
        let edit = try dropResult(name, on: "forty seconds").get()
        guard case .saved = Editing.perform(edit, on: try file) else { throw NotSaved() }
        let order = try XCTUnwrap(try file.keys(at: "shot"))
        XCTAssertEqual(order.count, 8)
        XCTAssertEqual(Array(order.prefix(4)), ["open", "hello", "numbers", name])
        let after = try shots()
        XCTAssertEqual(after.shots[2].words?.upperBound, forty)
        XCTAssertEqual(after.shots[3].pauseAfter, forty - 1)
        XCTAssertEqual(after.shots[4].words?.first, forty)
        XCTAssertEqual(after.shots[4].kind, .split)
    }

    func testASilentShotsDropIsRefusedOnItsOwnPauseTheFirstWordAndAnotherSilentShots() throws {
        let name = try silentAfterHello()
        let refusal = { (phrase: String) throws -> String? in
            guard case .failure(let refusal) = try self.dropResult(name, on: phrase) else { return nil }
            return refusal.message
        }
        XCTAssertEqual(try refusal("three numbers"), "`\(name)` stands before that word already")
        XCTAssertEqual(try refusal("Every video"), "A silent shot stands after a word: drop it after the first")
        let other = try silent(atCharacter: (try text as NSString).range(of: "Back to camera").location).name
        XCTAssertEqual(try refusal("Back to camera"), "The silent shot `\(other)` stands after `quiet` already: set its length")
    }

    func testNewShotOnAShotsFirstWordIsRefused() throws {
        let place = try place()
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        let heads = try heads()
        let cued = try XCTUnwrap(heads.first { !$0.beforeNext })
        guard case .failure = ScriptHeads.split(atCharacter: cued.location, place: place, lane: lane, in: try file) else {
            return XCTFail("a split on a shot's first word was made")
        }
    }

    // MARK: a shot from a selection

    private struct NotSaved: Error {}

    /// New Shot over the script's characters from `from` through `to`, saved; answers the carved shot's name and the
    /// shots after.
    private func carve(from: String, through to: String) throws -> (name: String, after: Shots) {
        let script = try text as NSString
        let start = script.range(of: from).location
        let end = NSMaxRange(script.range(of: to, range: NSRange(location: start, length: script.length - start)))
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        let before = try String(contentsOf: scene, encoding: .utf8)
        let made = try ScriptHeads.newShot(over: NSRange(location: start, length: end - start), place: try place(), lane: lane,
                                           hasWords: true, in: try file).get()
        guard case .saved(_, let step) = Editing.perform(made.edit, on: try file) else { throw NotSaved() }
        // One undo step takes every cut out.
        XCTAssertEqual(step.before, before)
        XCTAssertEqual(step.name, NewShot.title)
        return (made.name, try shots())
    }

    /// The shot of `after` whose first word is the script's `word`, as the narration has it.
    private func shot(startingOn word: String, in after: Shots) throws -> Shots.Shot? {
        let place = try place()
        let at = (try text as NSString).range(of: word).location
        let w = try XCTUnwrap(ScriptHeads.narrationWord(atCharacter: at, place: place))
        return after.shots.first { $0.words?.first == w }
    }

    func testASelectionInsideACameraShotIsCarvedAsFullWithACameraTail() throws {
        let (name, after) = try carve(from: "You read it", through: "to camera")
        let carved = try XCTUnwrap(after.shots.first { $0.name == name })
        XCTAssertEqual(carved.kind, .graphic)
        XCTAssertEqual(try shot(startingOn: "You read it", in: after)?.name, name)
        let tail = try XCTUnwrap(try shot(startingOn: "and in it", in: after))
        XCTAssertEqual(tail.kind, .camera)
        let names = after.shots.map(\.name)
        XCTAssertEqual(Array(names.prefix(5)), ["open", "hello", name, tail.name, "numbers"])
    }

    func testAnEndOnACutMakesOnlyTheOtherCut() throws {
        let (name, after) = try carve(from: "Every video starts", through: "a script.")
        // The selection starts where `hello` does: it is the shot named, and only the tail is cut.
        XCTAssertEqual(name, "hello")
        XCTAssertEqual(after.shots.count, 7)
        let tail = try XCTUnwrap(try shot(startingOn: "You read it", in: after))
        XCTAssertEqual(tail.kind, .camera)
        XCTAssertEqual(after.shots.first { $0.name == "hello" }?.kind, .camera)
    }

    func testCutsInsideTheSelectionStayAndTheTailTakesItsOwnShotsKind() throws {
        let (name, after) = try carve(from: "camera, and in it", through: "three numbers")
        XCTAssertEqual(after.shots.first { $0.name == name }?.kind, .graphic)
        // The cut at "three numbers tell" stays, and the tail cut in `numbers` is a split, as `numbers` is.
        XCTAssertEqual(try shot(startingOn: "three numbers tell", in: after)?.name, "numbers")
        let tail = try XCTUnwrap(try shot(startingOn: "tell the story", in: after))
        XCTAssertEqual(tail.kind, .split)
        XCTAssertEqual(after.shots.count, 8)
    }

    func testANonCameraShotIsCarvedInItsOwnKind() throws {
        let (name, after) = try carve(from: "a hundred words", through: "forty seconds")
        XCTAssertEqual(after.shots.first { $0.name == name }?.kind, .split)
        XCTAssertEqual(try shot(startingOn: "six shots", in: after)?.kind, .split)
    }

    func testASelectionHoldingNoSpokenWordIsRefused() throws {
        let script = try text as NSString
        let space = NSRange(location: NSMaxRange(script.range(of: "a script.")), length: 1)
        XCTAssertEqual(script.substring(with: space), " ")
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        guard case .failure = ScriptHeads.newShot(over: space, place: try place(), lane: lane, hasWords: true, in: try file) else {
            return XCTFail("a shot of no words was made")
        }
    }

    // MARK: a head dropped on any word

    /// `shot`'s head dropped on the script's `phrase`, as the Script's drop makes it.
    private func dropResult(_ shot: String, on phrase: String) throws -> Result<Edit, Placing.Refusal> {
        let at = (try text as NSString).range(of: phrase).location
        XCTAssertNotEqual(at, NSNotFound, phrase)
        let lane = NarrationLane.read(scene: scene, file: try file, map: TakeMap(try shots()))
        return ScriptHeads.cue(shot, atCharacter: at, place: try place(), lane: lane, in: try file)
    }

    /// The drop saved: answers the undo step and the shots after, which the engine has read, its shots in order.
    private func drop(_ dropped: String, on phrase: String) throws -> (step: UndoStep, after: Shots) {
        let before = try String(contentsOf: scene, encoding: .utf8)
        let edit = try dropResult(dropped, on: phrase).get()
        guard case .saved(_, let step) = Editing.perform(edit, on: try file) else { throw NotSaved() }
        XCTAssertEqual(step.before, before)
        let after = try shots()
        for (a, b) in zip(after.shots, after.shots.dropFirst()) { XCTAssertLessThan(a.start, b.start, "\(a.name), \(b.name)") }
        XCTAssertEqual(try shot(startingOn: phrase, in: after)?.name, dropped)
        return (step, after)
    }

    private func scenes() throws -> [String: String] {
        Dictionary(uniqueKeysWithValues: ShotsEditing.scenes(in: try file).map { ($0.name, $0.from ?? "") })
    }

    func testADropInsideTheShotBeforeMovesTheCut() throws {
        let (step, after) = try drop("numbers", on: "Here, three")
        XCTAssertEqual(step.name, "Cue Shot on Word")
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
    }

    func testADropPastTheNextShotMovesTheShotAfterItWithItsSprites() throws {
        let sprites = ShotsEditing.sprites(in: ["numbers"], of: try file)
        let (step, after) = try drop("numbers", on: "comes up over")
        XCTAssertEqual(step.name, "Move Shot")
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "quiet", "numbers", "back", "close"])
        let numbers = try XCTUnwrap(after.shots.first { $0.name == "numbers" })
        XCTAssertEqual(numbers.kind, .split)
        XCTAssertEqual(ShotsEditing.sprites(in: ["numbers"], of: try file), sprites)
        XCTAssertEqual(try file.value(at: ShotsEditing.address("numbers") + "note") as? String, "The three numbers beside the speaker")
        // Its old words join the shot before it.
        XCTAssertEqual(try shot(startingOn: "Every video starts", in: after)?.words?.contains(try XCTUnwrap(
            ScriptHeads.narrationWord(atCharacter: (try text as NSString).range(of: "a hundred").location, place: try place()))), true)
        // The scene it opened stays at its place and opens on the shot that followed.
        XCTAssertEqual(try scenes()["story"], "quiet")
    }

    func testADropBackPastTheShotBeforeMovesTheShotEarlier() throws {
        let (_, after) = try drop("back", on: "forty seconds")
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "numbers", "back", "quiet", "close"])
        XCTAssertEqual(try scenes()["wrap"], "close")
    }

    func testACutMovedOverATitleCardStaysBehindTheCard() throws {
        // A title card between `hello` and `numbers` adds its time before `numbers`. Moving `numbers`'s cut back into
        // `hello`'s words, by ⌥← or by a drop, moves the cut alone: the card has no words to cross, so it stays
        // before `numbers`.
        var edited = try file
        try edited.insertTable(ShotsEditing.address("card"), pairs: [("kind", "graphic"), ("length", 2.0)],
                               after: ShotsEditing.address("hello"))
        try edited.save()
        XCTAssertEqual(try scriptText(ofWord: try nudged("numbers", forward: false)), "Here,")
        let (step, after) = try drop("numbers", on: "Here, three")
        XCTAssertEqual(step.name, "Cue Shot on Word")
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "card", "numbers", "quiet", "back", "close"])
    }

    func testAScenesLastShotDraggedAwayTakesTheSceneOut() throws {
        // `story` holds `numbers` alone where `wrap` opens on `quiet`.
        var edited = try file
        try edited.set("quiet", at: ShotsEditing.sceneAddress("wrap") + "from")
        try edited.save(to: scene)
        let (_, after) = try drop("numbers", on: "wrap it up")
        XCTAssertEqual(after.shots.map(\.name), ["open", "hello", "quiet", "back", "numbers", "close"])
        XCTAssertNil(try scenes()["story"])
        XCTAssertEqual(try scenes()["wrap"], "quiet")
    }

    func testABoardPastTheEndOfAShortenedShotIsTakenOut() throws {
        // A board near the end of `numbers`, which loses its last sentence to `quiet`.
        let numbers = try XCTUnwrap(try shots().shots.first { $0.name == "numbers" })
        var edited = try file
        try edited.set(Placing.hundredths(numbers.length - 0.2), at: ShotsEditing.address("numbers") + "board")
        try edited.save(to: scene)
        XCTAssertNotNil(try shots().shots.first { $0.name == "numbers" }?.board)
        _ = try drop("quiet", on: "Each number lands")
        XCTAssertNil(try file.value(at: ShotsEditing.address("numbers") + "board"))
    }

    // MARK: the words a drag would change hands

    /// The script's text of each stretch `shot` would gain or lose dropped on `phrase`.
    private func change(_ shot: String, on phrase: String) throws -> [(text: String, gained: Bool)] {
        let script = try text as NSString
        return ScriptHeads.change(dropping: shot, atCharacter: script.range(of: phrase).location, place: try place(), in: try file)
            .map { (script.substring(with: $0.range), $0.gained) }
    }

    func testACutMovedEarlierGainsTheWordsUpToItsOldStart() throws {
        let change = try change("numbers", on: "Here, three")
        XCTAssertEqual(change.map(\.text), ["Here,"])
        XCTAssertEqual(change.map(\.gained), [true])
    }

    func testACutMovedLaterLosesTheWordsBeforeIt() throws {
        let change = try change("numbers", on: "a hundred words")
        XCTAssertEqual(change.map(\.text), ["three numbers tell the story:"])
        XCTAssertEqual(change.map(\.gained), [false])
    }

    func testAShotMovedPastANeighborLosesItsOwnWordsAndGainsTheHolders() throws {
        let change = try change("numbers", on: "comes up over")
        XCTAssertEqual(change.count, 2)
        XCTAssertTrue(try XCTUnwrap(change.first?.text).hasPrefix("three numbers tell"))
        XCTAssertFalse(try XCTUnwrap(change.first?.gained))
        XCTAssertEqual(change.last?.text, "comes up over your face.")
        XCTAssertEqual(change.last?.gained, true)
    }

    func testARefusedDropChangesNothing() throws {
        XCTAssertTrue(try change("numbers", on: "Every video").isEmpty)
        XCTAssertTrue(try change("open", on: "You read it").isEmpty)
    }

    // MARK: keys on a head

    /// The script's word narration word `word` stands for.
    private func scriptText(ofWord word: Int?) throws -> String? {
        let place = try place()
        guard let word, let range = place.scriptWord(ofNarrationWord: word).flatMap(place.range(ofScriptWord:)) else { return nil }
        return (try text as NSString).substring(with: range)
    }

    private func nudged(_ shot: String, forward: Bool, sentence: Bool = false) throws -> Int? {
        ScriptHeads.nudged(shot, forward: forward, sentence: sentence, text: try text, place: try place())
    }

    func testOptionArrowMovesACutOneWord() throws {
        // `numbers` starts on "three", after "Here,".
        XCTAssertEqual(try scriptText(ofWord: try nudged("numbers", forward: false)), "Here,")
        XCTAssertEqual(try scriptText(ofWord: try nudged("numbers", forward: true)), "numbers")
    }

    func testShiftOptionArrowMovesACutOneSentence() throws {
        // Back to "Here,", which opens a sentence; on to "Each", which opens the next.
        XCTAssertEqual(try scriptText(ofWord: try nudged("numbers", forward: false, sentence: true)), "Here,")
        XCTAssertEqual(try scriptText(ofWord: try nudged("numbers", forward: true, sentence: true)), "Each")
    }

    func testAKeyNeverCarriesACutPastANeighbor() throws {
        // `quiet` runs "a thought worth stopping on comes up over your face." alone: no sentence starts inside it.
        XCTAssertNil(try nudged("quiet", forward: true, sentence: true))
        // `hello` starts on the first word: nothing before it.
        XCTAssertNil(try nudged("hello", forward: false))
        // The first shot does not move.
        XCTAssertNil(try nudged("open", forward: true))
    }

    func testPreviousAndNextHeadFromAHeadAndFromTheCaret() throws {
        let heads = try heads()
        XCTAssertEqual(ScriptHeads.neighbor(of: "numbers", caret: 0, forward: true, heads: heads), "quiet")
        XCTAssertEqual(ScriptHeads.neighbor(of: "numbers", caret: 0, forward: false, heads: heads), "hello")
        XCTAssertNil(ScriptHeads.neighbor(of: "close", caret: 0, forward: true, heads: heads))
        // From the caret in "a hundred", inside `numbers`: back to `numbers`' head, on to `quiet`'s.
        let caret = (try text as NSString).range(of: "a hundred").location
        XCTAssertEqual(ScriptHeads.neighbor(of: nil, caret: caret, forward: false, heads: heads), "numbers")
        XCTAssertEqual(ScriptHeads.neighbor(of: nil, caret: caret, forward: true, heads: heads), "quiet")
    }

    func testAShotsStretchRunsFromItsFirstWordToItsLast() throws {
        let stretch = try XCTUnwrap(ScriptHeads.stretch(of: "quiet", place: try place()))
        XCTAssertEqual((try text as NSString).substring(with: stretch), "a thought worth stopping on comes up over your face.")
        // A shot that adds its own time stands on no words.
        XCTAssertNil(ScriptHeads.stretch(of: "open", place: try place()))
        // Each head carries its shot's stretch, which the Script draws as one block with it.
        let heads = try self.heads()
        XCTAssertEqual(heads.first { $0.row.name == "quiet" }?.stretch, stretch)
        XCTAssertNil(heads.first { $0.row.name == "open" }?.stretch)
    }

    func testTheFirstShotAndAShotsFirstWordAreRefused() throws {
        guard case .failure = try dropResult("open", on: "You read it") else { return XCTFail("the first shot was dropped") }
        guard case .failure = try dropResult("numbers", on: "Every video") else { return XCTFail("a shot was dropped on the first word") }
        guard case .failure = try dropResult("quiet", on: "Back to camera") else { return XCTFail("a shot was dropped on a cut") }
    }
}
