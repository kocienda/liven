// One shot's head in the Script, standing above the line of the shot's first word: the times it starts and ends at
// in the video, its number, kind, name and note,
// the fields its kind alone has (a split's side, a pip's corner, inset and window, an overlay's scrim), and its
// length, which a shot that adds its own time takes typed. Its fields edit the shot as the
// Shots tab's row does, through the same handler. The whole head is its grip: a press anywhere on it but the
// kind's popup and a kind's own fields that moves four points before release carries the head to another word, the
// ghost of where it would land drawn by the Script, and the open hand shows over it. A click that does not move
// selects the shot on its ground or number and edits the name or note under it. The first shot, which starts at 0,
// does not drag, and its fields take clicks as any field does. A shot whose cue lands on no word says its words are
// gone, in the caution tone, and is cued again by a drag or by its menu's Cue Shot at Caret.
// The head draws no ground of its own: the Script draws it and the shot's text as one section, a rule, the head's
// full-width bar and the text under it, in the style the head gives (`blockStyle`), the selected shot's section
// tinted whole in the accent.
// The bar is laid out as a row of the Shots tab is: the times, number, kind, name, the kind's own fields and the length
// on its first line, and the note under them the bar's whole width, on one line or two. The name is as wide as its
// text, growing as it is typed, up to all the room the first line has left, and the Script gives the head's band the
// height `fit(width:)` works out, again whenever its width changes (`ScriptHeadFit`).
// The name, the note and the length are typed as any Mac field is: Return keeps what was typed and Escape puts back
// what the field held, each ending the typing and giving the keys back to the head, or to the text after New Shot.
// A head clicked or gone to takes the keys, its bar marked by a quiet outline in the accent: ⌥← and ⌥→ move its cut a
// word, with Shift a sentence, Delete removes the shot, and Return opens its name.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class ScriptHeadView: NSView, NSDraggingSource, NSTextFieldDelegate, UnderlingScriptBlockHead {
    /// The room a head takes above its line: the room that closes the section before, the rule at its foot, clear
    /// room, the bar, and the room that opens the section under it before its first row.
    static let padding: CGFloat = 10
    static let ruleAt: CGFloat = padding
    static let clearTop: CGFloat = padding + 10
    static let titleHeight: CGFloat = ScriptHeadFit.oneLine
    /// The height of a head of one line, as a pending shot's head stands.
    static let height: CGFloat = clearTop + titleHeight + padding
    /// The middle of a one-line head's bar, from its top, where a pending shot's head sets its row.
    static let titleMiddle: CGFloat = clearTop + titleHeight / 2

    /// The bar's height as the head was last fitted: its first line and a note of one line, or of two where it wraps.
    private(set) var barHeight: CGFloat = ScriptHeadFit.barHeight(lines: 1, line: 16)
    /// The head's height as it was last fitted, which its band takes.
    var bandHeight: CGFloat { Self.clearTop + barHeight + Self.padding }
    /// The width the head was last fitted to.
    private var fittedWidth: CGFloat = 0
    /// The head's height changed as its name was typed: the Script gives its band the new height.
    var onHeightChange: () -> Void = {}

    /// A field ended its edit, as the Shots tab list's rows send it.
    var onEdit: (String, ShotsPanel.Change) -> Void = { _, _ in }
    /// The head was pressed without being dragged.
    var onSelect: (String) -> Void = { _ in }
    /// The head is being dragged: the point in the Script's text view, or nil when the drag ends without a drop.
    var onDrag: (String, NSPoint?) -> Void = { _, _ in }
    /// The head was dropped at a point in the Script's text view.
    var onDrop: (String, NSPoint) -> Void = { _, _ in }
    /// Cue Shot at Caret was chosen from the head's menu.
    var onCueAtCaret: (String) -> Void = { _ in }
    /// A key the head takes while it has the keys: its cut moved, the shot removed.
    var onKey: (String, Key) -> Void = { _, _ in }

    /// The keys a head takes: ⌥← and ⌥→ move its cut a word, with Shift a sentence; Delete removes the shot.
    enum Key: Equatable {
        case nudge(forward: Bool, sentence: Bool)
        case remove
    }

    private(set) var row: ShotRows.Row?
    /// Whether the head may be dragged: false for the first shot.
    var draggable = true
    var selected = false { didSet { if selected != oldValue { restyled() } } }
    /// Whether the playhead is in the time this shot adds, which has no word to mark.
    var current = false { didSet { if current != oldValue { restyled() } } }

    /// The times the shot starts and ends at in the video.
    private let times = NSTextField(labelWithString: "")
    private let number = NSTextField(labelWithString: "")
    private let kind = NSPopUpButton()
    private let name = ScriptHeadView.field("Name")
    private let note = ScriptHeadView.field("Note")
    private let side = ShotKindFields()
    private let length = ScriptHeadView.field("Length")
    /// What a broken shot shows in its note's place: that its words are gone, and why.
    private let gone = NSTextField(labelWithString: "")
    private var press: NSPoint?
    /// The name or note a press landed on, which a click that does not drag edits.
    private var pressedField: NSTextField?
    private var dragging = false
    /// Whether the press became a drag of the shot's mention out of the Script, after which the release does nothing.
    private var draggedOut = false
    /// Set while New Shot has given the name the keys: what puts them back in the text, on Return or Escape.
    private var namingDone: (() -> Void)?
    private var nameWidth: NSLayoutConstraint!
    private var noteHeight: NSLayoutConstraint!

    override init(frame: NSRect) {
        super.init(frame: frame)
        times.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .medium)
        times.textColor = .labelColor
        times.toolTip = "When the shot starts and ends in the video"
        number.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .semibold)
        number.textColor = .secondaryLabelColor
        kind.addItems(withTitles: Shots.Kind.allCases.map(\.rawValue))
        kind.font = Pane.label
        kind.setAccessibilityLabel("Kind")
        kind.target = self
        kind.action = #selector(choseKind(_:))
        name.font = Pane.title
        name.action = #selector(typedName(_:))
        note.font = Pane.label
        // The note wraps to two lines where it needs them, and ends in an ellipsis past them.
        note.lineBreakMode = .byWordWrapping
        note.cell?.usesSingleLineMode = false
        note.cell?.wraps = true
        note.cell?.truncatesLastVisibleLine = true
        note.maximumNumberOfLines = 2
        note.textColor = .secondaryLabelColor
        note.placeholderString = "What this shot shows"
        note.action = #selector(typedNote(_:))
        length.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .regular)
        length.textColor = .secondaryLabelColor
        length.alignment = .right
        length.action = #selector(typedLength(_:))
        for field in [name, note, length] { field.target = self }
        for field in [name, note, length] { field.delegate = self }
        name.nextKeyView = note
        side.onChange = { [weak self] change in self?.send(change) }
        side.onTypingEnded = { [weak self] in self?.typingEnded() }
        gone.font = Pane.label
        gone.textColor = .systemOrange
        gone.lineBreakMode = .byTruncatingTail
        gone.isHidden = true
        gone.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        gone.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        // The name keeps the width `fit` gives it, and the room left over on the first line stays empty.
        name.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        name.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        for v in [times, number, kind, side, length] as [NSView] {
            v.setContentHuggingPriority(.required, for: .horizontal)
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let spare = NSView()
        spare.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        spare.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        let stack = NSStackView(views: [times, number, kind, name, spare, side, length])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        // Spare width goes after the name, never between the views.
        stack.distribution = .fill
        stack.setHuggingPriority(.defaultLow, for: .horizontal)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        for v in [note, gone] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        nameWidth = name.widthAnchor.constraint(equalToConstant: ScriptHeadFit.leastName)
        noteHeight = note.heightAnchor.constraint(equalToConstant: 18)
        NSLayoutConstraint.activate([
            // The head's first word stands over the text's.
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: topAnchor, constant: Self.titleMiddle),
            nameWidth, noteHeight,
            length.widthAnchor.constraint(equalToConstant: 48 + FieldBox.width),
            // The note, or what a broken shot says in its place, the bar's width under the first line.
            note.leadingAnchor.constraint(equalTo: leadingAnchor),
            note.trailingAnchor.constraint(equalTo: trailingAnchor),
            note.topAnchor.constraint(equalTo: topAnchor, constant: Self.clearTop + Self.titleHeight),
            gone.leadingAnchor.constraint(equalTo: leadingAnchor),
            gone.trailingAnchor.constraint(equalTo: trailingAnchor),
            gone.firstBaselineAnchor.constraint(equalTo: note.firstBaselineAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("made in code") }

    override var isFlipped: Bool { true }

    /// The whole head is the grip a head is dragged by, but for the controls that stay controls.
    override func resetCursorRects() {
        guard draggable else { return }
        addCursorRect(bounds, cursor: .openHand)
        for control in [kind, side, length] as [NSView] where !control.isHidden {
            addCursorRect(convert(control.bounds, from: control), cursor: .arrow)
        }
    }

    /// A press on the number, the ground, the name or the note is the head's own, so a drag from any of them carries
    /// the head; a field being typed in, the kind's popup and a kind's own fields keep their presses.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        guard draggable, let hit, hit !== side else { return hit }
        if hit === name || hit === note || hit === number || hit === times || hit === gone || hit.superview === self { return self }
        return hit
    }

    /// A field of the head: plain text that takes typing and sends when its edit ends.
    private static func field(_ label: String) -> NSTextField {
        let field = GripField(string: "")
        field.isBordered = false
        field.drawsBackground = false
        field.isEditable = true
        field.lineBreakMode = .byTruncatingTail
        field.cell?.usesSingleLineMode = true
        field.cell?.sendsActionOnEndEditing = true
        field.setAccessibilityLabel(label)
        return field
    }

    /// Fits the head to a band `width` wide: the name held at its text's width up to the room its line has left, the
    /// note given the bar's width and one line or two, and the bar as tall as the note needs. Answers the band's
    /// height.
    @discardableResult
    func fit(width: CGFloat) -> CGFloat {
        fittedWidth = width
        layoutSubtreeIfNeeded()
        let shown = ([times, number, kind, side, length] as [NSView]).filter { !$0.isHidden }
        // The views beside the name, and the spacing between the first line's views.
        let fixed = shown.reduce(0) { $0 + $1.fittingSize.width } + CGFloat(shown.count + 1) * 8
        let typed = name.currentEditor()?.string ?? name.stringValue
        let nameText = Self.width(of: typed.isEmpty ? (name.placeholderString ?? "") : typed, font: name.font)
        nameWidth.constant = ScriptHeadFit.nameWidth(room: width - fixed, name: nameText)
        let font = note.font ?? Pane.label
        let line = NSLayoutManager().defaultLineHeight(for: font)
        let shownNote = note.isHidden ? gone : note
        let current = shownNote.currentEditor()?.string ?? shownNote.stringValue
        let text = current.isEmpty ? (note.placeholderString ?? "") : current
        let wrapWidth = ScriptHeadFit.noteWrap(width: width)
        let measured = (text as NSString).boundingRect(with: NSSize(width: wrapWidth, height: .greatestFiniteMagnitude),
                                                       options: [.usesLineFragmentOrigin], attributes: [.font: font]).height
        let lines = note.isHidden ? 1 : ScriptHeadFit.lines(noteHeight: measured, line: line)
        note.preferredMaxLayoutWidth = wrapWidth
        noteHeight.constant = ScriptHeadFit.noteHeight(lines: lines, line: line)
        barHeight = ScriptHeadFit.barHeight(lines: lines, line: line)
        return bandHeight
    }

    /// The width `text` takes set in `font`.
    private static func width(of text: String, font: NSFont?) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font ?? Pane.title]).width
    }

    /// The name or the note typed: the name grows to its text, and the band follows where the note's lines change.
    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField, field === name || field === note, fittedWidth > 0 else { return }
        let before = bandHeight
        fit(width: fittedWidth)
        if bandHeight != before { onHeightChange() }
    }

    func show(_ row: ShotRows.Row) {
        self.row = row
        times.stringValue = "\(StoryboardScrubber.clock(row.start))–\(StoryboardScrubber.clock(row.end))"
        number.stringValue = "\(row.number)"
        kind.selectItem(withTitle: row.kind.rawValue)
        // A field being typed in keeps what is typed until its edit ends.
        if name.currentEditor() == nil { name.stringValue = row.name }
        if note.currentEditor() == nil { note.stringValue = row.note }
        note.toolTip = row.note.isEmpty ? nil : row.note
        side.show(row)
        if length.currentEditor() == nil { length.stringValue = ShotRows.lengthText(row.length) }
        length.isEditable = row.given != nil
        length.isSelectable = row.given != nil
        length.toolTip = row.lengthHelp
        toolTip = !draggable ? nil : row.silent ? "Drag to stand the silent shot before another word" : "Drag to start the shot on another word"
        number.toolTip = draggable ? nil : "The first shot starts at 0"
        for field in [name, note] { (field as? GripField)?.grip = draggable }
        // A shot whose words are gone shows that in its note's place, with why, until it is cued again.
        note.isHidden = row.broken != nil
        gone.isHidden = row.broken == nil
        gone.stringValue = row.broken.map { "Its words are gone: \($0)" } ?? ""
        gone.toolTip = row.broken.map { "\($0)\n\nDrag the shot's number onto a word, or choose Cue Shot at Caret from this head's menu." }
        name.textColor = row.broken == nil ? .labelColor : .systemOrange
        window?.invalidateCursorRects(for: self)
        setAccessibilityLabel("Shot \(row.number), \(row.name), \(row.kind.rawValue)")
        restyled()
    }

    /// The section the Script draws behind the head and the shot's text: the selected shot's tinted whole in the
    /// accent, one whose added time the playhead is in with its bar tinted, a broken one in the caution tone, and the
    /// bar marked by a quiet outline in the accent, inside it, while the head itself has the keys; never while one of
    /// its fields does, whose own box says where the keys are.
    var blockStyle: UnderlingScriptBlockStyle {
        let look = ShotHeadLook(.init(selected: selected, current: current, broken: row?.broken != nil, keys: keys))
        return UnderlingScriptBlockStyle(ground: look.ground.map(Self.color), bar: Self.color(look.bar),
                                         rule: NSColor.labelColor.withAlphaComponent(0.18),
                                         edge: look.edge.map(Self.color),
                                         edgeWidth: 1, edgeInset: 3,
                                         ruleAt: Self.ruleAt, top: Self.clearTop, title: barHeight, foot: Self.padding)
    }

    /// A part of the look in the system's colors.
    private static func color(_ paint: ShotHeadLook.Paint) -> NSColor {
        let base: NSColor = switch paint.tone {
        case .accent: .controlAccentColor
        case .caution: .systemOrange
        case .label: .labelColor
        }
        return base.withAlphaComponent(paint.alpha)
    }

    /// Who holds the keys, as the look reads it.
    private var keys: ShotHeadLook.Keys {
        if hasKeys { return .head }
        return [name, note, length].contains { $0.currentEditor() != nil } ? .field : .elsewhere
    }

    /// The block's look may have changed: the Script is marked to draw it again, at once and in the same event, so
    /// the one display that follows a gesture reads the selection and the keys as the gesture left them. The look is
    /// read when the Script draws, never here, so marking it twice in a gesture draws it once.
    private func restyled() {
        needsDisplay = true
        superview?.needsDisplay = true
    }

    /// Set while the head is drawn alone, for a drag's image and the ghost, when it draws its own bar.
    private var alone = false

    override func draw(_ dirtyRect: NSRect) {
        guard alone else { return }
        let box = NSRect(x: 0, y: Self.clearTop, width: bounds.width, height: barHeight)
        NSColor.textBackgroundColor.setFill()
        box.fill()
        blockStyle.bar.setFill()
        box.fill(using: .sourceOver)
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
        pressedField = [name, note].first { field in
            !field.isHidden && convert(field.bounds, from: field).contains(press ?? .zero)
        }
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
        defer { press = nil; dragging = false; pressedField = nil }
        guard let row, !draggedOut else { return }
        if dragging, let text = superview {
            NSCursor.pop()
            onDrag(row.name, nil)
            onDrop(row.name, text.convert(event.locationInWindow, from: nil))
        } else if press != nil, let field = pressedField {
            // The shot is selected first, playhead and all, as a click on the head selects it; then the field takes
            // the keys. Both land before the Script draws, so the tint and the field's box appear together.
            onSelect(row.name)
            edit(field)
        } else if press != nil {
            onSelect(row.name)
            window?.makeFirstResponder(self)
        }
    }

    /// A click on the name or note that did not drag: the field takes the keys with all it holds selected, so typing
    /// or dictating replaces it. A later click in the field, while it is typed in, reaches its editor and places the
    /// caret there.
    private func edit(_ field: NSTextField) {
        guard window?.makeFirstResponder(field) == true else { return }
        field.currentEditor()?.selectAll(nil)
    }

    // MARK: keys

    /// A head takes the keys once pressed or gone to, so its own keys reach it; the fields still take theirs.
    override var acceptsFirstResponder: Bool { row != nil }

    override func becomeFirstResponder() -> Bool {
        restyled()
        return true
    }

    override func resignFirstResponder() -> Bool {
        restyled()
        return true
    }

    /// Whether the head has the keys.
    var hasKeys: Bool { window?.firstResponder === self }

    /// ⌥← and ⌥→, with Shift a sentence, Delete, and Return, which opens the name for typing and gives the keys back
    /// to the head when the typing ends. Any other key goes on up the chain.
    override func keyDown(with event: NSEvent) {
        guard let row else { return super.keyDown(with: event) }
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let key = event.specialKey
        if key == .leftArrow || key == .rightArrow, flags.subtracting(.shift) == .option {
            onKey(row.name, .nudge(forward: key == .rightArrow, sentence: flags.contains(.shift)))
        } else if key == .delete || key == .deleteForward || key == .backspace, flags.isEmpty {
            onKey(row.name, .remove)
        } else if key == .carriageReturn || key == .enter || key == .newline, flags.isEmpty {
            beginNaming { [weak self] in
                guard let self else { return }
                self.window?.makeFirstResponder(self)
            }
        } else {
            super.keyDown(with: event)
        }
    }

    /// Whether a point in the Script's text view has left its visible part to the left or the right, where a drag
    /// carries the shot out; above or below it the Script autoscrolls and the cut moves on.
    static func leavesSideways(_ point: NSPoint, visible: NSRect) -> Bool {
        point.x < visible.minX || point.x > visible.maxX
    }

    /// The head as it draws, for the image a drag of its mention carries and the ghost the Script shows.
    func snapshot() -> NSImage {
        let image = NSImage(size: bounds.size)
        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else { return image }
        alone = true
        defer { alone = false }
        cacheDisplay(in: bounds, to: rep)
        image.addRepresentation(rep)
        return image
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .copy : []
    }

    // MARK: naming

    /// The name and the note: while the head drags, the open hand shows over them until they are typed in, when the
    /// field editor's own cursor stands over them instead.
    private final class GripField: SelectingField {
        var grip = false { didSet { if grip != oldValue { window?.invalidateCursorRects(for: self) } } }

        override func resetCursorRects() {
            if grip && currentEditor() == nil { addCursorRect(bounds, cursor: .openHand) } else { super.resetCursorRects() }
        }
    }

    /// New Shot made this shot: its name takes the keys with its text selected, Tab goes to the note, and Return or
    /// Escape in either ends the typing, Return keeping it and Escape putting back what the field held, and calls
    /// `done` to put the keys back in the text.
    func beginNaming(done: @escaping () -> Void) {
        guard let window, window.makeFirstResponder(name) else { return }
        name.currentEditor()?.selectAll(nil)
        namingDone = done
    }

    /// Return or Escape in the name, the note or the length, as in any Mac field: Escape puts back what the field
    /// held, so the end of the typing sends no change, and either ends it.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let field = control as? NSTextField, field === name || field === note || field === length else { return false }
        return ShotFieldKeys.handle(selector, in: textView, original: row.map { shown(in: field, of: $0) }) { [weak self] in
            self?.typingEnded()
        }
    }

    /// What `field` shows of `row` when nothing is being typed in it.
    private func shown(in field: NSTextField, of row: ShotRows.Row) -> String {
        field === name ? row.name : field === note ? row.note : ShotRows.lengthText(row.length)
    }

    /// The typing in one of the head's fields ended by Return or Escape: the keys go back to the text where New Shot
    /// opened the name, and else to the head. Putting the keys elsewhere ends the field's edit, which sends what it
    /// holds.
    private func typingEnded() {
        if let done = namingDone {
            namingDone = nil
            done()
        } else {
            window?.makeFirstResponder(self)
        }
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        // Escape may have put back a note of another length than was typed: the band follows it.
        if (obj.object as? NSTextField) === note, fittedWidth > 0 {
            let before = bandHeight
            fit(width: fittedWidth)
            if bandHeight != before { onHeightChange() }
        }
        // Leaving both fields by a click ends the naming, so a later Return is the field's own again; Tab from the
        // name to the note keeps it. Where the keys went is known only once they have gone.
        guard namingDone != nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let editor = self.window?.firstResponder as? NSText
            let ours = editor != nil && (editor === self.name.currentEditor() || editor === self.note.currentEditor())
            if !ours { self.namingDone = nil }
        }
    }

    // MARK: fields

    private func send(_ change: ShotsPanel.Change) {
        guard let row else { return }
        show(row)
        onEdit(row.name, change)
    }

    @objc private func choseKind(_ sender: Any?) {
        guard let row, let chosen = kind.titleOfSelectedItem.flatMap(Shots.Kind.init(rawValue:)), chosen != row.kind else { return }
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
