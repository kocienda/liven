// The document window's toolbar, on Keynote's pattern: from the left the Sidebar toggle, Play, and Insert's items
// (Shape, a pull-down of the kinds with their symbols; Path, which starts the pen; Text, Symbol and Picture; Prop, a
// pull-down of the props to use), then flexible space, and at the right Day and Night, which switches the style to its
// twin, and the Inspector toggle. Every item sends the menu bar's own action through the responder chain and is
// validated by the menu bar's own rule (`validate`, which is the window's `validateMenuItem`), so the toolbar and the
// menus never disagree. It holds no tab selector: the sidebar's tabs and the inspector's segments stand at the head of
// their own rails. It is customizable and its arrangement kept.

import AppKit
import LivenAppCore
import LivenKit

@MainActor final class DocumentToolbar: NSObject, NSToolbarDelegate {
    /// The menu bar's rule for an item: given a menu item with the toolbar item's action and represented object,
    /// whether it is enabled; it may retitle the item, as Play's becomes Pause.
    let validate: (NSMenuItem) -> Bool

    init(validate: @escaping (NSMenuItem) -> Bool) {
        self.validate = validate
    }

    /// A toolbar for one window. Every window's shares one identifier, so one arrangement serves them all.
    func make() -> NSToolbar {
        let toolbar = NSToolbar(identifier: "Document")
        toolbar.delegate = self
        toolbar.allowsUserCustomization = true
        toolbar.autosavesConfiguration = true
        toolbar.displayMode = .iconOnly
        // Insert's items stand in the middle of the bar, as Keynote's do; the title takes the space to their left.
        toolbar.centeredItemIdentifiers = Set([Item.shape, .path, .text, .symbol, .picture, .prop].map(\.id))
        return toolbar
    }

    private enum Item: String, CaseIterable {
        case sidebar, play, shape, path, text, symbol, picture, prop, dayNight, inspector

        var id: NSToolbarItem.Identifier { NSToolbarItem.Identifier("liven." + rawValue) }

        var label: String {
            switch self {
            case .sidebar: return "Sidebar"
            case .play: return "Play"
            case .shape: return "Shape"
            case .path: return "Path"
            case .text: return "Text"
            case .symbol: return "Symbol"
            case .picture: return "Picture"
            case .prop: return "Prop"
            case .dayNight: return "Day and Night"
            case .inspector: return "Inspector"
            }
        }

        var help: String {
            switch self {
            case .sidebar: return "Show or hide the sidebar"
            case .play: return "Play or pause"
            case .shape: return "Insert a shape"
            case .path: return "Draw a path: click for corners, drag for curves"
            case .text: return "Insert text"
            case .symbol: return "Insert an SF Symbol"
            case .picture: return "Insert a picture"
            case .prop: return "Insert a use of a prop"
            case .dayNight: return "Switch the style to its twin, day to night or night to day"
            case .inspector: return "Show or hide the inspector"
            }
        }

