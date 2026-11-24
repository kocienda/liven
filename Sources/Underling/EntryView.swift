// The prompt entry: one text view that styles its markdown as it is typed and never hides a character of it, with a
// placeholder while it is empty, in a scroll view that grows with what is typed up to a share of the height it is
// given, then scrolls. What its keys do is the host's: it subclasses `UnderlingEntryTextView` for that.
import AppKit

public enum UnderlingEntryStyler {
    /// Styles `storage` as the grammar reads it, over a plain base of the body face and text color.
    public static func apply(_ style: UnderlingEntryStyle, to storage: NSTextStorage, font: NSFont,
                             tokens: UnderlingTokens = .standard) {
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: font, .foregroundColor: tokens.text], range: whole)
        // Code is set a little under a proportional base, and at the base's own size where the base is mono already.
        let mono = font.isFixedPitch ? font : NSFont.monospacedSystemFont(ofSize: font.pointSize * 0.93, weight: .regular)
        func clip(_ range: NSRange) -> NSRange? {
            let r = NSIntersectionRange(range, whole)
            return r.length > 0 ? r : nil
        }
        func traits(_ add: NSFontDescriptor.SymbolicTraits, _ range: NSRange) {
            storage.enumerateAttribute(.font, in: range) { value, run, _ in
                let face = value as? NSFont ?? font
                let descriptor = face.fontDescriptor.withSymbolicTraits(face.fontDescriptor.symbolicTraits.union(add))
                storage.addAttribute(.font, value: NSFont(descriptor: descriptor, size: face.pointSize) ?? face, range: run)
            }
        }
        // Faces first, then colors, so a marker inside a heading keeps the heading's weight and the marker's tone.
        for span in style.spans {
            guard let range = clip(span.range) else { continue }
            switch span.kind {
            case .code: storage.addAttribute(.font, value: mono, range: range)
            case .heading, .strong: traits(.bold, range)
            case .emphasis: traits(.italic, range)
            default: break
            }
        }
        let order: [UnderlingEntrySpan.Kind] = [.quote, .heading, .link, .url, .code, .strikethrough, .hardBreak, .rule, .marker]
        for kind in order {
            for span in style.spans where span.kind == kind {
                guard let range = clip(span.range) else { continue }
                switch kind {
                case .quote: storage.addAttribute(.foregroundColor, value: tokens.muted, range: range)
                case .heading: storage.addAttribute(.foregroundColor, value: tokens.keyword, range: range)
                case .link, .url: storage.addAttribute(.foregroundColor, value: tokens.link, range: range)
                case .code: storage.addAttribute(.foregroundColor, value: tokens.code, range: range)
                case .strikethrough:
                    storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                case .hardBreak: storage.addAttribute(.backgroundColor, value: tokens.codeBackground, range: range)
                case .rule, .marker: storage.addAttribute(.foregroundColor, value: tokens.marker, range: range)
                case .emphasis, .strong: break
                }
            }
        }
        let string = storage.string as NSString
        for indent in style.indents {
            guard let line = clip(indent.line) else { continue }
            let prefixLength = min(indent.prefix.length, string.length - indent.prefix.location)
            var width = NSAttributedString(attributedString: storage.attributedSubstring(
                from: NSRange(location: indent.prefix.location, length: prefixLength))).size().width
            if indent.prefix.length > prefixLength {
                width += (" " as NSString).size(withAttributes: [.font: font]).width
            }
            let paragraph = NSMutableParagraphStyle()
            paragraph.headIndent = width
            storage.addAttribute(.paragraphStyle, value: paragraph, range: line)
        }
        storage.endEditing()
    }
}

/// A text view that styles what is typed as markdown and shows a placeholder while it is empty.
open class UnderlingEntryTextView: NSTextView {
    public var tokens = UnderlingTokens.standard
    public var placeholder = "" {
        didSet { needsDisplay = true }
    }
    /// What the entry completes: one provider a trigger character, the first whose trigger a word begins with offering
    /// its names. None for no completion.
    public var completions: [UnderlingCompletionProvider] = [] {
        didSet { restyle() }
    }
    /// The provider whose list is open, while one is.
    private weak var completionProvider: UnderlingCompletionProvider?
    private lazy var completionPanel = UnderlingCompletionPanel()
    private var completionState: UnderlingCompletionState?
    private var completionRange: NSRange?
    /// The trigger whose list Escape closed: it stays closed until the caret leaves that token.
    private var dismissedAt: Int?
    /// The chips as the last restyle found them.
    private(set) var chipRanges: [NSRange] = []
    /// Those of them that show a title in place of their name, with the words each shows.
    private(set) var titledChips: [(range: NSRange, title: String)] = []
    private var restyling = false

