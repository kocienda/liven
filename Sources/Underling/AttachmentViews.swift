// A prompt's attachments, drawn: on the entry, a strip of tiles under the text, each a picture of its file, its name
// and the host's word for its role, with a preview a click opens; in the transcript, the same strip read-only under
// the prompt, and a block for each attachment the host gives a body, whose header Underling draws.
import AppKit
import QuartzCore

/// The symbol an attachment's header carries.
private func underlingPaperclip(_ tokens: UnderlingTokens) -> NSImageView {
    let view = NSImageView()
    view.image = NSImage(systemSymbolName: "paperclip", accessibilityDescription: "Attachment")?
        .withSymbolConfiguration(.init(pointSize: tokens.stampSize, weight: .regular))
    view.contentTintColor = tokens.muted
    view.setContentHuggingPriority(.required, for: .horizontal)
    view.setContentCompressionResistancePriority(.required, for: .horizontal)
    return view
}

// MARK: - A tile

/// One file on the strip: an attachment, a file being read, or a file the host refused.
final class UnderlingAttachmentTileView: NSView {
    enum State: Equatable {
        case attached(Attachment)
        case pending(URL)
        case refused(URL, String)
    }

    /// The tile's picture's height, and the widths a tile stands between.
    static let pictureHeight: CGFloat = 72
    static let narrowest: CGFloat = 96
    static let widest: CGFloat = 180
    /// The tile's whole height: its picture, its name and its role.
    static let height: CGFloat = pictureHeight + 34

    /// The pending tile a host's answer goes to.
    let token = UUID()
    private(set) var state: State
    let readOnly: Bool
    private let tokens: UnderlingTokens
    var onRemove: ((UnderlingAttachmentTileView) -> Void)?
    var onSelect: ((UnderlingAttachmentTileView) -> Void)?
    var onLinkInstead: ((URL) -> Void)?
    var isSelected = false { didSet { needsDisplay = true } }
    private(set) var removeButton: NSButton!
    private(set) var linkButton: NSButton?
    let nameLabel = NSTextField(labelWithString: "")
    let roleLabel = NSTextField(labelWithString: "")
    private let picture = NSView()
    var hovering = false { didSet { showRemove() } }

