// The transcript as a list: a row for each prompt and one for each reply, Tug's way, with no bubbles. A row is an icon
// in a gutter, a name and a time, then its body; a reply's body is its blocks in order, then the wave while it runs or
// the end-state line once it has ended. The list keeps its bottom in view until the user scrolls away from it.
import AppKit

public final class UnderlingTranscriptView: NSView {
    /// Its type and color. Given new ones, every row is drawn again from the transcript last shown.
    public var tokens: UnderlingTokens {
        didSet {
            follow.slack = Double(tokens.followSlack)
            stack.spacing = tokens.rowGap
            stack.edgeInsets.left = tokens.listInset
            rows.forEach { $0.user.removeFromSuperview(); $0.reply.removeFromSuperview() }
            rows = []
            if let shown { show(shown) }
        }
    }
    /// The name a reply goes by when its connection names no model.
    public var connectionName = "AI"
    /// The user answered a tool call's ask: the call's id, and the id of the choice they made.
    public var onChoose: ((_ tool: String, _ choice: String) -> Void)?
    /// What the host says after an attachment's name in its header; nil, or no answer, shows the kind's word.
    public var attachmentDetail: ((Attachment) -> String?)?
    /// The body the host draws under an attachment's header; nil, or no answer, leaves it its header alone.
    public var attachmentBody: ((Attachment) -> NSView?)?
    /// The host's word for an attachment's role, under its tile's name.
    public var attachmentRole: ((Attachment) -> String?)?
    /// A sent prompt's link chip was clicked: the file it links.
    public var onOpenLink: ((URL) -> Void)?
    /// A link chip's Insert into Prompt was chosen: the file it links.
    public var onInsertLink: ((URL) -> Void)?
    /// A sent prompt's mention chips, as the host's entry draws them; nil draws none.
    public var mentionChips: ((String) -> [UnderlingMentions.Chip])?
    /// A sent prompt's mention chip was clicked, or its Insert into Prompt chosen: the mention as written.
    public var onOpenMention: ((String) -> Void)?
    public var onInsertMention: ((String) -> Void)?

    private let scrollView = NSScrollView()
    private let list = FlippedView()
    private let stack = NSStackView()
    private(set) var rows: [(turn: UUID, user: UnderlingRowView, reply: UnderlingRowView)] = []
    private(set) var follow: UnderlingFollow
    private var lastDistance: Double = 0
    private var shown: Transcript?

    public init(tokens: UnderlingTokens = .standard) {
        self.tokens = tokens
        follow = UnderlingFollow(slack: Double(tokens.followSlack))
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        list.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = tokens.rowGap
        stack.edgeInsets = NSEdgeInsets(top: 12, left: tokens.listInset, bottom: 12, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false
        list.addSubview(stack)
        scrollView.documentView = list
        addSubview(scrollView)
        let clip = scrollView.contentView
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            list.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            list.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
            list.topAnchor.constraint(equalTo: clip.topAnchor),
            stack.leadingAnchor.constraint(equalTo: list.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: list.trailingAnchor),
            stack.topAnchor.constraint(equalTo: list.topAnchor),
            stack.bottomAnchor.constraint(equalTo: list.bottomAnchor),
        ])

