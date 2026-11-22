// The prompt entry: one text view that styles its markdown as it is typed and never hides a character of it, with a
// placeholder while it is empty, in a scroll view that grows with what is typed up to a share of the height it is
// given, then scrolls. What its keys do is the host's: it subclasses `ClayEntryTextView` for that.
import AppKit

public enum ClayEntryStyler {
    /// Styles `storage` as the grammar reads it, over a plain base of the body face and text colour.
    public static func apply(_ style: ClayEntryStyle, to storage: NSTextStorage, font: NSFont,
                             tokens: ClayTokens = .standard) {
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: font, .foregroundColor: tokens.text], range: whole)
        let mono = NSFont.monospacedSystemFont(ofSize: font.pointSize * 0.93, weight: .regular)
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
        let order: [ClayEntrySpan.Kind] = [.quote, .heading, .link, .url, .code, .strikethrough, .hardBreak, .rule, .marker]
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
open class ClayEntryTextView: NSTextView {
    public var tokens = ClayTokens.standard
    public var placeholder = "" {
        didSet { needsDisplay = true }
    }

    /// Styles the text now, as each change does.
    public func restyle() {
        guard let storage = textStorage, !hasMarkedText() else { return }
        let base = font ?? tokens.body
        let selection = selectedRanges
        ClayEntryStyler.apply(ClayEntryGrammar.style(storage.string), to: storage, font: base, tokens: tokens)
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

    open override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText(), let font else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0),
                             y: textContainerInset.height)
        placeholder.draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.placeholderTextColor])
    }
}

/// How tall the entry stands: as tall as its text, from its rows at rest up to its limit, then it scrolls.
public enum ClayEntrySizing {
    public static func height(content: CGFloat, rest: CGFloat, limit: CGFloat) -> (height: CGFloat, scrolls: Bool) {
        let top = max(rest, limit)
        return (min(max(content, rest), top), content > top)
    }
}

/// The entry in its scroll view, growing with its text to `limitShare` of the height its host gives it.
public final class ClayEntryView: NSView {
    public let textView: ClayEntryTextView
    public let scrollView = NSScrollView()
    /// The rows it stands at when empty or short.
    public var restingLines = 3 { didSet { fit() } }
    /// The share of `hostHeight` it grows to before it scrolls.
    public var limitShare: CGFloat = 0.5 { didSet { fit() } }
    /// The height it is a share of: the sidebar's. Zero leaves it at its rows at rest.
    public var hostHeight: CGFloat = 0 { didSet { fit() } }
    public var padding: CGFloat = 8

    private var height: NSLayoutConstraint!

    public init(textView: ClayEntryTextView = ClayEntryTextView(), tokens: ClayTokens = .standard) {
        self.textView = textView
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        textView.tokens = tokens
        if textView.font == nil { textView.font = tokens.body }
        textView.isRichText = false
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = .width
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 7, height: padding)
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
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

    /// Fits the entry to its text.
    public func fit() {
        guard let height, let manager = textView.layoutManager, let container = textView.textContainer else { return }
        manager.ensureLayout(for: container)
        let content = manager.usedRect(for: container).height + 2 * padding
        let limit = hostHeight > 0 ? (hostHeight * limitShare).rounded(.down) : restingHeight
        height.constant = ClayEntrySizing.height(content: content, rest: restingHeight, limit: limit).height
        textView.needsDisplay = true
    }
}
