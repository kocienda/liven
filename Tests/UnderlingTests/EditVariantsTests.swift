import AppKit
@testable import Underling
import XCTest

/// Edit's three variants, the names the Script gives its undo steps, and Tug's context menu, in both editors.
@MainActor
final class EditVariantsTests: XCTestCase {
    private var saved: NSPasteboard!
    private var board: NSPasteboard!

    override func setUp() {
        super.setUp()
        saved = UnderlingTextMenu.pasteboard
        board = NSPasteboard.withUniqueName()
        UnderlingTextMenu.pasteboard = board
    }

    override func tearDown() {
        board.releaseGlobally()
        UnderlingTextMenu.pasteboard = saved
        super.tearDown()
    }

    private func entry(_ text: String, _ selection: NSRange) -> UnderlingEntryTextView {
        let view = UnderlingEntryView().textView
        view.string = text
        view.setSelectedRange(selection)
        return view
    }

    private func script(_ text: String, _ selection: NSRange) -> UnderlingScriptTextView {
        let view = UnderlingScriptView().textView
        view.string = text
        view.setSelectedRange(selection)
        return view
    }

    private func item(_ action: Selector) -> NSMenuItem { NSMenuItem(title: "", action: action, keyEquivalent: "") }

    func testQuoting() {
        XCTAssertEqual(UnderlingTextCommands.quoted("one\n\ntwo"), "> one\n>\n> two")
        XCTAssertEqual(UnderlingTextCommands.quoted("one\n"), "> one\n")
        XCTAssertEqual(UnderlingTextCommands.quoted("a\r\nb"), "> a\r\n> b")
        XCTAssertEqual(UnderlingTextCommands.quoted(""), "")
    }

    func testCopyAsPlainTextAndThePastes() {
        let view = entry("say hello", NSRange(location: 4, length: 5))
        XCTAssertFalse(view.validateMenuItem(item(UnderlingTextMenu.pasteAsQuote)))
        XCTAssertTrue(view.validateMenuItem(item(UnderlingTextMenu.copyAsPlainText)))
        view.copyAsPlainText(nil)
        XCTAssertEqual(board.string(forType: .string), "hello")
        // Text alone: no rich text goes with it.
        XCTAssertEqual(board.types?.contains(.rtf), false)
        XCTAssertEqual(board.types?.contains(.string), true)
        XCTAssertTrue(view.validateMenuItem(item(UnderlingTextMenu.pasteAsQuote)))
        board.clearContents()
        board.setString("one\ntwo", forType: .string)
        view.setSelectedRange(NSRange(location: 9, length: 0))
        view.pasteAsQuote(nil)
        XCTAssertEqual(view.string, "say hello> one\n> two")
        XCTAssertEqual(view.selectedRange(), NSRange(location: 20, length: 0))
        view.setSelectedRange(NSRange(location: 0, length: 3))
        view.pasteAsPlainText(nil)
        XCTAssertEqual(view.string, "one\ntwo hello> one\n> two")
        // Nothing selected, nothing to copy.
        view.setSelectedRange(NSRange(location: 0, length: 0))
        XCTAssertFalse(view.validateMenuItem(item(UnderlingTextMenu.copyAsPlainText)))
    }

    func testTheScriptNamesEachChangeItMakesAlone() {
        let view = script("one\ntwo", NSRange(location: 0, length: 0))
        var commits: [String?] = []
        view.onBeforeUndo = { [weak view] in commits.append(view?.changeName) }
        board.clearContents()
        board.setString("x", forType: .string)
        view.pasteAsQuote(nil)
        XCTAssertEqual(view.string, "> xone\ntwo")
        // What waited is committed first, then the paste alone under its name.
        XCTAssertEqual(commits, [nil, "Paste as Quote"])
        XCTAssertNil(view.changeName)
        commits = []
        view.perform(.deleteLine)
        XCTAssertEqual(commits, [nil, "Delete Line"])
        commits = []
        view.setSelectedRange(NSRange(location: 0, length: 3))
        let upper = NSMenuItem(title: "", action: UnderlingTextMenu.textAction, keyEquivalent: "")
        upper.representedObject = UnderlingTextCommands.Command.makeUppercase.rawValue
        view.performTextCommand(upper)
        XCTAssertEqual(commits, [nil, "Make Uppercase"])
        commits = []
        view.deleteBackward(nil)
        XCTAssertEqual(commits, [nil, "Delete"])
        // A Delete at a caret is typing, committed in its own time.
        commits = []
        view.deleteBackward(nil)
        XCTAssertEqual(commits, [])
    }

    private func rightClick(at point: NSPoint, in view: NSView) -> NSEvent {
        NSEvent.mouseEvent(with: .rightMouseDown, location: view.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                           windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
    }

    private func pointAt(_ index: Int, in view: NSTextView) -> NSPoint {
        let manager = view.layoutManager!, container = view.textContainer!
        manager.ensureLayout(for: container)
        let glyph = manager.glyphIndexForCharacter(at: index)
        let rect = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
        return NSPoint(x: rect.midX + view.textContainerOrigin.x, y: rect.midY + view.textContainerOrigin.y)
    }

    func testTheContextMenuIsTugs() {
        let view = script("hello teh world", NSRange(location: 0, length: 0))
        view.contextMenu = { _ in
            let menu = NSMenu()
            menu.addItem(NSMenuItem(title: "New Shot Here", action: nil, keyEquivalent: ""))
            return menu
        }
        let menu = view.menu(for: rightClick(at: pointAt(7, in: view), in: view))!
        let titles = menu.items.filter { !$0.isSeparatorItem }.map(\.title)
        XCTAssertTrue(titles.contains("the"), "\(titles)")
        XCTAssertTrue(titles.contains("Ignore Spelling"))
        XCTAssertTrue(titles.contains("Learn Spelling"))
        XCTAssertEqual(Array(titles.suffix(6)), ["Look Up “teh”", "Cut", "Copy", "Paste", "Select All", "New Shot Here"])
        // The host's items stand after a rule.
        XCTAssertTrue(menu.items[menu.items.count - 2].isSeparatorItem)
        // A guess replaces the word, as the Script's own change.
        var commits: [String?] = []
        view.onBeforeUndo = { [weak view] in commits.append(view?.changeName) }
        let guess = menu.items.first { $0.title == "the" }!
        _ = (guess.target as AnyObject).perform(guess.action!, with: guess)
        XCTAssertEqual(view.string, "hello the world")
        XCTAssertEqual(commits, [nil, "Correct Spelling"])
    }

    func testTheEntryMenuHasNoHostItems() {
        let view = entry("hello world", NSRange(location: 0, length: 0))
        let menu = view.menu(for: rightClick(at: pointAt(1, in: view), in: view))!
        let titles = menu.items.filter { !$0.isSeparatorItem }.map(\.title)
        XCTAssertEqual(titles, ["Look Up “hello”", "Cut", "Copy", "Paste", "Select All"])
    }
}
