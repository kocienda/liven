// The Editor Header: the strip above the middle of a scene's window, shared by its two editors, the Stage and the
// Script. At its left, Stage | Script, the editor that is up and the switch between them. At its right, the State
// control, which is the Stage's: a choice of Rest and the scene's states (`StateChoice`), and beside it a pull-down of
// the state commands: New State…, Rename State…, Delete State… and Add Go to This State, the last three for the state
// chosen. While a state is chosen on the Stage the header wears the go markers' tint, and a band between the two says
// that what is changed is kept in the state. The State control is dimmed while the Script is up, and a pile's window
// and a `.json` scene's have none; a cast member's window has no header.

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
    /// A state chosen from the choice, nil for Rest.
    var onChoose: (String?) -> Void = { _ in }
    /// A state command chosen from the pull-down.
    var onCommand: (Command) -> Void = { _ in }

    enum Command: Int, CaseIterable {
        case new, rename, delete, addGo

        var title: String {
            switch self {
            case .new: return "New State\u{2026}"
            case .rename: return "Rename State\u{2026}"
            case .delete: return "Delete State\u{2026}"
            case .addGo: return "Add Go to This State"
            }
        }

        /// Whether the command acts on the state chosen, and so waits for one.
        var needsState: Bool { self != .new }
    }

    static let height: CGFloat = 32
    /// The room either side of a segment's word in the switch.
    private static let sideBearing: CGFloat = 16

    private let editors = NSSegmentedControl(labels: [Editor.stage.title, Editor.script.title], trackingMode: .selectOne,
                                             target: nil, action: nil)
    private let choice = NSPopUpButton(frame: .zero, pullsDown: false)
    private let commands = NSPopUpButton(frame: .zero, pullsDown: true)
    private let label = NSTextField(labelWithString: "State")
    private let band = NSTextField(labelWithString: "")
    private var items: [StateChoice.Item] = []
    private var chosen: String?

    /// The editor that is up, which the switch shows.
    var editor: Editor = .stage {
        didSet { editors.selectedSegment = editor.rawValue }
    }

    /// Whether the window has a State control at all.
    var stateOffered = true {
        didSet { for v in [label, choice, commands, band] as [NSView] { v.isHidden = !stateOffered } }
    }

    /// Whether the State control takes a choice: only while the Stage is up with a scene drawn on it.
    var stateLive = true {
        didSet {
            choice.isEnabled = stateLive
            commands.isEnabled = stateLive
            label.textColor = stateLive ? .secondaryLabelColor : .tertiaryLabelColor
            showBand()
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
        // As wide as its two words and no wider: the band between it and the State control takes the room.
        // Each segment is its word with room either side of it, the two the same width.
        let words = [Editor.stage, Editor.script].map { ($0.title as NSString).size(withAttributes: [.font: Pane.label]).width }
        let segment = ((words.max() ?? 0) + 2 * Self.sideBearing).rounded(.up)
        for i in 0..<editors.segmentCount { editors.setWidth(segment, forSegment: i) }
        editors.setContentHuggingPriority(.required, for: .horizontal)
        choice.font = Pane.label
        choice.target = self
        choice.action = #selector(picked)
        commands.font = Pane.label
        commands.isBordered = false
        commands.autoenablesItems = false
        commands.addItem(withTitle: "")
        commands.item(at: 0)?.image = NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: "State Commands")
        commands.toolTip = "State Commands"
        for c in Command.allCases {
            if c == .addGo { commands.menu?.addItem(.separator()) }
            let item = NSMenuItem(title: c.title, action: #selector(command(_:)), keyEquivalent: "")
            item.target = self
            item.tag = c.rawValue
            commands.menu?.addItem(item)
        }
        label.font = .systemFont(ofSize: Pane.body, weight: .medium)
        label.textColor = .secondaryLabelColor
        band.font = Pane.caption
        band.alignment = .right
        band.lineBreakMode = .byTruncatingTail
        band.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // The band alone gives and takes room, so the State control stands at the right edge at its own width.
        band.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        for v in [label, choice, commands] as [NSView] { v.setContentHuggingPriority(.required, for: .horizontal) }
        for v in [editors, label, choice, commands, band] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            editors.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            editors.centerYAnchor.constraint(equalTo: centerYAnchor),
            commands.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            commands.centerYAnchor.constraint(equalTo: centerYAnchor),
            choice.trailingAnchor.constraint(equalTo: commands.leadingAnchor, constant: -4),
            choice.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.trailingAnchor.constraint(equalTo: choice.leadingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            band.leadingAnchor.constraint(equalTo: editors.trailingAnchor, constant: 12),
            band.trailingAnchor.constraint(equalTo: label.leadingAnchor, constant: -12),
            band.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    /// The choice's items for `file`, and the state chosen among them.
    func show(_ items: [StateChoice.Item], chosen: String?) {
        if items != self.items {
            self.items = items
            choice.removeAllItems()
            for item in items { choice.addItem(withTitle: item.title) }
        }
        self.chosen = chosen
        choice.selectItem(at: items.firstIndex(where: { $0.state == chosen }) ?? 0)
        for item in commands.menu?.items ?? [] where !item.isSeparatorItem && item.action != nil {
            item.isEnabled = !(Command(rawValue: item.tag)?.needsState ?? false) || chosen != nil
        }
        showBand()
    }

    /// The state whose picture the Stage shows now: the one chosen, while the State control is live and offered.
    private var shownState: String? { stateOffered && stateLive ? chosen : nil }

    private func showBand() {
        band.stringValue = shownState.map(StateChoice.band) ?? ""
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        (shownState == nil ? NSColor.windowBackgroundColor : TimelineRulerView.goTint.withAlphaComponent(0.22)).setFill()
        bounds.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
    }

    @objc private func switched() {
        guard let chosen = Editor(rawValue: editors.selectedSegment) else { return }
        // The switch shows the editor that is up, so it goes back until the window says the other one is.
        editors.selectedSegment = editor.rawValue
        onEditor(chosen)
    }

    @objc private func picked() {
        let i = choice.indexOfSelectedItem
        guard items.indices.contains(i) else { return }
        onChoose(items[i].state)
    }

    @objc private func command(_ sender: NSMenuItem) {
        guard let c = Command(rawValue: sender.tag) else { return }
        onCommand(c)
    }
}
