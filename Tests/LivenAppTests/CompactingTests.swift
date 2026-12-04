import Underling
import LivenAppCore
import XCTest

/// Compact Conversation: its words, when it is offered, how the prompt's `/compact` is read, what each connection is
/// sent and how what comes back sets CONTEXT.
final class CompactingTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/claude")

    func testThePromptsCommandIsReadWithItsFocus() {
        XCTAssertEqual(Compacting.focus(of: "/compact"), "")
        XCTAssertEqual(Compacting.focus(of: "  /compact  \n"), "")
        XCTAssertEqual(Compacting.focus(of: "/compact keep the cast decisions"), "keep the cast decisions")
        XCTAssertEqual(Compacting.focus(of: "/compact\nkeep the dog"), "keep the dog")
        // Anything else is a prompt like any other.
        XCTAssertNil(Compacting.focus(of: "/compaction"))
        XCTAssertNil(Compacting.focus(of: "please /compact"))
        XCTAssertNil(Compacting.focus(of: "compact the conversation"))
        XCTAssertEqual(Compacting.prompt(focus: ""), "/compact")
        XCTAssertEqual(Compacting.prompt(focus: " keep the dog "), "/compact keep the dog")
    }

    /// Edit's item is named once, and is offered only once there is a conversation and while no request runs; asked
    /// otherwise, the bar says why.
    func testTheCommandIsOfferedOnlyOverAConversationAtRest() {
        XCTAssertEqual(Compacting.title, "Compact Conversation")
        var transcript = Transcript()
        XCTAssertFalse(Compacting.enabled(prompting: false, transcript: transcript))
        XCTAssertEqual(Compacting.refusal(prompting: false, transcript: transcript), Compacting.nothing)
        transcript.begin("make it red", at: Date(timeIntervalSinceReferenceDate: 0))
        XCTAssertFalse(Compacting.enabled(prompting: true, transcript: transcript))
        XCTAssertEqual(Compacting.refusal(prompting: true, transcript: transcript), Compacting.busy)
        transcript.finish(.finished, at: Date(timeIntervalSinceReferenceDate: 1))
        XCTAssertTrue(Compacting.enabled(prompting: false, transcript: transcript))
        XCTAssertNil(Compacting.refusal(prompting: false, transcript: transcript))
    }

    /// Under Claude Code, `/compact`'s recorded stream reads as the counts before and after from its boundary; the
    /// result after it, whose usage is all zero, leaves CONTEXT at the count after, and the turn ends.
    func testClaudeCodesCompactionSetsContextToTheCountAfter() throws {
        let text = try String(contentsOf: fixtures.appendingPathComponent("compact-stream.jsonl"), encoding: .utf8)
        var reader = ClaudeStreamReader()
        let events = text.split(separator: "\n").flatMap { reader.read(String($0)) }
        XCTAssertTrue(events.contains(.turn(.compacted(before: 3825, after: 770))))
        XCTAssertFalse(events.contains { if case .turn(.usage) = $0 { return true } else { return false } })
        XCTAssertEqual(events.last, .finished(""))

        var transcript = Transcript()
        transcript.begin("make it red", at: Date(timeIntervalSinceReferenceDate: 0))
        transcript.apply(.usage(Usage(input: 10, cacheRead: 3800, output: 15)))
        transcript.finish(.finished, at: Date(timeIntervalSinceReferenceDate: 1))
        transcript.begin(Compacting.prompt(focus: ""), at: Date(timeIntervalSinceReferenceDate: 2))
        for case .turn(let part) in events { transcript.apply(part) }
        transcript.finish(.finished, at: Date(timeIntervalSinceReferenceDate: 3))
        XCTAssertEqual(transcript.turns.last?.context, 770)
        XCTAssertEqual(transcript.turns.last?.window, 1_000_000)
        XCTAssertEqual(UnderlingStatus(transcript).context, UnderlingStatus.context(used: 770, window: 1_000_000).0)
        // A boundary Claude Code makes of itself near the window's end reads the same way.
        let auto = #"{"type":"system","subtype":"compact_boundary","compact_metadata":{"trigger":"auto","pre_tokens":900000,"post_tokens":41000}}"#
        XCTAssertEqual(reader.read(auto), [.turn(.compacted(before: 900_000, after: 41_000))])
    }

    /// Under the API, a summary in the history's place tells the turn the counts, the summary's own tokens standing
    /// for the count after until the next request; one kept says why and leaves CONTEXT as it was.
    func testTheAPIsCompactionTellsTheTurnWhatCameOfIt() {
        XCTAssertEqual(ToolLoop.Compaction.compacted(before: 640_000, summary: 2_100).events, [.compacted(before: 640_000, after: 2_100)])
        XCTAssertEqual(ToolLoop.Compaction.kept("the summary ran past its length").events, [.text("The conversation was not compacted: the summary ran past its length.")])
        var turn = Turn(prompt: "/compact", sent: Date(timeIntervalSinceReferenceDate: 0), context: 640_000)
        turn.apply(.compacted(before: 640_000, after: nil))
        XCTAssertEqual(turn.context, 640_000)
        turn.apply(.compacted(before: 640_000, after: 2_100))
        XCTAssertEqual(turn.context, 2_100)
        // A compaction's request carries its focus and nothing else is asked of the prompt.
        let request = PromptRequest(prompt: "/compact the dog", scene: URL(fileURLWithPath: "/tmp/a.liven"), compaction: "the dog")
        XCTAssertEqual(request.compaction, "the dog")
        XCTAssertNil(PromptRequest(prompt: "make it red", scene: URL(fileURLWithPath: "/tmp/a.liven")).compaction)
    }

    /// An API turn sends the movie file and the Stage's picture only where they differ from the latest the
    /// conversation sent; one that says either is unchanged points further back; earlier turns are never touched; and
    /// after a compaction both go in full.
    func testAnAPITurnSendsTheFileAndThePictureOnlyWhenTheyChanged() {
        let scene = URL(fileURLWithPath: "/s/a.liven")
        let red = Data([1, 2, 3]), blue = Data([4, 5, 6])
        func turn(_ text: String, frame: Data?, after history: [[String: Any]]) -> [String: Any] {
            AnthropicAPI.userTurn(prompt: "p", scene: scene, text: text, context: PromptContext(frame: frame), history: history)
        }
        func words(_ turn: [String: Any]) -> String { ((turn["content"] as? [[String: Any]])?.last?["text"] as? String) ?? "" }
        func images(_ turn: [String: Any]) -> [String] {
            (turn["content"] as? [[String: Any]] ?? []).compactMap { ($0["source"] as? [String: Any])?["data"] as? String }
        }
        func reply() -> [String: Any] { ["role": "assistant", "content": [["type": "text", "text": "ok"]]] }
        let held = "It holds:\n\n```toml\nend = 1\n```\n\n"

        var history: [[String: Any]] = []
        let first = turn("end = 1\n", frame: red, after: history)
        XCTAssertTrue(words(first).hasPrefix("The movie file is `/s/a.liven`. " + held))
        XCTAssertEqual(images(first), [red.base64EncodedString()])
        history += [first, reply()]
        let frozen = words(first)

        // Nothing changed: neither goes again.
        let second = turn("end = 1\n", frame: red, after: history)
        XCTAssertTrue(words(second).hasPrefix("The movie file is `/s/a.liven`. " + AnthropicAPI.unchangedFile))
        XCTAssertTrue(words(second).contains(PromptContext.unchangedPicture))
        XCTAssertEqual(images(second), [])
        history += [second, reply()]

        // The file changed and the picture did not: the file goes, and the picture is still found two turns back.
        let third = turn("end = 2\n", frame: red, after: history)
        XCTAssertTrue(words(third).contains("```toml\nend = 2\n```"))
        XCTAssertEqual(images(third), [])
        history += [third, reply()]

        // The picture changed and the file did not.
        let fourth = turn("end = 2\n", frame: blue, after: history)
        XCTAssertTrue(words(fourth).hasPrefix("The movie file is `/s/a.liven`. " + AnthropicAPI.unchangedFile))
        XCTAssertEqual(images(fourth), [blue.base64EncodedString()])
        XCTAssertFalse(words(fourth).contains(PromptContext.unchangedPicture))
        history += [fourth, reply()]
        XCTAssertEqual(words(history[0]), frozen)

        // Back to an earlier file is a change from the latest copy.
        XCTAssertTrue(words(turn("end = 1\n", frame: blue, after: history)).hasPrefix("The movie file is `/s/a.liven`. " + held))

        // After a compaction the history is the summary alone, and both go in full.
        let compacted: [[String: Any]] = [["role": "assistant", "content": [["type": "compaction", "content": "summary"]]]]
        let fresh = turn("end = 2\n", frame: blue, after: compacted)
        XCTAssertTrue(words(fresh).contains("```toml\nend = 2\n```"))
        XCTAssertEqual(images(fresh), [blue.base64EncodedString()])
        // A movie saved under another name is another file.
        XCTAssertTrue(words(AnthropicAPI.userTurn(prompt: "p", scene: URL(fileURLWithPath: "/s/b.liven"), text: "end = 2\n", history: history)).contains("It holds:"))

        // The model changed the file after the last copy and the user undid it: the file is the copy's text again, but
        // the model last knew its own edit, so both go in full.
        func call(_ name: String) -> [[String: Any]] {
            [["role": "assistant", "content": [["type": "tool_use", "id": "t", "name": name, "input": [:] as [String: Any]]]],
             ["role": "user", "content": [["type": "tool_result", "tool_use_id": "t", "content": "ok"]]], reply()]
        }
        let undone = turn("end = 2\n", frame: blue, after: history + call("replace_in_scene"))
        XCTAssertTrue(words(undone).contains("```toml\nend = 2\n```"))
        XCTAssertEqual(images(undone), [blue.base64EncodedString()])
        // A frame the model drew is the last picture above, so the Stage's goes again; the file still stands.
        let drawn = turn("end = 2\n", frame: blue, after: history + call("draw_frame"))
        XCTAssertTrue(words(drawn).hasPrefix("The movie file is `/s/a.liven`. " + AnthropicAPI.unchangedFile))
        XCTAssertEqual(images(drawn), [blue.base64EncodedString()])
    }

    /// A compaction leaves one divider row where it happened, saying the counts before and after; every turn stays,
    /// and the row is saved and loaded with the transcript.
    func testACompactionLeavesADividerRowThatIsSavedWithTheTranscript() throws {
        XCTAssertEqual(UnderlingCompactionLine.text(before: 474_600, after: 41_000), "Compacted \u{00B7} 474.6K \u{2192} 41.0K")
        XCTAssertEqual(UnderlingCompactionLine.text(before: 640_000, after: nil), "Compacted \u{00B7} 640.0K \u{2192} \(UnderlingFormat.unknown)")

        var transcript = Transcript()
        transcript.begin("make it red", at: Date(timeIntervalSinceReferenceDate: 0))
        transcript.apply(.text("Done."))
        transcript.finish(.finished, at: Date(timeIntervalSinceReferenceDate: 1))
        transcript.begin(Compacting.prompt(focus: ""), at: Date(timeIntervalSinceReferenceDate: 2))
        transcript.apply(.compacted(before: 152_465, after: 2_279))
        transcript.finish(.finished, at: Date(timeIntervalSinceReferenceDate: 3))
        // Claude Code's own compaction in the middle of a reply stands between what came before it and after.
        transcript.begin("now blue", at: Date(timeIntervalSinceReferenceDate: 4))
        transcript.apply(.text("Working."))
        transcript.apply(.compacted(before: 900_000, after: 41_000))
        transcript.apply(.text("Blue."))
        transcript.finish(.finished, at: Date(timeIntervalSinceReferenceDate: 5))

        XCTAssertEqual(transcript.turns.count, 3)
        XCTAssertEqual(transcript.turns[0].replyText, "Done.")
        XCTAssertEqual(transcript.turns[1].blocks.map(\.kind), [.compaction(before: 152_465, after: 2_279)])
        XCTAssertEqual(transcript.turns[2].blocks.map(\.kind), [.text("Working."), .compaction(before: 900_000, after: 41_000), .text("Blue.")])
        XCTAssertEqual(transcript.turns[2].replyText, "Working.\n\nBlue.")

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("liven-compacting-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = TranscriptStore(root: root)
        let scene = URL(fileURLWithPath: "/work/compact.liven")
        let saved = try store.save(transcript, for: scene)
        XCTAssertEqual(store.load(for: scene), saved)
        XCTAssertEqual(store.load(for: scene).turns.map { $0.blocks.map(\.kind) }, transcript.turns.map { $0.blocks.map(\.kind) })
    }
}