    /// Styles the text now, as each change does.
    public func restyle() {
        guard let storage = textStorage, !hasMarkedText() else { return }
        let base = font ?? tokens.entry
        let selection = selectedRanges
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: storage, font: base, tokens: tokens)
        // Chips after the grammar, so its colors do not cover them: every provider's known names.
        chipRanges = []
        titledChips = []
        if layoutManager?.delegate == nil { layoutManager?.delegate = self }
        let text = storage.string as NSString
        for provider in completions {
            for range in UnderlingCompletion.chips(in: storage.string, trigger: provider.trigger, knows: provider.knows, names: provider.isNameCharacter) {
                chipRanges.append(range)
                storage.addAttributes([.foregroundColor: tokens.atom, .underlingChip: true], range: range)
                let name = text.substring(with: NSRange(location: range.location + 1, length: range.length - 1))
                guard let title = provider.title(of: name), title != name else { continue }
                let shown = String(provider.trigger) + title
                titledChips.append((range, shown))
                storage.addAttribute(.underlingChipTitle, value: shown, range: range)
            }
        }
        restyling = true
        selectedRanges = selection
        restyling = false
        typingAttributes = [.font: base, .foregroundColor: tokens.text]
        needsDisplay = true
    }

    open override func didChangeText() {
        super.didChangeText()
        restyle()
        updateCompletion()
    }

    open override var string: String {
        didSet { restyle() }
    }

    open override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        let before = selectedRange()
        let whole = ranges.map { NSValue(range: UnderlingEntryTextView.whole($0.rangeValue, chips: titledChips.map(\.range), from: before)) }
        super.setSelectedRanges(whole, affinity: affinity, stillSelecting: stillSelecting)
        if !restyling { updateCompletion() }
    }

    /// A selection kept out of the chips that show a title, whose own characters are not drawn: a caret that would
    /// stand inside one goes to the end it was not at, or the nearer where it came from neither, and a selection's
    /// ends go outward to take the whole chip.
    static func whole(_ range: NSRange, chips: [NSRange], from before: NSRange) -> NSRange {
        func inside(_ at: Int) -> NSRange? { chips.first { at > $0.location && at < NSMaxRange($0) } }
        if range.length == 0 {
            guard let chip = inside(range.location) else { return range }
            let start = chip.location, end = NSMaxRange(chip)
            let at: Int
            if before.length == 0, before.location == end { at = start }
            else if before.length == 0, before.location == start { at = end }
            else { at = range.location - start < end - range.location ? start : end }
            return NSRange(location: at, length: 0)
        }
        let start = inside(range.location)?.location ?? range.location
        let end = inside(NSMaxRange(range)).map(NSMaxRange) ?? NSMaxRange(range)
        return NSRange(location: start, length: end - start)
    }

    open override func keyDown(with event: NSEvent) {
        if completionHandles(event) { return }
        super.keyDown(with: event)
    }

    open override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { closeCompletion() }
        return resigned
    }

    // MARK: Files

    /// Files dropped or pasted on the text: the host takes them and says true, or says false and the text view treats
    /// them as its own. Nil takes none.
    public var onFiles: (([URL]) -> Bool)?

    /// The file URLs a pasteboard holds, if any.
    static func files(on board: NSPasteboard) -> [URL] {
        (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    open override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if onFiles != nil, !Self.files(on: sender.draggingPasteboard).isEmpty { return .copy }
        return super.draggingEntered(sender)
    }

    open override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if onFiles != nil, !Self.files(on: sender.draggingPasteboard).isEmpty { return .copy }
        return super.draggingUpdated(sender)
    }

    open override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = Self.files(on: sender.draggingPasteboard)
        if !files.isEmpty, onFiles?(files) == true { return true }
        return super.performDragOperation(sender)
    }

    open override func paste(_ sender: Any?) {
        let files = Self.files(on: .general)
        if !files.isEmpty, onFiles?(files) == true { return }
        super.paste(sender)
    }

    /// Delete just after a chip removes the whole chip, as one undo step.
    open override func deleteBackward(_ sender: Any?) {
        let caret = selectedRange()
        if caret.length == 0, !hasMarkedText(), let chip = chipRanges.first(where: { NSMaxRange($0) == caret.location }) {
            _ = apply(UnderlingEntryEditing.Edit(range: chip, replacement: "", caret: chip.location))
            return
        }
        super.deleteBackward(sender)
    }

    // MARK: Completion

    /// The keys the list takes while it is open: Up and Down move the highlight, Return and Tab accept, Escape closes
    /// it. Any other key, or any key while it is closed, is the text view's.
    public func completionHandles(_ event: NSEvent) -> Bool {
        guard completionState != nil, completionPanel.isVisible else { return false }
        switch event.keyCode {
        case 125: moveCompletion(by: 1)
        case 126: moveCompletion(by: -1)
        case 36, 76, 48: acceptCompletion(completionState?.highlighted ?? 0)
        case 53:
            dismissedAt = completionRange?.location
            closeCompletion()
        default: return false
        }
        return true
    }

    /// The token at the caret and the provider whose trigger begins it, where there is one.
    private func tokenAtCaret() -> (provider: UnderlingCompletionProvider, range: NSRange, query: String)? {
        let selection = selectedRange()
        for provider in completions {
            if let found = UnderlingCompletion.query(in: string, selection: selection, trigger: provider.trigger, names: provider.isNameCharacter) {
                return (provider, found.range, found.query)
            }
        }
        return nil
    }

    /// Opens, updates or closes the list for the token at the caret.
    private func updateCompletion() {
        guard !completions.isEmpty, let window, !hasMarkedText(), let found = tokenAtCaret() else {
            dismissedAt = nil
            closeCompletion()
            return
        }
        let completion = found.provider
        if let dismissedAt {
            if dismissedAt == found.range.location { return }
            self.dismissedAt = nil
        }
        let ranked = UnderlingCompletion.rank(completion.items(), query: found.query)
        guard !ranked.isEmpty else {
            closeCompletion()
            return
        }
        var state = UnderlingCompletionState(items: ranked)
        // The highlight stays on its item while the list it stands in is the same.
        if let old = completionState, completionProvider === completion, old.items == ranked { state.highlighted = old.highlighted }
        completionProvider = completion
        completionState = state
        completionRange = found.range
        showCompletion(in: window)
    }

    private func showCompletion(in window: NSWindow) {
        guard let completion = completionProvider, let state = completionState, let range = completionRange else { return }
        let list = completionPanel.list
        list.tokens = tokens
        list.font = font ?? tokens.entry
        list.provider = completion
        list.onAccept = { [weak self] index in self?.acceptCompletion(index) }
        let line = firstRect(forCharacterRange: range, actualRange: nil)
        completionPanel.show(state, under: line, in: window, x: line.minX - 10 - UnderlingCompletionListView.preview - 10)
    }

    private func moveCompletion(by step: Int) {
        guard var state = completionState, let window else { return }
        state.move(by: step)
        completionState = state
        showCompletion(in: window)
    }

    private func acceptCompletion(_ index: Int) {
        guard let completion = completionProvider, let state = completionState, state.items.indices.contains(index),
              let range = completionRange else { return }
        let edit = UnderlingCompletion.accept(state.items[index], replacing: range, in: string, trigger: completion.trigger)
        closeCompletion()
        _ = apply(edit)
    }

    private func closeCompletion() {
        completionState = nil
        completionRange = nil
        completionProvider = nil
        if completionPanel.isVisible || completionPanel.parent != nil { completionPanel.close(from: window) }
    }

    /// Whether the list is showing, for tests and hosts.
    public var isCompleting: Bool { completionState != nil && completionPanel.isVisible }

    /// Return on a list item starts the next, or ends the list on an empty one; in a quote it carries the `>`.
    open override func insertNewline(_ sender: Any?) {
        if !apply(edit { UnderlingEntryEditing.returned(in: string, caret: $0) }) { super.insertNewline(sender) }
    }

    /// Tab on a list item nests it one level in; elsewhere it is the text view's own.
    open override func insertTab(_ sender: Any?) {
        if !apply(edit { UnderlingEntryEditing.tabbed(in: string, caret: $0, out: false) }) { super.insertTab(sender) }
    }

    /// Shift-Tab on a list item brings it one level out.
    open override func insertBacktab(_ sender: Any?) {
        if !apply(edit { UnderlingEntryEditing.tabbed(in: string, caret: $0, out: true) }) { super.insertBacktab(sender) }
    }

    /// The edit for a caret with nothing selected; a selection is the text view's to handle.
    private func edit(_ make: (Int) -> UnderlingEntryEditing.Edit?) -> UnderlingEntryEditing.Edit? {
        let range = selectedRange()
        guard range.length == 0, !hasMarkedText() else { return nil }
        return make(range.location)
    }

    /// Makes the change as typing would, so it is one undo step and the text is styled again.
    private func apply(_ edit: UnderlingEntryEditing.Edit?) -> Bool {
        guard let edit else { return false }
        if shouldChangeText(in: edit.range, replacementString: edit.replacement) {
            replaceCharacters(in: edit.range, with: edit.replacement)
            didChangeText()
        }
        setSelectedRange(NSRange(location: edit.caret, length: 0))
        scrollRangeToVisible(selectedRange())
        return true
    }

    open override func draw(_ dirtyRect: NSRect) {
        drawChips()
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText(), let font else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0),
                             y: textContainerInset.height)
        placeholder.draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.placeholderTextColor])
    }
}

