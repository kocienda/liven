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

extension UnderlingEntryStyler {
    /// Gives `storage` the attributes `styled` holds, a copy of the same characters, changing only the runs whose
    /// attributes differ: a run set to what it already has would be laid out again for nothing.
    public static func give(_ styled: NSAttributedString, to storage: NSTextStorage) {
        guard styled.length == storage.length else { return }
        var changes: [(range: NSRange, attributes: [NSAttributedString.Key: Any])] = []
        styled.enumerateAttributes(in: NSRange(location: 0, length: styled.length)) { wanted, run, _ in
            let want = wanted as NSDictionary
            storage.enumerateAttributes(in: run) { held, part, _ in
                if !(held as NSDictionary).isEqual(want) { changes.append((part, wanted)) }
            }
        }
        guard !changes.isEmpty else { return }
        storage.beginEditing()
        for change in changes { storage.setAttributes(change.attributes, range: change.range) }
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
        didSet {
            // A provider whose items change on their own, as a walk of files lands or a cast is read again, brings
            // the list and the chips up to date.
            asked = nil
            for provider in completions {
                provider.onChange = { [weak self] in
                    self?.asked = nil
                    self?.restyle()
                    self?.updateCompletion()
                }
            }
            restyle()
        }
    }
    /// The list, its panel and its keys, shared with the script view.
    private lazy var completion = UnderlingCompletionDriver(view: self, tokens: { [unowned self] in self.tokens }) {
        [unowned self] item, range, provider, descending in
        guard let provider else { return }
        if let acceptance = provider.acceptance(of: item, replacing: range, in: self.string, descending: descending) {
            _ = self.apply(acceptance.edit)
            if acceptance.keepsOpen { self.updateCompletion() }
            return
        }
        _ = self.apply(UnderlingCompletion.accept(item, replacing: range, in: self.string, trigger: provider.trigger))
    }
    /// The chips as the last restyle found them.
    private(set) var chipRanges: [NSRange] = []
    /// Those of them that show a title in place of their name, with the words each shows.
    private(set) var titledChips: [(range: NSRange, title: String)] = []
    /// The linked files as the last restyle found them, each a chip of its own that shows the file's icon and name.
    public private(set) var links: [(range: NSRange, url: URL)] = []
    /// The provider chips that have a tooltip, with its words, as the last restyle found them.
    private(set) var tippedChips: [(range: NSRange, tip: String)] = []
    /// The tooltips' owners, one a link's path or a chip's tip: AppKit keeps no hold on a tooltip's owner.
    private var chipTips: [NSString] = []
    private var restyling = false

