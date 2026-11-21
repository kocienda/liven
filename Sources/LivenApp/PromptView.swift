// The prompt area along the bottom of a document window, laid out as Tug's prompt entry is: one panel with no border,
// on a surface that lightens while the caret is in it; an editor a few lines tall at rest that grows with what is
// typed and then scrolls; and under the editor a toolbar, with the connection in use at its centre and, at its
// trailing end, a round button that is an arrow to send while idle and a square to stop while a request runs. Return
// makes a new line and Shift-Return (or ⌘Return) sends, as there; Escape or ⌘. stops a request. A prompt sent while
// a request runs waits its turn, and a plus beside the square sends it so. ⌘↑ at the start of the text and ⌘↓ at its
// end, or ⌥↑ and ⌥↓ anywhere, walk the prompts sent before, keeping what is typed on the way (`PromptHistory`). Above
// the editor is one line saying what the AI is doing, and the exchange for this document, newest last, folded away by
// a disclosure control. With no connection ready, the editor gives way to one line and a button to the AI settings.

import AppKit
import LivenAppCore

final class PromptView: NSView, NSTextViewDelegate {
    var onSend: ((String) -> Void)?
    var onStop: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    /// What is typed changed, or the prompts sent before did: the window keeps both for the scene.
    var onDraft: ((String) -> Void)?
    var onHistory: ((PromptHistory) -> Void)?
    /// The prompts sent before, which the arrows walk.
    var history = PromptHistory()

