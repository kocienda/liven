import AppKit
@testable import Underling
import XCTest

final class RowsTests: XCTestCase {
    private let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testTheWaveRunsTugsLoopAndStandsInItsPoses() {
        XCTAssertEqual(UnderlingWave.scale(0, state: .running, elapsed: 0), 0.5)
        XCTAssertEqual(UnderlingWave.scale(1, state: .running, elapsed: 0), 1)
        // The outer bars peak a little before and after the middle one dips.
        XCTAssertEqual(UnderlingWave.scale(0, state: .running, elapsed: 0.3877 * 0.96), 1, accuracy: 1e-9)
        XCTAssertEqual(UnderlingWave.scale(1, state: .running, elapsed: 0.50 * 0.96), 0.5, accuracy: 1e-9)
        XCTAssertEqual(UnderlingWave.scale(2, state: .running, elapsed: 0.6123 * 0.96), 1, accuracy: 1e-9)
        // Halfway between two keyframes is halfway between their heights, and the loop comes round.
        XCTAssertEqual(UnderlingWave.scale(1, phase: 0.325), (1 + 0.8912) / 2, accuracy: 1e-9)
        XCTAssertEqual(UnderlingWave.scale(0, state: .running, elapsed: 0.96 + 0.3877 * 0.96), 1, accuracy: 1e-9)
        for state in [UnderlingWave.State.stopped, .aborted] {
            XCTAssertEqual((0..<3).map { UnderlingWave.scale($0, state: state) }, [0.5, 1, 0.5])
        }
        XCTAssertEqual((0..<3).map { UnderlingWave.scale($0, state: .completed) }, [1, 1, 1])
    }

    func testATurnEndsOnItsLine() {
        var turn = Turn(prompt: "p", sent: sent)
        XCTAssertNil(UnderlingEndLine(turn))
        turn.apply(.usage(Usage(input: 12_000, output: 345)))
        turn.finish(.finished, at: sent.addingTimeInterval(42.6))
        XCTAssertEqual(UnderlingEndLine(turn)?.text, "OK \u{2022} 42s \u{2022} 12.3K tokens")
        var stopped = Turn(prompt: "p", sent: sent)
        stopped.finish(.stopped, at: sent.addingTimeInterval(0.85))
        XCTAssertEqual(UnderlingEndLine(stopped)?.text, "Interrupted \u{2022} 0s \u{2022} \u{2013} tokens")
        var failed = Turn(prompt: "p", sent: sent)
        failed.finish(.failed("gone"), at: sent.addingTimeInterval(187))
        XCTAssertEqual(UnderlingEndLine(failed)?.badge, .error)
        XCTAssertEqual(UnderlingEndLine(failed)?.duration, "3m 07s")
    }

    func testARowNamesItsSpeakerAndItsTools() {
        var turn = Turn(prompt: "Make it **blue**", sent: sent)
        XCTAssertEqual(UnderlingRowText.name(turn, connection: "Claude Code"), "Claude Code")
        turn.model = "claude-opus-5-5"
        XCTAssertEqual(UnderlingRowText.name(turn, connection: "Claude Code"), "Opus 5.5")
        XCTAssertEqual(UnderlingRowText.tool(ToolCall(id: "t", name: "Edit", target: "scene.liven")), "Edit scene.liven")
        XCTAssertEqual(UnderlingRowText.tool(ToolCall(id: "t", name: "TodoWrite")), "TodoWrite")
        turn.appendText("Done.")
        XCTAssertEqual(UnderlingRowText.copy(turn, user: true), "Make it **blue**")
        XCTAssertEqual(UnderlingRowText.copy(turn, user: false), "Done.")
    }

    /// A prompt's Copy holds a link as its path in backticks, never its encoding.
    func testAPromptsCopyHoldsALinksPath() {
        let file = URL(fileURLWithPath: "/w/my notes.md")
        let turn = Turn(prompt: "read " + UnderlingLinks.text(for: file) + " now", sent: sent)
        XCTAssertEqual(UnderlingRowText.copy(turn, user: true), "read `/w/my notes.md` now")
    }

    func testEachPlaceCarriesItsCopy() {
        // A Copy stands in three places: a reply's row and a block's header carry none (the user's call, 2026-11-21,
        // reversing Tug's Copy on each: their words are selected and copied as any text is). A prompt has one on its
        // foot (the user's call, 2026-11-22, reversing the 11-21 call for the prompt alone: it is copied apart from
        // the reply).
        XCTAssertEqual(UnderlingCopyForm.Place.allCases, [.codeFence, .turnEnd, .prompt])
        XCTAssertEqual(UnderlingCopyForm.at(.codeFence), .icon)
        XCTAssertEqual(UnderlingCopyForm.at(.turnEnd), .iconAndWord)
        XCTAssertEqual(UnderlingCopyForm.at(.prompt), .iconAndWord)
        XCTAssertEqual(UnderlingCopyForm.icon.word, "")
        XCTAssertEqual(UnderlingCopyForm.iconAndWord.word, "COPY")
        for icon in UnderlingIcon.allCases {
            let image = icon.image(size: 13)
            XCTAssertTrue(image.isTemplate, "\(icon) is tinted by its view")
            XCTAssertEqual(image.size, NSSize(width: 13, height: 13))
            XCTAssertFalse(icon.path.isEmpty)
        }
    }