    /// Styles the text now, as each change does.
    public func restyle() {
        guard let storage = textStorage, !hasMarkedText() else { return }
        let base = font ?? tokens.entry
        let selection = selectedRanges
        // The styles are worked out on a copy and given to the text only where they differ, so a keystroke lays out
        // again only the lines whose look it changed.
        let styled = NSTextStorage(string: storage.string)
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: styled, font: base, tokens: tokens)
        // Chips after the grammar, so its colors do not cover them: every provider's known names.
        chipRanges = []
        titledChips = []
        tippedChips = []
        if layoutManager?.delegate == nil { layoutManager?.delegate = self }
        // Links first; no provider's chip stands across one (`UnderlingMentions.chips` keeps them out).
        links = UnderlingLinks.ranges(in: storage.string)
        for chip in UnderlingMentions.chips(in: storage.string, providers: completions) {
            chipRanges.append(chip.range)
            styled.addAttributes([.foregroundColor: chip.gone ? tokens.caution : tokens.atom, .underlingChip: true], range: chip.range)
            if let tip = chip.tip { tippedChips.append((chip.range, tip)) }
            guard chip.titled else { continue }
            titledChips.append((chip.range, chip.title))
            styled.addAttribute(.underlingChipTitle, value: chip.title, range: chip.range)
        }
        // A link shows its file's name after its icon; one whose file is not there now is in the caution tone.
        for link in links {
            chipRanges.append(link.range)
            let name = link.url.lastPathComponent
            titledChips.append((link.range, name))
            let there = FileManager.default.fileExists(atPath: link.url.path)
            styled.addAttributes([.foregroundColor: there ? tokens.atom : tokens.caution, .underlingChip: true,
                                  .underlingChipTitle: name, .underlingLink: link.url], range: link.range)
        }
        UnderlingEntryStyler.give(styled, to: storage)
        chipRanges.sort { $0.location < $1.location }
        restyling = true
        selectedRanges = selection
        restyling = false
        typingAttributes = [.font: base, .foregroundColor: tokens.text]
        showChipTips()
        needsDisplay = true
    }

    /// Each link's whole path as its tooltip, and each provider chip's tip.
    private func showChipTips() {
        guard !links.isEmpty || !tippedChips.isEmpty || !chipTips.isEmpty else { return }
        removeAllToolTips()
        chipTips = []
        guard let manager = layoutManager, let container = textContainer else { return }
        let origin = textContainerOrigin
        for (range, words) in links.map({ ($0.range, $0.url.path) }) + tippedChips.map({ ($0.range, $0.tip) }) {
            let tip = words as NSString
            chipTips.append(tip)
            let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            manager.enumerateEnclosingRects(forGlyphRange: glyphs, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                                            in: container) { rect, _ in
                guard rect.width > 0 else { return }
                self.addToolTip(rect.offsetBy(dx: origin.x, dy: origin.y), owner: tip, userData: nil)
            }
        }
    }

    /// The link that holds a character, where one does.
    func link(at index: Int) -> (range: NSRange, url: URL)? {
        links.first { NSLocationInRange(index, $0.range) }
    }

    /// Links to these files at the caret, as one undo step.
    public func insertLinks(_ urls: [URL]) {
        _ = link(urls, at: selectedRange().location, named: "Insert File")
    }

    /// Links to these files at a place, as one undo step under a name; false where nothing was linked.
    func link(_ urls: [URL], at location: Int, named name: String) -> Bool {
        guard isEditable, !hasMarkedText(), !urls.isEmpty, location <= (string as NSString).length else { return false }
        var done = false
        named(name) { done = apply(UnderlingLinks.insertion(of: urls, at: location, in: string)) }
        return done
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
        if let command = lineCommand(event), perform(command) { return }
        super.keyDown(with: event)
    }

    open override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { closeCompletion() }
        return resigned
    }

    // MARK: Files

    /// Whether files dropped or pasted on the text are linked where they land; set by a host that links files. Where
    /// it is false the text view treats them as its own.
    public var linksFiles = false
    /// A picture pasted with no file behind it, given to the host to keep; it gives back the file it wrote, which is
    /// linked, or nil, and the paste is then the text view's. Nil keeps none.
    public var keepPicture: ((Data) -> URL?)?
    /// Files dragged over the text, and nil when the drag ends however it ends.
    public var onFileDrag: (([URL]?) -> Void)?
    /// Where the files being dragged over the text would be linked, drawn as a caret; nil while none are.
    private(set) var dropIndex: Int? {
        didSet { if dropIndex != oldValue { needsDisplay = true } }
    }

    /// The file URLs a pasteboard holds, if any.
    static func files(on board: NSPasteboard) -> [URL] {
        (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    /// The place a drag at a point would drop at, never inside a chip.
    private func dropPlace(_ sender: NSDraggingInfo) -> Int {
        let at = characterIndexForInsertion(at: convert(sender.draggingLocation, from: nil))
        let place = NSRange(location: min(at, (string as NSString).length), length: 0)
        return Self.whole(place, chips: titledChips.map(\.range), from: place).location
    }

    open override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if Self.mention(on: sender.draggingPasteboard) != nil {
            guard isEditable else { return [] }
            dropIndex = dropPlace(sender)
            return .copy
        }
        let files = Self.files(on: sender.draggingPasteboard)
        if !files.isEmpty { onFileDrag?(files) }
        if linksFiles, isEditable, !files.isEmpty {
            dropIndex = dropPlace(sender)
            return .copy
        }
        return super.draggingEntered(sender)
    }

    open override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if Self.mention(on: sender.draggingPasteboard) != nil {
            guard isEditable else { return [] }
            dropIndex = dropPlace(sender)
            return .copy
        }
        if linksFiles, isEditable, !Self.files(on: sender.draggingPasteboard).isEmpty {
            dropIndex = dropPlace(sender)
            return .copy
        }
        return super.draggingUpdated(sender)
    }

    open override func draggingExited(_ sender: NSDraggingInfo?) {
        dropIndex = nil
        super.draggingExited(sender)
    }

    open override func draggingEnded(_ sender: NSDraggingInfo) {
        dropIndex = nil
        super.draggingEnded(sender)
        onFileDrag?(nil)
    }

    open override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        dropIndex = nil
        super.concludeDragOperation(sender)
    }

    open override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let mention = Self.mention(on: sender.draggingPasteboard) {
            let at = dropIndex ?? dropPlace(sender)
            dropIndex = nil
            return dropMention(mention, at: at)
        }
        let files = Self.files(on: sender.draggingPasteboard)
        if linksFiles, !files.isEmpty {
            let at = dropIndex ?? dropPlace(sender)
            dropIndex = nil
            return drop(files, at: at)
        }
        return super.performDragOperation(sender)
    }

    /// Files dropped at a place: linked there as one step named Drop, where the host links files; false otherwise,
    /// and the drop is the text view's.
    func drop(_ urls: [URL], at location: Int) -> Bool {
        guard linksFiles else { return false }
        return link(urls, at: location, named: "Drop")
    }

    /// The mention a pasteboard holds under the mention type, if any.
    static func mention(on board: NSPasteboard) -> String? {
        board.string(forType: UnderlingMentions.pasteboardType).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The drag types the entry takes: the mention's beside the text view's own.
    open override var acceptableDragTypes: [NSPasteboard.PasteboardType] {
        [UnderlingMentions.pasteboardType] + super.acceptableDragTypes
    }

    /// A mention dropped at a place, kept out of any chip, spaced as a token, as one step named Drop.
    func dropMention(_ mention: String, at location: Int) -> Bool {
        let place = NSRange(location: min(location, (string as NSString).length), length: 0)
        return insertMention(mention, at: Self.whole(place, chips: titledChips.map(\.range), from: place).location, named: "Drop")
    }

    /// A mention at the caret, as one step named Insert Mention.
    public func insertMention(_ mention: String) {
        _ = insertMention(mention, at: selectedRange().location, named: "Insert Mention")
    }

    /// A mention at a place, as one undo step under a name; false where nothing was put in.
    func insertMention(_ mention: String, at location: Int, named name: String) -> Bool {
        guard isEditable, !hasMarkedText(), !mention.isEmpty, location <= (string as NSString).length else { return false }
        var done = false
        named(name) { done = apply(UnderlingMentions.insertion(of: mention, at: location, in: string)) }
        return done
    }

    open override func paste(_ sender: Any?) {
        let board = UnderlingTextMenu.pasteboard
        // The entry's own text, its links whole, before the files a pasteboard of it might also hold.
        if isEditable, !hasMarkedText(), let text = board.string(forType: UnderlingLinks.pasteboardType) {
            let range = selectedRange()
            named("Paste") {
                _ = apply(.init(range: range, replacement: text, caret: range.location + (text as NSString).length))
            }
            return
        }
        // Files are linked at the caret, and a picture with no file behind it is kept by the host and linked.
        if linksFiles, isEditable, !hasMarkedText() {
            let files = Self.files(on: board)
            if !files.isEmpty, link(files, at: selectedRange().location, named: "Paste") { return }
            if files.isEmpty, let keepPicture, let data = board.data(forType: .png) ?? board.data(forType: .tiff),
               let kept = keepPicture(data), link([kept], at: selectedRange().location, named: "Paste") { return }
        }
        super.paste(sender)
    }

    /// A selection goes to a pasteboard as plain text with each link its path, and as the entry's own text, so a
    /// paste here gives the links back and a paste anywhere else gives the paths.
    open override func writeSelection(to board: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        let range = selectedRange()
        guard range.length > 0 else { return false }
        let selected = (string as NSString).substring(with: range)
        board.declareTypes([.string, UnderlingLinks.pasteboardType], owner: nil)
        board.setString(UnderlingLinks.plain(selected), forType: .string)
        board.setString(selected, forType: UnderlingLinks.pasteboardType)
        return true
    }

    open override var writablePasteboardTypes: [NSPasteboard.PasteboardType] {
        [.string, UnderlingLinks.pasteboardType]
    }

    open override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        [UnderlingLinks.pasteboardType] + super.readablePasteboardTypes
    }

    /// A drag of the entry's own text dropped in it keeps its links.
    open override func readSelection(from board: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard type == UnderlingLinks.pasteboardType, let text = board.string(forType: type) else {
            return super.readSelection(from: board, type: type)
        }
        let range = selectedRange()
        _ = apply(.init(range: range, replacement: text, caret: range.location + (text as NSString).length))
        return true
    }

    /// Copy and Cut go to the pasteboard Edit's variants use: the general one, a private one in tests.
    open override func copy(_ sender: Any?) {
        _ = writeSelection(to: UnderlingTextMenu.pasteboard, types: writablePasteboardTypes)
    }

    open override func cut(_ sender: Any?) {
        let range = selectedRange()
        guard isEditable, !hasMarkedText(), range.length > 0,
              writeSelection(to: UnderlingTextMenu.pasteboard, types: writablePasteboardTypes) else { return }
        named("Cut") { _ = apply(.init(range: range, replacement: "", caret: range.location)) }
    }

    // MARK: Edit's variants, named undo and the context menu

    /// Edit ▸ Copy as Plain Text.
    @objc public func copyAsPlainText(_ sender: Any?) {
        let range = selectedRange()
        guard range.length > 0 else { return }
        let board = UnderlingTextMenu.pasteboard
        board.clearContents()
        board.setString(UnderlingLinks.plain((string as NSString).substring(with: range)), forType: .string)
    }

    /// Edit ▸ Paste as Quote: the pasteboard's text with each line quoted, never its files.
    @objc public func pasteAsQuote(_ sender: Any?) {
        guard isEditable, !hasMarkedText(), let edit = pasteEdit(quoting: true) else { return }
        named("Paste as Quote") { _ = apply(edit) }
    }

    /// Edit ▸ Paste as Plain Text: the pasteboard's text alone, never its files.
    open override func pasteAsPlainText(_ sender: Any?) {
        guard isEditable, !hasMarkedText(), let edit = pasteEdit(quoting: false) else { return }
        named("Paste") { _ = apply(edit) }
    }

    /// A change as its own undo step under its own name, where the entry keeps an undo of its own. Typing, Paste,
    /// Cut, Delete and Drag are the text view's names already. A command that changes nothing names nothing, so the
    /// step before it keeps its own name.
    func named(_ name: String, _ change: () -> Void) {
        breakUndoCoalescing()
        let before = string
        change()
        if allowsUndo, string != before { undoManager?.setActionName(name) }
        breakUndoCoalescing()
    }

    /// Tug's context menu.
    open override func menu(for event: NSEvent) -> NSMenu? {
        underlingContextMenu(for: event, extra: nil) { [weak self] range, guess in
            self?.named("Correct Spelling") {
                _ = self?.apply(.init(range: range, replacement: guess,
                                      selection: NSRange(location: range.location + (guess as NSString).length, length: 0)))
            }
        }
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

    /// Forward Delete just before a chip removes the whole chip, as one undo step.
    open override func deleteForward(_ sender: Any?) {
        let caret = selectedRange()
        if caret.length == 0, !hasMarkedText(), let chip = chipRanges.first(where: { $0.location == caret.location }) {
            _ = apply(UnderlingEntryEditing.Edit(range: chip, replacement: "", caret: chip.location))
            return
        }
        super.deleteForward(sender)
    }

    /// A double-click on a chip selects it whole.
    open override func selectionRange(forProposedRange proposed: NSRange, granularity: NSSelectionGranularity) -> NSRange {
        if granularity == .selectByWord,
           let chip = chipRanges.first(where: { NSLocationInRange(proposed.location, $0) && NSMaxRange(proposed) <= NSMaxRange($0) }) {
            return chip
        }
        return super.selectionRange(forProposedRange: proposed, granularity: granularity)
    }

    // MARK: Undo

    /// Edit ▸ Undo and Redo reach the entry's own undo manager, which its delegate gives it, while it keeps one; where
    /// it keeps none the actions go on up the chain to the window's.
    @objc open func undo(_ sender: Any?) { undoManager?.undo() }
    @objc open func redo(_ sender: Any?) { undoManager?.redo() }

    open override func responds(to selector: Selector!) -> Bool {
        if selector == #selector(undo(_:)) || selector == #selector(redo(_:)) { return allowsUndo }
        return super.responds(to: selector)
    }

    // MARK: Completion

    /// The keys the list takes while it is open: Up and Down move the highlight, Return and Tab accept, Escape closes
    /// it. Any other key, or any key while it is closed, is the text view's.
    public func completionHandles(_ event: NSEvent) -> Bool {
        completion.handles(event)
    }

    /// The token at the caret and the provider whose trigger begins it, where there is one.
    func tokenAtCaret() -> (provider: UnderlingCompletionProvider, range: NSRange, query: String)? {
        let selection = selectedRange()
        for provider in completions {
            if selection.length == 0, let found = provider.token(in: string, caret: selection.location) {
                return (provider, found.range, found.query)
            }
            if let found = UnderlingCompletion.query(in: string, selection: selection, trigger: provider.trigger, names: provider.isNameCharacter) {
                return (provider, found.range, found.query)
            }
        }
        return nil
    }

    /// Opens, updates or closes the list for the token at the caret.
    private func updateCompletion() {
        guard !completions.isEmpty, window != nil, !hasMarkedText(), let found = tokenAtCaret() else {
            asked = nil
            completion.update(nil)
            return
        }
        // A keystroke both changes the text and moves the caret; the provider is asked once for the token it leaves.
        let ask = Asked(provider: ObjectIdentifier(found.provider), range: found.range, query: found.query)
        let items: [UnderlingCompletionItem]
        if let asked, asked.ask == ask {
            items = asked.items
        } else {
            items = found.provider.ranked(for: found.query) ?? UnderlingCompletion.rank(found.provider.items(), query: found.query)
            asked = (ask, items)
        }
        completion.update((found.range, items, found.provider))
    }

    /// What a provider was last asked for and what it gave, kept until the token, the query or the provider's items
    /// change.
    private struct Asked: Equatable {
        let provider: ObjectIdentifier
        let range: NSRange
        let query: String
    }
    private var asked: (ask: Asked, items: [UnderlingCompletionItem])?

    /// Takes the list down.
    func closeCompletion() { completion.close() }

    /// Whether the list is showing, for tests and hosts.
    public var isCompleting: Bool { completion.isShowing }

    /// The items the list offers, in the order shown, for tests.
    var completionItems: [UnderlingCompletionItem] { completion.state?.items ?? [] }

    /// Return on a list item starts the next, or ends the list on an empty one; in a quote it carries the `>`.
    open override func insertNewline(_ sender: Any?) {
        if !apply(edit { UnderlingEntryEditing.returned(in: string, caret: $0) }) { super.insertNewline(sender) }
    }

    /// Tab at a caret on a list item nests it one level in; elsewhere it is the editors' shared Tab: the touched lines
    /// indented when lines are selected, a tab or spaces to the next stop at a caret.
    open override func insertTab(_ sender: Any?) {
        guard isEditable, !hasMarkedText() else { return super.insertTab(sender) }
        if apply(edit { UnderlingEntryEditing.tabbed(in: string, caret: $0, out: false) }) { return }
        _ = apply(UnderlingLineEditing.tabbed(in: string, selection: selectedRange(), tabs: tabs))
    }

    /// Shift-Tab at a caret on a list item brings it one level out; elsewhere the touched lines are outdented.
    open override func insertBacktab(_ sender: Any?) {
        guard isEditable, !hasMarkedText() else { return super.insertBacktab(sender) }
        if apply(edit { UnderlingEntryEditing.tabbed(in: string, caret: $0, out: true) }) { return }
        _ = apply(UnderlingLineEditing.outdented(in: string, selection: selectedRange(), tabs: tabs))
    }

    // MARK: The line keys

    /// How Tab indents here: soft or hard, and a stop's width. The host sets it from its settings.
    public var tabs = UnderlingLineEditing.Tabs()

    /// The line command an event's key names, as in the Script but for ⌥↑ and ⌥↓, which a prompt keeps for its
    /// history, as Tug's prompt does: moving a line has no chord here.
    func lineCommand(_ event: NSEvent) -> UnderlingLineEditing.Command? {
        guard event.type == .keyDown, let key = event.charactersIgnoringModifiers else { return nil }
        let flags = event.modifierFlags
        let command = UnderlingLineEditing.command(key: key, command: flags.contains(.command), option: flags.contains(.option),
                                                  shift: flags.contains(.shift), control: flags.contains(.control))
        return command?.moves == true ? nil : command
    }

    /// ⌘[, ⌘] and ⇧⌘K come as key equivalents first; they are the entry's while it has the keys.
    open override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, let command = lineCommand(event), perform(command) { return true }
        // ⌘E is Use Selection for Find while the entry has the keys, whatever else the menu bar gives it.
        if window?.firstResponder === self, UnderlingFindCommand.isUseSelection(event) {
            if finder.validate(.useSelection) { finder.perform(.useSelection) } else { NSSound.beep() }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    // MARK: Find

    /// The find bar over the entry's text and what it does.
    public private(set) lazy var finder = UnderlingFinder(textView: self)

    /// One of Edit ▸ Find's seven, named by the menu item.
    @objc public func performFindCommand(_ sender: Any?) {
        guard let command = UnderlingFindCommand.of(sender) else { return }
        finder.perform(command)
    }

    /// Does a line command on the whole lines the selection touches, so a chip on them goes whole with its line; false
    /// leaves the key to the text view, as where nothing is editable.
    @discardableResult
    public func perform(_ command: UnderlingLineEditing.Command) -> Bool {
        guard isEditable, !hasMarkedText() else { return false }
        named(command.title) { _ = apply(UnderlingLineEditing.edit(command, in: string, selection: selectedRange(), tabs: tabs)) }
        return true
    }

    // MARK: The Text menu

    /// One of the Text menu's twelve, named by the menu item, as one undo step.
    @objc public func performTextCommand(_ sender: Any?) {
        guard isEditable, !hasMarkedText(), let command = UnderlingTextMenu.textCommand(of: sender) else { return }
        named(command.title) { _ = apply(textCommandEdit(command, keep: links.map(\.range))) }
    }

    /// A line command from the Text menu. Moving a line is the menu's alone here: its keys, ⌥↑ and ⌥↓, are the
    /// history's, so the item is disabled while a key is being matched against the menu and the key goes on to the
    /// entry.
    @objc public func performLineCommand(_ sender: Any?) {
        guard let command = UnderlingTextMenu.lineCommand(of: sender) else { return }
        perform(command)
    }

    open override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(undo(_:)) {
            item.title = undoManager?.undoMenuItemTitle ?? "Undo"
            return undoManager?.canUndo == true
        }
        if item.action == #selector(redo(_:)) {
            item.title = undoManager?.redoMenuItemTitle ?? "Redo"
            return undoManager?.canRedo == true
        }
        if item.action == UnderlingTextMenu.lineAction, UnderlingTextMenu.lineCommand(of: item)?.moves == true,
           NSApp.currentEvent?.type == .keyDown {
            return false
        }
        if let enabled = UnderlingTextMenu.validate(item, in: self) { return enabled }
        if item.action == UnderlingFindCommand.action {
            return UnderlingFindCommand.of(item).map(finder.validate) ?? false
        }
        return super.validateMenuItem(item)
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
        let changes = edit.range.length > 0 || !edit.replacement.isEmpty
        if changes, shouldChangeText(in: edit.range, replacementString: edit.replacement) {
            replaceCharacters(in: edit.range, with: edit.replacement)
            didChangeText()
        }
        setSelectedRange(edit.selection)
        scrollRangeToVisible(selectedRange())
        return true
    }

    open override func draw(_ dirtyRect: NSRect) {
        drawChips(faces: false)
        super.draw(dirtyRect)
        drawChips(faces: true)
        drawDropCaret()
        guard string.isEmpty, !hasMarkedText(), let font else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0),
                             y: textContainerInset.height)
        placeholder.draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.placeholderTextColor])
    }
}

