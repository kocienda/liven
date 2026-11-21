// What the library's commands share: the window's drop target, Insert ▸ Prop's menu, and the questions a copy asks
// before it replaces a file or names a new one.

import AppKit
import LivenAppCore
import LivenKit
import UniformTypeIdentifiers

/// The window's content: it takes a file dragged from the library panel or the Finder, and a style of the panel
/// that has no file (the built-in look), and hands both to the window.
final class DropView: NSView {
    /// Whether a drop would be taken now.
    var onOver: (() -> Bool)?
    /// The drop: the pasteboard, and where it is in the window.
    var onDrop: ((NSPasteboard, NSPoint) -> Bool)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL, LibraryItemView.styleName])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { onOver?() == true ? .copy : [] }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { onOver?() == true ? .copy : [] }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onDrop?(sender.draggingPasteboard, sender.draggingLocation) ?? false
    }
}

/// A menu of shape kinds, Insert's and the toolbar's Shape pull-down, shown as it opens with only the kinds the app
/// offers: a kind a preset brings is hidden while that preset is not installed, so installing or removing one in
/// Settings changes what the next opening shows.
final class KindsMenu: NSObject, NSMenuDelegate {
    static let shared = KindsMenu()

    /// The presets the app ships, read once.
    static let shipped = Preset.shipped()

    func menuNeedsUpdate(_ menu: NSMenu) {
        let offering = Settings().offering(Self.shipped)
        for item in menu.items {
            if let kind = item.representedObject as? String { item.isHidden = !offering.offers(kind) }
        }
    }
}

/// Insert ▸ Prop's submenu, filled each time it opens: the front scene's own props, then the library's that the
/// scene has none of by that name. Choosing one adds a use of it at the centre of the frame. The toolbar's Prop
/// pull-down lists the same items, for its own window's scene.
final class PropMenu: NSObject, NSMenuDelegate {
    static let shared = PropMenu()

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        Self.items(for: NSDocumentController.shared.currentDocument?.fileURL).forEach(menu.addItem)
    }

    /// The items for a scene: its own props, a separator, the library's it has none of by name; or "No Props".
    static func items(for scene: URL?) -> [NSMenuItem] {
        let menu = NSMenu()
        let own = scene.map { Library.props(of: $0) } ?? []
        let library = (Settings().library?.props ?? []).filter { prop in !own.contains { $0.name == prop.name } }
        for (i, props) in [own, library].enumerated() where !props.isEmpty {
            if i == 1, !own.isEmpty { menu.addItem(.separator()) }
            for prop in props {
                let item = NSMenuItem(title: prop.name, action: #selector(DocumentWindowController.insertProp(_:)), keyEquivalent: "")
                item.representedObject = prop.file
                item.toolTip = prop.file.path
                menu.addItem(item)
            }
        }
        if menu.items.isEmpty {
            let none = NSMenuItem(title: "No Props", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        let items = menu.items
        menu.removeAllItems()
        return items
    }
}

/// The questions the library's copies ask.
@MainActor enum Asking {
    /// Whether to go on with a copy that would replace `files`, which are there already and differ. True with
    /// none to replace.
    static func replace(_ question: String, _ files: [URL]) -> Bool {
        guard !files.isEmpty else { return true }
        let alert = NSAlert()
        alert.messageText = question
        alert.informativeText = "These are there already and differ, and would be replaced:\n" + files.map(\.path).joined(separator: "\n")
        alert.addButton(withTitle: "Replace")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// A line said in a panel of its own, where there is no window's bar to say it in.
    static func say(_ message: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }

    /// A name typed into a panel, with a checkbox under it where `option` names one; nil when cancelled.
    static func name(_ message: String, detail: String, start: String, button: String, option: (title: String, enabled: Bool)? = nil) -> (name: String, option: Bool)? {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(string: start)
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 240).isActive = true
        let check = option.map { NSButton(checkboxWithTitle: $0.title, target: nil, action: nil) }
        check?.isEnabled = option?.enabled ?? false
        let stack = NSStackView(views: [field] + (check.map { [$0] } ?? []))
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.frame = NSRect(origin: .zero, size: stack.fittingSize)
        alert.accessoryView = stack
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return (field.stringValue, check?.state == .on)
    }
}

extension AppDelegate {
    /// Edit Prop: the prop file opened as a document in a window of its own, drawn in the scene it is opened from
    /// or, from the library, with nothing round it. One already open comes forward, drawn in the new setting.
    func openProp(_ prop: URL, in setting: PropDocument.Setting) {
        let documents = NSDocumentController.shared
        if let open = documents.document(for: prop) as? Document {
            open.show(in: setting)
            open.showWindows()
            return
        }
        let key = prop.standardizedFileURL.path
        Document.opening[key] = setting
        documents.openDocument(withContentsOf: prop, display: true) { _, _, error in
            Document.opening[key] = nil
            if let error { NSAlert(error: error).runModal() }
        }
    }
}

extension AppDelegate {
    /// File ▸ New from Template…: a scene started from one of the library's templates, saved where the panel says
    /// with the props it uses and their pictures beside it, and opened.
    @objc func newFromTemplate(_ sender: Any?) { newScene(fromTemplate: nil) }

    /// The same, with `chosen` the template the panel starts on: a double-click on one in the library panel.
    func newScene(fromTemplate chosen: URL?) {
        guard let library = Settings().library else {
            return Asking.say("No library folder is chosen.", "A template is a scene in a library's `templates` folder. File ▸ Choose Library Folder… chooses the library.")
        }
        let templates = library.templates
        guard !templates.isEmpty else {
            return Asking.say("The library has no templates yet.", "File ▸ Save as Template… saves the open scene as one.")
        }
        let panel = NSSavePanel()
        panel.title = "New from Template"
        panel.prompt = "Create"
        panel.nameFieldStringValue = "Untitled.\(SceneFiles.own)"
        panel.allowedContentTypes = [.livenScene, .json]
        let pick = NSPopUpButton(frame: .zero, pullsDown: false)
        pick.addItems(withTitles: templates.map { $0.file.lastPathComponent })
        if let chosen, let i = templates.firstIndex(where: { $0.file.standardizedFileURL == chosen.standardizedFileURL }) { pick.selectItem(at: i) }
        let row = NSStackView(views: [NSTextField(labelWithString: "Template:"), pick])
        row.edgeInsets = NSEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        row.frame = NSRect(origin: .zero, size: row.fittingSize)
        panel.accessoryView = row
        guard panel.runModal() == .OK, let named = panel.url else { return }
        let template = templates[max(pick.indexOfSelectedItem, 0)].file
        // A scene is a `.liven` whatever the name was typed with, or a `.json` from a `.json` template, whose text it keeps.
        let url = named.deletingPathExtension().appendingPathExtension(SceneFiles.copyExtension(of: template))
        do {
            let copy = try library.newScene(from: template, at: url)
            // The save panel has already asked about the scene file it named.
            let differing = copy.differing.filter { $0.standardizedFileURL != named.standardizedFileURL }
            guard Asking.replace("Replace what is beside the new scene?", differing) else { return }
            try copy.perform()
            if !copy.left.isEmpty {
                Asking.say("The scene was made without some of what its template uses.", copy.left.joined(separator: "\n"))
            }
        } catch {
            NSAlert(error: error).runModal()
            return
        }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSAlert(error: error).runModal() }
        }
    }
}
