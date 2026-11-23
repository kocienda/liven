// The behaviors at the head of the Arrange pane's In Each Frame: one row a use of a named behavior on the thing, in
// the order they apply (`Behaving`), each a pop-up of the behavior it uses and three small buttons, Move Up, Move
// Down and Remove, over its params as fields: a `thing` param a pop-up of the scene's things, a choice a pop-up of
// its options, and a number, point, time or place a text field showing the default as its placeholder. Under them
// Add Behavior offers the catalog, each behavior's summary its item's tooltip, a library's behavior copied beside
// the scene first, as Add Act copies a move.

import AppKit
import LivenAppCore
import LivenKit

/// The rows, built again only when the thing or its uses change.
final class BehaviorsList: NSStackView, Refreshing {
    private weak var ctx: Inspecting?
    private var built: [String]?

    init(_ ctx: Inspecting) {
        self.ctx = ctx
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 6
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The behaviors the thing may name: those beside the scene, a library's and the built-ins.
    static func catalog(_ ctx: Inspecting?) -> BehaviorCatalog { ctx?.env?.behaviorCatalog ?? BehaviorCatalog(folders: []) }

    private var uses: [Behaving.Use] {
        guard let ctx, let one = ctx.one, let file = ctx.file else { return [] }
        return Behaving.uses(of: one, file: file)
    }

    func refresh() {
        let now = ["\(ctx?.one.map { "\($0)" } ?? "")"] + uses.map(\.name)
        guard now != built else { return }
        built = now
        settle()
        arrangedSubviews.forEach { $0.removeFromSuperview() }
        let uses = self.uses
        for use in uses { addArrangedSubview(view(of: use, count: uses.count)) }
        isHidden = uses.isEmpty
    }

    /// A field being typed in is saved before its row is taken away.
    func settle() {
        if let editor = window?.firstResponder as? NSView, editor.isDescendant(of: self) { window?.makeFirstResponder(nil) }
    }

    private func button(_ symbol: String, _ label: String, enabled: Bool, _ pressed: @escaping () -> Void) -> NSButton {
        let b = PaneButton("") { [weak self] in
            self?.settle()
            pressed()
        }
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        b.imagePosition = .imageOnly
        b.isBordered = false
        b.toolTip = label
        b.setAccessibilityLabel(label)
        b.isEnabled = enabled
        return b
    }

    private func view(of use: Behaving.Use, count: Int) -> NSView {
        guard let ctx, let thing = ctx.one else { return NSView() }
        let catalog = BehaviorsList.catalog(ctx)
        let index = use.index
        let names = catalog.entries.map(\.name)
        // A name no folder gives is shown first, as written, so the row still says what the file does.
        let titles = names.contains(use.name) ? names : [use.name] + names
        let pop = Choices(titles, width: Pane.content - 66, get: { titles.firstIndex(of: use.name) ?? -1 }, set: { [weak ctx] i in
            guard let ctx else { return }
            // A library's behavior chosen here is copied beside the scene first, as Add Behavior does, in one undo step.
            let edit = Behaving.setBehavior(index, to: titles[i], of: thing, catalog: catalog)
            if let copy = ctx.document?.fileURL.flatMap({ Behaving.copy(for: titles[i], scene: $0, catalog: catalog) }) {
                ctx.editCopying(edit, copy)
            } else {
                ctx.edit(edit)
            }
        })
        pop.setAccessibilityLabel("Behavior \(index + 1)")
        let up = button("chevron.up", "Move Up", enabled: index > 0) { [weak ctx] in ctx?.edit(Behaving.move(index, by: -1, of: thing)) }
        let down = button("chevron.down", "Move Down", enabled: index < count - 1) { [weak ctx] in ctx?.edit(Behaving.move(index, by: 1, of: thing)) }
        let remove = button("minus.circle", "Remove", enabled: true) { [weak ctx] in ctx?.edit(Behaving.remove(index, of: thing)) }

        let line = NSView()
        let across: [NSView] = [pop, up, down, remove]
        for v in across {
            v.translatesAutoresizingMaskIntoConstraints = false
            line.addSubview(v)
            v.centerYAnchor.constraint(equalTo: line.centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            pop.leadingAnchor.constraint(equalTo: line.leadingAnchor),
            remove.trailingAnchor.constraint(equalTo: line.trailingAnchor),
            down.trailingAnchor.constraint(equalTo: remove.leadingAnchor, constant: -4),
            up.trailingAnchor.constraint(equalTo: down.leadingAnchor, constant: -4),
        ])
        sized(line, Pane.content, Pane.control)

        let fields = Behaving.fields(of: use, catalog: catalog).map { field($0, index, thing, ctx, catalog) }
        let stack = NSStackView(views: [line] + fields)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        return sized(stack, Pane.content, nil)
    }

    private func field(_ f: Behaving.Field, _ index: Int, _ thing: SceneFile.Address, _ ctx: Inspecting, _ catalog: BehaviorCatalog) -> NSView {
        /// The field's text as the file holds it now.
        let now = { [weak ctx] () -> String in
            guard let ctx, let file = ctx.file, let use = Behaving.uses(of: thing, file: file).first(where: { $0.index == index }) else { return "" }
            return Behaving.fields(of: use, catalog: catalog).first { $0.param == f.param }?.text ?? ""
        }
        let set = { [weak ctx] (typed: String) in
            guard let ctx, let file = ctx.file else { return }
            switch Behaving.set(f.param, typed: typed, in: index, of: thing, file: file, catalog: catalog) {
            case .success(let edit): ctx.edit(edit)
            case .failure(let refusal): ctx.edit(Edit("Set \(Acting.title(f.param))") { _ in throw refusal })
            }
        }
        if f.kind == .thing || f.kind == .choice {
            let options = f.kind == .choice ? f.options : (ctx.file.map(Behaving.things) ?? [])
            // A choice the file does not say shows its default, faded.
            let shown = { () -> String in
                let said = now()
                return said.isEmpty ? f.placeholder : said
            }
            let pop = Choices(options, width: ShapePane.control, get: { options.firstIndex(of: shown()) ?? -1 }, set: { set(options[$0]) })
            pop.isDefault = { now().isEmpty }
            pop.setAccessibilityLabel("\(f.label) of behavior \(index + 1)")
            return LabelRow(f.label, pop)
        }
        let entry = TextEntry(width: ShapePane.control, get: now, placeholder: { f.placeholder }, set: set)
        entry.setAccessibilityLabel("\(f.label) of behavior \(index + 1)")
        return LabelRow(f.label, entry)
    }
}

/// The pull-down under the behaviors' rows: every behavior the thing may use, added after its others, a behavior's
/// summary its item's tooltip, and one that does not read greyed with why.
final class AddBehavior: NSPopUpButton, Refreshing {
    private weak var ctx: Inspecting?
    private weak var list: BehaviorsList?
    private var listed: [String]?

