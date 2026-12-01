import AppKit
@testable import Underling
import XCTest

final class ScriptViewTests: XCTestCase {
    private let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    /// A script view in a window, so it lays out and takes typing as it would in the app.
    private func shown(_ text: String) -> (UnderlingScriptView, NSWindow) {
        let view = UnderlingScriptView()
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 640, height: 480), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.text = text
        window.makeFirstResponder(view.textView)
        return (view, window)
    }

    func testPlainText() {
        let (view, window) = shown("**bold**")
        defer { window.close() }
        XCTAssertEqual(view.textView.textStorage?.string, "**bold**")
        XCTAssertEqual(view.text, "**bold**")
        XCTAssertFalse(view.textView.isRichText)
        XCTAssertFalse(view.textView.allowsUndo)
        XCTAssertFalse(view.textView.importsGraphics)
        XCTAssertFalse(view.textView.isAutomaticQuoteSubstitutionEnabled)
        XCTAssertNotNil(view.textView.layoutManager, "the view is on TextKit 1")
    }

    func testDecorationsApplyAfterGrammar() {
        let (view, window) = shown("# Heading\nbody")
        defer { window.close() }
        let tokens = view.textView.tokens
        // The grammar gives a heading its own tone; a quiet decoration laid over it wins.
        XCTAssertEqual(view.textView.textStorage?.attribute(.foregroundColor, at: 2, effectiveRange: nil) as? NSColor, tokens.keyword)
        view.decorations = [UnderlingScriptDecoration(kind: .quiet, range: NSRange(location: 0, length: 9))]
        XCTAssertEqual(view.textView.textStorage?.attribute(.foregroundColor, at: 2, effectiveRange: nil) as? NSColor, tokens.muted)
        XCTAssertEqual(view.textView.textStorage?.attribute(.foregroundColor, at: 11, effectiveRange: nil) as? NSColor, tokens.text)
        // A text that opens on a heading sets the rest in the view's own face, never the heading's.
        view.text = "# Heading\nbody"
        let face = UnderlingScriptTextView.face(tokens)
        XCTAssertEqual(view.textView.textStorage?.attribute(.font, at: 11, effectiveRange: nil) as? NSFont, face)
        view.text = "body\n# Heading\nbody"
        XCTAssertEqual(view.textView.textStorage?.attribute(.font, at: 16, effectiveRange: nil) as? NSFont, face)
        // A face the host gives is the one the body is set in from then on.
        let serif = NSFont.userFont(ofSize: 19) ?? .systemFont(ofSize: 19)
        view.textView.face = serif
        XCTAssertEqual(view.textView.textStorage?.attribute(.font, at: 16, effectiveRange: nil) as? NSFont, serif)
        XCTAssertEqual(view.textView.typingAttributes[.font] as? NSFont, serif)
    }

    func testBandOpensSpaceAboveItsLine() throws {
        let (view, window) = shown("one\ntwo\nthree\nfour")
        defer { window.close() }
        let text = view.textView
        let band = NSView()
        view.bands = [UnderlingScriptBand(location: 8, height: 40, view: band)]
        let manager = try XCTUnwrap(text.layoutManager)
        manager.ensureLayout(for: try XCTUnwrap(text.textContainer))
        let two = manager.lineFragmentRect(forGlyphAt: manager.glyphIndexForCharacter(at: 4), effectiveRange: nil)
        let three = manager.lineFragmentRect(forGlyphAt: manager.glyphIndexForCharacter(at: 8), effectiveRange: nil)
        XCTAssertEqual(three.height - two.height, 40, accuracy: 0.5)
        text.placeBands()
        XCTAssertTrue(band.superview === text)
        let origin = text.textContainerOrigin
        XCTAssertEqual(band.frame.minY, origin.y + three.minY, accuracy: 0.5)
        XCTAssertEqual(band.frame.height, 40)
        XCTAssertLessThanOrEqual(band.frame.maxY, origin.y + three.minY + 40 + 0.5)
        // Taken away, the room closes.
        view.bands = []
        manager.ensureLayout(for: try XCTUnwrap(text.textContainer))
        XCTAssertNil(band.superview)
        XCTAssertEqual(manager.lineFragmentRect(forGlyphAt: manager.glyphIndexForCharacter(at: 8), effectiveRange: nil).height,
                       two.height, accuracy: 0.5)
    }

    func testBandsFollowAnEdit() {
        let (view, window) = shown(String(repeating: "abcdefghij", count: 6))
        defer { window.close() }
        view.bands = [UnderlingScriptBand(location: 10, height: 20, view: NSView()),
                      UnderlingScriptBand(location: 40, height: 20, view: NSView())]
        view.decorations = [UnderlingScriptDecoration(kind: .quiet, range: NSRange(location: 30, length: 5))]
        var heard: [String] = []
        view.onChange = { heard.append($0) }
        view.textView.setSelectedRange(NSRange(location: 20, length: 0))
        view.textView.insertText("ABCDE", replacementRange: NSRange(location: 20, length: 0))
        XCTAssertEqual(view.bands.map(\.location), [10, 45])
        XCTAssertEqual(view.decorations.map(\.range), [NSRange(location: 35, length: 5)])
        XCTAssertEqual(heard.count, 1)
        // A band whose character is deleted stands where the deletion was; a decoration holding it shrinks.
        view.textView.insertText("", replacementRange: NSRange(location: 33, length: 14))
        XCTAssertEqual(view.bands.map(\.location), [10, 33])
        XCTAssertEqual(view.decorations.map(\.range), [NSRange(location: 33, length: 0)])
    }

    func testTheCaretHeardIsTheUsersAlone() {
        let (view, window) = shown("one two three")
        defer { window.close() }
        var carets: [NSRange] = []
        view.onCaret = { carets.append($0) }
        view.text = "one two three four"
        view.decorations = [UnderlingScriptDecoration(kind: .current, range: NSRange(location: 4, length: 3))]
        XCTAssertEqual(carets, [], "setting the text or a tone moves no caret the host hears")
        view.textView.setSelectedRange(NSRange(location: 5, length: 0))
        XCTAssertEqual(carets, [NSRange(location: 5, length: 0)])
    }

    /// Undo is the host's: the text view offers and runs the window's undo manager, committing what waits first.
    func testUndoIsTheWindowsUndoManagers() {
        let (view, window) = shown("one two")
        defer { window.close() }
        final class Host: NSObject, NSWindowDelegate {
            let undo = UndoManager()
            func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { undo }
        }
        let host = Host()
        host.undo.groupsByEvent = false
        window.delegate = host
        XCTAssertTrue(window.undoManager === host.undo)
        var undone = 0, committed = 0
        host.undo.beginUndoGrouping()
        host.undo.registerUndo(withTarget: host) { _ in undone += 1 }
        host.undo.setActionName("Typing")
        host.undo.endUndoGrouping()
        view.onBeforeUndo = { committed += 1 }
        let item = NSMenuItem(title: "Undo", action: #selector(UnderlingScriptTextView.undo(_:)), keyEquivalent: "z")
        XCTAssertTrue(view.textView.validateMenuItem(item))
        XCTAssertEqual(item.title, "Undo Typing")
        view.textView.undo(nil)
        XCTAssertEqual(committed, 1)
        XCTAssertEqual(undone, 1)
    }

    func testLongScriptStylesQuickly() throws {
        let script = try String(contentsOf: fixtures.appendingPathComponent("long-script.md"), encoding: .utf8)
        XCTAssertGreaterThanOrEqual(script.split(whereSeparator: \.isWhitespace).count, 1_700)
        let start = Date()
        let style = UnderlingEntryGrammar.style(script)
        let took = Date().timeIntervalSince(start)
        XCTAssertFalse(style.spans.isEmpty)
        XCTAssertLessThan(took, 0.2, "a bound against quadratic behavior, not a target")
    }

    func testLineStartsCountACarriageReturnAndLineFeedAsOneBreak() {
        XCTAssertEqual(UnderlingScriptLineRuler.lineStarts("a\r\nb\nc\rd" as NSString), [0, 3, 5, 7])
        XCTAssertEqual(UnderlingScriptLineRuler.lineStarts("" as NSString), [0])
    }
}
