// The panel that sets a conversation's model, effort and mode, Tug's three controls in AppKit: the summary as it
// stands over a line saying what the panel applies to; the models in a list, each its name over its description with
// a check on the one chosen, the older versions folded behind Show Older Models; the effort on a stepped slider
// ticked at only the levels the model takes, its description under it; and the mode as five radio buttons, each with
// its description beside it and, for Bypass, a warning under them. Settings ▸ AI shows it as the defaults; the
// entry's chip opens it in a sheet for the scene. For the Anthropic API it shows the model and the effort alone. Its
// logic is `AISettings`.

import AppKit
import LivenAppCore

final class AIConfigPanel: NSView, NSTableViewDataSource, NSTableViewDelegate {
    /// A choice was made: the settings as they now stand.
    var onChange: ((AISettings) -> Void)?
    private(set) var value: AISettings
    private(set) var catalog: [ModelChoice]
    /// Whether the mode is offered: Claude Code's, not the API's.
    let showsMode: Bool
    /// Whether a model the list does not know takes every effort level: the API's, whose models all take one; for
    /// Claude Code an unknown model takes none.
    let unknownTakesEffort: Bool

    static let width: CGFloat = 330
    private static let rowHeight: CGFloat = 36
    private static let visibleRows: CGFloat = 5.5

    private let summary = NSTextField(labelWithString: "")
    private let caption: NSTextField
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private let older = NSButton(title: AIPanelText.showOlder, target: nil, action: nil)
    private let effortHeader = AIConfigPanel.header("Effort")
    private let slider = NSSlider()
    private let ticks = NSStackView()
    private let effortNote: NSTextField
    private let modeHeader = AIConfigPanel.header("Mode")
    /// One radio button per mode, in `PermissionMode.allCases`' order, each beside its description.
    private var modeButtons: [NSButton] = []
    private let modeGrid = NSGridView()
    private let warning: NSTextField

    private var showingOlder = false
    /// Set while the list is filled from the value, when a selection the table makes on its own is no choice: with
    /// empty selection not allowed it selects the first row as it loads, which would otherwise replace the model.
    private var reloading = false
    private var rows: [ModelChoice] = []
    private var levels: [Effort] = []

    init(value: AISettings, catalog: [ModelChoice], caption text: String, showsMode: Bool = true, unknownTakesEffort: Bool = false) {
        self.value = value
        self.catalog = catalog
        self.showsMode = showsMode
        self.unknownTakesEffort = unknownTakesEffort
        caption = Self.note(text)
        effortNote = Self.note("")
        warning = Self.note("")
        super.init(frame: .zero)
        build()
        reload()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Shows other settings or another list, as the defaults or the handshake changed them; the same ones change
    /// nothing, so a list being scrolled stays where it is.
    func show(_ value: AISettings, catalog: [ModelChoice]) {
        guard value != self.value || catalog != self.catalog else { return }
        self.value = value
        self.catalog = catalog
        reload()
    }

    // MARK: Building

    private static func header(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        field.textColor = .secondaryLabelColor
        return field
    }

    private static func note(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.textColor = .secondaryLabelColor
        field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        field.preferredMaxLayoutWidth = width
        field.isSelectable = false
        return field
    }

    private func build() {
        summary.font = .systemFont(ofSize: 15, weight: .semibold)
        summary.lineBreakMode = .byTruncatingTail

        let column = NSTableColumn(identifier: .init("model"))
        column.width = Self.width - 4
        table.addTableColumn(column)
        table.headerView = nil
        table.rowHeight = Self.rowHeight
        table.intercellSpacing = NSSize(width: 0, height: 0)
        table.style = .plain
        table.usesAlternatingRowBackgroundColors = false
        table.dataSource = self
        table.delegate = self
        table.allowsEmptySelection = false
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.autohidesScrollers = true

        older.bezelStyle = .inline
        older.controlSize = .small
        older.target = self
        older.action = #selector(toggleOlder)

        slider.target = self
        slider.action = #selector(effortMoved)
        slider.allowsTickMarkValuesOnly = true
        slider.tickMarkPosition = .below
        ticks.orientation = .horizontal
        ticks.distribution = .equalSpacing

        for mode in PermissionMode.allCases {
            let button = NSButton(radioButtonWithTitle: mode.title, target: self, action: #selector(modeChosen(_:)))
            button.setAccessibilityHelp(mode.description)
            let note = Self.note(mode.description)
            note.preferredMaxLayoutWidth = 0
            note.maximumNumberOfLines = 1
            note.lineBreakMode = .byTruncatingTail
            modeButtons.append(button)
            modeGrid.addRow(with: [button, note])
        }
        modeGrid.rowSpacing = 5
        modeGrid.columnSpacing = 10
        modeGrid.rowAlignment = .firstBaseline
        warning.textColor = .systemOrange

        let stack = NSStackView(views: [summary, caption, Self.header("Model"), scroll, older,
                                        effortHeader, slider, ticks, effortNote, modeHeader, modeGrid, warning])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.setCustomSpacing(12, after: caption)
        stack.setCustomSpacing(12, after: older)
        stack.setCustomSpacing(12, after: effortNote)
        stack.setCustomSpacing(0, after: slider)
        stack.setCustomSpacing(8, after: modeHeader)
        stack.setCustomSpacing(8, after: modeGrid)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            widthAnchor.constraint(equalToConstant: Self.width),
            scroll.widthAnchor.constraint(equalToConstant: Self.width),
            scroll.heightAnchor.constraint(equalToConstant: Self.rowHeight * Self.visibleRows + 2),
            slider.widthAnchor.constraint(equalToConstant: Self.width),
            ticks.widthAnchor.constraint(equalToConstant: Self.width),
            modeGrid.widthAnchor.constraint(lessThanOrEqualToConstant: Self.width),
            summary.widthAnchor.constraint(lessThanOrEqualToConstant: Self.width),
        ])
    }

