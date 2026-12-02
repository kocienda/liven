// A shot the script asks for and the movie lacks, drawn above its comment's line in the Script: a head as a shot's is,
// but dashed and read-only, since nothing of it is in the movie yet, with its kind, name and note as the comment says
// them and Make Shot, which makes it and takes the comment out of the script.

import AppKit
import LivenAppCore
import LivenKit

final class PendingShotHeadView: NSView {
    /// Make Shot pressed, for the comment this head shows.
    var onMake: (ScriptShotComments.Pending) -> Void = { _ in }

    private(set) var pending: ScriptShotComments.Pending?
    private let kind = NSTextField(labelWithString: "")
    private let name = NSTextField(labelWithString: "")
    private let note = NSTextField(labelWithString: "")
    private let make = NSButton(title: ScriptShotComments.makeTitle, target: nil, action: nil)

    override init(frame: NSRect) {
        super.init(frame: frame)
        kind.font = Pane.label
        kind.textColor = .secondaryLabelColor
        name.font = Pane.title
        note.font = Pane.label
        note.textColor = .secondaryLabelColor
        note.lineBreakMode = .byTruncatingTail
        note.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        note.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        make.bezelStyle = .push
        make.controlSize = .small
        make.target = self
        make.action = #selector(pressedMake(_:))
        for v in [kind, name, make] as [NSView] {
            v.setContentHuggingPriority(.required, for: .horizontal)
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let stack = NSStackView(views: [kind, name, note, make])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        stack.distribution = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -3),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show(_ pending: ScriptShotComments.Pending) {
        self.pending = pending
        kind.stringValue = pending.kind ?? Breakdown.Kind.scene.rawValue
        name.stringValue = pending.name
        note.stringValue = pending.note
        toolTip = "A shot this comment asks for, which the movie does not have yet"
        make.toolTip = "Make the shot over the paragraph after the comment, and take the comment out"
    }

    override func draw(_ dirtyRect: NSRect) {
        let box = bounds.insetBy(dx: 0.5, dy: 4.5).offsetBy(dx: 0, dy: -3)
        let path = NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6)
        NSColor.quaternaryLabelColor.withAlphaComponent(0.04).setFill()
        path.fill()
        NSColor.separatorColor.setStroke()
        path.lineWidth = 1
        path.setLineDash([4, 3], count: 2, phase: 0)
        path.stroke()
    }

    @objc private func pressedMake(_ sender: Any?) {
        guard let pending else { return }
        onMake(pending)
    }
}
