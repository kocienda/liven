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

import AppKit
import LivenAppCore
import LivenKit
import QuartzCore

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

    private var drawing: Drawing? { doc.scene?.drawing }
    private var playing: Bool { clock != nil }

    init(document doc: Document) {
        self.doc = doc
        var size = Self.contentSize(for: doc.scene?.drawing)
        size.height += TransportView.height
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: true)
        w.contentMinSize = NSSize(width: 480, height: 240)
        w.tabbingMode = .disallowed
        super.init(window: w)
        w.delegate = self

        let content = NSView()
        for v in [canvas, transport, message, errorBar] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        message.isSelectable = true
        message.alignment = .center
        message.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        message.textColor = .secondaryLabelColor
        NSLayoutConstraint.activate([
            canvas.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            canvas.topAnchor.constraint(equalTo: content.topAnchor),
            canvas.bottomAnchor.constraint(equalTo: transport.topAnchor),
            transport.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            transport.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            transport.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            transport.heightAnchor.constraint(equalToConstant: TransportView.height),
            message.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: canvas.centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualTo: canvas.widthAnchor, constant: -48),
            errorBar.leadingAnchor.constraint(equalTo: canvas.leadingAnchor),
            errorBar.trailingAnchor.constraint(equalTo: canvas.trailingAnchor),
            errorBar.topAnchor.constraint(equalTo: canvas.topAnchor),
        ])
        w.contentView = content
        w.center()

        transport.onPlay = { [weak self] in self?.togglePlayback(nil) }
        transport.onLoop = { [weak self] in self?.toggleLoop(nil) }
        transport.onScrub = { [weak self] f in
            self?.pause()
            self?.go(to: f)
        }
        install(frame: 0, playing: false)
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
            go(to: f)
            if play { self.play() }
        } else {
            timeline = Timeline(fps: 30, frames: 1)
            cache = FrameCache(limit: Self.cacheLimit, frames: 1)
            canvas.image = nil
            canvas.sceneSize = .zero
            updateTransport()
        }
        showFailure()
    }

    /// The file as it stands does not read: over a picture, the bar says why; with no picture, the window does.
    private func showFailure() {
        if drawing == nil {
            errorBar.message = nil
            say(doc.failure ?? "The scene did not open.")
        } else {
            errorBar.message = doc.failure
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
        timer?.invalidate()
        timer = nil
        clock = nil
        updateTransport()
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

    @objc func stepBackward(_ sender: Any?) { pause(); go(to: timeline.step(playhead, by: -1)) }
    @objc func stepForward(_ sender: Any?) { pause(); go(to: timeline.step(playhead, by: 1)) }
    @objc func goToStart(_ sender: Any?) { pause(); go(to: 0) }
    @objc func goToEnd(_ sender: Any?) { pause(); go(to: timeline.last) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if exporting != nil { return false }
        switch item.action {
        case #selector(togglePlayback(_:)):
            item.title = playing ? "Pause" : "Play"
        case #selector(toggleLoop(_:)):
            item.state = loop ? .on : .off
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

    // MARK: the window

    func windowWillClose(_ notification: Notification) {
        pause()
        generation += 1
        cache.removeAll()
    }
}