extension UnderlingEntryTextView {
    /// A rounded fill behind each chip's glyphs, drawn before the text so it shows under them.
    private func drawChips() {
        guard !chipRanges.isEmpty, let manager = layoutManager, let container = textContainer else { return }
        let origin = textContainerOrigin
        tokens.atomBackground.setFill()
        for range in chipRanges where NSMaxRange(range) <= (string as NSString).length {
            let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            let title = titledChips.first { $0.range == range }?.title
            manager.enumerateEnclosingRects(forGlyphRange: glyphs, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                                            in: container) { rect, _ in
                let box = rect.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: -1, dy: 0)
                NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
                guard let title, rect.width > 0 else { return }
                let font = self.textStorage?.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont ?? self.font ?? self.tokens.entry
                let words = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: self.tokens.atom])
                let size = words.size()
                words.draw(at: NSPoint(x: box.minX + 1, y: box.midY - size.height / 2))
                self.tokens.atomBackground.setFill()
            }
        }
    }
}

/// A chip that shows a title lays out as one glyph as wide as the title, with the name's own characters given none,
/// so the text stays the name and the line shows the words.
extension UnderlingEntryTextView: NSLayoutManagerDelegate {
    /// The title a character's chip shows, and whether the character is the chip's first.
    private func chipTitle(at index: Int) -> (title: String, first: Bool)? {
        guard let storage = textStorage, index < storage.length else { return nil }
        var run = NSRange()
        guard let title = storage.attribute(.underlingChipTitle, at: index, longestEffectiveRange: &run,
                                            in: NSRange(location: 0, length: storage.length)) as? String else { return nil }
        return (title, index == run.location)
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
                              properties: UnsafePointer<NSLayoutManager.GlyphProperty>, characterIndexes: UnsafePointer<Int>,
                              font: NSFont, forGlyphRange glyphRange: NSRange) -> Int {
        var changed = Array(UnsafeBufferPointer(start: properties, count: glyphRange.length))
        var any = false
        for i in 0..<glyphRange.length {
            guard let chip = chipTitle(at: characterIndexes[i]) else { continue }
            changed[i] = chip.first ? .controlCharacter : .null
            any = true
        }
        guard any else { return 0 }
        layoutManager.setGlyphs(glyphs, properties: changed, characterIndexes: characterIndexes, font: font, forGlyphRange: glyphRange)
        return glyphRange.length
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, shouldUse action: NSLayoutManager.ControlCharacterAction,
                              forControlCharacterAt charIndex: Int) -> NSLayoutManager.ControlCharacterAction {
        chipTitle(at: charIndex) == nil ? action : .whitespace
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, boundingBoxForControlGlyphAt glyphIndex: Int,
                              for textContainer: NSTextContainer, proposedLineFragment proposedRect: NSRect,
                              glyphPosition: NSPoint, characterIndex charIndex: Int) -> NSRect {
        guard let chip = chipTitle(at: charIndex) else { return .zero }
        let font = textStorage?.attribute(.font, at: charIndex, effectiveRange: nil) as? NSFont ?? self.font ?? tokens.entry
        let width = (chip.title as NSString).size(withAttributes: [.font: font]).width + 2
        return NSRect(x: glyphPosition.x, y: proposedRect.minY, width: ceil(width), height: proposedRect.height)
    }
}

