import Underling
@testable import LivenAppCore
import XCTest

/// The conversation kept with a scene's transcript, and what Save As… and Clear Transcript do to the scene's folder.
final class ConversationStoreTests: XCTestCase {
    var temporary: URL!
    var store: TranscriptStore!

    override func setUpWithError() throws {
        temporary = FileManager.default.temporaryDirectory.appendingPathComponent("liven-conversation-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        store = TranscriptStore(root: temporary.appendingPathComponent("root"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: temporary)
    }

    func testTheSessionAndTheAPIHistoryAreKeptWithTheTranscript() throws {
        let scene = temporary.appendingPathComponent("hello.liven")
        XCTAssertTrue(store.loadConversation(for: scene).isEmpty)
        let history: [[String: Any]] = [["role": "user", "content": "bigger"],
                                        ["role": "assistant", "content": [["type": "text", "text": "Done."]]]]
        try store.saveConversation(Conversation(claudeSession: "8f6dde47-20e5-4bb6-bc62-05d36b72ade4", apiHistory: history), for: scene)
        let loaded = store.loadConversation(for: scene)
        XCTAssertEqual(loaded.claudeSession, "8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        XCTAssertEqual(try JSONSerialization.data(withJSONObject: loaded.apiHistory, options: .sortedKeys),
                       try JSONSerialization.data(withJSONObject: history, options: .sortedKeys))
        // A conversation with nothing to go on with is no file.
        try store.saveConversation(Conversation(), for: scene)
        XCTAssertTrue(store.loadConversation(for: scene).isEmpty)
    }

    func testACompactionBlockIsKeptByteForByteWithTheConversation() throws {
        let scene = temporary.appendingPathComponent("hello.liven")
        let block: [String: Any] = ["type": "compaction", "content": "Summary: the block is 60 pixels square.", "signature": "EuYBCkQYcompact"]
        let history: [[String: Any]] = [["role": "assistant", "content": [block]],
                                        ["role": "user", "content": "now make it blue"],
                                        ["role": "assistant", "content": [["type": "compaction", "content": NSNull()], ["type": "text", "text": "Done."]]]]
        try store.saveConversation(Conversation(apiHistory: history), for: scene)
        let loaded = store.loadConversation(for: scene)
        XCTAssertEqual(try JSONSerialization.data(withJSONObject: loaded.apiHistory, options: .sortedKeys),
                       try JSONSerialization.data(withJSONObject: history, options: .sortedKeys))
        let first = try XCTUnwrap((loaded.apiHistory.first?["content"] as? [[String: Any]])?.first)
        XCTAssertEqual(first as NSDictionary, block as NSDictionary)
    }

    func testSaveAsStartsTheNewSceneWithACopyOfTheTranscriptAndItsPictures() throws {
        let scene = temporary.appendingPathComponent("hello.liven"), other = temporary.appendingPathComponent("copy.liven")
        let drawn = temporary.appendingPathComponent("frame.png")
        try Data([1, 2, 3]).write(to: drawn)
        var transcript = Transcript()
        transcript.begin("show me")
        transcript.apply(.toolStarted(id: "t1", name: "draw_frame"))
        transcript.apply(.toolPresented(id: "t1", ToolPresentation(title: "Draw frame at 1 s", body: .image(path: drawn.path))))
        transcript.finish(.finished)
        let saved = try store.save(transcript, for: scene)
        try store.saveConversation(Conversation(claudeSession: "s"), for: scene)
        try store.saveSceneAI(SceneAI(allowed: ["Bash(grep -n ink \(scene.standardizedFileURL.path))", "Read"]), for: scene)

        try store.copy(from: scene, to: other)
        let copied = store.load(for: other)
        XCTAssertEqual(copied.turns.map(\.prompt), ["show me"])
        guard case .tool(let call)? = copied.turns.first?.blocks.first?.kind else { return XCTFail("no call") }
        let picture = store.picturesFolder(for: other).appendingPathComponent("t1.png")
        XCTAssertEqual(call.presentation?.body, .image(path: picture.path), "the copy shows its own picture")
        XCTAssertEqual(try Data(contentsOf: picture), Data([1, 2, 3]))
        XCTAssertEqual(store.loadConversation(for: other).claudeSession, "s")
        XCTAssertTrue(store.loadConversation(for: other).claudeForks, "the copy forks the session rather than sharing it")
        XCTAssertFalse(store.loadConversation(for: scene).claudeForks, "the scene copied from goes on in its own")
        // The conversation goes on about the copy: the scene it was copied from is named as one it has left, and the
        // allow rules that named that scene name the copy.
        XCTAssertEqual(store.loadConversation(for: other).formerScenes, [scene.standardizedFileURL.path])
        XCTAssertEqual(store.loadConversation(for: scene).formerScenes, [])
        XCTAssertEqual(store.loadSceneAI(for: other).allowed, ["Bash(grep -n ink \(other.standardizedFileURL.path))", "Read"])
        // Saved again, and back to the first name: the left files gather, and the scene itself is never among them.
        let third = temporary.appendingPathComponent("third.liven")
        try store.copy(from: other, to: third)
        XCTAssertEqual(store.loadConversation(for: third).formerScenes, [scene, other].map(\.standardizedFileURL.path))
        try store.copy(from: third, to: scene)
        XCTAssertEqual(store.loadConversation(for: scene).formerScenes, [other, third].map(\.standardizedFileURL.path))
        XCTAssertEqual(try String(contentsOf: store.folder(for: other).appendingPathComponent("scene.txt"), encoding: .utf8),
                       other.standardizedFileURL.path + "\n")
        // The scene it was copied from keeps its own.
        XCTAssertEqual(store.load(for: scene), saved)
    }

    func testClearTranscriptRemovesTheScenesFolder() throws {
        let scene = temporary.appendingPathComponent("hello.liven")
        var transcript = Transcript()
        transcript.begin("p")
        transcript.finish(.finished)
        try store.save(transcript, for: scene)
        try store.saveConversation(Conversation(claudeSession: "s"), for: scene)
        store.clear(for: scene)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(for: scene).path))
        XCTAssertEqual(store.load(for: scene), Transcript())
        XCTAssertTrue(store.loadConversation(for: scene).isEmpty)
    }
}

