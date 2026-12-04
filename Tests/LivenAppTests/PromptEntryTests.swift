import LivenAppCore
import XCTest

/// The prompt editor's keys and memory: which Return sends, which arrows walk the history, the walk that loses no
/// typing, the queue behind a running request, and what a scene keeps between launches.
final class PromptEntryTests: XCTestCase {
    func testReturnMakesANewLineAndShiftOrCommandReturnSends() {
        XCTAssertEqual(PromptKeys.enter(shift: false, command: false), .newline)
        XCTAssertEqual(PromptKeys.enter(shift: true, command: false), .submit)
        XCTAssertEqual(PromptKeys.enter(shift: false, command: true), .submit)
        XCTAssertEqual(PromptKeys.enter(shift: true, command: true), .submit)
        XCTAssertEqual(PromptKeys.enter(shift: true, command: false, option: true), .newline)
        XCTAssertEqual(PromptKeys.enter(shift: false, command: false, control: true), .newline)
    }

    func testAPlainArrowIsTheCaretsAndOptionOrCommandAtTheEdgeWalksTheHistory() {
        XCTAssertEqual(PromptKeys.arrow(option: false, command: false, atBoundary: true), .caret)
        XCTAssertEqual(PromptKeys.arrow(option: true, command: false, atBoundary: false), .history)
        XCTAssertEqual(PromptKeys.arrow(option: false, command: true, atBoundary: true), .history)
        XCTAssertEqual(PromptKeys.arrow(option: false, command: true, atBoundary: false), .caret)
        // Shift or Control is never the history: ⇧⌥ duplicates the line, ⇧⌘ selects to an end.
        XCTAssertEqual(PromptKeys.arrow(option: true, command: false, atBoundary: true, shift: true), .caret)
        XCTAssertEqual(PromptKeys.arrow(option: false, command: true, atBoundary: true, shift: true), .caret)
        XCTAssertEqual(PromptKeys.arrow(option: true, command: false, atBoundary: true, control: true), .caret)
    }

    func testAWalkGoesBackToTheOldestAndForwardToTheDraft() {
        var history = PromptHistory(["one", "two", "three"])
        XCTAssertNil(history.forward(current: "typing"))
        XCTAssertEqual(history.back(current: "typing"), "three")
        XCTAssertEqual(history.back(current: "three"), "two")
        XCTAssertEqual(history.back(current: "two"), "one")
        XCTAssertNil(history.back(current: "one"))
        XCTAssertEqual(history.forward(current: "one"), "two")
        XCTAssertEqual(history.forward(current: "two"), "three")
        XCTAssertEqual(history.forward(current: "three"), "typing")
        XCTAssertNil(history.forward(current: "typing"))
    }

    func testAWalkKeepsWhatWasTypedOverARecalledPrompt() {
        var history = PromptHistory(["one", "two"])
        XCTAssertEqual(history.back(current: ""), "two")
        XCTAssertEqual(history.back(current: "two, edited"), "one")
        XCTAssertEqual(history.forward(current: "one"), "two, edited")
        XCTAssertEqual(history.forward(current: "two, edited"), "")
        XCTAssertEqual(history.back(current: "a draft"), "two, edited")
        XCTAssertEqual(history.entries, ["one", "two"])
    }

    func testSendingAddsThePromptOnceAndStartsTheWalkOver() {
        var history = PromptHistory(["one"])
        XCTAssertEqual(history.back(current: "draft"), "one")
        history.sent("two")
        history.sent("two")
        XCTAssertEqual(history.entries, ["one", "two"])
        XCTAssertNil(history.forward(current: ""))
        XCTAssertEqual(history.back(current: ""), "two")
        XCTAssertEqual(history.forward(current: "two"), "")
        var long = PromptHistory()
        for i in 0..<(PromptHistory.limit + 5) { long.sent("prompt \(i)") }
        XCTAssertEqual(long.entries.count, PromptHistory.limit)
        XCTAssertEqual(long.entries.first, "prompt 5")
    }

    func testTheQueueSendsInOrderAndStopGivesItBackToTheEditor() {
        var queue = PromptQueue()
        XCTAssertNil(queue.next())
        queue.add("first")
        queue.add("second")
        XCTAssertEqual(queue.count, 2)
        XCTAssertEqual(queue.next(), "first")
        queue.add("third")
        XCTAssertEqual(queue.returned(over: "half typed"), "second\n\nthird\n\nhalf typed")
        XCTAssertEqual(queue.count, 0)
        XCTAssertEqual(queue.returned(over: ""), "")
    }

    func testASceneKeepsItsDraftAndItsHistory() {
        let suite = "liven-prompt-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let scene = URL(fileURLWithPath: "/tmp/scenes/a.toml"), other = URL(fileURLWithPath: "/tmp/scenes/b.toml")
        let settings = Settings(defaults)
        XCTAssertEqual(settings.promptDraft(for: scene), "")
        XCTAssertEqual(settings.promptHistory(for: scene).entries, [])
        settings.setPromptDraft("make it\nblue", for: scene)
        var history = PromptHistory()
        history.sent("add a disc")
        settings.setPromptHistory(history, for: scene)
        XCTAssertEqual(Settings(defaults).promptDraft(for: scene), "make it\nblue")
        XCTAssertEqual(Settings(defaults).promptHistory(for: scene).entries, ["add a disc"])
        XCTAssertEqual(Settings(defaults).promptDraft(for: other), "")
        settings.setPromptDraft("", for: scene)
        XCTAssertEqual(Settings(defaults).promptDraft(for: scene), "")
    }

    /// Keeping the draft at a keystroke, or the history at a send, is no change of a setting, so what the settings
    /// show is not rebuilt at every keystroke; a setting changed is one.
    func testKeepingThePromptsTextIsNoSettingsChange() {
        let suite = "liven-prompt-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let scene = URL(fileURLWithPath: "/tmp/scenes/a.toml")
        let settings = Settings(defaults)
        let watch = SettingsWatch(defaults)
        settings.setPromptDraft("Make the title", for: scene)
        XCTAssertFalse(watch.changed())
        settings.setPromptDraft("Make the title land", for: scene)
        XCTAssertFalse(watch.changed())
        settings.setPromptHistory(PromptHistory(["Make the title land"]), for: scene)
        XCTAssertFalse(watch.changed())
        settings.inspectorShown = !settings.inspectorShown
        XCTAssertTrue(watch.changed())
        XCTAssertFalse(watch.changed())
    }
}