extension NSAttributedString.Key {
    /// Marks a run of the entry's text that is a chip: a trigger and a name its completion knows.
    public static let underlingChip = NSAttributedString.Key("UnderlingChip")
    /// On a chip that shows a title in place of its name: the words it shows, trigger and all.
    public static let underlingChipTitle = NSAttributedString.Key("UnderlingChipTitle")
}

/// How tall the entry stands: as tall as its text, from its rows at rest up to its limit, then it scrolls.
public enum UnderlingEntrySizing {
    public static func height(content: CGFloat, rest: CGFloat, limit: CGFloat) -> (height: CGFloat, scrolls: Bool) {
        let top = max(rest, limit)
        return (min(max(content, rest), top), content > top)
    }
}

/// The entry in its scroll view, growing with its text to `limitShare` of the height its host gives it.
public final class UnderlingEntryView: NSView {
    public let textView: UnderlingEntryTextView
    public let scrollView = NSScrollView()
    /// The attachments standing on the entry, a chip each above the text.
    let attachmentRow: UnderlingAttachmentRowView
    public private(set) var attachments = UnderlingAttachmentList()
    /// What the host takes, and as what: a file's attachment, or nil to refuse it. Nil takes no files at all.
    public var accepting: ((URL) async -> Attachment?)? {
        didSet { textView.onFiles = accepting == nil ? nil : { [weak self] urls in self?.attach(urls); return true } }
    }
    /// The attachments changed: one was added or taken off.
    public var onAttachments: (() -> Void)?
    /// A file the host refused, with its URL, so the host may say why.
    public var onRefused: ((URL) -> Void)?
    /// The rows it stands at when empty or short.
    public var restingLines = 5 { didSet { fit() } }
    /// The share of `hostHeight` it grows to before it scrolls.
    public var limitShare: CGFloat = 0.5 { didSet { fit() } }
    /// The height it is a share of: the sidebar's. Zero leaves it at its rows at rest.
    public var hostHeight: CGFloat = 0 { didSet { fit() } }
    public var padding: CGFloat = 8

