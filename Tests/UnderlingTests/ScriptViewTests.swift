import AppKit
@testable import Underling
import XCTest

final class ScriptViewTests: XCTestCase {
    /// A section's outline stands inside its bar by the inset, the whole of its line inside too.
    func testTheOutlineStandsInsideTheBar() {
        let bar = NSRect(x: 0, y: 20, width: 400, height: 60)
        let quiet = UnderlingScriptBlockStyle(ground: nil, bar: .clear, rule: nil, edge: .black, edgeWidth: 1, edgeInset: 3,
                                              ruleAt: 4, top: 10, title: 60, foot: 5)
        XCTAssertEqual(quiet.edgeRect(around: bar), NSRect(x: 3.5, y: 23.5, width: 393, height: 53))
        // With no inset the line runs along the bar's own edge, inside it.
        let flush = UnderlingScriptBlockStyle(ground: nil, bar: .clear, rule: nil, edge: .black, edgeWidth: 2,
                                              ruleAt: 4, top: 10, title: 60, foot: 5)
        XCTAssertEqual(flush.edgeRect(around: bar), NSRect(x: 1, y: 21, width: 398, height: 58))
    }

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

    func testTheKeptTopStandsTheAnchorWhereItStoodInsideTheText() {
        XCTAssertEqual(UnderlingScrollPlace.top(anchor: 900, offset: 120, height: 3000, visible: 480), 780)
        // Never above the text's top, nor past where its end shows at the bottom.
        XCTAssertEqual(UnderlingScrollPlace.top(anchor: 50, offset: 120, height: 3000, visible: 480), 0)
        XCTAssertEqual(UnderlingScrollPlace.top(anchor: 2990, offset: 10, height: 3000, visible: 480), 2520)
        XCTAssertEqual(UnderlingScrollPlace.top(anchor: 300, offset: 10, height: 200, visible: 480), 0)
    }

    /// A long script scrolled well down, its top line's baseline as far below the visible top as it stands.
    private func scrolled(_ view: UnderlingScriptView, to y: CGFloat) throws -> NSClipView {
        let text = view.textView
        try XCTUnwrap(text.layoutManager).ensureLayout(for: try XCTUnwrap(text.textContainer))
        let clip = view.contentView
        clip.scroll(to: NSPoint(x: 0, y: y))
        view.reflectScrolledClipView(clip)
        XCTAssertEqual(clip.bounds.minY, y, accuracy: 0.5)
        return clip
    }

    func testTheScriptKeepsItsPlaceWhenBandsAboveItChange() throws {
        let lines = (1...200).map { "Line \($0) of the script." }
        let (view, window) = shown(lines.joined(separator: "\n"))
        defer { window.close() }
        let text = view.textView
        let ns = text.string as NSString
        let early = ns.range(of: "Line 5 of").location
        let shown = ns.range(of: "Line 120 of").location
        view.bands = [UnderlingScriptBand(location: early, height: 20, view: NSView())]
        text.placeBands()
        let clip = try scrolled(view, to: 1500)
        func top() throws -> CGFloat {
            let manager = try XCTUnwrap(text.layoutManager)
            let glyph = manager.glyphIndexForCharacter(at: shown)
            return text.textContainerOrigin.y + manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
                - clip.bounds.minY
        }
        let before = try top()
        // A band far above grows by sixty points and another is put in: the line on screen stays where it stood.
        view.bands = [UnderlingScriptBand(location: early, height: 80, view: NSView()),
                      UnderlingScriptBand(location: ns.range(of: "Line 30 of").location, height: 40, view: NSView())]
        text.placeBands()
        XCTAssertEqual(try top(), before, accuracy: 1)
        // A reveal asked for in the same pass wins.
        view.bands = []
        view.reveal(NSRange(location: 0, length: 4), placement: .nearest)
        text.placeBands()
        XCTAssertLessThan(clip.bounds.minY, 20, "the reveal of the first word stands, not the kept place")
    }