extension UnderlingEntryTextView {
    /// A one-point caret where dragged files would be linked, in the text's color.
    fileprivate func drawDropCaret() {
        guard let dropIndex, let window else { return }
        let screen = firstRect(forCharacterRange: NSRange(location: dropIndex, length: 0), actualRange: nil)
        guard !screen.isEmpty || screen.height > 0 else { return }
        let local = convert(window.convertFromScreen(screen), from: nil)
        tokens.text.setFill()
        NSRect(x: local.minX.rounded(.down), y: local.minY, width: 1, height: local.height).fill()
    }

    /// A rounded fill behind each chip's glyphs, drawn before the text so it shows under them, and then, with `faces`,
    /// each titled chip's icon and title, drawn after the text so a selection's highlight never covers them.
    private func drawChips(faces: Bool) {
        guard !chipRanges.isEmpty, let manager = layoutManager, let container = textContainer else { return }
        let origin = textContainerOrigin
        tokens.atomBackground.setFill()
        for range in chipRanges where NSMaxRange(range) <= (string as NSString).length {
            let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            let title = titledChips.first { $0.range == range }?.title
            manager.enumerateEnclosingRects(forGlyphRange: glyphs, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                                            in: container) { rect, _ in
                let box = rect.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: -1, dy: 0)
                guard faces else { return NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill() }
                guard let title, rect.width > 0 else { return }
                let font = self.textStorage?.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont ?? self.font ?? self.tokens.entry
                let ink = self.textStorage?.attribute(.foregroundColor, at: range.location, effectiveRange: nil) as? NSColor ?? self.tokens.atom
                let words = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: ink])
                let size = words.size()
                var x = box.minX + 1
                // A link's file icon before its name.
                if let url = self.textStorage?.attribute(.underlingLink, at: range.location, effectiveRange: nil) as? URL {
                    let side = UnderlingEntryTextView.iconSide(font)
                    let icon = NSWorkspace.shared.icon(forFile: url.path)
                    icon.draw(in: NSRect(x: x, y: box.midY - side / 2, width: side, height: side), from: .zero,
                              operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                    x += side + 1
                }
                words.draw(at: NSPoint(x: x, y: box.midY - size.height / 2))
            }
        }
    }
}