        list.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(listGrew), name: NSView.frameDidChangeNotification,
                                               object: list)
        NotificationCenter.default.addObserver(self, selector: #selector(userScrolled),
                                               name: NSScrollView.didLiveScrollNotification, object: scrollView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Each sent prompt drawn again where the chips `mentionChips` gives now differ: for a host whose providers changed.
    public func redrawMentionChips() {
        for row in rows { row.user.redrawChips() }
    }

    /// Shows the transcript as it now stands. Rows already drawn are kept and brought up to date.
    public func show(_ transcript: Transcript) {
        shown = transcript
        let ids = transcript.turns.map(\.id)
        if !ids.starts(with: rows.map(\.turn)) {
            rows.forEach { $0.user.removeFromSuperview(); $0.reply.removeFromSuperview() }
            rows = []
        }
        for (index, turn) in transcript.turns.enumerated() {
            if index == rows.count {
                let user = UnderlingRowView(role: .user, tokens: tokens)
                let reply = UnderlingRowView(role: .reply, tokens: tokens)
                reply.onChoose = { [weak self] tool, choice in self?.onChoose?(tool, choice) }
                user.attachmentDetail = { [weak self] in self?.attachmentDetail?($0) }
                user.attachmentBody = { [weak self] in self?.attachmentBody?($0) }
                user.attachmentRole = { [weak self] in self?.attachmentRole?($0) }
                user.onOpenLink = { [weak self] in self?.onOpenLink?($0) }
                user.onInsertLink = { [weak self] in self?.onInsertLink?($0) }
                user.mentionChips = { [weak self] in self?.mentionChips?($0) ?? [] }
                user.onOpenMention = { [weak self] in self?.onOpenMention?($0) }
                user.onInsertMention = { [weak self] in self?.onInsertMention?($0) }
                for row in [user, reply] {
                    stack.addArrangedSubview(row)
                    row.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -(tokens.listInset + 12)).isActive = true
                }
                rows.append((turn.id, user, reply))
            }
            rows[index].user.update(turn, connection: connectionName)
            rows[index].reply.update(turn, connection: connectionName)
        }
        while rows.count > transcript.turns.count {
            let gone = rows.removeLast()
            gone.user.removeFromSuperview()
            gone.reply.removeFromSuperview()
        }
        if follow.following { scrollToBottom() }
    }

    /// A prompt was sent: the list follows its bottom again.
    public func sent() {
        follow.sent()
        scrollToBottom()
    }

    /// How far the view's top edge stands above the list's bottom.
    var distanceFromBottom: Double {
        let clip = scrollView.contentView
        return Double(max(0, list.frame.height - clip.bounds.maxY))
    }

    private func scrollToBottom() {
        layoutSubtreeIfNeeded()
        let clip = scrollView.contentView
        let y = max(0, list.frame.height - clip.bounds.height)
        clip.scroll(to: NSPoint(x: 0, y: y))
        scrollView.reflectScrolledClipView(clip)
        lastDistance = distanceFromBottom
    }

    @objc private func listGrew() {
        if follow.following { scrollToBottom() }
    }

    @objc private func userScrolled() {
        let now = distanceFromBottom
        follow.userScrolled(from: lastDistance, to: now)
        lastDistance = now
    }
}

/// A view whose origin is its top-left, as a list's is.
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// One row: Tug's icon in the gutter, a name and a time, then the body. A prompt ends on a foot with its own Copy, so
/// it is copied apart from the reply; a reply's whole turn is copied by the Copy on the line it ends on.
final class UnderlingRowView: NSView {
    enum Role { case user, reply }

    let role: Role
    private let tokens: UnderlingTokens
    private let icon = NSImageView()
    private let name = NSTextField(labelWithString: "")
    private let stamp = NSTextField(labelWithString: "")
    private let body = NSStackView()
    private(set) var parts: [(block: UUID, view: NSView)] = []
    private(set) var prompt: UnderlingMarkdownView?
    /// The words of the prompt drawn and the chips drawn on them, kept so the chips can be drawn again.
    private var promptText = ""
    private var promptChips: [UnderlingMentions.Chip] = []
    private(set) var wave: UnderlingWaveView?
    private(set) var endLine: UnderlingEndLineView?
    private(set) var promptFoot: UnderlingPromptFootView?
    private(set) var attachmentBlocks: [UnderlingAttachmentBlockView] = []
    private var failure: NSTextField?
    /// The user answered a tool call's ask.
    var onChoose: ((_ tool: String, _ choice: String) -> Void)?
    /// The host's words after an attachment's name, and its body.
    var attachmentDetail: ((Attachment) -> String?)?
    var attachmentBody: ((Attachment) -> NSView?)?
    var attachmentRole: ((Attachment) -> String?)?
    /// A prompt's attachments as a read-only strip of tiles under its words.
    private(set) var attachmentStrip: UnderlingAttachmentStripView?
    /// A link chip in the prompt was clicked, or its Insert into Prompt chosen.
    var onOpenLink: ((URL) -> Void)?
    var onInsertLink: ((URL) -> Void)?
    /// The prompt's mention chips, and a mention chip clicked or its Insert into Prompt chosen.
    var mentionChips: ((String) -> [UnderlingMentions.Chip])?
    var onOpenMention: ((String) -> Void)?
    var onInsertMention: ((String) -> Void)?

