// Liven: the app. A document is one scene file, opened in a window that shows its picture; File ▸ New makes one at a
// size chosen from the standard video sizes. AppKit only: the menu bar is built in code, and there is no SwiftUI
// anywhere.

import AppKit
import LivenAppCore
import LivenKit
import Underling
import UniformTypeIdentifiers

/// The document controller: AppKit's, with a New Document… button on every Open panel, the one the app shows when it
/// opens with nothing to open as well as File ▸ Open…'s. The button closes the panel and makes a new scene as File ▸
/// New does, untitled. It is also the one way an untitled scene opens: a document with no file of its own, over a
/// backing file in `Drafts`.
final class LivenDocumentController: NSDocumentController {
    /// The untitled scene whose backing file is the draft at `url`, in a window: the document already open on it,
    /// or a new one. It has no `fileURL`, so its title, its Save and its close are an untitled document's.
    @discardableResult
    func openUntitled(draft url: URL) throws -> Document {
        if let open = documents.lazy.compactMap({ $0 as? Document }).first(where: { $0.draftURL?.standardizedFileURL == url.standardizedFileURL }) {
            open.showWindows()
            return open
        }
        let document = Document()
        try document.adopt(draft: url, ofType: (try? typeForContents(of: url)) ?? defaultType ?? "Liven Scene")
        addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
        return document
    }

    /// A draft's backing file is never opened as a file of its own, whoever names it: New, a window an older build
    /// left to be restored, or an old entry of Open Recent. It opens as the untitled scene it is.
    override func openDocument(withContentsOf url: URL, display displayDocument: Bool,
                               completionHandler: @escaping (NSDocument?, Bool, Error?) -> Void) {
        guard Drafts().contains(url), FileManager.default.fileExists(atPath: url.path) else {
            return super.openDocument(withContentsOf: url, display: displayDocument, completionHandler: completionHandler)
        }
        do { completionHandler(try openUntitled(draft: url), false, nil) } catch { completionHandler(nil, false, error) }
    }

    override func reopenDocument(for urlOrNil: URL?, withContentsOf contentsURL: URL, display displayDocument: Bool,
                                 completionHandler: @escaping (NSDocument?, Bool, Error?) -> Void) {
        guard Drafts().contains(contentsURL), FileManager.default.fileExists(atPath: contentsURL.path) else {
            return super.reopenDocument(for: urlOrNil, withContentsOf: contentsURL, display: displayDocument, completionHandler: completionHandler)
        }
        do { completionHandler(try openUntitled(draft: contentsURL), false, nil) } catch { completionHandler(nil, false, error) }
    }

    /// A draft's backing file is no recent document.
    override func noteNewRecentDocumentURL(_ url: URL) {
        guard !Drafts().contains(url) else { return }
        super.noteNewRecentDocumentURL(url)
    }

    /// The review a quit makes of unsaved documents. Where the Mac keeps an app's windows when it quits (Desktop &
    /// Dock ▸ Close windows when quitting an application, off), an untitled scene is not asked about: it waits on
    /// disk and opens again, untitled, at the next launch. Where the Mac closes them, each is asked about.
    override func reviewUnsavedDocuments(withAlertTitle title: String?, cancellable: Bool, delegate: Any?,
                                         didReviewAllSelector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        if UserDefaults.standard.bool(forKey: "NSQuitAlwaysKeepsWindows") {
            for case let document as Document in documents { document.waitForRelaunch() }
        }
        super.reviewUnsavedDocuments(withAlertTitle: title, cancellable: cancellable, delegate: delegate,
                                     didReviewAllSelector: didReviewAllSelector, contextInfo: contextInfo)
    }

    /// At launch: the list of recent documents loses every draft an older build noted there, and the drafts no
    /// open document has are opened again, untitled, oldest first. The first launch of a build that does this
    /// moves those drafts to the Trash instead, once: they are what older builds left behind, some of them weeks
    /// old. It answers whether a window was opened.
    func openWaitingDrafts() -> Bool {
        let drafts = Drafts()
        let recents = recentDocumentURLs
        if recents.contains(where: drafts.contains) {
            clearRecentDocuments(nil)
            for url in recents.reversed() where !drafts.contains(url) { noteNewRecentDocumentURL(url) }
        }
        let waiting = drafts.unheld(by: documents.compactMap { ($0 as? Document)?.sceneURL })
        guard UserDefaults.standard.bool(forKey: Self.trashedKey) else {
            UserDefaults.standard.set(true, forKey: Self.trashedKey)
            waiting.forEach(drafts.trash)
            return false
        }
        var opened = false
        for url in waiting where (try? openUntitled(draft: url)) != nil { opened = true }
        return opened
    }

