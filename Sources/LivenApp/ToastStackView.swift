// A window's toasts, drawn: a stack of small cards in the top trailing corner of the editor area, over whichever
// editor is up, the newest on top. Each card is neutral, on the popover material with a hairline border and a soft
// shadow, its text in the label color and the message's kind told by its icon alone. Every card can be closed. A card
// slides in from the trailing edge and fades out, and the rest move to close the gap; under Reduce Motion a card only
// fades. Which cards stand and for how long is `ToastStack`'s, in LivenAppCore; this view runs its clocks from the
// window's key state and the pointer.

import AppKit
import LivenAppCore

/// The view a document window shows its messages in. It covers the editor area and lets every press through but
/// those on a card.
final class ToastStackView: NSView {
    /// A card's width.
    static let cardWidth: CGFloat = 360
    /// The stack's inset from the editor area's top and trailing edges.
    static let inset: CGFloat = 12
    /// The gap between two cards.
    static let gap: CGFloat = 8
    /// How long a card takes to slide in, fade out or move.
    static let duration: TimeInterval = 0.2

    private(set) var stack = ToastStack()
    private var cards: [Int: ToastCardView] = [:]
    private var timer: Timer?
    /// When the clocks were last run, in seconds of system uptime.
    private var lastRun = ProcessInfo.processInfo.systemUptime
    private var observers: [NSObjectProtocol] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit {
        timer?.invalidate()
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    override var isFlipped: Bool { true }

    /// The messages standing, newest first.
    var toasts: [Toast] { stack.toasts }

    /// Shows a message, as `ToastStack.post` says: a new card, a card replaced in place, a clock restarted or nothing.
    func post(_ toast: Toast) {
        runClocks()
        let posted = stack.post(toast)
        if case .added = posted { announce(toast) }
        apply()
    }

    /// Takes off the card a key holds, as a condition's sender does when the condition ends.
    func withdraw(_ key: Toast.Key) {
        guard stack.toasts.contains(where: { $0.key == key }) else { return }
        runClocks()
        stack.withdraw(key)
        apply()
    }

    // MARK: The clocks

    /// Runs the events' clocks up to now, taking off any whose time is up.
    private func runClocks() {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - lastRun
        lastRun = now
        if elapsed > 0, !stack.advance(by: elapsed).isEmpty { apply() }
    }

    /// Sets the one timer for the soonest clock to run out.
    private func schedule() {
        timer?.invalidate()
        timer = nil
        guard let next = stack.nextExpiry else { return }
        let timer = Timer(timeInterval: max(next, 0.01), repeats: false) { [weak self] _ in
            self?.runClocks()
            self?.schedule()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func setWindowIsKey(_ isKey: Bool) {
        guard stack.windowIsKey != isKey else { return }
        runClocks()
        stack.windowIsKey = isKey
        schedule()
    }

    private func hover(_ id: Int, inside: Bool) {
        runClocks()
        if inside { stack.hovered = id } else if stack.hovered == id { stack.hovered = nil }
        schedule()
    }

    private func closeCard(_ id: Int) {
        runClocks()
        stack.close(id)
        apply()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        guard let window else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window,
                                            queue: .main) { [weak self] _ in self?.setWindowIsKey(true) })
        observers.append(center.addObserver(forName: NSWindow.didResignKeyNotification, object: window,
                                            queue: .main) { [weak self] _ in self?.setWindowIsKey(false) })
        setWindowIsKey(window.isKeyWindow)
    }

    // MARK: The cards

    private var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Brings the cards in line with the stack: new cards in, gone cards out, the rest moved to their places.
    private func apply() {
        let standing = stack.cards
        let ids = Set(standing.map(\.id))
        for (id, card) in cards where !ids.contains(id) {
            cards[id] = nil
            leave(card)
        }
        var arriving: [ToastCardView] = []
        for entry in standing {
            if let card = cards[entry.id] {
                if card.toast != entry.toast { card.toast = entry.toast }
            } else {
                let card = ToastCardView(id: entry.id, toast: entry.toast)
                card.onClose = { [weak self] id in self?.closeCard(id) }
                card.onHover = { [weak self] id, inside in self?.hover(id, inside: inside) }
                cards[entry.id] = card
                addSubview(card)
                arriving.append(card)
            }
        }
        place(arriving: arriving, animated: window != nil)
        schedule()
    }

    /// The frame each standing card takes, newest at the top.
    private func targets() -> [(ToastCardView, NSRect)] {
        var y = Self.inset
        var placed: [(ToastCardView, NSRect)] = []
        for entry in stack.cards {
            guard let card = cards[entry.id] else { continue }
            let width = min(Self.cardWidth, max(bounds.width - 2 * Self.inset, 120))
            let height = card.height(forWidth: width)
            placed.append((card, NSRect(x: bounds.maxX - Self.inset - width, y: y, width: width, height: height)))
            y += height + Self.gap
        }
        return placed
    }

    private func place(arriving: [ToastCardView] = [], animated: Bool) {
        let placed = targets()
        for (card, frame) in placed where arriving.contains(card) {
            card.frame = reducesMotion || !animated ? frame : frame.offsetBy(dx: frame.width + Self.inset, dy: 0)
            card.alphaValue = animated ? 0 : 1
        }
        guard animated else {
            for (card, frame) in placed { card.frame = frame }
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            for (card, frame) in placed {
                card.animator().frame = frame
                if arriving.contains(card) { card.animator().alphaValue = 1 }
            }
        }
    }

    private func leave(_ card: ToastCardView) {
        card.onClose = nil
        card.onHover = nil
        guard window != nil else { return card.removeFromSuperview() }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = Self.duration
            card.animator().alphaValue = 0
        }, completionHandler: {
            card.removeFromSuperview()
        })
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        place(animated: false)
    }

    /// Lets every press through but those on a card.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === self ? nil : hit
    }

    /// Tells VoiceOver a new card's message.
    private func announce(_ toast: Toast) {
        NSAccessibility.post(element: window ?? NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: toast.text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}

/// One toast: an icon or a spinner, the text and a close button shown under the pointer, on the popover material.
final class ToastCardView: NSView {
    static let radius: CGFloat = 10
    static let padding: CGFloat = 12
    static let iconSize: CGFloat = 20
    static let spacing: CGFloat = 10
    static let closeSize: CGFloat = 16

    let id: Int
    var toast: Toast { didSet { show() } }
    var onClose: ((Int) -> Void)?
    var onHover: ((Int, Bool) -> Void)?

    private let material = NSVisualEffectView()
    /// The card's parts, laid out from the top: the material itself is not flipped.
    private let content = FlippedView()
    private let icon = NSImageView()
    private let spinner = NSProgressIndicator()
    private let text = NSTextField(wrappingLabelWithString: "")
    private let close = NSButton()
    private var tracking: NSTrackingArea?

    init(id: Int, toast: Toast) {
        self.id = id
        self.toast = toast
        super.init(frame: NSRect(x: 0, y: 0, width: ToastStackView.cardWidth, height: 44))
        wantsLayer = true
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.18
        layer?.shadowRadius = 10
        layer?.shadowOffset = CGSize(width: 0, height: -3)

        material.material = .popover
        material.blendingMode = .withinWindow
        material.state = .active
        material.wantsLayer = true
        material.layer?.cornerRadius = Self.radius
        material.layer?.cornerCurve = .continuous
        material.layer?.masksToBounds = true
        addSubview(material)

        icon.imageScaling = .scaleProportionallyDown
        spinner.style = .spinning
        spinner.isDisplayedWhenStopped = false
        text.isSelectable = true
        text.textColor = .labelColor
        text.drawsBackground = false
        text.isBordered = false
        close.isBordered = false
        close.bezelStyle = .regularSquare
        close.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close")
        close.imagePosition = .imageOnly
        close.contentTintColor = .secondaryLabelColor
        close.target = self
        close.action = #selector(closePressed)
        close.setAccessibilityLabel("Close")
        close.alphaValue = 0
        material.addSubview(content)
        for view in [icon, spinner, text, close] { content.addSubview(view) }

        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        show()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    private var font: NSFont {
        toast.monospaced
            ? .monospacedSystemFont(ofSize: Pane.body, weight: .regular)
            : .systemFont(ofSize: Pane.body)
    }

    /// The color the kind's icon is drawn in, at full strength.
    private var hue: NSColor {
        switch toast.tint {
        case .red: return .systemRed
        case .gray: return .systemGray
        case .amber: return .systemOrange
        case .accent: return .controlAccentColor
        case .green: return .systemGreen
        }
    }

    private func show() {
        text.stringValue = toast.text
        text.font = font
        text.maximumNumberOfLines = toast.lineLimit ?? 0
        // Words wrap in every card; a text past its line limit ends its last line in an ellipsis.
        text.lineBreakMode = .byWordWrapping
        text.cell?.wraps = true
        text.cell?.truncatesLastVisibleLine = toast.lineLimit != nil
        if let symbol = toast.symbol {
            icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 17, weight: .regular))
            icon.contentTintColor = hue
            icon.isHidden = false
            spinner.stopAnimation(nil)
            spinner.isHidden = true
        } else {
            icon.isHidden = true
            spinner.isHidden = false
            spinner.startAnimation(nil)
        }
        setAccessibilityLabel(toast.text)
        needsLayout = true
    }

    /// The text's width in a card of a width: what the padding, the icon and the close button leave.
    private func textWidth(_ width: CGFloat) -> CGFloat {
        width - 2 * Self.padding - Self.iconSize - Self.spacing - Self.closeSize - Self.spacing / 2
    }

    /// The text's height at a width, cut to its line limit.
    private func textHeight(width: CGFloat) -> CGFloat {
        let fitted = text.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude))
            .height ?? 0
        guard let limit = toast.lineLimit else { return ceil(fitted) }
        let line = NSLayoutManager().defaultLineHeight(for: font)
        return ceil(min(fitted, line * CGFloat(limit) + 2))
    }

    /// The card's height at a width.
    func height(forWidth width: CGFloat) -> CGFloat {
        max(textHeight(width: textWidth(width)), Self.iconSize) + 2 * Self.padding
    }

    override func layout() {
        super.layout()
        material.frame = bounds
        content.frame = material.bounds
        let width = textWidth(bounds.width)
        let textHeight = textHeight(width: width)
        let line = NSLayoutManager().defaultLineHeight(for: font)
        let iconY = Self.padding + max(0, (min(line, textHeight) - Self.iconSize) / 2)
        let glyph = NSRect(x: Self.padding, y: iconY, width: Self.iconSize, height: Self.iconSize)
        icon.frame = glyph
        spinner.frame = glyph
        text.preferredMaxLayoutWidth = width
        text.frame = NSRect(x: Self.padding + Self.iconSize + Self.spacing, y: Self.padding,
                            width: width, height: textHeight)
        close.frame = NSRect(x: bounds.maxX - Self.padding / 2 - Self.closeSize - 2, y: Self.padding / 2 + 2,
                             width: Self.closeSize, height: Self.closeSize)
        layer?.shadowPath = CGPath(roundedRect: bounds, cornerWidth: Self.radius, cornerHeight: Self.radius,
                                   transform: nil)
        updateBorder()
    }

    private func updateBorder() {
        guard let layer = material.layer else { return }
        layer.borderWidth = 1 / (window?.backingScaleFactor ?? 2)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer.borderColor = NSColor.separatorColor.cgColor
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateBorder()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateBorder()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        close.animator().alphaValue = 1
        onHover?(id, true)
    }

    override func mouseExited(with event: NSEvent) {
        close.animator().alphaValue = 0
        onHover?(id, false)
    }

    @objc private func closePressed() {
        onClose?(id)
    }
}
