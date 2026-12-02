// The document window's toolbar, on Keynote's pattern: from the left the Sidebar toggle, the Control Panel (Director's
// transport: Back One Frame, Play, Forward One Frame and Loop), and Insert's items (Shape, a pull-down of the kinds with
// their symbols; Path, which starts the pen; Text, Symbol and Picture; Cast Member, a pull-down of the cast members to
// place) and New Shot, then flexible space, and at the right Day and Night, which switches the style to its twin, and
// the Property Inspector toggle. Every item sends the menu bar's own action through the responder chain and is
// validated by the menu bar's own rule (`validate`, which is the window's `validateMenuItem`), so the toolbar and the
// menus never disagree. It holds no tab selector: the sidebar's tabs and the inspector's segments stand at the head of
// their own rails. It is customizable and its arrangement kept; an item added later is put once into an arrangement
// saved before it, where the default set alone would never show it (`offerNewShot`).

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
        toolbar.centeredItemIdentifiers = Set([Item.shape, .path, .text, .symbol, .picture, .castMember, .newShot].map(\.id))
        return toolbar
    }

    private enum Item: String, CaseIterable {
        // The Control Panel keeps the identifier Play had, so an arrangement saved with Play shows the Control Panel.
        case sidebar, controlPanel = "play", shape, path, text, symbol, picture, castMember, newShot, dayNight, inspector

        var id: NSToolbarItem.Identifier { NSToolbarItem.Identifier("liven." + rawValue) }

        var label: String {
            switch self {
            case .sidebar: return "Sidebar"
            case .controlPanel: return "Control Panel"
            case .shape: return "Shape"
            case .path: return "Path"
            case .text: return "Text"
            case .symbol: return "Symbol"
            case .picture: return "Picture"
            case .castMember: return "Cast Member"
            case .newShot: return NewShot.title
            case .dayNight: return "Day and Night"
            case .inspector: return "Property Inspector"
            }
        }

        var help: String {
            switch self {
            case .sidebar: return "Show or hide the sidebar"
            case .controlPanel: return "Step, play and loop the movie"
            case .shape: return "Insert a shape"
            case .path: return "Draw a path: click for corners, drag for curves"
            case .text: return "Insert text"
            case .symbol: return "Insert an SF Symbol"
            case .picture: return "Insert a picture"
            case .castMember: return "Insert a sprite of a cast member"
            case .newShot: return "Make a shot at the Script's caret, or split one at the playhead (⌘Return)"
            case .dayNight: return "Switch the style to its twin, day to night or night to day"
            case .inspector: return "Show or hide the Property Inspector"
            }
        }

        var symbol: String {
            switch self {
            case .sidebar: return "sidebar.left"
            case .controlPanel: return "play.fill"
            case .shape: return "square.on.circle"
            case .path, .text, .symbol, .picture: return Inserting.symbol(rawValue)
            case .castMember: return "shippingbox"
            case .newShot: return "film.stack"
            case .dayNight: return "moon"
            case .inspector: return "sidebar.right"
            }
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        // Three groups, as Keynote's: the window's own at the left, Insert's in the middle, the inspector's at the right.
        [Item.sidebar.id, Item.controlPanel.id, .flexibleSpace, Item.shape.id, Item.path.id, Item.text.id, Item.symbol.id, Item.picture.id, Item.castMember.id,
         Item.newShot.id, .flexibleSpace, Item.dayNight.id, Item.inspector.id]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Item.allCases.map(\.id) + [.space, .flexibleSpace]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let item = Item.allCases.first(where: { $0.id == id }) else { return nil }
        let made: NSToolbarItem
        switch item {
        case .sidebar: made = Button(id, action: #selector(DocumentWindowController.toggleSidebar(_:)), validate: validate)
        case .controlPanel:
            made = ControlPanel(id, validate: validate)
        case .dayNight:
            // The sun while it would switch to day, the moon while it would switch to night.
            made = Button(id, action: #selector(DocumentWindowController.switchDayNight(_:)), validate: validate) { $0 == "Switch to Day" ? "sun.max" : "moon" }
        case .inspector: made = Button(id, action: #selector(DocumentWindowController.toggleInspector(_:)), validate: validate)
        case .newShot: made = Button(id, action: #selector(DocumentWindowController.newShot(_:)), validate: validate)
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
        case .castMember:
            made = CastMemberPullDown(id, symbol: item.symbol, label: item.label) { [validate] in
                validate(Self.probe(#selector(DocumentWindowController.insertCastMember(_:) as (DocumentWindowController) -> (Any?) -> Void), nil))
            }
        }
        made.label = item.label
        made.paletteLabel = item.label
        made.toolTip = item.help
        if made.view == nil, !(made is ControlPanel) { made.image = NSImage(systemSymbolName: item.symbol, accessibilityDescription: item.label) }
        return made
    }

    /// New Shot put once into an arrangement the toolbar saved before the item existed, after Insert's items there;
    /// an arrangement saved since, with the item taken out, is left as the user made it.
    func offerNewShot(in toolbar: NSToolbar) {
        let defaults = UserDefaults.standard
        let offered = defaults.bool(forKey: NewShot.toolbarKey)
        defaults.set(true, forKey: NewShot.toolbarKey)
        let saved = defaults.dictionary(forKey: "NSToolbar Configuration \(toolbar.identifier)") != nil
            ? toolbar.items.map(\.itemIdentifier.rawValue) : nil
        let insert = [Item.shape, .path, .text, .symbol, .picture, .castMember].map(\.id.rawValue)
        guard let at = NewShot.insertion(saved: saved, item: Item.newShot.id.rawValue, after: insert, offered: offered) else { return }
        toolbar.insertItem(withItemIdentifier: Item.newShot.id, at: at)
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

    /// The Control Panel, Director's transport as one group: Back One Frame, Play (Pause while the scene plays),
    /// Forward One Frame and Loop, each the Playback menu's own action, validated as its menu item is.
    final class ControlPanel: NSToolbarItemGroup {
        private let loop: Button
        private let check: (NSMenuItem) -> Bool

        init(_ id: NSToolbarItem.Identifier, validate: @escaping (NSMenuItem) -> Bool) {
            check = validate
            func part(_ name: String, _ action: Selector, _ symbol: String, _ help: String, retitled: ((String) -> String)? = nil) -> Button {
                let b = Button(NSToolbarItem.Identifier(id.rawValue + "." + name), action: action, validate: validate, symbol: retitled)
                b.label = help
                b.toolTip = help
                b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: help)
                return b
            }
            loop = part("loop", #selector(DocumentWindowController.toggleLoop(_:)), "repeat", "Loop")
            super.init(itemIdentifier: id)
            subitems = [
                part("back", #selector(DocumentWindowController.stepBackward(_:)), "backward.frame.fill", "Back One Frame"),
                part("play", #selector(DocumentWindowController.togglePlayback(_:)), "play.fill", "Play") { $0 == "Pause" ? "pause.fill" : "play.fill" },
                part("forward", #selector(DocumentWindowController.stepForward(_:)), "forward.frame.fill", "Forward One Frame"),
                loop,
            ]
            controlRepresentation = .expanded
            autovalidates = true
        }

        override func validate() {
            subitems.forEach { $0.validate() }
            // Loop shows whether the scene loops, as the Playback menu's check mark does.
            let probe = DocumentToolbar.probe(loop.action, nil)
            _ = check(probe)
            loop.image = NSImage(systemSymbolName: probe.state == .on ? "repeat.circle.fill" : "repeat", accessibilityDescription: "Loop")
            isEnabled = subitems.contains(where: \.isEnabled)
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

    /// The Cast Member pull-down: a pull-down button of its own, whose menu is filled as it opens with the cast members of its
    /// window's scene. A toolbar's menu item cannot be: one whose menu is filled by its delegate never opens, and one
    /// filled ahead holds a list gone stale by the time it is opened.
    final class CastMemberPullDown: NSToolbarItem, NSMenuDelegate {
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
            let scene = (button.window?.windowController?.document as? Document)?.sceneURL
            CastMemberMenu.items(for: scene).forEach(menu.addItem)
        }

        override func validate() {
            isEnabled = offered()
            button.isEnabled = isEnabled
        }
    }
}
