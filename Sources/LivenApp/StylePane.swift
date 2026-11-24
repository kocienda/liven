// The inspector's Style tab, shown beside Document while nothing is selected: the style's name, Day and Night where the
// style has a twin, then Ground, Palette, Shadow, Motion and Type, and Revert to Style and Save as New Style…. Each
// control writes one key of the scene's own `[style]` (`Styling`), saved at once, and never the style file; Day and
// Night writes the twin's name, the overrides kept. A value the scene overrides wears a dot, and its
// row's menu puts that one back; a section's Reset removes the section's overrides. For a scene the app cannot write
// the controls are grayed under the line the Document pane shows.

import AppKit
import LivenAppCore
import LivenKit
import UniformTypeIdentifiers

@MainActor enum StylePane {
    /// What the tab is built for beside the scene's writability: the palette's rows and which of them can be removed.
    /// The panes are built again when it changes.
    static func signature(_ doc: Document) -> [String] {
        guard let style = doc.scene?.drawing.env.style else { return [] }
        let file = doc.scene?.file
        let base = file.flatMap { Styling.base(of: $0, styles: Settings().stylesFolder) }
        // Whether the Day and Night control stands at the head.
        let twinned = file.flatMap { Styling.twins(in: $0, styles: Settings().stylesFolder) } != nil
        return [twinned ? "twin" : "single"] + Styling.palette(of: style).map { row in
            let removable = file.map { Styling.removable(row.role, in: $0, base: base) } ?? false
            return "\(row.role)|\(row.dark == nil ? "" : "dark")|\(removable ? "x" : "")"
        }
    }

    /// The tab's panes for `doc`. `why` is the reason its controls write nothing, or nil; `edit` makes and saves a
    /// change, and `track` shows one a color well is in the middle of.
    static func panes(_ doc: Document, why: String?, edit: @escaping (Edit) -> Void, track: @escaping (Edit) -> Void) -> [NSView] {
        guard doc.scene != nil else { return [PaneStack("Style", [paneNote(why ?? "The scene did not open.")])] }
        let writable = why == nil
        let file = { [weak doc] in doc?.scene?.file }
        let style = { [weak doc] in doc?.scene?.drawing.env.style }
        let overridden = { (section: StyleSection, key: String) in file().map { Styling.overridden(section, key, in: $0) } ?? false }

        // The name, and whether the scene draws it as the file has it.
        let name = LiveLabel(color: .secondaryLabelColor) { style().map(DocumentFields.style) ?? "" }
        name.alignment = .right
        name.widthAnchor.constraint(lessThanOrEqualToConstant: 180).isActive = true
        let edited = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) {
            file().map { Styling.hasOverrides(in: $0) } == true ? "Changed in this scene" : "As the style has it"
        }
        sized(edited, Pane.content, 14)
        var head: [NSView] = [LabelRow("Style", name), edited]
        // Day and Night, where the style names a twin that can be found: a press writes the other's name, one undo step.
        if file().flatMap({ Styling.twins(in: $0, styles: Settings().stylesFolder) }) != nil {
            let light = Segments(["Day", "Night"], get: {
                file().flatMap { Styling.twins(in: $0, styles: Settings().stylesFolder) }.map { $0.currentIsDay ? 0 : 1 } ?? 0
            }, set: { segment in
                guard let now = file(), let switched = Styling.switchTo(day: segment == 0, in: now, styles: Settings().stylesFolder) else { return }
                edit(switched)
            })
            light.controlSize = .small
            light.isEnabled = writable
            light.setAccessibilityLabel("Day and Night")
            light.toolTip = "Switch between the style and its twin (⌥⌘N)"
            sized(light, 140, nil)
            head.insert(LabelRow("Light", light), at: 1)
        }
        if let why { head.insert(paneNote(why), at: 0) }
        var panes: [NSView] = [PaneStack(nil, head)]

        func control(_ field: StyleField) -> NSView {
            switch field.control {
            case .number(let range, let step, let places):
                let k = pow(10, Double(places))
                return ValueField(in: CGFloat(range.lowerBound)...CGFloat(range.upperBound), step: CGFloat(step), fraction: places,
                                  width: Pane.wideField, suffix: field.section == .motion && field.key != "spin" ? "s" : "",
                                  get: { CGFloat(style().flatMap { Styling.value(field, in: $0) as? Double } ?? 0) },
                                  set: { edit(Styling.set(field, to: (Double($0) * k).rounded() / k)) })
            case .choice(let words):
                return Choices(words.map { $0 as String? }, width: 110, get: {
                    style().flatMap { Styling.value(field, in: $0) as? String }.flatMap(words.firstIndex(of:)) ?? 0
                }, set: { edit(Styling.set(field, to: words[$0])) })
            case .color, .optionalColor:
                return ColorEntry(get: { style().flatMap { Styling.value(field, in: $0) as? String } },
                                  placeholder: field.control == .optionalColor ? "none" : "",
                                  set: { edit(Styling.set(field, to: $0)) }, track: { track(Styling.set(field, to: $0)) })
            case .font:
                return FontPicker(get: { style()?.font ?? "" }, set: { edit(Styling.set(field, to: $0)) })
            }
        }

