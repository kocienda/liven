// The ruler of line numbers beside one of Underling's text views, the Script's or the prompt's: the 1-based number of
// each line of the text, a `\r\n` one break, beside its first fragment in the muted tone, and the gestures Tug's
// gutter takes. A press on a number selects that line whole with its break, the last line to the text's end; a drag
// extends line by line in either direction with the moving end under the pointer; held past the top or bottom edge, a
// timer keeps scrolling and extending until the button comes up; Shift-click extends the selection from its far end.
// Control-click and the other buttons go where they went before. A wrapped line is one number, on its first row, and a
// press anywhere in its rows' height selects it. The ranges are `UnderlingLineEditing`'s.
import AppKit

public final class UnderlingLineRuler: NSRulerView {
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

    public init(textView: NSTextView, tokens: @escaping () -> UnderlingTokens) {
        self.textView = textView
        self.tokens = tokens
        super.init(scrollView: nil, orientation: .verticalRuler)
        clientView = textView
        ruleThickness = 40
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

    // MARK: The gesture

    public override func mouseDown(with event: NSEvent) {
        guard let textView, let window, !event.modifierFlags.contains(.control) else {
            super.mouseDown(with: event)
            return
        }
        window.makeFirstResponder(textView)
        let line = line(atY: textView.convert(event.locationInWindow, from: nil).y)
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
    }
}
