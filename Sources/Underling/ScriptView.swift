// A text view for a document: a script of a few thousand words, edited as the plain markdown it is on disk and styled
// as it is typed by the entry's line reader, so every mark stays on screen in a marker tone and nothing is hidden. It
// holds plain text alone: no rich text, no pictures, no font panel, no undo of its own (the host's document owns that),
// and no substitution of quotes, dashes or text. Line numbers stand in a ruler down its left. What it lays on the text
// is the host's to say and generic: decorations, a tone over a range, and bands, a view given room above the line that
// holds a character and never a character of the text itself. Both are kept on their characters while the user types,
// since a host sets them from the text it last committed. Underling knows nothing of what a band or a tone means.
import AppKit

/// A tone a host lays over a range of the text, after the grammar's own styling.
public struct UnderlingScriptDecoration: Equatable {
    public enum Kind: Equatable {
        /// The muted tone: text that is not spoken.
        case quiet
        /// A soft background: the word spoken now.
        case current
        /// An underline in the caution color, with the problem as its tool tip.
        case caution
        /// The highlight of a selected part.
        case selectedShot
        /// A soft tint in the good tone: what a gesture under way would add to a part.
        case gained
        /// A soft tint in the caution tone: what a gesture under way would take from a part.
        case lost
    }

    public var kind: Kind
    public var range: NSRange
    /// Shown as a tool tip over the range.
    public var tip: String?

    public init(kind: Kind, range: NSRange, tip: String? = nil) {
        self.kind = kind
        self.range = range
        self.tip = tip
    }
}

/// A view a host stands above the line that holds a character, in room opened for it there.
public struct UnderlingScriptBand {
    /// A character of the text; the band stands above its line. One past the text's end stands after the last line.
    public var location: Int
    public var height: CGFloat
    public var view: NSView
    /// The stretch of the text the band heads. Where the band's view is an `UnderlingScriptBlockHead`, the band and
    /// this stretch are drawn as one section the view's whole width, the view's style saying how: a rule across the
    /// top, the head's bar under it, and under that the section's ground over every row the stretch stands on, a row
    /// it holds only part of drawn only so far. An empty stretch draws the rule and the bar alone; nil draws nothing,
    /// and the view draws itself. A band with a stretch starts a row of its own: where its character stands inside a
    /// line, after a space or a tab, the line is broken before it on screen and never in the text, so a section holds
    /// whole rows.
    public var covers: NSRange?
    /// Whether a band with no stretch draws a tick from its foot down to its character; false for one that heads the
    /// bands under it rather than pointing at the text, as a scene's band over its first shot's head does.
    public var ticks: Bool

    public init(location: Int, height: CGFloat, view: NSView, covers: NSRange? = nil, ticks: Bool = true) {
        self.location = location
        self.height = height
        self.view = view
        self.covers = covers
        self.ticks = ticks
    }
}

/// How a band's section is drawn, every part the text view's whole width.
public struct UnderlingScriptBlockStyle {
    /// The section's ground under the bar, over its rows; nil draws none.
    public var ground: NSColor?
    /// The bar's fill.
    public var bar: NSColor
    /// The rule above the bar, which parts the section from the one before; nil draws none. The text's first band
    /// draws none, having nothing above it.
    public var rule: NSColor?
    /// An outline round the bar, dashed or not; nil draws none.
    public var edge: NSColor?
    public var edgeWidth: CGFloat
    /// How far inside the bar the outline stands.
    public var edgeInset: CGFloat
    public var dashed: Bool
    /// Where the rule stands, from the band's top: the room above it closes the section before.
    public var ruleAt: CGFloat
    /// Where the bar starts, from the band's top, and its height; the band's room under it opens the section.
    public var top: CGFloat
    public var title: CGFloat
    /// The room below the section's last row, which the next band's rule stands at.
    public var foot: CGFloat

    public init(ground: NSColor?, bar: NSColor, rule: NSColor?, edge: NSColor? = nil, edgeWidth: CGFloat = 1,
                edgeInset: CGFloat = 0, dashed: Bool = false, ruleAt: CGFloat, top: CGFloat, title: CGFloat, foot: CGFloat) {
        self.ground = ground
        self.bar = bar
        self.rule = rule
        self.edge = edge
        self.edgeWidth = edgeWidth
        self.edgeInset = edgeInset
        self.dashed = dashed
        self.ruleAt = ruleAt
        self.top = top
        self.title = title
        self.foot = foot
    }

    /// The line the outline is stroked along round a bar standing at `bar`: inside it by the inset, and by half the
    /// line's width so the whole line falls inside.
    public func edgeRect(around bar: NSRect) -> NSRect {
        let inset = edgeInset + edgeWidth / 2
        return bar.insetBy(dx: inset, dy: inset)
    }
}

/// A band's view that heads a section: the text view draws the section behind it, in the style it gives now. A view
/// whose style changes marks its superview for display.
public protocol UnderlingScriptBlockHead: NSView {
    var blockStyle: UnderlingScriptBlockStyle { get }
}

