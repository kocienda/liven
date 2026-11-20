// The document: one scene file, read and never written. It holds the file as written (`SceneFile`) beside the
// drawing made from it, so a later stage edits the thing that is already open; and it watches the files the drawing
// was made from, reading them again when one changes. A read that fails keeps the last good drawing, and says why.
// It opens with the app's styles folder and the bindings file chosen for its path, both kept in the defaults.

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

    /// A viewer writes nothing, so it has nothing to autosave.
    override class var autosavesInPlace: Bool { false }

    /// Reading never fails the open: a file the engine refuses opens a window that says why, and stays open.
    override func read(from url: URL, ofType typeName: String) throws {
        load(url)
    }

    private func load(_ url: URL) {
        options = Settings().options(for: url)
        switch SceneLoad.open(url, with: options) {
        case .success(let loaded):
            scene = loaded
            failure = nil
            version += 1
        case .failure(let refused):
            failure = refused.description
        }
    }

    /// The files to watch now: the scene and what its last good drawing was made from.
    private var watched: [URL] {
        guard let url = fileURL else { return [] }
        return Reload.watched(scene: url, sources: scene?.drawing.sources, also: options.watched)
    }

    override func makeWindowControllers() {
        addWindowController(DocumentWindowController(document: self))
        watcher = PathWatcher(watched) { [weak self] in self?.reload() }
    }

    /// One of the watched files changed, or what the scene opens with did: read the scene again, watch what it is now
    /// made from, and tell the window.
    func reload() {
        guard let url = fileURL else { return }
        load(url)
        watcher?.watch(watched)
        for case let controller as DocumentWindowController in windowControllers {
            controller.documentReloaded()
        }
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

    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(removeBindings(_:)) { return options.bindings != nil }
        return super.validateMenuItem(item)
    }

    override func close() {
        watcher?.stop()
        watcher = nil
        super.close()
    }

    /// Nothing is ever saved.
    override func data(ofType typeName: String) throws -> Data {
        throw LivenError("Liven does not save scenes")
    }
}