        var symbol: String {
            switch self {
            case .sidebar: return "sidebar.left"
            case .play: return "play.fill"
            case .shape: return "square.on.circle"
            case .path, .text, .symbol, .picture: return Inserting.symbol(rawValue)
            case .prop: return "shippingbox"
            case .dayNight: return "moon"
            case .inspector: return "sidebar.right"
            }
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        // Three groups, as Keynote's: the window's own at the left, Insert's in the middle, the inspector's at the right.
        [Item.sidebar.id, Item.play.id, .flexibleSpace, Item.shape.id, Item.path.id, Item.text.id, Item.symbol.id, Item.picture.id, Item.prop.id,
         .flexibleSpace, Item.dayNight.id, Item.inspector.id]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Item.allCases.map(\.id) + [.space, .flexibleSpace]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let item = Item.allCases.first(where: { $0.id == id }) else { return nil }
        let made: NSToolbarItem
        switch item {
        case .sidebar: made = Button(id, action: #selector(DocumentWindowController.toggleSidebar(_:)), validate: validate)
        case .play:
            made = Button(id, action: #selector(DocumentWindowController.togglePlayback(_:)), validate: validate) { $0 == "Pause" ? "pause.fill" : "play.fill" }
        case .dayNight:
            // The sun while it would switch to day, the moon while it would switch to night.
            made = Button(id, action: #selector(DocumentWindowController.switchDayNight(_:)), validate: validate) { $0 == "Switch to Day" ? "sun.max" : "moon" }
        case .inspector: made = Button(id, action: #selector(DocumentWindowController.toggleInspector(_:)), validate: validate)
        case .path, .text, .symbol, .picture:
            made = Button(id, action: #selector(DocumentWindowController.insertShape(_:)), kind: item.rawValue, validate: validate)
        case .shape:
            let menu = NSMenu(title: item.label)
            for kind in Inserting.shapeKinds {
                let i = NSMenuItem(title: Inserting.title(kind), action: #selector(DocumentWindowController.insertShape(_:)), keyEquivalent: "")
                i.representedObject = kind
                i.image = NSImage(systemSymbolName: Inserting.symbol(kind), accessibilityDescription: nil)
                menu.addItem(i)
            }
            menu.delegate = KindsMenu.shared
            made = PullDown(id, menu: menu) { [validate] in
                // Enabled while any of its kinds is: their items are validated one by one as the menu opens.
                menu.items.contains { validate(Self.probe($0.action, $0.representedObject)) }
            }
        case .prop:
            made = PropPullDown(id, symbol: item.symbol, label: item.label) { [validate] in
                validate(Self.probe(#selector(DocumentWindowController.insertProp(_:) as (DocumentWindowController) -> (Any?) -> Void), nil))
            }
        }
        made.label = item.label
        made.paletteLabel = item.label
        made.toolTip = item.help
        if made.view == nil { made.image = NSImage(systemSymbolName: item.symbol, accessibilityDescription: item.label) }
        return made
    }

    /// A menu item standing in for a toolbar item, for the menu bar's rule to read and retitle.
    static func probe(_ action: Selector?, _ object: Any?) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: action, keyEquivalent: "")
        item.representedObject = object
        return item
    }

    /// An item that sends an action, with a kind for Insert's buttons, enabled as its menu item is.
    final class Button: NSToolbarItem {
        /// The kind of shape an Insert button makes, which `insertShape` reads as it reads a menu item's.
        let kind: String?
        private let check: (NSMenuItem) -> Bool
        /// The symbol for the title the menu bar's rule gives, for an item that is retitled; nil for one that is not.
        private let symbol: ((String) -> String)?
        /// The title the item was last drawn for.
        private var shown: String?

        init(_ id: NSToolbarItem.Identifier, action: Selector, kind: String? = nil, validate: @escaping (NSMenuItem) -> Bool, symbol: ((String) -> String)? = nil) {
            self.kind = kind
            self.check = validate
            self.symbol = symbol
            super.init(itemIdentifier: id)
            self.action = action
            self.isBordered = true
            self.autovalidates = true
        }

        override func validate() {
            let probe = DocumentToolbar.probe(action, kind)
            isEnabled = check(probe)
            // Play's item says Pause while the scene plays, as the Playback menu's does, and Day and Night's says
            // which way it would switch, as the View menu's does.
            guard let symbol, !probe.title.isEmpty, probe.title != shown else { return }
            shown = probe.title
            if action == #selector(DocumentWindowController.togglePlayback(_:)) { label = probe.title } else { toolTip = probe.title }
            image = NSImage(systemSymbolName: symbol(probe.title), accessibilityDescription: probe.title)
        }
    }

    /// A pull-down item, its menu's items validated as they open and the item itself enabled by `enabled`.
    final class PullDown: NSMenuToolbarItem {
        private let offered: () -> Bool

        init(_ id: NSToolbarItem.Identifier, menu: NSMenu, enabled: @escaping () -> Bool) {
            self.offered = enabled
            super.init(itemIdentifier: id)
            self.menu = menu
            self.showsIndicator = true
            self.isBordered = true
            self.autovalidates = true
        }

        override func validate() { isEnabled = offered() }
    }

    /// The Prop pull-down: a pull-down button of its own, whose menu is filled as it opens with the props of its
    /// window's scene. A toolbar's menu item cannot be: one whose menu is filled by its delegate never opens, and one
    /// filled ahead holds a list gone stale by the time it is opened.
    final class PropPullDown: NSToolbarItem, NSMenuDelegate {
        private let offered: () -> Bool
        private let button = NSPopUpButton(frame: .zero, pullsDown: true)

        init(_ id: NSToolbarItem.Identifier, symbol: String, label: String, enabled: @escaping () -> Bool) {
            self.offered = enabled
            super.init(itemIdentifier: id)
            // A pull-down shows its first item as its face, so the first item is the symbol and never listed.
            let face = NSMenuItem()
            face.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
            button.menu?.addItem(face)
            button.menu?.delegate = self
            button.bezelStyle = .texturedRounded
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.setAccessibilityLabel(label)
            view = button
            autovalidates = true
        }

        func menuNeedsUpdate(_ menu: NSMenu) {
            while menu.items.count > 1 { menu.removeItem(at: 1) }
            let scene = (button.window?.windowController?.document as? NSDocument)?.fileURL
            PropMenu.items(for: scene).forEach(menu.addItem)
        }

        override func validate() {
            isEnabled = offered()
            button.isEnabled = isEnabled
        }
    }
}
