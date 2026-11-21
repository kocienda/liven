// The document: one scene file. It holds the file as written (`SceneFile`) beside the drawing made from it, and
// changes the file through it, so an edit touches only what it names; and it watches the files the drawing was made
// from, reading them again when one changes. A read that fails keeps the last good drawing, and says why. It opens
// with the app's styles folder and the bindings file chosen for its path, both kept in the defaults.
//
// Every change goes through `perform`: the edits, one guarded save, and one step in the document's own undo manager
// (`Editing`). The app's own save coming back through the watch changes nothing; a scene file changed by anybody else
// is read again and clears the undo steps, which describe a file that no longer exists.
//
// A prompt is the other way the file changes: the AI writes it while the request runs, the watch shows each change,
// and the whole prompt is one undo step back to the text from before the send. Its writes are the prompt's own, so
// they clear nothing while it runs.

import AppKit
import LivenAppCore
import LivenKit

/// The document class `App/Info.plist` names, under a name both builds give it: the package's module is LivenApp
/// and the Xcode project's is Liven.
@objc(LivenDocument)
final class Document: NSDocument {
    /// The last scene that opened. A later read that fails leaves it here, so the window keeps its picture.
    private(set) var scene: LoadedScene?
    /// Why the file does not read as it stands now, in the engine's words; nil when it does.
    private(set) var failure: String?
    /// Counts the scenes that have opened, so a window can tell a new drawing from the one it has.
    private(set) var version = 0

    private var watcher: PathWatcher?
    /// What the scene was last opened with.
    private(set) var options = OpenOptions()
    /// Set for a prop file, which is drawn standing alone and edited as a scene is (`PropDocument`): the scene it
    /// was opened from and which use of it there, or nothing round it. Nil for a scene.
    private(set) var prop: PropDocument.Setting?
    var isProp: Bool { prop != nil }
    /// Whether the file has been taken for a prop or a scene, which is decided once, as it first opens.
    private var kindDecided = false
    /// What the props about to be opened by Edit Prop or from the library panel are to be drawn in, by path: each
    /// is taken by its document as it first reads.
    static var opening: [String: PropDocument.Setting] = [:]
    /// Why the last change was not saved, for the window's bar; nil once a change saves or the file is read again.
    private(set) var notice: String?
    /// One step per saved change. It is the document's own, not NSDocument's, so a change never marks the document
    /// edited: there is nothing unsaved to mark. The window hands it to the Edit menu.
    let undoer = UndoManager()
    /// The files besides the scene file as they were when last read: what tells another file's change from the
    /// app's own save of the scene.
    private var others: ChangeDetector.Reading = [:]
    /// The exchange of this document's prompts, which lives as long as the document is open.
    private(set) var exchange = Exchange()
    /// The request under way, which Stop cancels.
    private var prompting: Task<Void, Never>?
    /// The document's Claude Code connection, kept so that its prompts are one conversation.
    private var claudeCode: ClaudeCodeConnection {
        if let made = claudeCodeMade { return made }
        let made = ClaudeCodeConnection()
        claudeCodeMade = made
        return made
    }
    private var claudeCodeMade: ClaudeCodeConnection?
    /// The document's API connection, kept so that its prompts are one conversation.
    private lazy var api = AnthropicAPIConnection()

    /// An edit is saved by `SceneFile` the moment it is made, so there is nothing for AppKit to autosave.
    override class var autosavesInPlace: Bool { false }

    override init() {
        super.init()
        hasUndoManager = false
        undoer.groupsByEvent = false
    }

    /// Reading never fails the open: a file the engine refuses opens a window that says why, and stays open.
    override func read(from url: URL, ofType typeName: String) throws {
        load(url)
    }

    private func load(_ url: URL) {
        options = Settings().options(for: url)
        if !kindDecided {
            kindDecided = true
            if let asked = Document.opening.removeValue(forKey: url.standardizedFileURL.path) {
                prop = asked
            } else if PropDocument.isProp(url) {
                prop = PropDocument.Setting()
            }
        }
        prop?.styles = options.styles
        switch prop.map({ PropDocument.open(url, in: $0) }) ?? SceneLoad.open(url, with: options) {
        case .success(let loaded):
            adopt(loaded)
        case .failure(let refused):
            failure = refused.description
        }
    }

    /// The file in hand drawn, as a prop or as a scene.
    private func draw(_ file: SceneFile) throws -> LoadedScene {
        if let prop { return try PropDocument.draw(file, in: prop).get() }
        return try SceneLoad.draw(file, with: options).get()
    }

    /// Edit Prop on a file that is already open: it is drawn in the scene it is now opened from.
    func show(in setting: PropDocument.Setting) {
        kindDecided = true
        prop = setting
        reload()
    }

    /// A scene that read, from disk or from a save: shown, and taken as what the watch starts from.
    private func adopt(_ loaded: LoadedScene) {
        scene = loaded
        failure = nil
        version += 1
        others = ChangeDetector.read(watchedOthers)
    }

