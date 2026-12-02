// The sidebar's Breakdown tab: a scene's shots as a list, one row a shot in the video's order, read fresh from the
// drawing every time it is shown. A row says the shot's number, kind, name and length, what it shows, the first words
// spoken in it, and how far it has come: proposed, drawn or timed. Each scene's head stands over its run of shots, a
// row that is read and never selected. Selecting a row chooses its shot, and the row of the shot under the playhead
// carries a small mark. A movie with no shots says so in one line.
//
// A row's kind, name and note are fields, and so are the fields its kind alone has (a split's side, a pip's corner,
// inset and window, an overlay's scrim) and the length of a shot that adds its own time; the buttons at
// the foot add a shot, remove the selected ones, split the chosen one at the playhead and move the selected ones up
// or down. The rules are `BreakdownList`'s and `BreakdownEditing`'s in LivenAppCore; this view draws rows and
// forwards the selection and each change, which the window makes.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class BreakdownPanel: NSView, NSTableViewDataSource, NSTableViewDelegate {
    static let margin: CGFloat = 12
    /// The bar at the panel's foot, which holds the list's edits over the Play Shot Only switch over the summary
    /// line.
    static let footer: CGFloat = 112
    /// A row's height: its three lines and the room around them.
    static let rowHeight: CGFloat = 86
    /// A scene's head: its name and note over its shots and length.
    static let sceneHeight: CGFloat = 44
    private static let cellID = NSUserInterfaceItemIdentifier("shot-row")
    private static let sceneID = NSUserInterfaceItemIdentifier("scene-row")

    /// A change typed or chosen in a shot's row.
    enum Change {
        case kind(Breakdown.Kind)
        case name(String)
        case note(String)
        case side(Breakdown.Side)
        case length(Double)
        case corner(Breakdown.Corner)
        case inset(Double)
        case window(Breakdown.Window)
        case scrim(Double)
    }

    /// The rows selected changed by the user's hand: the shots' names, in the list's order.
    var onSelect: ([String]) -> Void = { _ in }
    /// The Play Shot Only switch was pressed.
    var onPlayShotOnly: () -> Void = {}
    /// A row's field ended its edit: the shot's name and the change.
    var onEdit: (String, Change) -> Void = { _, _ in }
    /// The foot's buttons: add a shot, remove the selected shots, split the chosen one at the playhead, and move the
    /// selected ones up (-1) or down (1).
    var onAdd: () -> Void = {}
    var onRemove: () -> Void = {}
    var onSplit: () -> Void = {}
    var onMove: (Int) -> Void = { _ in }
    /// Make Breakdown for Script… pressed, in the empty tab or the foot.
    var onMake: () -> Void = {}

    private let scroll = NSScrollView()
    private let table = NSTableView()
    private let summary = NSTextField(labelWithString: "")
    private let empty = NSTextField(wrappingLabelWithString: "This movie has no breakdown. A breakdown holds a whole video as shots, proposed from its script.")
    private let make = NSButton(title: BreakdownForScript.title, target: nil, action: nil)
    private let again = NSButton(title: BreakdownForScript.title, target: nil, action: nil)
    private let footRule = NSBox()
    private let shotOnly = NSButton(checkboxWithTitle: "Play Shot Only", target: nil, action: nil)
    private let add = BreakdownPanel.button("plus", "Add Shot")
    private let remove = BreakdownPanel.button("minus", "Remove Shot")
    private let split = BreakdownPanel.button("scissors", "Split at Playhead")
    private let up = BreakdownPanel.button("arrow.up", "Move Shot Up")
    private let down = BreakdownPanel.button("arrow.down", "Move Shot Down")

    private var rows: [BreakdownList.Row] = []
    /// What the table draws: each scene's head and each shot's row, in order.
    private var lines: [BreakdownList.Line] = []
    /// The place among the shots of the shot under the playhead.
    private var current: Int?
    private var grayed = false
    /// True while the panel sets the table's selection itself, which is not the user choosing.
    private var selecting = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("shot"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.rowHeight = Self.rowHeight
        table.intercellSpacing = NSSize(width: 0, height: 0)
        table.allowsMultipleSelection = true
        table.allowsEmptySelection = true
        table.style = .fullWidth
        table.backgroundColor = .clear
        table.gridStyleMask = .solidHorizontalGridLineMask
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityLabel("Shots")
        // A row dragged to the prompt is its shot's mention.
        table.setDraggingSourceOperationMask(.copy, forLocal: true)
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false

        summary.font = Pane.caption
        summary.textColor = .secondaryLabelColor
        summary.lineBreakMode = .byTruncatingTail
        summary.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        empty.font = Pane.label
        empty.textColor = .secondaryLabelColor
        empty.alignment = .center
        footRule.boxType = .separator
        shotOnly.font = Pane.label
        shotOnly.target = self
        shotOnly.action = #selector(pressedShotOnly(_:))
        shotOnly.toolTip = "Play runs inside the selected shot, and Loop repeats it."
        let edits = NSStackView(views: [add, remove, split, up, down])
        edits.spacing = 6
        for button in [make, again] {
            button.bezelStyle = .rounded
            button.font = Pane.label
            button.target = self
            button.action = #selector(pressedMake(_:))
        }
        again.toolTip = "Proposes shots again from the script, keeping the shots as they stand; with shots selected, for their stretch of the script alone."
        for (button, action) in [(add, #selector(pressedAdd(_:))), (remove, #selector(pressedRemove(_:))), (split, #selector(pressedSplit(_:))),
                                 (up, #selector(pressedUp(_:))), (down, #selector(pressedDown(_:)))] {
            button.target = self
            button.action = action
        }

        for v in [scroll, empty, make, footRule, edits, again, shotOnly, summary] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: footRule.topAnchor),
            footRule.leadingAnchor.constraint(equalTo: leadingAnchor),
            footRule.trailingAnchor.constraint(equalTo: trailingAnchor),
            footRule.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.footer),
            edits.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            edits.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -98),
            again.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            again.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Self.margin),
            again.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -70),
            shotOnly.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            shotOnly.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Self.margin),
            shotOnly.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -42),
            summary.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            summary.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Self.margin),
            summary.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -15),
            empty.bottomAnchor.constraint(equalTo: scroll.centerYAnchor, constant: -6),
            empty.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2 * Self.margin),
            empty.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2 * Self.margin),
            make.topAnchor.constraint(equalTo: scroll.centerYAnchor, constant: 6),
            make.centerXAnchor.constraint(equalTo: centerXAnchor),
        ])
        show(rows: [], chosen: [], current: nil, grayed: false)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    /// A borderless symbol button of the foot bar.
    private static func button(_ symbol: String, _ label: String) -> NSButton {
        let b = NSButton()
        b.isBordered = false
        b.imagePosition = .imageOnly
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
        b.contentTintColor = .secondaryLabelColor
        b.toolTip = label
        b.setAccessibilityLabel(label)
        return b
    }

    /// Shows the shots: the rows under their scenes, the names selected, the place of the shot under the playhead, and
    /// whether the list is the last one read from a file that no longer reads. Only the rows that changed are drawn
    /// again.
    func show(rows new: [BreakdownList.Row], scenes: [BreakdownList.SceneRow] = [], chosen: [String], current now: Int?, grayed gray: Bool) {
        let old = rows, oldLines = lines, was = current, wasGray = grayed
        rows = new
        lines = BreakdownList.lines(shots: new.count, scenes: scenes)
        current = now
        grayed = gray
        selecting = true
        defer { selecting = false }
        if oldLines != lines || wasGray != gray {
            table.reloadData()
        } else {
            let changed = IndexSet(new.indices.filter { new[$0] != old[$0] || ($0 == was) != ($0 == now) }.compactMap(line(ofShot:)))
            if !changed.isEmpty { table.reloadData(forRowIndexes: changed, columnIndexes: [0]) }
        }
        let wanted = Set(chosen)
        let picked = IndexSet(new.indices.filter { wanted.contains(new[$0].name) }.compactMap(line(ofShot:)))
        if table.selectedRowIndexes != picked { table.selectRowIndexes(picked, byExtendingSelection: false) }
        empty.isHidden = !new.isEmpty
        make.isHidden = !new.isEmpty
        again.isHidden = new.isEmpty
        scroll.isHidden = new.isEmpty
        summary.stringValue = new.isEmpty ? "" : BreakdownList.summary(new, scenes: scenes.count)
        summary.toolTip = summary.stringValue
        table.alphaValue = gray ? 0.5 : 1
        showButtons()
    }

    /// The table's row of the shot at `index` among the shots.
    private func line(ofShot index: Int) -> Int? { lines.firstIndex(of: .shot(index)) }

    /// The shot a table row draws, by its place among the shots; nil for a scene's head.
    private func shot(atLine line: Int) -> Int? {
        guard lines.indices.contains(line), case .shot(let i) = lines[line] else { return nil }
        return i
    }

    /// The shots selected, by their places among the shots.
    private var pickedShots: [Int] { table.selectedRowIndexes.compactMap(shot(atLine:)) }

    /// The foot's buttons, live by the selection: Remove and the moves for one row or more, Split for one, Move Up
    /// not for the first row and Move Down not for the last. A list that no longer reads is not edited.
    private func showButtons() {
        let picked = pickedShots
        add.isEnabled = !grayed
        remove.isEnabled = !grayed && !picked.isEmpty
        split.isEnabled = !grayed && picked.count == 1
        up.isEnabled = !grayed && !picked.isEmpty && !picked.contains(0)
        down.isEnabled = !grayed && !picked.isEmpty && !picked.contains(rows.count - 1)
    }

    /// The Play Shot Only switch as the window has it: on or off, and live while one shot is selected.
    func show(playShotOnly on: Bool, enabled: Bool) {
        shotOnly.state = on ? .on : .off
        shotOnly.isEnabled = enabled
    }

    @objc private func pressedShotOnly(_ sender: Any?) {
        onPlayShotOnly()
    }

    @objc private func pressedAdd(_ sender: Any?) { onAdd() }
    @objc private func pressedRemove(_ sender: Any?) { onRemove() }
    @objc private func pressedSplit(_ sender: Any?) { onSplit() }
    @objc private func pressedUp(_ sender: Any?) { onMove(-1) }
    @objc private func pressedDown(_ sender: Any?) { onMove(1) }
    @objc private func pressedMake(_ sender: Any?) { onMake() }

    /// The shot under the playhead moved: its row takes the mark and the row that had it gives it up.
    func show(current now: Int?) {
        guard now != current else { return }
        let changed = IndexSet([current, now].compactMap { $0 }.compactMap(line(ofShot:)))
        current = now
        if !changed.isEmpty { table.reloadData(forRowIndexes: changed, columnIndexes: [0]) }
    }

    func numberOfRows(in tableView: NSTableView) -> Int { lines.count }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> (any NSPasteboardWriting)? {
        guard let i = shot(atLine: row), rows.indices.contains(i) else { return nil }
        return UnderlingMentions.item(for: "#" + rows[i].name)
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let i = shot(atLine: row), rows.indices.contains(i) else {
            guard lines.indices.contains(row), case .scene(let scene) = lines[row] else { return nil }
            let head = (tableView.makeView(withIdentifier: Self.sceneID, owner: self) as? SceneHeadRowView) ?? SceneHeadRowView()
            head.identifier = Self.sceneID
            head.show(scene)
            return head
        }
        let cell = (tableView.makeView(withIdentifier: Self.cellID, owner: self) as? ShotRowView) ?? ShotRowView()
        cell.identifier = Self.cellID
        cell.show(rows[i], current: i == current)
        cell.isEnabled = !grayed
        cell.onEdit = { [weak self] name, change in self?.onEdit(name, change) }
        return cell
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        shot(atLine: row) == nil ? Self.sceneHeight : Self.rowHeight
    }

    func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool { shot(atLine: row) == nil }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { shot(atLine: row) != nil }

    func tableViewSelectionDidChange(_ notification: Notification) {
        showButtons()
        guard !selecting else { return }
        onSelect(pickedShots.filter { rows.indices.contains($0) }.map { rows[$0].name })
    }
}

