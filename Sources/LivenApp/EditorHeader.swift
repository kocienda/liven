// The Editor Header: the strip above the middle of a scene's window, shared by its two editors, the Stage and the
// Script. At its left, Stage | Script, the editor that is up and the switch between them. The states themselves are
// chosen and made in the Property Inspector's States section; while one is shown on the Stage the header wears the go
// markers' tint, and a band at its right says that what is changed is kept in the state, so that is seen with the
// section closed or scrolled away. A click on the band opens the section. A cast member's window has no header.

import AppKit
import LivenAppCore

final class EditorHeader: NSView {
    /// One of the two editors the header switches between.
    enum Editor: Int {
        case stage, script

        var title: String { self == .stage ? "Stage" : "Script" }
    }

    /// An editor chosen in the switch.
    var onEditor: (Editor) -> Void = { _ in }
    /// The band clicked, to open the States section.
    var onBand: () -> Void = {}

    /// The top rail's height, which the sidebar's tabs and the inspector's head share.
    static let height = Pane.rail
    /// The room either side of a segment's word in the switch.
    private static let sideBearing: CGFloat = 16

    private let editors = NSSegmentedControl(labels: [Editor.stage.title, Editor.script.title], trackingMode: .selectOne,
                                             target: nil, action: nil)
    private let band = Band(labelWithString: "")

    /// The editor that is up, which the switch shows.
    var editor: Editor = .stage {
        didSet { editors.selectedSegment = editor.rawValue }
    }

    /// The state whose picture the Stage shows (`StateChoice.shown`), nil at Rest and under the Script.
    var state: String? {
        didSet {
            guard state != oldValue else { return }
            band.stringValue = state.map(StateChoice.band) ?? ""
            band.toolTip = state == nil ? nil : "Show the States section"
            window?.invalidateCursorRects(for: band)
            needsDisplay = true
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        editors.font = Pane.label
        editors.target = self
        editors.action = #selector(switched)
        editors.selectedSegment = editor.rawValue
        editors.refusesFirstResponder = true
        editors.toolTip = "Show the Stage or the Script"
        // As wide as its two words and no wider: the band beside it takes the room.
        // Each segment is its word with room either side of it, the two the same width.
        let words = [Editor.stage, Editor.script].map { ($0.title as NSString).size(withAttributes: [.font: Pane.label]).width }
        let segment = ((words.max() ?? 0) + 2 * Self.sideBearing).rounded(.up)
        for i in 0..<editors.segmentCount { editors.setWidth(segment, forSegment: i) }
        editors.setContentHuggingPriority(.required, for: .horizontal)
        band.font = Pane.caption
        band.alignment = .right
        band.lineBreakMode = .byTruncatingTail
        band.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        band.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        band.onClick = { [weak self] in
            guard let self, self.state != nil else { return }
            self.onBand()
        }
        for v in [editors, band] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            editors.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Pane.railInset),
            editors.centerYAnchor.constraint(equalTo: centerYAnchor),
            band.leadingAnchor.constraint(equalTo: editors.trailingAnchor, constant: 12),
            band.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Pane.railInset),
            band.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        if state != nil {
            TimelineRulerView.goTint.withAlphaComponent(0.22).setFill()
            bounds.fill(using: .sourceOver)
        }
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
    }

    @objc private func switched() {
        guard let chosen = Editor(rawValue: editors.selectedSegment) else { return }
        // The switch shows the editor that is up, so it goes back until the window says the other one is.
        editors.selectedSegment = editor.rawValue
        onEditor(chosen)
    }

    /// The band's words, which a click on opens the States section while they say anything.
    private final class Band: NSTextField {
        var onClick: () -> Void = {}

        override func mouseDown(with event: NSEvent) { onClick() }

        override func resetCursorRects() {
            if !stringValue.isEmpty { addCursorRect(bounds, cursor: .pointingHand) }
        }
    }
}
