// A scene's band in the Script: over the head of the shot the scene opens on, its name and its note, as the Shots
// tab's head row and the Storyboard's band show them. It is read, never edited: a scene is written in the file or
// proposed by Make Shots for Script…. The band is a view standing in the room the Script opens above that shot's
// head, and draws no section of its own; the gutter's bracket says how far the scene runs.

import AppKit
import LivenAppCore

final class ScriptSceneBandView: NSView {
    /// The band's height in the Script.
    static let height: CGFloat = 30

    private let name = NSTextField(labelWithString: "")
    private let note = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        name.font = .systemFont(ofSize: Pane.body, weight: .semibold)
        note.font = Pane.label
        note.textColor = .secondaryLabelColor
        for field in [name, note] {
            field.lineBreakMode = .byTruncatingTail
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        name.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        let row = NSStackView(views: [name, note])
        row.spacing = 8
        row.alignment = .firstBaseline
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -7),
        ])
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    func show(_ scene: ScriptHeads.SceneMark) {
        name.stringValue = scene.name
        note.stringValue = scene.note
        note.isHidden = scene.note.isEmpty
        toolTip = scene.note.isEmpty ? "Scene \(scene.name)" : "Scene \(scene.name): \(scene.note)"
        setAccessibilityLabel("Scene \(scene.name)")
    }

    /// A rule across the top that parts the scene from the one before, heavier than a shot's, over a faint ground.
    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.035).setFill()
        bounds.insetBy(dx: 0, dy: 2).fill(using: .sourceOver)
        NSColor.labelColor.withAlphaComponent(0.4).setFill()
        NSRect(x: bounds.minX, y: isFlipped ? bounds.minY + 2 : bounds.maxY - 4, width: bounds.width, height: 2).fill(using: .sourceOver)
    }
}
