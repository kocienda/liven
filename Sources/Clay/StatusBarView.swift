// The status bar: three cells, each a small uppercase label over its value, STATE with a dot beside its word. While a
// turn runs it reads the transcript again each second, so TIME moves.
import AppKit

public final class ClayStatusBarView: NSView {
    public let tokens: ClayTokens
    /// A model's window, for a connection that does not report one.
    public var windowSize: (String) -> Int? = { _ in nil }

    private(set) var status: ClayStatus
    private var transcript = Transcript()
    private let stateCell: Cell
    private let timeCell: Cell
    private let contextCell: Cell
    private let dot = DotView()
    private var timer: Timer?

    public init(tokens: ClayTokens = .standard) {
        self.tokens = tokens
        status = ClayStatus(Transcript())
        stateCell = Cell(label: "STATE", tokens: tokens)
        timeCell = Cell(label: "TIME", tokens: tokens)
        contextCell = Cell(label: "CONTEXT", tokens: tokens)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        stateCell.lead(with: dot)
        let row = NSStackView(views: [stateCell, timeCell, contextCell])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 20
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
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
            row.topAnchor.constraint(equalTo: rule.bottomAnchor, constant: 6),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
        ])
        dot.widthAnchor.constraint(equalToConstant: 7).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 7).isActive = true
        apply()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Shows the cells for the transcript as it now stands.
    public func show(_ transcript: Transcript, now: Date = Date()) {
        self.transcript = transcript
        status = ClayStatus(transcript, now: now, window: windowSize)
        apply()
        updateTimer()
    }

    var shown: (state: String, time: String, context: String) {
        (stateCell.value.stringValue, timeCell.value.stringValue, contextCell.value.stringValue)
    }

    private func apply() {
        stateCell.value.stringValue = status.state.word
        timeCell.value.stringValue = status.time
        contextCell.value.stringValue = status.context
        switch status.level {
        case .normal: contextCell.value.textColor = tokens.text
        case .caution: contextCell.value.textColor = tokens.caution
        case .danger: contextCell.value.textColor = tokens.danger
        }
        switch status.state {
        case .idle: dot.colour = tokens.faint
        case .sending, .waiting, .streaming, .working: dot.colour = tokens.accent
        case .done: dot.colour = tokens.good
        case .error: dot.colour = tokens.danger
        case .stopped: dot.colour = tokens.caution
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


    /// One cell: its label over its value.
    final class Cell: NSStackView {
        let value = NSTextField(labelWithString: "")

        init(label: String, tokens: ClayTokens) {
            super.init(frame: .zero)
            orientation = .vertical
            alignment = .leading
            spacing = 2
            let name = NSTextField(labelWithString: label)
            name.font = tokens.cellLabel
            name.textColor = tokens.muted
            value.font = tokens.cellValue
            value.textColor = tokens.text
            addArrangedSubview(name)
            addArrangedSubview(value)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        /// Puts `view` before the value, on its line.
        func lead(with view: NSView) {
            removeArrangedSubview(value)
            value.removeFromSuperview()
            let line = NSStackView(views: [view, value])
            line.spacing = 5
            addArrangedSubview(line)
        }
    }

    final class DotView: NSView {
        var colour: NSColor = .tertiaryLabelColor {
            didSet { needsDisplay = true }
        }

        override func draw(_ dirtyRect: NSRect) {
            colour.setFill()
            NSBezierPath(ovalIn: bounds).fill()
        }
    }
}
