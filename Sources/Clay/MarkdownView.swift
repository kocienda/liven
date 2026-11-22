// A reply drawn as markdown: one view per block, stacked, rebuilt as the text grows at most once a frame and only
// where a block's content changed.
import AppKit

public final class ClayMarkdownView: NSView {
    public var tokens: ClayTokens {
        didSet { rebuildAll() }
    }

    /// The markdown drawn, or about to be.
    public private(set) var text = ""
    /// The blocks drawn, and the view drawing each.
    private(set) var blocks: [MarkdownBlock] = []
    private(set) var blockViews: [NSView] = []

    private let stack = NSStackView()
    private var gate = FrameGate()
    private var scheduled = false

    public init(tokens: ClayTokens = .standard) {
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
        let new = ClayMarkdown.blocks(text)
        for index in ClayMarkdown.changed(from: blocks, to: new) {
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
            return ClayLabel(ClayMarkdownStyle.attributed(block, tokens: tokens))
        case .quote:
            return QuoteView(ClayMarkdownStyle.attributed(block, tokens: tokens), tokens: tokens)
        case .rule:
            let rule = NSBox()
            rule.boxType = .separator
            rule.translatesAutoresizingMaskIntoConstraints = false
            return rule
        case .table:
            return TableBlockView(ClayMarkdown.table(block), tokens: tokens)
        case .code(let language):
            return CodeBlockView(ClayMarkdown.code(block), language: language, tokens: tokens)
        }
    }
}

/// Words that wrap to their width and can be selected, with links that open.
final class ClayLabel: NSTextField {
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

/// A quote: its words, muted, beside a rule down its left.
final class QuoteView: NSView {
    private let tokens: ClayTokens

    init(_ text: NSAttributedString, tokens: ClayTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let label = ClayLabel(text)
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

/// A code fence: a header with its language and Copy, over its text in the mono face, in a box.
final class CodeBlockView: NSView {
    let code: String
    private let tokens: ClayTokens
    private let copyButton: NSButton

    init(_ code: String, language: String?, tokens: ClayTokens) {
        self.code = code
        self.tokens = tokens
        copyButton = NSButton(title: "Copy", target: nil, action: nil)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        let name = NSTextField(labelWithString: (language ?? "code").uppercased())
        name.font = tokens.cellLabel
        name.textColor = tokens.muted
        name.translatesAutoresizingMaskIntoConstraints = false
        copyButton.target = self
        copyButton.action = #selector(copyCode)
        copyButton.bezelStyle = .inline
        copyButton.controlSize = .small
        copyButton.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        copyButton.translatesAutoresizingMaskIntoConstraints = false
        let body = ClayLabel(ClayMarkdownStyle.code(code, tokens: tokens))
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

    @objc func copyCode() {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(code, forType: .string)
        copyButton.title = "Copied"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.copyButton.title = "Copy" }
    }
}

/// A table: its header bold, its columns aligned as the markdown says, a rule under the header.
final class TableBlockView: NSView {
    init(_ table: MarkdownTable, tokens: ClayTokens) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let columns = table.columns
        func cells(_ row: [AttributedString], bold: Bool) -> [NSView] {
            (0..<columns).map { column in
                let content = column < row.count ? row[column] : AttributedString()
                let font = bold ? NSFont.systemFont(ofSize: tokens.bodySize, weight: .semibold) : tokens.body
                let label = ClayLabel(ClayMarkdownStyle.inline(content, font: font, colour: tokens.text, tokens: tokens))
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
