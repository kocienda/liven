// The document: one scene file. It holds the file as written (`SceneFile`) beside the drawing made from it, and
// changes the file through it, so an edit touches only what it names; and it watches the files the drawing was made
// from, reading them again when one changes. A read that fails keeps the last good drawing, and says why. It opens
// with the app's styles folder, kept in the defaults, and the bindings beside it.
//
// Every change goes through `perform`: the edits, one guarded save, and one step in the document's own undo manager
// (`Editing`). The app's own save coming back through the watch changes nothing; a scene file changed by anybody else
// is read again and clears the undo steps, which describe a file that no longer exists.
//
// A prompt is the other way the file changes: the AI writes it while the request runs, the watch shows each change,
// and the whole prompt is one undo step back to the text from before the send. Its writes are the prompt's own, so
// they clear nothing while it runs.

import AppKit
import Underling
import LivenAppCore
import LivenKit
import UniformTypeIdentifiers

/// The document class `App/Info.plist` names, under a name both builds give it: the package's module is LivenApp
/// and the Xcode project's is Liven.
@objc(LivenDocument)
final class Document: NSDocument {
    /// The last scene that opened. A later read that fails leaves it here, so the window keeps its picture.
    private(set) var scene: LoadedScene?
    /// The state the canvas shows, nil for the scene in time (`StateChoice`), and that state's picture drawn from
    /// the scene as it stands, with no timing, as `liven still --state` draws it. Both follow every new scene: a
    /// state the file no longer writes leaves the canvas on Rest.
    private(set) var state: String?
    private(set) var picture: Drawing?
    /// The scene as it stands in the chosen state for the hand: the file with the state's values on its things' own
    /// keys (`StateEditing.shown`), drawn as it stands. Gestures are measured on it and the inspector reads it, and
    /// an edit made from it is written into the state.
    private(set) var shown: LoadedScene?
    /// The file the canvas and the inspector edit: the scene's, or with a state chosen, the scene as it stands there.
    var shownFile: SceneFile? { state == nil ? scene?.file : shown?.file }
    /// Why the file does not read as it stands now, in the engine's words; nil when it does.
    private(set) var failure: String?
    /// The scene file's text as the read that failed found it: what tells another file's change, a script's or a
    /// words file's, from a change to the scene file while it does not read.
    private var failedText: String?
    /// Counts the scenes that have opened, so a window can tell a new drawing from the one it has.
    private(set) var version = 0
    /// The bake of the newest drawing, when its simulation is still to be worked out: run off the main thread, its
    /// progress shown in the window's toasts, the window keeping the drawing it has until it is in.
    private(set) var baking = Baking()
    /// Where the bakes run, one at a time.
    private let bakeQueue = DispatchQueue(label: "Liven.bake", qos: .userInitiated)
    /// What stops the bake under way, read by its progress callback off the main thread.
    private var bakeStop: BakeStop?

    private var watcher: PathWatcher?
    /// What the scene was last opened with.
    private(set) var options = OpenOptions()
    /// Set for a cast member file, which is drawn standing alone and edited as a scene is (`CastMemberDocument`): the scene it
    /// was opened from and which use of it there, or nothing round it. Nil for a scene.
    private(set) var castMember: CastMemberDocument.Setting?
    var isCastMember: Bool { castMember != nil }
    /// How a cast member's canvas looks at it, its ground and its form, which writes nothing to the cast member file and is kept
    /// for as long as the document is open (`CastMemberDocument.Look`).
    private(set) var look = CastMemberDocument.Look()
    /// Whether the file has been taken for a cast member or a scene, which is decided once, as it first opens.
    private var kindDecided = false
    /// What the cast members about to be opened by Edit Cast Member or from the library panel are to be drawn in, by path: each
    /// is taken by its document as it first reads.
    static var opening: [String: CastMemberDocument.Setting] = [:]
    /// Why the last change was not saved, or was refused, posted to the window's toasts as it is set; nil once a
    /// change saves or the file is read again, which takes its toast off.
    private(set) var notice: Toast? {
        didSet {
            guard notice != nil || oldValue != nil else { return }
            for case let controller as DocumentWindowController in windowControllers { controller.noticed(notice) }
        }
    }
    /// The script the scene's narration names as the Script last committed it, or as it was read from disk: what a
    /// commit is made against and what tells a change on disk from the app's own write. Nil where the scene names no
    /// script or the file is not there.
    private(set) var scriptCommitted: String?
    /// The script the scene's narration names, which the Script writes; nil for a cast member and a scene that names none.
    var scriptFile: URL? { isCastMember ? nil : options.script }
    /// One step per saved change. It is the document's own, not NSDocument's, so a change never marks the document
    /// edited: there is nothing unsaved to mark. The window hands it to the Edit menu.
    let undoer = SettlingUndoManager()
    /// The document's reads and edits, one turn at a time; a gesture that builds an edit from what is shown runs
    /// through `whenSettled`, so it is built from the movie the turns before it left.
    let settling = Settling()
    /// The last load's cast member work, handed to every scene load the document makes, its open, each reload and
    /// edit, its previews and its state pictures, so a load after an edit takes what the edit did not touch. An
    /// export loads afresh, as the command does. It holds one load's work and no more (`LoadMemory`).
    let loadMemory = LoadMemory()
    /// Whether a turn is in flight or waiting.
    var isSettling: Bool { settling.isSettling }

    /// `body` now if nothing is settling, else once every turn asked before it has landed.
    func whenSettled(_ body: @escaping () -> Void) {
        settling.whenSettled(body)
    }

