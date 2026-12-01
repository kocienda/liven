import AppKit
@testable import Underling
import XCTest

/// The prompt's Tab and line keys: the editors' shared ones, with what is the prompt's own kept first.
final class EntryLineEditingTests: XCTestCase {
    /// A provider of one name, so a chip stands in the text.
    private final class Names: UnderlingCompletionProvider {
        let trigger: Character = "!"
        let sections = ["Enter"]
        func items() -> [UnderlingCompletionItem] { [UnderlingCompletionItem(name: "pop", detail: "", section: "Enter")] }
        func knows(_ name: String) -> Bool { name == "pop" }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
    }

    private func entry(_ text: String, caret: Int) -> UnderlingEntryTextView {
        let view = UnderlingEntryView().textView
        view.tabs = UnderlingLineEditing.Tabs(soft: true, width: 4)
        view.string = text
        view.setSelectedRange(NSRange(location: caret, length: 0))
        return view
    }

    private func key(_ characters: String, _ flags: NSEvent.ModifierFlags, code: UInt16) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
                                       context: nil, characters: characters, charactersIgnoringModifiers: characters,
                                       isARepeat: false, keyCode: code))
    }

    func testAListItemsTabIsThePromptsOwnAndAPlainLinesIsTheSharedOne() {
        // On a list item, Tab nests it by its marker's width, not the tab width.
        let list = entry("- one", caret: 5)
        list.insertTab(nil)
        XCTAssertEqual(list.string, "  - one")
        list.insertBacktab(nil)
        XCTAssertEqual(list.string, "- one")

        // On a plain line, Tab goes to the next stop of four and Shift-Tab takes the line's indent back.
        let plain = entry("one", caret: 1)
        plain.insertTab(nil)
        XCTAssertEqual(plain.string, "o   ne")
        XCTAssertEqual(plain.selectedRange(), NSRange(location: 4, length: 0))
        let indented = entry("    one", caret: 6)
        indented.insertBacktab(nil)
        XCTAssertEqual(indented.string, "one")

        // A selection, even of list items, indents its lines whole by the unit.
        let selected = entry("- one\n- two", caret: 0)
        selected.setSelectedRange(NSRange(location: 2, length: 7))
        selected.insertTab(nil)
        XCTAssertEqual(selected.string, "    - one\n    - two")
    }

    func testTheLineKeysFollowTugsPromptAndLeaveTheArrowsToTheHistory() throws {
        let view = entry("one\ntwo", caret: 0)
        // ⌥↑ and ⌥↓ are the history's, so moving a line has no chord here.
        XCTAssertNil(view.lineCommand(try key("\u{F700}", [.option, .numericPad, .function], code: 126)))
        XCTAssertNil(view.lineCommand(try key("\u{F701}", [.option, .numericPad, .function], code: 125)))
        XCTAssertEqual(view.lineCommand(try key("\u{F701}", [.option, .shift, .numericPad, .function], code: 125)), .duplicateDown)
        XCTAssertEqual(view.lineCommand(try key("k", [.command, .shift], code: 40)), .deleteLine)
        XCTAssertEqual(view.lineCommand(try key("]", [.command], code: 30)), .indent)

        view.keyDown(with: try key("\u{F701}", [.option, .shift, .numericPad, .function], code: 125))
        XCTAssertEqual(view.string, "one\none\ntwo")
        view.keyDown(with: try key("]", [.command], code: 30))
        XCTAssertEqual(view.string, "one\n    one\ntwo")
    }

    func testAChipGoesWholeWithItsLine() {
        let view = entry("say !pop now\nnext", caret: 2)
        view.completions = [Names()]
        XCTAssertEqual(view.chipRanges, [NSRange(location: 4, length: 4)])

        XCTAssertTrue(view.perform(.duplicateDown))
        XCTAssertEqual(view.string, "say !pop now\nsay !pop now\nnext")
        XCTAssertEqual(view.chipRanges, [NSRange(location: 4, length: 4), NSRange(location: 17, length: 4)])

        // A selection that ends inside the chip still takes its whole line.
        view.setSelectedRange(NSRange(location: 15, length: 3))
        XCTAssertTrue(view.perform(.deleteLine))
        XCTAssertEqual(view.string, "say !pop now\nnext")
        XCTAssertEqual(view.chipRanges, [NSRange(location: 4, length: 4)])

        // The delete left the caret on the next line; back on the chip's, an indent carries the chip along.
        view.setSelectedRange(NSRange(location: 1, length: 0))
        XCTAssertTrue(view.perform(.indent))
        XCTAssertEqual(view.string, "    say !pop now\nnext")
        XCTAssertEqual(view.chipRanges, [NSRange(location: 8, length: 4)])
    }

    func testTheLineNumbersAreOffUntilTurnedOnAndTheEntryStillFits() {
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 700), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSView()
        window.contentView = host
        host.addSubview(entry)
        NSLayoutConstraint.activate([
            entry.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            entry.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            entry.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ])
        entry.hostHeight = 600
        host.layoutSubtreeIfNeeded()
        XCTAssertFalse(entry.showsLineNumbers)
        XCTAssertNil(entry.ruler)
        XCTAssertFalse(entry.scrollView.rulersVisible)
        let resting = entry.currentHeight
        let width = entry.textView.frame.width

        entry.showsLineNumbers = true
        host.layoutSubtreeIfNeeded()
        let ruler = try? XCTUnwrap(entry.ruler)
        XCTAssertTrue(entry.scrollView.rulersVisible)
        XCTAssertTrue(entry.scrollView.verticalRulerView === ruler)
        // The ruler stands in the clip view's inset, and the text beside it is narrower by its width, fills the room
        // beside it, and the entry stands at its rest.
        XCTAssertEqual(entry.scrollView.contentView.contentInsets.left, ruler?.ruleThickness ?? 0, accuracy: 1)
        XCTAssertEqual(entry.textView.frame.width, width - (ruler?.ruleThickness ?? 0), accuracy: 1)
        XCTAssertEqual(entry.currentHeight, resting)

        // The ruler's gestures are the Script's: a press on line 2 selects it whole.
        entry.textView.string = "one\ntwo\nthree"
        XCTAssertEqual(ruler?.pressed(1, shift: false).selection, NSRange(location: 4, length: 4))

        entry.showsLineNumbers = false
        host.layoutSubtreeIfNeeded()
        XCTAssertFalse(entry.scrollView.rulersVisible)
        XCTAssertEqual(entry.textView.frame.width, width, accuracy: 1)
    }
}
