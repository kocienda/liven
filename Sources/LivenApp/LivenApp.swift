// Liven: the app. A document is one scene file, opened in a window that shows its picture. It reads the file and
// never writes it. AppKit only: the menu bar is built in code, and there is no SwiftUI anywhere.

import AppKit
import LivenAppCore

@main @MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The application keeps its delegate weakly.
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }

    func applicationWillFinishLaunching(_ note: Notification) {
        NSApp.mainMenu = MainMenu.make()
    }

    /// Launched with no file to open: a viewer has nothing to make new, so it asks for a scene to open.
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { true }

    func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        NSDocumentController.shared.openDocument(nil)
        return true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { !hasVisibleWindows }

    /// The one folder every window's styles are looked up in, chosen with an open panel. Choosing it opens every
    /// scene again with it.
    @objc func chooseStylesFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.message = "Choose the folder of styles a scene's `[style] name` is looked up in."
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.directoryURL = Settings().stylesFolder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Settings().stylesFolder = url
        reopenAll()
    }

    /// Back to the built-in look: no styles folder.
    @objc func clearStylesFolder(_ sender: Any?) {
        Settings().stylesFolder = nil
        reopenAll()
    }

    private func reopenAll() {
        for case let document as Document in NSDocumentController.shared.documents { document.reload() }
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(clearStylesFolder(_:)) { return Settings().stylesFolder != nil }
        return true
    }
}

/// The menu bar: the application menu, File, Edit, View, Playback, Window and Help. Every item acts through the
/// responder chain, so the front document answers File's and the front window's controller answers Playback's.
enum MainMenu {
    @MainActor static func make() -> NSMenu {
        let bar = NSMenu()
        bar.addItem(submenu(appMenu()))
        bar.addItem(submenu(fileMenu()))
        bar.addItem(submenu(editMenu()))
        bar.addItem(submenu(viewMenu()))
        bar.addItem(submenu(playbackMenu()))
        let window = windowMenu()
        bar.addItem(submenu(window))
        NSApp.windowsMenu = window
        let help = helpMenu()
        bar.addItem(submenu(help))
        NSApp.helpMenu = help
        return bar
    }

    static func submenu(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    static func item(_ title: String, _ action: Selector?, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }

    @MainActor private static func appMenu() -> NSMenu {
        let m = NSMenu(title: "Liven")
        m.addItem(item("About Liven", #selector(NSApplication.orderFrontStandardAboutPanel(_:))))
        m.addItem(.separator())
        let services = NSMenu(title: "Services")
        m.addItem(submenu(services))
        NSApp.servicesMenu = services
        m.addItem(.separator())
        m.addItem(item("Hide Liven", #selector(NSApplication.hide(_:)), "h"))
        m.addItem(item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        m.addItem(item("Show All", #selector(NSApplication.unhideAllApplications(_:))))
        m.addItem(.separator())
        m.addItem(item("Quit Liven", #selector(NSApplication.terminate(_:)), "q"))
        return m
    }

    private static func fileMenu() -> NSMenu {
        let m = NSMenu(title: "File")
        m.addItem(item("Open…", #selector(NSDocumentController.openDocument(_:)), "o"))
        // Open Recent is not built here: AppKit puts its own in after Open… for a document-based app.
        m.addItem(.separator())
        m.addItem(item("Choose Styles Folder…", #selector(AppDelegate.chooseStylesFolder(_:))))
        m.addItem(item("Use Built-in Style Only", #selector(AppDelegate.clearStylesFolder(_:))))
        m.addItem(.separator())
        m.addItem(item("Choose Bindings…", #selector(Document.chooseBindings(_:))))
        m.addItem(item("Remove Bindings", #selector(Document.removeBindings(_:))))
        m.addItem(.separator())
        m.addItem(item("Export Movie…", #selector(DocumentWindowController.exportMovie(_:)), "e"))
        m.addItem(item("Export Frames…", #selector(DocumentWindowController.exportFrames(_:)), "e", [.command, .shift]))
        m.addItem(item("Export Frame…", #selector(DocumentWindowController.exportFrame(_:)), "e", [.command, .option]))
        m.addItem(.separator())
        m.addItem(item("Close", #selector(NSWindow.performClose(_:)), "w"))
        return m
    }

    private static func editMenu() -> NSMenu {
        let m = NSMenu(title: "Edit")
        m.addItem(item("Copy", #selector(NSText.copy(_:)), "c"))
        m.addItem(item("Select All", #selector(NSText.selectAll(_:)), "a"))
        return m
    }

    /// AppKit adds Enter Full Screen here.
    private static func viewMenu() -> NSMenu {
        NSMenu(title: "View")
    }

    /// The transport, on the keys every player has: Space plays and pauses, the arrows step one frame, Home and End
    /// go to the first and last. The front window's controller answers them.
    private static func playbackMenu() -> NSMenu {
        let m = NSMenu(title: "Playback")
        m.addItem(item("Play", #selector(DocumentWindowController.togglePlayback(_:)), " ", []))
        m.addItem(item("Loop", #selector(DocumentWindowController.toggleLoop(_:)), "l"))
        m.addItem(.separator())
        m.addItem(item("Back One Frame", #selector(DocumentWindowController.stepBackward(_:)), key(NSLeftArrowFunctionKey), []))
        m.addItem(item("Forward One Frame", #selector(DocumentWindowController.stepForward(_:)), key(NSRightArrowFunctionKey), []))
        m.addItem(.separator())
        m.addItem(item("Go to Start", #selector(DocumentWindowController.goToStart(_:)), key(NSHomeFunctionKey), []))
        m.addItem(item("Go to End", #selector(DocumentWindowController.goToEnd(_:)), key(NSEndFunctionKey), []))
        return m
    }

    private static func key(_ functionKey: Int) -> String {
        String(Character(UnicodeScalar(UInt16(functionKey))!))
    }

    private static func windowMenu() -> NSMenu {
        let m = NSMenu(title: "Window")
        m.addItem(item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"))
        m.addItem(item("Zoom", #selector(NSWindow.performZoom(_:))))
        m.addItem(.separator())
        m.addItem(item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:))))
        return m
    }

    private static func helpMenu() -> NSMenu {
        NSMenu(title: "Help")
    }
}