    func testTheBandWithTheKeysKeepsItsPlace() throws {
        let lines = (1...200).map { "Line \($0) of the script." }
        let (view, window) = shown(lines.joined(separator: "\n"))
        defer { window.close() }
        let text = view.textView
        let ns = text.string as NSString
        let head = NSView()
        let field = NSTextField(string: "a note")
        field.frame = NSRect(x: 0, y: 0, width: 200, height: 22)
        head.addSubview(field)
        let at = ns.range(of: "Line 100 of").location
        view.bands = [UnderlingScriptBand(location: at, height: 40, view: head)]
        text.placeBands()
        let clip = try scrolled(view, to: head.frame.minY - 200)
        XCTAssertTrue(window.makeFirstResponder(field))
        let before = head.frame.minY - clip.bounds.minY
        // The note gains a line, so its band grows, and a band above it comes in.
        view.bands = [UnderlingScriptBand(location: ns.range(of: "Line 20 of").location, height: 60, view: NSView()),
                      UnderlingScriptBand(location: at, height: 58, view: head)]
        text.placeBands()
        XCTAssertEqual(head.frame.minY - clip.bounds.minY, before, accuracy: 0.5)
    }

    func testASectionHoldsItsBarAndTheRowsOfItsStretch() throws {
        let (view, window) = shown("one\ntwo\nthree-four\nfive\n")
        defer { window.close() }
        let text = view.textView
        let style = UnderlingScriptBlockStyle(ground: nil, bar: .clear, rule: nil, ruleAt: 4, top: 10, title: 20, foot: 5)
        view.bands = [UnderlingScriptBand(location: 0, height: 34, view: NSView(), covers: NSRange(location: 0, length: 14)),
                      UnderlingScriptBand(location: 14, height: 34, view: NSView(), covers: NSRange(location: 14, length: 10))]
        let manager = try XCTUnwrap(text.layoutManager)
        manager.ensureLayout(for: try XCTUnwrap(text.textContainer))
        let frames = text.bandFrames().map(\.frame)
        let origin = text.textContainerOrigin
        func used(_ character: Int) -> NSRect {
            manager.lineFragmentUsedRect(forGlyphAt: manager.glyphIndexForCharacter(at: character), effectiveRange: nil)
        }
        // "one", "two" and "three-": the bar the view's whole width, the first row opening right under it, then
        // "two" whole and "three-" only as far as its word, which ends no row, so no foot.
        let first = text.blockRects(frame: frames[0], covers: NSRange(location: 0, length: 14), style: style)
        XCTAssertEqual(first.count, 4)
        XCTAssertEqual(first[0].minY, frames[0].minY + 10, accuracy: 0.01)
        XCTAssertEqual(first[0].minX, text.bounds.minX, accuracy: 0.01)
        XCTAssertEqual(first[0].width, text.bounds.width, accuracy: 0.01)
        XCTAssertEqual(first[1].minY, first[0].maxY, accuracy: 0.01)
        XCTAssertEqual(first[2].width, first[0].width, accuracy: 0.01)
        XCTAssertEqual(first[2].minY, first[1].maxY, accuracy: 0.01)
        XCTAssertLessThan(first[3].width, first[0].width / 2)
        XCTAssertEqual(first[3].minY, origin.y + used(8).minY, accuracy: 0.01)
        // "four", "five" and the empty line after the closing newline: the first row starts at its word, and the
        // last, held whole, takes the foot.
        let second = text.blockRects(frame: frames[1], covers: NSRange(location: 14, length: 10), style: style)
        XCTAssertEqual(second.count, 4)
        XCTAssertEqual(second[1].minX, first[3].maxX, accuracy: 0.5)
        XCTAssertEqual(second[1].maxX, second[0].maxX, accuracy: 0.01)
        XCTAssertEqual(second[2].width, second[0].width, accuracy: 0.01)
        XCTAssertEqual(second[3].minY, second[2].maxY, accuracy: 0.01)
        XCTAssertEqual(second[3].maxY, origin.y + manager.extraLineFragmentRect.maxY + 5, accuracy: 0.6)
        // An empty stretch is the bar alone.
        XCTAssertEqual(text.blockRects(frame: frames[0], covers: NSRange(location: 0, length: 0), style: style).count, 1)
        // Typing inside a stretch grows it, and carries the next.
        text.setSelectedRange(NSRange(location: 1, length: 0))
        text.insertText("AB", replacementRange: NSRange(location: 1, length: 0))
        XCTAssertEqual(view.bands.map(\.covers), [NSRange(location: 0, length: 16), NSRange(location: 16, length: 10)])
    }

