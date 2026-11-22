import AppKit
@testable import Underling
import XCTest

/// A tool call the host asks the user about before it runs: the turn waits, its wave stops, and the call's row shows
/// what it would do with a button for each answer, Return giving the default and Escape the cancel one.
final class AskTests: XCTestCase {
    private let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let ask = ToolAsk(word: "needs your approval", detail: "grep -rn title /tmp/scene",
                              choices: [ToolChoice(id: "allow", title: "Allow", role: .default),
                                        ToolChoice(id: "deny", title: "Deny", role: .cancel),
                                        ToolChoice(id: "always", title: "Always Allow for This Scene")])

    private func asking() -> Transcript {
        var transcript = Transcript()
        transcript.begin("Find the title", at: sent)
        transcript.apply(.toolStarted(id: "t1", name: "Bash"))
        transcript.apply(.toolInput(id: "t1", input: #"{"command":"grep -rn title /tmp/scene"}"#, target: "grep"))
        transcript.apply(.toolAsked(id: "t1", ask))
        return transcript
    }

    func testATurnWaitsWhileACallIsAskedAboutAndNotOnceItIsAnswered() {
        var transcript = asking()
        XCTAssertTrue(transcript.turns[0].isAsking)
        XCTAssertEqual(UnderlingState(transcript.turns[0]), .waiting, "STATE reads Waiting, though a tool is the last block")
        XCTAssertEqual(UnderlingState(transcript.turns[0]).word, "Waiting")
        transcript.apply(.toolAsked(id: "t1", nil))
        XCTAssertFalse(transcript.turns[0].isAsking)
        XCTAssertEqual(UnderlingState(transcript.turns[0]), .working)
    }

    func testATurnThatEndsAsksNoLonger() {
        var transcript = asking()
        transcript.finish(.stopped, at: sent.addingTimeInterval(3))
        guard case .tool(let call) = transcript.turns[0].blocks[0].kind else { return XCTFail() }
        XCTAssertNil(call.ask)
        XCTAssertEqual(call.state, .failed)
        XCTAssertFalse(transcript.turns[0].isAsking)
    }

    func testAnAskIsKeptWithTheTranscriptAndAnOldTranscriptReadsWithoutOne() throws {
        let transcript = asking()
        let data = try JSONEncoder().encode(transcript)
        XCTAssertEqual(try JSONDecoder().decode(Transcript.self, from: data), transcript)
        let old = #"{"id":"t1","name":"Bash","target":"","input":"{}","state":"done"}"#
        XCTAssertNil(try JSONDecoder().decode(ToolCall.self, from: Data(old.utf8)).ask)
    }

    func testTheRowShowsTheCallInFullWithItsAnswersAndTheWaveStops() throws {
        let view = UnderlingTranscriptView()
        var chosen: [String] = []
        view.onChoose = { tool, choice in chosen.append("\(tool) \(choice)") }
        var transcript = asking()
        view.show(transcript)
        let reply = view.rows[0].reply
        let tool = try XCTUnwrap(reply.parts[0].view as? UnderlingToolBlockView)
        XCTAssertTrue(tool.isAsking)
        XCTAssertEqual(tool.askView.detailText, "grep -rn title /tmp/scene")
        XCTAssertEqual(tool.askView.choiceTitles, ["Allow", "Deny", "Always Allow for This Scene"])
        XCTAssertEqual(tool.dot.state, .caution)
        XCTAssertEqual(tool.resultText, "needs your approval")
        XCTAssertNil(tool.clockText, "no clock runs while it waits on the user")
        XCTAssertEqual(reply.wave?.state, .stopped)

        tool.askView.keyDown(with: try key(36))
        tool.askView.keyDown(with: try key(53))
        tool.askView.choose("always")
        XCTAssertEqual(chosen, ["t1 allow", "t1 deny", "t1 always"])

        transcript.apply(.toolAsked(id: "t1", nil))
        view.show(transcript)
        XCTAssertFalse(tool.isAsking)
        XCTAssertEqual(tool.dot.state, .running)
        XCTAssertEqual(reply.wave?.state, .running)
    }

    private func key(_ code: UInt16) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                                       context: nil, characters: code == 36 ? "\r" : "\u{1b}",
                                       charactersIgnoringModifiers: code == 36 ? "\r" : "\u{1b}", isARepeat: false,
                                       keyCode: code))
    }
}
