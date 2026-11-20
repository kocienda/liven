// The prompt area along the bottom of a document window: a field that grows to a few lines, where Return sends and
// Shift-Return makes a new line; a button that is Send while idle and Stop while a request runs; and above them the
// exchange for this document, newest last, folded away by a disclosure control, with one line saying what the AI is
// doing while it runs. With no connection ready, the field gives way to one line and a button to the AI settings.

import AppKit
import LivenAppCore

final class PromptView: NSView, NSTextViewDelegate {
    var onSend: ((String) -> Void)?
    var onStop: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    static let exchangeHeight: CGFloat = 150
    /// Its height with the exchange folded and the field one line tall, which a new window makes room for.
    static var restingHeight: CGFloat { 6 + 20 + 4 + 6 + height(lines: lines.fewest) + 10 }
    static let lines = (fewest: 1, most: 5)

    private let disclosure = NSButton()
    private let now = NSTextField(labelWithString: "")
    private let settingsButton = NSButton(title: "AI Settings…", target: nil, action: nil)
    private let exchangeScroll = NSScrollView()
    private let exchangeText = NSTextView()
    private let inputScroll = NSScrollView()
    private let input = NSTextView()
    private let sendButton = NSButton(title: "Send", target: nil, action: nil)
    private let setUp = NSTextField(labelWithString: "Set up an AI connection to use the prompt")
    private let setUpButton = NSButton(title: "Open AI Settings…", target: nil, action: nil)
    private var exchangeShown: NSLayoutConstraint!
    private var inputHeight: NSLayoutConstraint!
    private var running = false

    override init(frame: NSRect) {
        super.init(frame: frame)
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
        input.font = .systemFont(ofSize: NSFont.systemFontSize)
        input.delegate = self
        input.isVerticallyResizable = true
        input.autoresizingMask = .width
        input.textContainer?.widthTracksTextView = true
        input.textContainerInset = NSSize(width: 2, height: 4)
        // The window's undo manager is the document's, one step per saved change; typing is not one.
        input.allowsUndo = false
        inputScroll.documentView = input
        inputScroll.hasVerticalScroller = true
        inputScroll.autohidesScrollers = true
        inputScroll.borderType = .bezelBorder
        sendButton.target = self
        sendButton.action = #selector(sendOrStop)
        sendButton.keyEquivalent = ""
        setUp.textColor = .secondaryLabelColor

        let rule = NSBox()
        rule.boxType = .separator
        for v in [rule, disclosure, now, settingsButton, exchangeScroll, inputScroll, sendButton, setUp, setUpButton] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        exchangeShown = exchangeScroll.heightAnchor.constraint(equalToConstant: 0)
        inputHeight = inputScroll.heightAnchor.constraint(equalToConstant: Self.height(lines: Self.lines.fewest))
        NSLayoutConstraint.activate([
            rule.topAnchor.constraint(equalTo: topAnchor),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            disclosure.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            disclosure.topAnchor.constraint(equalTo: rule.bottomAnchor, constant: 6),
            now.leadingAnchor.constraint(equalTo: disclosure.trailingAnchor, constant: 4),
            now.centerYAnchor.constraint(equalTo: disclosure.centerYAnchor),
            settingsButton.leadingAnchor.constraint(greaterThanOrEqualTo: now.trailingAnchor, constant: 8),
            settingsButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            settingsButton.centerYAnchor.constraint(equalTo: disclosure.centerYAnchor),
            exchangeScroll.topAnchor.constraint(equalTo: disclosure.bottomAnchor, constant: 4),
            exchangeScroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            exchangeScroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            exchangeShown,
            inputScroll.topAnchor.constraint(equalTo: exchangeScroll.bottomAnchor, constant: 6),
            inputScroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            inputScroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            inputHeight,
            sendButton.leadingAnchor.constraint(equalTo: inputScroll.trailingAnchor, constant: 8),
            sendButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            sendButton.bottomAnchor.constraint(equalTo: inputScroll.bottomAnchor),
            sendButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 72),
            setUp.leadingAnchor.constraint(equalTo: inputScroll.leadingAnchor),
            setUp.centerYAnchor.constraint(equalTo: inputScroll.centerYAnchor),
            setUpButton.leadingAnchor.constraint(equalTo: setUp.trailingAnchor, constant: 8),
            setUpButton.centerYAnchor.constraint(equalTo: inputScroll.centerYAnchor),
        ])
        show(Exchange(), running: false, ready: nil)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    /// The height of an input `lines` lines tall.
    static func height(lines: Int) -> CGFloat {
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        return ceil(NSLayoutManager().defaultLineHeight(for: font)) * CGFloat(lines) + 10
    }

    /// The field and its button, for the window to focus.
    var field: NSView { input }

    /// Shows the exchange as it stands, whether a request runs, and whether a connection is ready (none while that is
    /// still being found out, when the field stays but cannot send).
    func show(_ exchange: Exchange, running: Bool, ready: Bool?) {
        self.running = running
        sendButton.title = running ? "Stop" : "Send"
        sendButton.isEnabled = running || ready == true
        let unready = ready == false
        inputScroll.isHidden = unready
        sendButton.isHidden = unready
        setUp.isHidden = !unready
        setUpButton.isHidden = !unready
        input.isEditable = !unready

        let last = exchange.turns.last
        if let last, last.state == .running {
            now.stringValue = last.now
        } else if let last, last.state == .failed {
            now.stringValue = last.reply
        } else if let last, last.state == .stopped {
            now.stringValue = "Stopped."
        } else if let last {
            now.stringValue = last.reply.split(separator: "\n").first.map(String.init) ?? ""
        } else {
            now.stringValue = ready == nil ? "Finding the AI connection…" : "Say what to liven."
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

    @objc private func openSettings() { onOpenSettings?() }

    private func send() {
        let text = input.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, sendButton.isEnabled else { return }
        input.string = ""
        grow()
        onSend?(text)
    }

    /// Return sends; Shift-Return (or Option-Return) makes a new line.
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
        let keys = NSApp.currentEvent?.modifierFlags ?? []
        if keys.contains(.shift) || keys.contains(.option) {
            textView.insertNewlineIgnoringFieldEditor(nil)
        } else if !running {
            send()
        }
        return true
    }

    func textDidChange(_ notification: Notification) { grow() }

    /// The field as tall as its text, from one line to a few.
    private func grow() {
        guard let manager = input.layoutManager, let container = input.textContainer else { return }
        manager.ensureLayout(for: container)
        let lineHeight = ceil(manager.defaultLineHeight(for: input.font ?? .systemFont(ofSize: NSFont.systemFontSize)))
        let lines = Int((manager.usedRect(for: container).height / lineHeight).rounded(.up))
        inputHeight.constant = Self.height(lines: min(max(lines, Self.lines.fewest), Self.lines.most))
    }
}
