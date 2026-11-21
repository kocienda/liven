// A document's window: the canvas showing the scene over the transport that plays it, or, for a file the engine
// refused, its words for why. When a file the scene is drawn from changes, the window takes the new drawing at the
// time it was showing, playing if it was; when the change does not read, the last picture stays under a bar saying why.
//
// Playback follows a clock (`PlayClock`): the frame shown is the one for the time since play was pressed. Frames are
// drawn off the main thread, one at a time (`FrameScheduler`), into a cache around the playhead bounded by bytes
// (`FrameCache`); while nothing is asked for, the frames ahead of the playhead are drawn into it. A frame not ready
// in time is skipped rather than shown late. Scrubbing and stepping always end on the exact frame asked for.
//
// An export draws on the same queue as the window, so the drawing is only ever drawn by one thread at a time; the
// window waits its turn behind it, and plays nothing while the export's sheet is up.
//
// Under the transport is the prompt area, where a sentence goes to the AI connection and the AI writes the scene; the
// window redraws each change it makes as the watch sees it.
//
// Along the window's right edge, the full height, is the inspector; the canvas, the transport and the prompt keep
// everything to its left. View ▸ Hide Inspector takes it away in every window and gives the canvas the width.

import AppKit
import LivenAppCore
import LivenKit
import QuartzCore
import UniformTypeIdentifiers

final class DocumentWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation {
    /// The most of the screen a new window's canvas takes, before it is fitted to the scene's aspect.
    static let largest = NSSize(width: 1100, height: 760)
    /// The most bytes of drawn frames one window keeps: about 120 frames of 1920 × 1080, four seconds at 30 fps.
    static let cacheLimit = 1 << 30
    /// How often a playing window looks at its clock: faster than any scene's rate, so no frame is late by a tick.
    static let tick: TimeInterval = 1.0 / 120

    private let doc: Document
    private let canvas = CanvasView()
    private let transport = TransportView()
    private let message = NSTextField(wrappingLabelWithString: "")
    private let errorBar = ErrorBar()
    private let prompt = PromptView()
    private let inspector = InspectorView()
    /// The inspector's width: `InspectorView.width` while it shows, none while it is hidden.
    private var inspectorWidth: NSLayoutConstraint!
    /// The least a window's content can be beside the inspector.
    static let leastContent = NSSize(width: 480, height: 300)
    /// The least height the canvas keeps however tall the prompt's editor grows.
    static let leastCanvas: CGFloat = 80
    /// Whether a connection is ready for the prompt; nil while that is being found out.
    private var connectionReady: Bool?
    /// The prompts sent while a request ran, which go one by one as each request ends.
    private var queue = PromptQueue()
    private var defaultsObserver: NSObjectProtocol?

    private var timeline = Timeline(fps: 30, frames: 1)
    private var cache = FrameCache<CGImage>(limit: cacheLimit, frames: 1)
    private var scheduler = FrameScheduler()
    /// The frame the screen is on, or is on its way to.
    private var playhead = 0
    private var loop = false
    private var clock: PlayClock?
    private var clockStart: CFTimeInterval = 0
    private var timer: Timer?
    /// Bumped whenever the drawing goes, so a draw still in flight for it lands nowhere.
    private var generation = 0
    /// A drawing that failed to draw a frame is drawn no further ahead.
    private var drawFailed = false
    /// The document's `version` of the drawing shown; another means a new drawing to take.
    private var shown = -1
    private let drawQueue = DispatchQueue(label: "com.kocienda.liven.draw", qos: .userInitiated)
    /// The sheet of the export under way, if one is.
    private var exporting: ExportSheet?
    /// What is selected on the canvas, by address; resolved again against every new drawing.
    private var selection = Selection()
    /// The drag under way, from the press that started it.
    private var drag: Drag?
    /// Why the drag under way writes nothing (a thing in motion), shown in the bar until the next press.
    private var hint: String?