/// The text view inside `UnderlingScriptView`.
public final class UnderlingScriptTextView: NSTextView {
    public var tokens = UnderlingTokens.standard {
        didSet { applyTokens() }
    }
    /// The face and size the script is set in; nil is the entry's family at 15 pt.
    public var face: NSFont? {
        didSet { if face != oldValue { applyTokens() } }
    }
    /// The font the body is set in, which a heading and a code span are made from.
    private var base: NSFont { face ?? Self.face(tokens) }
    /// The tones laid over the text, in the order given, after the grammar's styling.
    public var decorations: [UnderlingScriptDecoration] = [] {
        didSet { if !inEdit { restyle() } }
    }
    /// The views stood above their lines.
    public var bands: [UnderlingScriptBand] = [] {
        willSet { if !inEdit { keepPlace() } }
        didSet {
            fitRowBreaks()
            if !inEdit { bandsChanged(from: oldValue) }
        }
    }
    /// Each change of the text the user makes, with the text after it.
    public var onChange: ((String) -> Void)?
    /// A selection the user makes; never one `text` or `reveal` makes.
    public var onCaret: ((NSRange) -> Void)?
    /// Called before Undo or Redo is passed to the undo manager, so the host can commit what waits.
    public var onBeforeUndo: (() -> Void)?
    /// Whether typing waits that the host has not yet committed, so Undo is offered for it.
    public var hasPendingChange: (() -> Bool)?
    /// Called when the view stops being first responder, so the host can commit what waits.
    public var onResign: (() -> Void)?
    /// Called when the width a band is given changes, as the view is resized, so the host can work out again how
    /// tall each band stands at it.
    public var onBandWidth: ((CGFloat) -> Void)?
    /// The width a band is given: the text container's, less its padding on each side.
    public var bandWidth: CGFloat {
        guard let container = textContainer else { return 0 }
        return max(0, container.size.width - 2 * container.lineFragmentPadding)
    }
    private var lastBandWidth: CGFloat = 0

