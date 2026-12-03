// The Editor Header: the strip above the middle of a scene's window, shared by its editors, the Stage, the Script and,
// for a movie with shots, the Storyboard. At its left, Stage | Script | Storyboard, the editor that is up and the switch
// between them, the third segment there only while the scene is a movie with shots. The states themselves are
// chosen and made in the Property Inspector's States section; while one is shown on the Stage the header wears the go
// markers' tint, and a band at its right says that what is changed is kept in the state, so that is seen with the
// section closed or scrolled away. A click on the band opens the section. While the Script is up, the header's right
// holds the Script's face and size, which are the app's and the same in every window; under the Stage it holds the
// Stage's zoom, as Final Cut Pro's viewer does, the percentage shown with Fit and the levels under it; under the
// Storyboard it holds none of these. A cast member's window has no header.

import AppKit
import LivenAppCore

final class EditorHeader: NSView {
    /// One of the editors the header switches between.
    enum Editor: Int, CaseIterable {
        case stage, script, storyboard

        var title: String {
            switch self {
            case .stage: return "Stage"
            case .script: return "Script"
            case .storyboard: return "Storyboard"
            }
        }
    }

    /// An editor chosen in the switch.
    var onEditor: (Editor) -> Void = { _ in }
    /// The band clicked, to open the States section.
    var onBand: () -> Void = {}
    /// A face or a size chosen for the Script.
    var onScriptText: (ScriptText) -> Void = { _ in }
    /// A zoom chosen for the Stage.
    var onZoom: (StageZoom) -> Void = { _ in }

    /// The top rail's height, which the sidebar's tabs and the inspector's head share.
    static let height = Pane.rail
    /// The room either side of a segment's word in the switch.
    private static let sideBearing: CGFloat = 16

    private let editors = NSSegmentedControl(labels: [Editor.stage.title, Editor.script.title], trackingMode: .selectOne,
                                             target: nil, action: nil)
    private let band = Band(labelWithString: "")
    private let face = NSPopUpButton(frame: .zero, pullsDown: false)
    private let size = NSPopUpButton(frame: .zero, pullsDown: false)
    private static let sizes = Array(ScriptText.sizes)
    private let zoomMenu = NSPopUpButton(frame: .zero, pullsDown: true)
    /// The band's right edge: at the zoom while it shows, else at the header's edge.
    private var bandToZoom: NSLayoutConstraint!
    private var bandToEdge: NSLayoutConstraint!

    /// The editor that is up, which the switch shows.
    var editor: Editor = .stage {
        didSet {
            editors.selectedSegment = editor.rawValue
            for control in [face, size] { control.isHidden = editor != .script }
            band.isHidden = editor != .stage
            zoomMenu.isHidden = editor != .stage
            bandToZoom.isActive = editor == .stage
            bandToEdge.isActive = editor != .stage
        }
    }

    /// Whether the switch offers the Storyboard (`StateChoice.storyboarded`): its third segment, there or gone.
    var storyboarded = false {
        didSet {
            guard storyboarded != oldValue else { return }
            editors.segmentCount = storyboarded ? 3 : 2
            layoutSegments()
            editors.selectedSegment = editor.rawValue
        }
    }

    /// The Script's face and size, which the two pop-ups show.
    var scriptText = ScriptText() {
        didSet { showScriptText() }
    }

    private func showScriptText() {
        face.selectItem(at: ScriptFace.allCases.firstIndex(of: scriptText.face) ?? 0)
        size.selectItem(at: Self.sizes.firstIndex(of: scriptText.size) ?? 0)
    }

    /// The Stage's zoom and the percentage it shows, which the zoom pop-up's title and check show.
    var zoom: (StageZoom, Double) = (.fit, 100) {
        didSet { showZoom() }
    }

