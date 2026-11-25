// The State control at the head of the canvas: a choice of Rest and the scene's states (`StateChoice`), and, while a
// state is chosen, a band in the go markers' tint carrying the state's name and saying that what is changed is kept
// in it. Beside the choice, a pull-down of the state commands: New State…, Rename State…, Delete State… and Add Go to
// This State, the last three for the state chosen. A prop's window, a pile's and a `.json` scene's have none.

import AppKit
import LivenAppCore

final class StateBar: NSView {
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

    static let height: CGFloat = 28

    private let choice = NSPopUpButton(frame: .zero, pullsDown: false)
    private let commands = NSPopUpButton(frame: .zero, pullsDown: true)
    private let label = NSTextField(labelWithString: "State")
    private let band = NSTextField(labelWithString: "")
    private var items: [StateChoice.Item] = []
    private var chosen: String?

    override init(frame: NSRect) {
        super.init(frame: frame)
        choice.controlSize = .small
        choice.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        choice.target = self
        choice.action = #selector(picked)
        commands.controlSize = .small
        commands.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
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
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        label.textColor = .secondaryLabelColor
        band.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        band.lineBreakMode = .byTruncatingTail
        band.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for v in [label, choice, commands, band] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            choice.leadingAnchor.constraint(equalTo: label.trailingAnchor, constant: 6),
            choice.centerYAnchor.constraint(equalTo: centerYAnchor),
            commands.leadingAnchor.constraint(equalTo: choice.trailingAnchor, constant: 4),
            commands.centerYAnchor.constraint(equalTo: centerYAnchor),
            band.leadingAnchor.constraint(equalTo: commands.trailingAnchor, constant: 8),
            band.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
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
        band.stringValue = chosen.map(StateChoice.band) ?? ""
        band.textColor = chosen == nil ? .secondaryLabelColor : .labelColor
        for item in commands.menu?.items ?? [] where !item.isSeparatorItem && item.action != nil {
            item.isEnabled = !(Command(rawValue: item.tag)?.needsState ?? false) || chosen != nil
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        (chosen == nil ? NSColor.windowBackgroundColor : TimelineRulerView.goTint.withAlphaComponent(0.22)).setFill()
        bounds.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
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