    init(_ state: State, role: String?, readOnly: Bool, tokens: UnderlingTokens) {
        self.state = state
        self.readOnly = readOnly
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6
        if case .refused(let url, let words) = state {
            buildRefusal(url, words)
        } else {
            build(role: role)
        }
        showRemove()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var attachment: Attachment? {
        if case .attached(let attachment) = state { return attachment }
        return nil
    }

    var url: URL {
        switch state {
        case .attached(let attachment): return attachment.url
        case .pending(let url), .refused(let url, _): return url
        }
    }

    var isRefused: Bool {
        if case .refused = state { return true }
        return false
    }

    var isPending: Bool {
        if case .pending = state { return true }
        return false
    }

    /// Whether its ✕ shows now: under the pointer on an attachment, always on a refusal, never read-only.
    var showsRemove: Bool { !removeButton.isHidden }

    private func makeRemove() -> NSButton {
        let button = NSButton()
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .regular))
        button.contentTintColor = tokens.muted
        button.target = self
        button.action = #selector(remove)
        let name = url.lastPathComponent
        button.toolTip = "Remove \(name)"
        button.setAccessibilityLabel("Remove \(name)")
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }

    /// The name's width at the tile's type, the tile as wide as it needs between its narrowest and widest, and a name
    /// too long for the widest set smaller, then cut in its middle.
    private func build(role: String?) {
        let name = url.lastPathComponent
        var font = NSFont.systemFont(ofSize: tokens.stampSize)
        var width = (name as NSString).size(withAttributes: [.font: font]).width + 10
        if width > Self.widest {
            font = .systemFont(ofSize: 10)
            width = (name as NSString).size(withAttributes: [.font: font]).width + 10
        }
        width = min(Self.widest, max(Self.narrowest, width))
        nameLabel.stringValue = name
        nameLabel.font = font
        nameLabel.textColor = tokens.text
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.alignment = .center
        nameLabel.toolTip = url.path
        roleLabel.stringValue = role ?? ""
        roleLabel.font = .systemFont(ofSize: 10)
        roleLabel.textColor = tokens.muted
        roleLabel.alignment = .center
        picture.wantsLayer = true
        picture.layer?.cornerRadius = 4
        picture.layer?.masksToBounds = true
        removeButton = makeRemove()
        for view in [picture, nameLabel, roleLabel, removeButton!] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: width),
            heightAnchor.constraint(equalToConstant: Self.height),
            picture.topAnchor.constraint(equalTo: topAnchor),
            picture.leadingAnchor.constraint(equalTo: leadingAnchor),
            picture.trailingAnchor.constraint(equalTo: trailingAnchor),
            picture.heightAnchor.constraint(equalToConstant: Self.pictureHeight),
            nameLabel.topAnchor.constraint(equalTo: picture.bottomAnchor, constant: 3),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            roleLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 1),
            roleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            roleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            removeButton.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
        ])
        switch state {
        case .attached(let attachment):
            fill(for: attachment)
        case .pending(let url):
            pulse(url)
        case .refused:
            break
        }
    }

    /// A refused file: the host's words in the caution tone, Link Instead and the ✕.
    private func buildRefusal(_ url: URL, _ words: String) {
        let text = NSTextField(wrappingLabelWithString: words)
        text.font = .systemFont(ofSize: 10)
        text.textColor = tokens.caution
        text.maximumNumberOfLines = 4
        // Wrapped by word, and cut only on its last line: a truncating break mode would hold it to one line.
        text.lineBreakMode = .byWordWrapping
        text.cell?.truncatesLastVisibleLine = true
        text.preferredMaxLayoutWidth = Self.widest - 6 - 2 - 16
        nameLabel.stringValue = url.lastPathComponent
        let link = NSButton(title: "Link Instead", target: self, action: #selector(linkInstead))
        link.controlSize = .small
        link.bezelStyle = .rounded
        link.font = .systemFont(ofSize: 10)
        linkButton = link
        removeButton = makeRemove()
        for view in [text, link, removeButton!] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.widest),
            heightAnchor.constraint(equalToConstant: Self.height),
            text.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            text.trailingAnchor.constraint(equalTo: removeButton.leadingAnchor, constant: -2),
            link.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            link.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            removeButton.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
        ])
    }

    /// The picture: a thumbnail, a sliver of the take's waveform with its length, or a page of the script's first
    /// words with its count of lines, read off the main thread.
    private func fill(for attachment: Attachment) {
        picture.layer?.backgroundColor = tokens.codeBackground.cgColor
        let caption = NSTextField(labelWithString: "")
        caption.font = .monospacedDigitSystemFont(ofSize: 9, weight: .regular)
        caption.textColor = tokens.muted
        caption.translatesAutoresizingMaskIntoConstraints = false
        let body: NSView
        switch attachment.kind {
        case .image:
            let image = NSImageView()
            image.imageScaling = .scaleProportionallyUpOrDown
            body = image
        case .audio:
            body = UnderlingPeaksView(tokens: tokens)
        case .text, .file:
            let words = NSTextField(wrappingLabelWithString: "")
            words.font = .systemFont(ofSize: 9)
            words.textColor = tokens.text
            words.maximumNumberOfLines = 4
            body = words
        }
        body.translatesAutoresizingMaskIntoConstraints = false
        picture.addSubview(body)
        picture.addSubview(caption)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: picture.topAnchor, constant: 6),
            body.leadingAnchor.constraint(equalTo: picture.leadingAnchor, constant: 6),
            body.trailingAnchor.constraint(equalTo: picture.trailingAnchor, constant: -6),
            body.bottomAnchor.constraint(equalTo: caption.topAnchor, constant: -2),
            caption.trailingAnchor.constraint(equalTo: picture.trailingAnchor, constant: -5),
            caption.bottomAnchor.constraint(equalTo: picture.bottomAnchor, constant: -3),
        ])
        Task.detached { [weak self] in
            let summary = await UnderlingTileSummary.read(attachment)
            let thumbnail = attachment.kind == .image ? Self.thumbnail(attachment.url) : nil
            await MainActor.run { [weak self] in
                guard self != nil else { return }
                caption.stringValue = attachment.kind == .image ? "" : summary.caption ?? ""
                if let image = body as? NSImageView { image.image = thumbnail.map { NSImage(cgImage: $0, size: .zero) } }
                if let peaks = body as? UnderlingPeaksView { peaks.peaks = summary.peaks }
                if let words = body as? NSTextField { words.stringValue = summary.firstWords ?? "" }
            }
        }
    }

    /// A picture's thumbnail, its longer side at most 192 pixels.
    nonisolated static func thumbnail(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 192,
                                        kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// A file being read: its icon, its opacity pulsing until the host answers.
    private func pulse(_ url: URL) {
        let icon = NSImageView(image: NSWorkspace.shared.icon(forFile: url.path))
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.wantsLayer = true
        picture.addSubview(icon)
        NSLayoutConstraint.activate([
            icon.centerXAnchor.constraint(equalTo: picture.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: picture.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 48),
            icon.heightAnchor.constraint(equalToConstant: 48),
        ])
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 1.0
        animation.toValue = 0.4
        animation.duration = 0.8
        animation.autoreverses = true
        animation.repeatCount = .infinity
        icon.layer?.add(animation, forKey: "pulse")
    }

    private func showRemove() {
        guard let removeButton else { return }
        removeButton.isHidden = readOnly || isPending || !(isRefused || hovering)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    override func mouseDown(with event: NSEvent) {
        guard !isRefused, !isPending else { return }
        onSelect?(self)
    }

    /// The tile takes every click but its buttons', so a press on its words or its picture selects it rather than
    /// going to a label inside it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        var view: NSView? = hit
        while let v = view, v !== self {
            if v is NSButton { return v }
            view = v.superview
        }
        return self
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = isRefused ? tokens.caution.withAlphaComponent(0.12).cgColor : NSColor.clear.cgColor
        layer?.borderWidth = isSelected ? 2 : 0
        layer?.borderColor = tokens.accent.cgColor
    }

    @objc func remove() { onRemove?(self) }

    @objc func linkInstead() {
        onLinkInstead?(url)
        onRemove?(self)
    }
}