    private var height: NSLayoutConstraint!

    public init(textView: UnderlingEntryTextView = UnderlingEntryTextView(), tokens: UnderlingTokens = .standard) {
        self.textView = textView
        attachmentRow = UnderlingAttachmentRowView(tokens: tokens)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        textView.tokens = tokens
        // A text view comes with a face of its own, so the entry's is given outright.
        textView.font = tokens.entry
        // The caret in the text's color, not the accent.
        textView.insertionPointColor = tokens.text
        textView.isRichText = false
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.autoresizingMask = .width
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 7, height: padding)
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        // Overlay scrollers take no width, so a scroller coming or going never rewraps the text and changes its height.
        scrollView.scrollerStyle = .overlay
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(attachmentRow)
        addSubview(scrollView)
        height = scrollView.heightAnchor.constraint(equalToConstant: restingHeight)
        height.priority = .init(750)
        NSLayoutConstraint.activate([
            attachmentRow.leadingAnchor.constraint(equalTo: leadingAnchor),
            attachmentRow.trailingAnchor.constraint(equalTo: trailingAnchor),
            attachmentRow.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: attachmentRow.bottomAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            height,
        ])
        attachmentRow.onRemove = { [weak self] id in self?.removeAttachment(id) }
        NotificationCenter.default.addObserver(self, selector: #selector(textChanged),
                                               name: NSText.didChangeNotification, object: textView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var lineHeight: CGFloat {
        ceil(NSLayoutManager().defaultLineHeight(for: textView.font ?? .systemFont(ofSize: NSFont.systemFontSize)))
    }

    var restingHeight: CGFloat { lineHeight * CGFloat(restingLines) + 2 * padding }

    /// The height it now stands at.
    public var currentHeight: CGFloat { height.constant }

    @objc private func textChanged() { fit() }

    /// Gives the entry new type and color: its face and size change, and what is typed is styled again.
    public func use(_ tokens: UnderlingTokens) {
        textView.tokens = tokens
        textView.font = tokens.entry
        textView.insertionPointColor = tokens.text
        textView.restyle()
        attachmentRow.show(attachments.items, tokens: tokens)
        fit()
    }

    // MARK: Attachments

    /// Offers files to the host, each in turn; those it takes stand on the entry as chips, in the order given.
    public func attach(_ urls: [URL]) {
        guard let accepting else { return }
        Task { @MainActor [weak self] in
            for url in urls {
                if let attachment = await accepting(url) {
                    self?.add(attachment)
                } else {
                    self?.onRefused?(url)
                }
            }
        }
    }

    /// Puts an attachment on the entry, as the host made it.
    public func add(_ attachment: Attachment) {
        guard attachments.add(attachment) else { return }
        showAttachments()
    }

    /// Takes the attachment with this id off.
    public func removeAttachment(_ id: UUID) {
        attachments.remove(id)
        showAttachments()
    }

    /// Takes every attachment off and gives them back: what a sent prompt carries.
    public func takeAttachments() -> [Attachment] {
        let taken = attachments.take()
        showAttachments()
        return taken
    }

    /// Puts these attachments on the entry in place of those there: a draft brought back.
    public func setAttachments(_ items: [Attachment]) {
        attachments = UnderlingAttachmentList(items)
        showAttachments()
    }

    /// Asks the user for files to attach, in a sheet on the entry's window.
    public func chooseAttachments() {
        guard accepting != nil, let window else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Attach"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            self?.attach(panel.urls)
        }
    }

