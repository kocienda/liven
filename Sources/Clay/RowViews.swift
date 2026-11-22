// The pieces of a transcript row: the wave under a reply in flight, the end-state line, and the one-line rows a
// reply's thinking and tool calls are drawn as.
import AppKit

/// Tug's three-bar wave, its loop run by a timer while it is in a window and running.
final class ClayWaveView: NSView {
    var state: ClayWave.State = .running {
        didSet {
            guard state != oldValue else { return }
            updateTimer()
            needsDisplay = true
        }
    }

    private let tokens: ClayTokens
    private let size: CGFloat
    private var timer: Timer?
    private var started = Date()

    init(tokens: ClayTokens, size: CGFloat = 16) {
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
        NSSize(width: (size * ClayWave.across).rounded(.up), height: size)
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
        let colour = state == .aborted ? tokens.danger : tokens.accent
        colour.setFill()
        let bar = size * ClayWave.barWidth
        let pitch = bar * (1 + ClayWave.gap)
        let elapsed = Date().timeIntervalSince(started)
        let radius = min(size / 16, bar / 2)
        for index in 0..<3 {
            let height = size * ClayWave.scale(index, state: state, elapsed: elapsed)
            let rect = NSRect(x: CGFloat(index) * pitch, y: (bounds.height - height) / 2, width: bar, height: height)
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
        }
    }
}

/// A row's foot: the badge, the duration and the count, and Copy; on the user's row, the badge and Copy.
final class ClayEndLineView: NSStackView {
    private let tokens: ClayTokens
    private let badge = NSTextField(labelWithString: "")
    private let figures = NSTextField(labelWithString: "")
    private let copyButton = NSButton(title: "Copy", target: nil, action: nil)
    private var copied = ""

    init(tokens: ClayTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 6
        translatesAutoresizingMaskIntoConstraints = false
        badge.font = .systemFont(ofSize: tokens.stampSize, weight: .semibold)
        figures.font = .monospacedDigitSystemFont(ofSize: tokens.stampSize, weight: .regular)
        figures.textColor = tokens.muted
        copyButton.bezelStyle = .inline
        copyButton.controlSize = .small
        copyButton.font = .systemFont(ofSize: tokens.stampSize)
        copyButton.target = self
        copyButton.action = #selector(copyTurn)
        for view in [badge, figures, copyButton] { addArrangedSubview(view) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The words shown, without Copy, for tests and for reading.
    var shown: String { figures.stringValue.isEmpty ? badge.stringValue : "\(badge.stringValue) \(figures.stringValue)" }

    func show(_ line: ClayEndLine, copy: String) {
        badge.stringValue = line.badge.rawValue
        badge.textColor = line.badge == .ok ? tokens.good : line.badge == .interrupted ? tokens.caution : tokens.danger
        let s = ClayEndLine.separator
        figures.stringValue = "\(s) \(line.duration) \(s) \(line.tokens) tokens \(s)"
        copied = copy
    }

    /// The user's row: a plain OK and Copy.
    func showSent(copy: String) {
        badge.stringValue = ClayEndLine.Badge.ok.rawValue
        badge.textColor = tokens.muted
        figures.stringValue = ClayEndLine.separator
        copied = copy
    }

    @objc func copyTurn() {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(copied, forType: .string)
    }
}

/// One line of a reply: a state dot and words, for a tool call or for thinking. It does not open.
final class ClayHeaderLineView: NSView {
    enum Dot: Equatable { case running, done, failed, none }

    private let tokens: ClayTokens
    private let label = NSTextField(labelWithString: "")
    private(set) var dot: Dot = .none

    init(tokens: ClayTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: tokens.bodySize - 1)
        label.textColor = tokens.muted
        label.lineBreakMode = .byTruncatingMiddle
        label.translatesAutoresizingMaskIntoConstraints = false
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            label.topAnchor.constraint(equalTo: topAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var text: String { label.stringValue }

    func show(_ text: String, dot: Dot) {
        if label.stringValue != text { label.stringValue = text }
        if self.dot != dot {
            self.dot = dot
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let colour: NSColor
        switch dot {
        case .running: colour = tokens.accent
        case .done: colour = tokens.good
        case .failed: colour = tokens.danger
        case .none: colour = tokens.faint
        }
        colour.setFill()
        let side: CGFloat = 6
        NSBezierPath(ovalIn: NSRect(x: 2, y: (bounds.height - side) / 2, width: side, height: side)).fill()
    }
}