/// A take's peaks as a row of bars from the middle out.
final class UnderlingPeaksView: NSView {
    var peaks: [Float] = [] { didSet { needsDisplay = true } }
    private let tokens: UnderlingTokens

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draw(_ dirtyRect: NSRect) {
        guard !peaks.isEmpty else { return }
        tokens.wave.setFill()
        let step = bounds.width / CGFloat(peaks.count)
        for (i, peak) in peaks.enumerated() {
            let h = max(1, CGFloat(peak) * bounds.height)
            NSRect(x: CGFloat(i) * step, y: bounds.midY - h / 2, width: max(1, step - 1), height: h).fill()
        }
    }
}

// MARK: - The strip

/// The prompt's attachments as tiles, left to right, scrolling sideways past its width; no height while it holds
/// nothing and no drag is over it. Read-only, in the transcript, it has no ✕, takes no Delete and shows no refusals.
public final class UnderlingAttachmentStripView: NSView {
    public let readOnly: Bool
    private var tokens: UnderlingTokens
    private let scroll = NSScrollView()
    private let stack = NSStackView()
    private let target = UnderlingDropTargetView()
    private var height: NSLayoutConstraint!
    /// The host's word for an attachment's role, under its name.
    public var role: ((Attachment) -> String?)?
    /// An attachment's ✕, or Delete on it selected: its id.
    var onRemove: ((UUID) -> Void)?
    /// A refused file's Link Instead.
    var onLinkInstead: ((URL) -> Void)?
    /// The height or the tiles changed.
    var onChange: (() -> Void)?
    /// How long a refusal stands before it leaves.
    var refusalLife: TimeInterval = 8
    private(set) var selected: UnderlingAttachmentTileView?
    private var popover: NSPopover?