    func testABandWithAStretchStartsARowOfItsOwn() throws {
        let (view, window) = shown("one two three four")
        defer { window.close() }
        let text = view.textView
        let manager = try XCTUnwrap(text.layoutManager)
        let container = try XCTUnwrap(text.textContainer)
        func row(_ character: Int) -> CGFloat {
            manager.ensureLayout(for: container)
            return manager.lineFragmentUsedRect(forGlyphAt: manager.glyphIndexForCharacter(at: character), effectiveRange: nil).minY
        }
        XCTAssertEqual(row(0), row(8))
        // A band with no stretch stands above its line, which is not broken.
        view.bands = [UnderlingScriptBand(location: 8, height: 20, view: NSView())]
        XCTAssertEqual(row(0), row(8))
        // With a stretch its word starts a row, the text unchanged, and the block holds that row whole.
        view.bands = [UnderlingScriptBand(location: 8, height: 20, view: NSView(), covers: NSRange(location: 8, length: 10))]
        XCTAssertGreaterThan(row(8), row(0))
        XCTAssertEqual(row(8), row(14))
        XCTAssertEqual(row(4), row(0))
        XCTAssertEqual(row(8) - row(0), 18 + 20, accuracy: 6)
        XCTAssertEqual(view.text, "one two three four")
        let style = UnderlingScriptBlockStyle(ground: nil, bar: .clear, rule: nil, ruleAt: 2, top: 4, title: 16, foot: 4)
        let rects = text.blockRects(frame: text.bandFrames()[0].frame, covers: NSRange(location: 8, length: 10), style: style)
        XCTAssertEqual(rects.count, 2)
        XCTAssertEqual(rects[1].width, rects[0].width, accuracy: 0.01)
        // Typed before it, the break follows its band; the band gone, the line is whole again.
        text.insertText("zero ", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertGreaterThan(row(13), row(0))
        XCTAssertEqual(row(0), row(9))
        view.bands = []
        XCTAssertEqual(row(0), row(13))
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

    /// A press on the numbers of a selection of whole lines drags them out, where a host drags lines; a press with
    /// Shift, one outside the selection, a selection of part of a line, and a host with no drag all select instead.
    func testAPressOnWholeSelectedLinesDragsThemOut() {
        let view = UnderlingScriptView()
        view.text = "one\ntwo\nthree\nfour"
        let ruler = view.ruler
        view.textView.setSelectedRange(NSRange(location: 4, length: 10))
        XCTAssertNil(ruler.dragsOut(pressedLine: 1, shift: false), "no hook drags nothing")
        ruler.lineDrag = { _ in "#script:2-3" }
        XCTAssertEqual(ruler.dragsOut(pressedLine: 1, shift: false), NSRange(location: 4, length: 10))
        XCTAssertEqual(ruler.dragsOut(pressedLine: 2, shift: false), NSRange(location: 4, length: 10))
        XCTAssertNil(ruler.dragsOut(pressedLine: 1, shift: true))
        XCTAssertNil(ruler.dragsOut(pressedLine: 0, shift: false))
        XCTAssertNil(ruler.dragsOut(pressedLine: 3, shift: false))
        view.textView.setSelectedRange(NSRange(location: 5, length: 6))
        XCTAssertNil(ruler.dragsOut(pressedLine: 1, shift: false), "part of a line selects")
        view.textView.setSelectedRange(NSRange(location: 4, length: 0))
        XCTAssertNil(ruler.dragsOut(pressedLine: 1, shift: false), "a caret selects")
    }

    func testLineStartsCountACarriageReturnAndLineFeedAsOneBreak() {
        XCTAssertEqual(UnderlingLineRuler.lineStarts("a\r\nb\nc\rd" as NSString), [0, 3, 5, 7])
        XCTAssertEqual(UnderlingLineRuler.lineStarts("" as NSString), [0])
    }

    /// A script view laid out with no window.
    private func laidOut(_ text: String) throws -> (UnderlingScriptView, NSLayoutManager) {
        let view = UnderlingScriptView()
        view.text = text
        let manager = try XCTUnwrap(view.textView.layoutManager)
        manager.ensureLayout(for: try XCTUnwrap(view.textView.textContainer))
        return (view, manager)
    }

    /// The height, in the text view's coordinates, of the middle of the row holding a character.
    private func middle(of character: Int, in view: UnderlingScriptView, _ manager: NSLayoutManager) -> CGFloat {
        let glyph = manager.glyphIndexForCharacter(at: character)
        return manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).midY + view.textView.textContainerOrigin.y
    }

    func testTheRulerFindsTheLineUnderAPointAWrappedLineOneLine() throws {
        let long = String(repeating: "word ", count: 80)
        let text = "one\n" + long + "\nthree"
        let (view, manager) = try laidOut(text)
        let ruler = view.ruler
        let lastOfLong = 4 + (long as NSString).length - 1
        // The long line wraps: its last character is on a lower row than its first, and both rows are line 2's.
        XCTAssertGreaterThan(middle(of: lastOfLong, in: view, manager), middle(of: 4, in: view, manager))
        XCTAssertEqual(ruler.line(atY: middle(of: 0, in: view, manager)), 0)
        XCTAssertEqual(ruler.line(atY: middle(of: 4, in: view, manager)), 1)
        XCTAssertEqual(ruler.line(atY: middle(of: lastOfLong, in: view, manager)), 1)
        XCTAssertEqual(ruler.line(atY: middle(of: (text as NSString).length - 1, in: view, manager)), 2)
        // Above the text is its first line; below it, its last.
        XCTAssertEqual(ruler.line(atY: -50), 0)
        XCTAssertEqual(ruler.line(atY: 10_000), 2)
        // A final break's empty line is the last line.
        let (ended, _) = try laidOut("a\nb\n")
        XCTAssertEqual(ended.ruler.line(atY: 10_000), 2)
    }

    func testTheRulerSelectsWholeLinesByPressDragAndShiftClick() throws {
        let long = String(repeating: "word ", count: 80)
        let text = "one\n" + long + "\nthree\nfour"
        let (view, _) = try laidOut(text)
        let ruler = view.ruler
        let string = text as NSString
        let three = string.range(of: "three").location
        let four = string.range(of: "four").location
        // A press: the line with its break; the last line to the text's end.
        XCTAssertEqual(ruler.pressed(1, shift: false).selection, NSRange(location: 4, length: three - 4))
        XCTAssertEqual(ruler.pressed(3, shift: false).selection, NSRange(location: four, length: string.length - four))
        // A drag, down and up.
        XCTAssertEqual(ruler.dragged(from: 0, to: 2), NSRange(location: 0, length: four))
        XCTAssertEqual(ruler.dragged(from: 3, to: 1), NSRange(location: 4, length: string.length - 4))
        // Shift-click from a selection of line 2: down to line 4, then up to line 1 from its far end.
        view.textView.setSelectedRange(NSRange(location: 4, length: three - 4))
        let down = ruler.pressed(3, shift: true)
        XCTAssertEqual(down.anchor, 1)
        XCTAssertEqual(down.selection, NSRange(location: 4, length: string.length - 4))
        let up = ruler.pressed(0, shift: true)
        XCTAssertEqual(up.anchor, 1)
        XCTAssertEqual(up.selection, NSRange(location: 0, length: three))
    }

    func testTheScriptAppliesTabAndTheLineKeysAsTyping() throws {
        let (view, window) = shown("one\ntwo\nthree")
        defer { window.close() }
        let text = view.textView
        var heard: [String] = []
        view.onChange = { heard.append($0) }
        // Tab at a caret goes to the next stop by the view's tabs; Shift-Tab takes it back.
        text.tabs = UnderlingLineEditing.Tabs(soft: true, width: 2)
        text.setSelectedRange(NSRange(location: 5, length: 0))
        text.insertTab(nil)
        XCTAssertEqual(text.string, "one\nt wo\nthree")
        text.insertBacktab(nil)
        XCTAssertEqual(text.string, "one\nt wo\nthree", "outdent moves only leading space")
        // A key routed as the keymap names it: ⌥↓ moves the line, and the host hears each change once.
        let optionDown = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.option, .numericPad, .function],
                                                        timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                        characters: "\u{F701}", charactersIgnoringModifiers: "\u{F701}",
                                                        isARepeat: false, keyCode: 125))
        XCTAssertEqual(text.lineCommand(optionDown), .moveDown)
        text.keyDown(with: optionDown)
        XCTAssertEqual(text.string, "one\nthree\nt wo")
        XCTAssertEqual(text.selectedRange(), NSRange(location: 12, length: 0))
        XCTAssertTrue(text.perform(.deleteLine))
        XCTAssertEqual(text.string, "one\nthree")
        XCTAssertEqual(heard, ["one\nt wo\nthree", "one\nthree\nt wo", "one\nthree"])
        // A move at the text's edge changes nothing and says nothing.
        text.setSelectedRange(NSRange(location: 0, length: 0))
        XCTAssertTrue(text.perform(.moveUp))
        XCTAssertEqual(heard.count, 3)
        // Not editable: the keys are left to the text view.
        text.isEditable = false
        XCTAssertFalse(text.perform(.duplicateDown))
        XCTAssertEqual(text.string, "one\nthree")
    }
}