    private func showZoom() {
        zoomMenu.setTitle(StageZoom.title(zoom.1))
        for item in zoomMenu.itemArray.dropFirst() {
            let level = item.representedObject as? Double
            item.state = (level == nil && item.action != nil && zoom.0 == .fit) || level.map { zoom.0 == .percent($0) } == true ? .on : .off
        }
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
        editors.toolTip = "Show the Stage, the Script or the Storyboard"
        layoutSegments()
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
        face.addItems(withTitles: ScriptFace.allCases.map(\.title))
        face.toolTip = "The Script's font"
        face.setAccessibilityLabel("Script font")
        size.addItems(withTitles: Self.sizes.map { "\($0) pt" })
        size.toolTip = "The Script's text size"
        size.setAccessibilityLabel("Script text size")
        for control in [face, size] {
            control.font = Pane.label
            control.target = self
            control.action = #selector(choseScriptText)
            control.refusesFirstResponder = true
            control.isHidden = true
            control.setContentHuggingPriority(.required, for: .horizontal)
        }
        showScriptText()
        // A pull-down: its first item is its title, the percentage shown; then Fit and the levels.
        zoomMenu.addItem(withTitle: "")
        let fit = NSMenuItem(title: "Fit", action: #selector(choseZoom(_:)), keyEquivalent: "")
        fit.target = self
        zoomMenu.menu?.addItem(fit)
        zoomMenu.menu?.addItem(.separator())
        for level in StageZoom.levels {
            let item = NSMenuItem(title: StageZoom.title(level), action: #selector(choseZoom(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = level
            zoomMenu.menu?.addItem(item)
        }
        zoomMenu.font = Pane.label
        zoomMenu.isBordered = false
        zoomMenu.refusesFirstResponder = true
        zoomMenu.toolTip = "The Stage's zoom"
        zoomMenu.setAccessibilityLabel("Stage zoom")
        zoomMenu.setContentHuggingPriority(.required, for: .horizontal)
        zoomMenu.setContentCompressionResistancePriority(.required, for: .horizontal)
        showZoom()
        for v in [editors, band, face, size, zoomMenu] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            editors.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Pane.railInset),
            editors.centerYAnchor.constraint(equalTo: centerYAnchor),
            band.leadingAnchor.constraint(equalTo: editors.trailingAnchor, constant: 12),
            band.centerYAnchor.constraint(equalTo: centerYAnchor),
            zoomMenu.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Pane.railInset),
            zoomMenu.centerYAnchor.constraint(equalTo: centerYAnchor),
            size.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Pane.railInset),
            size.centerYAnchor.constraint(equalTo: centerYAnchor),
            face.trailingAnchor.constraint(equalTo: size.leadingAnchor, constant: -8),
            face.centerYAnchor.constraint(equalTo: centerYAnchor),
            face.leadingAnchor.constraint(greaterThanOrEqualTo: editors.trailingAnchor, constant: 12),
        ])
        bandToZoom = band.trailingAnchor.constraint(equalTo: zoomMenu.leadingAnchor, constant: -12)
        bandToEdge = band.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Pane.railInset)
        bandToZoom.isActive = true
    }

    /// As wide as its words and no wider: the band beside it takes the room. Each segment is its word with room either
    /// side of it, all the same width, the widest word's, so the switch does not change its segments' widths when the
    /// third comes or goes.
    private func layoutSegments() {
        let words = Editor.allCases.map { ($0.title as NSString).size(withAttributes: [.font: Pane.label]).width }
        let segment = ((words.max() ?? 0) + 2 * Self.sideBearing).rounded(.up)
        for i in 0..<editors.segmentCount {
            editors.setLabel(Editor.allCases[i].title, forSegment: i)
            editors.setWidth(segment, forSegment: i)
        }
        editors.invalidateIntrinsicContentSize()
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

    @objc private func choseScriptText() {
        let chosen = ScriptText(face: ScriptFace.allCases[max(face.indexOfSelectedItem, 0)],
                                size: Self.sizes[max(size.indexOfSelectedItem, 0)])
        guard chosen != scriptText else { return }
        scriptText = chosen
        onScriptText(chosen)
    }

    @objc private func choseZoom(_ sender: NSMenuItem) {
        onZoom((sender.representedObject as? Double).map(StageZoom.percent) ?? .fit)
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