    public init(readOnly: Bool = false, tokens: UnderlingTokens = .standard) {
        self.readOnly = readOnly
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .horizontal
        stack.alignment = .top
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 0, left: readOnly ? 0 : 10, bottom: 0, right: 10)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let document = FlippedStackHolder()
        document.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)
        scroll.documentView = document
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        target.translatesAutoresizingMaskIntoConstraints = false
        target.isHidden = true
        addSubview(scroll)
        addSubview(target)
        height = heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor),
            stack.topAnchor.constraint(equalTo: document.topAnchor),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor),
            document.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
            document.heightAnchor.constraint(equalTo: scroll.contentView.heightAnchor),
            document.widthAnchor.constraint(greaterThanOrEqualTo: scroll.contentView.widthAnchor),
            target.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            target.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            target.topAnchor.constraint(equalTo: topAnchor),
            target.bottomAnchor.constraint(equalTo: bottomAnchor),
            height,
        ])
        wantsLayer = true
        layer?.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The tiles now standing, in order.
    var tiles: [UnderlingAttachmentTileView] { stack.arrangedSubviews.compactMap { $0 as? UnderlingAttachmentTileView } }

    /// The words the drop target says, while it shows.
    var targetWords: String? { target.isHidden ? nil : target.words }
    /// Whether the drop target is lit, the pointer over the strip.
    var isTargetLit: Bool { target.lit }

    /// The attachments as tiles, in order, before any file still being read or refused.
    public func show(_ attachments: [Attachment], tokens: UnderlingTokens? = nil) {
        if let tokens { self.tokens = tokens }
        let standing = tiles.compactMap(\.attachment)
        if standing.map(\.id) != attachments.map(\.id) {
            tiles.filter { $0.attachment != nil }.forEach { $0.removeFromSuperview() }
            for (i, attachment) in attachments.enumerated() {
                stack.insertArrangedSubview(tile(.attached(attachment)), at: i)
            }
            if let selected, selected.superview == nil { self.selected = nil }
        }
        resize()
    }

    /// A tile for a file the host is reading; its token is what the answer goes to.
    @discardableResult
    func addPending(_ url: URL) -> UUID {
        let tile = tile(.pending(url))
        stack.addArrangedSubview(tile)
        resize()
        return tile.token
    }

    /// The host took the file: its pending tile goes, the attachment's tile standing in `show`.
    func resolve(_ token: UUID) {
        tiles.first { $0.token == token }?.removeFromSuperview()
        resize()
    }

    /// The host refused the file: its pending tile says why, with Link Instead, and leaves after `refusalLife`.
    func refuse(_ token: UUID, words: String) {
        guard let pending = tiles.first(where: { $0.token == token }), let index = stack.arrangedSubviews.firstIndex(of: pending) else { return }
        pending.removeFromSuperview()
        let refusal = tile(.refused(pending.url, words))
        stack.insertArrangedSubview(refusal, at: index)
        resize()
        DispatchQueue.main.asyncAfter(deadline: .now() + refusalLife) { [weak self, weak refusal] in
            guard let refusal, refusal.superview != nil else { return }
            refusal.removeFromSuperview()
            self?.resize()
        }
    }

    private func tile(_ state: UnderlingAttachmentTileView.State) -> UnderlingAttachmentTileView {
        var said: String?
        if case .attached(let attachment) = state { said = role?(attachment) }
        let tile = UnderlingAttachmentTileView(state, role: said, readOnly: readOnly, tokens: tokens)
        tile.onRemove = { [weak self] tile in self?.remove(tile) }
        tile.onSelect = { [weak self] tile in self?.select(tile) }
        tile.onLinkInstead = { [weak self] url in self?.onLinkInstead?(url) }
        return tile
    }

    private func remove(_ tile: UnderlingAttachmentTileView) {
        guard !readOnly else { return }
        if tile === selected { select(nil) }
        if let attachment = tile.attachment {
            onRemove?(attachment.id)
        } else {
            tile.removeFromSuperview()
            resize()
        }
    }

    /// Shows the drop target with these words, or hides it.
    public func showDropTarget(_ words: String?) {
        target.words = words ?? ""
        target.isHidden = words == nil
        if words == nil { target.lit = false }
        resize()
    }

    /// Lights the drop target while the pointer is over the strip.
    public func lightDropTarget(_ lit: Bool) {
        target.lit = lit && !target.isHidden
    }

    private func resize() {
        let wanted = tiles.isEmpty && target.isHidden ? 0 : UnderlingAttachmentTileView.height
        if height.constant != wanted { height.constant = wanted }
        onChange?()
    }

    // MARK: Selection and preview

    /// Selects a tile and opens its preview, or selects none.
    func select(_ tile: UnderlingAttachmentTileView?) {
        selected?.isSelected = false
        popover?.close()
        popover = nil
        selected = tile
        guard let tile, let attachment = tile.attachment else { return }
        tile.isSelected = true
        if !readOnly { window?.makeFirstResponder(self) }
        guard window != nil, let content = preview(attachment) else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = content
        popover.show(relativeTo: tile.bounds, of: tile, preferredEdge: .maxY)
        self.popover = popover
    }

    /// The preview a tile opens: a picture whole within 640 pt, ←/→ paging through the strip's pictures; a take with
    /// its Play; a script, read-only.
    private func preview(_ attachment: Attachment) -> NSViewController? {
        let controller = UnderlingPreviewController()
        controller.onPage = { [weak self] by in self?.page(by) }
        switch attachment.kind {
        case .image:
            guard let image = NSImage(contentsOf: attachment.url) else { return nil }
            let scale = min(1, 640 / max(image.size.width, image.size.height, 1))
            let view = NSImageView(image: image)
            view.imageScaling = .scaleProportionallyUpOrDown
            view.frame = NSRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)
            controller.view = view
        case .audio:
            let take = UnderlingTakeView(tokens: tokens)
            take.show(attachment.url)
            take.frame = NSRect(x: 0, y: 0, width: 360, height: 28)
            let holder = NSView(frame: NSRect(x: 0, y: 0, width: 380, height: 44))
            take.translatesAutoresizingMaskIntoConstraints = true
            take.frame = holder.bounds.insetBy(dx: 10, dy: 8)
            holder.addSubview(take)
            controller.view = holder
        case .text, .file:
            let scroll = NSTextView.scrollableTextView()
            scroll.frame = NSRect(x: 0, y: 0, width: 420, height: 320)
            if let text = scroll.documentView as? NSTextView {
                text.isEditable = false
                text.font = tokens.body
                text.textContainerInset = NSSize(width: 8, height: 8)
                text.string = (try? String(contentsOf: attachment.url, encoding: .utf8)) ?? ""
            }
            controller.view = scroll
        }
        return controller
    }

    /// The selected picture's neighbor among the strip's pictures, before or after.
    func page(_ by: Int) {
        let pictures = tiles.filter { $0.attachment?.kind == .image }
        guard let selected, let at = pictures.firstIndex(of: selected) else { return }
        let next = at + by
        guard pictures.indices.contains(next) else { return }
        select(pictures[next])
    }

    public override var acceptsFirstResponder: Bool { selected != nil && !readOnly }

    public override func keyDown(with event: NSEvent) {
        guard let characters = event.charactersIgnoringModifiers?.unicodeScalars.first else { return super.keyDown(with: event) }
        switch Int(characters.value) {
        case NSDeleteCharacter, NSBackspaceCharacter, NSDeleteFunctionKey:
            deleteSelected()
        case NSLeftArrowFunctionKey:
            page(-1)
        case NSRightArrowFunctionKey:
            page(1)
        default:
            super.keyDown(with: event)
        }
    }

    /// Delete or Backspace with a tile selected: its attachment taken off.
    func deleteSelected() {
        guard !readOnly, let selected else { return }
        remove(selected)
    }
}