    // MARK: Showing

    private func reload() {
        let fold = ModelCatalog.fold(catalog)
        let chosenIsOlder = fold.older.contains { $0.value == value.model }
        if chosenIsOlder { showingOlder = true }
        rows = fold.current + (showingOlder ? fold.older : [])
        // A model chosen that the list does not name, such as one kept from before it was fetched, stays shown.
        if !rows.contains(where: { $0.value == value.model }) {
            rows.insert(ModelChoice(value: value.model, displayName: value.model), at: 0)
        }
        older.isHidden = fold.older.isEmpty
        older.title = showingOlder ? AIPanelText.hideOlder : AIPanelText.showOlder
        older.isEnabled = !chosenIsOlder || !showingOlder
        reloading = true
        table.reloadData()
        if let index = rows.firstIndex(where: { $0.value == value.model }) {
            table.selectRowIndexes([index], byExtendingSelection: false)
        }
        reloading = false
        showEffort()
        showMode()
        showSummary()
    }

    private func showSummary() {
        summary.stringValue = value.summary(in: catalog, mode: showsMode)
    }

    /// The levels the model takes, as the list says, or every level for a model it does not know when that is how
    /// this connection's models are.
    private var offered: [Effort] {
        if let row = value.row(in: catalog) { return row.effortLevels }
        return unknownTakesEffort ? Effort.allCases : []
    }

    private func showEffort() {
        levels = offered
        let hidden = levels.isEmpty
        for view in [effortHeader, slider, ticks, effortNote] { view.isHidden = hidden }
        guard !hidden else { return }
        let level = Effort.clamp(value.effort, to: levels) ?? levels[0]
        slider.minValue = 0
        slider.maxValue = Double(max(0, levels.count - 1))
        slider.numberOfTickMarks = levels.count
        slider.isEnabled = levels.count > 1
        slider.doubleValue = Double(levels.firstIndex(of: level) ?? 0)
        for view in ticks.arrangedSubviews { view.removeFromSuperview() }
        for (i, l) in levels.enumerated() {
            let label = NSTextField(labelWithString: l.title)
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize - 1, weight: l == level ? .semibold : .regular)
            label.textColor = l == level ? .labelColor : .secondaryLabelColor
            label.alignment = i == 0 ? .left : (i == levels.count - 1 ? .right : .center)
            ticks.addArrangedSubview(label)
        }
        effortNote.stringValue = level.description
    }

    private func showMode() {
        for view in [modeHeader, modeGrid, warning] { view.isHidden = !showsMode }
        guard showsMode else { return }
        for (mode, button) in zip(PermissionMode.allCases, modeButtons) { button.state = mode == value.mode ? .on : .off }
        warning.stringValue = value.mode.warning ?? ""
        warning.isHidden = value.mode.warning == nil
    }

    private func changed() {
        showSummary()
        onChange?(value)
    }

    // MARK: Choosing

    @objc private func toggleOlder() {
        showingOlder.toggle()
        reload()
    }

    @objc private func effortMoved() {
        let index = Int(slider.doubleValue.rounded())
        guard levels.indices.contains(index), levels[index] != value.effort else { return }
        value.effort = levels[index]
        showEffort()
        changed()
    }

    @objc private func modeChosen(_ sender: NSButton) {
        guard let index = modeButtons.firstIndex(of: sender) else { return }
        value.mode = PermissionMode.allCases[index]
        showMode()
        changed()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: ModelCell.identifier, owner: self) as? ModelCell ?? ModelCell()
        let model = rows[row]
        cell.show(name: model.value == "default" && model.title != ModelCatalog.unknown.title ? "Default · \(model.title)" : model.title,
                  detail: model.subtitle, chosen: model.value == value.model)
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let index = table.selectedRow
        guard !reloading, rows.indices.contains(index), rows[index].value != value.model else { return }
        value.choose(rows[index].value, in: catalog)
        table.reloadData(forRowIndexes: IndexSet(integersIn: 0..<rows.count), columnIndexes: [0])
        showEffort()
        changed()
    }
}

