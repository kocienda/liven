import LivenKit
import XCTest
@testable import LivenAppCore

/// A scene's gos on the timeline: the moves a go makes are bars labeled with their state that select the go and do
/// not drag; the go is removed and moved in time as a still is; and a rename carries a thing through every state.
final class GoesTimelineTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// `a` has a written move before the gos and is moved by all three; `b` is moved by all three too, since `done`
    /// leaves it at rest, which differs from `focus`. `c` is in no state and is never moved.
    let text = """
        size = [800, 600]
        end = 4

        [beats]
        pick = 1

        [state.focus]
        a = { at = [100, 0] }
        b = { opacity = 0.5 }

        [state.done]
        a = { at = [200, 0] }

        [[go]]
        to = "focus"
        at = "pick+0.25"
        dur = 0.5

        [[go]]
        to = "done"
        at = 2
        dur = 0.5

        [[go]]
        to = "focus"
        at = 3
        dur = 0.5

        [[shape]]
        kind = "rect"
        id = "a"
        at = [0, 0]
        size = [10, 10]
        move = { at = 0.2, dur = 0.3, to = [5, 0] }

        [[shape]]
        kind = "rect"
        id = "b"
        at = [0, 0]
        size = [10, 10]

        [[shape]]
        kind = "rect"
        id = "c"
        at = [0, 0]
        size = [10, 10]

        """

    private var url: URL { package.appendingPathComponent("Examples/goes-timeline-test.toml") }

    private func scene(_ text: String) throws -> (file: SceneFile, scene: Scene, rows: [TimelineRow]) {
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        let file = try SceneFile(text: text)
        return (file, scene, TimelineRows.make(scene.schedule, file: file))
    }

    private func row(_ id: String, _ rows: [TimelineRow]) throws -> TimelineRow {
        try XCTUnwrap(rows.first { $0.name == id })
    }

    // MARK: rows

    func testAGosMovesAreLabeledWithTheirStateAndWrittenBarsKeepTheirEntries() throws {
        let (_, _, rows) = try scene(text)
        let a = try row("a", rows)
        XCTAssertEqual(a.bars.map(\.label), ["move", "focus 1", "done", "focus 2"])
        XCTAssertEqual(a.bars.map { $0.state?.go }, [nil, 0, 1, 2])
        XCTAssertEqual(a.bars.map { $0.state?.state }, [nil, "focus", "done", "focus"])
        XCTAssertEqual(a.bars.map(\.kind), [.moving, .moving, .moving, .moving])
        // The written move is the file's, and keeps its entry: written as one table, it has none.
        XCTAssertEqual(a.bars[0].act, "move")
        XCTAssertNil(a.bars[0].entry)
        XCTAssertNil(a.bars[0].state)
        // A made move starts where its go is and runs its `dur`.
        XCTAssertEqual(a.bars[1].start, 1.25, accuracy: 1e-9)
        XCTAssertEqual(a.bars[1].end, 1.75, accuracy: 1e-9)
        XCTAssertEqual(try row("b", rows).bars.map(\.label), ["focus 1", "done", "focus 2"])
        XCTAssertEqual(try row("c", rows).bars, [])
    }

    func testAWrittenMoveIsNotNumberedByTheGosMovesBesideIt() throws {
        let lone = text.replacingOccurrences(of: "[[go]]\nto = \"done\"\nat = 2\ndur = 0.5\n\n[[go]]\nto = \"focus\"\nat = 3\ndur = 0.5\n\n", with: "")
        let (_, _, rows) = try scene(lone)
        XCTAssertEqual(try row("a", rows).bars.map(\.label), ["move", "focus"])
    }

    // MARK: picking

    func testAMadeBarSelectsItsThingAndTheGo() throws {
        let (_, scene, rows) = try scene(text)
        let a = try row("a", rows)
        var selection = Selection(), part: TimelinePart?
        XCTAssertNil(TimelinePicking.bar(a.bars[2], on: a, selection: &selection, part: &part))
        XCTAssertEqual(part, .go(1))
        XCTAssertEqual(selection.addresses, [a.address])
        XCTAssertTrue(TimelinePart.go(1).names(a.bars[2], on: a))
        XCTAssertFalse(TimelinePart.go(1).names(a.bars[1], on: a))
        // Kept while a go stands at its place, dropped once none does.
        XCTAssertEqual(part?.resolved(rows: rows, beats: [], goes: scene.schedule.goes, selection: selection), .go(1))
        XCTAssertNil(TimelinePart.go(3).resolved(rows: rows, beats: [], goes: scene.schedule.goes, selection: selection))
        // A click on a go's marker selects the go and leaves the things.
        TimelinePicking.go(2, part: &part)
        XCTAssertEqual(part, .go(2))
        XCTAssertEqual(selection.addresses, [a.address])
    }

    // MARK: parts

    func testDeleteRemovesTheGoAndTheArrowsMoveItsAtInItsOwnTerms() throws {
        let (file, _, rows) = try scene(text)

        let remove = try TimelineParts.remove(.go(1), in: file).get()
        XCTAssertEqual(remove.name, "Remove Go")
        var removed = file
        try remove.make(&removed)
        XCTAssertEqual((removed.value(at: "go") as? [Any])?.count, 2)
        XCTAssertEqual(removed.value(at: "go[1].to") as? String, "focus")
        let after = try XCTUnwrap(try loadDrawing(text: removed.text, at: url) as? Scene)
        XCTAssertEqual(after.schedule.goes.map(\.state), ["focus", "focus"])

        // A go on a beat keeps the beat and moves its offset; a number stays a number; neither goes before 0.
        func nudged(_ k: Int, by d: Double) throws -> (String, Any?) {
            let edit = try TimelineParts.nudge(.go(k), by: d, rows: rows, in: file).get()
            var f = file
            try edit.make(&f)
            return (edit.name, f.value(at: SceneFile.Address([.key("go"), .index(k), .key("at")])))
        }
        let (name, beat) = try nudged(0, by: TimelineParts.step(shift: true))
        XCTAssertEqual(name, "Move Go")
        XCTAssertEqual(beat as? String, "pick+0.35")
        func seconds(_ v: Any?) -> Double? { (v as? Double) ?? (v as? Int).map(Double.init) }
        XCTAssertEqual(seconds(try nudged(1, by: -TimelineParts.step(shift: false)).1), 1.99)
        XCTAssertEqual(seconds(try nudged(2, by: -10).1), 0)

        XCTAssertThrowsError(try TimelineParts.remove(.go(5), in: file).get())
    }

    // MARK: a go that sets a face

    func testAGoIsLabeledByThePoseAndTheFaceItSets() throws {
        let posed = SceneSchedule.Go(index: 0, state: "wave", time: 1, use: "ann")
        let faced = SceneSchedule.Go(index: 1, state: "rest", time: 2, use: "ann", face: "worried")
        let both = SceneSchedule.Go(index: 2, state: "wave", time: 3, use: "ann", face: "worried")
        XCTAssertEqual(Goes.label(posed), "\u{2192} ann: wave")
        XCTAssertEqual(Goes.label(faced, posed: false), "\u{2192} ann: worried")
        XCTAssertEqual(Goes.label(both), "\u{2192} ann: wave, worried")
        XCTAssertEqual(Goes.label(SceneSchedule.Go(index: 3, state: "rest", time: 4, use: "ann", face: "face"), posed: false), "\u{2192} ann: face")
        // Whether a go goes to a pose is read from the file: its `to`.
        let file = try SceneFile(text: "[[go]]\nuse = \"ann\"\nto = \"wave\"\nat = 1\n\n[[go]]\nuse = \"ann\"\nexpression = \"worried\"\nat = 2\n\n[[go]]\nuse = \"ann\"\nto = \"wave\"\nexpression = \"worried\"\nat = 3\n\n[[go]]\nuse = \"ann\"\nhead = { tilt = 4 }\nat = 4\n")
        XCTAssertEqual([posed, faced, both].map { Goes.label($0, in: file) }, ["\u{2192} ann: wave", "\u{2192} ann: worried", "\u{2192} ann: wave, worried"])
        XCTAssertEqual(Goes.refusal(1, in: file).message, "A move made by `go[1]` to the expression \u{201C}worried\u{201D}: move the go on the ruler")
        XCTAssertEqual(Goes.refusal(3, in: file).message, "A move made by `go[3]` to the face it sets: move the go on the ruler")
    }

    func testAGoThatEasesParamsSaysThem() {
        let eased = SceneSchedule.Go(index: 0, state: "rest", time: 1, use: "m", params: ["walk"])
        XCTAssertEqual(Goes.label(eased, posed: false), "\u{2192} m: walk")
        let posedAndEased = SceneSchedule.Go(index: 1, state: "point", time: 2, use: "hand", params: ["curl"])
        XCTAssertEqual(Goes.label(posedAndEased), "\u{2192} hand: point, curl")
    }

    // MARK: dragging

    func testAMadeBarDoesNotDragAndSaysWhatToChange() throws {
        let (file, _, rows) = try scene(text)
        let a = try row("a", rows)
        let part = TimelinePart.of(a.bars[2], on: a)
        let expected = "A move made by `go[1]`: move the go on the ruler, or choose “done” in the States section and move the thing there"
        guard case .failure(let refusal) = TimelineDragging.move(part, bar: a.bars[2], by: 0.5, in: file) else { return XCTFail("dragged") }
        XCTAssertEqual(refusal.message, expected)
        let dot = TimelineDot(.end, at: a.bars[2].end)
        guard case .failure(let ended) = TimelineDragging.drag(part, bar: a.bars[2], dot: dot, to: 3, in: file) else { return XCTFail("dragged") }
        XCTAssertEqual(ended.message, expected)
    }

    // MARK: renaming

    func testARenamedThingIsCarriedThroughEveryStateAndUndoneAsOne() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-goes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let sceneURL = folder.appendingPathComponent("goes.toml")
        try Data(text.utf8).write(to: sceneURL)
        let file = try SceneFile(contentsOf: sceneURL)
        let draws: (SceneFile) throws -> Void = { _ = try SceneLoad.draw($0, with: OpenOptions()).get() }

        let edit = try Renaming.rename("shape[0]", to: "ace", in: file)
        guard case .saved(let saved, let step) = Editing.perform(edit, on: file, check: draws) else { return XCTFail("not saved") }
        XCTAssertEqual(saved.value(at: "state.focus.ace.at") as? [Int], [100, 0])
        XCTAssertEqual(saved.value(at: "state.done.ace.at") as? [Int], [200, 0])
        XCTAssertNil(saved.value(at: "state.focus.a"))
        XCTAssertEqual(try String(contentsOf: sceneURL, encoding: .utf8), text
            .replacingOccurrences(of: "\na = {", with: "\nace = {")
            .replacingOccurrences(of: "id = \"a\"", with: "id = \"ace\""))
        guard case .saved = Editing.undo(step, on: saved, check: draws) else { return XCTFail("not undone") }
        XCTAssertEqual(try String(contentsOf: sceneURL, encoding: .utf8), text)
    }

    func testARenamedCastMemberUseCarriesTheKeysThatNameItsShapes() throws {
        var file = try SceneFile(text: """
            [state.lit]
            phone = { opacity = 0.5 }
            "phone/screen" = { color = "green" }
            phoney = { opacity = 0 }

            [state.dark.phone]
            opacity = 0.2

            """)
        try Renaming.carry("phone", to: "handset", in: &file)
        XCTAssertEqual(file.text, """
            [state.lit]
            handset = { opacity = 0.5 }
            "handset/screen" = { color = "green" }
            phoney = { opacity = 0 }

            [state.dark.handset]
            opacity = 0.2

            """)
    }
}
