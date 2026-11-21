// The inspector's Acts pane: one row per act the thing has, in the engine's order (`Acting`). A row is a disclosure
// triangle, the act's name with its time as written, and a button that removes it; opened, it shows the act's keys as
// fields, a key the file does not say showing the engine's default as its placeholder. An act the thing's template
// gives is greyed under "from template", and is not changed here. Under the rows, Add Act lists what the thing may
// still take, and adds it at the playhead. Which rows are open is kept while the selection stands.

import AppKit
import LivenAppCore
import LivenKit

@MainActor enum ActsPane {
    static func make(_ ctx: Inspecting) -> NSView {
        let list = ActsList(ctx)
        return PaneStack("Acts", [list, AddAct(ctx, list)])
    }
}

/// The rows, built again only when the thing's acts or which of them are open change.
final class ActsList: NSStackView, Refreshing {
    private weak var ctx: Inspecting?
    /// The thing the open rows are of.
    private var thing: SceneFile.Address?
    private var open: Set<String> = []
    /// What the rows were last built from.
    private var built: [String]?

    init(_ ctx: Inspecting) {
        self.ctx = ctx
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 4
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var rows: [Acting.Row] {
        guard let ctx, let one = ctx.one, let file = ctx.file else { return [] }
        return Acting.rows(of: one, in: file)
    }

    func refresh() {
        if ctx?.one != thing {
            thing = ctx?.one
            open = []
            // The rows write to the thing they were built for: another thing's are built again, alike or not.
            built = nil
        }
        let rows = self.rows
        let now = rows.map { "\($0.id) \($0.count) \($0.template ?? "") \(open.contains($0.id))" }
        guard now != built else { return }
        built = now
        arrangedSubviews.forEach { $0.removeFromSuperview() }
        rows.forEach { addArrangedSubview(view(of: $0)) }
        isHidden = rows.isEmpty
    }

    /// A field being typed in is saved before its row is taken away.
    private func settle() {
        if let editor = window?.firstResponder as? NSView, editor.isDescendant(of: self) { window?.makeFirstResponder(nil) }
    }

    /// Opens the rows an edit added: the ones `make` leaves that were not there before.
    func opening(_ make: () -> Void) {
        settle()
        let before = Set(rows.map(\.id))
        make()
        if let added = rows.last(where: { !before.contains($0.id) }) { open.insert(added.id) }
        refresh()
    }

    private func view(of row: Acting.Row) -> NSView {
        guard let ctx, let thing else { return NSView() }
        let isOpen = open.contains(row.id)
        let given = row.template != nil

        let triangle = NSButton(title: "", target: self, action: #selector(toggle(_:)))
        triangle.bezelStyle = .disclosure
        triangle.setButtonType(.pushOnPushOff)
        triangle.state = isOpen ? .on : .off
        triangle.identifier = NSUserInterfaceItemIdentifier(row.id)
        triangle.setAccessibilityLabel("Show \(row.name)")
        let head = LiveLabel(font: Pane.label, color: given ? .secondaryLabelColor : .labelColor) { [weak ctx] in
            ctx?.file.map { Acting.head(row, in: $0) } ?? row.name
        }
        let line = NSView()
        var across: [NSView] = [triangle, head]
        if !given {
            let remove = PaneButton("") { [weak self, weak ctx] in
                self?.settle()
                ctx?.edit(Acting.remove(row, of: thing))
            }
            remove.image = NSImage(systemSymbolName: "minus.circle", accessibilityDescription: "Remove")
            remove.imagePosition = .imageOnly
            remove.isBordered = false
            remove.toolTip = "Remove this \(row.act)"
            remove.setAccessibilityLabel("Remove \(row.name)")
            across.append(remove)
        }
        for v in across {
            v.translatesAutoresizingMaskIntoConstraints = false
            line.addSubview(v)
            v.centerYAnchor.constraint(equalTo: line.centerYAnchor).isActive = true
        }
        head.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        NSLayoutConstraint.activate([
            triangle.leadingAnchor.constraint(equalTo: line.leadingAnchor),
            triangle.widthAnchor.constraint(equalToConstant: 14),
            head.leadingAnchor.constraint(equalTo: triangle.trailingAnchor, constant: 4),
            head.trailingAnchor.constraint(lessThanOrEqualTo: line.trailingAnchor, constant: given ? 0 : -24),
        ])
        if !given { across[2].trailingAnchor.constraint(equalTo: line.trailingAnchor).isActive = true }
        sized(line, Pane.content, Pane.control)

        var views: [NSView] = [line]
        if let template = row.template {
            views.append(sized(paneLabel("from template `\(template)`", font: Pane.caption, color: .secondaryLabelColor), Pane.content, 14))
        }
        if isOpen {
            let group = ctx.file.map { Acting.isGroup(thing, in: $0) } ?? false
            let fields = Acting.keys(of: row.act, group: group).map { field($0, row, thing, ctx) }
            if given { fields.forEach(dim) }
            views += fields
        }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = isOpen ? 6 : 0
        return sized(stack, Pane.content, nil)
    }

    private func field(_ key: Acting.Key, _ row: Acting.Row, _ thing: SceneFile.Address, _ ctx: Inspecting) -> NSView {
        if case .flag = key.holds {
            return Check(key.label, get: { [weak ctx] in
                ctx?.file.map { Acting.flag(key, of: row, in: $0) } ?? false
            }, set: { [weak ctx] in ctx?.edit(Acting.set(key, on: $0, in: row, of: thing)) })
        }
        let entry = TextEntry(width: 130, get: { [weak ctx] in
            ctx?.file.map { Acting.text(key, of: row, in: $0) } ?? ""
        }, placeholder: { [weak ctx] in Acting.placeholder(key, style: ctx?.env?.style) },
        set: { [weak ctx] in ctx?.edit(Acting.set(key, to: $0, in: row, of: thing)) })
        entry.setAccessibilityLabel("\(row.name) \(key.label)")
        return LabelRow(key.label, entry)
    }

    @objc private func toggle(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        settle()
        if sender.state == .on { open.insert(id) } else { open.remove(id) }
        refresh()
    }

    /// Opens the row of the act `id` names, as a click on its bar in the timeline does, and scrolls it into view.
    func show(_ id: String) {
        guard rows.contains(where: { $0.id == id }) else { return }
        if !open.contains(id) {
            settle()
            open.insert(id)
            refresh()
        }
        window?.layoutIfNeeded()
        func holds(_ v: NSView) -> Bool { v.identifier?.rawValue == id || v.subviews.contains(where: holds) }
        if let row = arrangedSubviews.first(where: holds) { row.scrollToVisible(row.bounds) }
    }
}

/// The pull-down under the rows: the acts the thing may take and does not have, each added at the playhead.
final class AddAct: NSPopUpButton, Refreshing {
    private weak var ctx: Inspecting?
    private weak var list: ActsList?
    private var listed: [String]?

    init(_ ctx: Inspecting, _ list: ActsList) {
        self.ctx = ctx
        self.list = list
        super.init(frame: .zero, pullsDown: true)
        controlSize = .small
        font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
        setAccessibilityLabel("Add Act")
        sized(self, 96, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var cells: [String] { ctx?.env?.bindings.cells.keys.sorted() ?? [] }

    func refresh() {
        var acts: [String] = []
        // A prop's shape is offered no `tuck`, which goes to a cell of a scene's picture.
        if let ctx, let one = ctx.one, let file = ctx.file {
            acts = ctx.document?.isProp == true ? PropDocument.addable(to: one, in: file) : Acting.addable(to: one, in: file, cells: cells)
        }
        isEnabled = !acts.isEmpty
        guard acts != listed else { return }
        listed = acts
        removeAllItems()
        // A pull-down shows its first item as its title.
        addItem(withTitle: "Add Act")
        for act in acts {
            let item = NSMenuItem(title: Acting.title(act), action: #selector(add(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = act
            menu?.addItem(item)
        }
    }

    @objc private func add(_ sender: NSMenuItem) {
        guard let ctx, let one = ctx.one, let act = sender.representedObject as? String else { return }
        // In a prop the act writes no `end`, which is the scene's to say.
        let time = ctx.layout?.time ?? 0
        let edit = ctx.document?.isProp == true ? PropDocument.add(act, to: one, at: time)
            : Acting.add(act, to: one, at: time, cells: cells, end: Acting.end(for: ctx.document?.scene?.drawing))
        if let list { list.opening { ctx.edit(edit) } } else { ctx.edit(edit) }
    }
}
