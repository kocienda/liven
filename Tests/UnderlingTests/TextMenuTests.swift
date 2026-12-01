import AppKit
@testable import Underling
import XCTest

/// The Text menu as the prompt's entry answers it: which items are enabled, and what an item does.
final class TextMenuTests: XCTestCase {
    private func entry(_ text: String, _ selection: NSRange) -> UnderlingEntryTextView {
        let view = UnderlingEntryView().textView
        view.string = text
        view.setSelectedRange(selection)
        return view
    }

    private func item(_ command: UnderlingTextCommands.Command) -> NSMenuItem {
        let item = NSMenuItem(title: command.title, action: UnderlingTextMenu.textAction, keyEquivalent: "")
        item.representedObject = command.rawValue
        return item
    }

    private func item(_ command: UnderlingLineEditing.Command) -> NSMenuItem {
        let item = NSMenuItem(title: command.rawValue, action: UnderlingTextMenu.lineAction, keyEquivalent: "")
        item.representedObject = command.rawValue
        return item
    }

    func testWhichItemsAreEnabled() {
        let caret = entry("say hello", NSRange(location: 4, length: 0))
        // Markdown has no line comment, and the case commands need a selection.
        XCTAssertFalse(caret.validateMenuItem(item(.commentLines)))
        XCTAssertFalse(caret.validateMenuItem(item(.makeUppercase)))
        XCTAssertTrue(caret.validateMenuItem(item(.commentBlock)))
        XCTAssertTrue(caret.validateMenuItem(item(.zapGremlins)))
        XCTAssertTrue(caret.validateMenuItem(item(UnderlingLineEditing.Command.deleteLine)))
        let selected = entry("say hello", NSRange(location: 4, length: 5))
        XCTAssertTrue(selected.validateMenuItem(item(.makeUppercase)))
        // Nothing runs where the text cannot be edited.
        selected.isEditable = false
        XCTAssertFalse(selected.validateMenuItem(item(.makeUppercase)))
        XCTAssertFalse(selected.validateMenuItem(item(UnderlingLineEditing.Command.indent)))
    }

    func testAnItemRunsItsCommandAsOneEdit() {
        let view = entry("say hello", NSRange(location: 4, length: 5))
        view.performTextCommand(item(.makeUppercase))
        XCTAssertEqual(view.string, "say HELLO")
        XCTAssertEqual(view.selectedRange(), NSRange(location: 4, length: 5))
        view.performTextCommand(item(.increaseQuoteLevel))
        XCTAssertEqual(view.string, "> say HELLO")
        // Moving a line from the menu works in the prompt, whose keys for it are the history's.
        let lines = entry("one\ntwo", NSRange(location: 5, length: 0))
        lines.performLineCommand(item(UnderlingLineEditing.Command.moveUp))
        XCTAssertEqual(lines.string, "two\none")
    }

    func testACommandThatChangesNothingLeavesUndoNamedForTheStepBefore() throws {
        let view = entry("", NSRange(location: 0, length: 0))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled],
                              backing: .buffered, defer: true)
        window.contentView = view
        view.allowsUndo = true
        let undo = try XCTUnwrap(view.undoManager)
        view.insertText("say hello", replacementRange: view.selectedRange())
        view.breakUndoCoalescing()
        let typed = undo.undoActionName
        // No quote to take off, no line above to move to: nothing changes, and Undo still says what it undoes.
        view.performTextCommand(item(.decreaseQuoteLevel))
        view.performLineCommand(item(UnderlingLineEditing.Command.moveUp))
        XCTAssertEqual(view.string, "say hello")
        XCTAssertEqual(undo.undoActionName, typed)
        view.performTextCommand(item(.increaseQuoteLevel))
        XCTAssertEqual(undo.undoActionName, UnderlingTextCommands.Command.increaseQuoteLevel.title)
    }

    func testAddLineBreaksReadsTheWrapsTheViewDraws() {
        let view = entry("", NSRange(location: 0, length: 0))
        view.frame = NSRect(x: 0, y: 0, width: 120, height: 400)
        view.textContainer?.widthTracksTextView = true
        view.textContainer?.size = NSSize(width: 120, height: CGFloat.greatestFiniteMagnitude)
        view.string = "alpha beta gamma delta epsilon zeta eta theta iota kappa"
        view.setSelectedRange(NSRange(location: 0, length: 0))
        let breaks = view.softWrapBreaks(touching: view.selectedRange())
        XCTAssertFalse(breaks.isEmpty)
        view.performTextCommand(item(.addLineBreaks))
        XCTAssertEqual(view.string.components(separatedBy: "\n").count, breaks.count + 1)
        XCTAssertFalse(view.string.contains(" \n"))
        XCTAssertFalse(view.string.contains("\n "))
    }
}
