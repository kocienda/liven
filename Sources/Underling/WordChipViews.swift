// A narration's words as chips the user corrects in place, with Phraso's behavior: the first click on a chip selects
// the whole word and a second places the caret; Return and Escape both keep the edit and let go of the keyboard; Delete
// on the whole word takes the word out and selects the next; a chip left empty is taken out; Tab and Shift-Tab go to
// the next and previous word; and a click in the gap between two chips puts a new chip there, which becomes a word once
// it has text. Return on a heard word confirms it. A drag from one chip across others, or Shift-click on one, reaches a
// selection of words from the chip first pressed, which the host keeps and shows again as `selected`, an outline in the
// accent around each word in it. The view changes nothing itself: each change goes to the host as a `NarrationEdit`,
// and the host shows the words again once it has kept them.
import AppKit

public final class UnderlingWordChipsView: NSView, NSTextFieldDelegate {
    /// A change to the words; the host keeps it and shows the words again, and answers false where it did not.
    public var onEdit: ((NarrationEdit) -> Bool)?
    /// A word was clicked into, by its place.
    public var onPick: ((Int) -> Void)?
    /// A drag from the word clicked into, or a Shift-click, reached the word at this place.
    public var onReach: ((Int) -> Void)?
    /// The words the host has selected, outlined.
    public var selected: ClosedRange<Int>? { didSet { if selected != oldValue { showSelected() } } }

    public private(set) var shown: [UnderlingWordChip] = []
    private var tokens: UnderlingTokens
    private(set) var cells: [UnderlingWordCell] = []
    /// The chip whose field has the keyboard, by its place among the cells, its text so far, and whether Return
    /// ended it.
    private var editing: (index: Int, draft: String, returned: Bool)?
    /// The place of a chip put in by a click and not yet a word.
    private(set) var pending: Int?
    /// The chip to take the keyboard once the words are shown again, after Delete.
    private var refocus: Int?
    /// The cell place last taken out, so a click that ended an edit can find its gap again.
    private var removedAt: Int?
    private var frames: [CGRect] = []
    private var height: NSLayoutConstraint!
    private let bar = UnderlingInsertionBar()
    private var tracking: NSTrackingArea?

    public init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        height = heightAnchor.constraint(equalToConstant: 0)
        height.priority = .defaultHigh
        height.isActive = true
        addSubview(bar)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var isFlipped: Bool { true }

    /// The words to show. A word being typed in keeps its text where the words are the same.
    public func show(_ chips: [UnderlingWordChip]) {
        if chips == shown, editing != nil || pending != nil {
            return
        }
        if let window, let f = window.firstResponder as? NSText, f.isDescendant(of: self) {
            editing = nil
            window.makeFirstResponder(nil)
        }
        editing = nil
        pending = nil
        shown = chips
        rebuild()
        if let target = refocus {
            refocus = nil
            focus(target)
        }
    }

    public func setTokens(_ tokens: UnderlingTokens) {
        self.tokens = tokens
        rebuild()
    }

    /// The chips as the cells show them: the words, with a chip put in by a click at its place.
    private var display: [UnderlingWordChip] {
        guard let pending else { return shown }
        var out = shown
        out.insert(UnderlingWordChip(""), at: pending)
        return out
    }

    /// The word a cell shows, by its place, or nil for the chip put in by a click.
    private func word(_ k: Int) -> Int? {
        guard let pending else { return k }
        if k == pending { return nil }
        return k > pending ? k - 1 : k
    }

    private func rebuild() {
        let chips = display
        while cells.count > chips.count { cells.removeLast().removeFromSuperview() }
        while cells.count < chips.count {
            let cell = UnderlingWordCell(tokens: tokens)
            cell.field.delegate = self
            cell.field.began = { [weak self, weak cell] in
                guard let self, let cell, let k = self.cells.firstIndex(where: { $0 === cell }) else { return }
                self.began(k)
            }
            cell.field.dragged = { [weak self] event in self?.reach(event) }
            addSubview(cell, positioned: .below, relativeTo: bar)
            cells.append(cell)
        }
        for (k, (cell, chip)) in zip(cells, chips).enumerated() { cell.show(chip, keepText: editing?.index == k, tokens: tokens) }
        showSelected()
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    public override func layout() {
        super.layout()
        let sizes = cells.enumerated().map { k, cell in
            cell.size(for: editing?.index == k ? editing!.draft : cell.field.stringValue)
        }
        let laid = UnderlingWordFlow.layout(sizes, width: bounds.width)
        frames = laid.frames
        for (cell, frame) in zip(cells, frames) { cell.frame = frame }
        if height.constant != laid.height { height.constant = laid.height }
    }

    // MARK: the keyboard

    private func began(_ k: Int) {
        guard k < cells.count else { return }
        editing = (k, cells[k].field.stringValue, false)
        if let i = word(k) { onPick?(i) }
    }

    public func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField, let k = cells.firstIndex(where: { $0.field === field }), editing?.index == k else { return }
        editing?.draft = field.stringValue
        needsLayout = true
    }

