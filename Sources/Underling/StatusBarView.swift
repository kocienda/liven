// The status bar: Tug's Z2 with three cells, centered in the bar. Each cell is its label in small spaced capitals set
// in a bracket, a rule running out either side with a tick down at each end, over its value, bold and centered.
// CONTEXT's window is muted after its slash, and STATE's word stands between two ring-and-dot indicators. Each cell's
// width is fixed in zeros (`UnderlingStatusCell`), so a value that changes never nudges its neighbor. While a turn runs the
// bar reads the transcript again each second, so TIME moves.
import AppKit

public final class UnderlingStatusBarView: NSView {
    public let tokens: UnderlingTokens
    /// A model's window, for a connection that does not report one.
    public var windowSize: (String) -> Int? = { _ in nil }
    /// A click on CONTEXT; none leaves the cell a plain one.
    public var onContextClick: (() -> Void)? {
        didSet { cells[.context]?.toolTip = onContextClick == nil ? nil : contextHelp }
    }
    /// What CONTEXT's tooltip says while a click on it does something.
    public var contextHelp: String? {
        didSet { if onContextClick != nil { cells[.context]?.toolTip = contextHelp } }
    }
    /// The menu a right-click or Control-click on CONTEXT shows; none shows no menu.
    public var contextMenu: (() -> NSMenu?)? {
        didSet { cells[.context]?.onMenu = contextMenu }
    }

    private(set) var status: UnderlingStatus
    private var transcript = Transcript()
    private(set) var cells: [UnderlingStatusCell: Cell] = [:]
    private let leading = IndicatorView()
    private let trailing = IndicatorView()
    private var timer: Timer?

