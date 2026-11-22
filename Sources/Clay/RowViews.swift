// The pieces of a transcript row: the wave under a reply in flight and the end-state line.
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

/// A reply's foot, Tug's `✓ OK • 8.4s • 18.7K tokens • ⧉ COPY`: the badge, the duration and the count, and the one
/// Copy that carries its word.
final class ClayEndLineView: NSStackView {
    private let tokens: ClayTokens
    private let mark = NSImageView()
    private let badge = NSTextField(labelWithString: "")
    private let figures = NSTextField(labelWithString: "")
    private(set) var copyButton: ClayCopyButton!
    private var copied = ""

    init(tokens: ClayTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 6
        translatesAutoresizingMaskIntoConstraints = false
        badge.font = .systemFont(ofSize: tokens.endLineSize, weight: .semibold)
        figures.font = .monospacedDigitSystemFont(ofSize: tokens.endLineSize, weight: .regular)
        figures.textColor = tokens.muted
        mark.image = ClayIcon.check.image(size: tokens.copyIconSize)
        copyButton = ClayCopyButton(.turnEnd, tokens: tokens) { [weak self] in self?.copied ?? "" }
        for view in [mark, badge, figures, copyButton] as [NSView] { addArrangedSubview(view) }
        setCustomSpacing(3, after: mark)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The words shown, without Copy, for tests and for reading.
    var shown: String { figures.stringValue.isEmpty ? badge.stringValue : "\(badge.stringValue) \(figures.stringValue)" }

    func show(_ line: ClayEndLine, copy: String) {
        badge.stringValue = line.badge.rawValue
        let colour = line.badge == .ok ? tokens.good : line.badge == .interrupted ? tokens.caution : tokens.danger
        badge.textColor = colour
        mark.contentTintColor = colour
        mark.isHidden = line.badge != .ok
        let s = ClayEndLine.separator
        figures.stringValue = "\(s) \(line.duration) \(s) \(line.tokens) tokens \(s)"
        copied = copy
    }
}