    private enum Drag {
        /// A rectangle dragged out on empty canvas, from a point in scene pixels; with Shift it adds.
        case marquee(from: CGPoint, adds: Bool)
        /// The selection moved, from the point pressed.
        case move(from: CGPoint, layout: SceneLayout)
        /// A handle of the lone selected thing, on its outline as the press found it.
        case handle(Handle, outline: SceneLayout.Outline, layout: SceneLayout, keepsAspect: Bool)
    }
    /// The edit the drag under way makes, drawn and not saved; saved when the mouse comes up.
    private var pending: Edit?
    /// Where the press was, in scene pixels, and whether the mouse has since gone far enough from it to be a drag:
    /// a click that wobbles a pixel moves nothing, and so snaps nothing.
    private var pressedAt = CGPoint.zero
    private var dragging = false
    /// How far the mouse goes from a press before it is a drag, in points.
    static let dragSlop = 3.0

    private var drawing: Drawing? { doc.scene?.drawing }
    private var playing: Bool { clock != nil }

    init(document doc: Document) {
        self.doc = doc
        var size = Self.contentSize(for: doc.scene?.drawing)
        size.height += TransportView.height + PromptView.restingHeight
        // A tall scene's canvas is narrower than the least a window can be: the window opens at that least.
        size.width = max(size.width, Self.leastContent.width)
        let shown = Settings().inspectorShown
        if shown { size.width += InspectorView.width }
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: true)
        w.contentMinSize = Self.leastContent
        w.tabbingMode = .disallowed
        super.init(window: w)
        w.delegate = self

