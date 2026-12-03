// The ruler of line numbers beside one of Underling's text views, the Script's or the prompt's: the 1-based number of
// each line of the text, a `\r\n` one break, beside its first fragment in the muted tone, and the gestures Tug's
// gutter takes. A press on a number selects that line whole with its break, the last line to the text's end; a drag
// extends line by line in either direction with the moving end under the pointer; held past the top or bottom edge, a
// timer keeps scrolling and extending until the button comes up; Shift-click extends the selection from its far end.
// Control-click and the other buttons go where they went before. A wrapped line is one number, on its first row, and a
// press anywhere in its rows' height selects it. The ranges are `UnderlingLineEditing`'s.
// A host may mark stretches of the text two ways: a bar down the ruler's trailing edge, beside the numbers, and
// brackets in a lane the ruler opens at its leading edge, each the whole height of its stretch with its title set down
// it from its top. A bar stands inside whichever bracket holds its lines.
import AppKit

/// A stretch of the text the ruler brackets in its leading lane, with a title set down the bracket from its top.
public struct UnderlingRulerBracket: Equatable {
    public var range: NSRange
    public var title: String

    public init(range: NSRange, title: String) {
        self.range = range
        self.title = title
    }
}

public final class UnderlingLineRuler: NSRulerView, NSDraggingSource {
    private weak var textView: NSTextView?
    private let tokens: () -> UnderlingTokens
    private var starts: [Int] = [0]
    private var startsOf = ""

    /// How often a held drag reads its line again while the view scrolls under a still pointer: an interval rather
    /// than a display link, so it runs in a window that is not in front.
    static let tick: TimeInterval = 0.033

    /// A drag under way: the line it is anchored on, the line under the pointer, and the last event, whose place the
    /// timer reads again as the view scrolls.
    private struct Drag {
        var anchor: Int
        var head: Int
        var event: NSEvent
    }

    private var drag: Drag?
    /// The line the last gesture was anchored on and the selection it left, so a Shift-click after it extends from
    /// that line rather than from whichever end the selection reads as.
    private var last: (anchor: Int, selection: NSRange)?
    /// The mention for whole lines selected, which a press on their numbers drags out instead of selecting; nil
    /// drags nothing, and a press only selects.
    public var lineDrag: ((NSRange) -> String?)?
    /// How far the pointer moves before a press on a selection's numbers becomes a drag of it.
    static let dragDistance: CGFloat = 4
    /// A stretch of the text the host marks with a bar down the ruler's trailing edge, beside every line it stands on;
    /// nil draws none.
    public var bar: NSRange? { didSet { if bar != oldValue { needsDisplay = true } } }
    /// The stretches the ruler brackets in a lane at its leading edge, which it opens while there are any.
    public var brackets: [UnderlingRulerBracket] = [] {
        didSet {
            guard brackets != oldValue else { return }
            let thickness = Self.numbersWidth + (brackets.isEmpty ? 0 : Self.bracketLane)
            if ruleThickness != thickness { ruleThickness = thickness }
            needsDisplay = true
        }
    }
    /// The width the numbers and the bar take.
    static let numbersWidth: CGFloat = 40
    /// The width of the brackets' lane: a title set on its side, then the bracket's line.
    static let bracketLane: CGFloat = 18