        func section(_ section: StyleSection, _ rows: [NSView]) -> NSView {
            let reset = LiveButton("Reset", small: true, enabled: {
                writable && (file().map { !Styling.overrides(section, in: $0).isEmpty } ?? false)
            }) { edit(Styling.reset(section)) }
            reset.toolTip = "Put \(section.title) back to what the style says"
            reset.setAccessibilityLabel("Reset \(section.title)")
            let title = paneLabel(section.title, font: Pane.title)
            let headRow = Between(title, reset, height: 16)
            let pane = PaneStack(nil, [headRow] + rows)
            pane.setCustomSpacing(Pane.titleBottom, after: headRow)
            return pane
        }

        func rows(_ s: StyleSection) -> [NSView] {
            Styling.fields(of: s).map { field in
                if case .font = field.control {
                    // The pickers take the pane's width, under the row's name.
                    let row = StyleRow(field.label, nil, overridden: { overridden(s, field.key) }, reset: { edit(Styling.reset(field)) })
                    let stack = NSStackView(views: [row, control(field)])
                    stack.orientation = .vertical
                    stack.alignment = .leading
                    stack.spacing = 4
                    return stack
                }
                return StyleRow(field.label, control(field), overridden: { overridden(s, field.key) }, reset: { edit(Styling.reset(field)) })
            }
        }

        panes.append(section(.ground, rows(.ground)))

        // The palette: a row a role, its `-dark` tone beside it, and Add Role under them.
        var roles: [NSView] = []
        if let look = style() {
            let base = file().flatMap { Styling.base(of: $0, styles: Settings().stylesFolder) }
            for row in Styling.palette(of: look) {
                let role = row.role
                let removable = file().map { Styling.removable(role, in: $0, base: base) } ?? false
                let dark = row.dark == nil ? nil : "\(role)-dark"
                roles.append(RoleRow(role: role, dark: dark, hex: { style()?.palette[$0] },
                                     overridden: { overridden(.palette, $0) },
                                     set: { edit(Styling.setRole($0, to: $1)) }, track: { track(Styling.setRole($0, to: $1)) },
                                     reset: { edit(Styling.resetRole($0)) },
                                     remove: removable ? { edit(Styling.removeRole(role)) } : nil))
            }
        }
        let newRole = NSTextField()
        newRole.bezelStyle = .roundedBezel
        newRole.font = .systemFont(ofSize: 12)
        newRole.placeholderString = "new role"
        newRole.setAccessibilityLabel("New role's name")
        sized(newRole, 130, Pane.control)
        let add = LiveButton("Add Role", small: true, enabled: { writable }) { [weak newRole] in
            guard let field = newRole, let role = Styling.roleName(field.stringValue), style()?.palette[role] == nil else {
                NSSound.beep()
                return
            }
            field.stringValue = ""
            edit(Styling.addRole(role, "#808080"))
        }
        newRole.target = add
        newRole.action = #selector(NSButton.performClick(_:))
        panes.append(section(.palette, roles + [Between(newRole, add, height: Pane.control)]))

        panes.append(section(.shadow, rows(.shadow)))
        panes.append(section(.motion, rows(.motion)))
        let missing = LiveNote { style().flatMap { Styling.missingFont($0.font) } ?? "" }
        panes.append(section(.type, rows(.type) + [missing]))

        let revert = LiveButton("Revert to Style", small: false, enabled: {
            writable && (file().map { Styling.hasOverrides(in: $0) } ?? false)
        }) { edit(Styling.revert()) }
        // Every key of the look as drawn written into the scene, and the style's name taken out, so the scene
        // draws the same with no styles folder.
        let embed = LiveButton("Embed Style", small: false, enabled: { writable && style() != nil }) {
            if let look = style() { edit(Styling.embed(look)) }
        }
        let save = LiveButton("Save as New Style…", small: false, enabled: { writable }) {}
        save.act = { [weak doc, weak save] in
            guard let doc, let window = save?.window else { return }
            saveAsNewStyle(doc, in: window, edit: edit)
        }
        for button in [revert, embed, save] { sized(button, Pane.content, nil) }
        panes.append(PaneStack(nil, [revert, embed, save]))