    public func controlTextDidEndEditing(_ obj: Notification) {
        guard let field = obj.object as? NSTextField, let k = cells.firstIndex(where: { $0.field === field }) else { return }
        ended(k, field.stringValue)
    }

    public func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let k = cells.firstIndex(where: { $0.field === control }) else { return false }
        switch selector {
        case #selector(NSResponder.insertTab(_:)): focus(k + 1); return true
        case #selector(NSResponder.insertBacktab(_:)): focus(k - 1); return true
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)):
            editing?.returned = true
            control.window?.makeFirstResponder(nil)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            // The edit is kept either way, and ends with nothing holding the keyboard.
            control.window?.makeFirstResponder(nil)
            return true
        case #selector(NSResponder.deleteBackward(_:)), #selector(NSResponder.deleteForward(_:)):
            // Delete on the whole word takes the word out, not just its letters.
            let all = NSRange(location: 0, length: (textView.string as NSString).length)
            guard all.length > 0, textView.selectedRange() == all, let i = word(k) else { return false }
            editing = nil
            refocus = NarrationEdit.focusAfterRemoving(i, count: shown.count)
            commit(.remove(i), removing: k)
            return true
        default: return false
        }
    }

    /// An edit ended, by Return, Escape, Tab or a click away: an empty chip goes, a changed word is corrected, and
    /// Return on a heard word confirms it.
    private func ended(_ k: Int, _ text: String) {
        guard let e = editing, e.index == k else { return }
        editing = nil
        let empty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard let i = word(k) else {
            pending = nil
            if empty {
                removedAt = k
                rebuild()
            } else {
                commit(.insert(k, text), removing: nil)
            }
            return
        }
        if empty { return commit(.remove(i), removing: k) }
        if text != shown[i].text { return commit(.text(i, text), removing: nil) }
        if e.returned, shown[i].heard { return commit(.confirm(i), removing: nil) }
        needsLayout = true
    }

    private func commit(_ edit: NarrationEdit, removing k: Int?) {
        removedAt = k
        if onEdit?(edit) != true {
            refocus = nil
            pending = nil
            rebuild()
        }
    }

    private func focus(_ k: Int) {
        guard cells.indices.contains(k), let window else { return }
        window.makeFirstResponder(cells[k].field)
    }

    // MARK: the gaps

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    public override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        guard let g = UnderlingWordFlow.gap(at: convert(event.locationInWindow, from: nil), in: frames) else { bar.isHidden = true; return }
        bar.frame = UnderlingInsertionBar.frame(around: g.bar)
        bar.isHidden = false
    }

    public override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        bar.isHidden = true
    }

    /// A click in a gap puts a chip there, taking the keyboard; a word being typed in is kept first, and the gap
    /// found again if keeping it took a chip out before it.
    public override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.shift), word(atWindow: event.locationInWindow) != nil { return reach(event) }
        guard let g = UnderlingWordFlow.gap(at: convert(event.locationInWindow, from: nil), in: frames) else {
            return super.mouseDown(with: event)
        }
        bar.isHidden = true
        insertChip(at: g.index)
    }

    /// Puts an empty chip at cell place `k`, taking the keyboard.
    func insertChip(at k: Int) {
        var at = k
        removedAt = nil
        if editing != nil { window?.makeFirstResponder(nil) }
        if let r = removedAt, r < at { at -= 1 }
        removedAt = nil
        at = min(max(0, at), shown.count)
        pending = at
        rebuild()
        focus(at)
    }

    // MARK: selecting

    private func showSelected() {
        for (k, cell) in cells.enumerated() {
            let on = word(k).map { selected?.contains($0) ?? false } ?? false
            if cell.selected != on { cell.selected = on }
        }
    }

    /// The word under a point of the window, by its place, or nil off the chips.
    private func word(atWindow p: NSPoint) -> Int? {
        let local = convert(p, from: nil)
        return frames.firstIndex { $0.contains(local) }.flatMap { word($0) }
    }

    private func reach(_ event: NSEvent) {
        if let i = word(atWindow: event.locationInWindow) { onReach?(i) }
    }

    /// A Shift-click on a chip reaches the selection to it, and does not take the keyboard.
    public override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        guard let event = NSApp.currentEvent, event.type == .leftMouseDown, event.modifierFlags.contains(.shift),
              let hit, hit !== self, hit.isDescendant(of: self), word(atWindow: event.locationInWindow) != nil else { return hit }
        return self
    }

    public override func mouseDragged(with event: NSEvent) {
        if event.modifierFlags.contains(.shift) { reach(event) } else { super.mouseDragged(with: event) }
    }

    // MARK: what tests read

    var cellTexts: [String] { cells.map(\.field.stringValue) }
    func cellFrame(_ k: Int) -> CGRect { frames[k] }
    func beginEditing(_ k: Int) { focus(k) }
}