/// A scene's head over its shots: its name, its note, and its shots by number with its length. It is read, never
/// selected: a scene is written in the file or proposed by Make Breakdown for Script…, not edited here.
private final class SceneHeadRowView: NSTableCellView {
    private let name = NSTextField(labelWithString: "")
    private let note = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        name.font = .systemFont(ofSize: Pane.body, weight: .semibold)
        note.font = Pane.label
        note.textColor = .secondaryLabelColor
        detail.font = Pane.caption
        detail.textColor = .secondaryLabelColor
        for field in [name, note] {
            field.lineBreakMode = .byTruncatingTail
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        detail.setContentHuggingPriority(.required, for: .horizontal)
        let top = NSStackView(views: [name, note])
        top.spacing = 8
        let stack = NSStackView(views: [top, detail])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: BreakdownPanel.margin),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -BreakdownPanel.margin),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    func show(_ scene: BreakdownList.SceneRow) {
        name.stringValue = scene.name
        note.stringValue = scene.note
        note.isHidden = scene.note.isEmpty
        detail.stringValue = BreakdownList.detail(of: scene)
        toolTip = scene.note.isEmpty ? scene.name : "\(scene.name): \(scene.note)"
        setAccessibilityLabel("Scene \(scene.name)")
    }
}

/// One shot's row: its number, kind, name and length; what it shows, and the fields its kind alone has; then its
/// first words and its stage. Its kind, name, note and kind's fields take edits, and its length where the shot adds
/// its own time; each sends
/// its change when its edit ends and shows the file's value again, so a change that is refused leaves the row true.
private final class ShotRowView: NSTableCellView {
    var onEdit: (String, BreakdownPanel.Change) -> Void = { _, _ in }
    /// False for a list that no longer reads: the fields show and take nothing.
    var isEnabled = true { didSet { showEnabled() } }