    /// The files to watch now: the scene and what its last good drawing was made from.
    private var watched: [URL] {
        guard let url = fileURL else { return [] }
        return Reload.watched(scene: url, sources: scene?.drawing.sources, also: options.watched + (prop?.watched ?? []))
    }

    private var watchedOthers: [URL] {
        watched.filter { $0.standardizedFileURL != fileURL?.standardizedFileURL }
    }

    override func makeWindowControllers() {
        addWindowController(DocumentWindowController(document: self))
        watcher = PathWatcher(watched) { [weak self] in self?.filesChanged() }
    }

    /// One of the watched files changed. The app's own save changes nothing; a style, prop or picture draws the
    /// scene again; the scene file changed by anybody else is read again and voids the undo steps.
    private func filesChanged() {
        guard let url = fileURL else { return }
        let disk = try? String(contentsOf: url, encoding: .utf8)
        let seen = Editing.seen(sceneOnDisk: disk, held: failure == nil ? scene?.file : nil, othersChanged: ChangeDetector.read(watchedOthers) != others)
        switch seen {
        case .nothing:
            watcher?.watch(watched)
        case .others:
            reload()
        case .outside:
            // The AI writing the file while a prompt runs is the prompt's own change, undone as one step at its end.
            if prompting == nil { undoer.removeAllActions() }
            notice = nil
            reload()
        }
    }

    /// What the scene opens with changed, or one of its files did: read the scene again, watch what it is now made
    /// from, and tell the window.
    func reload() {
        guard let url = fileURL else { return }
        load(url)
        changed()
    }

    private func changed() {
        watcher?.watch(watched)
        for case let controller as DocumentWindowController in windowControllers {
            controller.documentReloaded()
        }
    }

    // MARK: changing the file

    /// The edits made and saved at once, as one undo step. A change that does not draw is not saved; one the file
    /// refuses because it changed on disk is made again there if it still fits, and otherwise dropped, with a notice.
    func perform(_ edit: Edit) {
        guard failure == nil, let held = scene?.file else { return }
        var drawn: LoadedScene?
        let result = Editing.perform(edit, on: held) { drawn = try self.draw($0) }
        finish(result, drawn: drawn)
    }

    /// The edits made on a copy and drawn, unsaved: what a drag shows while it is under way. Nil when they do not draw.
    func preview(_ edit: Edit) -> LoadedScene? {
        guard failure == nil, let held = scene?.file, let file = try? Editing.preview(edit, on: held) else { return nil }
        return try? draw(file)
    }

    private func undo(_ step: UndoStep) {
        guard let held = scene?.file else { return }
        var drawn: LoadedScene?
        finish(Editing.undo(step, on: held) { drawn = try self.draw($0) }, drawn: drawn)
    }

    private func finish(_ result: EditResult, drawn: LoadedScene?) {
        switch result {
        case .saved(let file, let step):
            notice = nil
            if let drawn { adopt(LoadedScene(file: file, drawing: drawn.drawing)) }
            record(step)
        case .reapplied(let file, let step):
            notice = nil
            clearUndo()
            if let drawn { adopt(LoadedScene(file: file, drawing: drawn.drawing)) }
            record(step)
        case .dropped(_, let why):
            clearUndo()
            notice = why
            if let url = fileURL { load(url) }
        case .unchanged:
            return
        case .refused(let why):
            notice = why
        }
        changed()
    }

    /// One step on the undo stack, or on the redo stack while an undo is under way, as NSUndoManager does; the undo
    /// that is running has its group open already.
    private func record(_ step: UndoStep) {
        if undoer.isUndoing || undoer.isRedoing {
            undoer.registerUndo(withTarget: self) { $0.undo(step) }
            return
        }
        undoer.beginUndoGrouping()
        undoer.registerUndo(withTarget: self) { $0.undo(step) }
        undoer.setActionName(step.name)
        undoer.endUndoGrouping()
    }

    /// Every step dropped, after the undo or redo that may be running now has finished.
    private func clearUndo() {
        if undoer.isUndoing || undoer.isRedoing {
            DispatchQueue.main.async { [undoer] in undoer.removeAllActions() }
        } else {
            undoer.removeAllActions()
        }
    }

    // MARK: prompting

    /// The connection a prompt goes through now; none when none is chosen.
    private var connection: Connection? {
        switch Settings().connection {
        case .claudeCode: return claudeCode
        case .anthropicAPI: return api
        case nil: return nil
        }
    }

