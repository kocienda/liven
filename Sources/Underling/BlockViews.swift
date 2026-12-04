// A reply's folding blocks as views: a tool call's block and thinking's note, each Tug's header over a body that
// folds with an animated height; the state dot they lead with; and a tool call's three bodies, text, diff and image.
import AppKit
import QuartzCore

/// The dot a block's header leads with: the only color on the header and its only signal of state.
final class UnderlingDotView: NSView {
    enum State: Equatable { case running, done, failed, caution, none }

    private let tokens: UnderlingTokens
    private let side: CGFloat = 7
    private(set) var state: State = .none

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = side / 2
        setContentHuggingPriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: side),
            heightAnchor.constraint(equalToConstant: side),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    func show(_ state: State) {
        guard state != self.state else { return }
        self.state = state
        needsDisplay = true
        updatePulse()
    }

    override func updateLayer() {
        let color: NSColor
        switch state {
        case .running: color = tokens.accent
        case .done: color = tokens.good
        case .failed: color = tokens.danger
        case .caution: color = tokens.caution
        case .none: color = tokens.faint
        }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = color.cgColor
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updatePulse()
    }

    /// While running, the dot breathes; it stands still once the call has ended.
    private func updatePulse() {
        guard let layer else { return }
        if state == .running, window != nil {
            guard layer.animation(forKey: "pulse") == nil else { return }
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1
            pulse.toValue = 0.3
            pulse.duration = 0.6
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(pulse, forKey: "pulse")
        } else {
            layer.removeAnimation(forKey: "pulse")
        }
    }
}

// MARK: - The header's parts and the fold

/// A header's chevron: right while folded, down while open.
func underlingChevron(_ tokens: UnderlingTokens, target: AnyObject, action: Selector) -> NSButton {
    let button = NSButton()
    button.isBordered = false
    button.imagePosition = .imageOnly
    button.target = target
    button.action = action
    button.contentTintColor = tokens.muted
    button.setButtonType(.momentaryChange)
    return button
}

func underlingSetChevron(_ button: NSButton, open: Bool, tokens: UnderlingTokens) {
    let symbol = open ? "chevron.down" : "chevron.right"
    button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: open ? "Fold" : "Open")?
        .withSymbolConfiguration(.init(pointSize: tokens.stampSize, weight: .semibold))
}

/// Puts the text on the general pasteboard.
func underlingCopy(_ text: String) {
    let board = NSPasteboard.general
    board.clearContents()
    board.setString(text, forType: .string)
}

/// The body under a header, which opens and folds with its height animated. Hidden while folded.
final class UnderlingFoldClip: NSView {
    private var height: NSLayoutConstraint!
    private var limit: NSLayoutConstraint!
    /// The body's edges: `whole` holds its top and lets its bottom go, `tail` holds its bottom and lets its top go.
    private var whole: [NSLayoutConstraint] = []
    private var tail: [NSLayoutConstraint] = []
    private(set) var body: NSView?
    private(set) var open = false
    /// The most height the clip takes, when it has one: a body taller than it shows its foot, its top cut off.
    private(set) var cap: CGFloat?
    /// Whether a capped body is taller than its cap, so some of it is out of sight.
    private(set) var overflows = false
    /// `overflows` changed, in a layout pass.
    var onOverflow: (() -> Void)?

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.masksToBounds = true
        isHidden = true
        height = heightAnchor.constraint(equalToConstant: 0)
        limit = heightAnchor.constraint(lessThanOrEqualToConstant: 0)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Puts a body in, in place of the one there, inset from the header's leading edge.
    func setBody(_ view: NSView, inset: CGFloat) {
        body?.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        let top = view.topAnchor.constraint(equalTo: topAnchor, constant: 2)
        let bottom = view.bottomAnchor.constraint(equalTo: bottomAnchor)
        let looseTop = view.topAnchor.constraint(equalTo: topAnchor, constant: 2)
        let looseBottom = view.bottomAnchor.constraint(equalTo: bottomAnchor)
        looseBottom.priority = .defaultHigh
        // Under a label's own resistance to being squeezed, so a body past the cap keeps its height and loses its top.
        looseTop.priority = .init(700)
        NSLayoutConstraint.deactivate(whole + tail)
        whole = [top, looseBottom]
        tail = [looseTop, bottom]
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
        ] + (cap == nil ? whole : tail))
        body = view
    }

    /// Holds the clip to a height, or lets it stand as tall as its body.
    func setCap(_ cap: CGFloat?) {
        guard cap != self.cap else { return }
        self.cap = cap
        NSLayoutConstraint.deactivate(whole + tail)
        if let cap { limit.constant = cap }
        limit.isActive = cap != nil
        NSLayoutConstraint.activate(cap == nil ? whole : tail)
        if cap == nil, overflows {
            overflows = false
            onOverflow?()
        }
    }

    override func layout() {
        super.layout()
        // Not while a fold's animation holds the height.
        guard !height.isActive else { return }
        let over = cap != nil && open && (body?.frame.height ?? 0) + 2 > bounds.height + 0.5
        if over != overflows {
            overflows = over
            onOverflow?()
        }
    }

    /// Opens or folds; animated when on screen.
    func setOpen(_ open: Bool) {
        guard open != self.open else { return }
        self.open = open
        guard window != nil else {
            isHidden = !open
            height.isActive = false
            return
        }
        let host = superview ?? self
        if open {
            // Measure the body at its full height, then grow to it from nothing.
            height.isActive = false
            isHidden = false
            host.layoutSubtreeIfNeeded()
            let full = frame.height
            height.constant = 0
            height.isActive = true
            host.layoutSubtreeIfNeeded()
            animate(to: full) { [weak self] in
                guard let self, self.open else { return }
                self.height.isActive = false
            }
        } else {
            height.constant = frame.height
            height.isActive = true
            host.layoutSubtreeIfNeeded()
            animate(to: 0) { [weak self] in
                guard let self, !self.open else { return }
                self.isHidden = true
                self.height.isActive = false
            }
        }
    }

    private func animate(to value: CGFloat, then done: @escaping () -> Void) {
        let top = window?.contentView ?? self
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            context.allowsImplicitAnimation = true
            height.animator().constant = value
            top.layoutSubtreeIfNeeded()
        }, completionHandler: done)
    }
}