    /// Set once the drafts older builds left behind have gone to the Trash.
    private static let trashedKey = "DraftsOfOlderBuildsTrashed"

    override func runModalOpenPanel(_ openPanel: NSOpenPanel, forTypes types: [String]?) -> Int {
        let chooser = NewChooser(openPanel)
        openPanel.accessoryView = chooser.view
        openPanel.isAccessoryViewDisclosed = true
        let response = withExtendedLifetime(chooser) { asked(openPanel) { super.runModalOpenPanel(openPanel, forTypes: types) } }
        chooser.finish()
        return response
    }

    /// File ▸ Open… and the launch's panel may come this way instead, the panel not modal.
    override func beginOpenPanel(_ openPanel: NSOpenPanel, forTypes inTypes: [String]?, completionHandler: @escaping (Int) -> Void) {
        let chooser = NewChooser(openPanel)
        openPanel.accessoryView = chooser.view
        openPanel.isAccessoryViewDisclosed = true
        let asking = askingForScene
        askingForScene = false
        if asking { askingPanel = openPanel }
        super.beginOpenPanel(openPanel, forTypes: inTypes) { response in
            if asking { self.askingPanel = nil }
            completionHandler(response)
            chooser.finish()
        }
    }

    /// The panel that asks for a scene when the app has no document open, the launch's or a Dock reopen's: up
    /// until it is answered, so it is never asked twice, and closed if a scene opens some other way meanwhile, from
    /// the Finder or Open Recent.
    private(set) weak var askingPanel: NSOpenPanel?

    /// Set by `askForScene` for the one Open panel it is about to begin.
    private var askingForScene = false

    /// The Open panel, as the panel that asks for a scene, unless one is already up.
    func askForScene() {
        guard askingPanel == nil, NSApp.modalWindow == nil,
              !NSApp.windows.contains(where: { $0 is NSOpenPanel && $0.isVisible }) else { return }
        askingForScene = true
        openDocument(nil)
        askingForScene = false
    }

    /// A modal Open panel run while asking is the asking panel too.
    private func asked(_ panel: NSOpenPanel, _ run: () -> Int) -> Int {
        guard askingForScene else { return run() }
        askingForScene = false
        askingPanel = panel
        defer { askingPanel = nil }
        return run()
    }

    /// A scene that opens while the asking panel is up answers it: the panel goes.
    override func addDocument(_ document: NSDocument) {
        super.addDocument(document)
        askingPanel?.cancel(nil)
    }

    /// The accessory: one button, which ends the Open panel and says New was chosen.
    private final class NewChooser: NSObject {
        let view: NSView
        private(set) var chosen = false
        private weak var panel: NSOpenPanel?

        init(_ panel: NSOpenPanel) {
            self.panel = panel
            let button = NSButton(title: "New Document", target: nil, action: nil)
            button.bezelStyle = .push
            let row = NSStackView(views: [button])
            row.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
            view = row
            super.init()
            button.target = self
            button.action = #selector(choose)
        }

        @objc private func choose() {
            chosen = true
            panel?.cancel(nil)
        }

        /// Once the panel has gone: New, if it was chosen, so the new window does not open under the Open panel.
        func finish() {
            guard chosen else { return }
            DispatchQueue.main.async { NSApp.sendAction(#selector(AppDelegate.newScene(_:)), to: nil, from: nil) }
        }
    }
}

@main @MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The application keeps its delegate weakly.
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        // AppKit adds no Start Dictation… of its own: Edit's, on ⌘D, is the one.
        UserDefaults.standard.register(defaults: [Dictation.disabledSystemItem: true])
        // The first document controller made is the shared one, so Liven's is made before anything asks for it.
        _ = LivenDocumentController()
        app.delegate = delegate
        app.run()
    }