/// One chip: a borderless field on a rounded tint, the caution tone's where the word was heard and not confirmed, and
/// the host's mark after the word.
final class UnderlingWordCell: NSView {
    /// The field's distance in from each side of the chip; the field pads its text by 2 more.
    static let inset: CGFloat = 4
    let field = UnderlingWordField()
    let mark = NSTextField(labelWithString: "")
    private var heard = false
    /// Whether the word is among those selected, outlined in the accent.
    var selected = false { didSet { needsDisplay = true } }
    private var tokens: UnderlingTokens

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 5
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        addSubview(field)
        mark.lineBreakMode = .byClipping
        addSubview(mark)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    /// The chip's word, its text left as typed where `keepText` says the field is being typed in.
    func show(_ chip: UnderlingWordChip, keepText: Bool, tokens: UnderlingTokens) {
        self.tokens = tokens
        if !keepText, field.stringValue != chip.text { field.stringValue = chip.text }
        field.font = tokens.body
        field.textColor = chip.heard ? tokens.caution : tokens.text
        heard = chip.heard
        mark.stringValue = chip.mark ?? ""
        mark.isHidden = chip.mark == nil
        mark.font = .systemFont(ofSize: tokens.stampSize - 1, weight: .medium)
        mark.textColor = tokens.accent
        toolTip = chip.heard ? "Heard, not yet confirmed: correct it, or click it and press Return" : nil
        needsDisplay = true
        needsLayout = true
    }

    private static let measure: NSTextFieldCell = {
        let c = NSTextFieldCell(textCell: "")
        c.isBordered = false
        c.drawsBackground = false
        return c
    }()

    /// Wide enough for `text` as the field draws it, plus the mark, and never too small to click.
    func size(for text: String) -> CGSize {
        Self.measure.font = tokens.body
        Self.measure.stringValue = text
        let w = ceil(Self.measure.cellSize.width)
        let markWidth = mark.isHidden ? 0 : ceil(mark.intrinsicContentSize.width) + 2
        let h = ceil(NSLayoutManager().defaultLineHeight(for: tokens.body)) + 6
        return CGSize(width: max(28, w + 2 * Self.inset + 4 + markWidth), height: h)
    }

    override func layout() {
        super.layout()
        let markWidth = mark.isHidden ? 0 : ceil(mark.intrinsicContentSize.width) + 2
        let fieldHeight = field.intrinsicContentSize.height
        field.frame = CGRect(x: Self.inset, y: ((bounds.height - fieldHeight) / 2).rounded(),
                             width: bounds.width - 2 * Self.inset - markWidth, height: fieldHeight)
        let markHeight = mark.intrinsicContentSize.height
        mark.frame = CGRect(x: bounds.width - Self.inset - markWidth, y: ((bounds.height - markHeight) / 2).rounded(),
                            width: markWidth, height: markHeight)
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = (heard ? tokens.caution.withAlphaComponent(0.15) : tokens.text.withAlphaComponent(0.06)).cgColor
            layer?.borderColor = tokens.accent.cgColor
            layer?.borderWidth = selected ? 1.5 : 0
        }
    }
}

/// A word's field, which says when it takes the keyboard. The first click selects the whole word, as Tab does; a click
/// in a word already being edited places the caret.
final class UnderlingWordField: NSTextField {
    var began: () -> Void = {}
    /// The pointer moved with the button down after the click that took the keyboard.
    var dragged: (NSEvent) -> Void = { _ in }
    /// The click that gave this field the keyboard. The window makes a clicked field first responder before it passes
    /// the click on, so this is how the click knows it is the first one.
    private var takenBy: NSEvent?

    override func mouseDown(with event: NSEvent) {
        let first = takenBy.map { $0.timestamp == event.timestamp && $0.windowNumber == event.windowNumber } ?? false
        takenBy = nil
        guard first, let editor = currentEditor() else { return super.mouseDown(with: event) }
        editor.selectAll(nil)
        // The click that took the keyboard may go on as a drag across the other words, which selects them.
        while let next = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type == .leftMouseDragged {
            dragged(next)
        }
    }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok {
            takenBy = NSApp.currentEvent.flatMap { $0.type == .leftMouseDown ? $0 : nil }
            began()
        }
        return ok
    }
}

/// The mark for a word a click puts in: an insertion point the height of the row, and under it a caret pointing up.
final class UnderlingInsertionBar: NSView {
    private static let reach: CGFloat = 4, below: CGFloat = 6

    static func frame(around bar: CGRect) -> CGRect {
        CGRect(x: bar.midX - reach - 1, y: bar.minY, width: 2 * reach + 2, height: bar.height + below)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlAccentColor.set()
        let mid = bounds.midX, h = bounds.height - Self.below
        NSBezierPath(roundedRect: NSRect(x: mid - 1, y: 0, width: 2, height: h), xRadius: 1, yRadius: 1).fill()
        let caret = NSBezierPath()
        caret.move(to: NSPoint(x: mid - Self.reach + 1, y: bounds.height - 1))
        caret.line(to: NSPoint(x: mid, y: h + 1.5))
        caret.line(to: NSPoint(x: mid + Self.reach - 1, y: bounds.height - 1))
        caret.lineWidth = 1.75
        caret.lineCapStyle = .round
        caret.lineJoinStyle = .round
        caret.stroke()
    }

    // The bar is a mark, not a target: clicks go through to the gap under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