/// Lays out a header over an optional band over a fold clip, filling the view.
func underlingStack(_ owner: NSView, _ views: [NSView]) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 4
    stack.translatesAutoresizingMaskIntoConstraints = false
    owner.addSubview(stack)
    NSLayoutConstraint.activate([
        stack.leadingAnchor.constraint(equalTo: owner.leadingAnchor),
        stack.trailingAnchor.constraint(equalTo: owner.trailingAnchor),
        stack.topAnchor.constraint(equalTo: owner.topAnchor),
        stack.bottomAnchor.constraint(equalTo: owner.bottomAnchor),
    ])
    return stack
}

func underlingHeaderRow(_ views: [NSView]) -> NSStackView {
    let row = NSStackView(views: views)
    row.orientation = .horizontal
    row.alignment = .centerY
    row.spacing = 6
    return row
}

func underlingSpacer() -> NSView {
    let spacer = NSView()
    spacer.setContentHuggingPriority(.init(1), for: .horizontal)
    spacer.setContentCompressionResistancePriority(.init(1), for: .horizontal)
    return spacer
}

/// The leading inset of a body and a band: past the dot, under the header's words.
let underlingBodyInset: CGFloat = 15

// MARK: - A tool call

/// A tool call as Tug draws it: the dot, the name and target, a clock while it runs and a result word once it has
/// ended, and a chevron that opens the body. Folded at first; a failed call shows its error's first line in
/// a band under the header while folded.
final class UnderlingToolBlockView: NSView {
    private let tokens: UnderlingTokens
    let dot: UnderlingDotView
    private let title = NSTextField(labelWithString: "")
    private let clock = NSTextField(labelWithString: "")
    private let result = NSTextField(labelWithString: "")
    private var chevron: NSButton!
    private let band = NSTextField(labelWithString: "")
    let clip = UnderlingFoldClip()
    private var shownBody: ToolBody?
    private(set) var fold = UnderlingFold.tool
    private var call = ToolCall(id: "", name: "")
    private var started: Date?
    private var timer: Timer?
    /// What the user is asked about the call, under its header while it waits on them.
    let askView: UnderlingAskView
    /// The user answered the call's ask: its id, and the choice's.
    var onChoose: ((_ tool: String, _ choice: String) -> Void)?

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        dot = UnderlingDotView(tokens: tokens)
        askView = UnderlingAskView(tokens: tokens)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        title.font = .systemFont(ofSize: tokens.bodySize - 1)
        title.textColor = tokens.text
        title.lineBreakMode = .byTruncatingMiddle
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)
        clock.font = .monospacedDigitSystemFont(ofSize: tokens.stampSize, weight: .regular)
        clock.textColor = tokens.muted
        result.font = .systemFont(ofSize: tokens.stampSize)
        result.textColor = tokens.muted
        for label in [clock, result] { label.setContentCompressionResistancePriority(.required, for: .horizontal) }
        // A header carries no Copy: its words are selected and copied as any text is.
        for label in [title, result, band] { label.isSelectable = true }
        chevron = underlingChevron(tokens, target: self, action: #selector(toggle))
        let header = underlingHeaderRow([dot, title, clock, result, underlingSpacer(), chevron])
        header.setCustomSpacing(8, after: dot)

        band.font = .systemFont(ofSize: tokens.stampSize)
        band.textColor = tokens.danger
        band.lineBreakMode = .byTruncatingTail
        band.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        band.isHidden = true

        askView.isHidden = true
        let stack = underlingStack(self, [header, band, askView, clip])
        askView.onChoose = { [weak self] choice in
            guard let self else { return }
            self.onChoose?(self.call.id, choice)
        }
        NSLayoutConstraint.activate([
            header.widthAnchor.constraint(equalTo: stack.widthAnchor),
            askView.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: underlingBodyInset),
            askView.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
            band.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: underlingBodyInset),
            band.trailingAnchor.constraint(lessThanOrEqualTo: stack.trailingAnchor),
            clip.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        underlingSetChevron(chevron, open: false, tokens: tokens)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: What it shows, for tests and for reading

    var headerText: String { title.stringValue }
    /// The result word, once the call has ended; nil while it runs.
    var resultText: String? { result.isHidden ? nil : result.stringValue }
    /// The clock, while the call runs; nil once it has ended.
    var clockText: String? { clock.isHidden ? nil : clock.stringValue }
    /// The error band's line, when it shows.
    var bandText: String? { band.isHidden ? nil : band.stringValue }
    var isOpen: Bool { fold.open }
    var hasChevron: Bool { !chevron.isHidden }
    /// Whether the call's ask shows.
    var isAsking: Bool { !askView.isHidden }

    // MARK: Showing a call

    func show(_ call: ToolCall, now: Date = Date()) {
        self.call = call
        let words = UnderlingToolText.header(call)
        if title.stringValue != words { title.stringValue = words }
        title.toolTip = words
        // Choices under a reply are not a wait: the call keeps its own dot, and once it is done its own result word.
        let offering = call.ask?.kind == .choices
        switch call.state {
        case _ where call.ask != nil && !offering: dot.show(.caution)
        case .running: dot.show(.running)
        case .done, .failed:
            if UnderlingToolText.cautioned(call) { dot.show(.caution) } else { dot.show(call.state == .failed ? .failed : .done) }
        }
        if let ask = call.ask, !(offering && call.state != .running) {
            // Waiting on the user: no clock runs, and the header ends on what it waits for.
            clock.isHidden = true
            result.stringValue = ask.word
            result.isHidden = ask.word.isEmpty
            result.textColor = offering ? tokens.muted : tokens.caution
        } else if call.state == .running {
            if started == nil { started = now }
            clock.isHidden = false
            result.isHidden = true
            tick(now)
        } else {
            clock.isHidden = true
            let word = UnderlingToolText.result(call) ?? ""
            result.stringValue = word
            result.isHidden = word.isEmpty
            result.textColor = UnderlingToolText.cautioned(call) ? tokens.caution : call.state == .failed ? tokens.danger : tokens.muted
        }
        updateTimer()
        askView.show(call.ask)
        band.stringValue = UnderlingToolText.errorLine(call) ?? ""
        updateBand()
        chevron.isHidden = !UnderlingToolText.opens(call)
        // A body is made when it is first opened, and made again when the call's body changes after that.
        if clip.body != nil, UnderlingToolText.body(call) != shownBody { buildBody() }
    }

    private func tick(_ now: Date = Date()) {
        guard let started else { return }
        clock.stringValue = UnderlingToolText.clock(since: started, now: now)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTimer()
    }

    private func updateTimer() {
        let run = call.state == .running && call.ask == nil && window != nil
        if run, timer == nil {
            let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !run {
            timer?.invalidate()
            timer = nil
        }
    }

    private func updateBand() {
        band.isHidden = !fold.showsBand(UnderlingToolText.errorLine(call))
    }

    private func buildBody() {
        let body = UnderlingToolText.body(call)
        shownBody = body
        let view: NSView
        switch body {
        case .none: view = NSView()
        case .text(let text): view = UnderlingTextBodyView(text, tokens: tokens, terminal: call.name == "Bash")
        case .diff(let old, let new): view = UnderlingDiffBodyView(old: old, new: new, tokens: tokens)
        case .image(let path): view = UnderlingImageBodyView(path: path, tokens: tokens)
        }
        clip.setBody(view, inset: underlingBodyInset)
    }

    /// The chevron: opens the body, or folds it, its height animated.
    @objc func toggle() {
        guard UnderlingToolText.opens(call) else { return }
        fold.toggle()
        underlingSetChevron(chevron, open: fold.open, tokens: tokens)
        updateBand()
        if fold.open, clip.body == nil || shownBody != UnderlingToolText.body(call) { buildBody() }
        clip.setOpen(fold.open)
    }
}

// MARK: - An ask

/// What a host asks about a tool call. An approval, asked before the call runs, is the call in full, then a button for
/// each answer; it takes the keyboard when it appears, so Return gives the default answer and Escape the cancel one
/// while it has it, and a click on it takes the keyboard back. Choices are a question in the body face, then one under
/// another each choice, its button with what it does under it at the ask's full width, so a long label never squeezes
/// its words into a column; they do not take the keyboard when shown, Escape does nothing,
/// and Return presses the default only once a click has given the view the keyboard.
final class UnderlingAskView: NSView {
    private let tokens: UnderlingTokens
    private let detail = NSTextField(wrappingLabelWithString: "")
    private let buttons = NSStackView()
    private(set) var ask: ToolAsk?
    var onChoose: ((String) -> Void)?

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = tokens.codeRadius
        layer?.borderWidth = 1
        focusRingType = .exterior
        detail.font = tokens.bodyMono
        detail.textColor = tokens.text
        detail.isSelectable = true
        detail.translatesAutoresizingMaskIntoConstraints = false
        detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        buttons.orientation = .horizontal
        buttons.spacing = 8
        buttons.translatesAutoresizingMaskIntoConstraints = false
        addSubview(detail)
        addSubview(buttons)
        NSLayoutConstraint.activate([
            detail.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            detail.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            detail.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            buttons.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            buttons.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            buttons.topAnchor.constraint(equalTo: detail.bottomAnchor, constant: 8),
            buttons.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let tone = ask?.kind == .choices ? tokens.accent : tokens.caution
            layer?.backgroundColor = tone.withAlphaComponent(0.08).cgColor
            layer?.borderColor = tone.withAlphaComponent(0.45).cgColor
        }
    }

    /// The text of what is asked about, for tests and for reading.
    var detailText: String { detail.stringValue }
    /// The buttons' titles, in order.
    var choiceTitles: [String] { choiceButtons.map(\.title) }
    /// What each choice does, in order, as the rows say it; empty for an approval.
    var choiceDetails: [String] {
        buttons.arrangedSubviews.compactMap { row in
            (row as? NSStackView)?.arrangedSubviews.compactMap { $0 as? NSTextField }.first?.stringValue
        }
    }

    /// Each choice's button and what it does as they are laid out, in this view's coordinates; empty for an approval.
    var choiceFrames: [(button: NSRect, does: NSRect)] {
        buttons.arrangedSubviews.compactMap { row in
            guard let row = row as? NSStackView,
                  let button = row.arrangedSubviews.compactMap({ $0 as? NSButton }).first,
                  let does = row.arrangedSubviews.compactMap({ $0 as? NSTextField }).first else { return nil }
            return (convert(button.bounds, from: button), convert(does.bounds, from: does))
        }
    }

    private var choiceButtons: [NSButton] {
        buttons.arrangedSubviews.flatMap { view -> [NSButton] in
            if let button = view as? NSButton { return [button] }
            return (view as? NSStackView)?.arrangedSubviews.compactMap { $0 as? NSButton } ?? []
        }
    }

    /// Shows the ask, or hides the view when there is none. A new approval takes the keyboard; choices do not.
    func show(_ ask: ToolAsk?) {
        guard ask != self.ask else { return }
        let fresh = ask != nil && self.ask == nil
        self.ask = ask
        isHidden = ask == nil
        needsDisplay = true
        guard let ask else {
            if window?.firstResponder === self { window?.makeFirstResponder(nil) }
            return
        }
        let offering = ask.kind == .choices
        detail.stringValue = ask.detail
        detail.font = offering ? tokens.body : tokens.bodyMono
        setAccessibilityLabel(ask.word + ": " + ask.detail)
        buttons.arrangedSubviews.forEach { $0.removeFromSuperview() }
        buttons.orientation = offering ? .vertical : .horizontal
        buttons.alignment = offering ? .leading : .centerY
        buttons.spacing = offering ? 12 : 8
        for (index, choice) in ask.choices.enumerated() {
            let button = NSButton(title: choice.title, target: self, action: #selector(press(_:)))
            button.bezelStyle = .push
            button.controlSize = .small
            button.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            button.tag = index
            // The default answer is drawn as the default, though Return reaches it only while this view has the keyboard.
            if choice.role == .default { button.bezelColor = .controlAccentColor }
            guard offering else {
                buttons.addArrangedSubview(button)
                continue
            }
            // A choice is its button, then under it what it does as wrapping secondary text, the ask's width.
            button.setContentHuggingPriority(.required, for: .horizontal)
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
            let does = NSTextField(wrappingLabelWithString: choice.detail ?? "")
            does.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            does.textColor = tokens.muted
            does.isSelectable = true
            does.isHidden = (choice.detail ?? "").isEmpty
            does.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let row = NSStackView(views: [button, does])
            row.orientation = .vertical
            row.alignment = .leading
            row.spacing = 4
            buttons.addArrangedSubview(row)
            does.widthAnchor.constraint(equalTo: widthAnchor, constant: -16).isActive = true
        }
        if fresh && !offering { takeKeyboard() }
    }

    private func takeKeyboard() {
        if window != nil {
            window?.makeFirstResponder(self)
        } else {
            DispatchQueue.main.async { [weak self] in self?.window?.makeFirstResponder(self) }
        }
    }

    override var acceptsFirstResponder: Bool { ask != nil }
    override var canBecomeKeyView: Bool { ask != nil }

    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: tokens.codeRadius, yRadius: tokens.codeRadius).fill()
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76: if let choice = ask?.defaultChoice { choose(choice.id) } else { super.keyDown(with: event) }
        case 53: cancelOperation(nil)
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        guard ask?.kind != .choices else { return }
        if let choice = ask?.cancelChoice { choose(choice.id) }
    }

    @objc private func press(_ sender: NSButton) {
        guard let ask, ask.choices.indices.contains(sender.tag) else { return }
        choose(ask.choices[sender.tag].id)
    }

    /// Gives an answer, as a button or a key does.
    func choose(_ id: String) {
        onChoose?(id)
    }
}

