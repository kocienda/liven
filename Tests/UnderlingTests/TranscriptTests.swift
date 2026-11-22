import Underling
import XCTest

final class TranscriptTests: XCTestCase {
    private let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func sample() -> Transcript {
        var turn = Turn(prompt: "Make the **title** bigger", sent: sent, model: "claude-opus-5-5")
        turn.appendThinking("The title is ")
        turn.appendThinking("the first text.")
        turn.appendText("I'll make it ")
        turn.startTool(ToolCall(id: "tool-1", name: "Edit", target: "scene.liven", input: #"{"size":72}"#))
        turn.finishTool(id: "tool-1", result: "saved")
        turn.appendText("Done.")
        turn.appendText(" It is 72 now.")
        turn.finish(.finished, at: sent.addingTimeInterval(42.3), tokens: 12_345)
        var stopped = Turn(prompt: "And the colour", sent: sent.addingTimeInterval(60))
        stopped.startTool(ToolCall(id: "tool-2", name: "Bash", target: "liven check"))
        stopped.finish(.stopped, at: sent.addingTimeInterval(65))
        var failed = Turn(prompt: "Again", sent: sent.addingTimeInterval(70))
        failed.finish(.failed("The connection closed."), at: sent.addingTimeInterval(71))
        let running = Turn(prompt: "Once more", sent: sent.addingTimeInterval(80))
        return Transcript(turns: [turn, stopped, failed, running])
    }

    func testTheModelSurvivesARoundTripThroughJSON() throws {
        let transcript = sample()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(transcript)
        XCTAssertEqual(try JSONDecoder().decode(Transcript.self, from: data), transcript)
    }

    func testStreamedPiecesJoinTheirBlockAndAToolCallStartsANewOne() {
        let turn = sample().turns[0]
        XCTAssertEqual(turn.blocks.map(\.kind), [
            .thinking("The title is the first text."),
            .text("I'll make it "),
            .tool(ToolCall(id: "tool-1", name: "Edit", target: "scene.liven", input: #"{"size":72}"#,
                           result: "saved", state: .done)),
            .text("Done. It is 72 now."),
        ])
        XCTAssertEqual(turn.replyText, "I'll make it \n\nDone. It is 72 now.")
        XCTAssertEqual(turn.tokens, 12_345)
        XCTAssertEqual(turn.duration(), 42.3, accuracy: 0.0001)
    }

    func testEndingATurnEndsTheToolsStillRunning() {
        let turns = sample().turns
        guard case .tool(let call) = turns[1].blocks.first?.kind else { return XCTFail("no tool call") }
        XCTAssertEqual(call.state, .failed)
        XCTAssertEqual(turns[1].outcome, .stopped)
        XCTAssertEqual(turns[2].outcome, .failed("The connection closed."))
    }

    func testOnlyTheLastTurnCanBeRunning() {
        let transcript = sample()
        XCTAssertEqual(transcript.running?.prompt, "Once more")
        XCTAssertEqual(transcript.running?.start, transcript.running?.sent)
        XCTAssertEqual(transcript.running?.duration(at: sent.addingTimeInterval(83)) ?? 0, 3, accuracy: 0.0001)
        XCTAssertNil(Transcript(turns: Array(transcript.turns.dropLast())).running)
    }

    func testATurnTakesWhatItsConnectionReports() {
        var transcript = Transcript()
        transcript.apply(.text("before any turn"))
        XCTAssertTrue(transcript.turns.isEmpty)
        transcript.begin("Make it blue", at: sent)
        for event: TurnEvent in [
            .model("claude-opus-5-5"),
            .thinking(""), .thinking("Blue is "), .thinking("a colour."),
            .toolStarted(id: "t1", name: "Edit"),
            // A tool started twice, as a stream and its whole message both say, is one call.
            .toolStarted(id: "t1", name: "Edit"),
            .toolInput(id: "t1", input: #"{"file_path":"/s/a.liven"}"#, target: "a.liven"),
            .usage(Usage(input: 10, cacheWrite: 100, cacheRead: 0, output: 20)),
            .toolFinished(id: "t1", result: "saved", failed: false),
            .text("Made it "), .text("blue."),
            .usage(Usage(input: 5, cacheWrite: 0, cacheRead: 110, output: 7)),
            .window(200_000),
        ] { transcript.apply(event) }
        transcript.finish(.finished, at: sent.addingTimeInterval(3))
        transcript.apply(.text(" Late."))
        let turn = transcript.turns[0]
        XCTAssertEqual(turn.model, "claude-opus-5-5")
        XCTAssertEqual(turn.blocks.map(\.kind), [
            .thinking("Blue is a colour."),
            .tool(ToolCall(id: "t1", name: "Edit", target: "a.liven", input: #"{"file_path":"/s/a.liven"}"#, result: "saved", state: .done)),
            .text("Made it blue."),
        ])
        // The tokens are every request's, summed; what fills the window is the last request's.
        XCTAssertEqual(turn.tokens, 130 + 122)
        XCTAssertEqual(turn.context, 122)
        XCTAssertEqual(turn.window, 200_000)
        XCTAssertEqual(turn.duration(), 3, accuracy: 0.0001)
    }

    func testTheStateWordFollowsTheTurn() {
        let sent = self.sent
        XCTAssertEqual(UnderlingState(nil), .idle)
        var turn = Turn(prompt: "p", sent: sent)
        XCTAssertEqual(UnderlingState(turn), .waiting)
        turn.appendThinking("hm")
        // Thinking is work, and so is the time between one tool call and the next (the user's call, 2026-11-22,
        // reversing Waiting for both): only a turn with nothing back yet, or one asking the user, waits.
        XCTAssertEqual(UnderlingState(turn), .working)
        turn.appendText("Hello")
        XCTAssertEqual(UnderlingState(turn), .streaming)
        turn.startTool(ToolCall(id: "t", name: "Edit"))
        XCTAssertEqual(UnderlingState(turn), .working)
        turn.finishTool(id: "t", result: nil)
        XCTAssertEqual(UnderlingState(turn), .working)
        turn.finish(.finished, at: sent)
        XCTAssertEqual(UnderlingState(turn), .done)
        let turns = sample().turns
        XCTAssertEqual(UnderlingState(turns[1]), .stopped)
        XCTAssertEqual(UnderlingState(turns[2]), .error)
        XCTAssertEqual(UnderlingState.allCases.map(\.word),
                       ["Idle", "Sending", "Waiting", "Streaming", "Working", "Done", "Error", "Stopped"])
        XCTAssertEqual(UnderlingState.allCases.filter(\.isActive), [.sending, .waiting, .streaming, .working])
    }
}