    func testTheListFollowsItsBottomUntilTheUserScrollsAway() {
        var follow = UnderlingFollow(slack: 60)
        XCTAssertTrue(follow.following)
        // Any scroll up leaves the bottom, even one that stays near it.
        follow.userScrolled(from: 0, to: 20)
        XCTAssertFalse(follow.following)
        follow.userScrolled(from: 20, to: 400)
        XCTAssertFalse(follow.following)
        // Back down, but not yet near enough.
        follow.userScrolled(from: 400, to: 100)
        XCTAssertFalse(follow.following)
        // Within 60 of the bottom takes it up again.
        follow.userScrolled(from: 100, to: 55)
        XCTAssertTrue(follow.following)
        follow.userScrolled(from: 55, to: 300)
        XCTAssertFalse(follow.following)
        follow.sent()
        XCTAssertTrue(follow.following)
        follow.userScrolled(from: 0, to: 0)
        XCTAssertTrue(follow.following)
    }

    func testTheListKeepsItsRowsAndDrawsAReplyAsItArrives() throws {
        let view = UnderlingTranscriptView()
        view.connectionName = "Claude Code"
        var transcript = Transcript()
        transcript.begin("Make the **title** bigger", at: sent)
        view.show(transcript)
        XCTAssertEqual(view.rows.count, 1)
        let reply = view.rows[0].reply
        XCTAssertEqual(view.rows[0].user.nameText, "You")
        // The user's row has no end line, only a reply's does; it ends on a foot whose Copy carries the prompt.
        XCTAssertNil(view.rows[0].user.endLine)
        let foot = try XCTUnwrap(view.rows[0].user.promptFoot)
        XCTAssertEqual(foot.copyButton.form, .iconAndWord)
        XCTAssertEqual(foot.copyButton.attributedTitle.string, "COPY")
        XCTAssertFalse(reply.subviews.contains { $0 is UnderlingCopyButton })
        XCTAssertEqual(reply.nameText, "Claude Code")
        XCTAssertNotNil(reply.wave)
        XCTAssertNil(reply.endLine)

        for event: TurnEvent in [.model("claude-opus-5-5"), .thinking("hm"), .toolStarted(id: "t1", name: "Edit"),
                                 .toolInput(id: "t1", input: "{}", target: "scene.liven"), .text("Made it ")] {
            transcript.apply(event)
        }
        view.show(transcript)
        XCTAssertTrue(view.rows[0].reply === reply)
        XCTAssertEqual(reply.nameText, "Opus 5.5")
        XCTAssertEqual(reply.parts.count, 3)
        let thinking = try XCTUnwrap(reply.parts[0].view as? UnderlingThinkingBlockView)
        let tool = try XCTUnwrap(reply.parts[1].view as? UnderlingToolBlockView)
        XCTAssertEqual(thinking.bodyText, "hm")
        XCTAssertTrue(thinking.isOpen, "thinking stands open while its turn runs")
        XCTAssertEqual(tool.headerText, "Edit scene.liven")
        XCTAssertEqual(tool.dot.state, .running)
        XCTAssertFalse(tool.isOpen)
        let words = try XCTUnwrap(reply.parts[2].view as? UnderlingMarkdownView)

        transcript.apply(.toolFinished(id: "t1", result: "saved", failed: false))
        transcript.apply(.text("72 pt."))
        transcript.apply(.usage(Usage(input: 1_000, output: 234)))
        transcript.finish(.finished, at: sent.addingTimeInterval(4.27))
        view.show(transcript)
        XCTAssertTrue(reply.parts[2].view === words)
        XCTAssertEqual(words.text, "Made it 72 pt.")
        XCTAssertEqual(tool.dot.state, .done)
        XCTAssertEqual(tool.resultText, "1 line")
        XCTAssertFalse(thinking.isOpen, "and folds when the turn ends")
        XCTAssertEqual(thinking.previewText, "hm")
        XCTAssertNil(reply.wave)
        XCTAssertEqual(reply.endLine?.shown, "OK \u{2022} 4s \u{2022} 1.2K tokens \u{2022}")
        XCTAssertEqual(reply.endLine?.copyButton.form, .iconAndWord, "the turn's end carries the icon and the word")
        XCTAssertEqual(reply.endLine?.copyButton.attributedTitle.string, "COPY")
        XCTAssertFalse(reply.stampText.isEmpty)
        // The line stands at the foot of the reply, under its words.
        XCTAssertTrue(reply.subviews.compactMap { $0 as? NSStackView }.first?.arrangedSubviews.last === reply.endLine)

        transcript.begin("Again", at: sent.addingTimeInterval(60))
        view.show(transcript)
        XCTAssertEqual(view.rows.count, 2)
        XCTAssertTrue(view.rows[0].reply === reply)
        XCTAssertNotNil(view.rows[1].reply.wave)
        view.show(Transcript())
        XCTAssertTrue(view.rows.isEmpty)
    }
}