    init(_ ctx: Inspecting, _ list: BehaviorsList) {
        self.ctx = ctx
        self.list = list
        super.init(frame: .zero, pullsDown: true)
        controlSize = .small
        font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
        setAccessibilityLabel("Add Behavior")
        sized(self, 120, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let entries = BehaviorsList.catalog(ctx).entries
        let now = entries.map { "\($0.name) \($0.behavior?.summary ?? $0.error ?? "")" }
        guard now != listed else { return }
        listed = now
        removeAllItems()
        // A pull-down shows its first item as its title.
        addItem(withTitle: "Add Behavior")
        for entry in entries {
            let item = NSMenuItem(title: entry.name, action: entry.behavior == nil ? nil : #selector(add(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = entry.name
            item.toolTip = entry.behavior?.summary ?? entry.error
            menu?.addItem(item)
        }
    }

    /// A behavior added after the thing's others; a library's, copied beside the scene first, as one undo step with
    /// the edit.
    @objc private func add(_ sender: NSMenuItem) {
        guard let ctx, let one = ctx.one, let name = sender.representedObject as? String else { return }
        let catalog = BehaviorsList.catalog(ctx)
        list?.settle()
        let edit = Behaving.add(name, to: one, catalog: catalog)
        if let copy = ctx.document?.fileURL.flatMap({ Behaving.copy(for: name, scene: $0, catalog: catalog) }) {
            ctx.editCopying(edit, copy)
        } else {
            ctx.edit(edit)
        }
    }
}