    public override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let width = bandWidth
        guard width != lastBandWidth else { return }
        lastBandWidth = width
        onBandWidth?(width)
    }
    /// What completes at the caret: the token's range and the items offered for it, or nil for none.
    public var completer: ((String, Int) -> (range: NSRange, items: [UnderlingCompletionItem])?)?
    /// The contextual menu for a character index.
    public var contextMenu: ((Int) -> NSMenu?)?

    /// The space kept above the first line and below the last.
    static let verticalInset: CGFloat = 16
    static let horizontalInset: CGFloat = 24

    private var needsRestyle = false
    private var needsBandPlacing = false
    /// What the view was scrolled to before the bands last changed, stood at the same distance from the top once
    /// they are placed: the band whose view has the keys, else the first character showing at the top. A reveal asked
    /// for meanwhile wins over it.
    private var keptPlace: (anchor: PlaceAnchor, offset: CGFloat)?
    private enum PlaceAnchor {
        case band(ObjectIdentifier)
        case character(Int)
    }
    /// True while the storage is processing an edit: bands and decorations are moved with their characters then, and
    /// nothing is styled or laid out until the edit is done.
    private var inEdit = false
    /// True while the view itself moves the selection, so `onCaret` hears only the user.
    private var quiet = false
    /// The change of characters the user is making, as `shouldChangeText` named it: the storage's own edited range
    /// is widened to the paragraph by the attributes fixed with it, so it cannot say where the characters went.
    private var pendingEdit: (range: NSRange, length: Int)?

    private lazy var completion = UnderlingCompletionDriver(view: self, tokens: { [unowned self] in self.tokens }) {
        [unowned self] item, range, _, _ in
        self.replace(range, with: item.name)
    }

    /// A text view on TextKit 1, with its storage, layout manager and container made here, so `layoutManager` is
    /// never nil.
    public convenience init() {
        let storage = NSTextStorage()
        let manager = UnderlingInvisiblesLayoutManager()
        storage.addLayoutManager(manager)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        manager.addTextContainer(container)
        self.init(frame: NSRect(x: 0, y: 0, width: 600, height: 400), textContainer: container)
    }

    public override init(frame: NSRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        setUp()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func setUp() {
        isRichText = false
        importsGraphics = false
        usesFontPanel = false
        usesRuler = false
        allowsUndo = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = .width
        minSize = NSSize(width: 0, height: 0)
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textContainer?.widthTracksTextView = true
        layoutManager?.delegate = self
        textStorage?.delegate = self
        applyTokens()
        fitInsets()
        showInvisibles()
        NotificationCenter.default.addObserver(self, selector: #selector(invisiblesChanged), name: UnderlingInvisibles.changed,
                                               object: nil)
    }

    @objc private func invisiblesChanged() { showInvisibles() }

    /// Draws the spaces and tabs or not, as the kept choice says.
    private func showInvisibles() {
        guard let manager = layoutManager as? UnderlingInvisiblesLayoutManager else { return }
        manager.color = tokens.faint
        guard manager.showsInvisibles != UnderlingInvisibles.shown else { return }
        manager.showsInvisibles = UnderlingInvisibles.shown
        needsDisplay = true
    }

    /// Whether the spaces and tabs are drawn.
    var showsInvisibles: Bool { (layoutManager as? UnderlingInvisiblesLayoutManager)?.showsInvisibles ?? false }

    private func applyTokens() {
        font = base
        insertionPointColor = tokens.text
        restyle()
    }

    /// The entry's family at 15 pt.
    static func face(_ tokens: UnderlingTokens) -> NSFont {
        NSFont(descriptor: tokens.entry.fontDescriptor, size: 15) ?? .monospacedSystemFont(ofSize: 15, weight: .regular)
    }

    // MARK: Text

    /// Replaces the whole text, styles it, and keeps the selection where it still fits; `onCaret` hears nothing.
    func setText(_ text: String) {
        guard text != string else { return }
        let keep = selectedRange()
        quiet = true
        pendingEdit = nil
        string = text
        let length = (text as NSString).length
        let location = min(keep.location, length)
        setSelectedRange(NSRange(location: location, length: min(keep.length, length - location)))
        quiet = false
        restyle()
    }

    /// Styles the text now: the grammar, then the decorations.
    public func restyle() {
        needsRestyle = false
        guard let storage = textStorage, !hasMarkedText() else { return }
        // The view's own face: `font` answers the first character's, which a heading makes bold.
        let base = base
        let selection = selectedRanges
        // The styles are worked out on a copy and given to the text only where they differ, so a keystroke lays out
        // again only the lines whose look it changed, not the whole script.
        let styled = NSTextStorage(string: storage.string)
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: styled, font: base, tokens: tokens)
        let whole = NSRange(location: 0, length: styled.length)
        styled.beginEditing()
        for decoration in decorations {
            let range = NSIntersectionRange(decoration.range, whole)
            guard range.length > 0 else { continue }
            switch decoration.kind {
            case .quiet: styled.addAttribute(.foregroundColor, value: tokens.muted, range: range)
            case .current: styled.addAttribute(.backgroundColor, value: tokens.codeBackground, range: range)
            case .caution:
                styled.addAttributes([.underlineStyle: NSUnderlineStyle.single.rawValue, .underlineColor: tokens.caution],
                                     range: range)
            case .selectedShot: styled.addAttribute(.backgroundColor, value: tokens.atomBackground, range: range)
            case .gained: styled.addAttribute(.backgroundColor, value: tokens.good.withAlphaComponent(0.2), range: range)
            case .lost: styled.addAttribute(.backgroundColor, value: tokens.caution.withAlphaComponent(0.2), range: range)
            }
            if let tip = decoration.tip { styled.addAttribute(.toolTip, value: tip, range: range) }
        }
        styled.endEditing()
        UnderlingEntryStyler.give(styled, to: storage)
        quiet = true
        selectedRanges = selection
        quiet = false
        typingAttributes = [.font: base, .foregroundColor: tokens.text]
        needsDisplay = true
    }

    /// Styles the text at the end of this turn of the run loop, once however many changes ask.
    private func scheduleRestyle() {
        guard !needsRestyle else { return }
        needsRestyle = true
        DispatchQueue.main.async { [weak self] in
            guard let self, self.needsRestyle else { return }
            self.restyle()
        }
    }

    public override func didChangeText() {
        super.didChangeText()
        scheduleRestyle()
        onStatus?(true)
        onChange?(string)
        updateCompletion()
    }

    public override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        let was = currentLineRect()
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        let now = currentLineRect()
        if was != now {
            if let was { setNeedsDisplay(was) }
            if let now { setNeedsDisplay(now) }
        }
        onStatus?(false)
        guard !quiet else { return }
        if !stillSelecting { onCaret?(selectedRange()) }
        updateCompletion()
    }

    public override func shouldChangeText(in range: NSRange, replacementString: String?) -> Bool {
        let allowed = super.shouldChangeText(in: range, replacementString: replacementString)
        if allowed, let replacementString { pendingEdit = (range, (replacementString as NSString).length) }
        return allowed
    }

    /// Replaces a range as typing would, so the host hears it as a change.
    private func replace(_ range: NSRange, with text: String) {
        guard shouldChangeText(in: range, replacementString: text) else { return }
        replaceCharacters(in: range, with: text)
        didChangeText()
        setSelectedRange(NSRange(location: range.location + (text as NSString).length, length: 0))
    }

    // MARK: Dragging the selection out

    /// The mention for the text selected, which a drag of the selection carries beside its text; nil carries none.
    public var mentionOfSelection: ((NSRange) -> String?)?
    /// Whether the selection is being written for a drag rather than a copy.
    private var draggingOut = false

    public override func dragSelection(with event: NSEvent, offset mouseOffset: NSSize, slideBack: Bool) -> Bool {
        draggingOut = true
        defer { draggingOut = false }
        return super.dragSelection(with: event, offset: mouseOffset, slideBack: slideBack)
    }

    /// A drag of the selection carries its mention as well, so a drop on the prompt puts in a chip rather than the
    /// words; a copy carries the text alone.
    public override func writeSelection(to board: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        let written = super.writeSelection(to: board, types: types)
        if written, draggingOut, let mention = mentionOfSelection?(selectedRange()) {
            board.addTypes([UnderlingMentions.pasteboardType], owner: nil)
            board.setString(mention, forType: UnderlingMentions.pasteboardType)
        }
        return written
    }

    // MARK: Undo

    /// Undo is the document's: what waits is committed first, then the window's undo manager undoes. The text view's
    /// own is not it: with `allowsUndo` off, NSTextView reaches no undo manager of the window's.
    private var hostUndo: UndoManager? { window?.undoManager }

    @objc public func undo(_ sender: Any?) {
        onBeforeUndo?()
        hostUndo?.undo()
    }

    @objc public func redo(_ sender: Any?) {
        onBeforeUndo?()
        hostUndo?.redo()
    }

    public override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if let enabled = UnderlingTextMenu.validate(item, in: self) { return enabled }
        if item.action == UnderlingFindCommand.action {
            return UnderlingFindCommand.of(item).map(finder.validate) ?? false
        }
        let pending = hasPendingChange?() ?? false
        switch item.action {
        case #selector(undo(_:)):
            item.title = pending ? "Undo \(changeName ?? "Typing")" : (hostUndo?.undoMenuItemTitle ?? "Undo")
            return pending || hostUndo?.canUndo == true
        case #selector(redo(_:)):
            item.title = hostUndo?.redoMenuItemTitle ?? "Redo"
            return !pending && hostUndo?.canRedo == true
        default:
            return super.validateMenuItem(item)
        }
    }

    // MARK: Menu, keys and completion

    /// Tug's context menu, with the host's items after a rule.
    public override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        let extra = contextMenu?(characterIndexForInsertion(at: point))
        return underlingContextMenu(for: event, extra: extra) { [weak self] range, guess in
            guard let self else { return }
            self.named("Correct Spelling") {
                self.apply(.init(range: range, replacement: guess,
                                 selection: NSRange(location: range.location + (guess as NSString).length, length: 0)))
            }
        }
    }

    // MARK: Named changes

    /// What the change waiting to be committed is called, for its undo step: nil while it is typing.
    public private(set) var changeName: String?

    /// A change that is its own undo step under its own name: what was typed before it is committed first, then the
    /// change alone, named.
    public func named(_ name: String, _ change: () -> Void) {
        onBeforeUndo?()
        changeName = name
        change()
        onBeforeUndo?()
        changeName = nil
    }

    public override func cut(_ sender: Any?) {
        named("Cut") { super.cut(sender) }
    }

    public override func paste(_ sender: Any?) {
        named("Paste") { super.paste(sender) }
    }

    public override func deleteBackward(_ sender: Any?) {
        if selectedRange().length > 0 { named("Delete") { super.deleteBackward(sender) } } else { super.deleteBackward(sender) }
    }

    public override func deleteForward(_ sender: Any?) {
        if selectedRange().length > 0 { named("Delete") { super.deleteForward(sender) } } else { super.deleteForward(sender) }
    }

    public override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let fileDrop, UnderlingFileDrop.carriesFiles(sender) { return fileDrop.drop(sender) }
        var done = false
        named("Drag") { done = super.performDragOperation(sender) }
        return done
    }

    /// Where files dragged over the text go in the host's place of typing their paths: nil leaves them to the text view.
    public var fileDrop: UnderlingFileDrop?

    public override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if let fileDrop, UnderlingFileDrop.carriesFiles(sender) { return fileDrop.over(sender) }
        return super.draggingEntered(sender)
    }

    public override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if let fileDrop, UnderlingFileDrop.carriesFiles(sender) { return fileDrop.over(sender) }
        return super.draggingUpdated(sender)
    }

    public override func draggingExited(_ sender: NSDraggingInfo?) {
        fileDrop?.exited()
        super.draggingExited(sender)
    }

    public override func draggingEnded(_ sender: NSDraggingInfo) {
        fileDrop?.exited()
        super.draggingEnded(sender)
    }

    /// Edit ▸ Copy as Plain Text.
    @objc public func copyAsPlainText(_ sender: Any?) { copySelectionAsPlainText() }

    /// Edit ▸ Paste as Quote: the pasteboard's text with each line quoted.
    @objc public func pasteAsQuote(_ sender: Any?) {
        guard isEditable, !hasMarkedText(), let edit = pasteEdit(quoting: true) else { return }
        named("Paste as Quote") { apply(edit) }
    }

    /// Edit ▸ Paste as Plain Text: the pasteboard's text alone.
    public override func pasteAsPlainText(_ sender: Any?) {
        guard isEditable, !hasMarkedText(), let edit = pasteEdit(quoting: false) else { return }
        named("Paste") { apply(edit) }
    }

    public override func keyDown(with event: NSEvent) {
        if completion.handles(event) { return }
        if let command = lineCommand(event), perform(command) { return }
        super.keyDown(with: event)
    }

    // MARK: Tab and the line keys

    /// How Tab indents here: soft or hard, and a stop's width. The host sets it from its settings.
    public var tabs = UnderlingLineEditing.Tabs()

    /// The line command an event's key names, read as the shared map reads it.
    func lineCommand(_ event: NSEvent) -> UnderlingLineEditing.Command? {
        guard event.type == .keyDown, let key = event.charactersIgnoringModifiers else { return nil }
        let flags = event.modifierFlags
        return UnderlingLineEditing.command(key: key, command: flags.contains(.command), option: flags.contains(.option),
                                           shift: flags.contains(.shift), control: flags.contains(.control))
    }

    /// ⌘[, ⌘] and ⇧⌘K come as key equivalents first; they are the editor's while it has the keys.
    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, let command = lineCommand(event), perform(command) { return true }
        // ⌘E is Use Selection for Find while the Script has the keys, whatever else the menu bar gives it.
        if window?.firstResponder === self, UnderlingFindCommand.isUseSelection(event) {
            if finder.validate(.useSelection) { finder.perform(.useSelection) } else { NSSound.beep() }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// Tab: the touched lines indented when lines are selected, a tab or spaces to the next stop at a caret.
    public override func insertTab(_ sender: Any?) {
        guard isEditable, !hasMarkedText() else { return super.insertTab(sender) }
        apply(UnderlingLineEditing.tabbed(in: string, selection: selectedRange(), tabs: tabs))
    }

    /// Shift-Tab: the touched lines outdented.
    public override func insertBacktab(_ sender: Any?) {
        guard isEditable, !hasMarkedText() else { return super.insertBacktab(sender) }
        apply(UnderlingLineEditing.outdented(in: string, selection: selectedRange(), tabs: tabs))
    }

    /// Does a line command; false leaves the key to the text view, as where nothing is editable.
    @discardableResult
    public func perform(_ command: UnderlingLineEditing.Command) -> Bool {
        guard isEditable, !hasMarkedText() else { return false }
        if let edit = UnderlingLineEditing.edit(command, in: string, selection: selectedRange(), tabs: tabs) {
            named(command.title) { apply(edit) }
        }
        return true
    }

    // MARK: The Text menu

    /// One of the Text menu's twelve, named by the menu item, as one change the host hears and commits.
    @objc public func performTextCommand(_ sender: Any?) {
        guard isEditable, !hasMarkedText(), let command = UnderlingTextMenu.textCommand(of: sender),
              let edit = textCommandEdit(command) else { return }
        named(command.title) { apply(edit) }
    }

    /// A line command from the Text menu, as its key does it.
    @objc public func performLineCommand(_ sender: Any?) {
        guard let command = UnderlingTextMenu.lineCommand(of: sender) else { return }
        perform(command)
    }

    // MARK: Find

    /// The find bar over the Script and what it does.
    public private(set) lazy var finder = UnderlingFinder(textView: self)

    /// One of Edit ▸ Find's seven, named by the menu item.
    @objc public func performFindCommand(_ sender: Any?) {
        guard let command = UnderlingFindCommand.of(sender) else { return }
        finder.perform(command)
    }

    /// Makes an edit as typing would, one change the host hears and commits, then selects what it says.
    private func apply(_ edit: UnderlingLineEditing.Edit) {
        let changes = edit.range.length > 0 || !edit.replacement.isEmpty
        if changes {
            guard shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return }
            replaceCharacters(in: edit.range, with: edit.replacement)
            didChangeText()
        }
        setSelectedRange(edit.selection)
        scrollRangeToVisible(edit.selection)
    }

    public override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            completion.close()
            onResign?()
        }
        return resigned
    }

    /// Whether the list is showing, for tests and hosts.
    public var isCompleting: Bool { completion.isShowing }

    private func updateCompletion() {
        let caret = selectedRange()
        guard let completer, window != nil, !hasMarkedText(), caret.length == 0,
              let found = completer(string, caret.location) else {
            completion.update(nil)
            return
        }
        completion.update((found.range, found.items, nil))
    }

    // MARK: Places

    /// Scrolls so `range` shows, without moving the caret: as little as will do, or with it a third of the way down.
    public func reveal(_ range: NSRange, placement: UnderlingScriptView.Placement) {
        guard let manager = layoutManager, let container = textContainer, let clip = enclosingScrollView?.contentView else { return }
        keptPlace = nil
        let length = (string as NSString).length
        let clamped = NSRange(location: min(range.location, length), length: min(range.length, length - min(range.location, length)))
        let glyphs = manager.glyphRange(forCharacterRange: clamped, actualCharacterRange: nil)
        let rect = manager.boundingRect(forGlyphRange: glyphs, in: container).offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
        switch placement {
        case .nearest:
            scrollToVisible(rect.insetBy(dx: 0, dy: -8))
        case .third:
            let visible = clip.bounds
            let top = max(0, min(rect.minY - visible.height / 3, frame.height - visible.height))
            clip.scroll(to: NSPoint(x: visible.minX, y: top))
            enclosingScrollView?.reflectScrolledClipView(clip)
        }
    }

    /// The character a point in this view's coordinates falls on, or nil outside it.
    public func characterIndex(at point: NSPoint) -> Int? {
        guard bounds.contains(point) else { return nil }
        return characterIndexForInsertion(at: point)
    }

    // MARK: Bands

    /// The bands standing at the end of the text.
    private var endHeight: CGFloat {
        let length = (string as NSString).length
        return bands.filter { $0.location >= length }.reduce(0) { $0 + $1.height }
    }

    /// The text starts its inset below the top; room for the end's bands is kept below the last line.
    private func fitInsets() {
        let extra = endHeight
        let wanted = NSSize(width: Self.horizontalInset, height: Self.verticalInset + extra / 2)
        if textContainerInset != wanted { textContainerInset = wanted }
    }

    public override var textContainerOrigin: NSPoint {
        NSPoint(x: textContainerInset.width, y: Self.verticalInset)
    }

    private func bandsChanged(from old: [UnderlingScriptBand]) {
        let kept = Set(bands.map { ObjectIdentifier($0.view) })
        for band in old where !kept.contains(ObjectIdentifier(band.view)) { band.view.removeFromSuperview() }
        for band in bands where band.view.superview !== self { addSubview(band.view) }
        relayBands()
    }

    /// Lays the text out again so the room above each band's line is opened or closed.
    private func relayBands() {
        fitInsets()
        if let manager = layoutManager, let storage = textStorage {
            manager.invalidateLayout(forCharacterRange: NSRange(location: 0, length: storage.length), actualCharacterRange: nil)
        }
        needsDisplay = true
        schedulePlacing()
    }

    /// The summed height of the bands whose character falls in a character range, in the order given.
    private func bandHeight(in characters: NSRange) -> CGFloat {
        bands.filter { $0.location >= characters.location && $0.location < NSMaxRange(characters) }.reduce(0) { $0 + $1.height }
    }

    private func schedulePlacing() {
        guard !needsBandPlacing else { return }
        needsBandPlacing = true
        DispatchQueue.main.async { [weak self] in
            guard let self, self.needsBandPlacing else { return }
            self.placeBands()
        }
    }

    /// Where each band stands, and the x its tick points down to: in the room above its line, stacked in the order
    /// given, or below the last line for one at the text's end.
    func bandFrames() -> [(frame: NSRect, tick: NSPoint?)] {
        guard let manager = layoutManager, let container = textContainer else { return [] }
        let origin = textContainerOrigin
        let padding = container.lineFragmentPadding
        let width = max(0, container.size.width - 2 * padding)
        let length = (string as NSString).length
        manager.ensureLayout(for: container)
        var stacked: [Int: CGFloat] = [:]
        var endY = manager.usedRect(for: container).maxY + origin.y
        var frames: [(NSRect, NSPoint?)] = []
        for band in bands {
            if band.location >= length || length == 0 {
                frames.append((NSRect(x: origin.x + padding, y: endY, width: width, height: band.height), nil))
                endY += band.height
                continue
            }
            let glyph = manager.glyphIndexForCharacter(at: band.location)
            var lineGlyphs = NSRange()
            let line = manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineGlyphs)
            let lineCharacters = manager.characterRange(forGlyphRange: lineGlyphs, actualGlyphRange: nil)
            let above = stacked[lineCharacters.location] ?? 0
            stacked[lineCharacters.location] = above + band.height
            let y = origin.y + line.minY + above
            let glyphBox = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
            let tick = NSPoint(x: origin.x + glyphBox.minX + 1, y: origin.y + glyphBox.minY)
            frames.append((NSRect(x: origin.x + padding, y: y, width: width, height: band.height), tick))
        }
        return frames
    }

    /// Sets each band view's frame to its place.
    func placeBands() {
        needsBandPlacing = false
        for (band, place) in zip(bands, bandFrames()) where band.view.frame != place.frame {
            band.view.frame = place.frame
        }
        needsDisplay = true
        restorePlace()
    }

    // MARK: Keeping the place

    /// Notes what stands at the top of the visible area, and how far below its top, before the bands change and
    /// the text is laid out again.
    private func keepPlace() {
        guard keptPlace == nil, let clip = enclosingScrollView?.contentView else { return }
        let top = clip.bounds.minY
        if let responder = window?.firstResponder as? NSView,
           let band = bands.first(where: { $0.view.superview === self && responder.isDescendant(of: $0.view) }) {
            keptPlace = (.band(ObjectIdentifier(band.view)), band.view.frame.minY - top)
            return
        }
        guard let manager = layoutManager, let container = textContainer, (string as NSString).length > 0 else { return }
        let point = NSPoint(x: 0, y: max(0, top - textContainerOrigin.y))
        let character = manager.characterIndexForGlyph(at: manager.glyphIndex(for: point, in: container))
        guard let y = baseline(ofCharacter: character) else { return }
        keptPlace = (.character(character), y - top)
    }

    /// Scrolls so what `keepPlace` noted stands where it stood, as far as the text's height allows.
    private func restorePlace() {
        guard let kept = keptPlace else { return }
        keptPlace = nil
        guard let clip = enclosingScrollView?.contentView else { return }
        let y: CGFloat?
        switch kept.anchor {
        case .band(let id): y = bands.first { ObjectIdentifier($0.view) == id }?.view.frame.minY
        case .character(let character): y = baseline(ofCharacter: character)
        }
        guard let y else { return }
        guard let scroll = enclosingScrollView, scroll.contentView === clip else { return }
        UnderlingScrollPlace.restore(scroll, anchor: y, offset: kept.offset)
    }

    /// The baseline of a character's line in this view's coordinates, or nil past the text.
    private func baseline(ofCharacter character: Int) -> CGFloat? {
        guard let manager = layoutManager, character < (string as NSString).length else { return nil }
        let glyph = manager.glyphIndexForCharacter(at: character)
        let line = manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        return textContainerOrigin.y + line.minY + manager.location(forGlyphAt: glyph).y
    }

    // MARK: Rows a band starts

    /// The spaces and tabs a line is broken at on screen: each the character before a band that has a stretch and
    /// stands inside a line.
    private var rowBreaks: Set<Int> = []

    /// Works the breaks out from the bands and the text as they stand, and has the glyphs made again where they
    /// changed outside an edit, whose own glyphs are made after it.
    private func fitRowBreaks() {
        let ns = string as NSString
        var next: Set<Int> = []
        for band in bands where band.covers != nil && band.location > 0 && band.location < ns.length {
            let before = ns.character(at: band.location - 1)
            if before == 0x20 || before == 0x09 { next.insert(band.location - 1) }
        }
        guard next != rowBreaks else { return }
        rowBreaks = next
        guard !inEdit, let manager = layoutManager else { return }
        manager.invalidateGlyphs(forCharacterRange: NSRange(location: 0, length: ns.length), changeInLength: 0, actualCharacterRange: nil)
    }

    // MARK: Sections

    /// The rectangles a band's section is made of, in this view's coordinates, each the view's whole width: the bar,
    /// then each row its stretch stands on, the first opening under the bar, and a row the stretch holds only part of
    /// only as far as it goes, so a section that starts or ends inside a line stops at that word. The last row takes
    /// the foot, and a stretch that runs to the text's end takes the empty line after a closing newline too.
    func blockRects(frame: NSRect, covers: NSRange, style: UnderlingScriptBlockStyle) -> [NSRect] {
        let left = bounds.minX, right = bounds.maxX
        let bar = NSRect(x: left, y: frame.minY + style.top, width: right - left, height: style.title)
        let ns = string as NSString
        let range = NSIntersectionRange(covers, NSRange(location: 0, length: ns.length))
        guard range.length > 0, let manager = layoutManager, let container = textContainer else { return [bar] }
        let origin = textContainerOrigin
        let blank = CharacterSet.whitespacesAndNewlines
        func written(_ from: Int, _ to: Int) -> Bool {
            from < to && ns.rangeOfCharacter(from: blank.inverted, range: NSRange(location: from, length: to - from)).location != NSNotFound
        }
        func box(_ character: Int) -> NSRect {
            manager.boundingRect(forGlyphRange: NSRange(location: manager.glyphIndexForCharacter(at: character), length: 1), in: container)
        }
        var rows: [NSRect] = []
        var whole = true
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        manager.enumerateLineFragments(forGlyphRange: glyphs) { rect, used, _, fragment, _ in
            let characters = manager.characterRange(forGlyphRange: fragment, actualGlyphRange: nil)
            let before = written(characters.location, range.location)
            let after = written(NSMaxRange(range), NSMaxRange(characters))
            let first = NSLocationInRange(range.location, characters)
            // Two sections that meet inside a row meet at the glyph between them.
            let x0 = before ? origin.x + box(range.location).minX : left
            let x1 = after ? origin.x + box(NSMaxRange(range) - 1).maxX : right
            // The room above a row is its own band's: this section's bar on its first row, another's on a row shared.
            let top = first && !before ? bar.maxY : origin.y + (before || after ? used.minY : rect.minY)
            rows.append(NSRect(x: x0, y: top, width: max(0, x1 - x0), height: origin.y + rect.maxY - top))
            whole = !after
        }
        if NSMaxRange(range) == ns.length, ns.length > 0, ns.character(at: ns.length - 1) == 0x0A {
            let extra = manager.extraLineFragmentRect
            if extra.height > 0 { rows.append(NSRect(x: left, y: origin.y + extra.minY, width: right - left, height: extra.height)) }
        }
        if whole, !rows.isEmpty { rows[rows.count - 1].size.height += style.foot }
        return [bar] + rows
    }

    /// Each band's section that shows in `rect`: its ground, its rule, its bar and the bar's outline.
    private func drawBlocks(in rect: NSRect) {
        guard bands.contains(where: { $0.covers != nil }) else { return }
        let frames = bandFrames()
        let top = frames.map(\.frame.minY).min()
        for (band, place) in zip(bands, frames) {
            guard let covers = band.covers, let view = band.view as? UnderlingScriptBlockHead, view.superview === self else { continue }
            let style = view.blockStyle
            let rects = blockRects(frame: place.frame, covers: covers, style: style)
            let ruleY = place.frame.minY + style.ruleAt
            let whole = rects.dropFirst().reduce(rects[0]) { $0.union($1) }.union(NSRect(x: rects[0].minX, y: ruleY - 1, width: 1, height: 2))
            guard whole.intersects(rect) else { continue }
            if let ground = style.ground {
                ground.setFill()
                for row in rects.dropFirst() { row.fill(using: .sourceOver) }
            }
            style.bar.setFill()
            rects[0].fill(using: .sourceOver)
            if let rule = style.rule, place.frame.minY != top {
                rule.setFill()
                NSRect(x: bounds.minX, y: ruleY.rounded(.down), width: bounds.width, height: 1).fill(using: .sourceOver)
            }
            if let edge = style.edge {
                let path = NSBezierPath(rect: style.edgeRect(around: rects[0]))
                path.lineWidth = style.edgeWidth
                if style.dashed { path.setLineDash([4, 3], count: 2, phase: 0) }
                edge.setStroke()
                path.stroke()
            }
        }
    }

    // MARK: The current line

    /// The status line hears of each change of the text (true) and of the selection (false).
    var onStatus: ((Bool) -> Void)?

    /// The band the caret's line takes, the view's whole width and every row of a wrapped line; nil while a selection
    /// is made, which draws its own highlight.
    func currentLineRect() -> NSRect? {
        let selection = selectedRange()
        guard !inEdit, selection.length == 0, let manager = layoutManager, let container = textContainer else { return nil }
        let ns = string as NSString
        let origin = textContainerOrigin
        func band(_ top: CGFloat, _ bottom: CGFloat) -> NSRect {
            NSRect(x: 0, y: (top + origin.y).rounded(.down), width: bounds.width, height: (bottom - top).rounded(.up))
        }
        // A caret on the empty line after a closing newline, or in an empty text, stands on the extra fragment.
        if selection.location >= ns.length, ns.length == 0 || ns.character(at: ns.length - 1) == 0x0A {
            manager.ensureLayout(for: container)
            let extra = manager.extraLineFragmentRect
            return extra.height == 0 ? nil : band(extra.minY, extra.maxY)
        }
        let paragraph = ns.paragraphRange(for: NSRange(location: min(selection.location, ns.length), length: 0))
        let glyphs = manager.glyphRange(forCharacterRange: paragraph, actualCharacterRange: nil)
        guard glyphs.length > 0 else { return nil }
        var top = CGFloat.greatestFiniteMagnitude, bottom = -CGFloat.greatestFiniteMagnitude
        manager.enumerateLineFragments(forGlyphRange: glyphs) { rect, used, _, _, _ in
            // A band's room above the line is the band's, not the line's.
            top = min(top, used.minY)
            bottom = max(bottom, rect.maxY)
        }
        return top < bottom ? band(top, bottom) : nil
    }

    public override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        // The current line first, so a block's ground and outline run unbroken over it.
        if let line = currentLineRect(), line.intersects(rect) {
            tokens.currentLine.setFill()
            line.intersection(rect).fill(using: .sourceOver)
        }
        drawBlocks(in: rect)
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !bands.isEmpty else { return }
        tokens.marker.setStroke()
        for (band, place) in zip(bands, bandFrames()) {
            guard band.ticks, let tick = place.tick, band.view.superview === self else { continue }
            // A block's own shape says where it starts.
            if band.covers != nil, band.view is UnderlingScriptBlockHead { continue }
            let path = NSBezierPath()
            path.lineWidth = 1
            path.move(to: NSPoint(x: tick.x.rounded() + 0.5, y: place.frame.maxY))
            path.line(to: NSPoint(x: tick.x.rounded() + 0.5, y: max(tick.y, place.frame.maxY + 3)))
            path.stroke()
        }
    }
}