    func applicationWillFinishLaunching(_ note: Notification) {
        NSApp.mainMenu = MainMenu.make()
        DiskCaching.useStandard()
        showAppearance()
        appearanceObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil,
                                                                    queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if self?.settingsWatch.changed() == true { self?.showAppearance() } }
        }
        watchDictation()
    }

    private var appearanceObserver: NSObjectProtocol?
    private let settingsWatch = SettingsWatch()

    /// The appearance Settings ▸ General chose: the system's, or light or dark whatever the system is set to.
    private func showAppearance() {
        let wanted: NSAppearance?
        switch Settings().appearance {
        case .system: wanted = nil
        case .light: wanted = NSAppearance(named: .aqua)
        case .dark: wanted = NSAppearance(named: .darkAqua)
        }
        if NSApp.appearance?.name != wanted?.name { NSApp.appearance = wanted }
    }

    /// Each open scene's transcript is kept, its pictures copied in; then the frames its own prompts were sent with
    /// go with the app. Only this app's sessions are discarded: another Liven running beside it keeps its own, whose
    /// assistant may be drawing into them now.
    func applicationWillTerminate(_ note: Notification) {
        for case let document as Document in NSDocumentController.shared.documents {
            document.keepTranscript()
            document.discardPictures()
        }
    }

    /// Launched with no file to open: it asks for a scene to open (File ▸ New is beside it, under its own panel).
    /// AppKit calls this only for a launch with nothing to open, never for one from a document the Finder opens, so
    /// a double-clicked file opens with no panel before it, as any Mac document app's does.
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { true }

    func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        if !openDraftsOnce() { askForScene() }
        return true
    }

    /// The untitled scenes the last run left are opened again, whatever else the launch opens.
    func applicationDidFinishLaunching(_ note: Notification) {
        openDraftsOnce()
    }

    /// The launch's one look for waiting drafts, from whichever of the two above comes first; it answers whether
    /// it opened a window.
    @discardableResult
    private func openDraftsOnce() -> Bool {
        guard !lookedForDrafts else { return false }
        lookedForDrafts = true
        return (NSDocumentController.shared as? LivenDocumentController)?.openWaitingDrafts() ?? false
    }

    private var lookedForDrafts = false

    /// A click on the Dock icon, the app already active or not: with no document open it asks for a scene, whatever
    /// other window (Settings, About) is showing; with one, AppKit brings a minimized window back as usual. These
    /// two, the launch and the Dock's reopen, are the only times the app asks unprompted, as the Mac's convention
    /// has it: being made active (by the app switcher, by a document opened from the Finder, or by anything else)
    /// never shows a panel, since an activation cannot know a document is on its way.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard Self.hasDocument else {
            askForScene()
            return false
        }
        return !hasVisibleWindows
    }

    /// Whether any document is open: a scene or a cast member, shown, minimized or behind another.
    private static var hasDocument: Bool { !NSDocumentController.shared.documents.isEmpty }

    /// The open panel with its New Document button, unless it, or any other panel run modally, is already up:
    /// a launch and a reopen can both ask at once.
    private func askForScene() {
        (NSDocumentController.shared as? LivenDocumentController)?.askForScene()
    }

    /// File ▸ New: an untitled scene at the size and rate Settings gives new scenes, opened at once with no panel.
    /// It holds its size and rate and nothing else; Format ▸ Canvas Size… changes the size, and Save names it.
    @objc func newScene(_ sender: Any?) {
        let settings = Settings()
        let size = settings.newSceneSize
        openDraft(SceneText.new(width: size.width, height: size.height, settings: settings))
    }

    /// A new untitled scene holding `text`, written where drafts are kept (`Drafts`) and opened untitled.
    func openDraft(_ text: String, ext: String = SceneFiles.own) {
        let url: URL
        do {
            url = try Drafts().make(text, ext: ext)
        } catch {
            NSAlert(error: error).runModal()
            return
        }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSAlert(error: error).runModal() }
        }
    }

    /// The library folder, one for every window: its `styles/` is where styles are looked up, and the library
    /// panel lists its cast members and styles. The open panel can make a new folder; nothing is made in it
    /// until something is saved there. Choosing it opens every scene again with its styles.
    @objc func chooseLibraryFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.message = "Choose the library folder: its `styles` and its `props` (the External Cast) are what every movie can use."
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = Settings().libraryFolder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Settings().libraryFolder = url
        reopenAll()
    }

    /// Liven ▸ About Liven: the standard panel, its credits the work Liven carries that is not its own, each with
    /// its license linked to the full text, and the notices file the app carries.
    @objc func showAbout(_ sender: Any?) {
        let small = NSFont.systemFont(ofSize: Pane.captionSize)
        let plain: [NSAttributedString.Key: Any] = [.font: small, .foregroundColor: NSColor.labelColor]
        let credits = NSMutableAttributedString()
        for credit in AboutCredits.all {
            if credits.length > 0 { credits.append(NSAttributedString(string: "\n", attributes: plain)) }
            let line = NSMutableAttributedString(string: credit.line, attributes: plain)
            if let link = credit.link, let license = credit.license {
                let range = (credit.line as NSString).range(of: link)
                if range.location != NSNotFound { line.addAttribute(.link, value: license, range: range) }
            }
            if let italic = credit.italic {
                let range = (credit.line as NSString).range(of: italic)
                let face = NSFontManager.shared.convert(small, toHaveTrait: .italicFontMask)
                if range.location != NSNotFound { line.addAttribute(.font, value: face, range: range) }
            }
            credits.append(line)
        }
        if let notices = AboutCredits.notices() {
            credits.append(NSAttributedString(string: "\n", attributes: plain))
            let line = NSMutableAttributedString(string: "Third-party notices", attributes: plain)
            line.addAttribute(.link, value: notices, range: NSRange(location: 0, length: line.length))
            credits.append(line)
        }
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        credits.addAttribute(.paragraphStyle, value: centered, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    /// Liven ▸ Settings…: the one settings window, General and AI.
    @objc func showSettings(_ sender: Any?) {
        SettingsWindowController.shared.show()
    }

    /// Back to the built-in look: no library, and no styles folder from before there was one.
    @objc func clearLibrary(_ sender: Any?) {
        Settings().clearLibrary()
        reopenAll()
    }

    private func reopenAll() {
        for case let document as Document in NSDocumentController.shared.documents { document.reload() }
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(clearLibrary(_:)) { return Settings().stylesFolder != nil }
        if item.action == #selector(newCastMember(_:)) { return NewCastMember.folder(scene: Self.frontScene, library: Settings().library) != nil }
        if item.action == #selector(toggleDictation(_:)) {
            item.title = Dictation.title(dictating: dictating)
            return Dictation.enabled(textHasKeys: Self.textHasKeys, dictating: dictating)
        }
        return true
    }

    /// Whether macOS dictation is running, as AppKit's text input says as it starts and ends.
    private var dictating = false
    private var dictationObservers: [NSObjectProtocol] = []

    private func watchDictation() {
        for (name, running) in [(Dictation.startedNotification, true), (Dictation.endedNotification, false)] {
            dictationObservers.append(NotificationCenter.default.addObserver(forName: NSNotification.Name(name), object: nil,
                                                                             queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.dictating = running }
            })
        }
    }

    /// Whether a text that can be typed in has the keys: the Script, the prompt, or a field's editor.
    private static var textHasKeys: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.isEditable ?? false
    }

    /// Edit ▸ Start Dictation (⌘D): macOS dictation into the text that has the keys, and while it runs, Stop
    /// Dictation. AppKit's application starts it; only the text input context's own stop ends it, which a second
    /// start, the application's `stopDictation:` and taking the keys away do not, so that is asked where the context
    /// has it, and the application's stop otherwise.
    @objc func toggleDictation(_ sender: Any?) {
        guard dictating else {
            NSApp.sendAction(Selector(("startDictation:")), to: nil, from: sender)
            return
        }
        let stop = Selector(("_stopDictation:"))
        if let context = NSTextInputContext.current, context.responds(to: stop) {
            context.perform(stop, with: nil)
        } else {
            NSApp.sendAction(Selector(("stopDictation:")), to: nil, from: sender)
        }
        dictating = false
    }
}

