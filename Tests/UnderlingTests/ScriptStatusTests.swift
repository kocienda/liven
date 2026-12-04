import AppKit
@testable import Underling
import XCTest

/// The Script's own furniture: the status line's words, the current line's band and the spaces and tabs drawn on request.
@MainActor
final class ScriptStatusTests: XCTestCase {
    private var saved: UserDefaults!
    private var suite = ""

    override func setUp() {
        super.setUp()
        saved = UnderlingInvisibles.defaults
        suite = "ScriptStatusTests-\(UUID().uuidString)"
        UnderlingInvisibles.defaults = UserDefaults(suiteName: suite)!
    }

    override func tearDown() {
        UnderlingInvisibles.defaults.removePersistentDomain(forName: suite)
        UnderlingInvisibles.defaults = saved
        super.tearDown()
    }

    func testTheCounts() {
        XCTAssertTrue(UnderlingScriptStatus.counts(of: "") == (1, 0, 0))
        XCTAssertTrue(UnderlingScriptStatus.counts(of: "Hello, world.\nIt's me — again.\n") == (3, 5, 31))
        // A character is what a reader counts, an accent and its letter one.
        XCTAssertEqual(UnderlingScriptStatus.counts(of: "cafe\u{301}").characters, 4)
    }

    func testThePlace() {
        let text = "one\ntwo three\n"
        XCTAssertTrue(UnderlingScriptStatus.place(of: NSRange(location: 0, length: 0), in: text) == (1, 1, 0))
        XCTAssertTrue(UnderlingScriptStatus.place(of: NSRange(location: 8, length: 0), in: text) == (2, 5, 0))
        XCTAssertTrue(UnderlingScriptStatus.place(of: NSRange(location: 14, length: 0), in: text) == (3, 1, 0))
        // The caret of a selection is its end, where the next key acts.
        XCTAssertTrue(UnderlingScriptStatus.place(of: NSRange(location: 4, length: 3), in: text) == (2, 4, 3))
    }

    func testTheWords() {
        let status = UnderlingScriptStatus(line: 12, column: 3, selected: 0, lines: 1204, words: 1, characters: 5000)
        XCTAssertEqual(status.placeText, "Line 12, Column 3")
        XCTAssertEqual(status.countsText, "1,204 lines   1 word   5,000 characters")
        var selected = status
        selected.selected = 1
        XCTAssertEqual(selected.placeText, "Line 12, Column 3 (1 selected)")
    }

    /// Counting a paragraph at a time, with the paragraphs kept between counts, gives exactly what counting the whole
    /// text gives, through a run of edits, blank lines, a `\r\n` and a text ending in a newline.
    func testCountingByParagraphsEqualsCountingTheWhole() {
        let counter = UnderlingScriptStatus.Counter()
        var text = "Hello, world.\n\nIt's me — again.\r\nOne more line.\n"
        for edit in ["", " a", "b\n", "c d e", "\n\n", "cafe\u{301} done"] {
            text += edit
            let whole = UnderlingScriptStatus.counts(of: text)
            let parts = counter.counts(of: text)
            XCTAssertTrue(parts == whole, "\(parts) is not \(whole) for \(text.debugDescription)")
        }
        XCTAssertTrue(counter.counts(of: "") == UnderlingScriptStatus.counts(of: ""))
        XCTAssertEqual(UnderlingScriptStatus.place(of: NSRange(location: 16, length: 0), in: "Hello, world.\n\nIt's").line, 3)
        XCTAssertEqual(UnderlingScriptStatus.place(of: NSRange(location: 16, length: 0), in: "Hello, world.\n\nIt's").column, 2)
    }

    func testTheStatusLineFollowsTheTextAndTheCaret() {
        let view = UnderlingScriptView()
        view.text = "one two\nthree"
        XCTAssertEqual(view.statusBar.status.lines, 2)
        XCTAssertEqual(view.statusBar.status.words, 3)
        view.textView.setSelectedRange(NSRange(location: 10, length: 0))
        XCTAssertEqual(view.statusBar.place.stringValue, "Line 2, Column 3")
        view.textView.setSelectedRange(NSRange(location: 13, length: 0))
        view.textView.insertText(" four", replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertEqual(view.statusBar.counts.stringValue, "2 lines   4 words   18 characters")
        XCTAssertEqual(view.statusBar.place.stringValue, "Line 2, Column 11")
    }

    func testTheCurrentLineIsEveryRowOfAWrappedLine() {
        let view = UnderlingScriptView()
        view.frame = NSRect(x: 0, y: 0, width: 220, height: 400)
        view.textView.frame = NSRect(x: 0, y: 0, width: 200, height: 400)
        view.text = "short\n" + String(repeating: "a long line that wraps ", count: 8) + "\nlast"
        let manager = view.textView.layoutManager!
        manager.ensureLayout(for: view.textView.textContainer!)
        view.textView.setSelectedRange(NSRange(location: 0, length: 0))
        let first = view.textView.currentLineRect()!
        view.textView.setSelectedRange(NSRange(location: 10, length: 0))
        let wrapped = view.textView.currentLineRect()!
        XCTAssertGreaterThan(wrapped.height, first.height * 2, "every row of the wrapped line")
        XCTAssertEqual(wrapped.minX, 0)
        XCTAssertEqual(wrapped.width, view.textView.bounds.width, "the whole width")
        XCTAssertGreaterThanOrEqual(wrapped.minY, first.maxY)
        // A selection draws its own highlight, and the line none.
        view.textView.setSelectedRange(NSRange(location: 10, length: 4))
        XCTAssertNil(view.textView.currentLineRect())
        // After a closing newline the caret stands on the empty last line.
        view.text = "one\n"
        view.textView.setSelectedRange(NSRange(location: 4, length: 0))
        XCTAssertNotNil(view.textView.currentLineRect())
    }

    func testInvisiblesAreOneKeptChoice() {
        let one = UnderlingScriptView().textView, two = UnderlingScriptView().textView
        XCTAssertFalse(one.showsInvisibles)
        UnderlingInvisibles.shown = true
        XCTAssertTrue(one.showsInvisibles)
        XCTAssertTrue(two.showsInvisibles)
        XCTAssertTrue(UnderlingInvisibles.defaults.bool(forKey: UnderlingInvisibles.key))
        XCTAssertTrue(UnderlingScriptView().textView.showsInvisibles, "a Script opened later reads the choice")
        UnderlingInvisibles.shown = false
        XCTAssertFalse(two.showsInvisibles)
    }
}