        if !writable { panes.dropFirst().forEach(dim) }
        return panes
    }

    /// Save as New Style…: the look as the scene draws it, written whole to a file the panel names, and then, as one
    /// edit, the scene names that style and its overrides are removed. The panel opens in the styles folder, or
    /// beside the scene where there is none, and replacing a file is allowed only through its own confirmation.
    static func saveAsNewStyle(_ doc: Document, in window: NSWindow, edit: @escaping (Edit) -> Void) {
        guard let style = doc.scene?.drawing.env.style, let file = doc.scene?.file, let scene = doc.fileURL else { return }
        let styles = Settings().stylesFolder
        let current = Styling.current(in: file)
        let stem = URL(fileURLWithPath: current).deletingPathExtension().lastPathComponent
        let panel = NSSavePanel()
        panel.directoryURL = styles ?? scene.deletingLastPathComponent()
        if let toml = UTType(filenameExtension: "toml") { panel.allowedContentTypes = [toml] }
        panel.allowsOtherFileTypes = false
        panel.nameFieldStringValue = "\(stem)-copy.toml"
        panel.message = styles == nil
            ? "The style is saved beside the scene, which names it by its path."
            : "A style saved in the styles folder is named by the scene; one saved elsewhere is named by its path."
        panel.prompt = "Save Style"
        panel.beginSheetModal(for: window) { [weak doc] response in
            guard response == .OK, var url = panel.url else { return }
            if url.pathExtension != "toml" { url.appendPathExtension("toml") }
            func refuse(_ text: String, _ detail: String) {
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = text
                alert.informativeText = detail
                alert.beginSheetModal(for: window)
            }
            guard url.standardizedFileURL != scene.standardizedFileURL else {
                return refuse("The style was not saved.", "That file is the scene itself. Give the style a name of its own.")
            }
            // The look is read again as the panel closes: an edit from elsewhere while it was open is in it.
            let look = doc?.scene?.drawing.env.style ?? style
            let name = url.deletingPathExtension().lastPathComponent
            let text = Styling.text(of: look, named: name, from: "\(DocumentFields.style(look)), as \(scene.lastPathComponent) draws it")
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                return refuse("The style was not saved.", error.localizedDescription)
            }
            edit(Styling.adopt(Styling.reference(to: url, from: scene, styles: styles)))
        }
    }

    static func color(_ hex: String?) -> NSColor {
        guard let hex, let h = Styling.hex(hex), let v = UInt32(h.dropFirst(), radix: 16) else { return .gray }
        return NSColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }

    static func hex(_ color: NSColor) -> String {
        let c = color.usingColorSpace(.sRGB) ?? color
        func byte(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
    }
}

/// A button that says whether it can be pressed again on every refresh.
final class LiveButton: NSButton, Refreshing {
    private let can: () -> Bool
    var act: () -> Void

    init(_ title: String, small: Bool, enabled: @escaping () -> Bool, _ act: @escaping () -> Void) {
        self.can = enabled
        self.act = act
        super.init(frame: .zero)
        self.title = title
        bezelStyle = .push
        setButtonType(.momentaryPushIn)
        if small {
            controlSize = .small
            font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
        }
        target = self
        action = #selector(pressed(_:))
        translatesAutoresizingMaskIntoConstraints = false
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func pressed(_ sender: Any?) { act() }

    func refresh() { isEnabled = can() }
}

/// Two views on one row of the pane's width: one from the leading edge, one against the trailing.
final class Between: NSView {
    init(_ leading: NSView, _ trailing: NSView, height: CGFloat) {
        super.init(frame: .zero)
        for v in [leading, trailing] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            leading.leadingAnchor.constraint(equalTo: leadingAnchor),
            trailing.trailingAnchor.constraint(equalTo: trailingAnchor),
            leading.trailingAnchor.constraint(lessThanOrEqualTo: trailing.leadingAnchor, constant: -8),
        ])
        sized(self, Pane.content, height)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// A dot that shows while the scene overrides the value beside it.
final class OverrideDot: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 3
        toolTip = "This scene overrides the style here"
        setAccessibilityLabel("Overridden in this scene")
        sized(self, 6, 6)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        }
    }
}

