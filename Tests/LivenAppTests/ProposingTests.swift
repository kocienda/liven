import Underling
import XCTest
@testable import LivenAppCore

/// What the assistant proposes, read from either connection's tool: two to four choices, a choice Liven carries out
/// marked in its words and the mark stripped, the ask it is drawn as, and what a press sends.
final class ProposingTests: XCTestCase {
    let files = [URL(fileURLWithPath: "/work/in/talk.md"), URL(fileURLWithPath: "/work/in/lamp.png")]

    func options(_ count: Int) -> [[String: Any]] {
        (0..<count).map { ["label": "Choice \($0)", "description": "Does \($0)."] }
    }

    func testBothReadersReadAQuestionAndItsChoices() throws {
        let asked = try XCTUnwrap(Proposal.read(question: ["questions": [["question": "What next?", "header": "Next", "options": options(2), "multiSelect": false]]], files: files))
        XCTAssertEqual(asked, Proposal(question: "What next?", choices: [.init(label: "Choice 0", does: "Does 0."), .init(label: "Choice 1", does: "Does 1.")]))
        let tool = try XCTUnwrap(Proposal.read(tool: ["question": "What next?", "choices": [["label": "A", "does": "Writes a."], ["label": "B", "does": "Writes b."]]], files: files))
        XCTAssertEqual(tool.choices.map(\.label), ["A", "B"])
        XCTAssertEqual(tool.choices.map(\.does), ["Writes a.", "Writes b."])
    }

    func testFewerThanTwoReadsAsNothingAndPastFourTheFirstFour() throws {
        XCTAssertNil(Proposal.read(question: ["questions": [["question": "Q", "options": options(1)]]], files: []))
        XCTAssertNil(Proposal.read(tool: ["question": "", "choices": [["label": "A", "does": ""], ["label": "B", "does": ""]]], files: []))
        XCTAssertNil(Proposal.read(tool: ["choices": []], files: []))
        let five = try XCTUnwrap(Proposal.read(question: ["questions": [["question": "Q", "options": options(5)]]], files: []))
        XCTAssertEqual(five.choices.map(\.label), ["Choice 0", "Choice 1", "Choice 2", "Choice 3"])
    }

    func testAMarkIsStrippedAndGivesItsLandingAndWholePath() throws {
        let read = try XCTUnwrap(Proposal.read(tool: ["question": "Q", "choices": [
            ["label": "Narrate", "does": "Makes it the narration. [liven: narration talk.md]"],
            ["label": "Cast", "does": "Adds the lamp. [liven: cast lamp.png]"],
            ["label": "Other", "does": "Uses a file it was not given. [liven: cast gone.png]"],
            ["label": "Odd", "does": "A mark of no kind. [liven: frame talk.md]"],
        ]], files: files))
        XCTAssertEqual(read.choices[0], .init(label: "Narrate", does: "Makes it the narration.", landing: .narration, file: "/work/in/talk.md"))
        XCTAssertEqual(read.choices[1], .init(label: "Cast", does: "Adds the lamp.", landing: .cast, file: "/work/in/lamp.png"))
        XCTAssertEqual(read.choices[2], .init(label: "Other", does: "Uses a file it was not given."), "a mark naming an unknown file is dropped")
        XCTAssertEqual(read.choices[3], .init(label: "Odd", does: "A mark of no kind."))
        // A sentence's full stop after the mark does not hide it, and one after other brackets is left alone.
        let stopped = Proposal.marked("Makes it the narration [liven: narration talk.md].", files: files)
        XCTAssertEqual(stopped.does, "Makes it the narration")
        XCTAssertEqual(stopped.landing, .narration)
        XCTAssertEqual(stopped.file, "/work/in/talk.md")
        XCTAssertEqual(Proposal.marked("Writes `at = [1, 2]`.", files: files).does, "Writes `at = [1, 2]`.")
    }

    func testTheAskIsChoicesWithTheFirstTheDefaultAndALandingInItsID() throws {
        let read = try XCTUnwrap(Proposal.read(tool: ["question": "What should it become?", "choices": [
            ["label": "Break it down", "does": "Proposes the shots."],
            ["label": "Narrate", "does": "Makes it the narration. [liven: narration talk.md]"],
        ]], files: files))
        let ask = read.ask
        XCTAssertEqual(ask.kind, .choices)
        XCTAssertEqual(ask.detail, "What should it become?")
        XCTAssertEqual(ask.choices.map(\.id), ["choice-0", "choice-1-narration"])
        XCTAssertEqual(ask.choices.map(\.title), ["Break it down", "Narrate"])
        XCTAssertEqual(ask.choices.map(\.detail), ["Proposes the shots.", "Makes it the narration."])
        XCTAssertEqual(ask.defaultChoice?.id, "choice-0")
        XCTAssertNil(ask.cancelChoice)
        XCTAssertFalse(Proposal.hadLanding("choice-0"))
        XCTAssertTrue(Proposal.hadLanding("choice-1-narration"))
        XCTAssertTrue(Proposal.hadLanding("choice-2-cast"))
        XCTAssertEqual(read.choice("choice-1-narration")?.label, "Narrate")
        XCTAssertEqual(read.choice("choice-0")?.label, "Break it down")
        XCTAssertNil(read.choice("choice-7"))
        XCTAssertNil(read.choice("allow"))
        // A kept ask reads back as the proposal it showed, with its landings but not their files.
        let kept = try XCTUnwrap(Proposal(ask: ask))
        XCTAssertEqual(kept.choices.map(\.label), ["Break it down", "Narrate"])
        XCTAssertEqual(kept.choices.map(\.landing), [nil, .narration])
        XCTAssertNil(kept.choices[1].file)
        XCTAssertNil(Proposal(ask: ToolAsk(word: "w", detail: "d", choices: [])))
    }

    func testAPressSendsTheLabelAndWhatItDoes() {
        let proposal = Proposal(question: "Q", choices: [.init(label: "Break it down", does: "Proposes the shots."), .init(label: "Stop", does: "")])
        XCTAssertEqual(proposal.sent(proposal.choices[0]), "Break it down: Proposes the shots.")
        XCTAssertEqual(proposal.sent(proposal.choices[1]), "Stop")
    }

    func testTheQuestionToolsAnswersSayTheFirstIsShownAndAnyOtherIsNot() {
        let answers = Proposal.answers(question: ["questions": [["question": "One?"], ["question": "Two?"]]])
        XCTAssertEqual(answers, ["One?": Proposal.shown, "Two?": Proposal.oneAtATime])
    }
}
