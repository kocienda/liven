// A reply drawn as markdown: one view per block, stacked, rebuilt as the text grows at most once a frame and only
// where a block's content changed.
import AppKit

public final class UnderlingMarkdownView: NSView {
    public var tokens: UnderlingTokens {
        didSet { rebuildAll() }
    }

    /// The markdown drawn, or about to be.
    public private(set) var text = ""
    /// A link chip (`UnderlingLinks.scheme`) was clicked: the file it links.
    public var onOpenLink: ((URL) -> Void)?
    /// A link chip's Insert into Prompt was chosen: the file it links.
    public var onInsertLink: ((URL) -> Void)?
    /// A mention chip (`UnderlingMentions.scheme`) was clicked, or its Insert into Prompt chosen: the mention as written.
    public var onOpenMention: ((String) -> Void)?
    public var onInsertMention: ((String) -> Void)?
    /// The blocks drawn, and the view drawing each.
    private(set) var blocks: [MarkdownBlock] = []
    private(set) var blockViews: [NSView] = []

    private let stack = NSStackView()
    private var gate = FrameGate()
    private var scheduled = false

    public init(tokens: UnderlingTokens = .standard) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = tokens.blockGap
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var isFlipped: Bool { true }

    /// Gives the view its markdown. A text that grows many times a frame is drawn once that frame.
    public func setText(_ text: String) {
        guard text != self.text else { return }
        self.text = text
        guard !scheduled else { return }
        scheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + gate.delay(at: Date())) { [weak self] in
            self?.flush()
        }
    }

    /// Draws the text given now, rather than at the next frame.
    public func flush() {
        scheduled = false
        gate.ran(at: Date())
        let new = UnderlingMarkdown.blocks(text)
        for index in UnderlingMarkdown.changed(from: blocks, to: new) {
            let view = makeView(new[index])
            if index < blockViews.count {
                let old = blockViews[index]
                stack.insertArrangedSubview(view, at: index)
                old.removeFromSuperview()
                blockViews[index] = view
            } else {
                stack.addArrangedSubview(view)
                blockViews.append(view)
            }
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        while blockViews.count > new.count {
            blockViews.removeLast().removeFromSuperview()
        }
        blocks = new
    }

    private func rebuildAll() {
        stack.spacing = tokens.blockGap
        blockViews.forEach { $0.removeFromSuperview() }
        blockViews = []
        blocks = []
        flush()
    }

    private func makeView(_ block: MarkdownBlock) -> NSView {
        switch block.kind {
        case .paragraph, .heading, .list:
            return linked(UnderlingLabel(UnderlingMarkdownStyle.attributed(block, tokens: tokens)))
        case .quote:
            let quote = QuoteView(UnderlingMarkdownStyle.attributed(block, tokens: tokens), tokens: tokens)
            _ = linked(quote.label)
            return quote
        case .rule:
            let rule = NSBox()
            rule.boxType = .separator
            rule.translatesAutoresizingMaskIntoConstraints = false
            return rule
        case .table:
            return TableBlockView(UnderlingMarkdown.table(block), tokens: tokens)
        case .code(let language):
            return CodeBlockView(UnderlingMarkdown.code(block), language: language, tokens: tokens)
        }
    }

    /// A label whose link chips reach this view's hooks.
    private func linked(_ label: UnderlingLabel) -> UnderlingLabel {
        label.onLink = { [weak self] in self?.onOpenLink?($0) }
        label.onInsertLink = { [weak self] in self?.onInsertLink?($0) }
        label.onMention = { [weak self] in self?.onOpenMention?($0) }
        label.onInsertMention = { [weak self] in self?.onInsertMention?($0) }
        return label
    }
}

/// Words that wrap to their width and can be selected, with links that open.
final class UnderlingLabel: NSTextField {
    /// A link chip was clicked, or its Insert into Prompt chosen: the file it links.
    var onLink: ((URL) -> Void)?
    var onInsertLink: ((URL) -> Void)?
    /// A mention chip was clicked, or its Insert into Prompt chosen: the mention as written.
    var onMention: ((String) -> Void)?
    var onInsertMention: ((String) -> Void)?