// MARK: Room above a band's line

extension UnderlingScriptTextView: NSLayoutManagerDelegate {
    /// A space or tab a band's row breaks at is made a control character, white space the next two methods give the
    /// rest of its row to, so the word after it starts the next.
    public func layoutManager(_ layoutManager: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
                              properties: UnsafePointer<NSLayoutManager.GlyphProperty>, characterIndexes: UnsafePointer<Int>,
                              font: NSFont, forGlyphRange glyphRange: NSRange) -> Int {
        guard !rowBreaks.isEmpty, (0..<glyphRange.length).contains(where: { rowBreaks.contains(characterIndexes[$0]) }) else { return 0 }
        var changed = Array(UnsafeBufferPointer(start: properties, count: glyphRange.length))
        for i in 0..<glyphRange.length where rowBreaks.contains(characterIndexes[i]) { changed[i] = .controlCharacter }
        layoutManager.setGlyphs(glyphs, properties: changed, characterIndexes: characterIndexes, font: font, forGlyphRange: glyphRange)
        return glyphRange.length
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, shouldUse action: NSLayoutManager.ControlCharacterAction,
                              forControlCharacterAt charIndex: Int) -> NSLayoutManager.ControlCharacterAction {
        rowBreaks.contains(charIndex) ? .whitespace : action
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, boundingBoxForControlGlyphAt glyphIndex: Int,
                              for textContainer: NSTextContainer, proposedLineFragment proposedRect: NSRect,
                              glyphPosition: NSPoint, characterIndex charIndex: Int) -> NSRect {
        guard rowBreaks.contains(charIndex) else { return .zero }
        // The glyph's place is measured from inside the line's padding.
        let rest = proposedRect.width - 2 * textContainer.lineFragmentPadding - glyphPosition.x - 0.5
        return NSRect(x: glyphPosition.x, y: proposedRect.minY, width: max(0, rest), height: proposedRect.height)
    }