    static let exchangeHeight: CGFloat = 150
    /// Its height with the exchange folded and the editor at rest, which a new window makes room for.
    static var restingHeight: CGFloat { 1 + statusHeight + height(lines: lines.fewest) + toolbarHeight }
    /// The editor's rows at rest, and the most it grows to before it scrolls.
    static let lines = (fewest: 3, most: 20)
    /// The status line's row, the toolbar's row, and the padding over and under the editor's text.
    static let statusHeight: CGFloat = 28
    static let toolbarHeight: CGFloat = 44
    static let textPad: CGFloat = 8
    static let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)

    private let disclosure = NSButton()
    private let now = NSTextField(labelWithString: "")
    private let settingsButton = NSButton(title: "AI Settings…", target: nil, action: nil)
    private let exchangeScroll = NSScrollView()
    private let exchangeText = NSTextView()
    private let inputScroll = NSScrollView()
    private let input = PromptTextView()
    private let sendButton = SubmitButton()
    private let queueButton = SubmitButton()
    private let connection = NSButton(title: "", target: nil, action: nil)
    private let setUp = NSTextField(labelWithString: "Set up an AI connection to use the prompt")
    private let setUpButton = NSButton(title: "Open AI Settings…", target: nil, action: nil)
    private var exchangeShown: NSLayoutConstraint!
    private var inputHeight: NSLayoutConstraint!
    private var running = false
    private var ready: Bool?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        disclosure.bezelStyle = .disclosure
        disclosure.setButtonType(.pushOnPushOff)
        disclosure.title = ""
        disclosure.state = .off
        disclosure.target = self
        disclosure.action = #selector(toggleExchange)
        now.textColor = .secondaryLabelColor
        now.lineBreakMode = .byTruncatingTail
        now.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for button in [settingsButton, setUpButton] {
            button.target = self
            button.action = #selector(openSettings)
            button.controlSize = .small
        }
        settingsButton.isHidden = true

        exchangeText.isEditable = false
        exchangeText.isSelectable = true
        exchangeText.drawsBackground = false
        exchangeText.textContainerInset = NSSize(width: 4, height: 4)
        exchangeText.isVerticallyResizable = true
        exchangeText.autoresizingMask = .width
        exchangeText.textContainer?.widthTracksTextView = true
        exchangeScroll.documentView = exchangeText
        exchangeScroll.hasVerticalScroller = true
        exchangeScroll.drawsBackground = false
        exchangeScroll.borderType = .noBorder

        input.isRichText = false
        input.font = Self.font
        input.delegate = self
        input.drawsBackground = false
        input.placeholder = "Say what to liven."
        input.onFocus = { [weak self] in self?.needsDisplay = true }
        input.onSubmit = { [weak self] in self?.send() }
        input.onWalk = { [weak self] back in self?.walk(back: back) ?? false }
        input.isVerticallyResizable = true
        input.autoresizingMask = .width
        input.textContainer?.widthTracksTextView = true
        input.textContainerInset = NSSize(width: 7, height: Self.textPad)
        // The window's undo manager is the document's, one step per saved change; typing is not one.
        input.allowsUndo = false
        inputScroll.documentView = input
        inputScroll.hasVerticalScroller = true
        inputScroll.autohidesScrollers = true
        inputScroll.borderType = .noBorder
        inputScroll.drawsBackground = false
        sendButton.target = self
        sendButton.action = #selector(sendOrStop)
        queueButton.kind = .queue
        queueButton.toolTip = "Queue prompt (⇧Return)"
        queueButton.setAccessibilityLabel("Queue prompt")
        queueButton.target = self
        queueButton.action = #selector(queue)
        queueButton.isHidden = true
        connection.isBordered = false
        connection.controlSize = .small
        connection.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        connection.contentTintColor = .secondaryLabelColor
        connection.toolTip = "How the prompt reaches the AI. Click to change it."
        connection.target = self
        connection.action = #selector(openSettings)
        setUp.textColor = .secondaryLabelColor

        let rule = NSBox()
        rule.boxType = .separator
        for v in [rule, disclosure, now, settingsButton, exchangeScroll, inputScroll, connection, queueButton, sendButton, setUp, setUpButton] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        exchangeShown = exchangeScroll.heightAnchor.constraint(equalToConstant: 0)
        inputHeight = inputScroll.heightAnchor.constraint(equalToConstant: Self.height(lines: Self.lines.fewest))
        // The canvas keeps a least height of its own, so in a short window the editor and the exchange give way.
        inputHeight.priority = .init(750)
        exchangeShown.priority = .init(740)
        NSLayoutConstraint.activate([
            rule.topAnchor.constraint(equalTo: topAnchor),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            disclosure.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            disclosure.centerYAnchor.constraint(equalTo: rule.bottomAnchor, constant: Self.statusHeight / 2),
            now.leadingAnchor.constraint(equalTo: disclosure.trailingAnchor, constant: 4),
            now.centerYAnchor.constraint(equalTo: disclosure.centerYAnchor),
            settingsButton.leadingAnchor.constraint(greaterThanOrEqualTo: now.trailingAnchor, constant: 8),
            settingsButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            settingsButton.centerYAnchor.constraint(equalTo: disclosure.centerYAnchor),
            exchangeScroll.topAnchor.constraint(equalTo: rule.bottomAnchor, constant: Self.statusHeight),
            exchangeScroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            exchangeScroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            exchangeShown,
            inputScroll.topAnchor.constraint(equalTo: exchangeScroll.bottomAnchor),
            inputScroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            inputScroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            inputScroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.toolbarHeight),
            inputHeight,
            sendButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            sendButton.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -Self.toolbarHeight / 2),
            queueButton.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -8),
            queueButton.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            connection.centerXAnchor.constraint(equalTo: centerXAnchor),
            connection.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            connection.trailingAnchor.constraint(lessThanOrEqualTo: queueButton.leadingAnchor, constant: -8),
            setUp.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            setUp.centerYAnchor.constraint(equalTo: inputScroll.centerYAnchor),
            setUpButton.leadingAnchor.constraint(equalTo: setUp.trailingAnchor, constant: 8),
            setUpButton.centerYAnchor.constraint(equalTo: inputScroll.centerYAnchor),
        ])
        show(Exchange(), running: false, ready: nil)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    /// The height of an editor `lines` lines tall.
    static func height(lines: Int) -> CGFloat {
        ceil(NSLayoutManager().defaultLineHeight(for: font)) * CGFloat(lines) + 2 * textPad
    }

    /// The editor, for the window to focus.
    var field: NSView { input }

    /// What is typed and not sent.
    var draft: String {
        get { input.string }
        set {
            input.string = newValue
            edited()
        }
    }

    // The panel is one surface, the editor's and the toolbar's alike: the text background while the caret is in it,
    // and a step toward the window's own at rest, so it still reads as somewhere to type.
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        let focused = window?.firstResponder === input && window?.isKeyWindow == true
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let lit = NSColor.textBackgroundColor
            layer?.backgroundColor = (focused ? lit : lit.blended(withFraction: 0.35, of: .windowBackgroundColor) ?? lit).cgColor
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // By name: a text view's delegate hears of its changes through this same centre, and must go on hearing.
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            NotificationCenter.default.removeObserver(self, name: name, object: nil)
            if let window { NotificationCenter.default.addObserver(self, selector: #selector(keyChanged), name: name, object: window) }
        }
    }

    @objc private func keyChanged() { needsDisplay = true }

    /// A click anywhere on the panel that is not a control puts the caret in the editor.
    override func mouseDown(with event: NSEvent) {
        if !inputScroll.isHidden { window?.makeFirstResponder(input) }
    }

    /// Shows the exchange as it stands, whether a request runs, and whether a connection is ready (none while that is
    /// still being found out, when the editor stays but cannot send), and how many prompts wait on the one running.
    func show(_ exchange: Exchange, running: Bool, ready: Bool?, queued: Int = 0) {
        self.running = running
        self.ready = ready
        sendButton.kind = running ? .stop : .send
        sendButton.toolTip = running ? "Stop (Esc)" : "Send prompt (⇧Return)"
        sendButton.setAccessibilityLabel(running ? "Stop" : "Send prompt")
        sendButton.isEnabled = running || ready == true
        let unready = ready == false
        inputScroll.isHidden = unready
        sendButton.isHidden = unready
        connection.isHidden = unready
        connection.title = Settings().connection?.title ?? ""
        setUp.isHidden = !unready
        setUpButton.isHidden = !unready
        input.isEditable = !unready
        showQueueButton()

        let last = exchange.turns.last
        if let last, last.state == .running {
            now.stringValue = last.now + (queued > 0 ? " · \(queued) queued" : "")
        } else if let last, last.state == .failed {
            now.stringValue = last.reply
        } else if let last, last.state == .stopped {
            now.stringValue = "Stopped."
        } else if let last {
            now.stringValue = last.reply.split(separator: "\n").first.map(String.init) ?? ""
        } else {
            now.stringValue = ready == nil ? "Finding the AI connection…" : ""
        }
        now.textColor = last?.state == .failed ? .systemRed : .secondaryLabelColor
        settingsButton.isHidden = last?.state != .failed
        exchangeText.textStorage?.setAttributedString(Self.render(exchange))
        exchangeText.scrollToEndOfDocument(nil)
    }

    /// The exchange as text: each prompt in bold, the steps under it, then what the AI said.
    static func render(_ exchange: Exchange) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let body = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let small = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        func add(_ text: String, _ font: NSFont, _ color: NSColor) {
            out.append(NSAttributedString(string: text + "\n", attributes: [.font: font, .foregroundColor: color]))
        }
        for (i, turn) in exchange.turns.enumerated() {
            if i > 0 { add("", small, .labelColor) }
            add(turn.prompt, .boldSystemFont(ofSize: NSFont.systemFontSize), .labelColor)
            for step in turn.steps { add("· " + step, small, .secondaryLabelColor) }
            switch turn.state {
            case .running:
                if !turn.reply.isEmpty { add(turn.reply, body, .labelColor) }
                add(turn.now, small, .tertiaryLabelColor)
            case .finished: add(turn.reply, body, .labelColor)
            case .failed: add(turn.reply, body, .systemRed)
            case .stopped:
                if !turn.reply.isEmpty { add(turn.reply, body, .labelColor) }
                add("Stopped.", small, .secondaryLabelColor)
            }
        }
        return out
    }

    /// Unfolds the exchange, as a send does, so the reply is seen.
    func unfold() {
        disclosure.state = .on
        toggleExchange()
    }

    @objc private func toggleExchange() {
        exchangeShown.constant = disclosure.state == .on ? Self.exchangeHeight : 0
        exchangeScroll.isHidden = disclosure.state != .on
    }

    @objc private func sendOrStop() {
        if running { onStop?() } else { send() }
    }

    @objc private func queue() { send() }

    @objc private func openSettings() { onOpenSettings?() }

    /// Sends what is typed; while a request runs the window queues it behind that one. With nothing typed, or no
    /// connection, it does nothing and the draft stays.
    private func send() {
        let text = input.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, running || ready == true else { return }
        history.sent(text)
        onHistory?(history)
        draft = ""
        onSend?(text)
    }

    /// One step through the prompts sent before, the caret left on the edge it walked toward so the same key walks
    /// on. False when there is nothing that way.
    private func walk(back: Bool) -> Bool {
        guard let text = back ? history.back(current: input.string) : history.forward(current: input.string) else { return false }
        draft = text
        input.setSelectedRange(NSRange(location: back ? 0 : (text as NSString).length, length: 0))
        input.scrollRangeToVisible(input.selectedRange())
        return true
    }

    /// Return makes a new line, as any text view's does; Escape or ⌘. stops the request under way.
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)), running else { return false }
        onStop?()
        return true
    }

    func textDidChange(_ notification: Notification) { edited() }

    /// What is typed changed: the editor fits it, the plus comes or goes, and the window hears.
    private func edited() {
        grow()
        showQueueButton()
        onDraft?(input.string)
    }

    /// The plus shows while a request runs and something is typed to send after it.
    private func showQueueButton() {
        queueButton.isHidden = !running || sendButton.isHidden
            || input.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The editor as tall as its text, from its rows at rest to the most it shows before it scrolls.
    private func grow() {
        guard let manager = input.layoutManager, let container = input.textContainer else { return }
        manager.ensureLayout(for: container)
        let lineHeight = ceil(manager.defaultLineHeight(for: Self.font))
        let lines = Int((manager.usedRect(for: container).height / lineHeight).rounded(.up))
        inputHeight.constant = Self.height(lines: min(max(lines, Self.lines.fewest), Self.lines.most))
        input.needsDisplay = true
    }
}