/// A row of the Style tab: its name, a dot while the scene overrides it, and its control against the right margin.
/// The row's menu puts an overridden value back to the style's.
final class StyleRow: NSView, Refreshing, Enabling {
    private let name: NSTextField
    private let dot = OverrideDot()
    private let overridden: () -> Bool
    private let reset: () -> Void

    init(_ label: String, _ control: NSView?, overridden: @escaping () -> Bool, reset: @escaping () -> Void) {
        name = paneLabel(label)
        self.overridden = overridden
        self.reset = reset
        super.init(frame: .zero)
        for v in [name, dot] + (control.map { [$0] } ?? []) {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            dot.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: 5),
        ])
        if let control {
            NSLayoutConstraint.activate([
                control.trailingAnchor.constraint(equalTo: trailingAnchor),
                dot.trailingAnchor.constraint(lessThanOrEqualTo: control.leadingAnchor, constant: -6),
            ])
            if (control.accessibilityLabel() ?? "").isEmpty { control.setAccessibilityLabel(label) }
        }
        sized(self, Pane.content, control == nil ? 16 : Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() { dot.isHidden = !overridden() }

    var isEnabled = true {
        didSet { name.textColor = isEnabled ? .labelColor : .tertiaryLabelColor }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard isEnabled, overridden() else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: "Reset to Style", action: #selector(resetChosen(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    @objc private func resetChosen(_ sender: Any?) { reset() }
}

/// A color as its hex beside a well. The field writes on Return, Tab or leaving; the well shows the color as it
/// is dragged and writes it once. `get` gives nil for a color the look does not have.
final class ColorEntry: NSView, Refreshing {
    init(get: @escaping () -> String?, placeholder: String = "", wellWidth: CGFloat = Pane.well.width, wellStyle: NSColorWell.Style = .expanded,
         set: @escaping (String) -> Void, track: @escaping (String) -> Void) {
        super.init(frame: .zero)
        let field = TextEntry(width: 70, get: { get() ?? "" }, placeholder: { placeholder }, set: set)
        field.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        field.setAccessibilityLabel("Hex")
        let well = ColorWell(width: wellWidth, style: wellStyle, get: { StylePane.color(get()) }, set: { track(StylePane.hex($0)) })
        for v in [field, well] as [NSView] {
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor),
            well.leadingAnchor.constraint(equalTo: field.trailingAnchor, constant: 6),
            well.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        sized(self, nil, Pane.control)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {}
}

/// A role of the palette: its name, a dot while the scene overrides it, its hex and its well, and its `-dark` tone's
/// well beside that. A role the scene's override added has a button that removes it.
final class RoleRow: NSView, Refreshing, Enabling {
    private let name: NSTextField
    private let dot = OverrideDot()
    private let role: String
    private let dark: String?
    private let overridden: (String) -> Bool
    private let reset: (String) -> Void

    init(role: String, dark: String?, hex: @escaping (String) -> String?, overridden: @escaping (String) -> Bool,
         set: @escaping (String, String) -> Void, track: @escaping (String, String) -> Void,
         reset: @escaping (String) -> Void, remove: (() -> Void)?) {
        name = paneLabel(role, font: .systemFont(ofSize: 12))
        self.role = role
        self.dark = dark
        self.overridden = overridden
        self.reset = reset
        super.init(frame: .zero)
        name.toolTip = role
        let entry = ColorEntry(get: { hex(role) }, wellWidth: 40, wellStyle: .default, set: { set(role, $0) }, track: { track(role, $0) })
        entry.setAccessibilityLabel(role)
        var views: [NSView] = [name, dot, entry]
        var trailing = trailingAnchor
        var inset: CGFloat = 0
        if let remove {
            let button = LiveButton("", small: true, enabled: { true }, remove)
            button.image = NSImage(systemSymbolName: "minus.circle", accessibilityDescription: "Remove Role")
            button.imagePosition = .imageOnly
            button.isBordered = false
            button.toolTip = "Remove this role, which the scene added"
            sized(button, 16, 16)
            views.append(button)
            addSubview(button)
            button.trailingAnchor.constraint(equalTo: trailingAnchor).isActive = true
            trailing = button.leadingAnchor
            inset = -4
        } else if let dark {
            let well = ColorWell(width: 30, style: .default, get: { StylePane.color(hex(dark)) }, set: { track(dark, StylePane.hex($0)) })
            well.toolTip = dark
            well.setAccessibilityLabel(dark)
            views.append(well)
            addSubview(well)
            well.trailingAnchor.constraint(equalTo: trailingAnchor).isActive = true
            trailing = well.leadingAnchor
            inset = -4
        }
        for v in views {
            v.translatesAutoresizingMaskIntoConstraints = false
            if v.superview == nil { addSubview(v) }
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            dot.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: 4),
            dot.trailingAnchor.constraint(lessThanOrEqualTo: entry.leadingAnchor, constant: -4),
            entry.trailingAnchor.constraint(equalTo: trailing, constant: inset),
        ])
        sized(self, Pane.content, Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private var isOverridden: Bool { overridden(role) || (dark.map(overridden) ?? false) }

    func refresh() { dot.isHidden = !isOverridden }

    var isEnabled = true {
        didSet { name.textColor = isEnabled ? .labelColor : .tertiaryLabelColor }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard isEnabled, isOverridden else { return nil }
        let menu = NSMenu()
        for key in [role] + (dark.map { [$0] } ?? []) where overridden(key) {
            let item = NSMenuItem(title: "Reset \(key) to Style", action: #selector(resetChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = key
            menu.addItem(item)
        }
        return menu
    }

    @objc private func resetChosen(_ sender: NSMenuItem) {
        if let key = sender.representedObject as? String { reset(key) }
    }
}

/// A family pop-up over a typeface pop-up, as Keynote has, writing the face's PostScript name. A font the Mac does
/// not have is shown by that name in both, and choosing a family writes its bold face where it has one.
final class FontPicker: NSView, Refreshing {
    private let family = NSPopUpButton(frame: .zero, pullsDown: false)
    private let face = NSPopUpButton(frame: .zero, pullsDown: false)
    private let get: () -> String
    private let set: (String) -> Void
    private var shown: String?
    private var faces: [(face: String, postScript: String)] = []

    init(get: @escaping () -> String, set: @escaping (String) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero)
        for (pop, label) in [(family, "Font family"), (face, "Typeface")] {
            pop.controlSize = .small
            pop.font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
            pop.target = self
            pop.setAccessibilityLabel(label)
            pop.translatesAutoresizingMaskIntoConstraints = false
            addSubview(pop)
            pop.leadingAnchor.constraint(equalTo: leadingAnchor).isActive = true
            pop.trailingAnchor.constraint(equalTo: trailingAnchor).isActive = true
        }
        family.action = #selector(choseFamily(_:))
        face.action = #selector(choseFace(_:))
        family.addItems(withTitles: Styling.families())
        NSLayoutConstraint.activate([
            family.topAnchor.constraint(equalTo: topAnchor),
            face.topAnchor.constraint(equalTo: family.bottomAnchor, constant: 6),
            face.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let name = get()
        guard name != shown else { return }
        shown = name
        // A name the Mac does not have is an item of its own, taken away once a font it has is chosen.
        if let stale = family.menu?.items.first(where: { $0.tag == 1 }) { family.menu?.removeItem(stale) }
        face.removeAllItems()
        guard let found = Styling.face(of: name) else {
            let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
            item.tag = 1
            family.menu?.insertItem(item, at: 0)
            family.select(item)
            faces = []
            face.addItem(withTitle: "Not on this Mac")
            face.isEnabled = false
            return
        }
        family.selectItem(withTitle: found.family)
        faces = Styling.faces(of: found.family)
        face.addItems(withTitles: faces.map(\.face))
        face.isEnabled = family.isEnabled
        face.selectItem(withTitle: found.face)
    }

    @objc private func choseFamily(_ sender: Any?) {
        guard let title = family.titleOfSelectedItem, family.selectedItem?.tag != 1 else { return }
        let members = Styling.faces(of: title)
        guard let pick = members.first(where: { $0.face == "Bold" }) ?? members.first(where: { $0.face == "Regular" }) ?? members.first else { return }
        if pick.postScript != get() { set(pick.postScript) }
    }

    @objc private func choseFace(_ sender: Any?) {
        let i = face.indexOfSelectedItem
        guard faces.indices.contains(i), faces[i].postScript != get() else { return }
        set(faces[i].postScript)
    }
}

/// A line of small type that wraps at the pane's width and is read again on every refresh; with nothing to say it
/// takes no room.
final class LiveNote: NSTextField, Refreshing {
    private let get: () -> String

    init(get: @escaping () -> String) {
        self.get = get
        super.init(frame: .zero)
        isEditable = false
        isSelectable = false
        isBordered = false
        drawsBackground = false
        font = Pane.caption
        textColor = .systemOrange
        lineBreakMode = .byWordWrapping
        maximumNumberOfLines = 0
        cell?.wraps = true
        preferredMaxLayoutWidth = Pane.content
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let s = get()
        if stringValue != s { stringValue = s }
        isHidden = s.isEmpty
    }
}