    public init(textView: NSTextView, tokens: @escaping () -> UnderlingTokens) {
        self.textView = textView
        self.tokens = tokens
        super.init(scrollView: nil, orientation: .verticalRuler)
        clientView = textView
        ruleThickness = Self.numbersWidth
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSText.didChangeNotification, object: textView)
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var scrollView: NSScrollView? {
        didSet {
            guard let clip = scrollView?.contentView else { return }
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.boundsDidChangeNotification, object: clip)
        }
    }

    @objc private func redraw() { needsDisplay = true }

    /// Each line's start, a `\r\n` one break: the script reader's own rule.
    static func lineStarts(_ text: NSString) -> [Int] {
        Narration.lineStarts(of: text as String)
    }

    /// The text's line starts, read again only when the text has changed.
    var lineStarts: [Int] {
        guard let textView else { return [0] }
        if startsOf != textView.string {
            starts = Self.lineStarts(textView.string as NSString)
            startsOf = textView.string
        }
        return starts
    }

    // MARK: Where a point is

    /// The line at a height in the text view's own coordinates: the line whose rows hold it, the first above the
    /// text and the last below it, the empty line after a final break where the text ends in one.
    func line(atY y: CGFloat) -> Int {
        guard let textView, let manager = textView.layoutManager, let container = textView.textContainer else { return 0 }
        let starts = lineStarts
        let length = (textView.string as NSString).length
        guard length > 0 else { return 0 }
        manager.ensureLayout(for: container)
        let inContainer = y - textView.textContainerOrigin.y
        let extra = manager.extraLineFragmentRect
        if !extra.isEmpty, inContainer >= extra.minY { return starts.count - 1 }
        let glyph = manager.glyphIndex(for: NSPoint(x: 0, y: inContainer), in: container)
        let character = manager.characterIndexForGlyph(at: glyph)
        return UnderlingLineEditing.line(at: min(character, length), starts: starts)
    }

    /// What a press on a line's number selects, with the line the gesture is anchored on: the line alone, or with
    /// Shift the lines from the selection's far end (or the last gesture's anchor, where the selection is still the
    /// one it left) to this one.
    func pressed(_ line: Int, shift: Bool) -> (anchor: Int, selection: NSRange) {
        guard let textView else { return (line, NSRange(location: 0, length: 0)) }
        let starts = lineStarts
        let length = (textView.string as NSString).length
        var anchor = line
        if shift {
            let current = textView.selectedRange()
            if let last, last.selection == current {
                anchor = last.anchor
            } else {
                let touched = UnderlingLineEditing.touchedLines(current, starts: starts)
                anchor = line >= touched.lowerBound ? touched.lowerBound : touched.upperBound
            }
        }
        return (anchor, UnderlingLineEditing.lineSpan(from: anchor, to: line, starts: starts, length: length))
    }

    /// What a drag from the anchor's line to another selects.
    func dragged(from anchor: Int, to head: Int) -> NSRange {
        let length = (textView?.string as NSString?)?.length ?? 0
        return UnderlingLineEditing.lineSpan(from: anchor, to: head, starts: lineStarts, length: length)
    }

    /// The selection a press on a line's number drags out rather than selects: the selection, where a host drags
    /// lines, the press has no Shift, and the selection is whole lines that hold the pressed one; nil otherwise.
    func dragsOut(pressedLine line: Int, shift: Bool) -> NSRange? {
        guard lineDrag != nil, !shift, let textView else { return nil }
        let selection = textView.selectedRange()
        guard selection.length > 0 else { return nil }
        let starts = lineStarts
        let touched = UnderlingLineEditing.touchedLines(selection, starts: starts)
        let whole = UnderlingLineEditing.lineSpan(from: touched.lowerBound, to: touched.upperBound, starts: starts,
                                                  length: (textView.string as NSString).length)
        guard whole == selection, touched.contains(line) else { return nil }
        return selection
    }

    // MARK: The gesture

    public override func mouseDown(with event: NSEvent) {
        guard let textView, let window, !event.modifierFlags.contains(.control) else {
            super.mouseDown(with: event)
            return
        }
        window.makeFirstResponder(textView)
        let line = line(atY: textView.convert(event.locationInWindow, from: nil).y)
        if let range = dragsOut(pressedLine: line, shift: event.modifierFlags.contains(.shift)) {
            return dragOut(range, line: line, from: event, in: window)
        }
        let (anchor, _) = pressed(line, shift: event.modifierFlags.contains(.shift))
        drag = Drag(anchor: anchor, head: line, event: event)
        select(stillSelecting: true)
        let timer = Timer(timeInterval: Self.tick, target: self, selector: #selector(tickDrag), userInfo: nil, repeats: true)
        RunLoop.current.add(timer, forMode: .eventTracking)
        defer { timer.invalidate() }
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            drag?.event = next
            track()
        }
        select(stillSelecting: false)
        if let drag { last = (drag.anchor, textView.selectedRange()) }
        drag = nil
    }

    /// Scrolls while the pointer is held past the top or bottom edge, and reads the line under it again, which the
    /// scroll has moved on.
    @objc private func tickDrag() {
        guard let textView, let drag else { return }
        let point = textView.convert(drag.event.locationInWindow, from: nil)
        let visible = textView.visibleRect
        if point.y < visible.minY || point.y > visible.maxY { textView.autoscroll(with: drag.event) }
        track()
    }

    private func track() {
        guard let textView, let drag else { return }
        let head = line(atY: textView.convert(drag.event.locationInWindow, from: nil).y)
        guard head != drag.head else { return }
        self.drag?.head = head
        select(stillSelecting: true)
    }

    private func select(stillSelecting: Bool) {
        guard let textView, let drag else { return }
        textView.setSelectedRange(dragged(from: drag.anchor, to: drag.head),
                                  affinity: drag.head < drag.anchor ? .upstream : .downstream,
                                  stillSelecting: stillSelecting)
    }

    /// A press on a whole-line selection's numbers: a move past `dragDistance` drags the lines out as their mention,
    /// and a release without one selects the pressed line as a press would.
    private func dragOut(_ range: NSRange, line: Int, from event: NSEvent, in window: NSWindow) {
        let start = event.locationInWindow
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            let moved = hypot(next.locationInWindow.x - start.x, next.locationInWindow.y - start.y)
            guard moved >= Self.dragDistance else { continue }
            guard let mention = lineDrag?(range) else { break }
            let item = NSDraggingItem(pasteboardWriter: UnderlingMentions.item(for: mention))
            let frame = rowsRect(of: range)
            item.setDraggingFrame(frame, contents: snapshot(of: frame))
            beginDraggingSession(with: [item], event: next, source: self)
            return
        }
        let (anchor, selection) = pressed(line, shift: false)
        textView?.setSelectedRange(selection)
        last = (anchor, selection)
    }

    /// The ruler's rows beside a range of the text, in the ruler's coordinates and within its bounds.
    private func rowsRect(of range: NSRange) -> NSRect {
        guard let textView, let manager = textView.layoutManager, let container = textView.textContainer else { return bounds }
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        var rect = manager.boundingRect(forGlyphRange: glyphs, in: container)
        rect.origin.y += textView.textContainerOrigin.y
        let inRuler = convert(rect, from: textView)
        let rows = NSRect(x: bounds.minX, y: inRuler.minY, width: bounds.width, height: inRuler.height).intersection(visibleRect)
        return rows.isEmpty ? NSRect(x: bounds.minX, y: visibleRect.minY, width: bounds.width, height: 16) : rows
    }

    /// The ruler as it draws a rect, for the image a drag carries.
    private func snapshot(of rect: NSRect) -> NSImage {
        let image = NSImage(size: rect.size)
        guard let rep = bitmapImageRepForCachingDisplay(in: rect) else { return image }
        cacheDisplay(in: rect, to: rep)
        image.addRepresentation(rep)
        return image
    }

    public func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .copy : []
    }

    // MARK: Drawing

    /// Beside a scroll view that draws no ground, as the prompt's, the numbers stand on what is behind it rather than
    /// on the ruler's own ground; beside one that draws its ground, as the Script's, the ruler draws as it always has.
    public override func draw(_ dirtyRect: NSRect) {
        guard let scrollView, !scrollView.drawsBackground else { return super.draw(dirtyRect) }
        drawHashMarksAndLabels(in: dirtyRect)
    }

    public override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let textView, let manager = textView.layoutManager, let container = textView.textContainer else { return }
        let text = textView.string as NSString
        let starts = lineStarts
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: tokens().muted]
        let visible = textView.visibleRect
        let glyphs = manager.glyphRange(forBoundingRect: visible.offsetBy(dx: -textView.textContainerOrigin.x,
                                                                         dy: -textView.textContainerOrigin.y), in: container)
        let characters = manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        // The first line at or before the first visible character, then each line whose start is visible.
        var index = max(0, (starts.lastIndex { $0 <= characters.location }) ?? 0)
        let origin = textView.textContainerOrigin
        while index < starts.count {
            let start = starts[index]
            if start > NSMaxRange(characters) { break }
            if start >= text.length, text.length > 0, index > 0 { break }
            let used: NSRect
            if text.length == 0 {
                used = manager.extraLineFragmentUsedRect
            } else {
                let glyph = manager.glyphIndexForCharacter(at: min(start, text.length - 1))
                used = manager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
            }
            let label = NSAttributedString(string: "\(index + 1)", attributes: attributes)
            let size = label.size()
            let baselineMid = NSPoint(x: 0, y: origin.y + used.minY + (used.height - size.height) / 2)
            let y = convert(baselineMid, from: textView).y
            label.draw(at: NSPoint(x: ruleThickness - size.width - 8, y: y))
            index += 1
        }
        drawBrackets()
        drawBar()
    }

    /// The top and the foot, in the ruler's space, of the rows a stretch of the text stands on: from the top of its
    /// first character's row, or with `roomAbove` the top of the room the text view opens above that row for the
    /// views standing there, to the foot of its last's. Nil for a stretch past the text's end.
    private func span(of range: NSRange, roomAbove: Bool = false) -> (top: CGFloat, bottom: CGFloat)? {
        guard range.length > 0, let textView, let manager = textView.layoutManager else { return nil }
        let length = (textView.string as NSString).length
        guard range.location < length else { return nil }
        let first = manager.glyphIndexForCharacter(at: range.location)
        let last = manager.glyphIndexForCharacter(at: min(NSMaxRange(range), length) - 1)
        let top = roomAbove ? manager.lineFragmentRect(forGlyphAt: first, effectiveRange: nil).minY
            : manager.lineFragmentUsedRect(forGlyphAt: first, effectiveRange: nil).minY
        let bottom = manager.lineFragmentUsedRect(forGlyphAt: last, effectiveRange: nil).maxY
        let origin = textView.textContainerOrigin
        let a = convert(NSPoint(x: 0, y: origin.y + top), from: textView).y
        let b = convert(NSPoint(x: 0, y: origin.y + bottom), from: textView).y
        return (min(a, b), max(a, b))
    }

    /// Each bracket that shows: a line down the lane's trailing side with a short foot at each end, from the top of the
    /// room above its first row, where its heads stand, to the foot of its last row, a little in so two brackets that
    /// meet stay apart, and its title set down it from its top, cut to its height.
    private func drawBrackets() {
        guard !brackets.isEmpty else { return }
        let tone = tokens().muted
        let x = Self.bracketLane - 4
        let font = NSFont.systemFont(ofSize: 10, weight: .semibold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: tone, .paragraphStyle: paragraph]
        for bracket in brackets {
            guard let (top, bottom) = span(of: bracket.range, roomAbove: true), bottom > visibleRect.minY, top < visibleRect.maxY else { continue }
            let a = top + 3, b = bottom - 3
            guard b - a > 6 else { continue }
            tone.setFill()
            NSRect(x: x, y: a, width: 1.5, height: b - a).fill()
            NSRect(x: x, y: a, width: 4, height: 1.5).fill()
            NSRect(x: x, y: b - 1.5, width: 4, height: 1.5).fill()
            let room = b - a - 6
            guard room > 12, let context = NSGraphicsContext.current?.cgContext else { continue }
            context.saveGState()
            // Turned a quarter so the title reads down the bracket, its baseline toward the line.
            context.translateBy(x: x - 2, y: a + 3)
            context.rotate(by: .pi / 2)
            NSAttributedString(string: bracket.title, attributes: attributes)
                .draw(with: NSRect(x: 0, y: 0, width: room, height: font.boundingRectForFont.height),
                      options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            context.restoreGState()
        }
    }

    /// The host's stretch as a bar beside its lines, from the top of its first line to the foot of its last.
    private func drawBar() {
        guard let bar, bar.length > 0, let textView, let manager = textView.layoutManager else { return }
        let length = (textView.string as NSString).length
        guard bar.location < length else { return }
        let first = manager.glyphIndexForCharacter(at: bar.location)
        let last = manager.glyphIndexForCharacter(at: min(NSMaxRange(bar), length) - 1)
        let top = manager.lineFragmentUsedRect(forGlyphAt: first, effectiveRange: nil).minY
        let bottom = manager.lineFragmentUsedRect(forGlyphAt: last, effectiveRange: nil).maxY
        let origin = textView.textContainerOrigin
        let a = convert(NSPoint(x: 0, y: origin.y + top), from: textView).y
        let b = convert(NSPoint(x: 0, y: origin.y + bottom), from: textView).y
        let rect = NSRect(x: ruleThickness - 4, y: min(a, b), width: 3, height: abs(b - a))
        tokens().atom.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 1.5, yRadius: 1.5).fill()
    }
}
