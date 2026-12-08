// The inspector's Acts pane: one row per act the thing has, in the engine's order (`Acting`). A row is a disclosure
// triangle, the act's name with its time as written, and a button that removes it; opened, it shows the act's keys as
// fields, a key the file does not say showing the engine's default as its placeholder. An act the thing's template
// gives is grayed under "from template", and is not changed here. Under the rows, Add Act lists what the thing may
// still take, and adds it at the playhead, with the catalog's moves in three submenus, Enter, Leave and Emphasis, a
// library's move copied beside the scene first. A named move's use is a row of its own, its fields the move, its
// time, length and curve and the move's params. Which rows are open is kept while the selection stands.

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
        let now = rows.map { "\($0.id) \($0.count) \($0.template ?? "") \($0.move ?? "") \(open.contains($0.id))" }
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
            let keys: [Acting.Key]
            if let name = row.move, let catalog = ctx.env?.catalog {
                keys = ((try? catalog.move(named: name)) ?? nil).map { Acting.keys(forMove: $0, catalog: catalog) } ?? []
            } else {
                keys = Acting.keys(of: row.act, group: group)
            }
            let fields = keys.map { field($0, row, thing, ctx) }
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
        if case .choice(let options) = key.holds {
            // The move, or a param's option: what the file says, else the default, shown faded.
            let shown = { [weak ctx] () -> String in
                let said = ctx?.file.map { Acting.text(key, of: row, in: $0) } ?? ""
                return said.isEmpty ? key.fallback ?? "" : said
            }
            let pop = Choices(options, width: 130, get: { options.firstIndex(of: shown()) ?? -1 }, set: { [weak ctx] i in
                guard let ctx else { return }
                if key.name == "move", let catalog = ctx.env?.catalog {
                    ctx.edit(Acting.setMove(to: options[i], in: row, of: thing, catalog: catalog))
                } else {
                    ctx.edit(Acting.set(key, to: options[i], in: row, of: thing))
                }
            })
            pop.isDefault = { [weak ctx] in ctx?.file.map { Acting.text(key, of: row, in: $0).isEmpty } ?? false }
            pop.setAccessibilityLabel("\(row.name) \(key.label)")
            return LabelRow(key.label, pop)
        }
        if key.holds == .color {
            // A color the act arrives at or flashes; none leaves the thing's own.
            let pop = ColorChoice(width: 130, style: { [weak ctx] in ctx?.env?.style }, get: { [weak ctx] in
                ctx?.file.map { Acting.text(key, of: row, in: $0) } ?? ""
            }, set: { [weak ctx] in ctx?.edit(Acting.set(key, to: $0, in: row, of: thing)) })
            pop.emptyTitle = "Unchanged"
            pop.setAccessibilityLabel("\(row.name) \(key.label)")
            return LabelRow(key.label, pop)
        }
        if key.holds == .track {
            // Path data typed, or a path of the scene chosen by its `id`.
            let combo = ComboEntry(width: 130, items: { [weak ctx] in
                ctx?.file.map { FieldValue.outlines(in: $0, except: thing, kinds: ["path", "text"]) } ?? []
            }, get: { [weak ctx] in
                ctx?.file.map { Acting.text(key, of: row, in: $0) } ?? ""
            }, set: { [weak ctx] in ctx?.edit(Acting.set(key, to: $0, in: row, of: thing)) })
            combo.placeholderString = "a path, or its data"
            combo.setAccessibilityLabel("\(row.name) \(key.label)")
            return LabelRow(key.label, combo)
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

/// The pull-down under the rows: the acts the thing may take and does not have, each added at the playhead, and the
/// catalog's moves of each role it may take, in a submenu each, a move's summary its item's tooltip.
final class AddAct: NSPopUpButton, Refreshing {
    private weak var ctx: Inspecting?
    private weak var list: ActsList?
    private var listed: [String]?

    init(_ ctx: Inspecting, _ list: ActsList) {
        self.ctx = ctx
        self.list = list
        super.init(frame: .zero, pullsDown: true)
        font = Pane.label
        setAccessibilityLabel("Add Act")
        sized(self, 110, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var cells: [String] { ctx?.env?.bindings.cells.keys.sorted() ?? [] }

    func refresh() {
        var acts: [String] = []
        var moves: [Move] = []
        // A cast member's shape is offered no `tuck`, which goes to a cell of a scene's picture.
        if let ctx, let one = ctx.one, let file = ctx.file {
            let castMember = ctx.document?.isCastMember == true
            acts = castMember ? CastMemberDocument.addable(to: one, in: file) : Acting.addable(to: one, in: file, cells: cells)
            // A cast member's moves are written in its text.
            if !castMember { moves = ctx.env?.catalog.moves.compactMap(\.move) ?? [] }
        }
        isEnabled = !acts.isEmpty
        // The submenus of moves, one a role, each listing its moves by way.
        let roles = Acting.moveMenus(moves, addable: acts)
        let now = acts + roles.map(\.key) + moves.map { "\($0.role.rawValue):\($0.name)" }
        guard now != listed else { return }
        listed = now
        removeAllItems()
        // A pull-down shows its first item as its title.
        addItem(withTitle: "Add Act")
        for act in acts where act != "enter" && act != "leave" && act != "travel" {
            let item = NSMenuItem(title: Acting.title(act), action: #selector(add(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = act
            menu?.addItem(item)
        }
        if !roles.isEmpty { menu?.addItem(.separator()) }
        for role in roles {
            let sub = NSMenu(title: role.title)
            for way in role.ways {
                // A way's heading, which is no choice, over its moves.
                if !sub.items.isEmpty { sub.addItem(.separator()) }
                let head = NSMenuItem(title: way.heading, action: nil, keyEquivalent: "")
                head.isEnabled = false
                sub.addItem(head)
                for name in way.moves {
                    let item = NSMenuItem(title: name, action: #selector(addMove(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = name
                    item.toolTip = moves.first { $0.name == name && $0.role.rawValue == role.key }?.summary
                    item.indentationLevel = 1
                    sub.addItem(item)
                }
            }
            let item = NSMenuItem(title: role.title, action: nil, keyEquivalent: "")
            item.submenu = sub
            menu?.addItem(item)
        }
    }

    @objc private func add(_ sender: NSMenuItem) {
        guard let ctx, let one = ctx.one, let act = sender.representedObject as? String else { return }
        // In a cast member the act writes no `end`, which is the scene's to say.
        let time = ctx.layout?.time ?? 0
        let edit = ctx.document?.isCastMember == true ? CastMemberDocument.add(act, to: one, at: time)
            : Acting.add(act, to: one, at: time, cells: cells, end: Acting.end(for: ctx.document?.scene?.drawing))
        if let list { list.opening { ctx.edit(edit) } } else { ctx.edit(edit) }
    }

    /// A move added at the playhead; a library's, copied beside the scene first, as one undo step with the edit.
    @objc private func addMove(_ sender: NSMenuItem) {
        guard let ctx, let one = ctx.one, let name = sender.representedObject as? String, let catalog = ctx.env?.catalog else { return }
        let move: Move
        do {
            guard let found = try catalog.move(named: name) else { return }
            move = found
        } catch {
            // The move's file does not read: the edit is refused with why, in the window's toasts.
            return ctx.edit(Edit("Add \(Acting.title(name))") { _ in throw error })
        }
        let edit = Acting.addMove(name, role: move.role, to: one, at: ctx.layout?.time ?? 0, cells: cells,
                                  end: Acting.end(for: ctx.document?.scene?.drawing))
        let copy = ctx.document?.sceneURL.flatMap { MoveCopy.taking(move, into: $0) }
        let make = { if let copy { ctx.editCopying(edit, copy) } else { ctx.edit(edit) } }
        if let list { list.opening(make) } else { make() }
    }
}