    private var row: BreakdownList.Row?
    private let mark = NSImageView()
    private let number = NSTextField(labelWithString: "")
    private let kind = NSPopUpButton()
    private let name = ShotRowView.field("Name")
    private let length = ShotRowView.field("Length")
    private let note = ShotRowView.field("Note")
    private let side = ShotKindFields()
    private let words = NSTextField(labelWithString: "")
    private let stage = StageTag()

    override init(frame: NSRect) {
        super.init(frame: frame)
        mark.image = NSImage(systemSymbolName: "play.fill", accessibilityDescription: "The playhead is in this shot")?
            .withSymbolConfiguration(.init(pointSize: 7, weight: .regular))
        mark.contentTintColor = .controlAccentColor
        number.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .regular)
        number.textColor = .secondaryLabelColor
        number.alignment = .right
        kind.addItems(withTitles: Breakdown.Kind.allCases.map(\.rawValue))
        kind.controlSize = .regular
        kind.font = Pane.label
        kind.setAccessibilityLabel("Kind")
        kind.target = self
        kind.action = #selector(choseKind(_:))
        name.font = Pane.title
        name.action = #selector(typedName(_:))
        length.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .regular)
        length.textColor = .secondaryLabelColor
        length.alignment = .right
        length.action = #selector(typedLength(_:))
        note.font = Pane.label
        note.placeholderString = "What this shot shows"
        note.action = #selector(typedNote(_:))
        for field in [name, length, note] { field.target = self }
        side.onChange = { [weak self] change in self?.send(change) }
        words.font = Pane.caption
        words.textColor = .secondaryLabelColor
        words.lineBreakMode = .byTruncatingTail
        for field in [name, note, words] { field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) }
        for v in [length, stage, side, kind, number] as [NSView] {
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
            v.setContentHuggingPriority(.required, for: .horizontal)
        }

        for v in [mark, number, kind, name, length, note, side, words, stage] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        let m = BreakdownPanel.margin
        NSLayoutConstraint.activate([
            // The first line: the number, the kind, the name, and the length at the trailing edge.
            kind.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            mark.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            mark.centerYAnchor.constraint(equalTo: kind.centerYAnchor),
            number.leadingAnchor.constraint(equalTo: leadingAnchor, constant: m),
            number.widthAnchor.constraint(equalToConstant: 18),
            number.firstBaselineAnchor.constraint(equalTo: kind.firstBaselineAnchor),
            kind.leadingAnchor.constraint(equalTo: number.trailingAnchor, constant: 6),
            name.leadingAnchor.constraint(equalTo: kind.trailingAnchor, constant: 6),
            name.firstBaselineAnchor.constraint(equalTo: kind.firstBaselineAnchor),
            length.leadingAnchor.constraint(greaterThanOrEqualTo: name.trailingAnchor, constant: 6),
            length.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -m),
            length.firstBaselineAnchor.constraint(equalTo: kind.firstBaselineAnchor),
            // A field that takes typing has no width of its own: the length keeps a fixed one, and the name and the
            // note take the room that is left.
            length.widthAnchor.constraint(equalToConstant: 60),
            fill(length.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: 6)),
            fill(note.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -m)),
            // The second: what the shot shows, and the fields its kind alone has.
            note.leadingAnchor.constraint(equalTo: kind.leadingAnchor),
            note.topAnchor.constraint(equalTo: kind.bottomAnchor, constant: 7),
            side.leadingAnchor.constraint(greaterThanOrEqualTo: note.trailingAnchor, constant: 6),
            side.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -m),
            side.centerYAnchor.constraint(equalTo: note.centerYAnchor),
            note.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -m),
            // The third: the first words, and the stage at the trailing edge.
            words.leadingAnchor.constraint(equalTo: kind.leadingAnchor),
            words.topAnchor.constraint(equalTo: note.bottomAnchor, constant: 7),
            stage.leadingAnchor.constraint(greaterThanOrEqualTo: words.trailingAnchor, constant: 6),
            stage.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -m),
            stage.centerYAnchor.constraint(equalTo: words.centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    /// A constraint that gives a field the room left over, yielding to whatever else needs it.
    private func fill(_ constraint: NSLayoutConstraint) -> NSLayoutConstraint {
        constraint.priority = .defaultLow
        return constraint
    }

    /// A field of the row: plain text on the row's ground, which takes typing and sends when its edit ends.
    private static func field(_ label: String) -> NSTextField {
        let field = NSTextField(string: "")
        field.isBordered = false
        field.drawsBackground = false
        field.isEditable = true
        field.lineBreakMode = .byTruncatingTail
        field.cell?.usesSingleLineMode = true
        field.cell?.sendsActionOnEndEditing = true
        field.setAccessibilityLabel(label)
        return field
    }

    func show(_ row: BreakdownList.Row, current: Bool) {
        self.row = row
        mark.isHidden = !current
        number.stringValue = "\(row.number)"
        kind.selectItem(withTitle: row.kind.rawValue)
        name.stringValue = row.name
        // A shot whose cue lands on no word says so in the caution tone, with why under the pointer.
        name.textColor = row.broken == nil ? .labelColor : .systemOrange
        name.toolTip = row.broken
        length.stringValue = BreakdownList.lengthText(row.length)
        length.toolTip = row.given == nil ? "This shot runs from its words to the next shot's." : "The seconds this shot adds to the video."
        note.stringValue = row.note
        note.toolTip = row.note.isEmpty ? nil : row.note
        side.show(row)
        if row.broken != nil {
            words.stringValue = "Its words are gone"
        } else if !row.firstWords.isEmpty {
            words.stringValue = "“\(row.firstWords)”"
        } else if let given = row.given {
            words.stringValue = "adds \(BreakdownList.lengthText(given))"
        } else {
            words.stringValue = ""
        }
        words.toolTip = row.broken ?? words.stringValue
        // A shot whose words were rewritten after the take shows its stage in the caution tone, and says why.
        stage.show(row.stage, help: row.wantsTake ? BreakdownList.wantsTakeHelp : BreakdownList.help(for: row.stage, kind: row.kind),
                   caution: row.wantsTake)
        setAccessibilityLabel("Shot \(row.number), \(row.name), \(row.kind.rawValue), \(row.stage.rawValue)")
        showEnabled()
    }

    private func showEnabled() {
        kind.isEnabled = isEnabled
        side.isEnabled = isEnabled
        for field in [name, note] {
            field.isEditable = isEnabled
            field.isSelectable = isEnabled
        }
        // Only a shot that adds its own time has a length to type.
        length.isEditable = isEnabled && row?.given != nil
        length.isSelectable = length.isEditable
    }

    /// The row shows the file's values again, then the change is sent: where it is made the list is read again and
    /// shows it, and where it is refused the row is already true.
    private func send(_ change: BreakdownPanel.Change) {
        guard let row else { return }
        show(row, current: !mark.isHidden)
        onEdit(row.name, change)
    }

    @objc private func choseKind(_ sender: Any?) {
        guard let row, let chosen = kind.titleOfSelectedItem.flatMap(Breakdown.Kind.init(rawValue:)), chosen != row.kind else { return }
        send(.kind(chosen))
    }

    @objc private func typedName(_ sender: Any?) {
        guard let row else { return }
        let typed = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed != row.name { send(.name(typed)) }
    }

    @objc private func typedNote(_ sender: Any?) {
        guard let row else { return }
        let typed = note.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed != row.note { send(.note(typed)) }
    }

    @objc private func typedLength(_ sender: Any?) {
        guard let row, let given = row.given else { return }
        // The seconds typed, with or without the row's own ` s` after them.
        let text = length.stringValue.trimmingCharacters(in: CharacterSet(charactersIn: " s"))
        guard let seconds = Double(text) else { return show(row, current: !mark.isHidden) }
        if abs(seconds - given) > 0.004 { send(.length(seconds)) } else { show(row, current: !mark.isHidden) }
    }
}