    init(_ text: NSAttributedString) {
        super.init(frame: .zero)
        isEditable = false
        isSelectable = true
        isBordered = false
        drawsBackground = false
        allowsEditingTextAttributes = true
        usesSingleLineMode = false
        maximumNumberOfLines = 0
        lineBreakMode = .byWordWrapping
        cell?.wraps = true
        cell?.isScrollable = false
        attributedStringValue = text
        translatesAutoresizingMaskIntoConstraints = false
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentHuggingPriority(.defaultLow, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layout() {
        super.layout()
        if preferredMaxLayoutWidth != bounds.width {
            preferredMaxLayoutWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
    }
}

// A click on a link reaches the field editor, which asks its delegate, the label, before opening it through
// NSWorkspace: a link chip is the host's to open, and its menu is what can be done with the file and nothing else,
// since AppKit's own link items would open or copy the chip's private `underling-link:` address.
extension UnderlingLabel: NSTextViewDelegate {
    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        if let mention = Self.mention(of: link) {
            onMention?(mention.written)
            return true
        }
        guard let file = Self.file(of: link) else { return false }
        onLink?(file)
        return true
    }

    func textView(_ view: NSTextView, menu: NSMenu, for event: NSEvent, at charIndex: Int) -> NSMenu? {
        guard let storage = view.textStorage, charIndex < storage.length else { return menu }
        let link = storage.attribute(.link, at: charIndex, effectiveRange: nil) as Any
        if let mention = Self.mention(of: link) {
            let chip = NSMenu()
            let insert = onInsertMention
            chip.addItem(UnderlingClosureMenuItem("Insert into Prompt") { insert?(mention.written) })
            return chip
        }
        guard let file = Self.file(of: link) else { return menu }
        let chip = NSMenu()
        for item in Self.linkItems(for: file, insert: onInsertLink) { chip.addItem(item) }
        return chip
    }

    /// The file a link chip's link names; nil for any other link.
    static func file(of link: Any) -> URL? {
        let url = (link as? URL) ?? (link as? String).flatMap(URL.init(string:))
        return url.flatMap(UnderlingLinks.url(fromLink:))
    }

    /// The mention a mention chip's link writes; nil for any other link.
    static func mention(of link: Any) -> (written: String, gone: Bool)? {
        let url = (link as? URL) ?? (link as? String).flatMap(URL.init(string:))
        return url.flatMap(UnderlingMentions.written(fromLink:))
    }

    /// Show in Finder, Copy Path and Insert into Prompt, each for one file.
    static func linkItems(for file: URL, insert: ((URL) -> Void)?) -> [NSMenuItem] {
        [
            UnderlingClosureMenuItem("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) },
            UnderlingClosureMenuItem("Copy Path") {
                let board = UnderlingTextMenu.pasteboard
                board.clearContents()
                board.setString(file.path, forType: .string)
            },
            UnderlingClosureMenuItem("Insert into Prompt") { insert?(file) },
        ]
    }
}

/// A menu item that runs a closure.
final class UnderlingClosureMenuItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(runClosure), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func runClosure() { run() }
}

/// A quote: its words, muted, beside a rule down its left.
final class QuoteView: NSView {
    private let tokens: UnderlingTokens
    let label: UnderlingLabel

    init(_ text: NSAttributedString, tokens: UnderlingTokens) {
        self.tokens = tokens
        label = UnderlingLabel(text)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: tokens.quoteRule + tokens.quoteInset),
            label.trailingAnchor.constraint(equalTo: trailingAnchor),
            label.topAnchor.constraint(equalTo: topAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draw(_ dirtyRect: NSRect) {
        tokens.rule.setFill()
        NSRect(x: 0, y: 0, width: tokens.quoteRule, height: bounds.height).fill()
    }
}

/// A code fence: a header with its language and Tug's copy icon, over its text in the mono face, in a box.
final class CodeBlockView: NSView {
    let code: String
    private let tokens: UnderlingTokens
    private var copyButton: NSButton!

    init(_ code: String, language: String?, tokens: UnderlingTokens) {
        self.code = code
        self.tokens = tokens
        super.init(frame: .zero)
        copyButton = UnderlingCopyButton(.codeFence, tokens: tokens) { [weak self] in self?.code ?? "" }
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        let name = NSTextField(labelWithString: (language ?? "code").uppercased())
        name.font = tokens.cellLabel
        name.textColor = tokens.muted
        name.translatesAutoresizingMaskIntoConstraints = false
        let body = UnderlingLabel(UnderlingMarkdownStyle.code(code, tokens: tokens))
        body.isSelectable = true
        for view in [name, copyButton, body] as [NSView] { addSubview(view) }
        let pad: CGFloat = 10
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: pad),
            name.centerYAnchor.constraint(equalTo: copyButton.centerYAnchor),
            copyButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -pad / 2),
            copyButton.topAnchor.constraint(equalTo: topAnchor, constant: pad / 2),
            name.trailingAnchor.constraint(lessThanOrEqualTo: copyButton.leadingAnchor, constant: -pad),
            body.leadingAnchor.constraint(equalTo: leadingAnchor, constant: pad),
            body.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -pad),
            body.topAnchor.constraint(equalTo: copyButton.bottomAnchor, constant: pad / 2),
            body.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -pad),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = tokens.codeRadius
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = tokens.codeBackground.cgColor
        }
    }
}

/// A table: its header bold, its columns aligned as the markdown says, a rule under the header.
final class TableBlockView: NSView {
    init(_ table: MarkdownTable, tokens: UnderlingTokens) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let columns = table.columns
        func cells(_ row: [AttributedString], bold: Bool) -> [NSView] {
            (0..<columns).map { column in
                let content = column < row.count ? row[column] : AttributedString()
                let font = bold ? NSFont.systemFont(ofSize: tokens.bodySize, weight: .semibold) : tokens.body
                let label = UnderlingLabel(UnderlingMarkdownStyle.inline(content, font: font, color: tokens.text, tokens: tokens))
                let alignment = column < table.alignments.count ? table.alignments[column] : .leading
                label.alignment = alignment == .center ? .center : alignment == .trailing ? .right : .left
                label.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
                return label
            }
        }
        var rows = [cells(table.header, bold: true)]
        rows += table.rows.map { cells($0, bold: false) }
        let grid = columns > 0 ? NSGridView(views: rows) : NSGridView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.columnSpacing = 16
        grid.rowSpacing = 4
        if grid.numberOfRows > 1 { grid.row(at: 0).bottomPadding = 4 }
        let rule = NSBox()
        rule.boxType = .separator
        rule.translatesAutoresizingMaskIntoConstraints = false
        addSubview(grid)
        addSubview(rule)
        let headerBottom = grid.numberOfRows > 0 && columns > 0 ? grid.cell(atColumnIndex: 0, rowIndex: 0).contentView : nil
        var constraints = [
            grid.leadingAnchor.constraint(equalTo: leadingAnchor),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            grid.topAnchor.constraint(equalTo: topAnchor),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor),
            rule.leadingAnchor.constraint(equalTo: grid.leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
        ]
        if let headerBottom {
            constraints.append(rule.topAnchor.constraint(equalTo: headerBottom.bottomAnchor, constant: 2))
        } else {
            rule.isHidden = true
            constraints.append(rule.topAnchor.constraint(equalTo: topAnchor))
        }
        NSLayoutConstraint.activate(constraints)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