    public func layoutManager(_ layoutManager: NSLayoutManager,
                              shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
                              lineFragmentUsedRect: UnsafeMutablePointer<NSRect>,
                              baselineOffset: UnsafeMutablePointer<CGFloat>,
                              in textContainer: NSTextContainer, forGlyphRange glyphRange: NSRange) -> Bool {
        guard !bands.isEmpty else { return false }
        let characters = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
        let room = bandHeight(in: characters)
        guard room > 0 else { return false }
        lineFragmentRect.pointee.size.height += room
        lineFragmentUsedRect.pointee.origin.y += room
        baselineOffset.pointee += room
        return true
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, didCompleteLayoutFor textContainer: NSTextContainer?,
                              atEnd layoutFinishedFlag: Bool) {
        if !bands.isEmpty { schedulePlacing() }
    }
}

// MARK: Keeping bands and decorations on their characters

extension UnderlingScriptTextView: NSTextStorageDelegate {
    public func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                            range _: NSRange, changeInLength _: Int) {
        guard editedMask.contains(.editedCharacters), let edit = pendingEdit else { return }
        pendingEdit = nil
        let start = edit.range.location
        let oldEnd = NSMaxRange(edit.range)
        let newEnd = start + edit.length
        let delta = edit.length - edit.range.length
        func moved(_ at: Int) -> Int { at >= oldEnd ? at + delta : (at < start ? at : start) }
        func moved(_ r: NSRange) -> NSRange {
            let end = NSMaxRange(r)
            let from = r.location < start ? r.location : (r.location >= oldEnd ? r.location + delta : start)
            let to = end <= start ? end : (end >= oldEnd ? end + delta : newEnd)
            return NSRange(location: from, length: max(0, to - from))
        }
        inEdit = true
        defer { inEdit = false }
        if !bands.isEmpty {
            var next = bands
            for i in next.indices {
                next[i].location = moved(next[i].location)
                next[i].covers = next[i].covers.map(moved)
            }
            // Moving characters is not a change of views: the edit's own layout opens the room, and the views are
            // placed after it.
            bands = next
            schedulePlacing()
        }
        if !decorations.isEmpty {
            var next = decorations
            for i in next.indices { next[i].range = moved(next[i].range) }
            // Set without restyling now: the storage is still processing the edit, and a restyle follows it.
            decorations = next
            scheduleRestyle()
        }
    }
}