/// A chip that shows a title lays out as one glyph as wide as the title, with the name's own characters given none,
/// so the text stays the name and the line shows the words.
extension UnderlingEntryTextView: NSLayoutManagerDelegate {
    /// The title a character's chip shows, and whether the character is the chip's first.
    private func chipTitle(at index: Int) -> (title: String, first: Bool)? {
        // A plain character answers at once: the longest run is looked for only inside a chip, or every glyph of the
        // text would walk the text's runs, and a keystroke in a long prompt would cost its length squared.
        guard let storage = textStorage, index < storage.length,
              storage.attribute(.underlingChipTitle, at: index, effectiveRange: nil) != nil else { return nil }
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
        var width = (chip.title as NSString).size(withAttributes: [.font: font]).width + 2
        if textStorage?.attribute(.underlingLink, at: charIndex, effectiveRange: nil) != nil {
            width += Self.iconSide(font) + 1
        }
        return NSRect(x: glyphPosition.x, y: proposedRect.minY, width: ceil(width), height: proposedRect.height)
    }

    /// How big a link's icon is drawn: the line's type size.
    static func iconSide(_ font: NSFont) -> CGFloat { ceil(font.pointSize) }

    /// No line breaks inside a chip, a link's or any other, so a chip is never split across two rows.
    public func layoutManager(_ layoutManager: NSLayoutManager, shouldBreakLineByWordBeforeCharacterAt charIndex: Int) -> Bool {
        !chipRanges.contains { charIndex > $0.location && charIndex < NSMaxRange($0) }
    }

