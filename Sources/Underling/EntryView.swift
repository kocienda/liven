// The prompt entry: one text view that styles its markdown as it is typed and never hides a character of it, with a
// placeholder while it is empty, in a scroll view that grows with what is typed up to a share of the height it is
// given, then scrolls. What its keys do is the host's: it subclasses `UnderlingEntryTextView` for that.
import AppKit

public enum UnderlingEntryStyler {
    /// Styles `storage` as the grammar reads it, over a plain base of the body face and text colour.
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
        // Faces first, then colours, so a marker inside a heading keeps the heading's weight and the marker's tone.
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

    /// Styles the text now, as each change does.
    public func restyle() {
        guard let storage = textStorage, !hasMarkedText() else { return }
        let base = font ?? tokens.entry
        let selection = selectedRanges
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: storage, font: base, tokens: tokens)
        selectedRanges = selection
        typingAttributes = [.font: base, .foregroundColor: tokens.text]
    }

    open override func didChangeText() {
        super.didChangeText()
        restyle()
    }

    open override var string: String {
        didSet { restyle() }
    }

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
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText(), let font else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0),
                             y: textContainerInset.height)
        placeholder.draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.placeholderTextColor])
    }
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
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        textView.tokens = tokens
        // A text view comes with a face of its own, so the entry's is given outright.
        textView.font = tokens.entry
        // The caret in the text's colour, not the accent.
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
        addSubview(scrollView)
        height = scrollView.heightAnchor.constraint(equalToConstant: restingHeight)
        height.priority = .init(750)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            height,
        ])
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

    /// Gives the entry new type and colour: its face and size change, and what is typed is styled again.
    public func use(_ tokens: UnderlingTokens) {
        textView.tokens = tokens
        textView.font = tokens.entry
        textView.insertionPointColor = tokens.text
        textView.restyle()
        fit()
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
