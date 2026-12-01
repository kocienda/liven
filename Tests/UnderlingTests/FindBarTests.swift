import AppKit
@testable import Underling
import XCTest

/// The find bar over the prompt's entry: its count, its highlights, its commands and the options it keeps.
@MainActor
final class FindBarTests: XCTestCase {
    private var saved: UserDefaults!

    override func setUp() {
        super.setUp()
        saved = UnderlingFindState.defaults
        let suite = "FindBarTests-\(UUID().uuidString)"
        UnderlingFindState.defaults = UserDefaults(suiteName: suite)!
        UnderlingFindState.defaults.removePersistentDomain(forName: suite)
        UnderlingFindState.pattern = ""
        UnderlingFindState.replacement = ""
    }

    override func tearDown() {
        UnderlingFindState.defaults = saved
        UnderlingFindState.pattern = ""
        UnderlingFindState.replacement = ""
        super.tearDown()
    }

    private func entry(_ text: String) -> UnderlingEntryTextView {
        let view = UnderlingEntryView().textView
        view.string = text
        view.setSelectedRange(NSRange(location: 0, length: 0))
        return view
    }

    private func item(_ command: UnderlingFindCommand) -> NSMenuItem {
        let item = NSMenuItem(title: command.title, action: UnderlingFindCommand.action, keyEquivalent: "")
        item.representedObject = command.rawValue
        return item
    }

    func testTheCountSays() {
        typealias S = UnderlingFindState
        XCTAssertEqual(S.countText(.none, problem: nil, pattern: ""), "")
        XCTAssertEqual(S.countText(.none, problem: nil, pattern: "x"), "No matches")
        XCTAssertEqual(S.countText(.init(count: 1, current: nil, capped: false), problem: nil, pattern: "x"), "1 match")
        XCTAssertEqual(S.countText(.init(count: 4, current: nil, capped: false), problem: nil, pattern: "x"), "4 matches")
        XCTAssertEqual(S.countText(.init(count: 4, current: 1, capped: false), problem: nil, pattern: "x"), "2 of 4")
        XCTAssertEqual(S.countText(.init(count: 5000, current: 0, capped: true), problem: nil, pattern: "x"), "1 of 5000+")
        XCTAssertEqual(S.countText(.none, problem: "bad", pattern: "("), "Not valid")
    }

    func testTheOptionsAreKept() {
        XCTAssertEqual(UnderlingFindState.options, .init())
        UnderlingFindState.options = .init(caseSensitive: true, wholeWord: false, regex: true)
        XCTAssertEqual(UnderlingFindState.options, .init(caseSensitive: true, wholeWord: false, regex: true))
    }

    func testWhichCommandsAreEnabled() {
        let view = entry("one two one")
        XCTAssertTrue(view.validateMenuItem(item(.find)))
        XCTAssertTrue(view.validateMenuItem(item(.findAndReplace)))
        // Nothing to find yet, and nothing selected to find.
        XCTAssertFalse(view.validateMenuItem(item(.findNext)))
        XCTAssertFalse(view.validateMenuItem(item(.replaceAll)))
        XCTAssertFalse(view.validateMenuItem(item(.useSelection)))
        view.setSelectedRange(NSRange(location: 0, length: 3))
        view.performFindCommand(item(.useSelection))
        XCTAssertEqual(UnderlingFindState.pattern, "one")
        XCTAssertTrue(view.validateMenuItem(item(.findNext)))
        XCTAssertTrue(view.validateMenuItem(item(.replaceAll)))
        view.isEditable = false
        XCTAssertFalse(view.validateMenuItem(item(.replaceAll)))
        XCTAssertTrue(view.validateMenuItem(item(.findNext)))
        // Under a regular expression the selection is found as written.
        UnderlingFindState.options = .init(regex: true)
        view.string = "a.b"
        view.setSelectedRange(NSRange(location: 0, length: 3))
        view.performFindCommand(item(.useSelection))
        XCTAssertEqual(UnderlingFindState.pattern, "a\\.b")
    }

    func testTheBarCountsAndHighlights() {
        UnderlingFindState.pattern = "one"
        let view = entry("one two one")
        view.performFindCommand(item(.find))
        XCTAssertTrue(view.finder.isShown)
        XCTAssertFalse(view.finder.bar.showsReplace)
        XCTAssertEqual(view.finder.highlightedRanges, [NSRange(location: 0, length: 3), NSRange(location: 8, length: 3)])
        XCTAssertEqual(view.finder.bar.count.stringValue, "2 matches")
        view.performFindCommand(item(.findNext))
        XCTAssertEqual(view.selectedRange(), NSRange(location: 0, length: 3))
        view.finder.update()
        XCTAssertEqual(view.finder.bar.count.stringValue, "1 of 2")
        view.performFindCommand(item(.findNext))
        XCTAssertEqual(view.selectedRange(), NSRange(location: 8, length: 3))
        view.performFindCommand(item(.findPrevious))
        XCTAssertEqual(view.selectedRange(), NSRange(location: 0, length: 3))
        view.finder.close()
        XCTAssertFalse(view.finder.isShown)
        XCTAssertEqual(view.finder.highlightedRanges, [])
    }

    func testReplaceAllWithAGroupIsOneEdit() {
        UnderlingFindState.options = .init(regex: true)
        UnderlingFindState.pattern = "(\\w)-(\\w)"
        UnderlingFindState.replacement = "$2+$1"
        let view = entry("a-b c-d")
        let changed = expectation(forNotification: NSText.didChangeNotification, object: view)
        changed.expectedFulfillmentCount = 1
        changed.assertForOverFulfill = true
        view.performFindCommand(item(.replaceAll))
        wait(for: [changed], timeout: 1)
        XCTAssertEqual(view.string, "b+a d+c")
        // Replace replaces the selected match, or the next, and selects the one after it.
        UnderlingFindState.options = .init()
        UnderlingFindState.pattern = "+"
        UnderlingFindState.replacement = "="
        view.setSelectedRange(NSRange(location: 0, length: 0))
        view.performFindCommand(item(.replace))
        XCTAssertEqual(view.string, "b=a d+c")
        XCTAssertEqual(view.selectedRange(), NSRange(location: 5, length: 1))
    }

    func testTheReplaceRowShowsForReplace() {
        let view = entry("x")
        view.performFindCommand(item(.findAndReplace))
        XCTAssertTrue(view.finder.bar.showsReplace)
        XCTAssertEqual(view.finder.bar.frame.height, 2 * UnderlingFindBar.rowHeight + 4)
        XCTAssertEqual(view.finder.barHeight, 2 * UnderlingFindBar.rowHeight + 4)
    }
}