    /// Whether a gesture may build its edit from what is shown now: true where nothing settles ahead of it;
    /// otherwise `again`, the same gesture, is queued to run once every turn before it has landed, and false.
    func settled(_ again: @escaping () -> Void) -> Bool {
        guard !settling.mayRunNow else { return true }
        settling.whenSettled(again)
        return false
    }
    /// The files besides the scene file as they were when last read: what tells another file's change from the
    /// app's own save of the scene.
    private var others: ChangeDetector.Reading = [:]
    /// The transcript of this document's prompts, kept for the scene in Liven's Application Support folder: read
    /// when the document opens, written when a turn ends and when it closes.
    private(set) var transcript = Transcript()
    private let transcripts = TranscriptStore()
    /// The conversation kept with the transcript, which each connection takes up when it is first made.
    private var kept = Conversation()
    /// The scene's own AI settings and allow rules, kept with the transcript; the Claude Code connection runs with them.
    private var sceneAI = SceneAI()
    /// The request under way, which Stop cancels.
    private var prompting: Task<Void, Never>? {
        // An upgrade read while the assistant was writing the file is offered once it has finished.
        // A read that failed while it wrote was held back (`heldFailure`): the files are read again as it left them.
        didSet {
            guard prompting == nil, oldValue != nil else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.heldFailure, self.prompting == nil {
                    self.heldFailure = false
                    self.reload()
                }
                self.offerUpgrade()
            }
        }
    }
    /// A read failed while a request was writing the scene's files and the scene drawn before it was kept: a file the
    /// assistant is part way through writing is not a failure to show. The read is made again when the request ends.
    private var heldFailure = false
    /// The upgrade the file in hand waits on: it was read in names Liven no longer writes, and is held in today's
    /// (`Upgrading`). Set by every load, and until Save, Save As… or Close answers the sheet nothing edits the file,
    /// since the first edit would write the new names over it unasked.
    private(set) var pendingUpgrade: Upgrading.Pending?
    /// The sheet that offers the pending upgrade, while it is up.
    private var upgradeSheet: NSAlert?
    /// What the request under way tells the window when the transcript changes.
    private var promptUpdate: (() -> Void)?
    /// Claude Code's requests to run a call that wait on the user's answer, by the tool call each is about.
    private var asking: [String: (request: PermissionRequest, answered: CheckedContinuation<PermissionAnswer, Never>)] = [:]
    /// The files the last request asked held as an Import, which a choice proposed in its reply may name as its landing.
    private var imported: [URL] = []
    /// A press of a choice the assistant proposed, set by the window: the choice's id, the choice and its proposal.
    var onProposal: ((_ id: String, _ choice: Proposal.Choice, _ proposal: Proposal) -> Void)?
    /// A press of a button of Liven's own next step, set by the window: the button's id.
    var onNextStep: ((_ id: String) -> Void)?
    /// The document's Claude Code connection, kept so that its prompts are one conversation.
    private var claudeCode: ClaudeCodeConnection {
        if let made = claudeCodeMade { return made }
        let made = ClaudeCodeConnection()
        if let session = kept.claudeSession { made.resume(session, fork: kept.claudeForks) }
        made.scene = sceneAI
        made.formerScenes = kept.formerScenes.map { URL(fileURLWithPath: $0) }
        made.approve = { [weak self] request in
            guard let self else { return .deny(ClaudeCode.unasked) }
            return await self.ask(request)
        }
        claudeCodeMade = made
        return made
    }
    private var claudeCodeMade: ClaudeCodeConnection?
    /// The document's API connection, kept so that its prompts are one conversation.
    private var api: AnthropicAPIConnection {
        if let made = apiMade { return made }
        let made = AnthropicAPIConnection()
        made.history = kept.apiHistory
        made.scene = sceneAI.api
        apiMade = made
        return made
    }
    private var apiMade: AnthropicAPIConnection?

    /// An edit is saved by `SceneFile` the moment it is made, so there is nothing for AppKit to autosave.
    override class var autosavesInPlace: Bool { false }

    /// An untitled scene's backing file, under `Drafts`: the file its edits are written to until Save names it.
    /// The document has no `fileURL` meanwhile, so AppKit titles it "Untitled", notes it in no list of recent
    /// documents and asks where to save it, as it does for any untitled document.
    private(set) var draftURL: URL?

    /// The scene's file: where it is saved, or an untitled scene's backing file. Everything that reads or writes
    /// the scene goes by this; `fileURL` is only where the user put it.
    var sceneURL: URL? { fileURL ?? draftURL }

    /// Makes this new document the untitled scene whose backing file is `url`, and reads it.
    func adopt(draft url: URL, ofType type: String) throws {
        draftURL = url
        fileType = type
        Drafts().claim(url)
        try read(from: url, ofType: type)
    }

    /// Whether a quit has said this untitled scene is kept for the next launch, which opens it again: its close
    /// then leaves its backing file where it is.
    private var waits = false

    /// The quit under way keeps its windows: an untitled scene is not asked about and waits on disk.
    func waitForRelaunch() {
        guard draftURL != nil else { return }
        waits = true
        updateChangeCount(.changeCleared)
    }

    override init() {
        super.init()
        hasUndoManager = false
        undoer.groupsByEvent = false
        undoer.settling = { [weak self] in self?.isSettling ?? false }
        settling.onChange = { [weak self] in
            guard let self else { return }
            // Undo and Redo dim while a turn settles, and come back when it has.
            NSApp.setWindowsNeedUpdate(true)
            for case let controller as DocumentWindowController in self.windowControllers { controller.settlingChanged() }
        }
    }

    /// Whether the file's first read is under way: the window is up at once and says it is opening the movie until
    /// the read lands.
    private(set) var isOpening = false

    /// Reading never fails the open: a file the engine refuses opens a window that says why, and stays open. The
    /// movie is read off the main thread; the window, made before it lands, installs it when it does.
    override func read(from url: URL, ofType typeName: String) throws {
        isOpening = scene == nil
        load(url) { [weak self] in
            guard let self else { return }
            let first = self.isOpening
            self.isOpening = false
            self.changed()
            if first {
                for case let controller as DocumentWindowController in self.windowControllers { controller.focusPromptIfBlank() }
            }
        }
        // A scene New made and nobody has saved yet: AppKit asks where to save it on Save and on close.
        if Drafts().contains(url), !isDraft {
            isDraft = true
            updateChangeCount(.changeDone)
        }
        if transcript.turns.isEmpty {
            transcript = transcripts.load(for: url)
            kept = transcripts.loadConversation(for: url)
            sceneAI = transcripts.loadSceneAI(for: url)
        }
    }

    /// Reads the movie again as a load turn, `then` running on the main thread once it has landed. A load asked while
    /// another waits to start is the same read: the two are one turn, and both continuations run. A load asked while one
    /// reads stops that one, which lands showing nothing (`Settling`).
    private func load(_ url: URL, then: @escaping () -> Void = {}) {
        settling.load({ [weak self] stop, landed in
            guard let self else { return landed() }
            self.startLoad(url, stop: stop, landed: landed)
        }, then: then)
    }

    /// A load turn: started on the main thread from what the document holds, read and drawn off it, and landed
    /// back on it, where the result is taken as the synchronous read once took it.
    private func startLoad(_ url: URL, stop: LoadStop, landed: @escaping () -> Void) {
        options = Settings().options(for: url)
        if !kindDecided {
            kindDecided = true
            if let asked = Document.opening.removeValue(forKey: url.standardizedFileURL.path) {
                castMember = asked
            } else if CastMemberDocument.isCastMember(url) {
                castMember = CastMemberDocument.Setting()
            }
        }
        castMember?.styles = options.styles
        castMember?.behaviors = options.behaviors
        castMember?.bingo = options.bingo
        scriptCommitted = scriptFile.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        let options = options, castMember = castMember, look = look, state = state, memory = loadMemory
        Settling.offMain { [weak self] in
            let (result, pictures) = LoadStop.during(stop) {
                let result = castMember.map { CastMemberDocument.open(url, in: $0, look: look, bake: .later) } ?? SceneLoad.open(url, with: options, bake: .later, cards: true, memory: memory)
                return (result, (try? result.get()).map { StatePictures.draw(state, from: $0, options: options, castMember: castMember != nil, memory: memory) })
            }
            DispatchQueue.main.async {
                // A load stopped before it finished has nothing to show and no refusal to report: the newer load behind
                // it shows the movie. One that finished first shows what it read until that one lands.
                let cut: Bool
                if case .failure = result { cut = stop.isStopped } else { cut = false }
                if !cut { self?.landLoad(result, pictures: pictures, at: url) }
                landed()
            }
        }
    }

    /// A load turn's result taken on the main thread.
    private func landLoad(_ result: Result<LoadedScene, LoadFailure>, pictures: StatePictures?, at url: URL) {
        switch result {
        case .success(let loaded):
            // A form the cast member no longer has is not shown: it was drawn full, and is edited so.
            if isCastMember, let file = loaded.file, !CastMemberDocument.forms(in: file).contains(look.form) { look.form = CastMemberDocument.full }
            pendingUpgrade = Upgrading.pending(loaded)
            heldFailure = false
            adopt(loaded, pictures: pictures)
        case .failure(let refused):
            // While a request writes the files, a scene that drew before it keeps its picture: see `heldFailure`.
            if prompting != nil, failure == nil, scene != nil {
                heldFailure = true
                others = ChangeDetector.read(watchedOthers)
                return
            }
            pendingUpgrade = nil
            failure = refused.description
            failedText = try? String(contentsOf: url, encoding: .utf8)
            others = ChangeDetector.read(watchedOthers)
        }
    }

    /// How an edit's file is drawn, taken from the document as a turn starts so the drawing touches nothing of the
    /// document's off the main thread: as a cast member or as a scene, read and checked whole but its simulation not
    /// yet worked out. An edit is saved on these checks, and the bake comes after, off the main thread.
    private struct Drawer {
        var lastPreview: (text: String, drawing: Drawing)?
        var castMember: CastMemberDocument.Setting?
        var look: CastMemberDocument.Look
        var options: OpenOptions
        var memory: LoadMemory

        func draw(_ file: SceneFile) throws -> LoadedScene {
            // The edit a drag just previewed is the edit its release saves: the drawing made for the preview is the
            // movie this text draws, so it is taken and not made again.
            if let last = lastPreview, last.text == file.text { return LoadedScene(file: file, drawing: last.drawing) }
            if let castMember { return try CastMemberDocument.draw(file, in: castMember, look: look, bake: .later).get() }
            return try SceneLoad.draw(file, with: options, bake: .later, cards: true, memory: memory).get()
        }
    }

    private var drawer: Drawer {
        Drawer(lastPreview: lastPreview, castMember: castMember, look: look, options: options, memory: loadMemory)
    }

    /// The chosen state's pictures of the file an edit saved, drawn on the edit's thread; nil where nothing was saved.
    private static func pictures(after result: EditResult, drawn: LoadedScene?, state: String?, drawer: Drawer) -> StatePictures? {
        guard let drawn else { return nil }
        switch result {
        case .saved(let file, _), .reapplied(let file, _):
            return StatePictures.draw(state, from: LoadedScene(file: file, drawing: drawn.drawing), options: drawer.options,
                                      castMember: drawer.castMember != nil, memory: drawer.memory)
        default:
            return nil
        }
    }

    /// A cast member's canvas switched to another ground or form: the cast member drawn again, its file untouched.
    func show(_ next: CastMemberDocument.Look) {
        guard isCastMember, next != look else { return }
        look = next
        reload()
    }

    /// The canvas shows `name`'s picture, or the scene in time for nil: a name the file does not write is Rest. The
    /// pictures are drawn off the main thread in a turn of their own; `then` runs on the main thread once the state
    /// and its pictures are taken, for the window that asked to show the outcome. The drawing in time is unchanged.
    func choose(state name: String?, then: @escaping () -> Void = {}) {
        settling.turn { [weak self] landed in
            guard let self else { return landed() }
            let next = self.isCastMember ? nil : StateChoice.resolved(name, in: self.scene?.file)
            guard next != self.state else {
                then()
                return landed()
            }
            let loaded = self.scene, options = self.options, memory = self.loadMemory
            Settling.offMain { [weak self] in
                let pictures = StatePictures.draw(next, from: loaded, options: options, castMember: false, memory: memory)
                DispatchQueue.main.async {
                    self?.take(pictures)
                    then()
                    landed()
                }
            }
        }
    }

    /// The chosen state's picture drawn from the scene in hand; a state gone from the file, or one whose picture
    /// does not draw, leaves the canvas on Rest.
    private func drawPicture() {
        take(StatePictures.draw(state, from: scene, options: options, castMember: isCastMember, memory: loadMemory))
    }

    private func take(_ pictures: StatePictures) {
        state = pictures.state
        picture = pictures.picture
        shown = pictures.shown
    }

    /// A state's two pictures: the state's own, as `liven still --state` draws it, and the movie as it stands there
    /// for the hand. Drawn from a scene and nothing of the document's, so a turn draws them off the main thread.
    private struct StatePictures {
        var state: String?
        var picture: Drawing?
        var shown: LoadedScene?

        /// `state`'s pictures from `loaded`; Rest, with no pictures, for a state gone from the file, one whose
        /// picture does not draw, and a cast member, which has no states.
        static func draw(_ state: String?, from loaded: LoadedScene?, options: OpenOptions, castMember: Bool, memory: LoadMemory? = nil) -> StatePictures {
            guard !castMember, let file = loaded?.file, let state = StateChoice.resolved(state, in: file) else { return StatePictures() }
            let places = (loaded?.drawing as? Scene).map { StateEditing.places(of: $0, in: file) } ?? [:]
            let applied = StateEditing.shown(file, in: state, places: places)
            guard let drawn = try? SceneLoad.draw(file, with: options, picture: state, memory: memory).get(),
                  let hand = try? SceneLoad.draw(applied, with: options, picture: "rest", memory: memory).get() else { return StatePictures() }
            return StatePictures(state: state, picture: drawn.drawing, shown: hand)
        }
    }

    /// An edit as the document makes it: with a state chosen, written into the state.
    private func placed(_ edit: Edit) -> Edit {
        state.map { StateEditing.redirect(edit, into: $0, places: places) } ?? edit
    }

    /// Where the scene's shapes placed by `corner` stand, which a state places by `at`.
    private var places: [SceneFile.Address: [Double]] {
        guard let drawn = scene?.drawing as? Scene, let file = scene?.file else { return [:] }
        return StateEditing.places(of: drawn, in: file)
    }

    /// Why an edit is refused while a cast member's smaller form is shown, whose shapes are its own and read-only here.
    var formReadOnly: String? {
        look.editable ? nil : "The \(look.form) form is shown to look at: choose Full in the Property Inspector's Form to edit the cast member."
    }

    /// Edit Cast Member on a file that is already open: it is drawn in the scene it is now opened from.
    func show(in setting: CastMemberDocument.Setting) {
        kindDecided = true
        castMember = setting
        reload()
    }

    /// A scene that read, from disk or from a save: shown, and taken as what the watch starts from.
    /// `pictures` are the chosen state's, already drawn from `loaded` off the main thread; nil draws them here.
    private func adopt(_ loaded: LoadedScene, pictures: StatePictures? = nil) {
        scene = loaded
        failure = nil
        cancelPreview()
        lastPreview = nil
        if let pictures { take(pictures) } else { drawPicture() }
        version += 1
        others = ChangeDetector.read(watchedOthers)
        if loaded.drawing.needsBake {
            startBake(loaded.drawing)
        } else if baking.running {
            bakeStop?.stop()
            baking.cancel()
        }
    }

    /// Works out `drawing`'s simulation off the main thread, stopping any bake before it. Its progress is told to
    /// the windows; when it ends the windows take the drawing, and when it fails the document does not read, in the
    /// engine's words, until an edit or Undo makes it read again.
    private func startBake(_ drawing: Drawing) {
        bakeStop?.stop()
        let generation = baking.start()
        let stop = BakeStop()
        bakeStop = stop
        bakeQueue.async { [weak self] in
            var failed: Error?
            do {
                try drawing.bake(through: nil) { f in
                    DispatchQueue.main.async { self?.baked(f, generation: generation) }
                    return !stop.stopped
                }
            } catch {
                failed = error
            }
            DispatchQueue.main.async { self?.bakeEnded(failed, generation: generation) }
        }
    }

    private func baked(_ f: Double, generation: Int) {
        guard baking.isCurrent(generation) else { return }
        baking.progress(f, generation: generation)
        for case let controller as DocumentWindowController in windowControllers { controller.bakeProgressed() }
    }

    private func bakeEnded(_ error: Error?, generation: Int) {
        if let error {
            if error is BakeCanceled { return }
            guard baking.failed("\(error)", generation: generation) else { return }
            failure = "\(error)"
        } else {
            guard baking.finished(generation: generation) else { return }
        }
        changed()
    }

    /// Play was pressed while the bake runs: the window plays once it has the baked drawing.
    func playWhenBaked() {
        baking.playWaits = true
    }

    /// Whether Play was pressed while the bake ran, which it no longer is once asked.
    func takePlayWait() -> Bool {
        defer { baking.playWaits = false }
        return baking.playWaits
    }

    /// The files to watch now: the scene, what its last good drawing was made from, and the files its `refer` names,
    /// which a scene that has not opened may be waiting on.
    private var watched: [URL] {
        guard let url = sceneURL else { return [] }
        // The script the scene names now, which an edit to `[narration]` saved since the last load may have changed.
        let script = isCastMember ? [] : [ScriptEditing.scriptFile(for: url)].compactMap { $0 }
        return Reload.watched(scene: url, sources: scene?.drawing.sources,
                              also: options.watched + script + (castMember?.watched ?? []) + (isCastMember ? [] : Referring.named(by: url)))
    }

    private var watchedOthers: [URL] {
        watched.filter { $0.standardizedFileURL != sceneURL?.standardizedFileURL }
    }

    override func makeWindowControllers() {
        let controller = DocumentWindowController(document: self)
        addWindowController(controller)
        // An untitled scene is opened again from its backing file when the app starts, not by window restoration.
        controller.window?.isRestorable = draftURL == nil
        watcher = PathWatcher(watched) { [weak self] in self?.filesChanged() }
        DispatchQueue.main.async { [weak self] in
            // A movie still opening is looked at for blankness once it lands.
            if self?.isOpening == false { controller.focusPromptIfBlank() }
            self?.offerUpgrade()
        }
    }

    /// One of the watched files changed. The app's own save changes nothing; a style, cast member or picture draws the
    /// scene again; the scene file changed by anybody else is read again and voids the undo steps.
    private func filesChanged() {
        // A turn in flight may have saved the file and not yet landed: the change is looked at once it has, against
        // the file it left, so the app's own save is never taken for somebody else's.
        guard settling.mayRunNow else {
            guard !changesWait else { return }
            changesWait = true
            return settling.whenSettled { [weak self] in
                self?.changesWait = false
                self?.filesChanged()
            }
        }
        guard let url = sceneURL else { return }
        let disk = try? String(contentsOf: url, encoding: .utf8)
        let othersChanged = ChangeDetector.read(watchedOthers) != others
        // The script written elsewhere: taken into the Script, its words made again, and the undo steps voided, as
        // for the scene's own file; typing not yet committed is dropped, and a toast says so.
        if let script = scriptFile, let committed = scriptCommitted, let now = try? String(contentsOf: script, encoding: .utf8), now != committed {
            if prompting == nil { undoer.removeAllActions() }
            // Words heard from a take follow the script as typing in the Script makes them follow: a fix of one word
            // for one is a correction that keeps its time, and a cue on a fixed word quotes it again. The scene's
            // change waits where it would remove shots that hold sprites, which is a question for the Script.
            let heard = ScriptEditing.heardWords(scene: url) != nil
            if heard, let change = scriptChange(now) {
                try? change.words?.apply()
                if change.question == nil, let sceneChange = change.scene { try? sceneChange.write() }
            }
            var dropped = false
            for case let controller as DocumentWindowController in windowControllers where controller.takeScript(now) { dropped = true }
            notice = dropped ? .note("The script changed on disk; what was typed since was not kept.") : nil
            scriptCommitted = now
            if !heard { estimateWords(at: url) }
            return reload()
        }
        // With an upgrade pending the document holds new names the disk does not: the disk is compared with the
        // text as read, so the file standing as it was is not somebody else's change.
        let seen = pendingUpgrade.map { Upgrading.seen(sceneOnDisk: disk, pending: $0, othersChanged: othersChanged) }
            ?? Editing.seen(sceneOnDisk: disk, read: failure == nil ? scene?.file?.text : failedText, othersChanged: othersChanged)
        switch seen {
        case .nothing:
            watcher?.watch(watched)
        case .others:
            reload()
        case .outside:
            // The AI writing the file while a prompt runs is the prompt's own change, undone as one step at its end.
            if prompting == nil { undoer.removeAllActions() }
            notice = nil
            estimateWords(at: url)
            reload()
        }
    }

    /// The narration's words made from its script where the scene names a script and no take and its words file is
    /// missing or out of step (`Narrating.estimate`): a script the assistant wrote and named is narrated as the API's
    /// own changes are. A words file heard from a take is never touched; a script named and not there is left to the
    /// scene's own refusal.
    private func estimateWords(at url: URL) {
        guard !isCastMember, let write = try? Narrating.estimate(scene: url) else { return }
        try? write.apply()
    }

    /// What the scene opens with changed, or one of its files did: read the scene again, watch what it is now made
    /// from, and tell the window.
    func reload() {
        guard let url = sceneURL else { return }
        load(url) { [weak self] in self?.changed() }
    }

    /// Whether a look at the watched files waits for the turns in flight to land.
    private var changesWait = false

    private func changed() {
        watcher?.watch(watched)
        for case let controller as DocumentWindowController in windowControllers {
            controller.documentReloaded()
        }
        offerUpgrade()
    }

    // MARK: changing the file

    /// The edits made and saved at once, as one undo step. A change that does not draw is not saved; one the file
    /// refuses because it changed on disk is made again there if it still fits, and otherwise dropped, with a notice.
    /// `atRest` makes the edit as it is written even with a state chosen: the state's own commands, which write
    /// `[state.<name>]` themselves.
    /// `then` hears, on the main thread, whether the edit was saved.
    func perform(_ edit: Edit, atRest: Bool = false, then: ((Bool) -> Void)? = nil) {
        perform(edit, atRest: atRest, alongside: nil, then: then)
    }

    /// An edit's turn. Its guards and `placed(edit)` are asked as it starts, of the file the turns before it left;
    /// the edit is made, checked and saved off the main thread; the result is taken on landing as it always was,
    /// with `alongside`, a move copied for this edit, joining its undo step.
    private func perform(_ edit: Edit, atRest: Bool, alongside: MoveCopy?, then: ((Bool) -> Void)?) {
        settling.turn { [weak self] landed in
            guard let self else { return landed() }
            guard self.failure == nil, self.pendingUpgrade == nil, let held = self.scene?.file else {
                then?(false)
                return landed()
            }
            if let formReadOnly = self.formReadOnly {
                self.notice = .refusal(formReadOnly)
                self.changed()
                then?(false)
                return landed()
            }
            let made = atRest ? edit : self.placed(edit)
            let drawer = self.drawer, state = self.state
            Settling.offMain { [weak self] in
                var drawn: LoadedScene?
                let result = Editing.perform(made, on: held) { drawn = try drawer.draw($0) }
                let pictures = Document.pictures(after: result, drawn: drawn, state: state, drawer: drawer)
                DispatchQueue.main.async {
                    guard let self else { return landed() }
                    let before = self.version
                    self.alongside = alongside
                    self.finish(result, drawn: drawn, pictures: pictures)
                    self.alongside = nil
                    then?(self.version != before)
                    landed()
                }
            }
        }
    }

    /// An edit that uses a library's move, made with the move's copy beside the scene as one undo step: the copy is
    /// made first, so the edit draws, and taken away again where the edit is not saved.
    func perform(_ edit: Edit, copying copy: MoveCopy, then: ((Bool) -> Void)? = nil) {
        guard pendingUpgrade == nil else {
            then?(false)
            return
        }
        do {
            try copy.perform()
        } catch {
            notice = .failure("\(edit.name): \(error)")
            changed()
            then?(false)
            return
        }
        perform(edit, atRest: false, alongside: copy) { saved in
            if !saved { copy.undo() }
            then?(saved)
        }
    }

    /// The previews asked for and not yet answered, counted, and the first of them still wanted: a preview asked for
    /// before a cancel is dropped when it arrives.
    private var previewsAsked = 0
    private var previewsWantedFrom = 1
    private var previewRunning = false
    private var previewWaiting: (() -> Void)?
    /// The last preview drawn as the movie in time: its text and its drawing, which `draw` takes where an edit saves
    /// that very text.
    private var lastPreview: (text: String, drawing: Drawing)?
    private static let previewQueue = DispatchQueue(label: "com.kocienda.liven.preview", qos: .userInteractive)

    /// The edits made on a copy and drawn, unsaved: what a drag shows while it is under way, at `t`. A small
    /// simulation is baked as far as `t` first; a larger one is drawn unbaked, its simulated things where their acts
    /// put them. It is read, drawn and measured off the main thread and handed to `show` on the main thread when it
    /// is ready, so a drag in a movie that takes long to read never holds the window. One preview is drawn at a
    /// time; while one is under way only the newest asked for waits, and one asked for before `cancelPreview` is
    /// never shown. Nothing is shown where the edits do not draw.
    func previewLater(_ edit: Edit, at t: Double, then show: @escaping (LoadedScene, CGImage?, SceneLayout?) -> Void) {
        guard failure == nil, formReadOnly == nil, let held = scene?.file, let file = try? Editing.preview(placed(edit), on: held) else { return }
        previewsAsked += 1
        let asked = previewsAsked
        let state = state, options = options, castMember = castMember, look = look, memory = loadMemory
        let work = { [weak self] in
            Document.previewQueue.async {
                var loaded: LoadedScene?
                if let state {
                    // In a state, the state's picture as the edit leaves it.
                    loaded = try? SceneLoad.draw(file, with: options, picture: state, memory: memory).get()
                } else if let castMember {
                    loaded = try? CastMemberDocument.draw(file, in: castMember, look: look, bake: .later).get()
                } else {
                    loaded = try? SceneLoad.draw(file, with: options, bake: .later, cards: true, memory: memory).get()
                }
                if let drawing = loaded?.drawing, drawing.needsBake, Baking.previewBakes(drawing) {
                    do { try drawing.bake(through: t, progress: nil) } catch { loaded = nil }
                }
                let image = loaded.flatMap { try? $0.drawing.image(at: t, panels: []) }
                let layout = (loaded?.drawing as? Scene)?.layout(at: t)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.previewRunning = false
                    if asked >= self.previewsWantedFrom, let loaded {
                        if state == nil { self.lastPreview = (file.text, loaded.drawing) }
                        show(loaded, image, layout)
                    }
                    if let next = self.previewWaiting {
                        self.previewWaiting = nil
                        self.previewRunning = true
                        next()
                    }
                }
            }
        }
        if previewRunning {
            previewWaiting = work
        } else {
            previewRunning = true
            work()
        }
    }

    /// Every preview asked for so far is dropped: one under way is finished and not shown.
    func cancelPreview() {
        previewsWantedFrom = previewsAsked + 1
        previewWaiting = nil
    }

    private func undo(_ step: UndoStep) {
        // Registered now, inside the undo or redo that called this, so the step lands on the right stack: the turn
        // lands after the undo manager has finished undoing. A refused undo leaves a redo that writes what the
        // file already holds, which changes nothing.
        undoer.registerUndo(withTarget: self) { $0.undo(step.reversed) }
        settling.turn { [weak self] landed in
            guard let self else { return landed() }
            guard self.pendingUpgrade == nil, let held = self.scene?.file else { return landed() }
            let drawer = self.drawer, state = self.state
            Settling.offMain { [weak self] in
                var drawn: LoadedScene?
                let result = Editing.undo(step, on: held) { drawn = try drawer.draw($0) }
                let pictures = Document.pictures(after: result, drawn: drawn, state: state, drawer: drawer)
                DispatchQueue.main.async {
                    self?.finish(result, drawn: drawn, pictures: pictures, recording: false)
                    landed()
                }
            }
        }
    }

    /// An edit's or an undo's result taken: `pictures` the chosen state's, drawn with it, and `recording` false for
    /// an undo, whose step was registered as it was asked.
    private func finish(_ result: EditResult, drawn: LoadedScene?, pictures: StatePictures? = nil, recording: Bool = true) {
        switch result {
        case .saved(let file, let step):
            notice = nil
            if let drawn { adopt(LoadedScene(file: file, drawing: drawn.drawing), pictures: pictures) }
            if recording { record(step) }
        case .reapplied(let file, let step):
            notice = nil
            clearUndo()
            if let drawn { adopt(LoadedScene(file: file, drawing: drawn.drawing), pictures: pictures) }
            if recording { record(step) }
        case .dropped(_, let why):
            clearUndo()
            notice = .failure(why)
            if let url = sceneURL { return load(url) { [weak self] in self?.changed() } }
        case .unchanged:
            return
        case .refused(let why):
            notice = .refusal(why)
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
        if let copy = alongside { recordCopy(copy, made: true) }
        undoer.registerUndo(withTarget: self) { $0.undo(step) }
        undoer.setActionName(step.name)
        undoer.endUndoGrouping()
    }

    /// The move copied beside the scene by the edit being saved, which joins its undo step.
    private var alongside: MoveCopy?

    /// A move's copy on the undo stack, in the group of the edit that used it: undone after the edit's text, and
    /// made again before it.
    private func recordCopy(_ copy: MoveCopy, made: Bool) {
        undoer.registerUndo(withTarget: self) { doc in
            if made { copy.undo() } else { try? copy.perform() }
            doc.recordCopy(copy, made: !made)
        }
    }

    // MARK: a change across files

    /// Rename… on a param of this cast member: the new name asked for, then the files it reaches listed, and on Rename the
    /// cast member and every use that sets the param rewritten, as one undo step here.
    func renameParam(_ old: String) {
        guard isCastMember, failure == nil, let url = sceneURL else { return }
        let window = windowControllers.first?.window
        let field = NSTextField(string: old)
        field.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        let ask = NSAlert()
        ask.messageText = "Rename the param `\(old)`"
        ask.informativeText = "Its new name: a letter or `_`, then letters, digits and `_`."
        ask.addButton(withTitle: "Continue")
        ask.addButton(withTitle: "Cancel")
        ask.accessoryView = field
        ask.window.initialFirstResponder = field
        let named = { [weak self] (response: NSApplication.ModalResponse) in
            guard response == .alertFirstButtonReturn, let self else { return }
            let rename: ParamRename
            do { rename = try CastMemberDocument.rename(old, to: field.stringValue, in: url) }
            catch {
                self.notice = .failure("\(error)")
                self.changed()
                return
            }
            let sure = NSAlert()
            sure.messageText = rename.question.message
            sure.informativeText = rename.question.detail
            sure.addButton(withTitle: "Rename")
            sure.addButton(withTitle: "Cancel")
            let done = { [weak self] (response: NSApplication.ModalResponse) in
                guard response == .alertFirstButtonReturn, let self else { return }
                // Checked against the file the turn in flight leaves, once it has landed.
                self.whenSettled { [weak self] in
                    guard let self else { return }
                    if self.apply(rename.changes, as: rename.name) { self.recordAcross(rename.name, rename.changes) }
                }
            }
            // The first sheet is still closing as this runs: the second goes up after it.
            DispatchQueue.main.async {
                if let window { sure.beginSheetModal(for: window, completionHandler: done) } else { done(sure.runModal()) }
            }
        }
        if let window { ask.beginSheetModal(for: window, completionHandler: named) } else { named(ask.runModal()) }
    }

    /// Rename… on a picture of the Cast: its files moved and every path in this scene that names it rewritten, as one
    /// undo step here.
    func rename(picture rename: PictureRename) {
        guard settled({ [weak self] in self?.rename(picture: rename) }) else { return }
        if move(rename, forward: true) { recordRename(rename, forward: true) }
    }

    /// A picture's rename made, or undone where `forward` is false: the scene's change checked against the text this
    /// document holds, the files moved, then the scene's change saved through the edit path, the files going back
    /// where it cannot be. Answers whether it was made, putting why not under the canvas.
    private func move(_ rename: PictureRename, forward: Bool) -> Bool {
        let change = forward ? rename.scene : rename.scene?.reversed
        do {
            if let change, failure != nil || pendingUpgrade != nil || scene?.file?.text != change.before {
                throw LivenError("\(change.file.lastPathComponent) changed since it was read; nothing was changed")
            }
            try forward ? rename.moveFiles() : rename.moveBack()
            if let change {
                do { try take(change, as: rename.name, recording: false) } catch {
                    try? forward ? rename.moveBack() : rename.moveFiles()
                    throw error
                }
                reload()
            }
            notice = nil
            changed()
            return true
        } catch {
            notice = .failure("\(rename.name): \(error)")
            changed()
            return false
        }
    }

    /// A picture's rename on this document's undo stack, as one step; undoing it is void, with a notice, where a
    /// file changed since.
    private func recordRename(_ rename: PictureRename, forward: Bool) {
        let register = { [undoer] in
            undoer.registerUndo(withTarget: self) { doc in
                if doc.move(rename, forward: !forward) { doc.recordRename(rename, forward: !forward) } else { doc.clearUndo() }
            }
        }
        if undoer.isUndoing || undoer.isRedoing { return register() }
        undoer.beginUndoGrouping()
        register()
        undoer.setActionName(rename.name)
        undoer.endUndoGrouping()
    }

    /// The open document of a file, where one is open.
    private static func open(_ url: URL) -> Document? {
        NSDocumentController.shared.documents.lazy.compactMap { $0 as? Document }.first { $0.sceneURL?.standardizedFileURL == url.standardizedFileURL }
    }

    /// Changes to several files made together: every one checked first against what it was made from, an open
    /// document's against the text it holds and a closed file's against the disk, and none written unless all hold.
    /// An open document takes its change through its own edit path, as a step of its own undo, so its stack still
    /// describes its file; this document takes its own with no step, since the whole is one step here. Answers
    /// whether they were made, putting why not under the canvas.
    private func apply(_ changes: [FileChange], as name: String) -> Bool {
        do {
            for change in changes {
                if let doc = Document.open(change.file) {
                    guard doc.failure == nil, doc.pendingUpgrade == nil, doc.scene?.file?.text == change.before else {
                        throw LivenError("\(change.file.lastPathComponent) changed since it was read; nothing was changed")
                    }
                } else {
                    try change.check()
                }
            }
            var touched: [Document] = []
            for change in changes {
                if let doc = Document.open(change.file) {
                    try doc.take(change, as: name, recording: doc !== self)
                    touched.append(doc)
                } else {
                    try change.write()
                }
            }
            // Each drawn again now that every file says the new name: a scene and its cast member agree only once both do.
            touched.forEach { $0.reload() }
            notice = nil
            changed()
            return true
        } catch {
            notice = .failure("\(name): \(error)")
            changed()
            return false
        }
    }

    /// One file's part of a change across files, saved through this document's edit path without drawing it first,
    /// since the other files it agrees with may not be written yet.
    private func take(_ change: FileChange, as name: String, recording: Bool) throws {
        guard pendingUpgrade == nil, let held = scene?.file, let drawing = scene?.drawing else { throw LivenError("\(change.file.lastPathComponent) does not read") }
        switch Editing.perform(Edit(name) { try $0.setText(change.after) }, on: held, reapply: false) {
        case .saved(let file, let step):
            scene = LoadedScene(file: file, drawing: drawing)
            if recording { record(step) }
        case .unchanged:
            return
        case .reapplied, .dropped, .refused:
            throw LivenError("\(change.file.lastPathComponent) changed since it was read")
        }
    }

    /// A change across files on this document's undo stack, as one step: undoing it writes every file back by the
    /// same checks, and is void, with a notice, where any of them changed since.
    private func recordAcross(_ name: String, _ changes: [FileChange]) {
        let register = { [undoer] in
            undoer.registerUndo(withTarget: self) { doc in
                let back = changes.map(\.reversed)
                if doc.apply(back, as: name) { doc.recordAcross(name, back) } else { doc.clearUndo() }
            }
        }
        if undoer.isUndoing || undoer.isRedoing { return register() }
        undoer.beginUndoGrouping()
        register()
        undoer.setActionName(name)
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
    /// transcript takes what comes back as it arrives; `update` is told each time it changes. However it ends, the file
    /// it left is read and the prompt is one undo step. A script or a take attached to it makes the scene's narration
    /// first, as an undo step of its own; with nothing typed, that is all the prompt does, and the model is not asked.
    /// A picture attached goes with what was typed as a reference (`Treatment.referring`); files sent with nothing
    /// typed, and a document or a video with words, go to `importing` instead, which the window decides.
    /// `sent` is the text the request carries in the prompt's place, a kept mention written as the lines it names; the
    /// prompt itself is what the transcript keeps.
    func send(_ prompt: String, sent: String? = nil, attachments: [Attachment] = [], context: PromptContext, update: @escaping () -> Void) {
        guard prompting == nil, let url = sceneURL else { return }
        transcript.begin(prompt, attachments: attachments)
        promptUpdate = update
        let referring = Treatment.referring(prompt, attachments)
        if Narrating.narrates(attachments) {
            narrate(attachments, at: url) { [weak self] made in
                guard let self else { return }
                if made != nil, !prompt.isEmpty { return self.refer(referring, prompt, sent: sent, at: url, context: context, update: update) }
                self.endTurn(made != nil ? .finished : .failed(self.notice?.text ?? "The narration was not set."), at: url, update: update)
            }
            return update()
        }
        refer(referring, prompt, sent: sent, at: url, context: context, update: update)
    }

    /// The prompt asked with its references: none, or the pictures read and sent with what was typed. A picture that
    /// cannot be read ends the turn saying why.
    private func refer(_ referring: Treatment.Referring, _ prompt: String, sent: String?, at url: URL, context given: PromptContext, update: @escaping () -> Void) {
        var context = given
        switch referring {
        case .none:
            ask(prompt, sent: sent, at: url, context: context, update: update)
        case .pictures(let pictures):
            do { context.references = try pictures.map(Treatment.picture) } catch {
                return endTurn(.failed("\(error)"), at: url, update: update)
            }
            ask(prompt, sent: sent, at: url, context: context, update: update)
        }
    }

    /// Where the movie stands when an import is asked: its development, its script's text and the cast its script's
    /// comments fix.
    typealias Standing = (development: Development, script: String?, annotations: CastForScript.Annotations)

    /// Import…, What Next?, a drop, a paste or the strip: one turn, the transcript showing what was typed or what is
    /// imported. A script or a take lands first as the narration, one undo step needing no connection; where
    /// `propose` is false the turn ends there. Otherwise the pictures, documents and videos in `files` are read off
    /// the main thread, each line of the reading the running turn's text, and Stop cancels the reading before
    /// anything is asked; then `standing` is read, now, so a narration just landed is in it, and the Import prompt is
    /// asked, the strips going with it as pictures. Nothing is written for `files` before the user chooses.
    func importing(_ files: [(url: URL, kind: Importing.Kind)], narration: [Attachment], typed: String, propose: Bool, context given: PromptContext,
                   standing: @escaping () -> Standing, update: @escaping () -> Void) {
        guard prompting == nil, let url = sceneURL else { return }
        let said = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let names = (narration.map(\.url) + files.map(\.url)).map(\.lastPathComponent)
        transcript.begin(said.isEmpty ? Importing.shown(names: names) : typed, attachments: narration + files.map { Treatment.attachment(for: $0.url) })
        promptUpdate = update
        guard !narration.isEmpty else {
            if propose { readImport(files, landed: nil, typed: said, at: url, context: given, standing: standing, update: update) } else { endTurn(.finished, at: url, update: update) }
            return
        }
        narrate(narration, at: url) { [weak self] change in
            guard let self else { return }
            guard let change else { return self.endTurn(.failed(self.notice?.text ?? "The narration was not set."), at: url, update: update) }
            guard propose else { return self.endOnNextStep(script: change.settings.script, at: url, update: update) }
            let landed = Importing.Landed(change, name: narration[0].url.lastPathComponent)
            self.readImport(files, landed: landed, typed: said, at: url, context: given, standing: standing, update: update)
        }
        update()
    }

    /// The import's files read, then its prompt asked through the chosen connection, which names its own tool.
    private func readImport(_ files: [(url: URL, kind: Importing.Kind)], landed: Importing.Landed?, typed: String, at url: URL,
                            context given: PromptContext, standing: @escaping () -> Standing, update: @escaping () -> Void) {
        prompting = Task { [weak self] in
            let status: ReferenceReading.Status = { [weak self] line in
                DispatchQueue.main.async {
                    guard let self, self.prompting != nil else { return }
                    self.transcript.apply(.text(line.prefix(1).uppercased() + line.dropFirst() + "…\n\n"))
                    update()
                }
            }
            let result: Result<[Importing.Read], Error>
            do { result = .success(try await Importing.prepare(files: files, scene: url, status: status)) } catch { result = .failure(error) }
            let cancelled = Task.isCancelled
            DispatchQueue.main.async {
                guard let self else { return }
                if cancelled { return self.endTurn(.stopped, at: url, update: update) }
                switch result {
                case .success(let reads):
                    let now = standing()
                    var context = given
                    context.references = reads.flatMap(\.references)
                    context.imported = files.map(\.url)
                    let tool = Settings().connection == .anthropicAPI ? Proposal.tool : Proposal.questionTool
                    let prompt = Importing.prompt(files: reads, landed: landed, development: now.development, script: now.script,
                                                  annotations: now.annotations, typed: typed, scene: url, tool: tool)
                    self.ask(typed, sent: prompt, at: url, context: context, update: update)
                case .failure(let error):
                    self.endTurn(.failed("The import was not asked: \(error)"), at: url, update: update)
                }
            }
        }
        update()
    }

    /// The turn running ended without the model: what a prompt of attachments alone, or one whose narration failed,
    /// comes to.
    private func endTurn(_ outcome: Outcome, at url: URL, update: @escaping () -> Void) {
        prompting = nil
        promptUpdate = nil
        transcript.finish(outcome)
        keepTranscript()
        update()
    }

    /// A turn with no connection ended on Liven's own next step: a call whose buttons open the script, where the
    /// narration has one, and Settings ▸ AI.
    private func endOnNextStep(script: String?, at url: URL, update: @escaping () -> Void) {
        let id = "\(Importing.nextTool)-\(UUID().uuidString)"
        transcript.apply(.toolStarted(id: id, name: Importing.nextTool))
        transcript.apply(.toolInput(id: id, input: "{}", target: ""))
        transcript.apply(.toolPresented(id: id, Importing.nextShown))
        transcript.apply(.toolFinished(id: id, result: "", failed: false))
        transcript.apply(.toolAsked(id: id, Importing.nextStep(script: script)))
        endTurn(.finished, at: url, update: update)
    }

    /// Compact Conversation: one turn, shown as the command and its focus, that asks the connection for the
    /// conversation's summary and sends nothing else. The transcript keeps every turn before it.
    func compact(focus: String, update: @escaping () -> Void) {
        guard prompting == nil, let url = sceneURL else { return }
        let shown = Compacting.prompt(focus: focus)
        transcript.begin(shown)
        promptUpdate = update
        ask(shown, at: url, context: PromptContext(), compaction: focus, update: update)
    }

    /// The prompt put to the model through the chosen connection, in the turn already begun.
    private func ask(_ prompt: String, sent: String? = nil, at url: URL, context: PromptContext, compaction: String? = nil, update: @escaping () -> Void) {
        let before = PromptUndo(before: (try? String(contentsOf: url, encoding: .utf8)) ?? "")
        imported = context.imported
        guard let connection else {
            return endTurn(.failed("No AI connection is chosen."), at: url, update: update)
        }
        // The conversation keeps the settings it begins with, whatever the defaults become.
        if sceneAI.begin(connection.kind, defaults: aiSettings(for: connection.kind)) {
            claudeCodeMade?.scene = sceneAI
            apiMade?.scene = sceneAI.api
            try? transcripts.saveSceneAI(sceneAI, for: url)
        }
        // Each tool call is named and given its body in Liven's words as it is reported.
        let presenter = ToolPresenter(place: ToolPresenter.Place(scene: url, checker: Carried.checker(),
                                                                 pictures: connection.picturesFolder, castMember: isCastMember))
        // A cast member's request is told only to draw it, with the cast member's tools.
        let castMember = isCastMember, setting = self.castMember?.scene
        prompting = Task { [weak self] in
            let outcome: Outcome
            do {
                try await connection.send(PromptRequest(prompt: UnderlingLinks.plain(sent ?? prompt), scene: url, context: context, castMember: castMember, setting: setting,
                                                            roster: castMember ? [] : context.auditioned, compaction: compaction)) { event in
                    DispatchQueue.main.async {
                        for each in presenter.take(event) { self?.transcript.apply(each) }
                        update()
                    }
                }
                outcome = .finished
            } catch is CancellationError {
                outcome = .stopped
            } catch {
                outcome = .failed("\(error)")
            }
            // After any events already queued, so the turn ends after the last of its reply.
            DispatchQueue.main.async {
                guard let self else { return }
                self.prompting = nil
                self.promptUpdate = nil
                self.denyAsking(ClaudeCode.stopped)
                self.transcript.finish(outcome)
                self.promptEnded(before, at: url)
                self.keepTranscript()
                update()
            }
        }
        // Told only now, with the request standing, so whoever hears it sees a request under way.
        update()
    }

    // MARK: narration

    /// The narration the attachments make worked out off the main thread, the take heard where there is one, then
    /// written as one undo step, its report added to the reply; `done` is told the change, or nil where none was made. While the take is
    /// heard, each line the recognizer says of what it is doing is the running turn's text. Stop cancels it
    /// before anything is written. A scene that does not read is narrated from its file as it stands, since a beat
    /// that quotes a narration the scene does not have yet is the very thing a narration mends.
    private func narrate(_ attachments: [Attachment], at url: URL, done: @escaping (NarrationChange?) -> Void) {
        guard let text = failure == nil ? scene?.file?.text : try? String(contentsOf: url, encoding: .utf8) else {
            notice = .failure("The narration was not set: the movie file could not be read.")
            return done(nil)
        }
        prompting = Task { [weak self] in
            let result: Result<NarrationChange, Error>
            let status: Transcribing.Status = { [weak self] line in
                DispatchQueue.main.async {
                    guard let self, self.prompting != nil else { return }
                    self.transcript.apply(.text(line.prefix(1).uppercased() + line.dropFirst() + "…\n\n"))
                }
            }
            do { result = .success(try await Narrating.change(scene: url, text: text, attachments: attachments, status: status)) } catch { result = .failure(error) }
            let cancelled = Task.isCancelled
            DispatchQueue.main.async {
                guard let self else { return }
                if cancelled {
                    self.prompting = nil
                    self.promptUpdate = nil
                    self.transcript.finish(.stopped)
                    self.keepTranscript()
                    return self.changed()
                }
                switch result {
                case .success(let change):
                    let land = {
                        guard self.narrate(change, forward: true) else { return done(nil) }
                        self.recordNarration(change, forward: true)
                        self.transcript.apply(.text(NarrationReport.text(change) + "\n\n"))
                        done(change)
                    }
                    guard let question = change.question else { return land() }
                    // A script that is not the one made from the take is replaced only when the user says so.
                    let ask = NSAlert()
                    ask.messageText = question
                    ask.addButton(withTitle: "Replace")
                    ask.addButton(withTitle: "Keep the Script")
                    let answered = { (response: NSApplication.ModalResponse) in
                        guard response == .alertFirstButtonReturn else {
                            self.notice = .refusal("The narration was not set: the script was kept.")
                            self.changed()
                            return done(nil)
                        }
                        land()
                    }
                    if let window = self.windowControllers.first?.window { ask.beginSheetModal(for: window, completionHandler: answered) } else { answered(ask.runModal()) }
                case .failure(let error):
                    self.notice = .failure("The narration was not set: \(error)")
                    done(nil)
                }
            }
        }
    }

    /// The narration's change made, or undone where `forward` is false: checked against the text this document
    /// holds, the files written or put back, then the scene's `[narration]` saved through the edit path, the files
    /// going back where it cannot be. Answers whether it was made, putting why not under the canvas.
    private func narrate(_ change: NarrationChange, forward: Bool) -> Bool {
        let sceneChange = forward ? change.scene : change.scene?.reversed
        do {
            // A scene that does not read is checked against its file, and written as a file is.
            let broken = failure != nil
            if let sceneChange, broken {
                try sceneChange.check()
            } else if let sceneChange, scene?.file?.text != sceneChange.before {
                throw LivenError("\(sceneChange.file.lastPathComponent) changed since it was read; nothing was changed")
            }
            if forward { try change.check() }
            try forward ? change.writeFiles() : change.removeFiles()
            if let sceneChange {
                do {
                    if broken { try sceneChange.write() } else { try take(sceneChange, as: change.name, recording: false) }
                } catch {
                    try? forward ? change.removeFiles() : change.writeFiles()
                    throw error
                }
            }
            reload()
            notice = nil
            changed()
            return true
        } catch {
            notice = .failure("\(change.name): \(error)")
            changed()
            return false
        }
    }

    /// The narration on this document's undo stack, as one step; undoing it is void, with a notice, where a file
    /// changed since.
    private func recordNarration(_ change: NarrationChange, forward: Bool) {
        let register = { [undoer] in
            undoer.registerUndo(withTarget: self) { doc in
                if doc.narrate(change, forward: !forward) { doc.recordNarration(change, forward: !forward) } else { doc.clearUndo() }
            }
        }
        if undoer.isUndoing || undoer.isRedoing { return register() }
        undoer.beginUndoGrouping()
        register()
        undoer.setActionName(change.name)
        undoer.endUndoGrouping()
    }

    /// What a narration block shows now: the words file beside the scene and the beats of the scene file that land on
    /// its words, both read as they stand. Nil for a cast member.
    var narrationBlock: NarrationBlock? {
        guard let url = sceneURL, !isCastMember else { return nil }
        return NarrationBlock.read(scene: url, sceneText: try? String(contentsOf: url, encoding: .utf8))
    }

    /// A word corrected in a narration block: the words file written and the scene read again, as one undo step. A
    /// scene the correction breaks, a cue whose word is gone, shows as any broken scene does, and undo mends it.
    /// Answers whether the file was written.
    func correct(_ edit: NarrationEdit) -> Bool {
        guard let url = sceneURL else { return false }
        do {
            guard let correction = try NarrationCorrection.make(edit, wordsFile: FolderExport.wordsFile(for: url)) else { return false }
            guard correct(correction, forward: true) else { return false }
            recordCorrection(correction, forward: true)
            return true
        } catch {
            notice = .failure("\(edit.name): \(error)")
            changed()
            return false
        }
    }

    /// A correction written, or put back where `forward` is false, and the scene read again. Answers whether it was,
    /// putting why not under the canvas.
    private func correct(_ correction: NarrationCorrection, forward: Bool) -> Bool {
        do {
            try forward ? correction.perform() : correction.undo()
            notice = nil
            reload()
            return true
        } catch {
            notice = .failure("\(correction.name): \(error)")
            changed()
            return false
        }
    }

    /// A correction on this document's undo stack, as one step; undoing it is void, with a notice, where the words
    /// file changed since.
    private func recordCorrection(_ correction: NarrationCorrection, forward: Bool) {
        let register = { [undoer] in
            undoer.registerUndo(withTarget: self) { doc in
                if doc.correct(correction, forward: !forward) { doc.recordCorrection(correction, forward: !forward) } else { doc.clearUndo() }
            }
        }
        if undoer.isUndoing || undoer.isRedoing { return register() }
        undoer.beginUndoGrouping()
        register()
        undoer.setActionName(correction.name)
        undoer.endUndoGrouping()
    }

    // MARK: the script

    /// The change committing the Script's `text` makes: the script written, its words made again where the app made
    /// them, and the scene's cues carried through the edit, its emptied shots removed. Nil where there is nothing to
    /// commit, or where the change cannot be made, which is put under the canvas.
    func scriptChange(_ text: String) -> ScriptChange? {
        guard let url = sceneURL, let file = scriptFile, text != (scriptCommitted ?? "") else { return nil }
        do {
            let rate = (try? NarrationSettings.read(scene: url))??.rate
            let sceneText = failure == nil ? scene?.file?.text : try? String(contentsOf: url, encoding: .utf8)
            return try ScriptEditing.change(scene: url, sceneText: pendingUpgrade == nil ? sceneText : nil, scriptFile: file,
                                            before: scriptCommitted, after: text,
                                            present: Transcribing.present(at: FolderExport.wordsFile(for: url)),
                                            shots: scene?.drawing.shots, rate: rate)
        } catch {
            notice = .failure("Typing: \(error)")
            changed()
            return nil
        }
    }

    /// A change of the script made, and recorded as one undo step named for it.
    func changeScript(_ change: ScriptChange) -> Bool {
        guard changeScript(change, forward: true) else { return false }
        recordScript(change, forward: true)
        return true
    }

    /// The script's change written, or written back where `forward` is false: every file checked, then written, and
    /// the scene through the edit path (as a file where it does not read), and the scene read again; each window's
    /// Script takes the text written. Answers whether it was, putting why not under the canvas.
    private func changeScript(_ change: ScriptChange, forward: Bool) -> Bool {
        let made = forward ? change : change.reversed
        do {
            let broken = failure != nil
            try made.check()
            if let sceneChange = made.scene, !broken, scene?.file?.text != sceneChange.before {
                throw LivenError("\(sceneChange.file.lastPathComponent) changed since it was read; nothing was changed")
            }
            try made.writeFiles()
            if let sceneChange = made.scene {
                do {
                    if broken { try sceneChange.write() } else { try take(sceneChange, as: change.name, recording: false) }
                } catch {
                    try? made.reversed.writeFiles()
                    throw error
                }
            }
            scriptCommitted = made.script.after
            for case let controller as DocumentWindowController in windowControllers { controller.scriptCommitted(made.script.after ?? "") }
            notice = nil
            reload()
            return true
        } catch {
            notice = .failure("\(change.name): \(error)")
            changed()
            return false
        }
    }

    /// The script's change on this document's undo stack, as one step; undoing it is void, with a notice, where a
    /// file changed since.
    private func recordScript(_ change: ScriptChange, forward: Bool) {
        let register = { [undoer] in
            undoer.registerUndo(withTarget: self) { doc in
                if doc.changeScript(change, forward: !forward) { doc.recordScript(change, forward: !forward) } else { doc.clearUndo() }
            }
        }
        if undoer.isUndoing || undoer.isRedoing { return register() }
        undoer.beginUndoGrouping()
        register()
        undoer.setActionName(change.name)
        undoer.endUndoGrouping()
    }

    /// Every window's uncommitted typing committed: before the document saves or closes.
    private func commitScripts() {
        for case let controller as DocumentWindowController in windowControllers { controller.commitScript() }
    }

    /// Stop: the request ends; whatever it already wrote stays, and undo takes it out.
    func stopPrompt() {
        denyAsking(ClaudeCode.stopped)
        prompting?.cancel()
    }

    var isPrompting: Bool { prompting != nil }

    /// Puts Claude Code's request to run a call to the user, as an ask on the call in the reply, and waits for the
    /// answer: the turn's STATE reads Waiting meanwhile. A request with no turn to show it in is denied unasked.
    private func ask(_ request: PermissionRequest) async -> PermissionAnswer {
        guard let turn = transcript.running else { return .deny(ClaudeCode.unasked) }
        let tool = request.toolUseID ?? request.id
        let known = turn.blocks.contains { block in
            if case .tool(let call) = block.kind { return call.id == tool } else { return false }
        }
        // The question tool is the assistant proposing choices: they are drawn under the call and it is answered at
        // once, so nothing waits and the turn ends with the choices standing.
        if request.tool == Proposal.questionTool {
            guard let proposal = Proposal.read(question: request.inputObject, files: imported) else { return .deny(Proposal.unreadable) }
            if !known {
                transcript.apply(.toolStarted(id: tool, name: request.tool))
                transcript.apply(.toolInput(id: tool, input: request.input, target: proposal.question))
            }
            transcript.apply(.toolAsked(id: tool, proposal.ask))
            promptUpdate?()
            return .answered(Proposal.answers(question: request.inputObject))
        }
        if !known {
            transcript.apply(.toolStarted(id: tool, name: request.tool))
            transcript.apply(.toolInput(id: tool, input: request.input, target: PermissionAsking.detail(request)))
        }
        transcript.apply(.toolAsked(id: tool, PermissionAsking.ask(request)))
        promptUpdate?()
        return await withCheckedContinuation { continuation in
            asking[tool]?.answered.resume(returning: .deny(ClaudeCode.unasked))
            asking[tool] = (request, continuation)
        }
    }

    /// The user's answer to the ask on a tool call: the request is answered, and Always Allow for This Scene keeps
    /// the call's exact rules with the scene's settings, so the scene's next prompts run it without asking.
    func choose(_ choice: String, for tool: String) {
        guard let waiting = asking.removeValue(forKey: tool) else { return chooseProposed(choice, for: tool) }
        let (answer, rules) = PermissionAsking.answer(waiting.request, choice: choice)
        if !rules.isEmpty {
            rules.forEach { sceneAI.allow($0) }
            claudeCodeMade?.scene = sceneAI
            if let url = sceneURL { try? transcripts.saveSceneAI(sceneAI, for: url) }
        }
        transcript.apply(.toolAsked(id: tool, nil))
        promptUpdate?()
        waiting.answered.resume(returning: answer)
    }

    /// A press of a choice the assistant proposed under the last reply: the proposal is read again from the call's
    /// input with the files the request held, or from the kept ask alone where the input no longer reads, and handed
    /// to the window with the choice.
    private func chooseProposed(_ choice: String, for tool: String) {
        guard let turn = transcript.turns.last else { return }
        for block in turn.blocks {
            guard case .tool(let call) = block.kind, call.id == tool, let ask = call.ask, ask.kind == .choices else { continue }
            if call.name == Importing.nextTool { return onNextStep?(choice) ?? () }
            let input = (try? JSONSerialization.jsonObject(with: Data(call.input.utf8))) as? [String: Any] ?? [:]
            let read = call.name == Proposal.questionTool ? Proposal.read(question: input, files: imported) : Proposal.read(tool: input, files: imported)
            guard let proposal = read ?? Proposal(ask: ask), let picked = proposal.choice(choice) else { return }
            onProposal?(choice, picked, proposal)
            return
        }
    }

    /// Every request still waiting is denied with `message`, and asked no longer.
    private func denyAsking(_ message: String) {
        let waiting = asking
        asking = [:]
        for (tool, each) in waiting {
            transcript.apply(.toolAsked(id: tool, nil))
            each.answered.resume(returning: .deny(message))
        }
    }

    /// Writes the transcript for the scene, its pictures copied in, and the conversation beside it; the transcript
    /// shown is what was written once no turn runs, so its pictures are the kept copies.
    func keepTranscript() {
        guard let url = sceneURL else { return }
        try? transcripts.saveConversation(conversation, for: url)
        guard let saved = try? transcripts.save(transcript, for: url) else { return }
        if transcript.running == nil { transcript = saved }
    }

    /// What each connection needs to go on: its own, once it is made, else what was kept.
    private var conversation: Conversation {
        Conversation(claudeSession: claudeCodeMade.map { $0.resumable } ?? kept.claudeSession,
                     claudeForks: claudeCodeMade.map { $0.forks } ?? kept.claudeForks,
                     apiHistory: apiMade?.history ?? kept.apiHistory,
                     formerScenes: kept.formerScenes)
    }

    /// The model, effort and mode the scene's next prompt through `kind` runs with: its own, else the defaults.
    func aiSettings(for kind: AIConnectionKind) -> AISettings {
        switch kind {
        case .claudeCode: sceneAI.effective(Settings().aiDefaults)
        case .anthropicAPI: sceneAI.api ?? Settings().apiDefaults
        }
    }

    /// The scene's own settings for `kind`, chosen from the entry's chip: kept with its transcript, and taken by the
    /// next prompt, never by one already running.
    func setAISettings(_ settings: AISettings, for kind: AIConnectionKind) {
        switch kind {
        case .claudeCode: sceneAI.settings = settings
        case .anthropicAPI: sceneAI.api = settings
        }
        claudeCodeMade?.scene = sceneAI
        apiMade?.scene = sceneAI.api
        if let url = sceneURL { try? transcripts.saveSceneAI(sceneAI, for: url) }
    }

    /// Clear Transcript: the transcript emptied, the conversation forgotten, so the next prompt begins a new one, the
    /// scene back on the AI defaults, and the scene's folder of them removed.
    func clearTranscript() {
        guard prompting == nil, let url = sceneURL else { return }
        transcript = Transcript()
        kept = Conversation()
        sceneAI = SceneAI()
        claudeCodeMade?.forget()
        claudeCodeMade?.scene = sceneAI
        apiMade?.history = []
        apiMade?.scene = nil
        transcripts.clear(for: url)
    }

    /// The file as the prompt left it, read and taken as the scene, with one undo step back to `before`.
    private func promptEnded(_ before: PromptUndo, at url: URL) {
        estimateWords(at: url)
        load(url) { [weak self] in
            guard let self else { return }
            if self.failure == nil, let after = self.scene?.file?.text, let step = before.step(after: after) {
                self.notice = nil
                self.record(step)
            } else if self.failure != nil, (try? String(contentsOf: url, encoding: .utf8)) != before.before {
                self.notice = .failure("The movie the AI left does not read; fix it or send another prompt.")
            }
            self.changed()
        }
    }

    // MARK: an old file's upgrade

    /// Offers the pending upgrade as a sheet: what was renamed, and Save, Save As… or Close. Nothing is offered
    /// while a prompt runs, the assistant still writing the file, or while the sheet is up already; a load that
    /// leaves nothing pending takes a sheet that is up down.
    private func offerUpgrade() {
        guard pendingUpgrade != nil else {
            if let up = upgradeSheet, let parent = up.window.sheetParent { parent.endSheet(up.window, returnCode: .abort) }
            return
        }
        guard upgradeSheet == nil, prompting == nil, let url = sceneURL, let window = windowControllers.first?.window else { return }
        // A cast member has no Save As… in the app, and an untitled scene is given its place by Save.
        let buttons = Upgrading.buttons(saveAs: !isCastMember && !isDraft)
        let alert = NSAlert()
        alert.messageText = Upgrading.title(url.lastPathComponent)
        alert.informativeText = Upgrading.text
        buttons.forEach { alert.addButton(withTitle: $0) }
        upgradeSheet = alert
        alert.beginSheetModal(for: window) { [weak self] response in
            guard let self else { return }
            self.upgradeSheet = nil
            let pressed = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            guard buttons.indices.contains(pressed) else {
                // Taken down by a reload; one that read old names again offers them again.
                return DispatchQueue.main.async { self.offerUpgrade() }
            }
            // The sheet is closing as this runs, and Save As…'s panel is a sheet of its own.
            DispatchQueue.main.async {
                switch buttons[pressed] {
                case Upgrading.save: self.saveUpgrade()
                case Upgrading.saveAs: self.saveUpgradeAs()
                default: self.close()
                }
            }
        }
    }

    /// Save: the new names written over the file, which is then the document's as any saved edit is. A file that
    /// changed on disk while the sheet was up is read again instead, and offered again where it still needs it.
    private func saveUpgrade() {
        guard pendingUpgrade != nil, let loaded = scene, let file = loaded.file else { return }
        do {
            let saved = try Upgrading.save(file)
            pendingUpgrade = nil
            scene = LoadedScene(file: saved, drawing: loaded.drawing)
            notice = nil
            changed()
        } catch {
            reload()
            notice = .failure("The new names were not saved: \(error)")
            changed()
        }
    }

    /// Save As…: the scene copied where the panel says, as File ▸ Save As… copies it, the copy written in the new
    /// names and shown in this window's place. The old file is untouched. Canceling the panel offers the sheet again.
    private func saveUpgradeAs() {
        guard pendingUpgrade != nil, let url = sceneURL else { return }
        let offered = SaveAsCopy.saveAsExtensions(of: url)
        let panel = NSSavePanel()
        panel.title = "Save As"
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "." + offered[0]
        panel.directoryURL = url.deletingLastPathComponent()
        panel.allowedContentTypes = offered.map(UTType.scene)
        let finish = { [weak self] (response: NSApplication.ModalResponse) in
            guard let self else { return }
            guard response == .OK, let named = panel.url else { return self.offerUpgrade() }
            let to = SaveAsCopy.saveAsTarget(named, from: url)
            guard to.standardizedFileURL != url.standardizedFileURL else { return self.saveUpgrade() }
            do {
                // The save panel has already asked about the scene file it named.
                let made = try Upgrading.saveAs(url, to: to, styles: self.options.styles) { differing in
                    Asking.replace("Replace what is beside the new movie?", differing.filter { $0.standardizedFileURL != named.standardizedFileURL })
                }
                guard let made else { return self.offerUpgrade() }
                self.keepTranscript()
                try? self.transcripts.copy(from: url, to: to)
                if !made.left.isEmpty {
                    Asking.say("The movie was saved without some of what it uses.", made.left.joined(separator: "\n"))
                }
            } catch {
                self.presentError(error)
                return self.offerUpgrade()
            }
            NSDocumentController.shared.openDocument(withContentsOf: to, display: true) { [weak self] opened, _, error in
                if let error { NSAlert(error: error).runModal() }
                if opened != nil, opened !== self { self?.close() }
            }
        }
        if let window = windowControllers.first?.window {
            panel.beginSheetModal(for: window) { response in DispatchQueue.main.async { finish(response) } }
        } else {
            finish(panel.runModal())
        }
    }

    /// File ▸ Save As…: the scene copied to a name and place the panel says, `.liven` unless `.toml` is typed (a
    /// `.json` scene stays `.json`), with its cast members, pictures and bindings beside the copy, which then opens in this
    /// window's place. The scene file it was is left as it is: a `.toml` is never renamed behind the user's back.
    @objc func saveSceneAs(_ sender: Any?) {
        guard let url = sceneURL, !isCastMember, failure == nil, pendingUpgrade == nil else { return }
        // An untitled scene is saved where the panel says and stays in this window, as Save does.
        if isDraft { return save(sender) }
        let offered = SaveAsCopy.saveAsExtensions(of: url)
        let panel = NSSavePanel()
        panel.title = "Save As"
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "." + offered[0]
        panel.directoryURL = url.deletingLastPathComponent()
        panel.allowedContentTypes = offered.map(UTType.scene)
        let finish = { [weak self] (response: NSApplication.ModalResponse) in
            guard response == .OK, let self, let named = panel.url else { return }
            let to = SaveAsCopy.saveAsTarget(named, from: url)
            guard to.standardizedFileURL != url.standardizedFileURL else { return }
            do {
                let copy = try SaveAsCopy.saveAs(url, to: to, styles: self.options.styles)
                // The save panel has already asked about the scene file it named.
                let differing = copy.differing.filter { $0.standardizedFileURL != named.standardizedFileURL }
                guard Asking.replace("Replace what is beside the new movie?", differing) else { return }
                try copy.perform()
                // The new scene starts with this one's transcript, as it stands now.
                self.keepTranscript()
                try? self.transcripts.copy(from: url, to: to)
                if !copy.left.isEmpty {
                    Asking.say("The movie was saved without some of what it uses.", copy.left.joined(separator: "\n"))
                }
            } catch {
                self.presentError(error)
                return
            }
            NSDocumentController.shared.openDocument(withContentsOf: to, display: true) { [weak self] opened, _, error in
                if let error { NSAlert(error: error).runModal() }
                if opened != nil, opened !== self { self?.close() }
            }
        }
        // The sheet is closing as `finish` runs, and its questions are alerts of their own.
        if let window = windowControllers.first?.window {
            panel.beginSheetModal(for: window) { response in DispatchQueue.main.async { finish(response) } }
        } else {
            finish(panel.runModal())
        }
    }

    /// Format ▸ Stage Size: a size from the table, or a custom one, set as the scene's `size`. The sprites stay
    /// where they are written: their places are frame pixels.
    @objc func chooseCanvasSize(_ sender: Any?) {
        guard let drawing = scene?.drawing, let window = windowControllers.first?.window else { return }
        let picker = SizePicker(width: Int(drawing.env.width), height: Int(drawing.env.height))
        let alert = NSAlert()
        alert.messageText = "Stage Size"
        alert.informativeText = "The Stage changes; the sprites stay where the movie places them."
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
        perform(Edit("Stage Size") { try SceneText.setSize(&$0, width: width, height: height) })
    }

    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        // Save is for an untitled scene alone: every other is saved as it is edited.
        if item.action == #selector(save(_:)) { return isDraft && failure == nil && prompting == nil }
        // A cast member has no size of its own: it is the scene's it is drawn in.
        if isCastMember, item.action == #selector(chooseCanvasSize(_:)) || item.action == #selector(saveSceneAs(_:)) { return false }
        // Not while a prompt runs: the copy would catch the scene part way through its edit, and the run would go on
        // changing the file this window is about to leave.
        if item.action == #selector(saveSceneAs(_:)) { return failure == nil && prompting == nil && pendingUpgrade == nil }
        // A `.json` scene has no `SceneFile` to write through, and a file that does not read has nothing to change.
        if item.action == #selector(chooseCanvasSize(_:)) { return scene?.file != nil && failure == nil }
        return super.validateMenuItem(item)
    }

    /// Removes the frames this document's conversations were sent with, through either connection: when it closes,
    /// and when the app quits.
    func discardPictures() {
        claudeCodeMade?.discardPictures()
        apiMade?.discardPictures()
    }

    override func close() {
        commitScripts()
        bakeStop?.stop()
        baking.cancel()
        denyAsking(ClaudeCode.stopped)
        prompting?.cancel()
        keepTranscript()
        discardPictures()
        watcher?.stop()
        watcher = nil
        undoer.removeAllActions()
        // An untitled scene closed without saving is gone, with what was kept for it.
        if let url = draftURL, !waits {
            transcripts.clear(for: url)
            Drafts().remove(url)
        }
        super.close()
    }

    /// AppKit never saves the document: every change is written through `SceneFile`. Its one save is an untitled
    /// scene's, below.
    override func data(ofType typeName: String) throws -> Data {
        throw LivenError("Liven writes a movie through its edits, not through Save")
    }

    /// The untitled scene's Save panel offers what Save As… offers: `.liven`, or `.toml` typed.
    override func prepareSavePanel(_ savePanel: NSSavePanel) -> Bool {
        guard let url = sceneURL else { return true }
        savePanel.allowedContentTypes = SaveAsCopy.saveAsExtensions(of: url).map(UTType.scene)
        savePanel.nameFieldStringValue = displayName + "." + SaveAsCopy.saveAsExtensions(of: url)[0]
        return true
    }

    /// An untitled scene saved, from Save or from the close or quit that asked: its file copied where the panel
    /// says with what is beside it, as Save As… copies it, its transcript with it, and the draft removed; the
    /// document then goes on at its new place. Nothing else is saved this way.
    override func save(to url: URL, ofType typeName: String, for saveOperation: NSDocument.SaveOperationType,
                       completionHandler: @escaping (Error?) -> Void) {
        commitScripts()
        guard let from = draftURL else { return completionHandler(LivenError("Liven writes a movie through its edits, not through Save")) }
        let to = SaveAsCopy.saveAsTarget(url, from: from)
        do {
            let copy = try SaveAsCopy.saveAs(from, to: to, styles: options.styles)
            // The save panel has already asked about the scene file it named.
            let differing = copy.differing.filter { $0.standardizedFileURL != url.standardizedFileURL }
            guard Asking.replace("Replace what is beside the new movie?", differing) else {
                return completionHandler(CocoaError(.userCancelled))
            }
            try copy.perform()
            keepTranscript()
            TranscriptStore().clear(for: to)
            try? transcripts.copy(from: from, to: to)
            if !copy.left.isEmpty {
                Asking.say("The movie was saved without some of what it uses.", copy.left.joined(separator: "\n"))
            }
        } catch {
            return completionHandler(error)
        }
        transcripts.clear(for: from)
        Drafts().remove(from)
        draftURL = nil
        fileURL = to
        fileType = typeName
        isDraft = false
        updateChangeCount(.changeCleared)
        windowControllers.forEach { $0.window?.isRestorable = true }
        NSDocumentController.shared.noteNewRecentDocumentURL(to)
        reload()
        completionHandler(nil)
    }
}

/// Stops a bake from the main thread: its progress callback, off it, reads `stopped` and answers false.
private final class BakeStop: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    var stopped: Bool {
        lock.lock()
        defer { lock.unlock() }
        return flag
    }

    func stop() {
        lock.lock()
        flag = true
        lock.unlock()
    }
}
