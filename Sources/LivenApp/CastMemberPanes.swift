// What the inspector shows in a cast member's window and not in a scene's (`CastMemberDocument`). With nothing selected, Params:
// each name the cast member declares with its default, Rename… and Remove beside it, and Add under them. Rename… rewrites
// the cast member and every use of it that sets the param, in the scenes of its folder (`ParamRename`). With a shape selected, a
// field whose value is written with a `$` shows that value under a menu of the params, to bind it to another or to
// release it to a plain value; and under the fields one pull-down binds any of them to a param.

import AppKit
import LivenAppCore
import LivenKit

@MainActor enum CastMemberParamsPane {
    /// The names the pane is built for, its params', its forms' and the form shown, the last two marked: it is built again
    /// when they change.
    static func names(_ document: Document) -> [String] {
        (document.scene?.file.map { Params.declared(in: $0).map(\.name) + CastMemberDocument.forms(in: $0).map { "form \($0)" } } ?? []) + ["shown \(document.look.form)"]
    }

    static func panes(_ ctx: Inspecting, why: String?) -> [NSView] {
        let writable = why == nil
        let rows = (ctx.file.map { Params.declared(in: $0) } ?? []).map { param -> NSView in
            let name = param.name
            let fallback = { [weak ctx] in ctx?.file.flatMap { file in Params.declared(in: file).first { $0.name == name }?.fallback } ?? "" }
            let entry: NSView = Params.colors(for: param, in: ctx.env?.style).map { roles in
                // A color default is chosen as a use's color is, from the same pop-up.
                let pop = ColorChoice(width: 80, style: { [weak ctx] in ctx?.env?.style }, roles: { roles }, get: fallback,
                                      set: { [weak ctx] in ctx?.edit(CastMemberDocument.setDefault(name, to: $0)) })
                pop.setAccessibilityLabel("\(name)'s default")
                return pop
            } ?? TextEntry(width: 80, get: { [weak ctx] in
                ctx?.file.flatMap { file in Params.declared(in: file).first { $0.name == name }?.fallback } ?? ""
            }, set: { [weak ctx] in ctx?.edit(CastMemberDocument.setDefault(name, to: $0)) })
            entry.setAccessibilityLabel("\(name)'s default")
            let rename = LiveButton("…", enabled: { writable }) { [weak ctx] in ctx?.document?.renameParam(name) }
            rename.toolTip = "Rename the param `\(name)` in the cast member and in every movie of its folder that sets it"
            rename.setAccessibilityLabel("Rename \(name)")
            let remove = LiveButton("−", enabled: { writable }) { [weak ctx] in ctx?.edit(CastMemberDocument.removeParam(name)) }
            remove.toolTip = "Remove the param `\(name)`, once no value uses it"
            remove.setAccessibilityLabel("Remove \(name)")
            let pair = NSStackView(views: [entry, sized(rename, 24, nil), sized(remove, 28, nil)])
            pair.spacing = 6
            return LabelRow(name, sized(pair, 144, Pane.control))
        }

        func field(_ placeholder: String, _ width: CGFloat) -> NSTextField {
            let f = NSTextField()
            f.bezelStyle = .roundedBezel
            f.font = Pane.label
            f.placeholderString = placeholder
            f.setAccessibilityLabel("New param's \(placeholder)")
            return sized(f, width, Pane.control)
        }
        let newName = field("name", 84), newDefault = field("default", 84)
        let add = LiveButton("Add", enabled: { writable }) { [weak ctx, weak newName, weak newDefault] in
            guard let ctx, let newName, let newDefault else { return }
            guard CastMemberDocument.paramName(newName.stringValue) != nil else {
                NSSound.beep()
                return
            }
            let edit = CastMemberDocument.addParam(newName.stringValue, default: newDefault.stringValue)
            newName.stringValue = ""
            newDefault.stringValue = ""
            ctx.edit(edit)
        }
        for f in [newName, newDefault] {
            f.target = add
            f.action = #selector(NSButton.performClick(_:))
        }
        let adding = Beside([newName, newDefault, add], gap: 6, height: Pane.control)
        let none = rows.isEmpty ? [paneNote("This cast member has no params. A param is a value a sprite of it hands in: a shape's field takes it once it is bound to it.")] : []
        var panes: [NSView] = [PaneStack("Params", rows + none + [adding]),
                               PaneStack(nil, [paneNote("Rename… changes a param here and in every movie of this cast member's folder that hands it in. Movies elsewhere have their own copy of the cast member.")])]
        if let why { panes.insert(PaneStack(nil, [paneNote(why)]), at: 0) }
        if !writable { panes.forEach(dim) }
        if let view = view(ctx) { panes.insert(view, at: 0) }
        return panes
    }