    public init(tokens: UnderlingTokens = .standard) {
        self.tokens = tokens
        status = UnderlingStatus(Transcript())
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let zero = tokens.cellZero
        var views: [NSView] = []
        for kind in UnderlingStatusCell.allCases {
            let cell = Cell(kind, width: kind.width(tokens.cellWidths, zero: zero), tokens: tokens)
            cells[kind] = cell
            views.append(cell)
        }
        cells[.state]?.flank(leading, trailing)
        cells[.context]?.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(contextClicked)))
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = tokens.cellGap
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        let rule = NSBox()
        rule.boxType = .separator
        rule.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rule)
        NSLayoutConstraint.activate([
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.topAnchor.constraint(equalTo: topAnchor),
            row.centerXAnchor.constraint(equalTo: centerXAnchor),
            row.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            row.topAnchor.constraint(equalTo: rule.bottomAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
        apply()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func contextClicked() { onContextClick?() }

    /// Shows the cells for the transcript as it now stands.
    public func show(_ transcript: Transcript, now: Date = Date()) {
        self.transcript = transcript
        status = UnderlingStatus(transcript, now: now, window: windowSize)
        apply()
        updateTimer()
    }

    var shown: (state: String, time: String, context: String) {
        (cells[.state]!.value.stringValue, cells[.time]!.value.stringValue, cells[.context]!.value.stringValue)
    }

    /// The least width a bar drawn with `tokens` shows all three cells at: the cells, their gaps and its margins.
    public nonisolated static func leastWidth(_ tokens: UnderlingTokens = .standard) -> CGFloat {
        (UnderlingStatusCell.all(tokens.cellWidths, zero: tokens.cellZero, gap: tokens.cellGap) + 16).rounded(.up)
    }

    /// Each cell's width as drawn.
    var cellWidths: [UnderlingStatusCell: CGFloat] {
        cells.mapValues { $0.fittingSize.width }
    }

    public override func layout() {
        super.layout()
        let shown = UnderlingStatusCell.shown(in: bounds.width - 16, widths: tokens.cellWidths, zero: tokens.cellZero,
                                         gap: tokens.cellGap)
        for (kind, cell) in cells { cell.isHidden = !shown.contains(kind) }
    }

    private func apply() {
        cells[.state]?.value.stringValue = status.state.word
        cells[.time]?.value.stringValue = status.time
        let parts = UnderlingStatus.contextParts(status.context)
        let figure: NSColor
        switch status.level {
        case .normal: figure = tokens.text
        case .caution: figure = tokens.caution
        case .danger: figure = tokens.danger
        }
        let words = NSMutableAttributedString(string: parts.used, attributes: [.font: tokens.cellValue, .foregroundColor: figure])
        if let window = parts.window {
            words.append(NSAttributedString(string: window, attributes: [.font: tokens.cellValue, .foregroundColor: tokens.muted]))
        }
        cells[.context]?.value.attributedStringValue = words
        let color: NSColor
        switch status.state {
        case .idle: color = tokens.faint
        case .sending, .waiting, .streaming, .working: color = tokens.accent
        case .done: color = tokens.good
        case .error: color = tokens.danger
        case .stopped: color = tokens.danger
        }
        for indicator in [leading, trailing] {
            indicator.color = color
            indicator.active = status.state.isActive
        }
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTimer()
    }

    private func updateTimer() {
        let run = status.state.isActive && window != nil
        if run, timer == nil {
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.show(self.transcript)
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !run {
            timer?.invalidate()
            timer = nil
        }
    }

    /// One cell: the bracketed label over its value, both a fixed width.
    final class Cell: NSView {
        let kind: UnderlingStatusCell
        let value = NSTextField(labelWithString: "")
        /// The cell's menu, asked for when it is shown.
        var onMenu: (() -> NSMenu?)?
        private let bracket: BracketView
        private let line = NSStackView()

        init(_ kind: UnderlingStatusCell, width: CGFloat, tokens: UnderlingTokens) {
            self.kind = kind
            bracket = BracketView(label: kind.rawValue, tokens: tokens)
            super.init(frame: .zero)
            translatesAutoresizingMaskIntoConstraints = false
            value.font = tokens.cellValue
            value.textColor = tokens.text
            value.alignment = .center
            value.lineBreakMode = .byClipping
            value.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            line.orientation = .horizontal
            line.distribution = .equalCentering
            line.addArrangedSubview(value)
            for view in [bracket, line] as [NSView] {
                view.translatesAutoresizingMaskIntoConstraints = false
                addSubview(view)
            }
            NSLayoutConstraint.activate([
                widthAnchor.constraint(equalToConstant: width),
                bracket.leadingAnchor.constraint(equalTo: leadingAnchor),
                bracket.trailingAnchor.constraint(equalTo: trailingAnchor),
                bracket.topAnchor.constraint(equalTo: topAnchor),
                line.leadingAnchor.constraint(equalTo: leadingAnchor),
                line.trailingAnchor.constraint(equalTo: trailingAnchor),
                line.topAnchor.constraint(equalTo: bracket.bottomAnchor, constant: 2),
                line.heightAnchor.constraint(equalToConstant: 18),
                line.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func menu(for event: NSEvent) -> NSMenu? { onMenu?() ?? super.menu(for: event) }

        /// Puts an indicator at each end of the value's line, the value centered between them.
        func flank(_ start: NSView, _ end: NSView) {
            line.distribution = .equalSpacing
            line.insertArrangedSubview(start, at: 0)
            line.addArrangedSubview(end)
            line.edgeInsets = NSEdgeInsets(top: 0, left: 2, bottom: 0, right: 2)
        }
    }

    /// The label in its bracket: a rule from each edge to the label, a tick down at each end.
    final class BracketView: NSView {
        private let tokens: UnderlingTokens
        private let words: NSAttributedString

        init(label: String, tokens: UnderlingTokens) {
            self.tokens = tokens
            words = NSAttributedString(string: label, attributes: [
                .font: tokens.cellLabel,
                .foregroundColor: tokens.muted,
                .kern: tokens.cellLabelSize * tokens.cellLabelTracking,
            ])
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override var isFlipped: Bool { true }

        override var intrinsicContentSize: NSSize {
            NSSize(width: NSView.noIntrinsicMetric, height: ceil(words.size().height) + tokens.cellTick / 2)
        }

        override func draw(_ dirtyRect: NSRect) {
            let size = words.size()
            // The tracking after the last letter is not part of the word's width.
            let width = size.width - tokens.cellLabelSize * tokens.cellLabelTracking
            let mid = (ceil(size.height) / 2).rounded() + 0.5
            let left = ((bounds.width - width) / 2).rounded()
            words.draw(at: NSPoint(x: left, y: 0))
            let pad: CGFloat = 4
            // Each side is one L, stroked as one path: the tick and the rule meet in a square corner, painted once,
            // with nothing above the rule. Two filled rects overlapped at the corner and doubled its tone.
            tokens.rule.withAlphaComponent(0.55).setStroke()
            let foot = mid - 0.5 + tokens.cellTick
            for (edge, end) in [(CGFloat(0.5), max(0.5, left - pad)),
                                (bounds.width - 0.5, min(bounds.width - 0.5, left + width + pad))] {
                let path = NSBezierPath()
                path.lineWidth = 1
                path.lineCapStyle = .butt
                path.lineJoinStyle = .miter
                path.move(to: NSPoint(x: edge, y: foot))
                path.line(to: NSPoint(x: edge, y: mid))
                path.line(to: NSPoint(x: end, y: mid))
                path.stroke()
            }
        }
    }

    /// A ring with a dot in it, in the state's color; the dot pulses while a turn runs.
    final class IndicatorView: NSView {
        var color: NSColor = .tertiaryLabelColor {
            didSet { needsDisplay = true }
        }
        var active = false {
            didSet { if active != oldValue { updatePulse() } }
        }
        private var timer: Timer?
        private var phase: CGFloat = 1

        override init(frame: NSRect) {
            super.init(frame: frame)
            translatesAutoresizingMaskIntoConstraints = false
            widthAnchor.constraint(equalToConstant: 12).isActive = true
            heightAnchor.constraint(equalToConstant: 12).isActive = true
        }

        convenience init() { self.init(frame: .zero) }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updatePulse()
        }

        private func updatePulse() {
            let run = active && window != nil
            if run, timer == nil {
                let started = Date()
                let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                    let t = Date().timeIntervalSince(started)
                    self?.phase = CGFloat(0.65 + 0.35 * cos(t * .pi / 0.6))
                    self?.needsDisplay = true
                }
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
            } else if !run {
                timer?.invalidate()
                timer = nil
                phase = 1
                needsDisplay = true
            }
        }

        override func draw(_ dirtyRect: NSRect) {
            let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1))
            ring.lineWidth = 1.5
            color.withAlphaComponent(0.5).setStroke()
            ring.stroke()
            color.withAlphaComponent(phase).setFill()
            NSBezierPath(ovalIn: bounds.insetBy(dx: 3.5, dy: 3.5)).fill()
        }
    }
}