    init(role: Role, tokens: UnderlingTokens) {
        self.role = role
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        icon.image = (role == .user ? UnderlingIcon.user : UnderlingIcon.bot).image(size: tokens.rowIconSize)
        icon.setAccessibilityLabel(role == .user ? "You" : "Assistant")
        icon.contentTintColor = role == .user ? tokens.youIcon : tokens.replyIcon
        icon.imageAlignment = .alignLeft
        name.font = tokens.name
        name.textColor = tokens.text
        stamp.font = tokens.stamp
        stamp.textColor = tokens.muted
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = tokens.blockGap
        for view in [icon, name, stamp, body] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        stamp.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let column = tokens.gutter + tokens.gutterGap
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor),
            icon.widthAnchor.constraint(equalToConstant: tokens.gutter),
            icon.centerYAnchor.constraint(equalTo: name.centerYAnchor),
            name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: column),
            name.topAnchor.constraint(equalTo: topAnchor),
            stamp.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: 8),
            stamp.firstBaselineAnchor.constraint(equalTo: name.firstBaselineAnchor),
            stamp.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            body.leadingAnchor.constraint(equalTo: leadingAnchor, constant: column),
            body.trailingAnchor.constraint(equalTo: trailingAnchor),
            body.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 6),
            body.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var nameText: String { name.stringValue }
    var stampText: String { stamp.stringValue }

    func update(_ turn: Turn, connection: String) {
        // A reply streaming calls on every row at each update; a settled row whose turn has not changed has nothing
        // to do. A running turn is always drawn, for what it shows may move with the clock alone.
        if !turn.isRunning, let shown, shown.turn == turn, shown.connection == connection { return }
        shown = (turn, connection)
        switch role {
        case .user: updateUser(turn)
        case .reply: updateReply(turn, connection: connection)
        }
    }

    /// The turn and the connection's name the row last drew.
    private var shown: (turn: Turn, connection: String)?

    /// The prompt's words drawn again where the chips the host gives now differ from those drawn.
    func redrawChips() {
        guard let prompt else { return }
        let chips = mentionChips?(promptText) ?? []
        guard chips != promptChips else { return }
        promptChips = chips
        prompt.setText(UnderlingMentions.markdown(promptText, chips: chips))
        prompt.flush()
    }

    private func updateUser(_ turn: Turn) {
        name.stringValue = UnderlingRowText.you
        stamp.stringValue = UnderlingFormat.stamp(turn.sent)
        guard prompt == nil else { return }
        let view = UnderlingMarkdownView(tokens: tokens)
        view.onOpenLink = { [weak self] in self?.onOpenLink?($0) }
        view.onInsertLink = { [weak self] in self?.onInsertLink?($0) }
        view.onOpenMention = { [weak self] in self?.onOpenMention?($0) }
        view.onInsertMention = { [weak self] in self?.onInsertMention?($0) }
        promptText = turn.prompt
        promptChips = mentionChips?(turn.prompt) ?? []
        view.setText(UnderlingMentions.markdown(turn.prompt, chips: promptChips))
        view.flush()
        // A prompt sent with attachments and no words shows the attachments alone.
        view.isHidden = turn.prompt.isEmpty
        append(view)
        prompt = view
        // The attachments as tiles under the words, then a block for each the host gives a body: a script's or a
        // take's narration, corrected in place.
        if !turn.attachments.isEmpty {
            let strip = UnderlingAttachmentStripView(readOnly: true, tokens: tokens)
            strip.role = { [weak self] in self?.attachmentRole?($0) ?? nil }
            strip.show(turn.attachments)
            append(strip)
            attachmentStrip = strip
        }
        for attachment in turn.attachments {
            guard let body = attachmentBody?(attachment) ?? nil else { continue }
            let block = UnderlingAttachmentBlockView(attachment, detail: attachmentDetail?(attachment) ?? nil,
                                                     body: body, tokens: tokens)
            append(block)
            attachmentBlocks.append(block)
        }
        let foot = UnderlingPromptFootView(tokens: tokens)
        foot.show(copy: UnderlingRowText.copy(turn, user: true))
        append(foot, fill: false)
        promptFoot = foot
    }

    private func updateReply(_ turn: Turn, connection: String) {
        name.stringValue = UnderlingRowText.name(turn, connection: connection)
        stamp.stringValue = turn.end.map { UnderlingFormat.stamp($0) } ?? ""
        // The blocks only ever grow at the end; anything else is drawn again from the start.
        if !turn.blocks.map(\.id).starts(with: parts.map(\.block)) {
            parts.forEach { $0.view.removeFromSuperview() }
            parts = []
        }
        let lastThinking = turn.blocks.lastIndex { if case .thinking = $0.kind { true } else { false } }
        for (index, block) in turn.blocks.enumerated() {
            if index == parts.count {
                let view = makePart(block)
                insert(view, at: index)
                parts.append((block.id, view))
            }
            let running = turn.isRunning && index == turn.blocks.count - 1
            updatePart(parts[index].view, block, running: running, turnRunning: turn.isRunning,
                       latest: index == lastThinking)
        }

        if case .failed(let words) = turn.outcome {
            if failure == nil {
                let label = NSTextField(wrappingLabelWithString: words)
                label.font = tokens.body
                label.textColor = tokens.danger
                label.isSelectable = true
                label.translatesAutoresizingMaskIntoConstraints = false
                append(label)
                failure = label
            }
        }

        if let line = UnderlingEndLine(turn) {
            wave?.removeFromSuperview()
            wave = nil
            if endLine == nil {
                let view = UnderlingEndLineView(tokens: tokens)
                append(view, fill: false)
                endLine = view
            }
            endLine?.show(line, copy: UnderlingRowText.copy(turn, user: false))
        } else if wave == nil {
            let view = UnderlingWaveView(tokens: tokens)
            append(view, fill: false)
            wave = view
        }
        // The wave stops while the reply waits on the user's answer, since nothing is being made.
        wave?.state = turn.isAsking ? .stopped : .running
        // The wave and the line stay at the foot, under every block.
        for foot in [failure, wave, endLine].compactMap({ $0 }) where body.arrangedSubviews.last !== foot {
            body.removeArrangedSubview(foot)
            body.addArrangedSubview(foot)
        }
    }

    private func makePart(_ block: Block) -> NSView {
        switch block.kind {
        case .text: return UnderlingMarkdownView(tokens: tokens)
        case .thinking: return UnderlingThinkingBlockView(tokens: tokens)
        case .tool:
            let view = UnderlingToolBlockView(tokens: tokens)
            view.onChoose = { [weak self] tool, choice in self?.onChoose?(tool, choice) }
            return view
        case .compaction: return UnderlingCompactionView(tokens: tokens)
        }
    }

    private func updatePart(_ view: NSView, _ block: Block, running: Bool, turnRunning: Bool, latest: Bool) {
        switch block.kind {
        case .text(let text):
            (view as? UnderlingMarkdownView)?.setText(text)
        case .thinking(let text):
            (view as? UnderlingThinkingBlockView)?.show(text, streaming: running, turnRunning: turnRunning, latest: latest)
        case .tool(let call):
            (view as? UnderlingToolBlockView)?.show(call)
        case .compaction(let before, let after):
            (view as? UnderlingCompactionView)?.show(before: before, after: after)
        }
    }

    private func append(_ view: NSView, fill: Bool = true) {
        insert(view, at: body.arrangedSubviews.count, fill: fill)
    }

    private func insert(_ view: NSView, at index: Int, fill: Bool = true) {
        body.insertArrangedSubview(view, at: min(index, body.arrangedSubviews.count))
        if fill { view.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true }
    }
}