    /// View: the ground the cast member is drawn on and the form it is shown in, neither of which writes to the cast member
    /// (`CastMemberDocument.Look`). It stays live while the cast member cannot be written, since it only looks.
    private static func view(_ ctx: Inspecting) -> NSView? {
        guard let document = ctx.document, let setting = document.castMember else { return nil }
        var rows: [NSView] = []
        if CastMemberDocument.grounds(in: setting) != nil {
            let light = Segments(["Day", "Night"], get: { [weak document] in
                guard let document, let setting = document.castMember else { return 0 }
                return CastMemberDocument.isNight(document.look, in: setting) ? 1 : 0
            }, set: { [weak document] segment in
                guard let document, let setting = document.castMember, CastMemberDocument.isNight(document.look, in: setting) != (segment == 1) else { return }
                document.show(CastMemberDocument.switched(document.look, in: setting))
            })
            light.setAccessibilityLabel("Day and Night")
            light.toolTip = "Draw the cast member on the day or the night ground (⌥⌘N); its file is not changed"
            rows.append(LabelRow("Light", sized(light, 140, nil)))
        }
        let has = ctx.file.map(CastMemberDocument.forms(in:)) ?? [CastMemberDocument.full]
        let choices = CastMemberDocument.formChoices
        let form = Segments(choices.map { $0.prefix(1).uppercased() + $0.dropFirst() }, get: { [weak document] in
            choices.firstIndex(of: document?.look.form ?? CastMemberDocument.full) ?? 0
        }, set: { [weak document, weak ctx] segment in
            guard let document, let file = ctx?.file else { return }
            document.show(CastMemberDocument.showing(choices[segment], document.look, in: file))
        })
        for (i, choice) in choices.enumerated() { form.setEnabled(has.contains(choice), forSegment: i) }
        form.setAccessibilityLabel("Form")
        form.toolTip = "Show the cast member in each of its forms, at the size a sprite draws it; its file is not changed"
        rows.append(LabelRow("Form", sized(form, 140, nil)))
        if let readOnly = document.formReadOnly { rows.append(paneNote(readOnly)) }
        return PaneStack("View", rows)
    }
}

/// A field's rows in a cast member's window: the field's own control while its value is plain, and while a param holds
/// it, the value as written under a menu of the params and Release.
final class HeldRow: NSStackView, Refreshing {
    private let field: ShapeField
    private weak var ctx: Inspecting?
    private let plain: [NSView]
    private let held: NSView

    init(_ field: ShapeField, _ plain: [NSView], _ ctx: Inspecting) {
        self.field = field
        self.ctx = ctx
        self.plain = plain
        held = LabelRow(field.label, ParamPull(holding: field, ctx))
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = Pane.rowGap
        (plain + [held]).forEach(addArrangedSubview)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        var isHeld = false
        if let ctx, let one = ctx.one, let file = ctx.file { isHeld = CastMemberDocument.param(holding: field.key, of: one, in: file) != nil }
        plain.forEach { if $0.isHidden != isHeld { $0.isHidden = isHeld } }
        if held.isHidden == isHeld { held.isHidden = !isHeld }
    }
}

/// A pull-down of the cast member's params. Made for one field a param holds, its title is the value as written and its
/// menu binds the field to a param or releases it; made for a kind's fields, it is titled "Bind Field" and its menu
/// has each field with the params under it.
final class ParamPull: NSPopUpButton, Refreshing, NSMenuDelegate {
    private let fields: [ShapeField]
    private let holding: Bool
    private weak var ctx: Inspecting?

    init(holding field: ShapeField, _ ctx: Inspecting) {
        fields = [field]
        holding = true
        self.ctx = ctx
        super.init(frame: .zero, pullsDown: true)
        make()
    }

    init(binding fields: [ShapeField], _ ctx: Inspecting) {
        self.fields = fields
        holding = false
        self.ctx = ctx
        super.init(frame: .zero, pullsDown: true)
        make()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func make() {
        font = Pane.label
        menu?.delegate = self
        menu?.autoenablesItems = false
        sized(self, ShapePane.control, nil)
        fill()
    }

    private var names: [String] { ctx?.file.map { Params.declared(in: $0).map(\.name) } ?? [] }

    private func written(_ field: ShapeField) -> Any? {
        guard let ctx, let one = ctx.one, let file = ctx.file else { return nil }
        return FieldValue.written(field.key, of: one, in: file)
    }

    private func param(_ field: ShapeField) -> String? {
        guard let ctx, let one = ctx.one, let file = ctx.file else { return nil }
        return CastMemberDocument.param(holding: field.key, of: one, in: file)
    }

    private var heading: String { holding ? FieldValue.text(written(fields[0])) : "Bind Field" }

    /// The params as items that bind `field`, the one that holds it checked, then Release where one does.
    private func items(for field: ShapeField) -> [NSMenuItem] {
        let now = param(field)
        var items = names.map { name -> NSMenuItem in
            let item = NSMenuItem(title: "$\(name)", action: #selector(bind(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = [field.key, field.label, name]
            item.state = name == now ? .on : .off
            return item
        }
        if items.isEmpty {
            let none = NSMenuItem(title: "No Params", action: nil, keyEquivalent: "")
            none.isEnabled = false
            items.append(none)
        }
        if now != nil {
            let release = NSMenuItem(title: "Release to Plain Value", action: #selector(release(_:)), keyEquivalent: "")
            release.target = self
            release.representedObject = [field.key, field.label]
            items += [.separator(), release]
        }
        return items
    }

    private func fill() {
        removeAllItems()
        // A pull-down shows its first item as its title.
        addItem(withTitle: heading)
        if holding {
            items(for: fields[0]).forEach { menu?.addItem($0) }
        } else {
            for field in fields {
                let item = NSMenuItem(title: field.label, action: nil, keyEquivalent: "")
                let sub = NSMenu(title: field.label)
                sub.autoenablesItems = false
                items(for: field).forEach(sub.addItem)
                item.submenu = sub
                menu?.addItem(item)
            }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) { fill() }

    func refresh() {
        if let first = itemArray.first, first.title != heading { first.title = heading }
        setTitle(heading)
    }

    @objc private func bind(_ sender: NSMenuItem) {
        guard let ctx, let one = ctx.one, let said = sender.representedObject as? [String], said.count == 3 else { return }
        ctx.edit(CastMemberDocument.bind(said[0], named: said[1], to: said[2], of: one))
    }

    @objc private func release(_ sender: NSMenuItem) {
        guard let ctx, let one = ctx.one, let said = sender.representedObject as? [String], said.count == 2 else { return }
        ctx.edit(CastMemberDocument.release(said[0], named: said[1], of: one))
    }
}