    private func showAttachments() {
        attachmentRow.show(attachments.items, tokens: textView.tokens)
        needsLayout = true
        onAttachments?()
    }

    /// Fits the entry to its text.
    public func fit() {
        guard let height, let manager = textView.layoutManager, let container = textView.textContainer else { return }
        manager.ensureLayout(for: container)
        let content = ceil(manager.usedRect(for: container).height) + 2 * padding
        let limit = hostHeight > 0 ? (hostHeight * limitShare).rounded(.down) : restingHeight
        let sized = UnderlingEntrySizing.height(content: content, rest: restingHeight, limit: limit)
        scrolls = sized.scrolls
        if height.constant != sized.height {
            height.constant = sized.height
            needsLayout = true
        }
        fillEntry()
        pin()
        textView.needsDisplay = true
    }

    public override func layout() {
        super.layout()
        scrollView.scrollerStyle = .overlay
        fillEntry()
        pin()
    }

    /// Whether the text is taller than the entry may grow, and so scrolls.
    private(set) var scrolls = false

    /// Where the text stands in the entry. While all of it fits it stands at the top: the text view scrolls the caret
    /// into view inside the shorter entry it had a moment before it grew, and that scroll is undone, or each keystroke
    /// would jump the text. Once it scrolls, the caret is kept in view.
    private func pin() {
        let clip = scrollView.contentView
        if scrolls {
            textView.scrollRangeToVisible(textView.selectedRange())
        } else if clip.bounds.origin.y != 0 {
            clip.scroll(to: .zero)
            scrollView.reflectScrolledClipView(clip)
        }
    }

    /// How far the text is scrolled, for tests.
    var scrolledBy: CGFloat { scrollView.contentView.bounds.origin.y }

    /// The text view fills the entry however little is typed, so its placeholder shows and a click anywhere in the
    /// entry lands in it.
    private func fillEntry() {
        let room = scrollView.contentSize
        textView.minSize = NSSize(width: 0, height: room.height)
        if textView.frame.height < room.height || textView.frame.width != room.width {
            textView.setFrameSize(NSSize(width: room.width, height: max(textView.frame.height, room.height)))
        }
    }
}