// MARK: - Thinking

/// The model's thinking as a folded note: the dot, the label, a one-line preview while folded, and a chevron;
/// its body is the thinking as markdown. The turn's latest note is open while the turn runs and folded when it
/// ends or a later note starts, unless the user has chosen; a note with no words is its header alone. While the
/// turn runs the open note shows its last `UnderlingThinkingText.tailLines` lines and no more, with no scroller of
/// its own: Show Earlier Thinking over them opens the whole note in the transcript, where it stays.
final class UnderlingThinkingBlockView: NSView {
    private let tokens: UnderlingTokens
    let dot: UnderlingDotView
    private let label = NSTextField(labelWithString: UnderlingThinkingText.label)
    /// How long it has thought, in whole seconds: counting while its words arrive, standing at the total once they stop.
    private let clock = NSTextField(labelWithString: "")
    private var started: Date?
    private var stopped: Date?
    private var timer: Timer?
    private let preview = NSTextField(labelWithString: "")
    private var chevron: NSButton!
    let clip = UnderlingFoldClip()
    private let words: UnderlingMarkdownView
    private(set) var fold = UnderlingFold.thinking(running: true)
    private var text = ""
    private var earlier: NSButton!
    private let earlierRow = NSView()
    /// Whether it is the latest note of a turn still running, which is when it is held to its last lines.
    private var tailing = false
    /// Whether the user asked for all of it.
    private var whole = false

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        dot = UnderlingDotView(tokens: tokens)
        // Thinking is set in italics, apart from the reply's own words.
        var thought = tokens
        thought.italicBody = true
        words = UnderlingMarkdownView(tokens: thought)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: tokens.bodySize - 1, weight: .medium)
        label.textColor = tokens.muted
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        clock.font = .monospacedDigitSystemFont(ofSize: tokens.stampSize, weight: .regular)
        clock.textColor = tokens.muted
        clock.setContentCompressionResistancePriority(.required, for: .horizontal)
        clock.isHidden = true
        preview.font = NSFontManager.shared.convert(.systemFont(ofSize: tokens.bodySize - 1), toHaveTrait: .italicFontMask)
        preview.textColor = tokens.faint
        preview.lineBreakMode = .byTruncatingTail
        preview.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        preview.setContentHuggingPriority(.defaultLow, for: .horizontal)
        chevron = underlingChevron(tokens, target: self, action: #selector(toggle))
        let header = underlingHeaderRow([dot, label, clock, preview, underlingSpacer(), chevron])
        header.setCustomSpacing(8, after: dot)
        earlier = NSButton(title: "", target: self, action: #selector(showWhole))
        earlier.isBordered = false
        earlier.attributedTitle = NSAttributedString(string: UnderlingThinkingText.earlier, attributes: [
            .font: NSFont.systemFont(ofSize: tokens.bodySize - 1, weight: .medium),
            .foregroundColor: tokens.muted,
        ])
        earlier.translatesAutoresizingMaskIntoConstraints = false
        earlierRow.translatesAutoresizingMaskIntoConstraints = false
        earlierRow.addSubview(earlier)
        earlierRow.isHidden = true
        let stack = underlingStack(self, [header, earlierRow, clip])
        NSLayoutConstraint.activate([
            header.widthAnchor.constraint(equalTo: stack.widthAnchor),
            earlierRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            earlier.leadingAnchor.constraint(equalTo: earlierRow.leadingAnchor, constant: underlingBodyInset),
            earlier.topAnchor.constraint(equalTo: earlierRow.topAnchor),
            earlier.bottomAnchor.constraint(equalTo: earlierRow.bottomAnchor),
            clip.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        clip.setBody(words, inset: underlingBodyInset)
        // The row is an arranged view, so it is shown and hidden after the layout pass that found the overflow.
        clip.onOverflow = { [weak self] in
            DispatchQueue.main.async { self?.updateEarlier() }
        }
        update()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var isOpen: Bool { fold.open && UnderlingThinkingText.opens(text) }
    /// Whether the open note is held to its last lines.
    var isTail: Bool { isOpen && tailing && !whole }
    /// Whether Show Earlier Thinking shows: only over a tail with more above it.
    var showsEarlier: Bool { !earlierRow.isHidden }
    /// The height a tail is held to: so many lines of the body's type.
    var tailHeight: CGFloat {
        CGFloat(UnderlingThinkingText.tailLines) * (tokens.bodySize * tokens.lineHeight).rounded()
    }
    var hasChevron: Bool { !chevron.isHidden }
    /// The preview line, when it shows: only while folded.
    var previewText: String? { preview.isHidden ? nil : preview.stringValue }
    var bodyText: String { words.text }
    /// The clock, when it shows.
    var clockText: String? { clock.isHidden ? nil : clock.stringValue }

    /// Shows the thinking so far: `streaming` while its words are still arriving, and open while its turn runs and
    /// it is the turn's `latest` thinking.
    func show(_ text: String, streaming: Bool, turnRunning: Bool, latest: Bool = true) {
        self.text = text
        if words.text != text { words.setText(text) }
        if !streaming { words.flush() }
        dot.show(streaming ? .running : .none)
        if streaming, started == nil { started = Date() }
        if !streaming, started != nil, stopped == nil { stopped = Date() }
        updateClock()
        tailing = turnRunning && latest
        fold.settle(open: tailing)
        update()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateClock()
    }

    /// The clock runs while the words do and the view is in a window; a note read back from a kept transcript has no
    /// start to count from, and shows none.
    private func updateClock() {
        if let started {
            clock.isHidden = false
            clock.stringValue = UnderlingFormat.seconds((stopped ?? Date()).timeIntervalSince(started))
        }
        let run = started != nil && stopped == nil && window != nil
        if run, timer == nil {
            let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                guard let self, let started = self.started else { return }
                let shown = UnderlingFormat.seconds(Date().timeIntervalSince(started))
                if self.clock.stringValue != shown { self.clock.stringValue = shown }
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !run {
            timer?.invalidate()
            timer = nil
        }
    }

    private func update() {
        let opens = UnderlingThinkingText.opens(text)
        chevron.isHidden = !opens
        let line = UnderlingThinkingText.preview(text)
        if preview.stringValue != line { preview.stringValue = line }
        preview.isHidden = isOpen || line.isEmpty
        underlingSetChevron(chevron, open: isOpen, tokens: tokens)
        clip.setCap(isTail ? tailHeight : nil)
        clip.setOpen(isOpen)
        updateEarlier()
    }

    private func updateEarlier() {
        let shows = isTail && clip.overflows
        if earlierRow.isHidden == shows { earlierRow.isHidden = !shows }
    }

    /// Show Earlier Thinking: the whole note, which then stands open as the user's choice.
    @objc func showWhole() {
        guard isOpen else { return }
        whole = true
        fold.keep()
        update()
    }

    @objc func toggle() {
        guard UnderlingThinkingText.opens(text) else { return }
        fold.toggle()
        update()
    }
}

// MARK: - Bodies

/// A body that scrolls within a capped height: as tall as its content up to the cap, and no taller.
class UnderlingCappedBodyView: NSView {
    let tokens: UnderlingTokens
    let scroll = NSScrollView()
    /// The ground in place of the code's, when the body has one of its own.
    var ground: NSColor? { didSet { needsDisplay = true } }
    private var height: NSLayoutConstraint!

    init(document: NSView, tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = tokens.codeRadius
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = document
        addSubview(scroll)
        height = heightAnchor.constraint(equalToConstant: 20)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            height,
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = (ground ?? tokens.codeBackground.withAlphaComponent(0.35)).cgColor
        }
    }

    /// The content's height at this width.
    func contentHeight(width: CGFloat) -> CGFloat { 0 }

    /// The height shown, for tests: the content's, capped.
    var shownHeight: CGFloat { height.constant }

    override func layout() {
        super.layout()
        let width = bounds.width
        guard width > 0 else { return }
        let full = contentHeight(width: width).rounded(.up)
        scroll.documentView?.setFrameSize(NSSize(width: width, height: full))
        let shown = min(full, tokens.bodyCap)
        if height.constant != shown { height.constant = shown }
    }
}

/// A command and its output: monospaced, selectable, scrolling past the cap. A shell command's is drawn as an old
/// terminal draws it, green on black.
final class UnderlingTextBodyView: UnderlingCappedBodyView {
    let textView: NSTextView

    init(_ text: String, tokens: UnderlingTokens, terminal: Bool = false) {
        textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 20))
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.font = tokens.bodyMono
        textView.textColor = terminal ? tokens.terminalText : tokens.text
        textView.textContainerInset = NSSize(width: 6, height: 6)
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.string = text
        super.init(document: textView, tokens: tokens)
        if terminal {
            ground = tokens.terminalBackground
            scroll.scrollerKnobStyle = .light
            textView.selectedTextAttributes = [.backgroundColor: tokens.terminalText, .foregroundColor: tokens.terminalBackground]
        }
    }

    var text: String { textView.string }

    override func contentHeight(width: CGFloat) -> CGFloat {
        guard let manager = textView.layoutManager, let container = textView.textContainer else { return 0 }
        textView.setFrameSize(NSSize(width: width, height: textView.frame.height))
        container.size = NSSize(width: width - 2 * textView.textContainerInset.width, height: .greatestFiniteMagnitude)
        manager.ensureLayout(for: container)
        return manager.usedRect(for: container).height + 2 * textView.textContainerInset.height
    }
}

/// The lines removed and added between two texts, each marked and tinted, with the unchanged lines between changes
/// folded to a count.
final class UnderlingDiffBodyView: UnderlingCappedBodyView {
    let lines: [UnderlingDiffLine]
    private let sheet: UnderlingDiffSheet

    init(old: String, new: String, tokens: UnderlingTokens) {
        lines = UnderlingDiff.hunks(old: old, new: new)
        sheet = UnderlingDiffSheet(lines: lines, tokens: tokens)
        super.init(document: sheet, tokens: tokens)
    }

    override func contentHeight(width: CGFloat) -> CGFloat {
        sheet.height
    }
}

/// The drawn lines of a diff: one row each, a mark in the margin and a tint across the row.
final class UnderlingDiffSheet: NSView {
    private let lines: [UnderlingDiffLine]
    private let tokens: UnderlingTokens
    private let font: NSFont
    private let row: CGFloat
    private let pad: CGFloat = 6

    init(lines: [UnderlingDiffLine], tokens: UnderlingTokens) {
        self.lines = lines
        self.tokens = tokens
        font = tokens.bodyMono
        row = (font.ascender - font.descender + font.leading).rounded(.up) + 3
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    var height: CGFloat { lines.isEmpty ? row + 2 * pad : CGFloat(lines.count) * row + 2 * pad }

    override func draw(_ dirtyRect: NSRect) {
        guard !lines.isEmpty else {
            draw("No change", mark: "", at: pad, color: tokens.muted)
            return
        }
        for (index, line) in lines.enumerated() {
            let y = pad + CGFloat(index) * row
            let band = NSRect(x: 0, y: y, width: bounds.width, height: row)
            guard band.intersects(dirtyRect) else { continue }
            switch line.kind {
            case .removed:
                tokens.danger.withAlphaComponent(0.14).setFill()
                band.fill()
                draw(line.text, mark: "\u{2212}", at: y, color: tokens.text, markColor: tokens.danger)
            case .added:
                tokens.good.withAlphaComponent(0.14).setFill()
                band.fill()
                draw(line.text, mark: "+", at: y, color: tokens.text, markColor: tokens.good)
            case .same:
                draw(line.text, mark: "", at: y, color: tokens.muted)
            case .gap:
                let words = line.skipped == 1 ? "1 unchanged line" : "\(line.skipped) unchanged lines"
                draw("\u{22EF} \(words)", mark: "", at: y, color: tokens.faint)
            }
        }
    }

    private func draw(_ text: String, mark: String, at y: CGFloat, color: NSColor, markColor: NSColor? = nil) {
        let margin = font.pointSize * 1.6
        if !mark.isEmpty {
            NSString(string: mark).draw(at: NSPoint(x: pad, y: y + 1),
                                        withAttributes: [.font: font, .foregroundColor: markColor ?? color])
        }
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        let rect = NSRect(x: pad + margin, y: y + 1, width: max(0, bounds.width - margin - 2 * pad), height: row)
        NSString(string: text).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                                    attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
    }
}

/// A picture fitted to the body's width, never past its own size, opening at full size in a window on a click.
final class UnderlingImageBodyView: NSView {
    let path: String
    let image: NSImage?
    private let tokens: UnderlingTokens

    init(path: String, tokens: UnderlingTokens) {
        self.path = path
        self.tokens = tokens
        image = NSImage(contentsOfFile: path)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        guard let image, image.size.width > 0, image.size.height > 0 else {
            let missing = NSTextField(wrappingLabelWithString: "The picture is no longer at \(path).")
            missing.font = .systemFont(ofSize: tokens.stampSize)
            missing.textColor = tokens.muted
            missing.translatesAutoresizingMaskIntoConstraints = false
            addSubview(missing)
            NSLayoutConstraint.activate([
                missing.leadingAnchor.constraint(equalTo: leadingAnchor),
                missing.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
                missing.topAnchor.constraint(equalTo: topAnchor),
                missing.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            return
        }
        let picture = NSImageView(image: image)
        picture.imageScaling = .scaleProportionallyUpOrDown
        picture.translatesAutoresizingMaskIntoConstraints = false
        picture.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        picture.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        picture.wantsLayer = true
        picture.layer?.cornerRadius = tokens.codeRadius
        picture.layer?.masksToBounds = true
        picture.toolTip = "Click to see it at full size"
        addSubview(picture)
        let natural = picture.widthAnchor.constraint(equalToConstant: image.size.width)
        natural.priority = .defaultHigh
        NSLayoutConstraint.activate([
            picture.leadingAnchor.constraint(equalTo: leadingAnchor),
            picture.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor),
            natural,
            picture.heightAnchor.constraint(equalTo: picture.widthAnchor, multiplier: image.size.height / image.size.width),
            picture.topAnchor.constraint(equalTo: topAnchor),
            picture.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        picture.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(openFullSize)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc func openFullSize() {
        guard let image else { return }
        UnderlingPictureWindow.show(image, title: (path as NSString).lastPathComponent)
    }
}

/// The window a picture opens in at full size, scaled down only to fit the screen.
/// It keeps itself until it is closed.
@MainActor
final class UnderlingPictureWindow: NSObject, NSWindowDelegate {
    private static var open: [UnderlingPictureWindow] = []
    private let window: NSWindow

    static func show(_ image: NSImage, title: String) {
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        let scale = min(1, screen.width * 0.9 / image.size.width, screen.height * 0.9 / image.size.height)
        let size = NSSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let shown = UnderlingPictureWindow(size: size)
        shown.window.title = title
        let view = NSImageView(image: image)
        view.imageScaling = .scaleProportionallyUpOrDown
        shown.window.contentView = view
        shown.window.center()
        open.append(shown)
        shown.window.makeKeyAndOrderFront(nil)
    }

    private init(size: NSSize) {
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .resizable],
                          backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        super.init()
        window.delegate = self
    }

    func windowWillClose(_ notification: Notification) {
        Self.open.removeAll { $0 === self }
    }
}