/// The script's text view in its scroll view, with line numbers down its left.
public final class UnderlingScriptView: NSScrollView {
    public enum Placement { case nearest, third }

    public let textView: UnderlingScriptTextView
    public let ruler: UnderlingLineRuler
    /// The line under the Script, its caret's place and its counts; the host stands it under the scroll view.
    public let statusBar = UnderlingScriptStatusBar()
    /// The counts of the text last counted, kept so a caret move counts nothing.
    private var counts = (lines: 1, words: 0, characters: 0)
    /// Counts the text a paragraph at a time, so a keystroke counts again only the paragraph it changed.
    private let counter = UnderlingScriptStatus.Counter()

    public init(tokens: UnderlingTokens = .standard) {
        textView = UnderlingScriptTextView()
        let view = textView
        ruler = UnderlingLineRuler(textView: view, tokens: { [unowned view] in view.tokens })
        super.init(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        textView.tokens = tokens
        documentView = textView
        hasVerticalScroller = true
        autohidesScrollers = true
        borderType = .noBorder
        drawsBackground = true
        backgroundColor = .textBackgroundColor
        ruler.scrollView = self
        verticalRulerView = ruler
        hasVerticalRuler = true
        rulersVisible = true
        textView.frame = NSRect(origin: .zero, size: contentSize)
        textView.onStatus = { [weak self] changed in self?.updateStatus(counting: changed) }
        updateStatus(counting: true)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The text; setting it replaces it whole, styles it and keeps the selection where it fits.
    public var text: String {
        get { textView.string }
        set { textView.setText(newValue); ruler.needsDisplay = true; updateStatus(counting: true) }
    }

    public var decorations: [UnderlingScriptDecoration] {
        get { textView.decorations }
        set { textView.decorations = newValue }
    }

    public var bands: [UnderlingScriptBand] {
        get { textView.bands }
        set { textView.bands = newValue; ruler.needsDisplay = true }
    }

    public var showsLineNumbers: Bool {
        get { rulersVisible }
        set { rulersVisible = newValue }
    }

    /// The status line told the caret's place, and the counts too where the text changed.
    func updateStatus(counting: Bool) {
        let text = textView.string
        if counting { counts = counter.counts(of: text) }
        let place = UnderlingScriptStatus.place(of: textView.selectedRange(), in: text)
        statusBar.status = UnderlingScriptStatus(line: place.line, column: place.column, selected: place.selected,
                                                 lines: counts.lines, words: counts.words, characters: counts.characters)
    }

    public var onChange: ((String) -> Void)? {
        get { textView.onChange }
        set { textView.onChange = newValue }
    }

    public var onCaret: ((NSRange) -> Void)? {
        get { textView.onCaret }
        set { textView.onCaret = newValue }
    }

    public var onBeforeUndo: (() -> Void)? {
        get { textView.onBeforeUndo }
        set { textView.onBeforeUndo = newValue }
    }

    public var hasPendingChange: (() -> Bool)? {
        get { textView.hasPendingChange }
        set { textView.hasPendingChange = newValue }
    }

    public var onResign: (() -> Void)? {
        get { textView.onResign }
        set { textView.onResign = newValue }
    }

    public var completer: ((String, Int) -> (range: NSRange, items: [UnderlingCompletionItem])?)? {
        get { textView.completer }
        set { textView.completer = newValue }
    }

    /// The contextual menu for a character index.
    public var contextMenu: ((Int) -> NSMenu?)? {
        get { textView.contextMenu }
        set { textView.contextMenu = newValue }
    }

    public func reveal(_ range: NSRange, placement: Placement) {
        textView.reveal(range, placement: placement)
    }

    public func characterIndex(at point: NSPoint) -> Int? {
        textView.characterIndex(at: point)
    }
}

extension UnderlingScriptTextView: UnderlingFindable {
    /// A find's edit as one undo step of the document's, named for the command: what was typed before it is committed
    /// first, then the edit alone.
    func applyFound(_ edit: UnderlingLineEditing.Edit, named name: String) {
        guard isEditable, !hasMarkedText() else { return }
        named(name) { apply(edit) }
    }
}
