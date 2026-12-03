import AppKit
@testable import Underling
import XCTest

/// Choices offered under a reply: a question with a button for each thing to do next and what it does, kept after the
/// turn ends, retired when the next begins, never waited on, and shown without taking the keyboard.
final class ChoicesAskTests: XCTestCase {
    private let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let choices = ToolAsk(word: "asks what to do", detail: "What should this become?",
                                  choices: [ToolChoice(id: "choice-0", title: "Make a treatment", role: .default, detail: "Writes the story shot by shot."),
                                            ToolChoice(id: "choice-1", title: "Make it the narration", detail: "Copies the script beside the movie.")],
                                  kind: .choices)
    private let approval = ToolAsk(word: "needs your approval", detail: "grep -rn title /tmp/scene",
                                   choices: [ToolChoice(id: "allow", title: "Allow", role: .default),
                                             ToolChoice(id: "deny", title: "Deny", role: .cancel)])

    /// A running turn with an approval asked on its first call and choices offered on its second.
    private func asking() -> Transcript {
        var transcript = Transcript()
        transcript.begin("Import the script", at: sent)
        transcript.apply(.toolStarted(id: "t1", name: "Bash"))
        transcript.apply(.toolAsked(id: "t1", approval))
        transcript.apply(.toolStarted(id: "t2", name: "propose_choices"))
        transcript.apply(.toolFinished(id: "t2", result: "shown", failed: false))
        transcript.apply(.toolAsked(id: "t2", choices))
        return transcript
    }

    private func ask(_ transcript: Transcript, turn: Int = 0, block: Int) -> ToolAsk? {
        guard case .tool(let call) = transcript.turns[turn].blocks[block].kind else { return nil }
        return call.ask
    }

    func testAKeptTranscriptWithoutAKindOrADetailStillReads() throws {
        let old = #"{"word":"needs your approval","detail":"ls","choices":[{"id":"allow","title":"Allow","role":"default"}]}"#
        let read = try JSONDecoder().decode(ToolAsk.self, from: Data(old.utf8))
        XCTAssertNil(read.kind)
        XCTAssertNil(read.choices[0].detail)
        XCTAssertEqual(read, ToolAsk(word: "needs your approval", detail: "ls", choices: [ToolChoice(id: "allow", title: "Allow", role: .default)]))
        XCTAssertEqual(try JSONDecoder().decode(ToolAsk.self, from: JSONEncoder().encode(choices)), choices)
    }

    func testFinishKeepsChoicesAndClearsAnApprovalOnTheSameReply() {
        for outcome in [Outcome.finished, .stopped] {
            var transcript = asking()
            transcript.finish(outcome, at: sent.addingTimeInterval(3))
            XCTAssertNil(ask(transcript, block: 0), "\(outcome)")
            XCTAssertEqual(ask(transcript, block: 1), choices, "\(outcome)")
        }
    }

    func testBeginRetiresTheChoicesOfTheTurnBefore() {
        var transcript = asking()
        transcript.finish(.finished, at: sent.addingTimeInterval(3))
        transcript.begin("Make a treatment", at: sent.addingTimeInterval(9))
        XCTAssertNil(ask(transcript, block: 1))
        XCTAssertEqual(transcript.turns.count, 2)
    }

    func testATurnWhoseOnlyAskIsChoicesIsNotWaiting() {
        var transcript = Transcript()
        transcript.begin("What next?", at: sent)
        transcript.apply(.toolStarted(id: "t1", name: "AskUserQuestion"))
        transcript.apply(.toolAsked(id: "t1", choices))
        XCTAssertFalse(transcript.turns[0].isAsking)
        XCTAssertNotEqual(UnderlingState(transcript.turns[0]), .waiting)
        XCTAssertTrue(asking().turns[0].isAsking, "an approval beside it is still waited on")
    }

    func testTheViewShowsTheQuestionThenEachChoiceWithWhatItDoes() {
        let view = UnderlingAskView(tokens: UnderlingTokens())
        var chosen: [String] = []
        view.onChoose = { chosen.append($0) }
        view.show(choices)
        XCTAssertFalse(view.isHidden)
        XCTAssertEqual(view.detailText, "What should this become?")
        XCTAssertEqual(view.choiceTitles, ["Make a treatment", "Make it the narration"])
        XCTAssertEqual(view.choiceDetails, ["Writes the story shot by shot.", "Copies the script beside the movie."])
        // Escape answers nothing: no choice is a cancel.
        view.cancelOperation(nil)
        XCTAssertEqual(chosen, [])
        view.choose("choice-1")
        XCTAssertEqual(chosen, ["choice-1"])
        // An approval keeps its one row of buttons and says no details.
        view.show(approval)
        XCTAssertEqual(view.choiceTitles, ["Allow", "Deny"])
        XCTAssertEqual(view.choiceDetails, [])
    }

    /// What a choice does stands under its button at the ask's width, however long the button's label is.
    func testAChoicesWordsStandUnderItsButtonAtTheAsksWidth() {
        let view = UnderlingAskView(tokens: UnderlingTokens())
        let long = String(repeating: "Writes the shots of the video one by one. ", count: 4)
        view.show(ToolAsk(word: "Choices", detail: "What should I write next?", choices: [
            ToolChoice(id: "a", title: "Breakdown, shot to camera (Recommended)", role: .default, detail: long),
            ToolChoice(id: "b", title: "List the cast", role: .other, detail: long),
        ], kind: .choices))
        view.widthAnchor.constraint(equalToConstant: 360).isActive = true
        view.layoutSubtreeIfNeeded()
        let frames = view.choiceFrames
        XCTAssertEqual(frames.count, 2)
        for frame in frames {
            XCTAssertLessThanOrEqual(frame.does.maxY, frame.button.minY, "the words are under the button")
            // A label's text stands two points inside its frame, so the two read as one left edge.
            XCTAssertEqual(frame.does.minX, frame.button.minX, accuracy: 2)
            XCTAssertGreaterThan(frame.does.width, 300, "the words take the ask's width")
        }
    }

    func testADoneCallOfferingChoicesKeepsItsOwnResultWordAndDot() throws {
        let view = UnderlingTranscriptView()
        var transcript = asking()
        transcript.apply(.toolAsked(id: "t1", nil))
        transcript.finish(.finished, at: sent.addingTimeInterval(3))
        view.show(transcript)
        let tool = try XCTUnwrap(view.rows[0].reply.parts[1].view as? UnderlingToolBlockView)
        XCTAssertTrue(tool.isAsking)
        XCTAssertEqual(tool.dot.state, .done)
        XCTAssertNotEqual(tool.resultText, "asks what to do")
    }

    func testChoicesLeaveTheKeyboardWhereItWasAndAnApprovalTakesIt() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        window.contentView = content
        let field = NSTextView(frame: NSRect(x: 0, y: 200, width: 400, height: 100))
        let view = UnderlingAskView(tokens: UnderlingTokens())
        view.translatesAutoresizingMaskIntoConstraints = true
        view.frame = NSRect(x: 0, y: 0, width: 400, height: 180)
        content.addSubview(field)
        content.addSubview(view)
        XCTAssertTrue(window.makeFirstResponder(field))

        view.show(choices)
        XCTAssertTrue(window.firstResponder === field, "choices do not take the keyboard")
        view.show(nil)
        XCTAssertTrue(window.firstResponder === field)
        view.show(approval)
        XCTAssertTrue(window.firstResponder === view, "an approval takes the keyboard")
    }
}
