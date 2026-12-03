import AppKit
import LivenAppCore

/// A shot's field, in a head of the Script and a row of the Shots tab. Its first click selects all it holds, so typing
/// or dictating replaces it, as a rename in the Finder does; a click in it while it is being typed in places the caret
/// as in any field. It draws its own box in place of the system's focus ring (`FieldBox`): solid, with a 1-point accent
/// border, while its text is being typed in, and faint while the pointer is over it and it takes typing. The text is
/// always inset in the box, so it does not move when typing starts or ends.
class SelectingField: NSTextField {
    override class var cellClass: AnyClass? {
        get { BoxCell.self }
        set {}
    }

    /// Whether the pointer is over the field.
    private var hovered = false {
        didSet { if hovered != oldValue { needsDisplay = true } }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        focusRingType = .none
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("made in code") }

    /// The text's baselines stand inside the box's inset, so a label set beside the field lines up with its text.
    override var firstBaselineOffsetFromTop: CGFloat { super.firstBaselineOffsetFromTop + FieldBox.vertical }
    override var lastBaselineOffsetFromBottom: CGFloat { super.lastBaselineOffsetFromBottom + FieldBox.vertical }

    override func mouseDown(with event: NSEvent) {
        guard currentEditor() == nil, isEditable, isEnabled, let window else {
            super.mouseDown(with: event)
            return
        }
        // A field made first responder selects its whole text.
        if window.makeFirstResponder(self) { currentEditor()?.selectAll(nil) }
    }

    // MARK: the box

    /// Whether the field's text is being typed in.
    var isTyping: Bool { currentEditor() != nil }

    override func draw(_ dirtyRect: NSRect) {
        drawBox()
        super.draw(dirtyRect)
    }

    private func drawBox() {
        let typing = isTyping
        guard typing || (hovered && isEditable && isEnabled) else { return }
        let box = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: FieldBox.radius, yRadius: FieldBox.radius)
        box.lineWidth = 1
        if typing {
            NSColor.textBackgroundColor.setFill()
            box.fill()
            NSColor.controlAccentColor.setStroke()
        } else {
            NSColor.textBackgroundColor.withAlphaComponent(0.45).setFill()
            box.fill()
            NSColor.controlAccentColor.withAlphaComponent(0.35).setStroke()
        }
        box.stroke()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    override func textDidBeginEditing(_ notification: Notification) {
        super.textDidBeginEditing(notification)
        needsDisplay = true
    }

    override func textDidEndEditing(_ notification: Notification) {
        super.textDidEndEditing(notification)
        needsDisplay = true
    }

    override func becomeFirstResponder() -> Bool {
        defer { needsDisplay = true }
        return super.becomeFirstResponder()
    }

    /// The field's cell: its text drawn, typed in and measured inside the box's inset, the same rect whether or not it
    /// is being typed in.
    final class BoxCell: NSTextFieldCell {
        let inset = NSSize(width: FieldBox.horizontal, height: FieldBox.vertical)

        private func inner(_ rect: NSRect) -> NSRect { rect.insetBy(dx: inset.width, dy: inset.height) }

        override func drawingRect(forBounds rect: NSRect) -> NSRect { super.drawingRect(forBounds: inner(rect)) }

        override func cellSize(forBounds rect: NSRect) -> NSSize {
            var size = super.cellSize(forBounds: inner(rect))
            size.width += 2 * inset.width
            size.height += 2 * inset.height
            return size
        }

        override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, event: NSEvent?) {
            super.edit(withFrame: inner(rect), in: controlView, editor: textObj, delegate: delegate, event: event)
        }

        override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?,
                             start selStart: Int, length selLength: Int) {
            super.select(withFrame: inner(rect), in: controlView, editor: textObj, delegate: delegate, start: selStart, length: selLength)
        }
    }
}
