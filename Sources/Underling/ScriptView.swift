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

    public init(location: Int, height: CGFloat, view: NSView) {
        self.location = location
        self.height = height
        self.view = view
    }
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
        didSet { if !inEdit { bandsChanged(from: oldValue) } }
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
    /// What completes at the caret: the token's range and the items offered for it, or nil for none.
    public var completer: ((String, Int) -> (range: NSRange, items: [UnderlingCompletionItem])?)?
    /// The contextual menu for a character index.
    public var contextMenu: ((Int) -> NSMenu?)?

    /// The space kept above the first line and below the last.
    static let verticalInset: CGFloat = 16
    static let horizontalInset: CGFloat = 24

    private var needsRestyle = false
    private var needsBandPlacing = false
    /// True while the storage is processing an edit: bands and decorations are moved with their characters then, and
    /// nothing is styled or laid out until the edit is done.
    private var inEdit = false
    /// True while the view itself moves the selection, so `onCaret` hears only the user.
    private var quiet = false
    /// The change of characters the user is making, as `shouldChangeText` named it: the storage's own edited range
    /// is widened to the paragraph by the attributes fixed with it, so it cannot say where the characters went.
    private var pendingEdit: (range: NSRange, length: Int)?

    private lazy var completion = UnderlingCompletionDriver(view: self, tokens: { [unowned self] in self.tokens }) {
        [unowned self] item, range, _ in
        self.replace(range, with: item.name)
    }

    /// A text view on TextKit 1, with its storage, layout manager and container made here, so `layoutManager` is
    /// never nil.
    public convenience init() {
        let storage = NSTextStorage()
        let manager = NSLayoutManager()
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
    }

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
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: storage, font: base, tokens: tokens)
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        for decoration in decorations {
            let range = NSIntersectionRange(decoration.range, whole)
            guard range.length > 0 else { continue }
            switch decoration.kind {
            case .quiet: storage.addAttribute(.foregroundColor, value: tokens.muted, range: range)
            case .current: storage.addAttribute(.backgroundColor, value: tokens.codeBackground, range: range)
            case .caution:
                storage.addAttributes([.underlineStyle: NSUnderlineStyle.single.rawValue, .underlineColor: tokens.caution],
                                      range: range)
            case .selectedShot: storage.addAttribute(.backgroundColor, value: tokens.atomBackground, range: range)
            }
            if let tip = decoration.tip { storage.addAttribute(.toolTip, value: tip, range: range) }
        }
        storage.endEditing()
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
        onChange?(string)
        updateCompletion()
    }

    public override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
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
        let pending = hasPendingChange?() ?? false
        switch item.action {
        case #selector(undo(_:)):
            item.title = pending ? "Undo Typing" : (hostUndo?.undoMenuItemTitle ?? "Undo")
            return pending || hostUndo?.canUndo == true
        case #selector(redo(_:)):
            item.title = hostUndo?.redoMenuItemTitle ?? "Redo"
            return !pending && hostUndo?.canRedo == true
        default:
            return super.validateMenuItem(item)
        }
    }

    // MARK: Menu, keys and completion

    public override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        return contextMenu?(characterIndexForInsertion(at: point)) ?? super.menu(for: event)
    }

    public override func keyDown(with event: NSEvent) {
        if completion.handles(event) { return }
        super.keyDown(with: event)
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
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !bands.isEmpty else { return }
        tokens.marker.setStroke()
        for (band, place) in zip(bands, bandFrames()) {
            guard let tick = place.tick, band.view.superview === self else { continue }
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
        inEdit = true
        defer { inEdit = false }
        if !bands.isEmpty {
            var next = bands
            for i in next.indices { next[i].location = moved(next[i].location) }
            // Moving characters is not a change of views: the edit's own layout opens the room, and the views are
            // placed after it.
            bands = next
            schedulePlacing()
        }
        if !decorations.isEmpty {
            var next = decorations
            for i in next.indices {
                let r = next[i].range
                let end = NSMaxRange(r)
                let from = r.location < start ? r.location : (r.location >= oldEnd ? r.location + delta : start)
                let to = end <= start ? end : (end >= oldEnd ? end + delta : newEnd)
                next[i].range = NSRange(location: from, length: max(0, to - from))
            }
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
    private let ruler: UnderlingScriptLineRuler

    public init(tokens: UnderlingTokens = .standard) {
        textView = UnderlingScriptTextView()
        ruler = UnderlingScriptLineRuler(textView: textView)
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
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The text; setting it replaces it whole, styles it and keeps the selection where it fits.
    public var text: String {
        get { textView.string }
        set { textView.setText(newValue); ruler.needsDisplay = true }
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

/// The ruler of line numbers: the 1-based number of each line of the text, a `\r\n` one break, beside its first
/// fragment, in the muted tone.
final class UnderlingScriptLineRuler: NSRulerView {
    private weak var textView: UnderlingScriptTextView?
    private var starts: [Int] = [0]
    private var startsOf = ""

    init(textView: UnderlingScriptTextView) {
        self.textView = textView
        super.init(scrollView: nil, orientation: .verticalRuler)
        clientView = textView
        ruleThickness = 40
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSText.didChangeNotification, object: textView)
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var scrollView: NSScrollView? {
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

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let textView, let manager = textView.layoutManager, let container = textView.textContainer else { return }
        let text = textView.string as NSString
        if startsOf != textView.string {
            starts = Self.lineStarts(text)
            startsOf = textView.string
        }
        let tokens = textView.tokens
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: tokens.muted]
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
