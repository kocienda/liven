// The pieces of a transcript row: the wave under a reply in flight and the end-state line.
import AppKit

/// Tug's three-bar wave, its loop run by a timer while it is in a window and running.
final class UnderlingWaveView: NSView {
    var state: UnderlingWave.State = .running {
        didSet {
            guard state != oldValue else { return }
            updateTimer()
            needsDisplay = true
        }
    }

    private let tokens: UnderlingTokens
    private let size: CGFloat
    private var timer: Timer?
    private var started = Date()

    init(tokens: UnderlingTokens, size: CGFloat = 12) {
        self.tokens = tokens
        self.size = size
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .vertical)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var intrinsicContentSize: NSSize {
        NSSize(width: (size * UnderlingWave.across).rounded(.up), height: size)
    }

    var isAnimating: Bool { timer != nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTimer()
    }

    private func updateTimer() {
        let run = state == .running && window != nil
        if run, timer == nil {
            started = Date()
            let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.needsDisplay = true }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !run {
            timer?.invalidate()
            timer = nil
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let color = state == .aborted ? tokens.danger : tokens.wave
        color.setFill()
        let bar = size * UnderlingWave.barWidth
        let pitch = bar * (1 + UnderlingWave.gap)
        let elapsed = Date().timeIntervalSince(started)
        let radius = min(size / 16, bar / 2)
        for index in 0..<3 {
            let height = size * UnderlingWave.scale(index, state: state, elapsed: elapsed)
            let rect = NSRect(x: CGFloat(index) * pitch, y: (bounds.height - height) / 2, width: bar, height: height)
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
        }
    }
}

/// A reply's foot, Tug's `✓ OK • 8.4s • 18.7K tokens • ⧉ COPY`: the badge, the duration and the count, and the one
/// Copy that carries its word, each an item of its own with a dot between and room on both sides of it.
final class UnderlingEndLineView: NSStackView {
    private let tokens: UnderlingTokens
    private let mark = NSImageView()
    private let badge = NSTextField(labelWithString: "")
    private let duration = NSTextField(labelWithString: "")
    private let count = NSTextField(labelWithString: "")
    private(set) var copyButton: UnderlingCopyButton!
    private var copied = ""

    init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = tokens.endLineGap
        translatesAutoresizingMaskIntoConstraints = false
        badge.font = .systemFont(ofSize: tokens.endLineSize, weight: .semibold)
        mark.image = UnderlingIcon.check.image(size: tokens.copyIconSize)
        copyButton = UnderlingCopyButton(.turnEnd, tokens: tokens) { [weak self] in self?.copied ?? "" }
        for view in [mark, badge, dot(), duration, dot(), count, dot(), copyButton] as [NSView] { addArrangedSubview(view) }
        for figure in [duration, count] {
            figure.font = .monospacedDigitSystemFont(ofSize: tokens.endLineSize, weight: .regular)
            figure.textColor = tokens.muted
            figure.isSelectable = true
        }
        setCustomSpacing(4, after: mark)
        // The button brings its own room for its rollover's ground.
        setCustomSpacing(tokens.endLineGap - 4, after: arrangedSubviews[arrangedSubviews.count - 2])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The dot between two items.
    private func dot() -> NSTextField {
        let dot = NSTextField(labelWithString: UnderlingEndLine.separator)
        dot.font = .systemFont(ofSize: tokens.endLineSize)
        dot.textColor = tokens.faint
        return dot
    }

    /// The words shown, without Copy, for tests and for reading.
    var shown: String {
        let s = UnderlingEndLine.separator
        return "\(badge.stringValue) \(s) \(duration.stringValue) \(s) \(count.stringValue) \(s)"
    }

    func show(_ line: UnderlingEndLine, copy: String) {
        badge.stringValue = line.badge.rawValue
        let color = line.badge == .ok ? tokens.good : line.badge == .interrupted ? tokens.interrupted : tokens.danger
        badge.textColor = color
        mark.contentTintColor = color
        mark.isHidden = line.badge != .ok
        duration.stringValue = line.duration
        count.stringValue = "\(line.tokens) tokens"
        copied = copy
    }
}

/// The divider a compaction leaves in a reply: a rule on each side of `Compacted · before → after`, in the end line's
/// size and the muted tone.
final class UnderlingCompactionView: NSStackView {
    private let label = NSTextField(labelWithString: "")

    init(tokens: UnderlingTokens) {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .centerY
        spacing = tokens.endLineGap
        translatesAutoresizingMaskIntoConstraints = false
        label.font = .monospacedDigitSystemFont(ofSize: tokens.endLineSize, weight: .regular)
        label.textColor = tokens.muted
        label.isSelectable = true
        label.setContentHuggingPriority(.required, for: .horizontal)
        let rules = [NSBox(), NSBox()]
        for rule in rules {
            rule.boxType = .custom
            rule.borderWidth = 0
            rule.fillColor = tokens.rule
            rule.translatesAutoresizingMaskIntoConstraints = false
            rule.heightAnchor.constraint(equalToConstant: 1).isActive = true
            rule.setContentHuggingPriority(.defaultLow, for: .horizontal)
        }
        for view in [rules[0], label, rules[1]] { addArrangedSubview(view) }
        rules[0].widthAnchor.constraint(equalTo: rules[1].widthAnchor).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The words shown, for tests and for reading.
    var shown: String { label.stringValue }

    func show(before: Int?, after: Int?) {
        label.stringValue = UnderlingCompactionLine.text(before: before, after: after)
    }
}

/// A prompt's foot: the one Copy that carries its word, so the prompt is copied apart from the reply under it.
final class UnderlingPromptFootView: NSStackView {
    private(set) var copyButton: UnderlingCopyButton!
    private var copied = ""

    init(tokens: UnderlingTokens) {
        super.init(frame: .zero)
        orientation = .horizontal
        translatesAutoresizingMaskIntoConstraints = false
        copyButton = UnderlingCopyButton(.prompt, tokens: tokens) { [weak self] in self?.copied ?? "" }
        addArrangedSubview(copyButton)
        // The button brings its own room for its rollover's ground; pull it back to the body's edge.
        edgeInsets = NSEdgeInsets(top: 0, left: -4, bottom: 0, right: 0)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(copy: String) {
        copied = copy
    }
}
