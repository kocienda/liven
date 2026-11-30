// The bar across the top of the Stage: a failure, the bake's progress, a refusal, the pen's guide, a note or a done,
// over the picture, which stays where it was. The message's kind decides its look: a pale tint of the kind's color
// with dark text in the light appearance and a deep tint with light text in the dark, an icon or a spinner, a fixed
// face for a failure alone, and for a done a fade after a few seconds and an `x` that closes it sooner.

import AppKit
import LivenAppCore

final class MessageBar: NSView {
    private let text = NSTextField(wrappingLabelWithString: "")
    private let icon = NSImageView()
    private let spinner = NSProgressIndicator()
    private let close = NSButton()
    /// A done that faded or was closed: the bar stays empty while the same message stands.
    private var dismissed: BarMessage?
    /// Counts the dones shown, so a fade scheduled for one never takes down the next.
    private var fades = 0

    /// Called when a done fades or its `x` is pressed, with the message that went.
    var onClose: ((BarMessage) -> Void)?

    var message: BarMessage? {
        didSet {
            guard message != oldValue else { return }
            if message != dismissed { dismissed = nil }
            show()
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        text.isSelectable = true
        text.setContentHuggingPriority(.defaultLow, for: .horizontal)
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        icon.imageScaling = .scaleProportionallyDown
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        close.isBordered = false
        close.bezelStyle = .regularSquare
        close.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close")
        close.imagePosition = .imageOnly
        close.target = self
        close.action = #selector(closePressed)
        close.setAccessibilityLabel("Close")
        for v in [icon, spinner, close] {
            v.setContentHuggingPriority(.required, for: .horizontal)
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let row = NSStackView(views: [icon, spinner, text, close])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -9),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),
            close.widthAnchor.constraint(equalToConstant: 18),
            close.heightAnchor.constraint(equalToConstant: 18),
        ])
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    private var dark: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }

    /// The kind's own color, at full strength: the icon's.
    private func hue(_ tint: BarMessage.Tint) -> NSColor {
        switch tint {
        case .red: return .systemRed
        case .gray: return .systemGray
        case .amber: return .systemOrange
        case .accent: return .controlAccentColor
        case .green: return .systemGreen
        }
    }

    /// Paints the fill, the text and the icon for the appearance the bar is drawn in.
    override func updateLayer() {
        guard let message else { return }
        let base = hue(message.tint).usingColorSpace(.sRGB) ?? hue(message.tint)
        let fill = dark ? base.blended(withFraction: 0.72, of: .black) : base.blended(withFraction: 0.84, of: .white)
        layer?.backgroundColor = (fill ?? base).withAlphaComponent(0.96).cgColor
        let ink = dark ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.1, alpha: 1)
        text.textColor = ink
        close.contentTintColor = ink.withAlphaComponent(0.7)
        icon.contentTintColor = dark ? base.blended(withFraction: 0.25, of: .white) : base.blended(withFraction: 0.15, of: .black)
    }

    private func show() {
        guard let message, message != dismissed else {
            spinner.stopAnimation(nil)
            isHidden = true
            return
        }
        text.stringValue = message.text
        text.font = message.monospaced
            ? .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
            : .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        if let symbol = message.symbol {
            icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            icon.isHidden = false
            spinner.isHidden = true
            spinner.stopAnimation(nil)
        } else {
            icon.isHidden = true
            spinner.isHidden = false
            spinner.startAnimation(nil)
        }
        close.isHidden = !message.closable
        alphaValue = 1
        isHidden = false
        needsDisplay = true
        fades += 1
        if case .fades(let seconds) = message.lifetime {
            let mine = fades
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
                guard let self, self.fades == mine, self.message == message else { return }
                NSAnimationContext.runAnimationGroup({ context in
                    context.duration = 0.35
                    self.animator().alphaValue = 0
                }, completionHandler: { [weak self] in
                    guard let self, self.fades == mine else { return }
                    self.dismiss(message)
                })
            }
        }
    }

    @objc private func closePressed() {
        guard let message else { return }
        dismiss(message)
    }

    private func dismiss(_ message: BarMessage) {
        dismissed = message
        fades += 1
        show()
        onClose?(message)
    }
}