    public func layoutManager(_ layoutManager: NSLayoutManager, shouldBreakLineByHyphenatingBeforeCharacterAt charIndex: Int) -> Bool {
        !chipRanges.contains { charIndex > $0.location && charIndex < NSMaxRange($0) }
    }
}

extension NSAttributedString.Key {
    /// Marks a run of the entry's text that is a chip: a trigger and a name its completion knows.
    public static let underlingChip = NSAttributedString.Key("UnderlingChip")
    /// On a chip that shows a title in place of its name: the words it shows, trigger and all.
    public static let underlingChipTitle = NSAttributedString.Key("UnderlingChipTitle")
    /// On a link: the file it links.
    public static let underlingLink = NSAttributedString.Key("UnderlingLink")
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
    /// The attachments standing on the entry, a tile each on a strip under the text.
    let strip: UnderlingAttachmentStripView
    public private(set) var attachments = UnderlingAttachmentList()
    /// What the host takes, and as what: a file's attachment, or nil to refuse it. Nil takes no files at all.
    public var accepting: ((URL) async -> Attachment?)?
    /// The attachments changed: one was added or taken off.
    public var onAttachments: (() -> Void)?
    /// The host's word for an attachment's role, under its tile's name.
    public var role: ((Attachment) -> String?)? {
        get { strip.role }
        set { strip.role = newValue }
    }
    /// What the host says of a file it refused, on the refused file's tile, where the text does not link files.
    public var refusal: ((URL) -> String)?
    /// What the host says it would do with files dragged over it, on the drop target.
    public var offer: (([URL]) -> String)?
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
        strip = UnderlingAttachmentStripView(tokens: tokens)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        textView.tokens = tokens
        // A text view comes with a face of its own, so the entry's is given outright.
        textView.font = tokens.entry
        // The caret in the text's color, not the accent.
        textView.insertionPointColor = tokens.text
        textView.isRichText = false
        textView.usesRuler = false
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
        addSubview(scrollView)
        addSubview(strip)
        height = scrollView.heightAnchor.constraint(equalToConstant: restingHeight)
        height.priority = .init(750)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            strip.topAnchor.constraint(equalTo: scrollView.bottomAnchor),
            strip.leadingAnchor.constraint(equalTo: leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: trailingAnchor),
            strip.bottomAnchor.constraint(equalTo: bottomAnchor),
            height,
        ])
        strip.onRemove = { [weak self] id in self?.removeAttachment(id) }
        strip.onLinkInstead = { [weak self] url in self?.textView.insertLinks([url]) }
        strip.onChange = { [weak self] in self?.needsLayout = true }
        // Files dragged over the text show the strip as a drop target too, for the text view takes the drag itself.
        textView.onFileDrag = { [weak self] urls in self?.showDropTarget(urls) }
        textView.finder.onBarChange = { [weak self] in self?.fit() }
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

    /// Line numbers down the entry's left: the Script's ruler, with its gestures. Off until the host turns them on.
    public var showsLineNumbers = false {
        didSet { if showsLineNumbers != oldValue { showLineNumbers() } }
    }

    /// The ruler, made the first time the numbers are shown.
    private(set) var ruler: UnderlingLineRuler?

    private func showLineNumbers() {
        if showsLineNumbers, ruler == nil {
            let view = textView
            let made = UnderlingLineRuler(textView: view, tokens: { [unowned view] in view.tokens })
            made.scrollView = scrollView
            scrollView.verticalRulerView = made
            scrollView.hasVerticalRuler = true
            ruler = made
        }
        scrollView.rulersVisible = showsLineNumbers
        // The text is narrower or wider by the ruler, so it may wrap to another height.
        scrollView.tile()
        fit()
    }

    @objc private func textChanged() { fit() }

    /// Gives the entry new type and color: its face and size change, and what is typed is styled again.
    public func use(_ tokens: UnderlingTokens) {
        textView.tokens = tokens
        textView.font = tokens.entry
        textView.insertionPointColor = tokens.text
        textView.restyle()
        strip.show(attachments.items, tokens: tokens)
        fit()
    }

    /// A mention put in at the caret, spaced as a token, as one undo step.
    public func insertMention(_ mention: String) {
        textView.insertMention(mention)
    }

    // MARK: Attachments

    /// Offers files to the host, each in turn: each stands as a tile being read until the host answers, then as its
    /// attachment's tile; a file the host refuses is linked at the caret where the text links files, and elsewhere
    /// stands as a refusal that says why. Either way it never joins the attachments.
    public func attach(_ urls: [URL]) {
        guard let accepting else { return }
        let pending = urls.map { (url: $0, token: strip.addPending($0)) }
        Task { @MainActor [weak self] in
            for (url, token) in pending {
                let attachment = await accepting(url)
                guard let self else { return }
                if let attachment {
                    self.strip.resolve(token)
                    self.add(attachment)
                } else if self.textView.linksFiles {
                    self.strip.resolve(token)
                    self.textView.insertLinks([url])
                } else {
                    self.strip.refuse(token, words: self.refusal?(url) ?? "\(url.lastPathComponent) can’t be attached.")
                }
            }
        }
    }

    /// Shows the strip as a drop target saying what the host would do with these files, or hides it.
    public func showDropTarget(_ urls: [URL]?) {
        strip.showDropTarget(urls.map { offer?($0) ?? "" })
    }

    /// Lights the drop target while the pointer is over the strip itself.
    public func lightDropTarget(_ lit: Bool) {
        strip.lightDropTarget(lit)
    }

    /// Whether a point in the window's coordinates is over the strip, for a host routing a drag.
    public func strip(contains point: NSPoint) -> Bool {
        !strip.isHidden && strip.bounds.contains(strip.convert(point, from: nil)) && strip.frame.height > 0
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
        strip.show(attachments.items, tokens: textView.tokens)
        needsLayout = true
        onAttachments?()
    }

    /// Fits the entry to its text.
    public func fit() {
        guard let height, let manager = textView.layoutManager, let container = textView.textContainer else { return }
        manager.ensureLayout(for: container)
        // The find bar stands in the scroll view above the text, so the entry grows by its height while it shows.
        let bar = textView.finder.barHeight
        let content = ceil(manager.usedRect(for: container).height) + 2 * padding + bar
        let limit = (hostHeight > 0 ? (hostHeight * limitShare).rounded(.down) : restingHeight) + bar
        let sized = UnderlingEntrySizing.height(content: content, rest: restingHeight + bar, limit: limit)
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
    /// entry lands in it. The room is inside the clip view's insets, which hold the line numbers where they show.
    private func fillEntry() {
        let size = scrollView.contentSize, insets = scrollView.contentView.contentInsets
        let room = NSSize(width: size.width - insets.left - insets.right, height: size.height - insets.top - insets.bottom)
        textView.minSize = NSSize(width: 0, height: room.height)
        if textView.frame.height < room.height || textView.frame.width != room.width {
            textView.setFrameSize(NSSize(width: room.width, height: max(textView.frame.height, room.height)))
        }
    }
}

extension UnderlingEntryTextView: UnderlingFindable {
    /// A find's edit as one undo step of the entry's own, where it keeps one, named for the command.
    func applyFound(_ edit: UnderlingLineEditing.Edit, named name: String) {
        guard isEditable, !hasMarkedText() else { return }
        named(name) { _ = apply(edit) }
    }
}