/// A Claude Code session kept from before is resumed, and one Claude Code no longer has is begun again.
@MainActor
final class ResumingTests: XCTestCase {
    var temporary: URL!
    var suite: String!

    override func setUpWithError() throws {
        temporary = FileManager.default.temporaryDirectory.appendingPathComponent("liven-resume-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        suite = "liven-resume-\(UUID().uuidString)"
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: temporary)
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testAKeptSessionIsResumedAndAForgottenOneBegunAgain() {
        let connection = ClaudeCodeConnection(reference: nil, checker: nil)
        XCTAssertNil(connection.resumable, "nothing to keep before a session has begun")
        connection.resume("8F6DDE47-20E5-4BB6-BC62-05D36B72ADE4")
        XCTAssertEqual(connection.resumable, "8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        let pictures = connection.picturesFolder
        connection.forget()
        XCTAssertNil(connection.resumable)
        XCTAssertNotEqual(connection.session.uuidString.lowercased(), "8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        XCTAssertEqual(connection.picturesFolder, pictures, "the pictures folder outlives the session")
        // Another scene's session is kept as one still to fork until a prompt has forked it.
        connection.resume("8F6DDE47-20E5-4BB6-BC62-05D36B72ADE4", fork: true)
        XCTAssertEqual(connection.resumable, "8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        XCTAssertTrue(connection.forks)
        XCTAssertNotEqual(connection.session.uuidString.lowercased(), "8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        connection.forget()
        XCTAssertNil(connection.resumable)
        XCTAssertFalse(connection.forks)
    }

    func testALostSessionReadsAsLost() {
        // What Claude Code answers, as a result line, when asked to resume a session it does not have.
        var reader = ClaudeStreamReader()
        let line = #"{"type":"result","subtype":"error_during_execution","is_error":true,"num_turns":0,"errors":["No conversation found with session ID: 00000000-0000-4000-8000-000000000000"]}"#
        guard case .failed(let message)? = reader.read(line).last else { return XCTFail("no failure") }
        XCTAssertTrue(ClaudeCode.lostSession(message))
        XCTAssertFalse(ClaudeCode.lostSession("Claude Code stopped after its limit of turns."))
    }

    func testAPromptOnALostSessionBeginsANewOneAndSaysSo() async throws {
        // A stand-in for `claude` on the control channel: it reads its two frames, the `initialize` request and the
        // prompt, answers the first, has no session to resume, and begins the one it is given. Its standard input stays
        // open until it has answered, as the real one's does.
        let claude = temporary.appendingPathComponent("claude")
        let script = """
        #!/bin/sh
        read -r initialize; read -r prompt
        echo '{"type":"control_response","response":{"subtype":"success","request_id":"liven-initialize","response":{"models":[]}}}'
        resume=""; session=""
        while [ $# -gt 0 ]; do
          case "$1" in --resume) resume="$2";; --session-id) session="$2";; esac
          shift
        done
        if [ -n "$resume" ]; then
          echo '{"type":"result","subtype":"error_during_execution","is_error":true,"errors":["No conversation found with session ID: '"$resume"'"]}'
          exit 1
        fi
        echo '{"type":"system","subtype":"init","session_id":"'"$session"'","model":"claude-opus-5-5"}'
        echo '{"type":"result","subtype":"success","is_error":false,"result":"Hello again."}'
        """
        try Data(script.utf8).write(to: claude)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: claude.path)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.set(claude.path, forKey: Settings.claudePathKey)
        let connection = ClaudeCodeConnection(settings: Settings(defaults), reference: nil, checker: nil)
        defer { connection.discardPictures() }
        connection.resume("00000000-0000-4000-8000-000000000000")

        final class Heard: @unchecked Sendable {
            let lock = NSLock()
            var events: [TurnEvent] = []
            func add(_ event: TurnEvent) { lock.lock(); events.append(event); lock.unlock() }
        }
        let heard = Heard()
        let scene = temporary.appendingPathComponent("hello.liven")
        try await connection.send(PromptRequest(prompt: "hi", scene: scene)) { heard.add($0) }
        let texts = heard.events.compactMap { event -> String? in
            if case .text(let text) = event { return text } else { return nil }
        }
        XCTAssertEqual(texts.first, ClaudeCode.forgotten)
        XCTAssertEqual(texts.last, "Hello again.")
        XCTAssertNotNil(connection.resumable)
        XCTAssertNotEqual(connection.resumable, "00000000-0000-4000-8000-000000000000")
    }
}