/// The strip's document: its tiles from the top.
private final class FlippedStackHolder: NSView {
    override var isFlipped: Bool { true }
}

/// A preview's controller, whose view passes ← and → to the strip.
final class UnderlingPreviewController: NSViewController {
    var onPage: ((Int) -> Void)?

    override func loadView() { view = NSView() }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: onPage?(-1)
        case 124: onPage?(1)
        default: super.keyDown(with: event)
        }
    }
}

/// The strip as a drop target: a dashed outline round the host's words, filled in the accent's ground while lit.
final class UnderlingDropTargetView: NSView {
    var words = "" { didSet { needsDisplay = true } }
    var lit = false { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let box = bounds.insetBy(dx: 1, dy: 4)
        let path = NSBezierPath(roundedRect: box, xRadius: 8, yRadius: 8)
        (lit ? NSColor.controlAccentColor.withAlphaComponent(0.18) : NSColor.windowBackgroundColor.withAlphaComponent(0.92)).setFill()
        path.fill()
        path.lineWidth = 1.5
        path.setLineDash([5, 4], count: 2, phase: 0)
        NSColor.controlAccentColor.setStroke()
        path.stroke()
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.labelColor,
                                                         .paragraphStyle: style]
        let size = (words as NSString).boundingRect(with: box.insetBy(dx: 12, dy: 0).size, options: .usesLineFragmentOrigin,
                                                    attributes: attributes).size
        let rect = NSRect(x: box.minX + 12, y: box.midY - size.height / 2, width: box.width - 24, height: size.height)
        (words as NSString).draw(with: rect, options: .usesLineFragmentOrigin, attributes: attributes)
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