extension UTType {
    /// A scene's own type, `.liven`, which the app exports (`App/Info.plist`); from the extension where the app runs
    /// unbundled and the type is not declared.
    static var livenScene: UTType {
        UTType("com.kocienda.liven-scene") ?? UTType(filenameExtension: SceneFiles.own) ?? .plainText
    }

    /// The type of a file with `ext`, for a save panel.
    static func scene(_ ext: String) -> UTType {
        ext == SceneFiles.own ? .livenScene : UTType(filenameExtension: ext) ?? .plainText
    }
}

/// The menu bar: the application menu, File, Edit, Text, Insert, View, Format, Modify, Playback, Score, Window and Help. Every
/// item acts through the responder chain, so the front document answers File's and the front window's controller
/// answers Playback's.
enum MainMenu {
    @MainActor static func make() -> NSMenu {
        let bar = NSMenu()
        bar.addItem(submenu(appMenu()))
        bar.addItem(submenu(fileMenu()))
        bar.addItem(submenu(editMenu()))
        bar.addItem(submenu(textMenu()))
        bar.addItem(submenu(insertMenu()))
        bar.addItem(submenu(viewMenu()))
        bar.addItem(submenu(formatMenu()))
        bar.addItem(submenu(modifyMenu()))
        bar.addItem(submenu(playbackMenu()))
        bar.addItem(submenu(scoreMenu()))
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
        // The app's own name, which a debug build's bundle gives as Liven-debug.
        let name = Product.name
        let m = NSMenu(title: name)
        m.addItem(item("About \(name)", #selector(AppDelegate.showAbout(_:))))
        m.addItem(.separator())
        m.addItem(item("Settings…", #selector(AppDelegate.showSettings(_:)), ","))
        m.addItem(.separator())
        let services = NSMenu(title: "Services")
        m.addItem(submenu(services))
        NSApp.servicesMenu = services
        m.addItem(.separator())
        m.addItem(item("Hide \(name)", #selector(NSApplication.hide(_:)), "h"))
        m.addItem(item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        m.addItem(item("Show All", #selector(NSApplication.unhideAllApplications(_:))))
        m.addItem(.separator())
        m.addItem(item("Quit \(name)", #selector(NSApplication.terminate(_:)), "q"))
        return m
    }

    private static func fileMenu() -> NSMenu {
        // The items are `FileMenu`'s table, one a case, each sent to its selector here.
        // Open Recent is not built here: AppKit puts its own in after Open… for a document-based app.
        let m = NSMenu(title: FileMenu.title)
        for command in FileMenu.Command.allCases {
            if command.startsGroup { m.addItem(.separator()) }
            let action: Selector?
            switch command {
            case .new: action = #selector(AppDelegate.newScene(_:))
            case .newCastMember: action = #selector(AppDelegate.newCastMember(_:))
            case .open: action = #selector(NSDocumentController.openDocument(_:))
            case .close: action = #selector(NSWindow.performClose(_:))
            case .save: action = #selector(NSDocument.save(_:))
            case .saveAs: action = #selector(Document.saveSceneAs(_:))
            case .importFile: action = #selector(DocumentWindowController.importFile(_:))
            case .export:
                m.addItem(submenu(exportMenu()))
                continue
            }
            m.addItem(item(command.title, action, command.key, modifiers(shift: command.shift, option: command.option)))
        }
        return m
    }

    /// File ▸ Export: the seven exports of `FileMenu.Export`, each sent to its selector.
    private static func exportMenu() -> NSMenu {
        let m = NSMenu(title: FileMenu.Export.menuTitle)
        for export in FileMenu.Export.allCases {
            let action: Selector
            switch export {
            case .video: action = #selector(DocumentWindowController.exportMovie(_:))
            case .frames: action = #selector(DocumentWindowController.exportFrames(_:))
            case .frame: action = #selector(DocumentWindowController.exportFrame(_:))
            case .stills: action = #selector(DocumentWindowController.exportStills(_:))
            case .shots: action = #selector(DocumentWindowController.exportShots(_:))
            case .storyboard: action = #selector(DocumentWindowController.exportStoryboard(_:))
            case .folder: action = #selector(AppDelegate.exportFolder(_:))
            }
            m.addItem(item(export.title, action, export.key, modifiers(shift: export.shift, option: export.option)))
        }
        return m
    }

    /// Command, with Shift and Option where the table says.
    private static func modifiers(shift: Bool, option: Bool) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = .command
        if shift { flags.insert(.shift) }
        if option { flags.insert(.option) }
        return flags
    }

    private static func editMenu() -> NSMenu {
        let m = NSMenu(title: "Edit")
        // `undo:` and `redo:`, answered by the Script, the window and every text view, named through the Script's.
        m.addItem(item("Undo", #selector(UnderlingScriptTextView.undo(_:)), "z"))
        m.addItem(item("Redo", #selector(UnderlingScriptTextView.redo(_:)), "z", [.command, .shift]))
        m.addItem(.separator())
        m.addItem(item("Cut", #selector(NSText.cut(_:)), "x"))
        m.addItem(item("Copy", #selector(NSText.copy(_:)), "c"))
        // The three variants, answered by the Script and the prompt.
        m.addItem(item("Copy as Plain Text", UnderlingTextMenu.copyAsPlainText, "c", [.command, .option, .shift]))
        m.addItem(item("Paste", #selector(NSText.paste(_:)), "v"))
        m.addItem(item("Paste as Quote", UnderlingTextMenu.pasteAsQuote, "v", [.command, .option]))
        m.addItem(item("Paste as Plain Text", UnderlingTextMenu.pasteAsPlainText, "v", [.command, .option, .shift]))
        m.addItem(item("Select All", #selector(NSText.selectAll(_:)), "a"))
        m.addItem(item(Dictation.title(dictating: false), #selector(AppDelegate.toggleDictation(_:)), Dictation.key))
        m.addItem(.separator())
        m.addItem(submenu(findMenu()))
        m.addItem(.separator())
        // Delete is the Delete key, which the canvas hands to the same action.
        m.addItem(item("Delete", #selector(DocumentWindowController.deleteSelection(_:))))
        m.addItem(item("Duplicate", #selector(DocumentWindowController.duplicateSelection(_:)), Dictation.duplicateKey, [.command, .shift]))
        m.addItem(item(Outlining.name, #selector(DocumentWindowController.convertToPaths(_:))))
        m.addItem(item(Outlining.penName, #selector(DocumentWindowController.convertToPenPath(_:))))
        m.addItem(.separator())
        m.addItem(item("Edit Cast Member", #selector(DocumentWindowController.editCastMember(_:))))
        m.addItem(item("Mention Selection", #selector(DocumentWindowController.mentionSelection(_:))))
        m.addItem(item("Insert File…", #selector(DocumentWindowController.insertFile(_:)), "i", [.command, .shift]))
        m.addItem(item(Importing.whatNext, #selector(DocumentWindowController.whatNext(_:)), ""))
        m.addItem(item(Compacting.title, #selector(DocumentWindowController.compactConversation(_:)), ""))
        // The prepared prompts, each sent in the movie's own conversation.
        m.addItem(item(CastForScript.title, #selector(DocumentWindowController.makeCastForScript(_:))))
        m.addItem(item(ShotsForScript.title, #selector(DocumentWindowController.makeShotsForScript(_:))))
        m.addItem(item(TranscriptionCheck.title, #selector(DocumentWindowController.checkTranscription(_:))))
        return m
    }

    /// A new shape of each kind the engine has, in the engine's order. The window's toolbar offers the same kinds
    /// (`DocumentToolbar`), and the front window's controller answers both. A kind a preset brings shows only while
    /// the preset is installed (`KindsMenu`).
    private static func insertMenu() -> NSMenu {
        let m = NSMenu(title: "Insert")
        insertItems().forEach(m.addItem)
        m.delegate = KindsMenu.shared
        return m
    }

    /// One item per kind of `ShapeKinds.all`, with the kind's summary as its tooltip, so a kind added to the engine
    /// is offered without another edit here; and after them Cast Member, whose submenu lists the cast members to place.
    static func insertItems() -> [NSMenuItem] {
        let kinds = ShapeKinds.all.map { kind in
            let i = item(Inserting.title(kind.name) + (kind.name == "picture" ? "…" : ""), #selector(DocumentWindowController.insertShape(_:)))
            i.representedObject = kind.name
            i.toolTip = kind.summary
            return i
        }
        let members = NSMenu(title: "Cast Member")
        members.delegate = CastMemberMenu.shared
        // The front window answers for the item, and hides it in a cast member's window: a cast member file holds no other.
        let castMember = submenu(members)
        castMember.action = #selector(DocumentWindowController.castMembersMenu(_:))
        return kinds + [.separator(), castMember]
    }

    /// The sidebar and its tabs, the Shots tab on ⌥⌘B, and the Property Inspector, each shown or hidden in every window, the inspector on Keynote's key,
    /// the Score expanded or collapsed in this window, and what its ruler counts in; then the window's toolbar, shown or hidden and
    /// customized, which the window itself answers. AppKit adds Enter Full Screen after them.
    private static func viewMenu() -> NSMenu {
        let m = NSMenu(title: "View")
        m.addItem(item("Hide Sidebar", #selector(DocumentWindowController.toggleSidebar(_:)), "s", [.command, .control]))
        for tab in SidebarTab.allCases {
            let i = item(tab.title, #selector(DocumentWindowController.chooseSidebarTab(_:)), tab.key, [.command, .option])
            i.representedObject = tab.rawValue
            m.addItem(i)
        }
        m.addItem(.separator())
        m.addItem(item("AI Settings…", #selector(DocumentWindowController.showAISettings(_:)), "i", [.command, .control]))
        m.addItem(item("Clear Transcript…", #selector(DocumentWindowController.clearTranscript(_:))))
        m.addItem(.separator())
        m.addItem(item("Hide Property Inspector", #selector(DocumentWindowController.toggleInspector(_:)), "i", [.command, .option]))
        m.addItem(item("Reset Inspector Sections", #selector(DocumentWindowController.resetInspectorSections(_:))))
        m.addItem(item("Expand Score", #selector(DocumentWindowController.toggleTimeline(_:)), "t", [.command, .option]))
        m.addItem(item("Switch to Night", #selector(DocumentWindowController.switchDayNight(_:)), "n", [.command, .option]))
        let units = NSMenu(title: "Ruler Units")
        for u in RulerUnits.allCases {
            let i = item(u.title, #selector(DocumentWindowController.chooseRulerUnits(_:)))
            i.representedObject = u.rawValue
            units.addItem(i)
        }
        m.addItem(submenu(units))
        m.addItem(item("Onion Skin", #selector(DocumentWindowController.toggleOnionSkin(_:)), "o", [.command, .option]))
        m.addItem(item("Show Invisibles", #selector(DocumentWindowController.toggleInvisibles(_:))))
        m.addItem(.separator())
        // The Stage's zoom, on Final Cut Pro's keys.
        m.addItem(item("Zoom In", #selector(DocumentWindowController.zoomIn(_:)), "="))
        m.addItem(item("Zoom Out", #selector(DocumentWindowController.zoomOut(_:)), "-"))
        m.addItem(item("Zoom to Fit", #selector(DocumentWindowController.zoomToFit(_:)), "z", [.shift]))
        m.addItem(.separator())
        m.addItem(item("Show Toolbar", #selector(NSWindow.toggleToolbarShown(_:))))
        m.addItem(item("Customize Toolbar…", #selector(NSWindow.runToolbarCustomizationPalette(_:))))
        return m
    }

    /// The Stage: its size, from the same table as File ▸ New. The front document answers it.
    private static func formatMenu() -> NSMenu {
        let m = NSMenu(title: "Format")
        m.addItem(item("Stage Size…", #selector(Document.chooseCanvasSize(_:))))
        return m
    }

    /// Modify, Director's menu for changing the sprites chosen: the draw order, which is the order of the `[[shape]]`
    /// entries in the file, on Keynote's keys, the rest pose, and the selection saved as a cast member.
    private static func modifyMenu() -> NSMenu {
        let m = NSMenu(title: "Modify")
        m.addItem(item("Bring to Front", #selector(DocumentWindowController.bringToFront(_:)), "f", [.command, .shift]))
        m.addItem(item("Bring Forward", #selector(DocumentWindowController.bringForward(_:)), "f", [.command, .shift, .option]))
        m.addItem(item("Send Backward", #selector(DocumentWindowController.sendBackward(_:)), "b", [.command, .shift, .option]))
        m.addItem(item("Send to Back", #selector(DocumentWindowController.sendToBack(_:)), "b", [.command, .shift]))
        m.addItem(.separator())
        m.addItem(item("Reset to Rest", #selector(DocumentWindowController.resetToRest(_:))))
        m.addItem(.separator())
        m.addItem(item("Save Selection as Cast Member…", #selector(DocumentWindowController.saveSelectionAsCastMember(_:))))
        return m
    }

    /// The transport, on the keys every player has: Space plays and pauses, the arrows step one frame, Home and End
    /// go to the first and last. The front window's controller answers them; with something selected on the canvas,
    /// the arrows nudge it instead.
    private static func playbackMenu() -> NSMenu {
        let m = NSMenu(title: "Playback")
        m.addItem(item("Play", #selector(DocumentWindowController.togglePlayback(_:)), " ", []))
        m.addItem(item("Loop", #selector(DocumentWindowController.toggleLoop(_:)), "l"))
        m.addItem(item("Play Shot Only", #selector(DocumentWindowController.togglePlayShotOnly(_:)), "", []))
        m.addItem(.separator())
        m.addItem(item("Back One Frame", #selector(DocumentWindowController.stepBackward(_:)), key(NSLeftArrowFunctionKey), []))
        m.addItem(item("Forward One Frame", #selector(DocumentWindowController.stepForward(_:)), key(NSRightArrowFunctionKey), []))
        m.addItem(.separator())
        m.addItem(item("Go to Start", #selector(DocumentWindowController.goToStart(_:)), key(NSHomeFunctionKey), []))
        m.addItem(item("Go to End", #selector(DocumentWindowController.goToEnd(_:)), key(NSEndFunctionKey), []))
        return m
    }

    /// The Score's markers and stills, which its ruler shows: one added where the playhead stands, its name opened
    /// for typing. A marker is written as a beat of `[beats]`.
    private static func scoreMenu() -> NSMenu {
        let m = NSMenu(title: "Score")
        m.addItem(item("Add Marker at Playhead", #selector(DocumentWindowController.addBeatAtPlayhead(_:))))
        m.addItem(item("Add Still at Playhead", #selector(DocumentWindowController.addStillAtPlayhead(_:))))
        m.addItem(item("Set Poster Frame at Playhead", #selector(DocumentWindowController.setPosterFrameAtPlayhead(_:))))
        m.addItem(item("Clear Poster Frame", #selector(DocumentWindowController.clearPosterFrame(_:))))
        m.addItem(.separator())
        m.addItem(item(NewShot.title, #selector(DocumentWindowController.newShot(_:)), "\r"))
        m.addItem(item(NewShot.silentTitle, #selector(DocumentWindowController.newSilentShot(_:)), "\r", [.shift, .command]))
        m.addItem(item("Set Board Frame at Playhead", #selector(DocumentWindowController.setBoardFrameAtPlayhead(_:))))
        m.addItem(item("Insert Shot Note", #selector(DocumentWindowController.insertShotNote(_:))))
        m.addItem(item(ScriptShotComments.makeAllTitle, #selector(DocumentWindowController.makeAllShotsFromComments(_:))))
        m.addItem(.separator())
        m.addItem(item("Previous Shot", #selector(DocumentWindowController.previousShotHead(_:)), key(NSUpArrowFunctionKey), [.control, .command]))
        m.addItem(item("Next Shot", #selector(DocumentWindowController.nextShotHead(_:)), key(NSDownArrowFunctionKey), [.control, .command]))
        return m
    }

    private static func key(_ functionKey: Int) -> String {
        String(Character(UnicodeScalar(UInt16(functionKey))!))
    }

    /// The Text menu, third after File and Edit as Tug's is: its twelve commands in Tug's order on Tug's chords, then
    /// under a rule the line commands both editors have on keys of their own, listed so they can be found. Each item
    /// names its command in `representedObject` and reaches whichever editor has the keys, the Script or the prompt;
    /// with neither, as on the Stage, every item is disabled.
    static func textMenu() -> NSMenu {
        let m = NSMenu(title: "Text")
        for command in UnderlingTextCommands.Command.allCases {
            let chord = textChord(command)
            let i = item(command.title, UnderlingTextMenu.textAction, chord?.key ?? "", chord?.modifiers ?? .command)
            i.representedObject = command.rawValue
            m.addItem(i)
            if command == .commentBlock || command == .removeLineBreaks || command == .straightenQuotes
                || command == .stripQuotes || command == .zapGremlins {
                m.addItem(.separator())
            }
        }
        let lines: [(String, UnderlingLineEditing.Command, String, NSEvent.ModifierFlags)] = [
            ("Move Line Up", .moveUp, key(NSUpArrowFunctionKey), [.option]),
            ("Move Line Down", .moveDown, key(NSDownArrowFunctionKey), [.option]),
            ("Duplicate Line", .duplicateDown, key(NSDownArrowFunctionKey), [.option, .shift]),
            ("Delete Line", .deleteLine, "k", [.command, .shift]),
            ("Shift Left", .outdent, "[", [.command]),
            ("Shift Right", .indent, "]", [.command]),
        ]
        for (title, command, chord, modifiers) in lines {
            let i = item(title, UnderlingTextMenu.lineAction, chord, modifiers)
            i.representedObject = command.rawValue
            m.addItem(i)
        }
        return m
    }

    /// The chord a Text menu command is on, Tug's; nil for the six that have none.
    static func textChord(_ command: UnderlingTextCommands.Command) -> (key: String, modifiers: NSEvent.ModifierFlags)? {
        switch command {
        case .makeUppercase: return ("u", [.command, .option])
        case .makeLowercase: return ("l", [.command, .option])
        case .commentLines: return ("/", [.command, .option])
        case .commentBlock: return ("/", [.command, .option, .shift])
        case .increaseQuoteLevel: return ("'", [.command])
        case .decreaseQuoteLevel: return ("'", [.command, .shift])
        default: return nil
        }
    }

    /// Edit ▸ Find: the find bar's seven commands on Tug's chords, answered by the Script or the prompt, whichever has
    /// the keys, and by the bar while its fields do; disabled elsewhere, so the Stage's keys are as they were. ⌘E is
    /// also File's Export Video: an editor with the keys takes it first, as Use Selection for Find, and everywhere
    /// else it exports.
    static func findMenu() -> NSMenu {
        let m = NSMenu(title: "Find")
        let chords: [UnderlingFindCommand: (String, NSEvent.ModifierFlags)] = [
            .find: ("f", [.command]), .findNext: ("g", [.command]), .findPrevious: ("g", [.command, .shift]),
            .useSelection: ("e", [.command]), .findAndReplace: ("f", [.command, .option]),
            .replace: ("g", [.command, .option]), .replaceAll: ("g", [.command, .option, .shift]),
        ]
        for command in UnderlingFindCommand.allCases {
            let chord = chords[command]!
            let i = item(command.title, UnderlingFindCommand.action, chord.0, chord.1)
            i.representedObject = command.rawValue
            m.addItem(i)
            if command == .useSelection { m.addItem(.separator()) }
        }
        return m
    }

    private static func windowMenu() -> NSMenu {
        let m = NSMenu(title: "Window")
        m.addItem(item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"))
        m.addItem(item("Zoom", #selector(NSWindow.performZoom(_:))))
        m.addItem(.separator())
        // The parts of a scene's window under Director's names, each shown and brought forward in the front window,
        // on Director's keys where it had one: the Stage, the Control Panel (the toolbar), the Cast, the Score, the
        // Property Inspector and the Library Palette, the inspector's pane that holds the behaviors.
        for part in WindowPart.allCases {
            let i = item(part.title, #selector(DocumentWindowController.showWindowPart(_:)), part.key)
            i.representedObject = part.rawValue
            m.addItem(i)
        }
        m.addItem(.separator())
        m.addItem(item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:))))
        return m
    }

    private static func helpMenu() -> NSMenu {
        NSMenu(title: "Help")
    }
}
