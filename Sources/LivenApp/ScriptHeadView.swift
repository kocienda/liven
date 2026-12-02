// One shot's head in the Script, standing above the line of the shot's first word: its number, kind, name and note,
// the fields its kind alone has (a split's side, a pip's corner, inset and window, an overlay's scrim), and its
// length, which a shot that adds its own time takes typed. Its fields edit the shot as the
// Breakdown list's row does, through the same handler. A press on the head's ground selects the shot; one dragged
// by its number, which is its grip, carries the head to another word, the ghost of where it would land drawn by the
// Script; the first shot, which starts at 0, does not drag. A shot whose cue lands on no word says its words are
// gone, in the caution tone, and is cued again by a drag or by its menu's Cue Shot at Caret.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class ScriptHeadView: NSView, NSDraggingSource {
    static let height: CGFloat = 44

    /// A field ended its edit, as the Breakdown list's rows send it.
    var onEdit: (String, BreakdownPanel.Change) -> Void = { _, _ in }
    /// The head was pressed without being dragged.
    var onSelect: (String) -> Void = { _ in }
    /// The head is being dragged: the point in the Script's text view, or nil when the drag ends without a drop.
    var onDrag: (String, NSPoint?) -> Void = { _, _ in }
    /// The head was dropped at a point in the Script's text view.
    var onDrop: (String, NSPoint) -> Void = { _, _ in }
    /// Cue Shot at Caret was chosen from the head's menu.
    var onCueAtCaret: (String) -> Void = { _ in }

    private(set) var row: BreakdownList.Row?
    /// Whether the head may be dragged: false for the first shot.
    var draggable = true
    var selected = false { didSet { if selected != oldValue { needsDisplay = true } } }
    /// Whether the playhead is in the time this shot adds, which has no word to mark.
    var current = false { didSet { if current != oldValue { needsDisplay = true } } }

    private let number = NSTextField(labelWithString: "")
    private let kind = NSPopUpButton()
    private let name = ScriptHeadView.field("Name")
    private let note = ScriptHeadView.field("Note")
    private let side = ShotKindFields()
    private let length = ScriptHeadView.field("Length")
    /// What a broken shot shows in its note's place: that its words are gone, and why.
    private let gone = NSTextField(labelWithString: "")
    private var press: NSPoint?
    private var dragging = false
    /// Whether the press became a drag of the shot's mention out of the Script, after which the release does nothing.
    private var draggedOut = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        number.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .semibold)
        number.textColor = .secondaryLabelColor
        kind.addItems(withTitles: Breakdown.Kind.allCases.map(\.rawValue))
        kind.font = Pane.label
        kind.setAccessibilityLabel("Kind")
        kind.target = self
        kind.action = #selector(choseKind(_:))
        name.font = Pane.title
        name.action = #selector(typedName(_:))
        note.font = Pane.label
        note.textColor = .secondaryLabelColor
        note.placeholderString = "What this shot shows"
        note.action = #selector(typedNote(_:))
        length.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .regular)
        length.textColor = .secondaryLabelColor
        length.alignment = .right
        length.action = #selector(typedLength(_:))
        for field in [name, note, length] { field.target = self }
        side.onChange = { [weak self] change in self?.send(change) }
        gone.font = Pane.label
        gone.textColor = .systemOrange
        gone.lineBreakMode = .byTruncatingTail
        gone.isHidden = true
        gone.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        gone.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        // The name keeps the width it needs and the note takes the room left over.
        note.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        note.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        name.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        name.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        for v in [number, kind, side, length] as [NSView] {
            v.setContentHuggingPriority(.required, for: .horizontal)
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let stack = NSStackView(views: [number, kind, name, note, gone, side, length])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        // Spare width goes to the note, never between the views.
        stack.distribution = .fill
        stack.setHuggingPriority(.defaultLow, for: .horizontal)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -3),
            name.widthAnchor.constraint(greaterThanOrEqualToConstant: 80),
            length.widthAnchor.constraint(equalToConstant: 56),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("made in code") }

    override var isFlipped: Bool { true }

    /// The number is the grip a head is dragged by.
    override func resetCursorRects() {
        guard draggable else { return }
        addCursorRect(convert(number.bounds, from: number).insetBy(dx: -6, dy: -8), cursor: .openHand)
    }

    /// A field of the head: plain text that takes typing and sends when its edit ends.
    private static func field(_ label: String) -> NSTextField {
        let field = NSTextField(string: "")
        field.isBordered = false
        field.drawsBackground = false
        field.isEditable = true
        field.lineBreakMode = .byTruncatingTail
        field.cell?.usesSingleLineMode = true
        field.cell?.sendsActionOnEndEditing = true
        field.setAccessibilityLabel(label)
        return field
    }

    func show(_ row: BreakdownList.Row) {
        self.row = row
        number.stringValue = "\(row.number)"
        kind.selectItem(withTitle: row.kind.rawValue)
        // A field being typed in keeps what is typed until its edit ends.
        if name.currentEditor() == nil { name.stringValue = row.name }
        if note.currentEditor() == nil { note.stringValue = row.note }
        note.toolTip = row.note.isEmpty ? nil : row.note
        side.show(row)
        if length.currentEditor() == nil { length.stringValue = BreakdownList.lengthText(row.length) }
        length.isEditable = row.given != nil
        length.isSelectable = row.given != nil
        length.toolTip = row.given == nil ? "This shot runs from its words to the next shot's." : "The seconds this shot adds to the video."
        number.toolTip = draggable ? "Drag to start the shot on another word" : "The first shot starts at 0"
        // A shot whose words are gone shows that in its note's place, with why, until it is cued again.
        note.isHidden = row.broken != nil
        gone.isHidden = row.broken == nil
        gone.stringValue = row.broken.map { "Its words are gone: \($0)" } ?? ""
        gone.toolTip = row.broken.map { "\($0)\n\nDrag the shot's number onto a word, or choose Cue Shot at Caret from this head's menu." }
        name.textColor = row.broken == nil ? .labelColor : .systemOrange
        window?.invalidateCursorRects(for: self)
        setAccessibilityLabel("Shot \(row.number), \(row.name), \(row.kind.rawValue)")
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let box = bounds.insetBy(dx: 0, dy: 4).offsetBy(dx: 0, dy: -3)
        let path = NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6)
        let ground = selected ? NSColor.selectedContentBackgroundColor.withAlphaComponent(0.18)
            : current ? NSColor.controlAccentColor.withAlphaComponent(0.10)
            : row?.broken != nil ? NSColor.systemOrange.withAlphaComponent(0.10) : NSColor.quaternaryLabelColor.withAlphaComponent(0.08)
        ground.setFill()
        path.fill()
        (selected ? NSColor.controlAccentColor : row?.broken != nil ? NSColor.systemOrange : NSColor.separatorColor).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    /// A broken shot's menu: Cue Shot at Caret, which starts it on the word the Script's caret stands for.
    override func menu(for event: NSEvent) -> NSMenu? {
        guard row?.broken != nil else { return super.menu(for: event) }
        let menu = NSMenu()
        let item = NSMenuItem(title: "Cue Shot at Caret", action: #selector(cueAtCaret(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    @objc private func cueAtCaret(_ sender: Any?) {
        guard let row else { return }
        onCueAtCaret(row.name)
    }

    // MARK: pressing and dragging

    override func mouseDown(with event: NSEvent) {
        press = convert(event.locationInWindow, from: nil)
        dragging = false
        draggedOut = false
    }

    override func mouseDragged(with event: NSEvent) {
        // Carried out of the Script to either side, toward the sidebar's prompt, the head becomes the shot's mention:
        // the move inside it ends. Past its top or bottom the head still moves its cut, the Script scrolling under it.
        if let row, press != nil, !draggedOut, let text = superview,
           Self.leavesSideways(text.convert(event.locationInWindow, from: nil), visible: text.visibleRect) {
            if dragging {
                NSCursor.pop()
                onDrag(row.name, nil)
            }
            dragging = false
            press = nil
            draggedOut = true
            let item = NSDraggingItem(pasteboardWriter: UnderlingMentions.item(for: "#" + row.name))
            item.setDraggingFrame(bounds, contents: snapshot())
            beginDraggingSession(with: [item], event: event, source: self)
            return
        }
        guard let row, let press, draggable, let text = superview else { return }
        let here = convert(event.locationInWindow, from: nil)
        if !dragging, hypot(here.x - press.x, here.y - press.y) < 4 { return }
        if !dragging { NSCursor.closedHand.push() }
        dragging = true
        text.autoscroll(with: event)
        onDrag(row.name, text.convert(event.locationInWindow, from: nil))
    }

    override func mouseUp(with event: NSEvent) {
        defer { press = nil; dragging = false }
        guard let row, !draggedOut else { return }
        if dragging, let text = superview {
            NSCursor.pop()
            onDrag(row.name, nil)
            onDrop(row.name, text.convert(event.locationInWindow, from: nil))
        } else if press != nil {
            onSelect(row.name)
        }
    }

    /// Whether a point in the Script's text view has left its visible part to the left or the right, where a drag
    /// carries the shot out; above or below it the Script autoscrolls and the cut moves on.
    static func leavesSideways(_ point: NSPoint, visible: NSRect) -> Bool {
        point.x < visible.minX || point.x > visible.maxX
    }

    /// The head as it draws, for the image a drag of its mention carries.
    private func snapshot() -> NSImage {
        let image = NSImage(size: bounds.size)
        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else { return image }
        cacheDisplay(in: bounds, to: rep)
        image.addRepresentation(rep)
        return image
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .copy : []
    }

    // MARK: fields

    private func send(_ change: BreakdownPanel.Change) {
        guard let row else { return }
        show(row)
        onEdit(row.name, change)
    }

    @objc private func choseKind(_ sender: Any?) {
        guard let row, let chosen = kind.titleOfSelectedItem.flatMap(Breakdown.Kind.init(rawValue:)), chosen != row.kind else { return }
        send(.kind(chosen))
    }

    @objc private func typedName(_ sender: Any?) {
        guard let row else { return }
        let typed = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed != row.name { send(.name(typed)) }
    }

    @objc private func typedNote(_ sender: Any?) {
        guard let row else { return }
        let typed = note.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed != row.note { send(.note(typed)) }
    }

    @objc private func typedLength(_ sender: Any?) {
        guard let row, let given = row.given else { return }
        let text = length.stringValue.trimmingCharacters(in: CharacterSet(charactersIn: " s"))
        guard let seconds = Double(text) else { return show(row) }
        if abs(seconds - given) > 0.004 { send(.length(seconds)) } else { show(row) }
    }
}