/// The prompt's editor: it shows a placeholder while empty, says when the caret comes and goes, sends on Shift-Return
/// or ⌘Return, and hands the arrows that walk the history to its owner (`PromptKeys`).
final class PromptTextView: NSTextView {
    var placeholder = ""
    var onFocus: (() -> Void)?
    var onSubmit: (() -> Void)?
    /// A step through the history, back or forward; false when there was none to take.
    var onWalk: ((Bool) -> Bool)?

    override func becomeFirstResponder() -> Bool {
        let took = super.becomeFirstResponder()
        if took { onFocus?() }
        return took
    }

    override func resignFirstResponder() -> Bool {
        let left = super.resignFirstResponder()
        // The window still names this view as its first responder until this returns.
        if left { DispatchQueue.main.async { [weak self] in self?.onFocus?() } }
        return left
    }

    private static func isReturn(_ event: NSEvent) -> Bool { event.keyCode == 36 || event.keyCode == 76 }

    override func keyDown(with event: NSEvent) {
        let keys = event.modifierFlags
        // While an input method composes, every key is its own.
        if hasMarkedText() { return super.keyDown(with: event) }
        if Self.isReturn(event), PromptKeys.enter(shift: keys.contains(.shift), command: keys.contains(.command),
                                                  option: keys.contains(.option), control: keys.contains(.control)) == .submit {
            onSubmit?()
            return
        }
        if event.keyCode == 126 || event.keyCode == 125 {
            let back = event.keyCode == 126, range = selectedRange()
            let atBoundary = range.length == 0 && range.location == (back ? 0 : (string as NSString).length)
            if PromptKeys.arrow(option: keys.contains(.option), command: keys.contains(.command), atBoundary: atBoundary) == .history,
               onWalk?(back) == true {
                return
            }
        }
        super.keyDown(with: event)
    }