/// The fields a shot's kind alone has, side by side, each shown for its kind and no other: a split's side, Left,
/// Right, Top or Bottom; a pip's corner, its inset, the window's height as a share of the frame's, and its window, a
/// rounded rectangle or a disc; and an overlay's scrim, its opacity from 0 to 1, 0 for a lower third. A Breakdown row
/// and a Script head both show them, and each sends its change as their other fields do.
final class ShotKindFields: NSStackView {
    var onChange: (BreakdownPanel.Change) -> Void = { _ in }
    /// False for a list that no longer reads: the fields show and take nothing.
    var isEnabled = true { didSet { showEnabled() } }

    private static let sides: [(Breakdown.Side, String)] = [(.left, "Left"), (.right, "Right"), (.top, "Top"), (.bottom, "Bottom")]
    private static let corners: [(Breakdown.Corner, String)] = [
        (.bottomRight, "Bottom Right"), (.bottomLeft, "Bottom Left"), (.topRight, "Top Right"), (.topLeft, "Top Left"),
    ]
    private static let windows: [Breakdown.Window] = [.rect, .disc]

    private var row: BreakdownList.Row?
    private let side = NSPopUpButton()
    private let corner = NSPopUpButton()
    private let insetLabel = NSTextField(labelWithString: "Inset")
    private let inset = ShotKindFields.number("Inset")
    private let form = NSSegmentedControl()
    private let scrimLabel = NSTextField(labelWithString: "Scrim")
    private let scrim = ShotKindFields.number("Scrim")

    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .centerY
        spacing = 6
        side.addItems(withTitles: Self.sides.map(\.1))
        side.setAccessibilityLabel("Side")
        side.toolTip = "The half of the frame this split draws on; the camera takes the other."
        side.action = #selector(choseSide(_:))
        corner.addItems(withTitles: Self.corners.map(\.1))
        corner.setAccessibilityLabel("Corner")
        corner.toolTip = "The corner of the frame the speaker's window stands in."
        corner.action = #selector(choseCorner(_:))
        for popup in [side, corner] {
            popup.controlSize = .regular
            popup.font = Pane.label
            popup.target = self
        }
        inset.toolTip = "The window's height as a share of the frame's, from 0.1 to 0.5."
        inset.action = #selector(typedInset(_:))
        form.segmentCount = 2
        form.trackingMode = .selectOne
        for (i, (symbol, label)) in [("rectangle", "Rectangle"), ("circle", "Disc")].enumerated() {
            form.setImage(NSImage(systemSymbolName: symbol, accessibilityDescription: label), forSegment: i)
            form.setToolTip(label == "Disc" ? "A disc window" : "A rounded rectangle window", forSegment: i)
            form.setWidth(28, forSegment: i)
        }
        form.setAccessibilityLabel("Window")
        form.target = self
        form.action = #selector(choseWindow(_:))
        scrim.toolTip = "The scrim's opacity over the speaker, from 0 to 1; 0 for a lower third."
        scrim.action = #selector(typedScrim(_:))
        for label in [insetLabel, scrimLabel] {
            label.font = Pane.caption
            label.textColor = .secondaryLabelColor
        }
        for v in [side, corner, insetLabel, inset, form, scrimLabel, scrim] as [NSView] {
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
            v.setContentHuggingPriority(.required, for: .horizontal)
            addArrangedSubview(v)
        }
        setHuggingPriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("made in code") }

    /// A number field: bordered, as small as its number, sending when its edit ends.
    private static func number(_ label: String) -> NSTextField {
        let field = NSTextField(string: "")
        field.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .regular)
        field.alignment = .right
        field.cell?.usesSingleLineMode = true
        field.cell?.sendsActionOnEndEditing = true
        field.setAccessibilityLabel(label)
        field.widthAnchor.constraint(equalToConstant: 44).isActive = true
        return field
    }

    /// A share as a field writes it: `0.3`, `0`, `0.25`.
    static func text(_ x: Double) -> String {
        var s = String(format: "%.2f", x)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    /// Shows the row's kind's fields with its values, and hides the rest; for a kind with none the whole goes.
    func show(_ row: BreakdownList.Row) {
        self.row = row
        let split = row.kind == .split, pip = row.kind == .pip, overlay = row.kind == .overlay
        side.isHidden = !split
        for v in [corner, insetLabel, inset, form] as [NSView] { v.isHidden = !pip }
        scrimLabel.isHidden = !overlay
        scrim.isHidden = !overlay
        isHidden = !(split || pip || overlay)
        if let s = row.side, let i = Self.sides.firstIndex(where: { $0.0 == s }) { side.selectItem(at: i) }
        let window = row.pip ?? .standard
        if let i = Self.corners.firstIndex(where: { $0.0 == window.corner }) { corner.selectItem(at: i) }
        if inset.currentEditor() == nil { inset.stringValue = Self.text(window.inset) }
        form.selectedSegment = Self.windows.firstIndex(of: window.window) ?? 0
        if scrim.currentEditor() == nil { scrim.stringValue = Self.text(row.scrim ?? 0.5) }
        showEnabled()
    }

    private func showEnabled() {
        for control in [side, corner, form] as [NSControl] { control.isEnabled = isEnabled }
        for field in [inset, scrim] {
            field.isEditable = isEnabled
            field.isSelectable = isEnabled
        }
    }

    /// The fields show the row's values again, then the change is sent, so a refused one leaves them true.
    private func send(_ change: BreakdownPanel.Change) {
        if let row { show(row) }
        onChange(change)
    }

    @objc private func choseSide(_ sender: Any?) {
        let chosen = Self.sides[max(0, side.indexOfSelectedItem)].0
        if chosen != row?.side { send(.side(chosen)) }
    }

    @objc private func choseCorner(_ sender: Any?) {
        let chosen = Self.corners[max(0, corner.indexOfSelectedItem)].0
        if chosen != row?.pip?.corner { send(.corner(chosen)) }
    }

    @objc private func choseWindow(_ sender: Any?) {
        let chosen = Self.windows[max(0, form.selectedSegment)]
        if chosen != row?.pip?.window { send(.window(chosen)) }
    }

    @objc private func typedInset(_ sender: Any?) {
        guard let row, let typed = Double(inset.stringValue.trimmingCharacters(in: .whitespaces)) else { return row.map(show) ?? () }
        if abs(typed - (row.pip?.inset ?? 0.3)) > 0.004 { send(.inset(typed)) } else { show(row) }
    }

    @objc private func typedScrim(_ sender: Any?) {
        guard let row, let typed = Double(scrim.stringValue.trimmingCharacters(in: .whitespaces)) else { return row.map(show) ?? () }
        if abs(typed - (row.scrim ?? 0.5)) > 0.004 { send(.scrim(typed)) } else { show(row) }
    }
}

/// A shot's stage as a word in a rounded tag: proposed in the secondary color, drawn in the label's, timed in the
/// accent color, and any of them in the caution tone where the shot's words want the take recorded again.
private final class StageTag: NSView {
    private let label = NSTextField(labelWithString: "")
    private var stage = BreakdownList.Stage.proposed
    private var caution = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.font = Pane.caption
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    private var color: NSColor {
        if caution { return .systemOrange }
        switch stage {
        case .proposed: return .secondaryLabelColor
        case .drawn: return .labelColor
        case .timed: return .controlAccentColor
        }
    }

    func show(_ stage: BreakdownList.Stage, help: String, caution: Bool = false) {
        self.stage = stage
        self.caution = caution
        label.stringValue = stage.rawValue
        label.textColor = color
        toolTip = help
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let box = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: box, xRadius: box.height / 2, yRadius: box.height / 2)
        color.withAlphaComponent(0.1).setFill()
        path.fill()
        color.withAlphaComponent(0.45).setStroke()
        path.stroke()
    }
}
