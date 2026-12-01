import LivenKit
import XCTest
@testable import LivenAppCore

/// The States section's commands: each one edit, its text, its refusals, and a scene that still loads after it.
final class StateCommandsTests: XCTestCase {
    let text = """
        size = [200, 100]
        end = 4

        [state.focus]
        a = { at = [20, 50], opacity = 0.5 }

        [state.wide]
        a.size = [40, 10]

        [[go]]
        to = "focus"
        at = 1
        dur = 0.5

        [[go]]
        to = "wide"
        at = 2

        [[go]]
        to = "focus"
        at = 3

        [[shape]]
        kind = "rect"
        id = "a"
        at = [100, 50]
        size = [10, 10]

        """

    let url = FileManager.default.temporaryDirectory.appendingPathComponent("state-commands.liven")

    func made(_ edit: Edit, on text: String? = nil) throws -> SceneFile {
        var file = try SceneFile(text: text ?? self.text)
        try edit.make(&file)
        _ = try loadDrawing(text: file.text, at: url)
        return file
    }

    func refused(_ edit: Edit, _ message: String, on text: String? = nil, file: StaticString = #filePath, line: UInt = #line) throws {
        var f = try SceneFile(text: text ?? self.text)
        XCTAssertThrowsError(try edit.make(&f), file: file, line: line) { error in
            XCTAssertTrue((error as? Placing.Refusal)?.message.contains(message) == true, "\(error)", file: file, line: line)
        }
    }

    func testNewStateWritesAnEmptyTable() throws {
        let file = try made(StateCommands.new("close"))
        XCTAssertEqual(StateChoice.states(in: file), ["focus", "wide", "close"])
        XCTAssertEqual(file.keys(at: "state.close"), [])
        XCTAssertTrue(file.text.contains("a.size = [40, 10]\n\n[state.close]\n\n[[go]]"), file.text)
        // Nothing else moved: the text is the old one with the new table in it.
        XCTAssertTrue(file.text.contains(String(text[text.range(of: "[[go]]")!.lowerBound...])))
    }

    func testNewStateInAFileWithNoStates() throws {
        let file = try made(StateCommands.new("first"), on: "size = [200, 100]\n")
        XCTAssertEqual(StateChoice.states(in: file), ["first"])
        XCTAssertEqual(file.text, "size = [200, 100]\n\n[state.first]\n")
    }

    func testNewStateRefusesRestAndANameTaken() throws {
        try refused(StateCommands.new("rest"), "`rest` is the scene as written")
        try refused(StateCommands.new("Rest"), "`rest` is the scene as written")
        try refused(StateCommands.new("focus"), "a state `focus` already")
        try refused(StateCommands.new(""), "needs a name")
        try refused(StateCommands.new("a.b"), "one word")
    }

    func testRenameCarriesTheNameThroughEveryGo() throws {
        let file = try made(StateCommands.rename("focus", to: "close"))
        XCTAssertEqual(StateChoice.states(in: file), ["close", "wide"])
        XCTAssertEqual((0..<3).map { Goes.state(of: $0, in: file) }, ["close", "wide", "close"])
        XCTAssertTrue(StateEditing.same(file.value(at: "state.close.a.at"), [20, 50]))
        XCTAssertFalse(file.text.contains("focus"))
    }

    func testRenameOfAStateWrittenWithDottedKeys() throws {
        let file = try made(StateCommands.rename("wide", to: "broad"))
        XCTAssertEqual(StateChoice.states(in: file), ["focus", "broad"])
        XCTAssertEqual(Goes.state(of: 1, in: file), "broad")
        XCTAssertTrue(StateEditing.same(file.value(at: "state.broad.a.size"), [40, 10]))
    }

    func testRenameRefusesRestAndANameTaken() throws {
        try refused(StateCommands.rename("focus", to: "rest"), "`rest`")
        try refused(StateCommands.rename("focus", to: "wide"), "already")
        // The same name is no change.
        XCTAssertEqual(try made(StateCommands.rename("focus", to: "focus")).text, text)
    }

    func testDeleteTakesOutTheStateAndItsGos() throws {
        let file = try made(StateCommands.delete("focus"))
        XCTAssertEqual(StateChoice.states(in: file), ["wide"])
        XCTAssertEqual(StateCommands.gos(to: "wide", in: file), [0])
        XCTAssertTrue(StateCommands.gos(to: "focus", in: file).isEmpty)
        XCTAssertFalse(file.text.contains("focus"))
        XCTAssertEqual(file.value(at: "shape[0].at") as? [Int], [100, 50])
    }

    func testDeleteOfTheLastStateLeavesNoStateTable() throws {
        let one = try made(StateCommands.delete("focus"))
        let none = try made(StateCommands.delete("wide"), on: one.text)
        XCTAssertNil(none.value(at: "state"))
        XCTAssertNil(none.value(at: "go"))
        XCTAssertFalse(none.text.contains("state"))
    }

    func testTheQuestionSaysHowManyGosGoWithIt() throws {
        let file = try SceneFile(text: text)
        XCTAssertTrue(StateCommands.question(deleting: "focus", in: file).detail.contains("The 2 gos"))
        XCTAssertTrue(StateCommands.question(deleting: "wide", in: file).detail.contains("The one go"))
        let lone = try made(StateCommands.new("close"))
        XCTAssertTrue(StateCommands.question(deleting: "close", in: lone).detail.contains("No go"))
    }

    func testAddGoWritesAGoAtThePlayhead() throws {
        let file = try made(StateCommands.addGo(to: "wide", at: 2.504))
        XCTAssertEqual(StateCommands.gos(to: "wide", in: file), [1, 3])
        XCTAssertEqual(file.value(at: "go[3].at") as? Double, 2.5)
        XCTAssertNil(file.value(at: "go[3].dur"))
        let first = try made(StateCommands.addGo(to: "first", at: 1), on: try made(StateCommands.new("first"), on: "size = [200, 100]\nend = 2\n").text)
        XCTAssertEqual(Goes.state(of: 0, in: first), "first")
    }

    func testAddGoRefusesAStateTheSceneHasNotAndALoneGoTable() throws {
        try refused(StateCommands.addGo(to: "gone", at: 1), "no state `gone`")
        let lone = "size = [200, 100]\nend = 2\n\n[state.s]\n\n[go]\nto = \"s\"\nat = 1\n"
        try refused(StateCommands.addGo(to: "s", at: 1.5), "`[[go]]`", on: lone)
    }

    /// Each command is one edit, so the document's one edit path makes it one undo step.
    func testRenameIsOneUndoStep() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let scene = dir.appendingPathComponent("s.liven")
        try text.write(to: scene, atomically: true, encoding: .utf8)
        let held = try SceneFile(contentsOf: scene)
        guard case .saved(let saved, let step) = Editing.perform(StateCommands.rename("focus", to: "close"), on: held) else { return XCTFail("not saved") }
        XCTAssertEqual(Goes.state(of: 2, in: saved), "close")
        guard case .saved(let undone, _) = Editing.undo(step, on: saved) else { return XCTFail("not undone") }
        XCTAssertEqual(undone.text, text)
    }
}