    /// ⌘Return arrives as a key equivalent, which a text view otherwise lets pass.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, Self.isReturn(event), event.modifierFlags.contains(.command) {
            onSubmit?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText(), let font else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0), y: textContainerInset.height)
        placeholder.draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.placeholderTextColor])
    }
}

/// The prompt's buttons, round and filled as Tug's are: an arrow on the accent colour to send, a square on red to
/// stop, a plus on the accent colour to queue.
final class SubmitButton: NSButton {
    static let side: CGFloat = 28
    enum Kind { case send, stop, queue }
    var kind = Kind.send { didSet { needsDisplay = true } }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.side, height: Self.side))
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    override var intrinsicContentSize: NSSize { NSSize(width: Self.side, height: Self.side) }
    override var isEnabled: Bool { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let fill: NSColor = !isEnabled ? .quaternaryLabelColor : kind == .stop ? .systemRed : .controlAccentColor
        (isHighlighted ? fill.blended(withFraction: 0.2, of: .black) ?? fill : fill).setFill()
        NSBezierPath(ovalIn: bounds).fill()
        let name = switch kind { case .send: "arrow.up"; case .stop: "stop.fill"; case .queue: "plus" }
        let config = NSImage.SymbolConfiguration(pointSize: kind == .stop ? 10 : 13, weight: .bold)
            .applying(.init(paletteColors: [isEnabled ? .white : .tertiaryLabelColor]))
        guard let glyph = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return }
        let size = glyph.size
        glyph.draw(in: NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width, height: size.height))
    }
}