    /// Sends the prompt about this scene, with what the user is looking at, through the chosen connection. The
    /// exchange takes what comes back as it arrives; `update` is told each time it changes. However it ends, the file
    /// it left is read and the prompt is one undo step.
    func send(_ prompt: String, context: PromptContext, update: @escaping () -> Void) {
        guard prompting == nil, let url = fileURL else { return }
        exchange.begin(prompt)
        let before = PromptUndo(before: (try? String(contentsOf: url, encoding: .utf8)) ?? "")
        guard let connection else {
            exchange.end(.failed("No AI connection is chosen."))
            update()
            return
        }
        prompting = Task { [weak self] in
            let outcome: Exchange.Outcome
            do {
                let message = try await connection.send(PromptRequest(prompt: prompt, scene: url, context: context)) { step in
                    DispatchQueue.main.async {
                        self?.exchange.apply(step)
                        update()
                    }
                }
                outcome = .finished(message)
            } catch is CancellationError {
                outcome = .stopped
            } catch {
                outcome = .failed("\(error)")
            }
            // After any progress already queued, so the closing message is the last word.
            DispatchQueue.main.async {
                guard let self else { return }
                self.prompting = nil
                self.exchange.end(outcome)
                self.promptEnded(before, at: url)
                update()
            }
        }
        // Told only now, with the request standing, so whoever hears it sees a request under way.
        update()
    }

    /// Stop: the request ends; whatever it already wrote stays, and undo takes it out.
    func stopPrompt() {
        prompting?.cancel()
    }

    var isPrompting: Bool { prompting != nil }

    /// The file as the prompt left it, read and taken as the scene, with one undo step back to `before`.
    private func promptEnded(_ before: PromptUndo, at url: URL) {
        load(url)
        if failure == nil, let after = scene?.file?.text, let step = before.step(after: after) {
            notice = nil
            record(step)
        } else if failure != nil, (try? String(contentsOf: url, encoding: .utf8)) != before.before {
            notice = "The scene the AI left does not read; fix it or send another prompt."
        }
        changed()
    }

    /// Gives the scene a `.bind.json`, its cells' rects and its capture, remembered for this file's path.
    @objc func chooseBindings(_ sender: Any?) {
        guard let url = fileURL else { return }
        let panel = NSOpenPanel()
        panel.message = "Choose the bindings (.bind.json) this scene's cells and capture come from."
        panel.prompt = "Choose"
        panel.allowedContentTypes = [.json]
        panel.directoryURL = options.bindings?.deletingLastPathComponent() ?? url.deletingLastPathComponent()
        let finish = { [weak self] (response: NSApplication.ModalResponse) in
            guard response == .OK, let file = panel.url else { return }
            Settings().setBindings(file, for: url)
            self?.reload()
        }
        if let window = windowControllers.first?.window { panel.beginSheetModal(for: window, completionHandler: finish) } else { finish(panel.runModal()) }
    }

    /// Opens the scene with no bindings, its cells drawn as stand-in rects.
    @objc func removeBindings(_ sender: Any?) {
        guard let url = fileURL else { return }
        Settings().setBindings(nil, for: url)
        reload()
    }

    /// Format ▸ Canvas Size: a size from the table, or a custom one, set as the scene's `size`. The shapes stay
    /// where they are written: their places are frame pixels.
    @objc func chooseCanvasSize(_ sender: Any?) {
        guard let drawing = scene?.drawing, let window = windowControllers.first?.window else { return }
        let picker = SizePicker(width: Int(drawing.env.width), height: Int(drawing.env.height))
        let alert = NSAlert()
        alert.messageText = "Canvas Size"
        alert.informativeText = "The frame changes; the shapes stay where the scene places them."
        alert.addButton(withTitle: "Set Size")
        alert.addButton(withTitle: "Cancel")
        alert.accessoryView = picker
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            if let refusal = picker.refusal {
                let why = NSAlert()
                why.messageText = refusal
                why.beginSheetModal(for: window)
                return
            }
            self?.setCanvasSize(width: picker.width, height: picker.height)
        }
    }

    private func setCanvasSize(width: Int, height: Int) {
        perform(Edit("Canvas Size") { try SceneText.setSize(&$0, width: width, height: height) })
    }

    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        // A prop has no bindings and no size of its own: both are the scene's it is drawn in.
        if isProp, item.action == #selector(chooseBindings(_:)) || item.action == #selector(removeBindings(_:)) || item.action == #selector(chooseCanvasSize(_:)) { return false }
        if item.action == #selector(removeBindings(_:)) { return options.bindings != nil }
        // A `.json` scene has no `SceneFile` to write through, and a file that does not read has nothing to change.
        if item.action == #selector(chooseCanvasSize(_:)) { return scene?.file != nil && failure == nil }
        return super.validateMenuItem(item)
    }

    override func close() {
        prompting?.cancel()
        claudeCodeMade?.discardPictures()
        watcher?.stop()
        watcher = nil
        undoer.removeAllActions()
        super.close()
    }

    /// AppKit never saves the document: every change is written through `SceneFile`.
    override func data(ofType typeName: String) throws -> Data {
        throw LivenError("Liven writes a scene through its edits, not through Save")
    }
}
