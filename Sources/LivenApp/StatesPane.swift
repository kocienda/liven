// The Property Inspector's States section: Rest, then each state the scene writes in the file's order, one row each
// (`StateChoice.items`). The selected row is the state the Stage shows, and a click on a row chooses it; a double-click
// on a state's name renames it in place. Under the rows, a foot of + (New State…), − (Delete State…) and Add Go to
// This State, the last two for the state chosen, each the `StateCommands` edit the window makes as one undo step.
// While the section takes no choice (the Script is up, or nothing is drawn) it shows the states dimmed.

import AppKit
import LivenAppCore

final class StatesPane: NSView {
    /// A command of the foot.
    enum Command { case new, delete, addGo }

    /// A row clicked: its state, nil for Rest.
    var onChoose: (String?) -> Void = { _ in }
    /// A command of the foot pressed.
    var onCommand: (Command) -> Void = { _ in }
    /// A state's name typed over in its row: the old name and the new, for the window to rename or refuse.
    var onRename: (String, String) -> Void = { _, _ in }

    private static let rowHeight: CGFloat = 22

    private let list = NSStackView()
    private let plusMinus = NSSegmentedControl(images: [NSImage(systemSymbolName: "plus", accessibilityDescription: "New State")!,
                                                        NSImage(systemSymbolName: "minus", accessibilityDescription: "Delete State")!],
                                               trackingMode: .momentary, target: nil, action: nil)
    private let addGo = NSButton(title: "Add Go to This State", target: nil, action: nil)
    private var items: [StateChoice.Item] = []
    private var rows: [Row] = []
    private var chosen: String?
    private var live = true

    override init(frame: NSRect) {
        super.init(frame: frame)
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 0
        plusMinus.target = self
        plusMinus.action = #selector(pressedPlusMinus)
        plusMinus.setToolTip("New State\u{2026}", forSegment: 0)
        plusMinus.setToolTip("Delete State\u{2026}", forSegment: 1)
        plusMinus.refusesFirstResponder = true
        addGo.font = Pane.label
        addGo.target = self
        addGo.action = #selector(pressedAddGo)
        addGo.toolTip = "Add a go to this state at the playhead"
        let foot = NSStackView(views: [plusMinus, NSView(), addGo])
        foot.orientation = .horizontal
        foot.distribution = .fill
        let stack = NSStackView(views: [list, sized(foot, Pane.content, nil)])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = Pane.rowGap
        stack.edgeInsets = NSEdgeInsets(top: Pane.bodyTop, left: Pane.margin, bottom: Pane.bottom, right: Pane.margin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        setAccessibilityLabel("States")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    /// The rows for the scene's states, the one chosen selected, and whether the section takes a choice now.
    func show(_ items: [StateChoice.Item], chosen: String?, live: Bool) {
        if items != self.items {
            self.items = items
            rows.forEach { $0.removeFromSuperview() }
            rows = items.map { item in
                let row = Row(item: item, pane: self)
                list.addArrangedSubview(sized(row, Pane.content, Self.rowHeight))
                return row
            }
        }
        self.chosen = chosen
        self.live = live
        let selected = StateChoice.row(of: chosen, in: items)
        for (i, row) in rows.enumerated() { row.show(selected: i == selected, live: live) }
        plusMinus.setEnabled(live, forSegment: 0)
        plusMinus.setEnabled(live && chosen != nil, forSegment: 1)
        addGo.isEnabled = live && chosen != nil
    }

    fileprivate func clicked(_ row: Row, count: Int) {
        guard live else { return }
        if count == 2, StateChoice.renames(row.item), row.item.state == chosen {
            row.beginRenaming()
        } else if count == 1 {
            onChoose(row.item.state)
        }
    }

    fileprivate func renamed(_ row: Row, to typed: String) {
        guard let old = row.item.state else { return }
        let name = typed.trimmingCharacters(in: .whitespaces)
        row.show(selected: row.item.state == chosen, live: live)
        if name != old { onRename(old, name) }
    }

    @objc private func pressedPlusMinus() {
        onCommand(plusMinus.selectedSegment == 0 ? .new : .delete)
    }

    @objc private func pressedAddGo() { onCommand(.addGo) }

    /// One row: a state's name, selected where it is the state shown, and typed over in place to rename it.
    fileprivate final class Row: NSView, NSTextFieldDelegate {
        let item: StateChoice.Item
        private weak var pane: StatesPane?
        private let name = NSTextField(labelWithString: "")
        private var selected = false
        private var live = true
        private var renaming = false

        init(item: StateChoice.Item, pane: StatesPane) {
            self.item = item
            self.pane = pane
            super.init(frame: .zero)
            name.font = Pane.label
            name.stringValue = item.title
            name.lineBreakMode = .byTruncatingTail
            name.delegate = self
            name.translatesAutoresizingMaskIntoConstraints = false
            addSubview(name)
            NSLayoutConstraint.activate([
                name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
                name.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
                name.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
            setAccessibilityLabel(item.title)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override var isFlipped: Bool { true }

        func show(selected: Bool, live: Bool) {
            self.selected = selected
            self.live = live
            if !renaming {
                name.stringValue = item.title
                name.textColor = !live ? .tertiaryLabelColor : selected ? .alternateSelectedControlTextColor : .labelColor
            }
            setAccessibilitySelected(selected)
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            guard selected, !renaming else { return }
            (live ? NSColor.selectedContentBackgroundColor : NSColor.unemphasizedSelectedContentBackgroundColor).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        }

        override func mouseDown(with event: NSEvent) {
            guard !renaming else { return super.mouseDown(with: event) }
            pane?.clicked(self, count: event.clickCount)
        }

        override func accessibilityPerformPress() -> Bool {
            pane?.clicked(self, count: 1)
            return true
        }

        /// The name made a field to type over, all of it selected.
        func beginRenaming() {
            renaming = true
            name.isEditable = true
            name.isBezeled = true
            name.drawsBackground = true
            name.textColor = .labelColor
            needsDisplay = true
            window?.makeFirstResponder(name)
            name.currentEditor()?.selectAll(nil)
        }

        private func endRenaming() {
            renaming = false
            name.isEditable = false
            name.isBezeled = false
            name.drawsBackground = false
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard renaming else { return }
            let typed = name.stringValue
            endRenaming()
            pane?.renamed(self, to: typed)
        }

        /// Escape puts the name back and types nothing.
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
            name.stringValue = item.title
            endRenaming()
            window?.makeFirstResponder(nil)
            pane?.renamed(self, to: item.title)
            return true
        }
    }
}