/// One model's row: its name over its description, with a check when it is the one chosen.
private final class ModelCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("ModelCell")
    private let name = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")
    private let check = NSImageView()

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        name.font = .systemFont(ofSize: NSFont.systemFontSize)
        name.lineBreakMode = .byTruncatingTail
        detail.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        detail.textColor = .secondaryLabelColor
        detail.lineBreakMode = .byTruncatingTail
        check.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: "Chosen")
        check.symbolConfiguration = .init(pointSize: 11, weight: .semibold)
        check.contentTintColor = .controlAccentColor
        let words = NSStackView(views: [name, detail])
        words.orientation = .vertical
        words.alignment = .leading
        words.spacing = 0
        for view in [words, check] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            check.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            check.centerYAnchor.constraint(equalTo: centerYAnchor),
            check.widthAnchor.constraint(equalToConstant: 14),
            words.leadingAnchor.constraint(equalTo: check.trailingAnchor, constant: 6),
            words.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            words.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(name text: String, detail description: String?, chosen: Bool) {
        name.stringValue = text
        detail.stringValue = description ?? ""
        detail.isHidden = description?.isEmpty ?? true
        check.isHidden = !chosen
    }
}

/// The panel as a sheet on the document window, for the scene's own settings: Cancel leaves them, OK keeps them.
final class AIConfigSheet: NSWindowController {
    private let panel: AIConfigPanel
    private var done: ((AISettings?) -> Void)?

    init(value: AISettings, catalog: [ModelChoice], kind: AIConnectionKind) {
        panel = AIConfigPanel(value: value, catalog: catalog, caption: AIPanelText.scene,
                              showsMode: kind == .claudeCode, unknownTakesEffort: kind == .anthropicAPI)
        let window = NSPanel(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        super.init(window: window)
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancelled))
        cancel.keyEquivalent = "\u{1b}"
        let ok = NSButton(title: "OK", target: self, action: #selector(accepted))
        ok.keyEquivalent = "\r"
        let buttons = NSStackView(views: [cancel, ok])
        buttons.spacing = 8
        let content = NSView()
        for view in [panel, buttons] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            panel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            panel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            buttons.topAnchor.constraint(equalTo: panel.bottomAnchor, constant: 20),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            ok.widthAnchor.constraint(equalTo: cancel.widthAnchor),
            ok.widthAnchor.constraint(greaterThanOrEqualToConstant: 72),
        ])
        window.contentView = content
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Shows the sheet on `parent`; `done` hears the settings chosen, or nil for Cancel.
    func begin(on parent: NSWindow, done: @escaping (AISettings?) -> Void) {
        guard let window else { return }
        self.done = done
        window.layoutIfNeeded()
        window.setContentSize(window.contentView?.fittingSize ?? .zero)
        parent.beginSheet(window)
    }

    private func end(_ value: AISettings?) {
        guard let window else { return }
        window.sheetParent?.endSheet(window)
        let done = self.done
        self.done = nil
        done?(value)
    }

    @objc private func cancelled() { end(nil) }
    @objc private func accepted() { end(panel.value) }
}
