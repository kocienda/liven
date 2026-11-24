// A prompt's attachments, drawn: on the entry, a row of chips above the text, each its name, its kind and a button
// that takes it off; in the transcript, a block under the prompt for each, whose header Underling draws and whose
// body, if any, is the host's.
import AppKit

/// The symbol an attachment's chip and header carry.
private func underlingPaperclip(_ tokens: UnderlingTokens) -> NSImageView {
    let view = NSImageView()
    view.image = NSImage(systemSymbolName: "paperclip", accessibilityDescription: "Attachment")?
        .withSymbolConfiguration(.init(pointSize: tokens.stampSize, weight: .regular))
    view.contentTintColor = tokens.muted
    view.setContentHuggingPriority(.required, for: .horizontal)
    view.setContentCompressionResistancePriority(.required, for: .horizontal)
    return view
}

// MARK: - On the entry

/// One attachment standing on the entry: its name and kind on the atom's ground, and a button that takes it off.
final class UnderlingAttachmentChipView: NSView {
    let attachment: Attachment
    private let tokens: UnderlingTokens
    private let label = NSTextField(labelWithString: "")
    private(set) var removeButton: NSButton!
    var onRemove: ((UUID) -> Void)?

    init(_ attachment: Attachment, tokens: UnderlingTokens) {
        self.attachment = attachment
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 5
        label.stringValue = UnderlingAttachmentText.chip(attachment)
        label.font = .systemFont(ofSize: tokens.stampSize)
        label.textColor = tokens.atom
        label.lineBreakMode = .byTruncatingMiddle
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.toolTip = attachment.path
        let clip = underlingPaperclip(tokens)
        clip.contentTintColor = tokens.atom
        let button = NSButton()
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: tokens.stampSize - 2, weight: .semibold))
        button.contentTintColor = tokens.atom
        button.target = self
        button.action = #selector(remove)
        button.setAccessibilityLabel(UnderlingAttachmentText.remove(attachment))
        button.toolTip = UnderlingAttachmentText.remove(attachment)
        removeButton = button
        let row = NSStackView(views: [clip, label, button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 4
        row.edgeInsets = NSEdgeInsets(top: 2, left: 6, bottom: 2, right: 4)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var text: String { label.stringValue }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = tokens.atomBackground.cgColor
    }

    @objc private func remove() { onRemove?(attachment.id) }
}

/// The entry's attachments, a chip each, left to right; it takes no height while there are none.
final class UnderlingAttachmentRowView: NSView {
    private let stack = NSStackView()
    private var tokens: UnderlingTokens
    private var height: NSLayoutConstraint!
    var onRemove: ((UUID) -> Void)?

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 6, left: 10, bottom: 0, right: 10)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setHuggingPriority(.defaultLow, for: .horizontal)
        addSubview(stack)
        height = heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            height,
        ])
        wantsLayer = true
        layer?.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The chips now standing.
    var chips: [UnderlingAttachmentChipView] { stack.arrangedSubviews.compactMap { $0 as? UnderlingAttachmentChipView } }

    func show(_ attachments: [Attachment], tokens: UnderlingTokens) {
        self.tokens = tokens
        guard attachments.map(\.id) != chips.map(\.attachment.id) else { return }
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for attachment in attachments {
            let chip = UnderlingAttachmentChipView(attachment, tokens: tokens)
            chip.onRemove = { [weak self] id in self?.onRemove?(id) }
            stack.addArrangedSubview(chip)
        }
        stack.layoutSubtreeIfNeeded()
        height.constant = attachments.isEmpty ? 0 : stack.fittingSize.height
    }
}

// MARK: - In the transcript

/// An attachment under its prompt: the paperclip, the name and what the host says of it, and a chevron that folds the
/// host's body where there is one. Open at first.
final class UnderlingAttachmentBlockView: NSView {
    let attachment: Attachment
    private let tokens: UnderlingTokens
    private let title = NSTextField(labelWithString: "")
    private var chevron: NSButton!
    let clip = UnderlingFoldClip()
    private(set) var fold = UnderlingFold(open: true)

    init(_ attachment: Attachment, detail: String?, body: NSView?, tokens: UnderlingTokens) {
        self.attachment = attachment
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        title.font = .systemFont(ofSize: tokens.bodySize - 1)
        title.textColor = tokens.text
        title.lineBreakMode = .byTruncatingMiddle
        title.isSelectable = true
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        title.stringValue = UnderlingAttachmentText.header(attachment, detail: detail)
        title.toolTip = attachment.path
        chevron = underlingChevron(tokens, target: self, action: #selector(toggle))
        let paperclip = underlingPaperclip(tokens)
        let header = underlingHeaderRow([paperclip, title, underlingSpacer(), chevron])
        let stack = underlingStack(self, [header, clip])
        NSLayoutConstraint.activate([
            header.widthAnchor.constraint(equalTo: stack.widthAnchor),
            clip.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        if let body {
            clip.setBody(body, inset: underlingBodyInset)
            clip.setOpen(true)
        }
        chevron.isHidden = body == nil
        underlingSetChevron(chevron, open: fold.open, tokens: tokens)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var headerText: String { title.stringValue }
    var hasBody: Bool { clip.body != nil }
    var isOpen: Bool { fold.open }

    @objc func toggle() {
        guard hasBody else { return }
        fold.toggle()
        underlingSetChevron(chevron, open: fold.open, tokens: tokens)
        clip.setOpen(fold.open)
    }
}