        let content = NSView()
        for v in [canvas, transport, prompt, message, errorBar, inspector] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        message.isSelectable = true
        message.alignment = .center
        message.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        message.textColor = .secondaryLabelColor
        inspectorWidth = inspector.widthAnchor.constraint(equalToConstant: InspectorView.width)
        NSLayoutConstraint.activate([
            inspector.topAnchor.constraint(equalTo: content.topAnchor),
            inspector.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            inspector.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            inspectorWidth,
            canvas.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            canvas.topAnchor.constraint(equalTo: content.topAnchor),
            canvas.bottomAnchor.constraint(equalTo: transport.topAnchor),
            canvas.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.leastCanvas),
            transport.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            transport.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            transport.bottomAnchor.constraint(equalTo: prompt.topAnchor),
            prompt.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            prompt.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            prompt.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            transport.heightAnchor.constraint(equalToConstant: TransportView.height),
            message.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: canvas.centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualTo: canvas.widthAnchor, constant: -48),
            errorBar.leadingAnchor.constraint(equalTo: canvas.leadingAnchor),
            errorBar.trailingAnchor.constraint(equalTo: canvas.trailingAnchor),
            errorBar.topAnchor.constraint(equalTo: canvas.topAnchor),
        ])
        w.contentView = content
        w.initialFirstResponder = canvas
        showInspector(shown)
        w.center()

        transport.onPlay = { [weak self] in self?.togglePlayback(nil) }
        transport.onLoop = { [weak self] in self?.toggleLoop(nil) }
        transport.onScrub = { [weak self] f in
            self?.pause()
            self?.go(to: f)
        }
        canvas.onDown = { [weak self] p, clicks, shift in self?.pressed(at: p, clicks: clicks, shift: shift) }
        canvas.onDrag = { [weak self] p, keys in self?.dragged(to: p, keys: keys) }
        canvas.onUp = { [weak self] p in self?.released(at: p) }
        canvas.onEscape = { [weak self] in self?.escape() }
        canvas.onArrow = { [weak self] dx, dy, shift in self?.nudge(dx, dy, shift: shift) ?? false }
        canvas.onDelete = { [weak self] in self?.deleteSelection(nil) }
        inspector.onEdit = { [weak self] edit in self?.perform(edit) }
        inspector.onPreview = { [weak self] edit in self?.preview(edit) }
        prompt.onSend = { [weak self] text in self?.sendPrompt(text) }
        prompt.onStop = { [weak self] in self?.stopPrompt() }
        prompt.onOpenSettings = { SettingsWindowController.shared.show(pane: .ai) }
        if let url = doc.fileURL {
            prompt.history = Settings().promptHistory(for: url)
            prompt.draft = Settings().promptDraft(for: url)
        }
        prompt.onDraft = { [weak self] text in
            if let url = self?.doc.fileURL { Settings().setPromptDraft(text, for: url) }
        }
        prompt.onHistory = { [weak self] history in
            if let url = self?.doc.fileURL { Settings().setPromptHistory(history, for: url) }
        }
        defaultsObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.connectionSettingsChanged()
                self?.showInspector(Settings().inspectorShown)
            }
        }
        install(frame: 0, playing: false)
        findConnection()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// A window for a scene opens at the scene's aspect, as large as fits `largest`; one with nothing to show opens
    /// at a size that holds a message.
    static func contentSize(for drawing: Drawing?) -> NSSize {
        guard let env = drawing?.env, env.width > 0, env.height > 0 else { return NSSize(width: 640, height: 400) }
        let scale = min(largest.width / env.width, largest.height / env.height, 1)
        return NSSize(width: (env.width * scale).rounded(), height: (env.height * scale).rounded())
    }

    // MARK: the drawing

    /// The document read its files again: take the new drawing if there is one, at the time this one was showing,
    /// and show or clear the bar.
    func documentReloaded() {
        if doc.version != shown, let drawing {
            let (f, wasPlaying) = Reload.playhead(frame: playhead, playing: playing, from: timeline,
                                                  to: Timeline(fps: drawing.env.fps, frames: drawing.frames))
            install(frame: f, playing: wasPlaying)
        } else {
            showFailure()
            tellInspector(layout)
        }
    }

    /// Shows the document's drawing at frame `f`, playing or not; or, when it has never opened, the reason.
    private func install(frame f: Int, playing play: Bool) {
        pause()
        generation += 1
        scheduler.reset()
        drawFailed = false
        shown = doc.version
        if let drawing {
            timeline = Timeline(fps: drawing.env.fps, frames: drawing.frames)
            cache = FrameCache(limit: Self.cacheLimit, frames: timeline.frames)
            canvas.sceneSize = CGSize(width: drawing.env.width, height: drawing.env.height)
            message.isHidden = true
            if let layout { selection.resolve(in: layout) } else { selection = Selection() }
            go(to: f)
            if play { self.play() }
        } else {
            timeline = Timeline(fps: 30, frames: 1)
            cache = FrameCache(limit: Self.cacheLimit, frames: 1)
            canvas.image = nil
            canvas.sceneSize = .zero
            updateTransport()
            tellInspector(nil)
        }
        showFailure()
    }

    /// The file as it stands does not read: over a picture, the bar says why; with no picture, the window does.
    private func showFailure() {
        if drawing == nil {
            errorBar.message = nil
            say(doc.failure ?? "The scene did not open.")
        } else {
            errorBar.message = doc.failure ?? hint ?? doc.notice
        }
    }

    /// What one drawn frame of this scene takes in memory, for planning what the cache can hold.
    private var frameBytes: Int {
        guard let env = drawing?.env else { return 0 }
        return Int(env.width) * Int(env.height) * 4
    }

    /// Puts the playhead on frame `f` and shows it: at once if it is drawn, else as soon as it is.
    private func go(to f: Int) {
        playhead = timeline.clamp(f)
        updateTransport()
        showSelection()
        if let image = cache[playhead] {
            canvas.image = image
            scheduler.satisfied()
            pump()
        } else if let next = scheduler.want(playhead) {
            draw(next)
        }
    }

    /// Starts the next draw, if none is in flight: the frame the screen wants, else the next one ahead to keep.
    private func pump() {
        let fill = drawFailed ? nil : cache.nextToFill(playhead: playhead, size: frameBytes)
        if let next = scheduler.start(fill: fill) { draw(next) }
    }

    private func draw(_ f: Int) {
        guard let drawing else { return }
        let t = timeline.time(of: f), gen = generation
        drawQueue.async { [weak self] in
            let result = Result { try autoreleasepool { try drawing.image(at: t, panels: []) } }
            DispatchQueue.main.async { [weak self] in self?.drew(f, result, generation: gen) }
        }
    }

    private func drew(_ f: Int, _ result: Result<CGImage, Error>, generation gen: Int) {
        guard gen == generation else { return }
        let show = scheduler.finished(f)
        switch result {
        case .success(let image):
            cache.insert(image, bytes: image.bytesPerRow * image.height, frame: f, playhead: playhead)
            if show { canvas.image = image }
        case .failure(let error):
            drawFailed = true
            pause()
            say("frame \(f): \(error)")
        }
        pump()
    }

    private func say(_ text: String) {
        message.stringValue = text
        message.isHidden = false
    }

    private func updateTransport() {
        transport.update(frame: playhead, timeline: timeline, playing: playing, looping: loop, enabled: drawing != nil)
    }

    // MARK: selecting

    /// Where everything stands in the frame on screen; nil for a choreography that is code, which selects nothing.
    private var layout: SceneLayout? {
        (drawing as? Scene)?.layout(at: timeline.time(of: playhead))
    }

    private func showSelection() {
        let layout = self.layout
        tellInspector(layout)
        guard let layout else {
            canvas.outlines = []
            canvas.handles = nil
            return
        }
        show(selection, in: layout)
    }

    /// The selection's outlines in `layout`, and the handles of a lone thing that stands still there.
    private func show(_ selection: Selection, in layout: SceneLayout) {
        let indices = selection.indices(in: layout)
        canvas.outlines = indices.compactMap { layout.items[$0].outline }
        if indices.count == 1, Placing.refusal(selection.addresses[0], in: layout) == nil {
            canvas.handles = layout.items[indices[0]].outline
        } else {
            canvas.handles = nil
        }
    }

    /// How near a handle a press must be, and how far the tilt handle stands off the top edge, in scene pixels.
    private var handleReach: Double { Double(CanvasView.handleSide) * canvas.pixelsPerPoint }
    private var handleLift: Double { Double(CanvasView.tiltLift) * canvas.pixelsPerPoint }

    /// A press: on a handle, it sizes or turns; a double-click goes into a group; a click selects what is under it
    /// and starts moving the selection; on empty canvas it starts a rectangle.
    private func pressed(at p: CGPoint, clicks: Int, shift: Bool) {
        guard let layout, let file = doc.scene?.file else { return }
        pause()
        hint = nil
        pending = nil
        pressedAt = p
        dragging = false
        showFailure()
        let x = Double(p.x), y = Double(p.y)
        if clicks < 2, let o = canvas.handles,
           let h = Handle.hit(x: x, y: y, on: o, radius: handleReach, lift: handleLift) {
            drag = .handle(h, outline: o, layout: layout, keepsAspect: Placing.keepsAspect(selection.addresses[0], in: layout, file: file))
            return
        }
        if clicks >= 2 {
            selection.doubleClick(x: x, y: y, in: layout)
        } else if let (target, _) = Selection.target(x: x, y: y, scope: selection.scope, in: layout) {
            // A press on what is already selected keeps the selection, so all of it can be dragged.
            let selected = layout.items[target].address.map { selection.addresses.contains($0) } ?? false
            if shift || !selected { selection.click(x: x, y: y, shift: shift, in: layout) }
            if !shift { drag = .move(from: p, layout: layout) }
        } else {
            if !shift { selection.click(x: x, y: y, shift: false, in: layout) }
            drag = .marquee(from: p, adds: shift)
        }
        showSelection()
    }

    private func dragged(to p: CGPoint, keys: NSEvent.ModifierFlags) {
        guard let drag else { return }
        if !dragging {
            guard hypot(Double(p.x - pressedAt.x), Double(p.y - pressedAt.y)) >= Self.dragSlop * canvas.pixelsPerPoint else { return }
            dragging = true
        }
        var x = Double(p.x), y = Double(p.y)
        let shift = keys.contains(.shift), snaps = !keys.contains(.command)
        let reach = Double(CanvasView.snapReach) * canvas.pixelsPerPoint
        let gesture: Gesture, layout: SceneLayout
        var guides: [Snapping.Guide] = []
        switch drag {
        case .marquee(let from, _):
            canvas.marquee = CGRect(x: min(from.x, p.x), y: min(from.y, p.y), width: abs(p.x - from.x), height: abs(p.y - from.y))
            return
        case .move(let from, let l):
            var dx = x - Double(from.x), dy = y - Double(from.y)
            let moving = selection.indices(in: l)
            let boxes = moving.compactMap { l.items[$0].outline.map(Selection.bounds) }
            if snaps, let first = boxes.first {
                let s = Snapping.move(boxes.dropFirst().reduce(first) { $0.union($1) }, dx: dx, dy: dy,
                                      to: Snapping.lines(in: l, except: moving), reach: reach)
                (dx, dy, guides) = (s.dx, s.dy, s.guides)
            }
            gesture = .move(dx: dx.rounded(), dy: dy.rounded())
            layout = l
        case .handle(.tilt, let o, let l, _):
            gesture = .turn(by: Handle.turn(o, to: x, y, steps: shift))
            layout = l
        case .handle(let h, let o, let l, let keeps):
            // A handle snaps where the outline stands upright, so its edges are the lines it meets.
            if snaps, o.tilt == 0 {
                let s = Snapping.point(x: x, y: y, to: Snapping.lines(in: l, except: selection.indices(in: l)), reach: reach)
                (x, y, guides) = (s.x, s.y, s.guides)
            }
            gesture = .size(h.resize(o, to: x, y, keepAspect: keeps || (shift && h.isCorner)))
            layout = l
        }
        canvas.guides = guides
        preview(gesture, from: layout)
    }

    /// The gesture's edit drawn at the playhead without saving, or the reason it writes nothing in the bar.
    private func preview(_ gesture: Gesture, from layout: SceneLayout) {
        guard let file = doc.scene?.file else { return }
        switch Placing.edit(gesture, of: selection.addresses, in: layout, file: file) {
        case .failure(let refusal):
            pending = nil
            if hint != refusal.message {
                hint = refusal.message
                showFailure()
            }
        case .success(let edit):
            pending = edit
            guard let drawn = doc.preview(edit) else { return }
            let t = timeline.time(of: playhead)
            if let image = try? drawn.drawing.image(at: t, panels: []) { canvas.image = image }
            if let moved = (drawn.drawing as? Scene)?.layout(at: t) { show(selection, in: moved) }
        }
    }

    private func released(at p: CGPoint) {
        defer {
            drag = nil
            pending = nil
            canvas.marquee = nil
            canvas.guides = []
        }
        if case .marquee(_, let adds) = drag {
            guard let rect = canvas.marquee, rect.width > 0 || rect.height > 0, let layout else { return }
            selection.select(in: rect, shift: adds, in: layout)
            showSelection()
            return
        }
        guard let edit = pending else { return }
        let before = doc.version
        doc.perform(edit)
        // A change that was not saved leaves the drawing as it was: put its frame back over the preview.
        if doc.version == before {
            canvas.image = cache[playhead] ?? canvas.image
            showSelection()
            if cache[playhead] == nil { go(to: playhead) }
        }
    }

    private func escape() {
        guard let layout else { return }
        selection.escape(in: layout)
        showSelection()
    }

    // MARK: nudging, and the commands that take whole shapes

    /// An arrow key with something selected: the selection moved one pixel, ten with Shift, saved at once. False with
    /// nothing selected, when the arrows are the transport's.
    private func nudge(_ dx: Int, _ dy: Int, shift: Bool) -> Bool {
        guard !selection.isEmpty, let layout, let file = doc.scene?.file else { return false }
        pause()
        let step = shift ? 10.0 : 1.0
        switch Placing.edit(.move(dx: Double(dx) * step, dy: Double(dy) * step), of: selection.addresses, in: layout, file: file) {
        case .failure(let refusal): tell(refusal.message)
        case .success(let edit):
            tell(nil)
            doc.perform(edit)
        }
        return true
    }

    /// A reason in the bar for what the canvas would not do, or none.
    private func tell(_ text: String?) {
        hint = text
        showFailure()
    }

    @objc func deleteSelection(_ sender: Any?) {
        run(Arranging.delete(selection.addresses).map { ($0, []) })
    }

    @objc func duplicateSelection(_ sender: Any?) {
        guard let file = doc.scene?.file else { return }
        run(Arranging.duplicate(selection.addresses, in: file))
    }

    @objc func bringToFront(_ sender: Any?) { arrange(.bringToFront) }
    @objc func bringForward(_ sender: Any?) { arrange(.bringForward) }
    @objc func sendBackward(_ sender: Any?) { arrange(.sendBackward) }
    @objc func sendToBack(_ sender: Any?) { arrange(.sendToBack) }

    private func arrange(_ order: Arranging.Order) {
        guard let file = doc.scene?.file else { return }
        run(Arranging.arrange(order, selection.addresses, in: file))
    }

    /// A command's edit saved, and the selection on the entries where the command put them.
    private func run(_ result: Result<(Edit, [SceneFile.Address]), Placing.Refusal>) {
        guard !selection.isEmpty else { return }
        pause()
        switch result {
        case .failure(let refusal):
            tell(refusal.message)
        case .success(let (edit, next)):
            tell(nil)
            let before = doc.version, scope = selection.scope
            doc.perform(edit)
            if doc.version != before {
                selection = Selection(next, scope: scope)
                if let layout { selection.resolve(in: layout) }
                showSelection()
            }
        }
    }

    // MARK: inserting

    /// Insert ▸ a kind, from the menu bar or the inspector's pull-down: a new shape at the frame's centre, last in
    /// the file so it draws over everything, and selected. A picture is chosen first; cancelling inserts nothing.
    @objc func insertShape(_ sender: Any?) {
        guard let kind = (sender as? NSMenuItem)?.representedObject as? String, let drawing else { return }
        if let why = Inserting.refusal(kind, bindings: drawing.env.bindings) { return tell(why) }
        switch kind {
        case "picture":
            guard let scene = doc.fileURL, let window else { return }
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.png]
            panel.directoryURL = scene.deletingLastPathComponent()
            panel.prompt = "Insert"
            panel.beginSheetModal(for: window) { [weak self] response in
                guard response == .OK, let file = panel.url else { return }
                let pixels = NSImageRep(contentsOf: file).map { Double($0.pixelsWide) }
                self?.insert(kind, Inserting.Given(path: FieldValue.path(to: file, fromSceneAt: scene), pixels: pixels))
            }
        case "crop":
            insert(kind, Inserting.Given(crop: Inserting.firstCrop(drawing.env.bindings)))
        default:
            insert(kind, Inserting.Given())
        }
    }

    private func insert(_ kind: String, _ given: Inserting.Given) {
        guard let file = doc.scene?.file, let drawing,
              let (edit, address) = Inserting.edit(kind, in: file, width: drawing.env.width, height: drawing.env.height,
                                                   until: drawing.until, frames: drawing.frames, given: given) else { return }
        pause()
        tell(nil)
        let before = doc.version
        doc.perform(edit)
        guard doc.version != before else { return }
        // The new shape is selected at the top level, whatever group was entered.
        selection = Selection([address])
        if let layout { selection.resolve(in: layout) }
        showSelection()
    }

    // MARK: playing

    private func play() {
        guard drawing != nil, !playing, exporting == nil else { return }
        if !loop && playhead == timeline.last { go(to: 0) }
        clock = PlayClock(timeline: timeline, start: playhead, loop: loop)
        clockStart = CACurrentMediaTime()
        let timer = Timer(timeInterval: Self.tick, repeats: true) { [weak self] _ in self?.advance() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        updateTransport()
    }

    private func pause() {
        let wasPlaying = playing
        timer?.invalidate()
        timer = nil
        clock = nil
        updateTransport()
        // The inspector held still while the scene played: it catches up with where the playhead stopped.
        if wasPlaying { tellInspector(layout) }
    }

    /// One look at the clock while playing.
    private func advance() {
        guard let clock else { return }
        let (f, ended) = clock.frame(elapsed: CACurrentMediaTime() - clockStart)
        if f != playhead { go(to: f) }
        if ended { pause() }
    }

    // MARK: the Playback menu

    @objc func togglePlayback(_ sender: Any?) {
        playing ? pause() : play()
    }

    @objc func toggleLoop(_ sender: Any?) {
        loop.toggle()
        if let clock {
            // The clock restarts from here, under the new rule.
            self.clock = PlayClock(timeline: clock.timeline, start: playhead, loop: loop)
            clockStart = CACurrentMediaTime()
        }
        updateTransport()
    }

    @objc func stepBackward(_ sender: Any?) {
        if nudge(-1, 0, shift: false) { return }
        pause()
        go(to: timeline.step(playhead, by: -1))
    }

    @objc func stepForward(_ sender: Any?) {
        if nudge(1, 0, shift: false) { return }
        pause()
        go(to: timeline.step(playhead, by: 1))
    }
    @objc func goToStart(_ sender: Any?) { pause(); go(to: 0) }
    @objc func goToEnd(_ sender: Any?) { pause(); go(to: timeline.last) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(toggleInspector(_:)) {
            item.title = inspector.isHidden ? "Show Inspector" : "Hide Inspector"
            return true
        }
        if exporting != nil { return false }
        switch item.action {
        case #selector(togglePlayback(_:)):
            item.title = playing ? "Pause" : "Play"
        case #selector(toggleLoop(_:)):
            item.state = loop ? .on : .off
        case #selector(stepBackward(_:)), #selector(stepForward(_:)), #selector(goToStart(_:)), #selector(goToEnd(_:)):
            // While text is being typed, in the prompt or in a field of the inspector, the arrows, Home and End are
            // the text's: they move the insertion point, and neither step the playhead nor nudge the selection.
            if window?.firstResponder is NSText { return false }
        case #selector(insertShape(_:)):
            guard doc.failure == nil, doc.scene?.file != nil, let drawing, drawing is Scene else { return false }
            let kind = item.representedObject as? String ?? ""
            let why = Inserting.refusal(kind, bindings: drawing.env.bindings)
            item.toolTip = why ?? ShapeKinds.all.first { $0.name == kind }?.summary
            return why == nil
        case #selector(deleteSelection(_:)), #selector(duplicateSelection(_:)),
             #selector(bringToFront(_:)), #selector(bringForward(_:)), #selector(sendBackward(_:)), #selector(sendToBack(_:)):
            return doc.failure == nil && doc.scene?.file != nil && Arranging.entries(selection.addresses) != nil
        default:
            break
        }
        return drawing != nil
    }

    // MARK: exporting

    /// A save panel opened in the scene's own folder, which is where an export is first offered.
    private func savePanel() -> NSSavePanel {
        let panel = NSSavePanel()
        panel.directoryURL = doc.fileURL?.deletingLastPathComponent()
        return panel
    }

    /// The scene's name, for the names an export is offered under.
    private var sceneName: String { doc.fileURL?.deletingPathExtension().lastPathComponent ?? "Scene" }

    /// The whole scene as a ProRes 4444 movie with alpha.
    @objc func exportMovie(_ sender: Any?) {
        guard drawing != nil, let window else { return }
        pause()
        let panel = savePanel()
        panel.allowedContentTypes = [.quickTimeMovie]
        panel.nameFieldStringValue = "\(sceneName).mov"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.export(to: url, heading: "Exporting \(url.lastPathComponent)") { drawing, url, progress in
                try writeMovie(drawing, to: url, progress: progress)
            }
        }
    }

    /// Every frame of the scene as a PNG with alpha, in a new folder.
    @objc func exportFrames(_ sender: Any?) {
        guard drawing != nil, let window else { return }
        pause()
        let panel = savePanel()
        panel.nameFieldStringValue = "\(sceneName) frames"
        panel.message = "The frames are written into a folder of this name, one PNG each."
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.export(to: url, heading: "Exporting the frames to \(url.lastPathComponent)") { drawing, url, progress in
                try writeFrames(drawing, to: url, progress: progress)
            }
        }
    }

    /// The frame on screen as one PNG with alpha.
    @objc func exportFrame(_ sender: Any?) {
        guard let drawing, let window else { return }
        pause()
        let t = timeline.time(of: playhead)
        let panel = savePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(sceneName) \(playhead).png"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.drawQueue.async {
                let result = Result { try autoreleasepool { try drawing.writeFrame(at: t, to: url) } }
                DispatchQueue.main.async { [weak self] in
                    if case .failure(let error) = result { self?.alert("The frame was not exported.", error) }
                }
            }
        }
    }

    /// Runs `write` on the draw queue under a sheet with a bar and Cancel, for the drawing on screen now.
    private func export(to url: URL, heading: String, _ write: @escaping (Drawing, URL, @escaping WriteProgress) throws -> Void) {
        guard let drawing, let window, exporting == nil else { return }
        pause()
        let sheet = ExportSheet(heading: heading)
        exporting = sheet
        window.beginSheet(sheet)
        let flag = sheet.flag
        drawQueue.async { [weak self] in
            let result = Result {
                try autoreleasepool {
                    try write(drawing, url) { done, total in
                        DispatchQueue.main.async { sheet.progress(done: done, total: total) }
                        return !flag.stopped
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                window.endSheet(sheet)
                self.exporting = nil
                if case .failure(let error) = result, !(error is CancellationError) {
                    self.alert("\(url.lastPathComponent) was not exported.", error)
                }
            }
        }
    }

    private func alert(_ text: String, _ error: Error) {
        guard let window else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = text
        alert.informativeText = "\(error)"
        alert.beginSheetModal(for: window)
    }

    // MARK: the prompt

    /// On first use, the connection is chosen for the user: Claude Code if it is signed in, else the API if a key is
    /// set. With neither, the prompt area says to set one up.
    private func findConnection() {
        if Settings().connection != nil {
            connectionReady = true
            showPrompt()
            return
        }
        connectionReady = nil
        showPrompt()
        Task { [weak self] in
            let claude = await ClaudeCodeConnection.state()
            let choice = ConnectionChoice.choose(saved: Settings().connection, claudeReady: claude.isReady, apiKeySet: AnthropicKey.isSet)
            if let choice, Settings().connection == nil { Settings().connection = choice }
            self?.connectionReady = choice != nil
            self?.showPrompt()
        }
    }

    /// A connection chosen in the AI pane makes the prompt ready.
    private func connectionSettingsChanged() {
        let ready = Settings().connection != nil
        guard connectionReady != nil, ready != connectionReady else { return }
        connectionReady = ready
        showPrompt()
    }

    private func showPrompt() {
        prompt.show(doc.exchange, running: doc.isPrompting, ready: connectionReady, queued: queue.count)
        // The request ended: the next prompt that waited on it goes.
        if !doc.isPrompting, connectionReady == true, let next = queue.next() { sendPrompt(next) }
    }

    /// A prompt sent while a request runs waits its turn behind it.
    private func sendPrompt(_ text: String) {
        if doc.isPrompting {
            queue.add(text)
            showPrompt()
            return
        }
        prompt.unfold()
        doc.send(text, context: promptContext()) { [weak self] in self?.showPrompt() }
    }

    /// Stop ends the request, and the prompts that waited on it go back into the editor instead of being sent.
    private func stopPrompt() {
        if queue.count > 0 { prompt.draft = queue.returned(over: prompt.draft) }
        doc.stopPrompt()
    }

    /// What the canvas shows now: the playhead, the selection, and the frame there, drawn as `liven still` draws it
    /// (the frame the cache holds is that image).
    private func promptContext() -> PromptContext {
        guard let drawing else { return PromptContext(selection: selection.addresses.map(\.description)) }
        let t = timeline.time(of: playhead)
        let image = cache[playhead] ?? (try? drawing.image(at: t, panels: []))
        return PromptContext(time: t, selection: selection.addresses.map(\.description), frame: image.flatMap { PromptFrame.png($0) })
    }

    // MARK: the inspector

    /// The inspector is told what is selected, where everything stands at the playhead, and the document: on a
    /// reload, a click and a step of the playhead. While the scene plays it is not told, and holds still.
    private func tellInspector(_ layout: SceneLayout?) {
        guard !playing else { return }
        inspector.tell(selection: selection.addresses, layout: layout, document: doc)
    }

    /// A change made in the inspector: saved at once as one edit, as a gesture on the canvas is. One the engine
    /// refuses leaves its reason in the bar.
    private func perform(_ edit: Edit) {
        pause()
        tell(nil)
        let before = doc.version
        doc.perform(edit)
        // A change that was not saved leaves the drawing as it was: its frame goes back over any preview.
        if doc.version == before {
            canvas.image = cache[playhead] ?? canvas.image
            if cache[playhead] == nil { go(to: playhead) } else { showSelection() }
        }
    }

    /// A change the inspector is in the middle of, drawn at the playhead and not saved.
    private func preview(_ edit: Edit) {
        pause()
        guard let drawn = doc.preview(edit) else { return }
        let t = timeline.time(of: playhead)
        if let image = try? drawn.drawing.image(at: t, panels: []) { canvas.image = image }
        if let moved = (drawn.drawing as? Scene)?.layout(at: t) { show(selection, in: moved) }
    }

    /// View ▸ Hide Inspector and Show Inspector: for every window, and kept for the next launch. The other windows
    /// hear of it from the defaults.
    @objc func toggleInspector(_ sender: Any?) {
        let shown = inspector.isHidden
        Settings().inspectorShown = shown
        showInspector(shown)
    }

    /// The inspector shown or hidden. The window keeps its size, so the canvas takes or gives the width; only the
    /// least width a window can be moves with it.
    private func showInspector(_ shown: Bool) {
        inspector.isHidden = !shown
        inspectorWidth.constant = shown ? InspectorView.width : 0
        window?.contentMinSize = NSSize(width: Self.leastContent.width + inspectorWidth.constant, height: Self.leastContent.height)
    }

    // MARK: the window

    /// The document's own undo steps, one per saved change, for the Edit menu.
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { doc.undoer }

    func windowWillClose(_ notification: Notification) {
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
        pause()
        generation += 1
        cache.removeAll()
    }
}
