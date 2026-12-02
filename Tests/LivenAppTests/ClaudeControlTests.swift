import Underling
import LivenAppCore
import XCTest

/// Claude Code's control channel as Liven speaks it: the frames it writes, and the exchanges recorded from Claude Code
/// 2.1.325 on this machine, run as `claude -p --input-format stream-json --permission-prompt-tool stdio` in manual
/// mode with a Bash call that asks: one allowed, one denied, and one left waiting when the run was stopped. The
/// account and home folder in them are written as `someone`, and the `initialize` request's id as Liven's own, which
/// Claude Code echoes back as it was sent.
final class ClaudeControlTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/claude")
    let touch = "touch /tmp/liven-cap/work/made.txt"

    func lines(_ name: String) throws -> [String] {
        try String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8)
            .split(separator: "\n").map(String.init)
    }

    func events(_ name: String) throws -> [ClaudeStreamEvent] {
        var reader = ClaudeStreamReader()
        return try lines(name).flatMap { reader.read($0) }
    }

    func object(_ frame: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(frame.utf8)) as? [String: Any])
    }

    func asked(_ events: [ClaudeStreamEvent]) -> [PermissionRequest] {
        events.compactMap { if case .asked(let request) = $0 { return request } else { return nil } }
    }

    /// The frames are Tug's: the `initialize` request, then the prompt as a user message.
    func testTheRunStartsWithTheInitializeRequestThenThePromptAsAUserMessage() throws {
        let initialize = try object(ClaudeCode.initialize())
        XCTAssertEqual(initialize["type"] as? String, "control_request")
        XCTAssertEqual(initialize["request_id"] as? String, ClaudeCode.initializeID)
        XCTAssertEqual((initialize["request"] as? [String: Any])?["subtype"] as? String, "initialize")

        let message = try object(ClaudeCode.message("Make the die red."))
        XCTAssertEqual(message["type"] as? String, "user")
        XCTAssertTrue(message["parent_tool_use_id"] is NSNull)
        let content = try XCTUnwrap((message["message"] as? [String: Any])?["content"] as? [[String: Any]])
        XCTAssertEqual(content.count, 1)
        XCTAssertEqual(content[0]["type"] as? String, "text")
        XCTAssertEqual(content[0]["text"] as? String, "Make the die red.")
        XCTAssertFalse(ClaudeCode.initialize().contains("\n"), "a frame is one line")
        XCTAssertFalse(ClaudeCode.message("two\nlines").contains("\n"), "a frame is one line, whatever the prompt holds")
    }

    /// Claude Code answers `initialize` before the turn, with the models it offers; the reader reports it once.
    func testTheHandshakeIsReadBeforeTheTurnWithTheModelsOffered() throws {
        let events = try events("control-allow.jsonl")
        guard case .initialized(let text)? = events.first else { return XCTFail("the handshake is not the first event") }
        let response = try object(text)
        let models = try XCTUnwrap(response["models"] as? [[String: Any]])
        XCTAssertEqual(models.first?["value"] as? String, "default")
        XCTAssertTrue(models.contains { $0["value"] as? String == "opus" })
        XCTAssertEqual(events.filter { if case .initialized = $0 { return true } else { return false } }.count, 1)
        // Any other control response, such as one to a request of Claude Code's own, is not the handshake.
        var reader = ClaudeStreamReader()
        XCTAssertEqual(reader.read(#"{"type":"control_response","response":{"subtype":"success","request_id":"other","response":{}}}"#), [])
    }

    /// A Bash call that asks arrives as a request naming the tool, its input and its call; allowed, it runs with the
    /// input it asked for, and the call finishes as it would have unasked.
    func testAnAllowedRequestRunsTheCall() throws {
        let events = try events("control-allow.jsonl")
        let requests = asked(events)
        XCTAssertEqual(requests.count, 1)
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.tool, "Bash")
        XCTAssertEqual(try object(request.input)["command"] as? String, touch)
        XCTAssertEqual(request.blockedPath, "/tmp/liven-cap/work/made.txt")
        let call = try XCTUnwrap(request.toolUseID)

        let answer = try object(ClaudeCode.answer(request, .allow))
        XCTAssertEqual(answer["type"] as? String, "control_response")
        let outer = try XCTUnwrap(answer["response"] as? [String: Any])
        XCTAssertEqual(outer["subtype"] as? String, "success")
        XCTAssertEqual(outer["request_id"] as? String, request.id)
        let inner = try XCTUnwrap(outer["response"] as? [String: Any])
        XCTAssertEqual(inner["behavior"] as? String, "allow")
        XCTAssertEqual((inner["updatedInput"] as? [String: Any])?["command"] as? String, touch)

        XCTAssertTrue(events.contains(.turn(.toolFinished(id: call, result: "(Bash completed with no output)", failed: false))))
        guard case .finished? = events.last else { return XCTFail("the turn did not finish") }
    }

    /// Denied, the call does not run: Claude Code hands Liven's words back as its result, and the reply shows it as
    /// denied by you.
    func testADeniedRequestIsTheUsersRefusal() throws {
        let events = try events("control-deny.jsonl")
        let request = try XCTUnwrap(asked(events).first)
        let inner = try XCTUnwrap((try object(ClaudeCode.answer(request, .deny(ToolPresenting.Refusal.deniedMessage)))["response"]
                                   as? [String: Any])?["response"] as? [String: Any])
        XCTAssertEqual(inner["behavior"] as? String, "deny")
        XCTAssertEqual(inner["message"] as? String, ToolPresenting.Refusal.deniedMessage)
        XCTAssertNil(inner["updatedInput"])

        let call = try XCTUnwrap(request.toolUseID)
        let finished = events.compactMap { event -> (String?, Bool)? in
            if case .turn(.toolFinished(let id, let result, let failed)) = event, id == call { return (result, failed) }
            return nil
        }
        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(finished.first?.0, ToolPresenting.Refusal.deniedMessage)
        XCTAssertEqual(finished.first?.1, true)
        XCTAssertEqual(ToolPresenting.Refusal(finished.first?.0), .deniedByYou)
        guard case .finished? = events.last else { return XCTFail("the turn did not go on after the denial") }
    }

    /// Claude Code's question tool as Claude Code 2.1.332 asks it: read as a request, then as the assistant's choices,
    /// and answered allowed with its input and the answers beside it.
    func testTheQuestionToolIsReadAsChoicesAndAnsweredWithTheAnswers() throws {
        let line = #"{"type":"control_request","request_id":"92192186-1555-4d28-a6cf-97f89c1e9c5a","request":{"subtype":"can_use_tool","tool_name":"AskUserQuestion","display_name":"AskUserQuestion","input":{"questions":[{"question":"Which color do you prefer?","header":"Color","options":[{"label":"Red","description":"The color red."},{"label":"Blue","description":"The color blue."}],"multiSelect":false}]},"tool_use_id":"toolu_015u4JsPWZhvUhP3c6h4GK5b","requires_user_interaction":true}}"#
        var reader = ClaudeStreamReader()
        guard case .asked(let request)? = reader.read(line).first else { return XCTFail("the request was not read") }
        XCTAssertEqual(request.tool, Proposal.questionTool)
        XCTAssertEqual(request.toolUseID, "toolu_015u4JsPWZhvUhP3c6h4GK5b")
        let proposal = try XCTUnwrap(Proposal.read(question: request.inputObject, files: []))
        XCTAssertEqual(proposal.question, "Which color do you prefer?")
        XCTAssertEqual(proposal.choices, [.init(label: "Red", does: "The color red."), .init(label: "Blue", does: "The color blue.")])

        let answers = Proposal.answers(question: request.inputObject)
        let sent = try object(ClaudeCode.answer(request, .answered(answers)))
        var shown = try object(#"{"type":"control_response","response":{"subtype":"success","request_id":"92192186-1555-4d28-a6cf-97f89c1e9c5a","response":{"behavior":"allow","updatedInput":{"questions":[{"question":"Which color do you prefer?","header":"Color","options":[{"label":"Red","description":"The color red."},{"label":"Blue","description":"The color blue."}],"multiSelect":false}],"answers":{"Which color do you prefer?":"Blue"}}}}}"#)
        var response = try XCTUnwrap(shown["response"] as? [String: Any])
        var inner = try XCTUnwrap(response["response"] as? [String: Any])
        var input = try XCTUnwrap(inner["updatedInput"] as? [String: Any])
        input["answers"] = ["Which color do you prefer?": Proposal.shown]
        inner["updatedInput"] = input
        response["response"] = inner
        shown["response"] = response
        XCTAssertEqual(sent as NSDictionary, shown as NSDictionary)
    }

    /// A request still waiting when the turn is stopped is denied, once, and waits no more; one answered or withdrawn
    /// is not answered again.
    func testARequestStillWaitingWhenTheTurnStopsIsDenied() throws {
        let events = try events("control-wait.jsonl")
        guard case .asked(let request)? = events.last else { return XCTFail("the run did not end waiting on a request") }
        XCTAssertFalse(events.contains { if case .finished = $0 { return true } else { return false } })

        var pending = PendingRequests()
        pending.ask(request)
        pending.ask(request)
        XCTAssertEqual(pending.waiting, [request])
        let denials = pending.denyAll(ClaudeCode.stopped)
        XCTAssertEqual(denials.count, 1)
        let inner = try XCTUnwrap((try object(denials[0])["response"] as? [String: Any])?["response"] as? [String: Any])
        XCTAssertEqual(inner["behavior"] as? String, "deny")
        XCTAssertEqual(ToolPresenting.Refusal(inner["message"] as? String), .deniedByYou)
        XCTAssertTrue(pending.waiting.isEmpty)
        XCTAssertEqual(pending.denyAll(ClaudeCode.stopped), [])

        pending.ask(request)
        XCTAssertTrue(pending.settle(request.id))
        XCTAssertFalse(pending.settle(request.id), "an answer is sent once")
        XCTAssertEqual(pending.denyAll(ClaudeCode.stopped), [])

        var reader = ClaudeStreamReader()
        XCTAssertEqual(reader.read(#"{"type":"control_cancel_request","request_id":"\#(request.id)"}"#), [.withdrawn(request.id)])
        XCTAssertEqual(reader.read(#"{"type":"control_request","request_id":"r","request":{"subtype":"interrupt"}}"#), [],
                       "a request that is not about a tool call is not asked")
    }

    /// With nobody to ask, a request is denied in words the reply shows as not allowed, not as the user's.
    func testARequestNobodyCanAnswerIsNotAllowed() {
        XCTAssertEqual(ToolPresenting.Refusal(ClaudeCode.unasked), .notAllowed)
    }

    /// A request is put to the user with its command in full and three answers; Always Allow keeps the exact command,
    /// and the one file outside the scene's folder it was asked about for.
    func testARequestIsAskedWithItsCommandInFullAndThreeAnswers() throws {
        let request = try XCTUnwrap(asked(try events("control-allow.jsonl")).first)
        let ask = PermissionAsking.ask(request)
        XCTAssertEqual(ask.word, "needs your approval")
        XCTAssertEqual(ask.detail, touch, "the command, not the path it is blocked on")
        XCTAssertEqual(ask.choices.map(\.title), ["Allow", "Deny", "Always Allow for This Movie"])
        XCTAssertEqual(ask.defaultChoice?.title, "Allow", "Return allows")
        XCTAssertEqual(ask.cancelChoice?.title, "Deny", "Escape denies")
        let kept = ["Bash(\(touch))", "Read(//tmp/liven-cap/work/made.txt)", "Edit(//tmp/liven-cap/work/made.txt)"]
        XCTAssertEqual(PermissionAsking.rules(request), kept)

        XCTAssertEqual(PermissionAsking.answer(request, choice: "allow").0, .allow)
        XCTAssertEqual(PermissionAsking.answer(request, choice: "allow").rules, [])
        let always = PermissionAsking.answer(request, choice: "always")
        XCTAssertEqual(always.0, .allow)
        XCTAssertEqual(always.rules, kept)
        let denied = PermissionAsking.answer(request, choice: "deny")
        XCTAssertEqual(denied.0, .deny(ToolPresenting.Refusal.deniedMessage))
        XCTAssertEqual(denied.rules, [])
        // Liven's words for a denial are known afterwards as the user's.
        guard case .deny(let words) = denied.0 else { return XCTFail() }
        XCTAssertEqual(ToolPresenting.Refusal(words), .deniedByYou)
    }

    /// A file call is asked about by its path, and kept as a rule from the root; a call no rule names exactly, or a
    /// command over several lines, is offered no Always Allow.
    func testAFileCallIsAskedByItsPathAndOtherCallsHaveNoAlwaysAllow() {
        let edit = PermissionRequest(id: "r1", tool: "Edit", input: #"{"file_path":"/tmp/scene/notes.md","new_string":"b","old_string":"a"}"#)
        XCTAssertEqual(PermissionAsking.detail(edit), "/tmp/scene/notes.md")
        XCTAssertEqual(PermissionAsking.rules(edit), ["Edit(//tmp/scene/notes.md)"])
        XCTAssertEqual(PermissionAsking.ask(edit).choices.count, 3)

        let fetch = PermissionRequest(id: "r2", tool: "WebFetch", input: #"{"url":"https://example.com"}"#)
        XCTAssertEqual(PermissionAsking.rules(fetch), [])
        XCTAssertEqual(PermissionAsking.ask(fetch).choices.map(\.id), ["allow", "deny"])
        XCTAssertEqual(PermissionAsking.detail(fetch), #"{"url":"https://example.com"}"#)

        let lines = PermissionRequest(id: "r3", tool: "Bash", input: #"{"command":"echo a\necho b"}"#)
        XCTAssertEqual(PermissionAsking.detail(lines), "echo a\necho b")
        XCTAssertEqual(PermissionAsking.rules(lines), [])
    }

    /// The rule Always Allow keeps is passed on the scene's next prompt, after Liven's own.
    func testAKeptRuleIsPassedOnTheNextPrompt() throws {
        var scene = SceneAI()
        scene.allow("Bash(\(touch))")
        scene.allow("Bash(\(touch))")
        XCTAssertEqual(scene.allowed, ["Bash(\(touch))"])
        let arguments = ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "", allowed: scene.allowed, checker: nil)
        let index = try XCTUnwrap(arguments.firstIndex(of: "--allowedTools"))
        XCTAssertTrue(arguments[index + 1].hasSuffix(",Bash(\(touch))"))
    }
}
