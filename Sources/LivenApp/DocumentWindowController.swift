// A document's window: the canvas showing the scene over the timeline that plays it, or, for a file the engine
// refused, its words for why. When a file the scene is drawn from changes, the window takes the new drawing at the
// time it was showing, playing if it was; when the change does not read, the last picture stays under a toast saying why.
//
// Playback follows a clock (`PlayClock`): the frame shown is the one for the time since play was pressed. Frames are
// drawn off the main thread into a cache around the playhead bounded by bytes (`FrameCache`): the frame the screen
// asks for one at a time (`FrameScheduler`), and the frames ahead of the playhead several at once, one a core
// (`fillAhead`). A frame not ready in time is skipped rather than shown late. Scrubbing and stepping always end on
// the exact frame asked for. Where the scene has a narration's take, Play starts it at the playhead's time and the
// take's own clock drives the frames while it plays (`SoundClock`), so the picture cannot drift from the sound; a
// scrub pauses both, and Play starts both again from where it left them.
//
// An export draws on the queue the screen's frames are drawn on, so the window waits its turn behind it; it draws
// nothing ahead and plays nothing while the export's sheet is up.
//
// Down the window's left, the full height, is the sidebar: the assistant, where a sentence goes to the AI connection
// and the AI writes the scene, and the library, its second tab. The window redraws each change the AI makes as the
// watch sees it. View ▸ Hide Sidebar takes it away in every window; its edge drags its width, kept for every window.
//
// Along the window's right edge, the full height, is the inspector; the canvas and the timeline keep everything
// between the two. View ▸ Hide Inspector takes it away in every window and gives the canvas the width.
//
// The boundary between the canvas and the timeline drags, the canvas keeping `leastCanvas`; the height is kept for
// every window. The timeline opens collapsed, to its strip and ruler, which still play and scrub, unless Settings ▸
// Timeline says new windows open it expanded; the strip's disclosure button and View ▸ Expand Timeline show its rows
// in this window alone.
// While the scene is a still, one in which nothing has an act, the timeline is out of the window and the canvas has
// its room: there is nothing to play or scrub. It is back in the redraw that follows the edit giving the scene an act.

import AppKit
import AVFoundation
import LivenAppCore
import LivenKit
import os
import QuartzCore
import Underling
import UniformTypeIdentifiers

final class DocumentWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation {
    /// The most bytes of drawn frames one window keeps: about 120 frames of 1920 × 1080, four seconds at 30 fps.
    static let cacheLimit = 1 << 30
    /// How often a playing window looks at its clock: faster than any scene's rate, so no frame is late by a tick.
    static let tick: TimeInterval = 1.0 / 120

    private let doc: Document
    private let canvas = CanvasView()
    /// The Script, shown in the canvas's place while `scriptShown`.
    private let scriptPane = ScriptPane()
    /// The Storyboard, shown in the canvas's place while it is the editor up, offered only for a movie with shots.
    private let storyboardPane = StoryboardPane()
    /// The Audition, shown in the canvas's place while it is the editor up, offered for every movie.
    private let auditionPane = AuditionPane()
    /// The cast members on audition, kept under Application Support by `auditionStore` as each change is made, so the
    /// roster and its Before bytes outlast the window.
    private var audition: Audition
    private let auditionStore = AuditionStore()
    /// Set while the window closes having asked Keep or Discard, so it is not asked again.
    private var closingAsked = false
    /// The editor up in the middle of the window, which this window keeps and does not save: the Stage, or the Script,
    /// the Storyboard or the Audition in its place.
    private var editorUp: EditorHeader.Editor = .stage
    private var scriptShown: Bool { editorUp == .script }
    /// Whether the Storyboard is offered: a scene's window whose drawing is a movie with shots.
    private var storyboarded: Bool {
        StateChoice.storyboarded(isCastMember: doc.isCastMember, shots: drawing?.shots != nil)
    }
    /// The map between the Script's caret, the narration's words and the playhead, built from the committed script
    /// when first asked for and dropped whenever the script, the words or the drawing change.
    private var placeMap: ScriptPlace?
    /// Set while the playhead moves because the user put the Script's caret down, so the Script does not scroll away.
    private var placingFromCaret = false
    /// The marks the Script shows, set again only when they change: the word spoken at the playhead, and the heads of
    /// the chosen shot and of the shot whose added time the playhead is in.
    private var scriptMarks: (current: NSRange?, chosen: String?, gap: String?) = (nil, nil, nil)
    /// Whether the Script's heads are to be laid again, the script, the words or the drawing having changed.
    private var headsStale = true
    /// The Editor Header over the Stage and the Script, and its height: none in a cast member's window.
    private let editorHeader = EditorHeader()
    private var editorHeaderHeight: NSLayoutConstraint!
    private let timelineView = TimelineView()
    private let message = NSTextField(wrappingLabelWithString: "")
    private let toasts = ToastStackView()
    private let inspector = InspectorView()
    /// The sidebar down the left side, its assistant and its library.
    private let sidebar = SidebarView()
    private var prompt: AssistantView { sidebar.assistant }
    /// What `!`, `&` and `#` complete in the prompt, and what `#` reads, kept here: the sidebar holds them weakly.
    private var motionCompletion: MotionCompletion?
    private var castCompletion: CastCompletion?
    private var fontCompletion: FontCompletion?
    /// The script and the shots `#` offers, made again as either changes.
    private var scriptCompletion: ScriptCompletion?
    /// What `#` completes in the prompt: the cast, the script and the shots, made again as any of them changes.
    private var mentionCompletion: MentionCompletion?
    /// What `@` completes in the prompt: the files under the scene's folder, the folders of the files it refers to
    /// and the library, kept across changes so its last walk serves while the next is made.
    private var fileCompletion: UnderlingFileCompletion?
    private var libraryPanel: LibraryPanel { sidebar.library }
    private var shotsPanel: ShotsPanel { sidebar.shots }
    /// The shots selected in the Shots tab, by name, and the place of the shot the playhead is in.
    private var shotSelection = ShotSelection()
    private var currentShot: Int?
    /// The shot whose row the Score was last told to open.
    private var openShot: String?
    /// The sidebar's width: as dragged while it shows, none while it is hidden.
    private var sidebarWidth: NSLayoutConstraint!
    /// The width the sidebar shows at in this window: its share of the window it opened in, until its edge is dragged.
    private var sidebarKept: CGFloat = SidebarWidth.standard
    /// The inspector's width: `InspectorView.width` while it shows, none while it is hidden.
    private var inspectorWidth: NSLayoutConstraint!
    /// The timeline's height: as dragged while it shows its rows, the strip and the ruler while it is folded.
    private var timelineHeight: NSLayoutConstraint!
    /// The least the timeline is while it shows, and no height at all while the scene is a still.
    private var timelineLeast: NSLayoutConstraint!
    private var timelineGone: NSLayoutConstraint!
    /// The least a window's content can be beside the inspector.
    static let leastContent = NSSize(width: 480, height: 300)
    /// The least height the canvas keeps however tall the timeline is dragged.
    static let leastCanvas: CGFloat = 80
    /// Whether a connection is ready for the prompt; nil while that is being found out.
    private var connectionReady: Bool?
    /// The panel's sheet while it is up, kept so that it lives until it ends.
    private var aiSheet: AIConfigSheet?
    /// The prompts sent while a request ran, which go one by one as each request ends.
    private var queue = PromptQueue()
    private var defaultsObserver: NSObjectProtocol?
    /// Whether a change of the defaults touched a setting, and not only the prompt's draft kept at each keystroke.
    private let settingsWatch = SettingsWatch()
    /// The toolbar's delegate, which the toolbar does not keep.
    private var toolbarItems: DocumentToolbar?

    private var timeline = Timeline(fps: 30, frames: 1)
    private var cache = FrameCache<CGImage>(limit: cacheLimit, frames: 1)
    private var scheduler = FrameScheduler()
    /// View ▸ Onion Skin, for this window; and the frames it has drawn without the ground, for the playhead's ghosts.
    private var onionSkin = false
    private var onion: [Int: CGImage] = [:]
    /// The onion skin's count and step the ghosts were drawn for, so a change in Settings draws them again.
    private var onionDrawnFor = (count: Settings().onionCount, step: Settings().onionStep)
    /// The frame the screen is on, or is on its way to.
    private var playhead = 0
    private var loop = false
    /// Whether Play runs inside the chosen shot alone, and Loop repeats it.
    private var playShotOnly = false
    private var clock: PlayClock?
    private var clockStart: CFTimeInterval = 0
    /// The narration's take, playing with the scene, and the take's time when Play started it.
    private var sound: AVAudioPlayer?
    private var soundStart: Double?
    private var timer: Timer?
    /// The display's link while playing, on macOS 14 and later, where the timer is not used; whether its first
    /// refresh has set the clock; and half a refresh, which the clock is set back by.
    private var link: AnyObject?
    private var anchored = false
    private var phase: CFTimeInterval = 0
    /// Space, caught before the window has it: plays and pauses wherever the keyboard is, but in text.
    private var spaceMonitor: Any?
    /// Bumped whenever the drawing goes, so a draw still in flight for it lands nowhere.
    private var generation = 0
    /// A drawing that failed to draw a frame is drawn no further ahead.
    private var drawFailed = false
    /// The document's `version` of the drawing shown; another means a new drawing to take.
    private var shown = -1
    private let drawQueue = DispatchQueue(label: "com.kocienda.liven.draw", qos: .userInitiated)
    /// The frames ahead of the playhead are drawn here, several at once.
    private let fillQueue = DispatchQueue(label: "com.kocienda.liven.fill", qos: .userInitiated, attributes: .concurrent)
    /// The frames being drawn ahead now.
    private var filling: Set<Int> = []
    /// How many frames are drawn ahead at once: a performance core each.
    private static let fillers = max(1, Cores.performance)
    /// The sheet of the export under way, if one is.
    private var exporting: ExportSheet?
    /// The outline over a blank movie's window while files are dragged over it.
    private let dropTarget = DropTargetView()
    /// Files dropped or chosen while a request ran, imported when it ends.
    private var waitingImport: [URL] = []
    /// The report the last Export Shots… ended in, kept while it shows.
    private var shotsReport: NSWindow?
    /// What is selected on the canvas, by address; resolved again against every new drawing.
    private var selection = Selection()
    /// The words of the narration selected in a block or on the lane, kept beside the canvas's selection.
    private var words = WordSelection()
    /// The act or beat the timeline selected beside the things, if one is (`TimelinePicking`): dropped by any other
    /// click, and resolved again against every new drawing.
    private var part: TimelinePart?
    /// The bar a press on the timeline holds: the act, the bar as it was pressed, which of it was taken, the time
    /// under the press, and the times it snaps to (`TimelineSnapping`). A drag of it previews `pending`, saved when
    /// the mouse comes up.
    private var barDrag: (part: TimelinePart, bar: TimelineBar, handle: TimelineDragging.Handle, from: Double, targets: [Double], row: TimelineRow)?
    /// The ruler's marker a press holds: a beat or the end, its time when pressed, and the times it snaps to. A drag
    /// of it previews `pending` as a bar's does.
    private var markerDrag: (marker: TimelineRulerView.Marker, from: Double, targets: [Double])?
    /// The drag under way, from the press that started it.
    private var drag: Drag?
    /// The refusal a drag under way put in a toast, taken back if the drag goes on to somewhere it may land.
    private var dragRefusal: String?
    /// The path whose points are edited on the canvas, as it stands at the playhead, and its anchors selected; nil
    /// outside point editing (`PointEditing`).
    private var editing: PointEditing.Target?
    private var chosen = Set<PointEditing.Ref>()
    /// The path Insert ▸ Path is drawing, until a click on its first point, a double-click, Return or Escape ends it.
    private var pen: Pen?

    private enum Drag {
        /// A rectangle dragged out on empty canvas, from a point in scene pixels; with Shift it adds.
        case marquee(from: CGPoint, adds: Bool)
        /// The selection moved, from the point pressed, on the outline of the thing pressed: under a camera the
        /// pointer is read on the plane that thing's `at` moves in.
        case move(from: CGPoint, layout: SceneLayout, plane: SceneLayout.Outline?)
        /// A handle of the lone selected thing, on its outline as the press found it.
        case handle(Handle, outline: SceneLayout.Outline, layout: SceneLayout, keepsAspect: Bool)
        /// An anchor or a handle of the path in point editing, as the press found it.
        case points(PointEditing.Grip, target: PointEditing.Target, layout: SceneLayout)
        /// The point the pen just placed, whose handles a drag pulls.
        case pen
    }
    /// The edit the drag under way makes, drawn and not saved; saved when the mouse comes up.
    /// A preview of it is drawn off the main thread (`Document.previewLater`); with no drag under way none is wanted,
    /// so one still being drawn is not shown.
    private var pending: Edit? { didSet { if pending == nil { doc.cancelPreview() } } }
    /// The Stage's own answer to a gesture: the frame painted again with the selection set
    /// down where the gesture puts it, from what is kept of the drawing, before the gesture's edit has been read.
    /// One is painted at a time on a queue of its own and only the newest gesture waits. `gestures` counts them,
    /// so a preview read from an older gesture is not shown over a newer place; `liveEpoch` moves when the
    /// override is done with, so a paint still under way then is not shown; `liveNudge` is how far the arrows
    /// have moved the selection past the drawing shown.
    private let liveQueue = DispatchQueue(label: "com.kocienda.liven.live", qos: .userInteractive)
    private var gestures = 0
    private var liveEpoch = 0
    private var liveShown = false
    private var liveBusy = false
    private var liveNext: (work: () -> Void, id: OSSignpostID)?
    private var liveNudge = (dx: 0.0, dy: 0.0)
    private static let liveLog = OSLog(subsystem: "com.kocienda.liven", category: .pointsOfInterest)
    /// The arrows pressed while an edit settles, in pixels, which one nudge of their sum will move by once it lands.
    private var queuedNudge: (dx: Double, dy: Double)?
    /// Where the press was, in scene pixels, and whether the mouse has since gone far enough from it to be a drag:
    /// a click that wobbles a pixel moves nothing, and so snaps nothing.
    private var pressedAt = CGPoint.zero
    private var dragging = false
    /// How far the mouse goes from a press before it is a drag, in points.
    static let dragSlop = 3.0

    /// The drawing the window shows, its frames, cache, layout and picks: the document's newest once it is baked,
    /// and until then the one before it.
    private var installed: Drawing?
    private var drawing: Drawing? { installed }
    private var playing: Bool { clock != nil }

    init(document doc: Document) {
        self.doc = doc
        // The roster is read when the Audition is first shown or a member comes on (`rosterInHand`).
        audition = Audition(scene: URL(fileURLWithPath: "/"))
        // Every window, new or read from disk, opens at the size the last was left at, else the same layout,
        // whatever the scene's aspect.
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        let opening = WindowLayout.opening(screen: screen, sidebarShown: Settings().sidebarShown,
                                           inspectorShown: Settings().inspectorShown, inspector: InspectorView.width,
                                           least: Self.leastContent, kept: Settings().windowSize)
        sidebarKept = opening.sidebar
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: opening.content),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: true)
        w.contentMinSize = Self.leastContent
        w.tabbingMode = .disallowed
        super.init(window: w)
        w.delegate = self
        let items = DocumentToolbar(validate: { [weak self] in self?.validateMenuItem($0) ?? false })
        toolbarItems = items
        w.toolbar = items.make()
        if let toolbar = w.toolbar { items.offerNewShot(in: toolbar) }
        w.toolbarStyle = .unified

        let content = DropView()
        for v in [editorHeader, canvas, scriptPane, storyboardPane, auditionPane, timelineView, message, toasts, inspector, sidebar] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        // Every view that would refuse a file or type its path hands it to the window's one router; the outline over a
        // blank movie stands above them all and takes no event.
        content.fileDrop = fileDrop(on: .window)
        prompt.windowDrop = fileDrop(on: .transcript)
        libraryPanel.windowDrop = fileDrop(on: .cast)
        libraryPanel.blank = { [weak self] in self?.blank ?? false }
        scriptPane.script.textView.fileDrop = fileDrop(on: .script)
        auditionPane.fileDrop = auditionDrop()
        dropTarget.frame = content.bounds
        dropTarget.autoresizingMask = [.width, .height]
        content.addSubview(dropTarget)
        message.isSelectable = true
        message.alignment = .center
        message.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        message.textColor = .secondaryLabelColor
        inspectorWidth = inspector.widthAnchor.constraint(equalToConstant: InspectorView.width)
        NotificationCenter.default.addObserver(self, selector: #selector(scrollerStyleChanged(_:)),
                                               name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
        sidebarWidth = sidebar.widthAnchor.constraint(equalToConstant: sidebarKept)
        // Below the window's own size: a window too short for it gives the timeline less, never the canvas.
        timelineView.folded = !Settings().timelineExpanded
        timelineHeight = timelineView.heightAnchor.constraint(equalToConstant: timelineShownHeight(Settings()))
        timelineHeight.priority = NSLayoutConstraint.Priority(490)
        timelineLeast = timelineView.heightAnchor.constraint(greaterThanOrEqualToConstant: CGFloat(TimelineHeights.folded))
        timelineGone = timelineView.heightAnchor.constraint(equalToConstant: 0)
        editorHeaderHeight = editorHeader.heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            inspector.topAnchor.constraint(equalTo: content.topAnchor),
            inspector.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            inspector.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            inspectorWidth,
            sidebar.topAnchor.constraint(equalTo: content.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            sidebar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sidebarWidth,
            editorHeader.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            editorHeader.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            editorHeader.topAnchor.constraint(equalTo: content.topAnchor),
            editorHeaderHeight,
            canvas.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            canvas.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            canvas.topAnchor.constraint(equalTo: editorHeader.bottomAnchor),
            canvas.bottomAnchor.constraint(equalTo: timelineView.topAnchor),
            canvas.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.leastCanvas),
            scriptPane.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            scriptPane.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            scriptPane.topAnchor.constraint(equalTo: editorHeader.bottomAnchor),
            scriptPane.bottomAnchor.constraint(equalTo: timelineView.topAnchor),
            storyboardPane.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            storyboardPane.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            storyboardPane.topAnchor.constraint(equalTo: editorHeader.bottomAnchor),
            storyboardPane.bottomAnchor.constraint(equalTo: timelineView.topAnchor),
            auditionPane.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            auditionPane.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            auditionPane.topAnchor.constraint(equalTo: editorHeader.bottomAnchor),
            auditionPane.bottomAnchor.constraint(equalTo: timelineView.topAnchor),
            timelineView.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            timelineView.trailingAnchor.constraint(equalTo: inspector.leadingAnchor),
            timelineView.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            timelineLeast,
            timelineHeight,
            message.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: canvas.centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualTo: canvas.widthAnchor, constant: -48),
            // The toasts stand in the editor area's top trailing corner, under the Editor Header, over whichever
            // editor is up.
            toasts.leadingAnchor.constraint(equalTo: canvas.leadingAnchor),
            toasts.trailingAnchor.constraint(equalTo: canvas.trailingAnchor),
            toasts.topAnchor.constraint(equalTo: canvas.topAnchor),
            toasts.bottomAnchor.constraint(equalTo: canvas.bottomAnchor),
        ])
        w.contentView = content
        w.initialFirstResponder = canvas
        scriptPane.isHidden = true
        storyboardPane.isHidden = true
        auditionPane.isHidden = true
        auditionPane.onKeep = { [weak self] file in self?.keep([file]) }
        auditionPane.onDiscard = { [weak self] file in self?.discard([file]) }
        auditionPane.onKeepAll = { [weak self] in self.map { $0.keep($0.audition.changed.map(\.file)) } }
        auditionPane.onDiscardAll = { [weak self] in self.map { $0.discard($0.audition.changed.map(\.file)) } }
        auditionPane.onTakeOff = { [weak self] file in self?.takeOff(file) }
        auditionPane.onLookingChanged = { [weak self] in
            guard let self, self.editorUp == .audition else { return }
            self.tellInspector(self.layout)
        }
        auditionPane.onEdit = { [weak self] member in
            // A built-in with no copy yet is opened as the built-in, which stands alone.
            let file = member.disk == nil ? member.builtIn ?? member.file : member.file
            let scene = member.part == .scene || member.builtIn != nil ? self?.doc.sceneURL : nil
            (NSApp.delegate as? AppDelegate)?.openCastMember(file, in: CastMemberDocument.Setting(scene: scene))
        }
        // A board clicked selects its shot as a row of the Shots tab does; double-clicked, it opens the Stage there.
        storyboardPane.onSelect = { [weak self] name in self?.select(shots: [name]) }
        storyboardPane.onOpen = { [weak self] name in
            self?.select(shots: [name])
            self?.show(editor: .stage)
        }
        // A board's pin set or taken out on its bar writes the shot's `board`; a scrub shows the window's own frames.
        storyboardPane.onPin = { [weak self] name, pin in self?.setBoard(pin, of: name) }
        storyboardPane.onUnpin = { [weak self] name in self?.setBoard(nil, of: name) }
        storyboardPane.cached = { [weak self] f in self?.cache[f] }
        // A board's note typed in place, a click between two words of its caption, a board dropped elsewhere among
        // them and Space each go through the Shots tab's own edits and Play Shot Only's range.
        storyboardPane.onNote = { [weak self] name, note in self?.edit(shot: name, .note(note)) }
        storyboardPane.onSplit = { [weak self] name, word in self?.splitShot(name, beforeWord: word) }
        storyboardPane.onNewSilent = { [weak self] name in self?.addShot(after: name) }
        storyboardPane.onMove = { [weak self] name, place in
            guard let self else { return }
            self.doc.whenSettled { [weak self] in
                guard let self, let file = self.doc.scene?.file else { return }
                self.perform(shots: ShotsEditing.move(name, to: place, in: file))
            }
        }
        storyboardPane.onSpace = { [weak self] in self?.playShotOnce() }
        storyboardPane.onPlay = { [weak self] name in self?.playBoard(name) }
        // A seek on a board's track stops a play, as a drag on the Score's ruler does: a play left running would
        // carry the playhead straight back to its own clock's frame.
        storyboardPane.onSeek = { [weak self] f in
            self?.pause()
            self?.go(to: f)
        }
        scriptPane.onCommit = { [weak self] text in self?.commitScript(text) ?? false }
        scriptPane.onStart = { [weak self] in self?.startScript() }
        scriptPane.onPlace = { [weak self] caret in self?.caretPlaced(caret) }
        scriptPane.mentionOf = { [weak self] range in self?.scriptMention(of: range) }
        scriptPane.onHeadEdit = { [weak self] shot, change in self?.commitScript(); self?.edit(shot: shot, change) }
        scriptPane.onHeadSelect = { [weak self] shot in self?.commitScript(); self?.select(shots: [shot]) }
        scriptPane.onHeadDrop = { [weak self] shot, character in self?.commitScript(); self?.cue(shot: shot, atCharacter: character) }
        scriptPane.onHeadKey = { [weak self] shot, key in self?.commitScript(); self?.headKey(shot, key) }
        scriptPane.onMakePending = { [weak self] pending in self?.make(pending: [pending], name: ScriptShotComments.makeTitle) }
        scriptPane.dropChange = { [weak self] shot, character in
            guard let self, let file = self.doc.scene?.file, let place = self.scriptPlace else { return [] }
            return ScriptHeads.change(dropping: shot, atCharacter: character, place: place, in: file)
        }
        scriptPane.script.contextMenu = { [weak self] character in self?.scriptMenu(at: character) }
        scriptPane.annotationProblems = { [weak self] text in
            guard let self, !self.doc.isCastMember else { return [] }
            let cast = ScriptAnnotating.problems(in: text, cast: CastList.read(scene: self.doc.sceneURL, library: Settings().library,
                                                                              styles: Settings().stylesFolder))
            guard let file = self.doc.scene?.file else { return cast }
            return cast + ScriptShotComments.problems(in: text, file: file)
        }
        showInspector(Settings().inspectorShown)
        showSidebar(Settings())
        showTimeline(Settings())
        w.center()

        timelineView.onPlay = { [weak self] in self?.togglePlayback(nil) }
        editorHeader.onEditor = { [weak self] editor in self?.show(editor: editor) }
        editorHeader.onBand = { [weak self] in self?.openStates() }
        // The Script's face and size are the app's: every window hears the change from the defaults.
        editorHeader.onScriptText = { Settings().scriptText = $0 }
        // The Stage's zoom: chosen in the header, by the View menu or a pinch, and shown in the header.
        editorHeader.onZoom = { [weak self] zoom in self?.canvas.zoom(to: zoom) }
        canvas.onZoom = { [weak self] zoom, percent in self?.editorHeader.zoom = (zoom, percent) }
        scriptTextChanged()
        inspector.states.onChoose = { [weak self] state in self?.chooseState(state) }
        inspector.states.onCommand = { [weak self] command in self?.stateCommand(command) }
        inspector.states.onRename = { [weak self] old, new in self?.renameState(old, to: new) }
        inspector.markers.onChoose = { [weak self] name in self?.chooseMarker(name) }
        inspector.markers.onRename = { [weak self] old, new in self?.renameBeat(old, to: new) }
        inspector.markers.onDelete = { [weak self] name in
            // Straight to the marker's removal: never through Delete, which in point editing takes the points.
            guard let self, !self.refusedInState(.delete) else { return }
            self.part = .beat(name)
            self.remove(part: .beat(name))
        }
        inspector.markers.onAdd = { [weak self] in self?.addBeatAtPlayhead(nil) }
        timelineView.onGoChosen = { [weak self] k in
            guard let self, let file = self.doc.scene?.file else { return }
            self.chooseState(StateChoice.chosen(byGo: k, in: file))
        }
        timelineView.onFold = { [weak self] in self?.toggleTimeline(nil) }
        // The buttons either side of Play move the playhead always: unlike the arrow keys, they never nudge the
        // selection.
        timelineView.onTransport = { [weak self] button in
            guard let self else { return }
            switch button {
            case .start: self.goToStart(nil)
            case .end: self.goToEnd(nil)
            case .back, .forward:
                self.pause()
                self.go(to: self.timeline.step(self.playhead, by: button == .back ? -1 : 1))
            }
        }
        // Space plays and pauses, as in every player. The Playback menu names it, but a plain key in a menu is
        // not dependably reached, so the window's own Space is caught here first. In text, the prompt or a field,
        // it is a space. On the Storyboard's boards it plays the selected board's shot alone.
        spaceMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window, event.keyCode == 49,
                  event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
                  !(self.window?.firstResponder is NSText), self.window?.attachedSheet == nil,
                  self.exporting == nil, !self.isStill, self.drawing != nil else { return event }
            if self.window?.firstResponder === self.storyboardPane, self.editorUp == .storyboard {
                self.playShotOnce()
            } else {
                self.togglePlayback(nil)
            }
            return nil
        }
        timelineView.onLoop = { [weak self] in self?.toggleLoop(nil) }
        timelineView.onScrub = { [weak self] f in
            self?.pause()
            self?.go(to: f)
        }
        timelineView.onHeight = { [weak self] h, ended in self?.dragTimeline(to: h, ended: ended) }
        timelineView.onFoldedHeight = { [weak self] _ in self?.foldedHeightChanged() }
        sidebar.onTab = { [weak self] tab in self?.choose(tab) }
        sidebar.onWidth = { [weak self] w, ended in self?.dragSidebar(to: w, ended: ended) }
        sidebar.castMember = doc.isCastMember
        shotsPanel.onSelect = { [weak self] names in self?.select(shots: names) }
        shotsPanel.onPlayShotOnly = { [weak self] in self?.togglePlayShotOnly(nil) }
        // Each of the list's commands reads the files as they stand, so typing that waits is committed first.
        shotsPanel.onEdit = { [weak self] shot, change in self?.commitScript(); self?.edit(shot: shot, change) }
        shotsPanel.onAdd = { [weak self] in self?.commitScript(); self?.addShot() }
        shotsPanel.onRemove = { [weak self] in self?.commitScript(); self?.removeShots() }
        shotsPanel.onSplit = { [weak self] in self?.commitScript(); self?.splitShot() }
        shotsPanel.onMove = { [weak self] by in self?.commitScript(); self?.moveShots(by: by) }
        shotsPanel.onMake = { [weak self] in self?.makeShotsForScript(nil) }
        timelineView.onRow = { [weak self] row, shift in
            guard let self else { return }
            // A shot's row chooses its shot, as its row of the Shots tab does.
            if row.shot != nil { return self.select(shots: [row.name]) }
            if let refusal = TimelinePicking.locked(row) {
                self.tell(.refusal(refusal.message))
                return
            }
            // A pile's window is no thing on the canvas: its name selects its bar.
            if self.pile != nil, let bar = row.bars.first { return self.picked { _, p in p = .of(bar, on: row) } }
            self.picked { s, p in TimelinePicking.row(row, shift: shift, selection: &s, part: &p) }
        }
        timelineView.onFlag = { [weak self] row, key in self?.flag(key, of: row) }
        timelineView.onReorder = { [weak self] row, place in self?.reorder(row, to: place) }
        timelineView.onBar = { [weak self] bar, row, handle, t in self?.pressedBar(bar, on: row, handle: handle, at: t) }
        timelineView.onClock = { [weak self] row, t in self?.pressedClock(on: row, at: t) }
        timelineView.onBarDrag = { [weak self] t, keys, ended in self?.draggedBar(to: t, snaps: !keys.contains(.command), ended: ended) }
        timelineView.onMarker = { [weak self] marker in self?.pressedMarker(marker) }
        timelineView.onMarkerDrag = { [weak self] marker, delta, keys, ended in
            self?.draggedMarker(by: delta, snaps: !keys.contains(.command), ended: ended)
        }
        timelineView.onAddBeat = { [weak self] t in self?.addBeat(at: t) }
        timelineView.onRulerMenu = { [weak self] t in self?.rulerMenu(at: t) }
        timelineView.onRenamed = { [weak self] marker, new in
            switch marker {
            case .beat(let old): self?.renameBeat(old, to: new)
            case .still(let old): self?.renameStill(old, to: new)
            case .end, .go, .shot, .poster: break
            }
        }
        timelineView.onRenameRow = { [weak self] address in self?.startRenaming(address) }
        timelineView.onRowRenamed = { [weak self] address, name in
            self?.window?.makeFirstResponder(self?.canvas)
            if let name { self?.rename(address, to: name) }
        }
        timelineView.onEmpty = { [weak self] in self?.picked { s, p in TimelinePicking.empty(selection: &s, part: &p) } }
        canvas.onDown = { [weak self] p, clicks, keys in self?.pressed(at: p, clicks: clicks, keys: keys) }
        canvas.onDrag = { [weak self] p, keys in self?.dragged(to: p, keys: keys) }
        canvas.onUp = { [weak self] p in self?.released(at: p) }
        canvas.onEscape = { [weak self] in self?.escape() }
        canvas.onReturn = { [weak self] in self?.returned() }
        canvas.onArrow = { [weak self] dx, dy, shift in self?.nudge(dx, dy, shift: shift) ?? false }
        canvas.onDelete = { [weak self] in self?.deleteSelection(nil) }
        // An inspector field's edit is committed after any edit settling ahead of it, onto the file that one leaves.
        inspector.onEdit = { [weak self] edit in self?.doc.whenSettled { self?.perform(edit) } }
        inspector.onEditCopying = { [weak self] edit, copy in self?.doc.whenSettled { self?.perform(edit, copying: copy) } }
        inspector.onRename = { [weak self] address, name in self?.rename(address, to: name) }
        libraryPanel.onNotice = { [weak self] message in self?.tell(message) }
        libraryPanel.onInsert = { [weak self] castMember in self?.insertCastMember(castMember, at: nil) }
        libraryPanel.onInsertPicture = { [weak self] image in self?.insertPicture(image, at: nil) }
        libraryPanel.onInsertFont = { [weak self] font in self?.insertFont(font, at: nil, insert: true) }
        libraryPanel.onRename = { [weak self] rename in self?.doc.rename(picture: rename) }
        libraryPanel.onEdit = { [weak self] castMember, own in
            // The scene's own cast member is drawn in this scene, with its first use of it; Shared's stands alone.
            let scene = own ? self?.doc.sceneURL : nil
            (NSApp.delegate as? AppDelegate)?.openCastMember(castMember, in: CastMemberDocument.Setting(scene: scene))
        }
        libraryPanel.onAudition = { [weak self] members in self?.comeOn(members) }
        inspector.onPreview = { [weak self] edit in self?.preview(edit) }
        inspector.onGoTo = { [weak self] time in
            guard let self else { return }
            self.pause()
            self.go(to: self.timeline.frame(at: time))
        }
        prompt.onSend = { [weak self] text, attachments in self?.sendPrompt(text, attachments: attachments) }
        prompt.narration = { [weak self] in self?.doc.narrationBlock }
        prompt.onCorrect = { [weak self] edit in self?.doc.correct(edit) ?? false }
        prompt.onPickWord = { [weak self] i in self?.pressWord(i, shift: false) }
        prompt.onReachWord = { [weak self] i in self?.reachWord(i) }
        timelineView.onWordPress = { [weak self] i, shift in
            guard let self else { return }
            if let i { self.pressWord(i, shift: shift) } else if !shift { self.words.clear(); self.showWords() }
        }
        timelineView.onWordDrag = { [weak self] i in self?.reachWord(i) }
        prompt.onStop = { [weak self] in self?.stopPrompt() }
        prompt.onOpenSettings = { SettingsWindowController.shared.show(pane: .ai) }
        prompt.onConfigure = { [weak self] in self?.configureAI() }
        // An answer to a request to run a call, given on its row in the reply.
        prompt.transcriptView.onChoose = { [weak self] tool, choice in self?.doc.choose(choice, for: tool) }
        doc.onProposal = { [weak self] id, choice, proposal in self?.chose(id, choice, of: proposal) }
        doc.onNextStep = { [weak self] id in
            switch id {
            case Importing.openScript: self?.show(editor: .script)
            case Importing.setUpAI: SettingsWindowController.shared.show(pane: .ai)
            default: break
            }
        }
        if let url = doc.sceneURL {
            prompt.history = Settings().promptHistory(for: url)
            prompt.draft = Settings().promptDraft(for: url)
        }
        prompt.onDraft = { [weak self] text in
            if let url = self?.doc.sceneURL { Settings().setPromptDraft(text, for: url) }
        }
        prompt.onHistory = { [weak self] history in
            if let url = self?.doc.sceneURL { Settings().setPromptHistory(history, for: url) }
        }
        // A picture pasted on the prompt with no file behind it is kept beside the scene's transcript, for its link.
        prompt.onKeepPicture = { [weak self] data in
            guard let scene = self?.doc.sceneURL else { return nil }
            return try? TranscriptStore().keepPasted(data, for: scene)
        }
        prompt.onOpenLink = { [weak self] url in self?.openLink(url) }
        prompt.onWhatNext = { [weak self] in self?.whatNext(nil) }
        prompt.statusBar.contextHelp = Compacting.help
        prompt.statusBar.onContextClick = { [weak self] in self?.compactConversation(nil) }
        // A right-click on CONTEXT offers the same command as Edit's, enabled as it is there.
        prompt.statusBar.contextMenu = { [weak self] in
            let menu = NSMenu()
            let item = NSMenuItem(title: Compacting.title, action: #selector(DocumentWindowController.compactConversation(_:)), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
            return menu
        }
        // A sent prompt's mentions are chips by the entry's own rule, its links blanked so a `#` in a path is none;
        // a click goes to what each names as the script and the shots stand then.
        prompt.transcriptView.mentionChips = { [weak self] text in
            guard let completion = self?.mentionCompletion else { return [] }
            return UnderlingMentions.chips(in: PromptLinks.blanked(text), providers: [completion])
        }
        prompt.transcriptView.onOpenMention = { [weak self] written in self?.openMention(written) }
        defaultsObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard self?.settingsWatch.changed() == true else { return }
                self?.connectionSettingsChanged()
                self?.showInspector(Settings().inspectorShown)
                self?.showSidebar(Settings())
                self?.libraryPanel.settingsChanged()
                self?.prompt.settingsChanged()
                self?.showMotionCompletion()
                self?.showChip()
                self?.showTimeline(Settings())
                self?.onionSettingsChanged()
                self?.scriptTextChanged()
            }
        }
        // A scene whose simulation is still being worked out opens on the bake's progress, and its drawing is taken
        // when the bake is in.
        if let first = doc.scene?.drawing, Baking.shouldInstall(first) { installed = first }
        install(frame: 0, playing: false)
        findConnection()
        showSubtitle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: the drawing

    /// The document read its files again: take the new drawing if there is one and its simulation is worked out, at
    /// the time this one was showing, and show or clear its toasts. One still baking leaves the window as it is, with
    /// the bake's progress in a toast; it is taken when the bake is in, and plays then if Play was pressed meanwhile.
    func documentReloaded() {
        placeMap = nil
        blankRead = nil
        headsStale = true
        scriptPane.show(doc.scriptCommitted)
        showScriptCompletion()
        prompt.narrationChanged()
        words.resolve(count: doc.narrationBlock?.narration?.words.count ?? 0)
        showWords()
        if doc.version != shown, let new = doc.scene?.drawing, Baking.shouldInstall(new) {
            let newTimeline = Timeline(fps: new.env.fps, frames: new.frames)
            let (f, wasPlaying) = Reload.playhead(frame: playhead, playing: playing, from: timeline,
                                                  to: newTimeline)
            // A save keeps the playhead's time, and the Script stays where it was scrolled.
            let reveal = Reload.revealsScript(from: drawing == nil ? nil : timeline.time(of: playhead),
                                              to: newTimeline.time(of: f), fps: new.env.fps)
            installed = new
            install(frame: f, playing: wasPlaying || doc.takePlayWait(), reveal: reveal)
        } else {
            showFailure()
            tellInspector(layout)
            tellLibrary()
            showShots()
            // A file that does not read keeps the last drawing's timeline, grayed, under a toast saying why.
            timelineView.grayed = doc.failure != nil
        }
    }

    /// Shows the document's drawing at frame `f`, playing or not; or, when it has never opened, the reason. The
    /// Script is scrolled to the playhead's word only where `reveal` says.
    private func install(frame f: Int, playing play: Bool, reveal: Bool = true) {
        placeMap = nil
        headsStale = true
        pause()
        generation += 1
        scheduler.reset()
        filling.removeAll()
        drawFailed = false
        // The drawing an override stood over is replaced: what the arrows still owe is what waits its turn.
        liveEpoch += 1
        liveShown = false
        liveNudge = queuedNudge ?? (0, 0)
        onion.removeAll()
        canvas.onion = nil
        stateDrawn = nil
        // A window with nothing to show while its first drawing bakes has not shown that drawing yet.
        if installed != nil || doc.scene == nil { shown = doc.version }
        showTimelineParts(of: drawing, file: doc.scene?.file)
        timelineView.endMarker = doc.isCastMember ? false : doc.scene?.file.map { TimelineBeats.endDrags(in: $0) } ?? false
        timelineView.note = drawing.flatMap { _ in TimelineParts.note(writable: doc.scene?.file != nil) }
        timelineView.grayed = doc.failure != nil
        showStillness()
        showState()
        tellLibrary()
        showShots()
        showMotionCompletion()
        if let drawing {
            timeline = Timeline(fps: drawing.env.fps, frames: drawing.frames)
            // One picture a quiet span: the frames that share a key share the picture drawn for it.
            cache = FrameCache(limit: Self.cacheLimit, frames: timeline.frames, keys: drawing.frameKeys)
            canvas.sceneSize = CGSize(width: drawing.env.width, height: drawing.env.height)
            message.isHidden = true
            if let layout { selection.resolve(in: layout) } else { selection = Selection() }
            if let pile {
                part = PileTimeline.resolved(part, schedule: pile)
            } else {
                part = isStill ? nil : part?.resolved(rows: timelineView.sceneRows, beats: timelineView.beats, stills: timelineView.stills,
                                                      goes: timelineView.goes, poster: timelineView.poster, selection: selection)
            }
            go(to: f, reveal: reveal)
            if play { self.play() }
        } else {
            timeline = Timeline(fps: 30, frames: 1)
            cache = FrameCache(limit: Self.cacheLimit, frames: 1)
            canvas.image = nil
            canvas.sceneSize = .zero
            part = nil
            updateTransport()
            tellInspector(nil)
            timelineView.show(selected: [], part: nil)
        }
        showFailure()
    }

    /// The timeline's rows, markers and stills for a drawing: a scene's things, beats and stills from its schedule; a
    /// pile's windows and its `snap`, `until` and fade's end from its times (`PileTimeline`).
    private func showTimelineParts(of drawing: Drawing?, file: SceneFile?) {
        timelineView.poster = (drawing as? Scene)?.poster
        if let scene = drawing as? Scene {
            // A movie's shots are the rows in no group, its markers their own kind, and its words at the
            // video's times.
            let shots = scene.shots
            let map = TakeMap(shots)
            timelineView.graphs = { [weak scene] row in TimelineGraphs.graphs(of: row, in: scene) }
            timelineView.sceneRows = TimelineRows.make(scene.schedule, file: file, shots: shots)
            timelineView.beats = TimelineShots.beats(scene.schedule.beats, without: shots)
            timelineView.shots = TimelineShots.stretches(of: shots)
            timelineView.scenes = TimelineShots.scenes(of: shots)
            timelineView.stills = scene.schedule.stills
            timelineView.goes = scene.schedule.goes
            timelineView.faceGoes = Set(scene.schedule.goes.map(\.index).filter { k in file.map { Goes.state(of: k, in: $0) == nil } ?? false })
            timelineView.takeMap = map
            timelineView.narration = doc.sceneURL.flatMap { NarrationLane.read(scene: $0, file: file, map: map) }
        } else if let pile = drawing?.pileSchedule {
            timelineView.graphs = { _ in [] }
            timelineView.sceneRows = PileTimeline.rows(pile)
            timelineView.beats = PileTimeline.markers(pile)
            timelineView.shots = []
            timelineView.stills = []
            timelineView.goes = []
            timelineView.takeMap = TakeMap(nil)
            timelineView.narration = nil
        } else {
            timelineView.graphs = { _ in [] }
            timelineView.sceneRows = []
            timelineView.beats = []
            timelineView.shots = []
            timelineView.stills = []
            timelineView.goes = []
            timelineView.takeMap = TakeMap(nil)
            timelineView.narration = nil
        }
    }

    // MARK: the words

    /// A word pressed in a block or on the lane: it alone selected, or with Shift the selection reached to it; and
    /// without Shift the playhead put on its start.
    private func pressWord(_ i: Int, shift: Bool) {
        words.press(i, shift: shift)
        showWords()
        guard !shift, let narration = doc.narrationBlock?.narration,
              let f = WordSelection.playhead(onWord: i, of: narration, in: timeline, map: TakeMap(drawing?.shots)), drawing != nil else { return }
        pause()
        go(to: f)
    }

    /// A drag or Shift-click reached word `i`.
    private func reachWord(_ i: Int) {
        words.drag(to: i)
        showWords()
    }

    /// The words selected, outlined in every block and on the lane.
    private func showWords() {
        prompt.wordsSelected = words.range
        timelineView.wordsSelected = words.range
    }

    /// The times of the pile on screen; nil for a scene of shapes and acts.
    private var pile: PileSchedule? { drawing?.pileSchedule }

    /// Whether the scene on screen is a still: nothing in it has an act.
    private var isStill: Bool { drawing?.isStill ?? false }

    /// The library panel is told whose `props/` are "This Scene" and which style its cast members are pictured in.
    private func tellLibrary() {
        // A cast member's window has no scene of its own: the panel lists the library alone.
        libraryPanel.show(scene: doc.isCastMember ? nil : doc.sceneURL, style: doc.isCastMember ? nil : doc.scene?.file.map { Styling.current(in: $0, drawing: drawing) })
    }

    /// The Shots tab is given the scene's shots as the drawing has them, with the selection resolved against
    /// them. A file that does not read keeps the last rows, grayed, as the Score keeps its rows.
    private func showShots() {
        guard !doc.isCastMember else { return }
        let shots = drawing?.shots
        shotSelection.resolve(in: shots)
        currentShot = shots.map { $0.shot(at: timeline.time(of: playhead)) }
        let wanting = drawing?.env.narration?.wanting ?? []
        shotsPanel.show(rows: shots.map { ShotRows.rows(of: $0, wanting: wanting) } ?? [],
                            scenes: shots.map(ShotRows.scenes(of:)) ?? [], chosen: shotSelection.names, current: currentShot,
                            grayed: doc.failure != nil)
        shotsPanel.show(playShotOnly: playShotOnly, enabled: chosenShot != nil)
        showChosenShot()
        showScriptPlace(reveal: nil)
        storyboardPane.show(drawing: shots == nil ? nil : drawing)
        storyboardPane.show(selected: shotSelection.names)
        storyboardPane.show(playhead: timeline.time(of: playhead), current: currentShot)
    }

    /// The one shot chosen, as the drawing has it.
    private var chosenShot: Shots.Shot? {
        guard let name = shotSelection.chosen else { return nil }
        return drawing?.shots?.shots.first { $0.name == name }
    }

    /// The frames Play runs inside: a stretch's while Play This Stretch plays it, the chosen shot's while Play Shot
    /// Only is on, else the whole scene's.
    private var playRange: ClosedRange<Int>? {
        if let stretchOnce { return stretchOnce }
        guard playShotOnly || shotOnce, let shot = chosenShot, let drawing, let i = drawing.shots?.shots.firstIndex(where: { $0.name == shot.name }) else { return nil }
        return ShotFrames.range(of: i, in: drawing, timeline: timeline)
    }

    /// Space on the Storyboard: the selected board's shot played alone, in Play Shot Only's range, until the play
    /// stops; Space again stops it.
    private var shotOnce = false

    /// The Script's Play This Stretch: the frames of the words it played, held until the play stops.
    private var stretchOnce: ClosedRange<Int>?

    private func playShotOnce() {
        if playing { return pause() }
        guard chosenShot != nil else { return tell(.guide("Select a board to play its shot")) }
        if pen == nil { toasts.withdraw(.guide) }
        shotOnce = true
        play()
        if !playing { shotOnce = false }
    }

    /// A board's play button: its shot played alone as Space plays it, from where the playhead stands in it, or from
    /// its start; pressed while the playhead plays through that shot, the play pauses.
    private func playBoard(_ name: String) {
        let now = currentShot.flatMap { k in drawing?.shots?.shots.indices.contains(k) == true ? drawing?.shots?.shots[k].name : nil }
        if playing, now == name { return pause() }
        if shotSelection.names != [name] { select(shots: [name]) } else { pause() }
        playShotOnce()
    }

    /// A board's shot split before word `word` of its caption, the new shot selected.
    private func splitShot(_ name: String, beforeWord word: Int) {
        guard doc.settled({ [weak self] in self?.splitShot(name, beforeWord: word) }) else { return }
        guard let file = doc.scene?.file, let shot = drawing?.shots?.shots.first(where: { $0.name == name }),
              let spoken = drawing?.storyboard?.boards.first(where: { $0.name == name })?.words, spoken.indices.contains(word) else { return }
        let lane = timelineView.narration
        let at = ShotsEditing.word(at: spoken[word].start, in: shot, lane: lane)
        guard let lane, case .success(let index) = at else { return perform(shots: at.map { _ in Edit("Split Shot") { _ in } }) }
        let split = ShotsEditing.split(name, atWord: index, lane: lane, start: shot.start, in: file)
        perform(shots: split.map(\.edit)) { [self] saved in
            guard saved, case .success(let made) = split else { return }
            select(shots: [made.name])
        }
    }

    /// The take's time and the video's, for the scene on screen.
    private var takeMap: TakeMap { TakeMap(drawing?.shots) }

    /// The Score opens the chosen shot's row and closes the other shots', told only when the chosen shot changes.
    private func showChosenShot() {
        guard shotSelection.chosen != openShot else { return }
        openShot = shotSelection.chosen
        timelineView.open(shot: openShot)
    }

    /// The playhead moved: the row of the shot it is in carries the mark, told only when that shot changes.
    private func showCurrentShot() {
        guard let shots = drawing?.shots else { return }
        let now = shots.shot(at: timeline.time(of: playhead))
        guard now != currentShot else { return }
        currentShot = now
        shotsPanel.show(current: now)
    }

    /// Shots selected: rows of the Shots tab, a shot's row of the Score or its marker on the ruler. One shot
    /// chosen stops the playing, puts the playhead on its first frame and opens its row of the Score.
    private func select(shots names: [String]) {
        let shots = drawing?.shots
        shotSelection.select(names, in: shots)
        showShots()
        guard let name = shotSelection.chosen, let drawing, let i = shots?.shots.firstIndex(where: { $0.name == name }) else { return }
        pause()
        go(to: ShotFrames.range(of: i, in: drawing, timeline: timeline).lowerBound)
    }

    // MARK: the Shots tab's edits

    /// One of the Shots tab's edits made, as one undo step: true where it was saved. One that cannot be made, or
    /// that leaves a scene the engine refuses, leaves its reason in a toast and the file as it was.
    private func perform(shots made: Result<Edit, Placing.Refusal>, then: ((Bool) -> Void)? = nil) {
        switch made {
        case .failure(let refusal):
            tell(.refusal(refusal.message))
            then?(false)
        case .success(let edit):
            perform(edit, then: then)
        }
    }

    /// A field of a shot's row ended its edit. A renamed shot stays selected under its new name.
    private func edit(shot: String, _ change: ShotsPanel.Change) {
        guard doc.settled({ [weak self] in self?.edit(shot: shot, change) }) else { return }
        guard let file = doc.scene?.file else { return }
        switch change {
        case .kind(let kind): perform(shots: ShotsEditing.setKind(kind, of: shot, in: file))
        case .note(let note): perform(shots: ShotsEditing.setNote(note, of: shot, in: file))
        case .side(let side): perform(shots: ShotsEditing.setSide(side, of: shot, in: file))
        case .length(let seconds): perform(shots: ShotsEditing.setLength(seconds, of: shot, in: file))
        case .corner(let corner): perform(shots: ShotsEditing.setCorner(corner, of: shot, in: file))
        case .inset(let inset): perform(shots: ShotsEditing.setInset(inset, of: shot, in: file))
        case .window(let window): perform(shots: ShotsEditing.setWindow(window, of: shot, in: file))
        case .scrim(let opacity): perform(shots: ShotsEditing.setScrim(opacity: opacity, of: shot, in: file))
        case .name(let typed):
            let renamed = ShotsEditing.rename(shot, to: typed, in: file)
            let picked = shotSelection.names
            perform(shots: renamed.map(\.edit)) { [self] saved in
                guard saved, case .success(let made) = renamed else { return }
                shotSelection.select(picked.map { $0 == shot ? made.name : $0 }, in: drawing?.shots)
                showShots()
            }
        }
    }

    /// New Silent Shot outside the Script: a silent shot after `after`, else the chosen shot, else the one the
    /// playhead is in, else the last, selected once it is there and its name taking the keys in the Shots tab where
    /// that shows.
    private func addShot(after: String? = nil) {
        guard doc.settled({ [weak self] in self?.addShot(after: after) }) else { return }
        guard let file = doc.scene?.file else { return }
        let hasWords = !(doc.narrationBlock?.narration?.words.isEmpty ?? true)
        let shots = drawing?.shots
        let atPlayhead = shots.flatMap { b in b.shots.isEmpty ? nil : b.shots[b.shot(at: timeline.time(of: playhead))].name }
        let added = ShotsEditing.add(after: after ?? shotSelection.chosen ?? atPlayhead ?? shotSelection.names.last, shots: shots,
                                     lane: timelineView.narration, hasWords: hasWords, in: file)
        perform(shots: added.map(\.edit)) { [self] saved in
            guard saved, case .success(let made) = added else { return }
            select(shots: [made.name])
            guard !sidebar.isHidden, sidebarTab == .shots else { return }
            DispatchQueue.main.async { [weak self] in self?.shotsPanel.beginNaming(made.name) }
        }
    }

    /// Remove Shot: the selected shots, asked about first where they hold sprites.
    private func removeShots() {
        guard doc.settled({ [weak self] in self?.removeShots() }) else { return }
        guard let file = doc.scene?.file, !shotSelection.names.isEmpty else { return }
        let names = shotSelection.names
        let remove: () -> Void = { [weak self] in
            // The sheet may be answered while an edit settles: the shots are removed from the file it leaves.
            self?.doc.whenSettled { [weak self] in
                guard let self, let file = self.doc.scene?.file else { return }
                self.perform(shots: ShotsEditing.remove(names, in: file))
            }
        }
        guard let question = ShotsEditing.question(removing: names, in: file), let window else { return remove() }
        let ask = NSAlert()
        ask.messageText = question
        ask.informativeText = "Undo puts them back."
        ask.addButton(withTitle: "Remove")
        ask.addButton(withTitle: "Cancel")
        ask.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn { remove() }
        }
    }

    /// Split at Playhead: the chosen shot, or with none chosen the one the playhead is in, split on the first of its
    /// words at or after the playhead, and the new shot selected.
    private func splitShot() {
        guard doc.settled({ [weak self] in self?.splitShot() }) else { return }
        let atPlayhead = drawing?.shots.flatMap { b in b.shots.isEmpty ? nil : b.shots[b.shot(at: timeline.time(of: playhead))] }
        guard let file = doc.scene?.file, let shot = chosenShot ?? atPlayhead else { return }
        let lane = timelineView.narration
        let word = ShotsEditing.word(at: timeline.time(of: playhead), in: shot, lane: lane)
        // A scene with no words has no word to split at, and says so.
        guard let lane, case .success(let at) = word else { return perform(shots: word.map { _ in Edit("Split Shot") { _ in } }) }
        let split = ShotsEditing.split(shot.name, atWord: at, lane: lane, start: shot.start, in: file)
        perform(shots: split.map(\.edit)) { [self] saved in
            guard saved, case .success(let made) = split else { return }
            select(shots: [made.name])
        }
    }

    /// Move Shot Up and Move Shot Down: the selected shots, which stay selected.
    private func moveShots(by: Int) {
        guard doc.settled({ [weak self] in self?.moveShots(by: by) }) else { return }
        guard let file = doc.scene?.file else { return }
        perform(shots: ShotsEditing.move(shotSelection.names, by: by, in: file))
    }

    /// A still's window has no timeline: the view is out of the layout and the canvas has its room. A scene that
    /// moves has it back, at the height the settings keep.
    private func showStillness() {
        let still = isStill
        guard still != timelineView.isHidden else { return }
        if still {
            timelineLeast.isActive = false
            timelineHeight.isActive = false
            timelineGone.isActive = true
        } else {
            timelineGone.isActive = false
            timelineLeast.isActive = true
            timelineHeight.isActive = true
        }
        timelineView.isHidden = still
    }

    /// The file as it stands does not read: over a picture, a toast says why; with no picture, the window does.
    /// While a new drawing bakes, a toast, or the window with no picture yet, says how far it has got. Each is a
    /// condition under its key, standing while it holds and taken off when it ends.
    private func showFailure() {
        let bake = doc.failure == nil && doc.version != shown ? doc.baking.text : nil
        if drawing == nil {
            for key: Toast.Key in [.scene, .bake, .beats, .style, .reading] { toasts.withdraw(key) }
            say(doc.isOpening ? "Opening \(movieName)…" : doc.failure ?? bake ?? "The movie did not open.")
        } else {
            stand(.scene, doc.failure.map { .failure($0, key: .scene) })
            stand(.bake, bake.map { .progress($0, key: .bake) })
            // A cast member drawn where nothing supplies a beat it names says so: the time reads as 0.
            // A scene whose style is found nowhere is drawn in the fallback look, and a toast says which.
            let beats = doc.isCastMember ? drawing.flatMap { CastMemberDocument.missingBeats($0) } : nil
            let style = doc.isCastMember ? nil : drawing.flatMap { $0.env.style.missingNote }
            stand(.beats, beats.map { .note($0, key: .beats) })
            stand(.style, style.map { .note($0, key: .style) })
        }
    }

    /// The movie's file name, as the window says it is opening or reading it.
    private var movieName: String { doc.sceneURL?.lastPathComponent ?? doc.displayName }

    /// What says a read is under way, armed as the document starts settling: shown only where it has gone on a moment.
    private var readingSoon: DispatchWorkItem?

    /// The document started or finished settling. A settle that goes on past 0.3 s over a picture shows a toast
    /// saying the movie is being read, until it ends; one that ends sooner shows nothing.
    func settlingChanged() {
        readingSoon?.cancel()
        readingSoon = nil
        guard doc.isSettling else { return toasts.withdraw(.reading) }
        let soon = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.readingSoon = nil
            guard self.doc.isSettling, self.drawing != nil else { return }
            self.toasts.post(.progress(Baking.reading(self.movieName, load: self.doc.settling.loading), key: .reading))
        }
        readingSoon = soon
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: soon)
    }

    /// A condition's toast shown while it holds, or taken off once it does not.
    private func stand(_ key: Toast.Key, _ toast: Toast?) {
        if let toast { toasts.post(toast) } else { toasts.withdraw(key) }
    }

    /// The document's last change was refused or not saved, or its notice no longer holds now a change saved.
    func noticed(_ notice: Toast?) {
        guard let notice else { return toasts.withdraw(.edit) }
        toasts.post(Toast(notice.kind, notice.text, key: .edit, partial: notice.partial))
    }

    /// The document's bake has got further: its toast says how far.
    func bakeProgressed() {
        showFailure()
    }

    /// What one drawn frame of this scene takes in memory, for planning what the cache can hold.
    private var frameBytes: Int {
        guard let env = drawing?.env else { return 0 }
        return Int(env.width) * Int(env.height) * 4
    }

    /// Puts the playhead on frame `f` and shows it: at once if it is drawn, else as soon as it is. The Script scrolls
    /// to the playhead's word unless the caret put it there or `reveal` is false, as for a reload that left it in place.
    private func go(to f: Int, reveal: Bool = true) {
        playhead = timeline.clamp(f)
        showCurrentShot()
        storyboardPane.show(playhead: timeline.time(of: playhead), current: currentShot)
        showScriptPlace(reveal: placingFromCaret || !reveal ? nil : (playing ? .third : .nearest))
        showTransport()
        showSelection()
        // A state's picture stands whatever the playhead says.
        if let image = stateImage {
            canvas.image = image
            return
        }
        let keep = Set(onionFrames)
        onion = onion.filter { keep.contains($0.key) }
        showOnion()
        if let image = cache[playhead] {
            canvas.image = image
            scheduler.satisfied()
            pump()
        } else if let next = scheduler.want(cache.key(playhead)) {
            draw(next)
        }
    }

    /// Starts the next draw, if none is in flight: the frame the screen wants, else a ghost; and the frames ahead.
    private func pump() {
        let ghosts = drawFailed ? [] : onionFrames.filter { onion[$0] == nil }
        if let next = scheduler.start(ghosts: ghosts, playing: playing, fill: nil) { draw(next, ghost: scheduler.ghost) }
        fillAhead()
    }

    /// Draws the frames ahead of the playhead that the cache has room for, as many at once as there are cores for.
    /// The engine draws a frame from the drawing without changing it, so they are drawn side by side.
    private func fillAhead() {
        guard let drawing, !drawFailed, exporting == nil else { return }
        var busy = filling
        if let f = scheduler.inFlight, !scheduler.ghost { busy.insert(f) }
        let gen = generation
        for f in cache.toFill(playhead: playhead, size: frameBytes, busy: busy, count: Self.fillers - filling.count) {
            filling.insert(f)
            let t = timeline.time(of: f)
            fillQueue.async { [weak self] in
                let result = Result { try autoreleasepool { try Self.frame(of: drawing, at: t) } }
                DispatchQueue.main.async { [weak self] in self?.filled(f, result, generation: gen) }
            }
        }
    }

    /// A frame drawn ahead is in: kept, and shown at once where the screen has come to it and is waiting.
    private func filled(_ f: Int, _ result: Result<CGImage, Error>, generation gen: Int) {
        guard gen == generation else { return }
        filling.remove(f)
        switch result {
        case .success(let image):
            cache.insert(image, bytes: image.bytesPerRow * image.height, frame: f, playhead: playhead)
            if scheduler.wanted == f, stateImage == nil {
                canvas.image = image
                scheduler.satisfied()
            }
            if f == cache.key(playhead) { storyboardPane.frameDrawn() }
        case .failure(let error):
            drawFailed = true
            pause()
            say("frame \(f): \(error)")
        }
        pump()
    }

    /// The frames onion skin draws without the ground at the playhead: none while it is off, while playing, or for a
    /// still.
    private var onionFrames: [Int] {
        guard onionSkin, !playing, drawing != nil, !isStill, doc.picture == nil else { return [] }
        let settings = Settings()
        return OnionSkin.frames(at: playhead, in: timeline, count: settings.onionCount, step: settings.onionStep)
    }

    /// The playhead's ghosts on the canvas, once the frame without its ground is drawn to stand over them.
    private func showOnion() {
        guard let top = onion[playhead], !onionFrames.isEmpty else {
            canvas.onion = nil
            return
        }
        let settings = Settings()
        let (before, after) = OnionSkin.ghosts(at: playhead, in: timeline, count: settings.onionCount, step: settings.onionStep)
        canvas.onion = (top, before.compactMap { onion[$0] }, after.compactMap { onion[$0] }, settings.onionCount)
    }

    /// Settings ▸ Timeline changed the onion skin's count or step: the ghosts for the new ones.
    private func onionSettingsChanged() {
        let settings = Settings()
        let now = (count: settings.onionCount, step: settings.onionStep)
        guard now != onionDrawnFor else { return }
        onionDrawnFor = now
        let keep = Set(onionFrames)
        onion = onion.filter { keep.contains($0.key) }
        showOnion()
        pump()
    }

    /// View ▸ Switch to Night or Switch to Day, and the toolbar's Day and Night: the scene's style switched to the
    /// twin it names, `style.name` alone written and the scene's overrides kept, as one undo step.
    @objc func switchDayNight(_ sender: Any?) {
        // A cast member's canvas switches the ground it is drawn on, and writes nothing to the cast member.
        if doc.isCastMember, let setting = doc.castMember {
            guard CastMemberDocument.grounds(in: setting) != nil else { return NSSound.beep() }
            return doc.show(CastMemberDocument.switched(doc.look, in: setting))
        }
        guard let file = doc.scene?.file, let edit = Styling.switchToTwin(in: file, styles: Settings().stylesFolder) else {
            NSSound.beep()
            return
        }
        perform(edit)
    }

    /// View ▸ Onion Skin: the ghosts around the playhead while paused, in this window.
    @objc func toggleOnionSkin(_ sender: Any?) {
        onionSkin.toggle()
        if !onionSkin { onion.removeAll() }
        showOnion()
        pump()
    }

    /// A frame of the scene as the canvas shows it: drawn, and put on a surface the window server reads as it is
    /// (`FrameSurface`), all of it off the main thread.
    private static func frame(of drawing: Drawing, at t: Double) throws -> CGImage {
        // The GPU painter paints onto the surface itself: nothing of the frame is copied through the CPU.
        if let surface = try drawing.surface(at: t), let image = FrameSurface.image(on: surface) { return image }
        let image = try drawing.image(at: t, panels: [])
        return FrameSurface.surfaced(image) ?? image
    }

    private func draw(_ f: Int, ghost: Bool = false) {
        guard let drawing else { return }
        let t = timeline.time(of: f), gen = generation
        drawQueue.async { [weak self] in
            let result = Result { try autoreleasepool { try ghost ? drawing.image(at: t, scale: 1, ground: false) : Self.frame(of: drawing, at: t) } }
            DispatchQueue.main.async { [weak self] in self?.drew(f, result, ghost: ghost, generation: gen) }
        }
    }

    private func drew(_ f: Int, _ result: Result<CGImage, Error>, ghost: Bool = false, generation gen: Int) {
        guard gen == generation else { return }
        let show = scheduler.finished(f)
        if ghost {
            switch result {
            case .success(let image) where onionFrames.contains(f):
                onion[f] = image
                showOnion()
            case .success: break
            case .failure: drawFailed = true
            }
            return pump()
        }
        switch result {
        case .success(let image):
            cache.insert(image, bytes: image.bytesPerRow * image.height, frame: f, playhead: playhead)
            if show, stateImage == nil { canvas.image = image }
            if f == cache.key(playhead) { storyboardPane.frameDrawn() }
        case .failure(let error):
            drawFailed = true
            pause()
            say("frame \(f): \(error)")
        }
        pump()
    }

    private func say(_ text: String) {
        message.stringValue = text
        // The Script, the Storyboard or the Audition stands where the message would; a toast still says why over it.
        message.isHidden = editorUp != .stage
    }

    private func updateTransport() {
        showTransport()
        storyboardPane.show(playing: playing)
        // Play's item in the toolbar says Pause while playing, and playing can end with no event to validate it.
        window?.toolbar?.validateVisibleItems()
    }

    /// The playhead on the Score: what a frame of a playing scene costs here, which is why it validates nothing.
    private func showTransport() {
        timelineView.update(frame: playhead, timeline: timeline, length: drawing?.until ?? 0, playing: playing, looping: loop, enabled: drawing != nil)
    }

    // MARK: selecting

    /// Where everything stands in the frame on screen; nil for a choreography that is code, which selects nothing.
    private var layout: SceneLayout? {
        shownScene?.layout(at: shownTime)
    }

    /// The scene the canvas measures and the time it is measured at: in a state, the scene as it stands there at 0
    /// (`Document.shown`), whose things a gesture moves; else the drawing in time at the playhead.
    private var shownScene: Scene? { doc.state != nil ? doc.shown?.drawing as? Scene : drawing as? Scene }
    private var shownTime: Double { doc.state != nil ? 0 : timeline.time(of: playhead) }

    /// The chosen state's picture as drawn, kept for the document's version and the state it was drawn for.
    private var stateDrawn: (version: Int, state: String, image: CGImage?)?
    private var stateImage: CGImage? {
        guard let picture = doc.picture, let state = doc.state else { return nil }
        if let drawn = stateDrawn, drawn.version == doc.version, drawn.state == state { return drawn.image }
        let image = try? picture.image(at: 0, panels: [])
        stateDrawn = (doc.version, state, image)
        return image
    }

    /// The States section, the Editor Header's tint and band, and the canvas's border as the document's chosen state
    /// has them.
    private func showState() {
        // A Storyboard whose scene is no longer a movie with shots gives the Stage back.
        if editorUp == .storyboard, !storyboarded { return show(editor: .stage) }
        // The Editor Header is the editors' own, up for every scene whichever editor is; the States section is the
        // Stage's, dimmed while the Script or the Storyboard is up or nothing is drawn.
        let headed = StateChoice.headed(isCastMember: doc.isCastMember)
        editorHeaderHeight.constant = headed ? EditorHeader.height : 0
        editorHeader.isHidden = !headed
        editorHeader.offered = WindowEditor.offered(isCastMember: doc.isCastMember, shots: storyboarded)
        editorHeader.editor = editorUp
        let offered = StateChoice.offered(file: doc.scene?.file, isCastMember: doc.isCastMember, isPile: pile != nil)
        let live = StateChoice.live(drawn: drawing != nil, script: editorUp != .stage)
        editorHeader.state = StateChoice.shown(doc.state, offered: offered, live: live)
        inspector.showStates(StateChoice.items(in: doc.scene?.file), chosen: doc.state, offered: offered, live: live)
        canvas.inState = doc.state != nil
        timelineView.overridden = overridden
    }

    /// The things the chosen state gives a value; none at Rest.
    private var overridden: Set<SceneFile.Address> {
        guard let state = doc.state, let file = doc.scene?.file else { return [] }
        return StateEditing.overridden(in: file, state: state)
    }

    /// Arrange ▸ Reset to Rest: every value the chosen state gives the selected things taken out, as one undo step.
    @objc func resetToRest(_ sender: Any?) {
        guard let state = doc.state, !selection.isEmpty else { return NSSound.beep() }
        perform(StateEditing.reset(selection.addresses, in: state), atRest: true)
    }

    /// The States section, a go's marker or Play chose a state, or Rest for nil: the canvas shows it.
    private func chooseState(_ name: String?) {
        guard name != doc.state else { return showState() }
        if name != nil { pause() }
        doc.choose(state: name) { [weak self] in
            guard let self else { return }
            self.stateDrawn = nil
            self.showState()
            if let layout = self.layout { self.selection.resolve(in: layout) }
            self.go(to: self.playhead)
            // The inspector is built anew for the picture now shown: in a state, what it cannot change is disabled.
            self.showSelection()
        }
    }

    /// The band in the Editor Header clicked: the Property Inspector shown, where it was hidden, and its States
    /// section opened and scrolled into view.
    private func openStates() {
        if inspector.isHidden {
            Settings().inspectorShown = true
            showInspector(true)
        }
        inspector.openStates()
    }

    /// A state edit made at Rest's address (it writes the states and gos, not a thing's values), and whether it
    /// changed the document.
    private func madeStateEdit(_ edit: Edit, then: ((Bool) -> Void)? = nil) {
        perform(edit, atRest: true, then: then)
    }

    /// A state's name typed over in the States section: renamed with every go to it, and chosen, or refused with why.
    private func renameState(_ old: String, to name: String) {
        guard doc.settled({ [weak self] in self?.renameState(old, to: name) }) else { return }
        guard doc.failure == nil, let file = doc.scene?.file else { return }
        pause()
        if let refusal = StateCommands.refusal(of: name, in: file, renaming: old) {
            tell(.refusal(refusal.message))
            return showState()
        }
        madeStateEdit(StateCommands.rename(old, to: name)) { [self] saved in
            if saved { chooseState(name) } else { showState() }
        }
    }

    /// A command of the States section's foot, each one edit: New State… asks for a name and chooses the state it
    /// makes; Delete State… asks first, saying how many gos go with it, and returns to Rest; Add Go to This State
    /// writes a go at the playhead.
    private func stateCommand(_ command: StatesPane.Command) {
        guard doc.settled({ [weak self] in self?.stateCommand(command) }) else { return }
        guard doc.failure == nil, doc.scene?.file != nil, let window else { return }
        pause()
        switch command {
        case .new:
            askStateName("New State", detail: "A picture of the movie by name. Choose it and move things to arrange it; a go on the ruler moves the movie to it.", initial: "", button: "Create") { [weak self] name in
                // The sheet may be answered while an edit settles: the state is made from the file it leaves.
                self?.doc.whenSettled { [weak self] in
                    guard let self, let file = self.doc.scene?.file else { return }
                    if let refusal = StateCommands.refusal(of: name, in: file) { return self.tell(.refusal(refusal.message)) }
                    self.madeStateEdit(StateCommands.new(name)) { [weak self] saved in
                        if saved { self?.chooseState(name) }
                    }
                }
            }
        case .delete:
            guard let state = doc.state, let file = doc.scene?.file else { return }
            let question = StateCommands.question(deleting: state, in: file)
            let ask = NSAlert()
            ask.messageText = question.message
            ask.informativeText = question.detail
            ask.addButton(withTitle: "Delete")
            ask.addButton(withTitle: "Cancel")
            ask.beginSheetModal(for: window) { [weak self] response in
                guard response == .alertFirstButtonReturn, let self else { return }
                self.doc.whenSettled { [weak self] in
                    guard let self else { return }
                    self.chooseState(nil)
                    self.madeStateEdit(StateCommands.delete(state))
                }
            }
        case .addGo:
            guard let state = doc.state else { return }
            madeStateEdit(StateCommands.addGo(to: state, at: timeline.time(of: playhead))) { [self] _ in showState() }
        }
    }

    /// A sheet asking for a state's name, trimmed, handed on where the user does not cancel.
    private func askStateName(_ title: String, detail: String, initial: String, button: String, then: @escaping (String) -> Void) {
        guard let window else { return }
        let field = NSTextField(string: initial)
        field.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        field.placeholderString = "a name, one word"
        let ask = NSAlert()
        ask.messageText = title
        ask.informativeText = detail
        ask.addButton(withTitle: button)
        ask.addButton(withTitle: "Cancel")
        ask.accessoryView = field
        ask.window.initialFirstResponder = field
        ask.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            then(field.stringValue.trimmingCharacters(in: .whitespaces))
        }
    }

    private func showSelection() {
        // A playing scene with nothing selected has nothing to outline, so nothing of it is measured: a layout is
        // every shape's place worked out on the main thread, which a frame of playback has no time for.
        if playing, selection.isEmpty, editing == nil, pen == nil, part == nil { return }
        let layout = self.layout
        refreshEditing(layout)
        tellInspector(layout)
        showMarkers()
        timelineView.show(selected: selection.addresses, part: part)
        guard let layout else {
            canvas.outlines = []
            canvas.handles = nil
            canvas.courses = []
            return
        }
        show(selection, in: layout)
    }

    /// The selection's outlines in `layout`, and the handles of a lone thing that stands still there.
    private func show(_ selection: Selection, in layout: SceneLayout) {
        let indices = selection.indices(in: layout)
        canvas.outlines = indices.compactMap { layout.items[$0].outline }
        canvas.points = editing.map { (pictured($0.framed, of: $0.address, in: layout), chosen) }
            ?? pen.map { (pictured($0.outline.subs.map(\.points), in: layout), []) }
        canvas.sketch = pen.map { pictured($0.outline.data.cgPath(), in: layout) }
        canvas.penPath = selection.addresses.count == 1
            ? shownScene?.penPath(selection.addresses[0], at: shownTime) : nil
        canvas.courses = selection.addresses.count == 1
            ? shownScene?.courses(selection.addresses[0], at: shownTime) ?? [] : []
        if editing == nil, indices.count == 1, Placing.refusal(selection.addresses[0], in: layout) == nil {
            canvas.handles = layout.items[indices[0]].outline
            canvas.handlesOverridden = overridden.contains(selection.addresses[0])
        } else {
            canvas.handles = nil
        }
    }

    // MARK: point editing

    /// Return: the pen's path ended where it is, or the selected path's points to edit.
    private func returned() {
        if pen != nil { return finishPen() }
        enterEditing()
    }

    /// Insert ▸ Path: the pen, drawing on the canvas with nothing selected.
    private func startPen() {
        pause()
        leaveEditing()
        selection = Selection()
        part = nil
        pen = Pen()
        showSelection()
        tell(.guide("Drawing a path: click for a corner, drag for a curve; click the first point to close it, or press Return to end it"))
    }

    /// A press with the pen: a point placed, whose handles a drag pulls; or the path closed or ended.
    private func pressedPen(at p: CGPoint, clicks: Int) {
        // A new path lies on the picture plane: under a camera the press is read there.
        guard var drawn = pen, let q = layout?.inPlane(x: Double(p.x), y: Double(p.y)) ?? (layout == nil ? (Double(p.x), Double(p.y)) : nil) else { return }
        let result = drawn.press(x: q.x, y: q.y, clicks: clicks, radius: handleReach)
        pen = drawn
        switch result {
        case .placed:
            drag = .pen
            showSelection()
        case .closed, .ended:
            finishPen()
        }
    }

    /// The pen's path written as one `[[shape]]`, selected and in point editing; nothing for fewer than two points.
    private func finishPen() {
        guard doc.settled({ [weak self] in self?.finishPen() }) else { return }
        guard let drawn = pen else { return }
        pen = nil
        drag = nil
        canvas.sketch = nil
        toasts.withdraw(.guide)
        guard let file = doc.scene?.file, let drawing, let layout, let target = insertTarget(at: nil) else { return showSelection() }
        // In a shot the path is written in the shot's space, which starts at its half's corner for a split.
        let origin = target.list.shot == nil ? layout.origin : SceneLayout.Origin(x: target.origin.x, y: target.origin.y, scale: 1, tilt: 0)
        guard let (edit, address) = drawn.edit(in: file, origin: origin, until: drawing.until, frames: drawing.frames,
                                               still: drawing.isStill, writesEnd: !doc.isCastMember, list: target.list) else { return showSelection() }
        performSelecting(edit, address) { [self] saved in
            if saved { enterEditing() }
        }
    }

    /// Where a new thing goes: the scene's own shapes, or in a movie with shots the shot the playhead is in, with where
    /// that shot's space starts in the frame and `point` of the frame as that space has it, its center where there
    /// is no point. Nil, with the reason in a toast, where the playhead's shot draws nothing.
    private func insertTarget(at point: (x: Double, y: Double)?) -> (list: ShapeList, origin: (x: Double, y: Double), at: (x: Double, y: Double))? {
        guard let file = doc.scene?.file, let drawing else { return nil }
        let width = drawing.env.width, height = drawing.env.height
        guard !doc.isCastMember else { return (.root, (0, 0), point ?? (width / 2, height / 2)) }
        switch ShapeList.target(in: file, shots: drawing.shots, at: timeline.time(of: playhead)) {
        case .failure(let refusal):
            tell(.refusal(refusal.message))
            return nil
        case .success(let list):
            let shot = list.shot(in: drawing.shots)
            let origin = ShapeList.origin(of: shot, width: width, height: height)
            let at = point.map { (x: $0.x - origin.x, y: $0.y - origin.y) } ?? ShapeList.center(of: shot, width: width, height: height)
            return (list, origin, at)
        }
    }

    /// A double-click on a selected path, or Return: its points, to edit on the canvas; or why not, in a toast.
    private func enterEditing() {
        guard editing == nil, selection.addresses.count == 1, let layout, let scene = shownScene, let file = doc.shownFile else { return }
        pause()
        switch PointEditing.target(selection.addresses[0], in: scene, layout: layout, file: file, at: shownTime) {
        case .failure(let refusal):
            tell(.refusal(refusal.message))
        case .success(let target):
            editing = target
            chosen = []
            showSelection()
        }
    }

    private func leaveEditing() {
        editing = nil
        chosen = []
        canvas.points = nil
    }

    /// Point editing held to the drawing on screen: the path taken again where it now stands, its selected anchors
    /// kept where they still are; left when the selection is no longer that one path, and with the reason in a toast
    /// when the path can no longer be edited here.
    private func refreshEditing(_ layout: SceneLayout?) {
        guard let current = editing else { return }
        guard let layout, let scene = shownScene, let file = doc.shownFile, selection.addresses == [current.address] else { return leaveEditing() }
        switch PointEditing.target(current.address, in: scene, layout: layout, file: file, at: shownTime) {
        case .failure(let refusal):
            leaveEditing()
            tell(.refusal(refusal.message))
        case .success(let target):
            editing = target
            chosen = chosen.filter { $0.sub < target.outline.subs.count && $0.index < target.outline.subs[$0.sub].points.count }
        }
    }

    /// A press in point editing: on an anchor it selects it (Shift adds or takes away) and starts dragging the
    /// selected anchors, and a double-click switches it between corner and smooth; on a handle it starts dragging
    /// that; with Option on a segment it adds a point there; on empty canvas it starts a rectangle that selects.
    private func pressedPoints(at p: CGPoint, clicks: Int, keys: NSEvent.ModifierFlags, layout: SceneLayout) {
        guard let target = editing else { return }
        // The path's points stand on its own plane: under a camera the press is read there.
        let on = plane(of: target.address, in: layout).map { $0.inPlane(x: Double(p.x), y: Double(p.y)) } ?? (Double(p.x), Double(p.y))
        let shift = keys.contains(.shift)
        if let (x, y) = on, let grip = target.hit(x: x, y: y, radius: handleReach) {
            if case .anchor(let r) = grip {
                if clicks >= 2 { return performPoints("Switch Point", target.switching(r)) }
                if shift {
                    if chosen.contains(r) { chosen.remove(r) } else { chosen.insert(r) }
                } else if !chosen.contains(r) {
                    chosen = [r]
                }
            }
            drag = .points(grip, target: target, layout: layout)
        } else if keys.contains(.option), let (x, y) = on, let at = target.segment(x: x, y: y, radius: handleReach) {
            let (outline, ref) = target.adding(sub: at.sub, from: at.from, t: at.t)
            chosen = [ref]
            return performPoints("Add Point", outline)
        } else if clicks < 2 {
            if !shift { chosen = [] }
            drag = .marquee(from: p, adds: shift)
        }
        showSelection()
    }

    /// The path's points written as one edit of its `d`, saved at once.
    private func performPoints(_ name: String, _ outline: PointEditing.Outline) {
        guard let target = editing else { return }
        perform(PointEditing.edit(name, outline, of: target.address))
    }

    /// The outline of the thing at `address`, whose `seen` carries its plane to the picture under a camera.
    private func plane(of address: SceneFile.Address, in layout: SceneLayout?) -> SceneLayout.Outline? {
        layout.flatMap { l in l.index(of: address).flatMap { l.items[$0].outline } }
    }

    /// A path's points, said on the plane of the thing at `address`, where the picture shows them.
    private func pictured(_ paths: [[Guides.Point]], of address: SceneFile.Address, in layout: SceneLayout?) -> [[Guides.Point]] {
        guard let o = plane(of: address, in: layout), o.seen != nil else { return paths }
        func at(_ p: CGPoint) -> CGPoint {
            let q = o.onPicture(x: Double(p.x), y: Double(p.y))
            return CGPoint(x: q.x, y: q.y)
        }
        return paths.map { $0.map { Guides.Point(anchor: at($0.anchor), incoming: $0.incoming.map(at), outgoing: $0.outgoing.map(at)) } }
    }

    /// The pen's points, said on the picture plane, where the picture shows them.
    private func pictured(_ paths: [[Guides.Point]], in layout: SceneLayout?) -> [[Guides.Point]] {
        guard let layout, layout.seen != nil else { return paths }
        func at(_ p: CGPoint) -> CGPoint {
            let q = layout.onPicture(x: Double(p.x), y: Double(p.y))
            return CGPoint(x: q.x, y: q.y)
        }
        return paths.map { $0.map { Guides.Point(anchor: at($0.anchor), incoming: $0.incoming.map(at), outgoing: $0.outgoing.map(at)) } }
    }

    /// The pen's sketch, said on the picture plane, where the picture shows it: each of its points through the
    /// camera, so its ends and corners stand under the pointer.
    private func pictured(_ path: CGPath, in layout: SceneLayout?) -> CGPath {
        guard let layout, layout.seen != nil else { return path }
        func at(_ p: CGPoint) -> CGPoint {
            let q = layout.onPicture(x: Double(p.x), y: Double(p.y))
            return CGPoint(x: q.x, y: q.y)
        }
        let out = CGMutablePath()
        path.applyWithBlock { e in
            let p = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint: out.move(to: at(p[0]))
            case .addLineToPoint: out.addLine(to: at(p[0]))
            case .addQuadCurveToPoint: out.addQuadCurve(to: at(p[1]), control: at(p[0]))
            case .addCurveToPoint: out.addCurve(to: at(p[2]), control1: at(p[0]), control2: at(p[1]))
            case .closeSubpath: out.closeSubpath()
            @unknown default: break
            }
        }
        return out
    }

    /// A drag of the path's points drawn at the playhead without saving, the points where the drag has them.
    private func previewPoints(_ edit: Edit, _ outline: PointEditing.Outline, _ target: PointEditing.Target) {
        pending = edit
        doc.previewLater(edit, at: timeline.time(of: playhead)) { [weak self] _, image, _ in
            guard let self, let image else { return }
            self.canvas.image = image
            self.canvas.onion = nil
        }
        canvas.points = (pictured(PointEditing.Target(address: target.address, outline: outline, transform: target.transform).framed, of: target.address, in: layout), chosen)
    }

    /// How near a handle a press must be, and how far the tilt handle stands off the top edge, in scene pixels.
    private var handleReach: Double { Double(CanvasView.handleSide) * canvas.pixelsPerPoint }
    private var handleLift: Double { Double(CanvasView.tiltLift) * canvas.pixelsPerPoint }

    /// A press: on a handle, it sizes or turns; a double-click goes into a group; a click selects what is under it
    /// and starts moving the selection; on empty canvas it starts a rectangle.
    private func pressed(at p: CGPoint, clicks: Int, keys: NSEvent.ModifierFlags) {
        guard let layout, let file = doc.shownFile else { return }
        pause()
        // The pen's guide stands while the pen is on; any other guide the window gave goes at the press.
        if pen == nil { toasts.withdraw(.guide) }
        pending = nil
        part = nil
        pressedAt = p
        dragging = false
        showFailure()
        let x = Double(p.x), y = Double(p.y)
        let shift = keys.contains(.shift)
        if pen != nil { return pressedPen(at: p, clicks: clicks) }
        if editing != nil { return pressedPoints(at: p, clicks: clicks, keys: keys, layout: layout) }
        if clicks < 2, let o = canvas.handles,
           let h = Handle.hit(x: x, y: y, on: o, radius: handleReach, lift: handleLift) {
            drag = .handle(h, outline: o, layout: layout, keepsAspect: Placing.keepsAspect(selection.addresses[0], in: layout, file: file))
            return
        }
        if clicks >= 2 {
            // A double-click on the one selected path goes into its points.
            if selection.addresses.count == 1, let (target, _) = Selection.target(x: x, y: y, scope: selection.scope, in: layout),
               layout.items[target].address == selection.addresses[0], case .shape("path") = layout.items[target].kind {
                return enterEditing()
            }
            selection.doubleClick(x: x, y: y, in: layout)
        } else if let (target, _) = Selection.target(x: x, y: y, scope: selection.scope, in: layout) {
            // A press on what is already selected keeps the selection, so all of it can be dragged.
            let selected = layout.items[target].address.map { selection.addresses.contains($0) } ?? false
            if shift || !selected { selection.click(x: x, y: y, shift: shift, in: layout) }
            // The drag is read where the pointer has hold of the thing: on the shape under it.
            let held = Selection.topmost(x: x, y: y, in: layout).flatMap { layout.items[$0].outline }
            if !shift { drag = .move(from: p, layout: layout, plane: layout.items[target].outline.map { o in held.map { o.taken(x: x, y: y, on: $0) } ?? o }) }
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
        // Under a camera a gesture is read on the plane of the thing in hand, in the frame's coordinates, so each
        // edit writes what it writes with none. A pointer whose ray misses that plane moves nothing. Snapping is
        // to lines of the picture, so a gesture read on a plane the camera sees does not snap.
        func on(_ o: SceneLayout.Outline?, _ p: CGPoint, moving: Bool = false) -> (x: Double, y: Double)? {
            guard let o else { return (Double(p.x), Double(p.y)) }
            return moving ? o.inMovePlane(x: Double(p.x), y: Double(p.y)) : o.inPlane(x: Double(p.x), y: Double(p.y))
        }
        switch drag {
        case .marquee(let from, _):
            canvas.marquee = CGRect(x: min(from.x, p.x), y: min(from.y, p.y), width: abs(p.x - from.x), height: abs(p.y - from.y))
            return
        case .pen:
            guard let q = self.layout.map({ $0.inPlane(x: x, y: y) }) ?? (x, y) else { return }
            pen?.pull(x: q.x, y: q.y)
            return showSelection()
        case .points(let grip, let target, let l):
            let plane = plane(of: target.address, in: l)
            guard let a = on(plane, pressedAt), let b = on(plane, p) else { return }
            var dx = b.x - a.x, dy = b.y - a.y
            if snaps, plane?.seen == nil, let i = l.index(of: target.address) {
                let s = target.snapped(grip, dx: dx, dy: dy, to: Snapping.lines(in: l, except: [i]), reach: reach)
                (dx, dy, guides) = (s.dx, s.dy, s.guides)
            }
            canvas.guides = guides
            let outline: PointEditing.Outline, name: String
            if case .anchor(let r) = grip {
                outline = target.moving(chosen.contains(r) ? chosen : [r], dx: dx, dy: dy)
                name = "Move Points"
            } else {
                let at = target.point(of: grip) ?? .zero
                outline = target.pulling(grip, to: Double(at.x) + dx, Double(at.y) + dy, breaking: keys.contains(.option))
                name = "Move Handle"
            }
            previewPoints(PointEditing.edit(name, outline, of: target.address), outline, target)
            return
        case .move(let from, let l, let plane):
            guard let a = on(plane, from, moving: true), let b = on(plane, p, moving: true) else { return }
            var dx = b.x - a.x, dy = b.y - a.y
            let moving = selection.indices(in: l)
            let boxes = moving.compactMap { l.items[$0].outline.map(Selection.bounds) }
            if snaps, plane?.seen == nil, let first = boxes.first {
                let s = Snapping.move(boxes.dropFirst().reduce(first) { $0.union($1) }, dx: dx, dy: dy,
                                      to: Snapping.lines(in: l, except: moving), reach: reach)
                (dx, dy, guides) = (s.dx, s.dy, s.guides)
            }
            gesture = .move(dx: dx.rounded(), dy: dy.rounded())
            layout = l
        case .handle(.tilt, let o, let l, _):
            guard let q = on(o, p) else { return }
            (x, y) = q
            gesture = .turn(by: Handle.turn(o, to: x, y, steps: shift))
            layout = l
        case .handle(.skew, let o, let l, _):
            guard let q = on(o, p) else { return }
            (x, y) = q
            gesture = .skew(x: Handle.skew(o, to: x, y, lift: handleLift, steps: shift))
            layout = l
        case .handle(let h, let o, let l, let keeps):
            guard let q = on(o, p) else { return }
            (x, y) = q
            // A handle snaps where the outline stands upright and unskewed, so its edges are the lines it meets.
            if snaps, o.tilt == 0, o.affine == nil, o.seen == nil {
                let s = Snapping.point(x: x, y: y, to: Snapping.lines(in: l, except: selection.indices(in: l)), reach: reach)
                (x, y, guides) = (s.x, s.y, s.guides)
            }
            gesture = .size(h.resize(o, to: x, y, keepAspect: keeps || (shift && h.isCorner)))
            layout = l
        }
        canvas.guides = guides
        preview(gesture, from: layout)
    }

    /// The gesture's edit drawn at the playhead without saving, or the reason it writes nothing in a toast.
    private func preview(_ gesture: Gesture, from layout: SceneLayout) {
        guard let file = doc.shownFile else { return }
        switch Placing.edit(gesture, of: selection.addresses, in: layout, file: file) {
        case .failure(let refusal):
            pending = nil
            endOverride()
            toasts.post(.refusal(refusal.message, key: .drag))
        case .success(let edit):
            pending = edit
            toasts.withdraw(.drag)
            let shown = showOverride(gesture, of: selection.addresses, from: layout)
            showPreview(of: edit, gesture: shown ? gestures : nil)
        }
    }

    /// The frame at the playhead with the things at `addresses` set down where `gesture` puts them, painted from
    /// what is kept and shown as soon as it is painted, with their outlines moved the same way at once. False
    /// where the Stage has no such answer: with a state shown, for a drawing that is no
    /// scene, and for a gesture `Placing.affine` gives nothing for.
    @discardableResult
    private func showOverride(_ gesture: Gesture, of addresses: [SceneFile.Address], from layout: SceneLayout) -> Bool {
        guard doc.state == nil, exporting == nil, let scene = drawing as? Scene,
              let moved = Placing.affine(of: gesture, for: addresses, in: layout) else { return false }
        gestures += 1
        liveShown = true
        let t = timeline.time(of: playhead), epoch = liveEpoch
        let boxes: [SceneLayout.Outline] = selection.indices(in: layout).compactMap { i in
            guard let outline = layout.items[i].outline else { return nil }
            if case .size(let new) = gesture, addresses.count == 1 { return new }
            return layout.items[i].address.flatMap { moved[$0] }.map { Placing.moved(outline, by: $0) } ?? outline
        }
        canvas.outlines = boxes
        if canvas.handles != nil, boxes.count == 1 { canvas.handles = boxes[0] }
        let id = OSSignpostID(log: Self.liveLog)
        os_signpost(.begin, log: Self.liveLog, name: "LiveMove", signpostID: id)
        let work = { [weak self] in
            let image = autoreleasepool { (try? scene.surface(at: t, moved: moved)).flatMap { $0 }.flatMap(FrameSurface.image(on:)) }
            DispatchQueue.main.async {
                guard let self else { return }
                if let image, epoch == self.liveEpoch {
                    self.canvas.image = image
                    self.canvas.onion = nil
                }
                os_signpost(.end, log: Self.liveLog, name: "LiveMove", signpostID: id)
                self.liveBusy = false
                if let next = self.liveNext {
                    self.liveNext = nil
                    self.liveBusy = true
                    self.liveQueue.async(execute: next.work)
                }
            }
        }
        if liveBusy {
            // Only the newest gesture waits: the one it takes the place of is never painted.
            if let dropped = liveNext { os_signpost(.end, log: Self.liveLog, name: "LiveMove", signpostID: dropped.id) }
            liveNext = (work, id)
        } else {
            liveBusy = true
            liveQueue.async(execute: work)
        }
        return true
    }

    /// An override that came to nothing, its gesture refused or its edit not saved: the frame as the drawing has
    /// it is shown again, and a paint still under way is not.
    private func endOverride() {
        guard liveShown else { return }
        liveShown = false
        liveEpoch += 1
        liveNudge = (0, 0)
        if let image = cache[playhead] { canvas.image = image }
        showOnion()
        showSelection()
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
            if let target = editing {
                // The rectangle is the picture's, and so are the anchors it takes.
                let shown = pictured(target.framed, of: target.address, in: layout)
                let taken = Set(shown.enumerated().flatMap { s, sub in sub.indices.filter { rect.contains(sub[$0].anchor) }.map { PointEditing.Ref(s, $0) } })
                chosen = adds ? chosen.union(taken) : taken
            } else {
                selection.select(in: rect, shift: adds, in: layout)
            }
            showSelection()
            return
        }
        guard let edit = pending else { return }
        doc.perform(edit) { [self] saved in
            // A change that was not saved leaves the drawing as it was: put its frame back over the preview.
            guard !saved else { return }
            liveShown = false
            liveEpoch += 1
            canvas.image = cache[playhead] ?? canvas.image
            showOnion()
            showSelection()
            if cache[playhead] == nil { go(to: playhead) }
        }
    }

    /// Edit ▸ Select All (⌘A) with the canvas or the timeline holding the keys: in point editing, every point of the
    /// path; otherwise every thing drawn and unlocked at the level the selection is at, the group gone into or the
    /// top. A text field holding the keys answers it first, selecting its own text.
    override func selectAll(_ sender: Any?) {
        if pen != nil { return }
        if let target = editing {
            chosen = Set(target.framed.enumerated().flatMap { s, sub in sub.indices.map { PointEditing.Ref(s, $0) } })
            return showSelection()
        }
        guard let layout else { return }
        pause()
        part = nil
        selection.selectAll(in: layout)
        showSelection()
        window?.makeFirstResponder(canvas)
    }

    private func escape() {
        // Escape ends the pen's path open.
        if pen != nil { return finishPen() }
        // Escape leaves point editing with the path still selected.
        if editing != nil {
            leaveEditing()
            return showSelection()
        }
        guard let layout else { return }
        part = nil
        selection.escape(in: layout)
        showSelection()
    }

    /// A click on the timeline, as `TimelinePicking` changes the selection and the part, shown on the canvas, in the
    /// inspector and on the timeline. The canvas keeps the keyboard.
    private func picked(_ change: (inout Selection, inout TimelinePart?) -> Void) {
        guard drawing != nil else { return }
        pause()
        change(&selection, &part)
        if let layout { selection.resolve(in: layout) }
        showSelection()
        window?.makeFirstResponder(canvas)
    }

    /// A press on a bar: its thing and that act selected, the act's row opened in the inspector's Acts pane, and the
    /// bar held for a drag of its body or of a keyframe dot; a press on a dot puts the playhead on it.
    private func pressedBar(_ bar: TimelineBar, on row: TimelineRow, handle: TimelineDragging.Handle, at t: Double) {
        if let refusal = TimelinePicking.locked(row) {
            barDrag = nil
            return tell(.refusal(refusal.message))
        }
        // A pile's window is no thing on the canvas: its bar is selected alone, the selection left as it was.
        if pile != nil { picked { _, p in p = .of(bar, on: row) } } else { picked { s, p in TimelinePicking.bar(bar, on: row, selection: &s, part: &p) } }
        pending = nil
        if case .dot(let dot) = handle {
            pause()
            go(to: timeline.frame(at: dot.time))
        }
        let targets = TimelineSnapping.targets(rows: timelineView.sceneRows, beats: timelineView.beats, playhead: timeline.time(of: playhead),
                                               end: drawing?.until ?? 0, except: part, kinds: Settings().snapping)
        // A timeline kept from a drawing whose file does not read now, or a `.json` scene's, is not dragged.
        barDrag = doc.failure == nil && doc.scene?.file != nil ? part.map { ($0, bar, handle, t, targets, row) } : nil
        if let file = doc.scene?.file, let act = part?.actsRow(in: file) { inspector.showAct(act.id) }
    }

    /// A press on a clock's handle: its thing and its clock's start selected, and the handle held for a drag, which
    /// moves the start as a bar's body moves its act, snapped as a bar's start is.
    private func pressedClock(on row: TimelineRow, at t: Double) {
        guard let clock = row.clock, pile == nil else { return }
        if let refusal = TimelinePicking.locked(row) {
            barDrag = nil
            return tell(.refusal(refusal.message))
        }
        picked { s, p in TimelinePicking.clock(on: row, selection: &s, part: &p) }
        pending = nil
        let targets = TimelineSnapping.targets(rows: timelineView.sceneRows, beats: timelineView.beats, playhead: timeline.time(of: playhead),
                                               end: drawing?.until ?? 0, except: part, kinds: Settings().snapping)
        barDrag = doc.failure == nil && doc.scene?.file != nil ? part.map { ($0, clock.handle, .body, t, targets, row) } : nil
    }

    /// The bar held dragged to a time, snapped to the scene's own times unless ⌘ is held: the edit it makes drawn at
    /// the playhead and on the timeline, unsaved, or the reason it writes nothing in a toast; saved as one edit when
    /// the mouse comes up.
    private func draggedBar(to t: Double, snaps: Bool, ended: Bool) {
        guard let held = barDrag else { return }
        if ended {
            barDrag = nil
            savePending()
            return
        }
        guard let file = doc.scene?.file else { return }
        let within = snaps ? TimelineSnapping.reach / timelineView.scale.pointsPerSecond : 0
        let result: Result<Edit, Placing.Refusal>
        switch held.handle {
        case .body:
            let s = TimelineSnapping.move(start: held.bar.start, end: held.bar.end, by: t - held.from, to: held.targets, within: within)
            timelineView.guide = s.guide
            result = pile.map { PileTimeline.move(held.part, by: s.delta, schedule: $0) } ?? TimelineDragging.move(held.part, bar: held.bar, by: s.delta, in: file, rate: held.row.rate, map: held.row.timeMap)
        case .dot(let dot):
            let s = TimelineSnapping.time(dot.time + t - held.from, to: held.targets, within: within)
            timelineView.guide = s.guide
            result = pile.map { PileTimeline.drag(held.part, dot: dot, to: s.time, schedule: $0) } ?? TimelineDragging.drag(held.part, bar: held.bar, dot: dot, to: s.time, in: file, catalog: drawing?.env.catalog, rate: held.row.rate, map: held.row.timeMap)
        }
        showDragged(result)
    }

    /// The edit a drag on the timeline makes, saved as the mouse comes up.
    private func savePending() {
        let edit = pending
        pending = nil
        guard let edit else { return }
        doc.perform(edit) { [self] saved in
            // A change that was not saved leaves the drawing as it was: put its frame and its rows back.
            if !saved { restoreTimeline() }
        }
    }

    /// What a drag on the timeline would write, drawn at the playhead and on the timeline, unsaved; or the reason it
    /// writes nothing, in a toast.
    private func showDragged(_ result: Result<Edit, Placing.Refusal>) {
        switch result {
        case .failure(let refusal):
            pending = nil
            if dragRefusal != refusal.message { restoreTimeline() }
            toasts.post(.refusal(refusal.message, key: .drag))
            dragRefusal = refusal.message
        case .success(let edit):
            pending = edit
            // A drag refused on its way and then let through, as a cued beat carried onto the lane is, says no more.
            if dragRefusal != nil {
                dragRefusal = nil
                toasts.withdraw(.drag)
            }
            showPreview(of: edit) { [weak self] drawn in
                guard let self else { return }
                self.showTimelineParts(of: drawn.drawing, file: drawn.file)
                if case .end? = self.markerDrag?.marker { self.timelineView.previewLength(drawn.drawing.until) }
                // A pile's `until` and fade, moved, move its length.
                if self.pile != nil, case .beat? = self.markerDrag?.marker { self.timelineView.previewLength(drawn.drawing.until) }
            }
        }
    }

    /// A press on a marker of the ruler: a beat selected, or a still selected and the playhead put on it, and the
    /// marker held for a drag that snaps to the scene's other times.
    private func pressedMarker(_ marker: TimelineRulerView.Marker) {
        guard let drawing, drawing is Scene || pile != nil else { return }
        switch marker {
        case .beat(let name): picked { _, p in TimelinePicking.beat(name, part: &p) }
        case .still(let name):
            picked { _, p in TimelinePicking.still(name, part: &p) }
            if let still = timelineView.stills.first(where: { $0.name == name }) { go(to: timeline.frame(at: still.time)) }
        case .poster:
            picked { _, p in TimelinePicking.poster(part: &p) }
            if let t = timelineView.poster { go(to: timeline.frame(at: t)) }
        case .go(let k): picked { _, p in TimelinePicking.go(k, part: &p) }
        case .shot(let name): select(shots: [name])
        case .end:
            pause()
        }
        pending = nil
        let beats = timelineView.beats
        let from: Double
        switch marker {
        case .beat(let name): from = beats.first { $0.name == name }?.time ?? 0
        case .still(let name): from = timelineView.stills.first { $0.name == name }?.time ?? 0
        case .poster: from = timelineView.poster ?? 0
        case .go(let k): from = timelineView.goes.first { $0.index == k }?.time ?? 0
        case .shot(let name): from = timelineView.shots.first { $0.name == name }?.start ?? 0
        case .end: from = drawing.until
        }
        var targets = TimelineSnapping.targets(rows: timelineView.sceneRows, beats: beats.filter { marker != .beat($0.name) },
                                               playhead: timeline.time(of: playhead), end: marker == .end ? 0 : drawing.until, except: nil,
                                               kinds: Settings().snapping)
        // A beat snaps to the words of the narration too.
        if case .beat = marker, pile == nil, let lane = timelineView.narration { targets = Array(Set(targets + lane.targets)).sorted() }
        // A shot's marker goes only onto a word: it snaps to the words' starts and nothing else.
        if case .shot = marker { targets = timelineView.narration?.targets ?? [] }
        markerDrag = (marker, from, targets)
    }

    /// The marker held dragged by `delta` seconds, snapped unless ⌘ is held: Move Beat, or the end in the terms it is
    /// written in, previewed and saved as the mouse comes up.
    private func draggedMarker(by delta: Double, snaps: Bool, ended: Bool) {
        guard let held = markerDrag else { return }
        if ended {
            timelineView.previewLength(nil)
            timelineView.narrationTarget = nil
            savePending()
            markerDrag = nil
            dragRefusal = nil
            return
        }
        guard let file = doc.scene?.file else { return }
        let within = snaps ? TimelineSnapping.reach / timelineView.scale.pointsPerSecond : 0
        let s = TimelineSnapping.time(held.from + delta, to: held.targets, within: within)
        timelineView.guide = s.guide
        switch held.marker {
        case .beat(let name):
            if let pile {
                showDragged(PileTimeline.moveMarker(name, to: s.time, schedule: pile))
            } else if let lane = timelineView.narration {
                // Carried down onto a word, the beat is cued on it.
                let onLane = timelineView.pointerOnNarration
                timelineView.narrationTarget = lane.target(at: s.time, onLane: onLane)
                showDragged(lane.drop(name, at: s.time, onLane: onLane, in: file))
            } else {
                showDragged(TimelineBeats.move(name, to: s.time, in: file))
            }
        case .still(let name): showDragged(Stills.move(name, by: s.time - held.from, in: file))
        case .poster: showDragged(Poster.move(by: s.time - held.from, in: file))
        case .go(let k): showDragged(Goes.move(k, by: s.time - held.from, in: file))
        case .shot(let name):
            // A shot starts on a word wherever the pointer is: the word under its time is the one it is cued on.
            let lane = timelineView.narration
            timelineView.narrationTarget = lane?.target(at: s.time, onLane: true)
            showDragged(TimelineShots.drop(name, at: s.time, lane: lane, in: file))
        case .end: showDragged(TimelineBeats.moveEnd(by: s.time - held.from, from: held.from, in: file))
        }
    }

    /// A row's eye or lock pressed: Hide or Show, Lock or Unlock, saved at once as one edit; the reason in a toast for a
    /// thing hidden or locked by its group.
    private func flag(_ key: Hiding.Key, of row: TimelineRow) {
        guard let file = doc.scene?.file, doc.failure == nil, drawing is Scene else { return }
        if row.shot != nil { return tell(.refusal("A shot is hidden or locked by its sprites: open its row")) }
        switch Hiding.toggle(key, of: row.address, in: file) {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let edit): perform(edit)
        }
    }

    /// A row dropped among its siblings: its entries moved in the file, one undo step, and it alone selected where
    /// it went.
    private func reorder(_ row: TimelineRow, to place: TimelineReordering.Place) {
        guard doc.settled({ [weak self] in self?.reorder(row, to: place) }) else { return }
        guard let file = doc.scene?.file, doc.failure == nil, drawing is Scene else { return }
        if refusedInState(.order) { return }
        pause()
        switch TimelineReordering.move(row, to: place, rows: timelineView.sceneRows, in: file) {
        case .failure(let refusal):
            tell(.refusal(refusal.message))
        case .success(let (edit, moved)):
            let note = Arranging.depthNote([row.address], in: file)
            doc.perform(edit) { [self] saved in
                guard saved else { return }
                selection = Selection([moved], scope: row.parent)
                part = nil
                if let layout { selection.resolve(in: layout) }
                showSelection()
                if let note { tell(.note(note)) }
            }
        }
    }

    // MARK: cut, copy and paste of a bar

    /// The bar of the act selected on the timeline, on its row.
    private var selectedBar: (bar: TimelineBar, row: TimelineRow)? {
        guard let part, case .act = part else { return nil }
        for row in timelineView.sceneRows {
            if let bar = (row.bars + row.gates).first(where: { part.names($0, on: row) }) { return (bar, row) }
        }
        return nil
    }

    /// The files on the pasteboard, where it holds file URLs and no bar's clip: what a paste on the window imports.
    private var pastedFiles: [URL]? {
        let pasteboard = NSPasteboard.general
        guard !doc.isCastMember, !(pasteboard.types ?? []).contains(NSPasteboard.PasteboardType(TimelineClipping.pasteboardType)),
              let files = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              !files.isEmpty else { return nil }
        return files
    }

    /// The row a paste writes on: the one thing selected.
    private var pasteRow: TimelineRow? {
        guard selection.addresses.count == 1 else { return nil }
        return timelineView.sceneRows.first { $0.address == selection.addresses[0] }
    }

    /// Edit ▸ Copy with an act selected: its table as TOML text, and under the private type its address and file.
    @objc func copy(_ sender: Any?) {
        guard let file = doc.scene?.file, drawing is Scene, let part, let (bar, _) = selectedBar else { return }
        switch TimelineClipping.copy(part, bar: bar, in: file) {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let clip):
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(clip.text + "\n", forType: .string)
            if case .act(let thing, _, _) = part, let address = part.actsRow(in: file)?.address ?? Optional(thing),
               let data = try? JSONEncoder().encode(TimelineClipping.Source(clip, address: address, file: doc.sceneURL)) {
                pasteboard.setData(data, forType: NSPasteboard.PasteboardType(TimelineClipping.pasteboardType))
            }
        }
    }

    /// Edit ▸ Cut: Copy, and the act deleted as Delete deletes it.
    @objc func cut(_ sender: Any?) {
        guard drawing is Scene, selectedBar != nil else { return }
        if refusedInState(.paste) { return }
        copy(sender)
        deleteSelection(sender)
    }

    /// Edit ▸ Paste with one thing selected: the act on the pasteboard written on its row at the playhead, one undo
    /// step, with a line in a toast for the act it replaced or the reason it writes nothing.
    @objc func paste(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.paste(sender) }) else { return }
        // Files pasted on the window, from the Finder, are imported; a bar's clip is pasted on its row.
        if let files = pastedFiles {
            return importFiles(files)
        }
        guard let file = doc.scene?.file, doc.failure == nil, let row = pasteRow, let scene = drawing as? Scene else { return }
        if refusedInState(.paste) { return }
        pause()
        let pasteboard = NSPasteboard.general
        let source = pasteboard.data(forType: NSPasteboard.PasteboardType(TimelineClipping.pasteboardType))
            .flatMap { try? JSONDecoder().decode(TimelineClipping.Source.self, from: $0) }
        let text = pasteboard.string(forType: .string) ?? source?.text ?? ""
        // The private type's lead holds while the text is what it copied.
        let lead = source.flatMap { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) == text.trimmingCharacters(in: .whitespacesAndNewlines) ? $0.lead : nil }
        let made = TimelineClipping.clip(text: text, lead: lead).flatMap { clip in
            TimelineClipping.paste(clip, on: row, at: timeline.time(of: playhead), beats: scene.schedule.beats, fps: scene.env.fps, in: file)
        }
        switch made {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let pasted):
            doc.perform(pasted.edit) { [self] saved in
                if saved, let note = pasted.note { tell(.note(note)) }
            }
        }
    }

    /// Timeline ▸ Add Beat at Playhead.
    @objc func addBeatAtPlayhead(_ sender: Any?) { addBeat(at: timeline.time(of: playhead)) }

    /// A beat added at `t`, named `beat` (or `beat2`, …), selected, and its name opened for typing.
    private func addBeat(at t: Double) {
        guard doc.settled({ [weak self] in self?.addBeat(at: t) }) else { return }
        guard drawing is Scene, !doc.isCastMember, let file = doc.scene?.file else { return }
        pause()
        let name = TimelineBeats.freshName(in: file)
        doc.perform(TimelineBeats.add(name, at: t)) { [self] saved in
            guard saved else { return }
            part = .beat(name)
            showSelection()
            DispatchQueue.main.async { [weak self] in self?.timelineView.editName(of: .beat(name)) }
        }
    }

    /// Timeline ▸ Add Still at Playhead: a still at the playhead's time, named `still` (or `still2`, …), selected,
    /// and its name opened for typing.
    @objc func addStillAtPlayhead(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.addStillAtPlayhead(sender) }) else { return }
        guard drawing is Scene, !isStill, let file = doc.scene?.file else { return }
        pause()
        let name = Stills.freshName(in: file)
        doc.perform(Stills.add(name, at: timeline.time(of: playhead))) { [self] saved in
            guard saved else { return }
            part = .still(name)
            showSelection()
            DispatchQueue.main.async { [weak self] in self?.timelineView.editName(of: .still(name)) }
        }
    }

    /// Score ▸ Set Poster Frame at Playhead: the frame an exported movie shows as its picture, written as the movie's
    /// `poster` at the playhead, a marker's name where the playhead stands on one.
    @objc func setPosterFrameAtPlayhead(_ sender: Any?) {
        guard drawing is Scene, !isStill, let file = doc.scene?.file else { return }
        perform(Poster.set(at: timeline.time(of: playhead), fps: timeline.fps, in: file))
    }

    /// The Score ruler's menu at the time right-clicked: Set Poster Frame Here, at that frame, and Clear Poster Frame.
    private func rulerMenu(at t: Double) -> NSMenu? {
        guard drawing is Scene, !isStill, !doc.isCastMember, doc.scene?.file != nil else { return nil }
        let menu = NSMenu()
        let set = NSMenuItem(title: "Set Poster Frame Here", action: #selector(setPosterFrameHere(_:)), keyEquivalent: "")
        set.target = self
        set.representedObject = t
        menu.addItem(set)
        let clear = NSMenuItem(title: "Clear Poster Frame", action: #selector(clearPosterFrame(_:)), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
        return menu
    }

    /// The ruler menu's Set Poster Frame Here: the poster at the frame right-clicked.
    @objc func setPosterFrameHere(_ sender: NSMenuItem) {
        guard drawing is Scene, !isStill, let file = doc.scene?.file, let t = sender.representedObject as? Double else { return }
        perform(Poster.set(at: timeline.time(of: timeline.frame(at: t)), fps: timeline.fps, in: file))
    }

    /// Score ▸ Clear Poster Frame: the movie's `poster` taken out, so an export shows whatever frame the Mac picks.
    @objc func clearPosterFrame(_ sender: Any?) {
        guard doc.scene?.file.flatMap(Poster.text(in:)) != nil else { return }
        perform(Poster.clear)
    }

    /// A still's name typed in its marker: Rename Still; or why not, in a toast.
    private func renameStill(_ old: String, to name: String?) {
        window?.makeFirstResponder(canvas)
        guard let name, name != old, let file = doc.scene?.file else { return }
        switch Stills.rename(old, to: name, in: file) {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let edit):
            perform(edit)
            if let now = doc.scene?.file, Stills.names(in: now).contains(name) {
                part = .still(name)
                showSelection()
            }
        }
    }

    /// A double-click on a thing's row: its name opened for typing over the row, or why it has none, in a toast.
    private func startRenaming(_ address: SceneFile.Address) {
        guard let file = doc.scene?.file else { return }
        if pile != nil { return tell(.refusal("A pile's windows are its own and take no names")) }
        if doc.isCastMember { return tell(.refusal("A cast member's shapes take no names: name its sprite in the movie that places it")) }
        if ShotSelection.isShot(address) { return tell(.refusal("A shot is named in the Shots tab")) }
        timelineView.editName(ofRow: address, as: Renaming.name(of: address, in: file) ?? "")
    }

    /// A thing's name typed, in its row or the inspector's Name field: Rename, every `in` and `on` that names it
    /// following, as one undo step, the selection on it where it now is; or why not, in a toast.
    private func rename(_ address: SceneFile.Address, to name: String) {
        guard let file = doc.scene?.file else { return }
        // The name it has, or none left empty, is no change.
        if (Renaming.name(of: address, in: file) ?? "") == name.trimmingCharacters(in: .whitespacesAndNewlines) { return }
        if selection.addresses != [address] { selection = Selection([address], scope: selection.scope) }
        run(Renaming.command(address, to: name, in: file, behaviors: drawing?.env.behaviorCatalog ?? BehaviorCatalog(folders: [])))
    }

    /// A beat's name typed in its marker: Rename Beat, every time that names it following; or why not, in a toast.
    private func renameBeat(_ old: String, to name: String?) {
        window?.makeFirstResponder(canvas)
        guard let name, name != old, let file = doc.scene?.file else { return }
        if pile != nil { return tell(.refusal("A pile's markers are its snap, until and fade, and keep their names")) }
        switch TimelineBeats.rename(old, to: name, in: file) {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let edit):
            perform(edit)
            if doc.scene?.file?.value(at: SceneFile.Address([.key("beats"), .key(name)])) != nil {
                part = .beat(name)
                showSelection()
            }
        }
    }

    /// The canvas and the timeline as the drawing has them, over a preview that was not saved.
    private func restoreTimeline() {
        canvas.image = cache[playhead] ?? canvas.image
        showOnion()
        showTimelineParts(of: drawing, file: doc.scene?.file)
        timelineView.previewLength(nil)
        showSelection()
        if cache[playhead] == nil { go(to: playhead) }
    }

    // MARK: nudging, and the commands that take whole shapes

    /// An arrow key with something selected: the selection moved one pixel, ten with Shift, saved at once. False with
    /// nothing selected, when the arrows are the transport's.
    private func nudge(_ dx: Int, _ dy: Int, shift: Bool) -> Bool {
        // With an act or a beat selected on the timeline, ← and → move it in time, saved at once.
        if let part, dx != 0, dy == 0 {
            guard doc.settled({ [weak self] in _ = self?.nudge(dx, dy, shift: shift) }) else { return true }
            guard let file = doc.scene?.file, doc.failure == nil else { return true }
            pause()
            let delta = Double(dx) * TimelineParts.step(shift: shift)
            switch pile.map({ PileTimeline.nudge(part, by: delta, schedule: $0) }) ?? TimelineParts.nudge(part, by: delta, rows: timelineView.sceneRows, in: file) {
            case .failure(let refusal): tell(.refusal(refusal.message))
            case .success(let edit): perform(edit)
            }
            return true
        }
        guard !selection.isEmpty, let layout, let file = doc.shownFile else { return false }
        pause()
        let step = shift ? 10.0 : 1.0
        // In point editing the arrows move the selected points.
        if let target = editing {
            guard !chosen.isEmpty else { return false }
            guard doc.settled({ [weak self] in _ = self?.nudge(dx, dy, shift: shift) }) else { return true }
            performPoints("Nudge Points", target.moving(chosen, dx: Double(dx) * step, dy: Double(dy) * step))
            return true
        }
        // While an edit settles, held arrows add up into one nudge, built from the movie it leaves.
        if !doc.settling.mayRunNow {
            let waiting = queuedNudge
            queuedNudge = ((waiting?.dx ?? 0) + Double(dx) * step, (waiting?.dy ?? 0) + Double(dy) * step)
            liveNudge = (liveNudge.dx + Double(dx) * step, liveNudge.dy + Double(dy) * step)
            showOverride(.move(dx: liveNudge.dx, dy: liveNudge.dy), of: selection.addresses, from: layout)
            if waiting == nil { doc.whenSettled { [weak self] in self?.nudgeQueued() } }
            return true
        }
        move(by: Double(dx) * step, Double(dy) * step, in: layout, file: file, shown: false)
        return true
    }

    /// The arrows pressed while an edit settled, as one nudge of their sum.
    private func nudgeQueued() {
        guard let sum = queuedNudge else { return }
        queuedNudge = nil
        guard !selection.isEmpty, let layout, let file = doc.shownFile else { return }
        move(by: sum.dx, sum.dy, in: layout, file: file, shown: true)
    }

    /// The selection moved by `dx` and `dy` pixels, saved at once as one Nudge, and set down there on the Stage
    /// at once unless it already is (`shown`: the arrows that waited showed their sum as they were pressed).
    private func move(by dx: Double, _ dy: Double, in layout: SceneLayout, file: SceneFile, shown: Bool) {
        switch Placing.edit(.move(dx: dx, dy: dy), of: selection.addresses, in: layout, file: file) {
        case .failure(let refusal):
            endOverride()
            tell(.refusal(refusal.message))
        case .success(let edit):
            if !shown {
                liveNudge = (liveNudge.dx + dx, liveNudge.dy + dy)
                showOverride(.move(dx: liveNudge.dx, dy: liveNudge.dy), of: selection.addresses, from: layout)
            }
            doc.perform(edit) { [weak self] saved in if !saved { self?.endOverride() } }
        }
    }

    /// A message in a toast, of the kind its sender names. A guide stands under its key until the press, or the
    /// pen's end, that takes it off.
    private func tell(_ toast: Toast) {
        toasts.post(toast.kind == .guide ? .guide(toast.text, key: .guide) : toast)
    }

    @objc func deleteSelection(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.deleteSelection(sender) }) else { return }
        // In point editing, Delete takes the selected points and never the shape.
        if let target = editing {
            guard !chosen.isEmpty else { return tell(.guide("Select the points to delete: click one, or drag across them")) }
            guard let outline = target.deleting(chosen) else { return tell(.refusal("That would leave the path no point: press Escape, then delete the shape")) }
            chosen = []
            return performPoints("Delete Points", outline)
        }
        if refusedInState(.delete) { return }
        // With an act or a beat selected on the timeline, Delete takes that and never the shape.
        if let part, doc.scene?.file != nil { return remove(part: part) }
        if let file = doc.scene?.file, let refusal = Hiding.refusal(changing: selection.addresses, in: file) { return tell(.refusal(refusal.message)) }
        run(Arranging.delete(selection.addresses).map { ($0, []) })
    }

    /// An act or a marker of the timeline removed as one undo step, the selection off it; or why not, in a toast.
    private func remove(part: TimelinePart) {
        guard doc.settled({ [weak self] in self?.remove(part: part) }) else { return }
        guard let file = doc.scene?.file else { return }
        pause()
        switch pile != nil ? .failure(PileTimeline.unremovable) : TimelineParts.remove(part, in: file) {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let edit):
            doc.perform(edit) { [self] saved in
                guard saved else { return }
                self.part = nil
                showSelection()
            }
        }
    }

    @objc func duplicateSelection(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.duplicateSelection(sender) }) else { return }
        guard let file = doc.scene?.file else { return }
        if refusedInState(.duplicate) { return }
        run(Arranging.duplicate(selection.addresses, in: file))
    }

    /// Edit ▸ Convert to Paths: the selected text written as a group of paths, one a glyph, as one undo step, and
    /// the group selected. A font whose file restricts it is refused, and a toast says which font and why.
    @objc func convertToPaths(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.convertToPaths(sender) }) else { return }
        guard !doc.isCastMember, let file = doc.scene?.file, let drawing, let text = Outlining.text(selection.addresses, in: file) else { return }
        if refusedInState(.convert) { return }
        pause()
        do {
            let (edit, group, report) = try Outlining.convert(text, in: file, drawing: drawing)
            performSelecting(edit, group) { [self] saved in
                if saved { tell(.done(report, partial: report.contains("not carried:"))) }
            }
        } catch {
            tell(.failure("\(error)"))
        }
    }

    /// Edit ▸ Convert to Pen Path: the selected text written by hand given its pen path, a hidden path it traces,
    /// as one undo step, with the text kept selected so its pen path shows. A font whose file restricts it is
    /// refused, and a toast says which font and why.
    @objc func convertToPenPath(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.convertToPenPath(sender) }) else { return }
        guard !doc.isCastMember, let file = doc.scene?.file, let drawing, let text = Outlining.handText(selection.addresses, in: file, drawing: drawing) else { return }
        if refusedInState(.convert) { return }
        pause()
        do {
            let (edit, kept, report) = try Outlining.convertToPen(text, in: file, drawing: drawing)
            performSelecting(edit, kept) { [self] saved in
                if saved { tell(.done(report)) }
            }
        } catch {
            tell(.failure("\(error)"))
        }
    }

    @objc func bringToFront(_ sender: Any?) { arrange(.bringToFront) }
    @objc func bringForward(_ sender: Any?) { arrange(.bringForward) }
    @objc func sendBackward(_ sender: Any?) { arrange(.sendBackward) }
    @objc func sendToBack(_ sender: Any?) { arrange(.sendToBack) }

    private func arrange(_ order: Arranging.Order) {
        guard doc.settled({ [weak self] in self?.arrange(order) }) else { return }
        guard let file = doc.scene?.file else { return }
        if refusedInState(.order) { return }
        if let refusal = Hiding.refusal(changing: selection.addresses, in: file) { return tell(.refusal(refusal.message)) }
        run(Arranging.arrange(order, selection.addresses, in: file), note: Arranging.depthNote(selection.addresses, in: file))
    }

    /// A command's edit saved, and the selection on the entries where the command put them; `note`, where given, told
    /// once it is saved.
    private func run(_ result: Result<(Edit, [SceneFile.Address]), Placing.Refusal>, note: String? = nil) {
        guard !selection.isEmpty else { return }
        pause()
        switch result {
        case .failure(let refusal):
            tell(.refusal(refusal.message))
        case .success(let (edit, next)):
            let scope = selection.scope
            doc.perform(edit) { [self] saved in
                guard saved else { return }
                selection = Selection(next, scope: scope)
                part = nil
                if let layout { selection.resolve(in: layout) }
                showSelection()
                if let note { tell(.note(note)) }
            }
        }
    }

    // MARK: inserting

    /// Insert ▸ a kind, from the menu bar or the toolbar: a new shape at the frame's center, last in
    /// the file so it draws over everything, and selected. A picture is chosen first; canceling inserts nothing.
    @objc func insertShape(_ sender: Any?) {
        let kind = (sender as? NSMenuItem)?.representedObject as? String ?? (sender as? DocumentToolbar.Button)?.kind
        guard let kind, let drawing else { return }
        if refusedInState(.insert) { return }
        if let why = Inserting.refusal(kind, bindings: drawing.env.bindings) { return tell(.refusal(why)) }
        switch kind {
        case "path":
            startPen()
        case "picture":
            guard let scene = doc.sceneURL, let window else { return }
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.image]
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
        guard doc.settled({ [weak self] in self?.insert(kind, given) }) else { return }
        guard let file = doc.scene?.file, let drawing else { return }
        // In a cast member the shape is written in the cast member's own space, and with no `end`, which is the scene's.
        if doc.isCastMember {
            if let (edit, address) = layout.flatMap({ CastMemberDocument.insert(kind, in: file, layout: $0, given: given) }) { performSelecting(edit, address) }
            return
        }
        // In a movie with shots it goes into the shot the playhead is in, at the middle of that shot's space.
        guard let target = insertTarget(at: given.at) else { return }
        let made = Inserting.edit(kind, in: file, width: drawing.env.width, height: drawing.env.height,
                                  until: drawing.until, frames: drawing.frames, still: drawing.isStill, given: given,
                                  list: target.list, center: target.list.shot == nil ? nil : target.at)
        if let (edit, address) = made { performSelecting(edit, address) }
    }

    /// Makes an edit that adds a thing at `address`, and selects it; `then` hears whether the edit was saved.
    private func performSelecting(_ edit: Edit, _ address: SceneFile.Address, then: ((Bool) -> Void)? = nil) {
        pause()
        doc.perform(edit) { [self] saved in
            if saved {
                // The new shape is selected at the top level, whatever group was entered.
                selection = Selection([address])
                part = nil
                if let layout { selection.resolve(in: layout) }
                showSelection()
            }
            then?(saved)
        }
    }

    // MARK: the cast

    /// Whether the scene can take a cast member, a picture or a style now: it reads, it is a file of shapes, and nothing is
    /// exporting.
    private var takesDrops: Bool {
        doc.failure == nil && doc.scene?.file != nil && drawing is Scene && exporting == nil && !doc.isCastMember && doc.state == nil
    }

    /// The command an action gives that a state refuses (`StateFields`), or nil for one it allows.
    private func stateCommand(_ action: Selector?) -> StateFields.Command? {
        switch action {
        case #selector(insertShape(_:)), #selector(insertCastMember(_:) as (Any?) -> Void): return .insert
        case #selector(deleteSelection(_:)): return .delete
        case #selector(duplicateSelection(_:)): return .duplicate
        case #selector(bringToFront(_:)), #selector(bringForward(_:)), #selector(sendBackward(_:)), #selector(sendToBack(_:)): return .order
        case #selector(paste(_:)), #selector(cut(_:)): return .paste
        case #selector(convertToPaths(_:)), #selector(convertToPenPath(_:)): return .convert
        case #selector(saveSelectionAsCastMember(_:)): return .saveAsCastMember
        default: return nil
        }
    }

    /// Whether a state refuses `command`, a toast saying why where it does.
    private func refusedInState(_ command: StateFields.Command) -> Bool {
        guard let why = StateFields.refusal(command, in: doc.state) else { return false }
        tell(.refusal(why))
        return true
    }

    /// Whether the movie is blank (`Development.isBlank`), read once for each reading of the movie: what a drop does
    /// and whether the window invites an import both turn on it.
    private var blank: Bool {
        if let blankRead { return blankRead }
        guard !doc.isCastMember, let scene = doc.sceneURL, let file = doc.scene?.file else { return false }
        let read = Development.isBlank(scene: scene, file: file, shots: drawing?.shots)
        blankRead = read
        return read
    }
    private var blankRead: Bool?

    /// What files dragged over `surface` of the window do: taken unless the movie is exporting, the window outlined
    /// while the movie is blank, and dropped by the one router (`DropRouting`).
    private func fileDrop(on surface: DropRouting.Surface) -> UnderlingFileDrop {
        UnderlingFileDrop(over: { [weak self] _ in
            guard let self, !self.doc.isCastMember, self.doc.sceneURL != nil, DropRouting.takes(exporting: self.exporting != nil) else { return [] }
            self.dropTarget.isHidden = !self.blank
            return .copy
        }, drop: { [weak self] sender in
            guard let self else { return false }
            self.dropTarget.isHidden = true
            return self.dropped(sender.draggingPasteboard, at: sender.draggingLocation, on: surface)
        }, exited: { [weak self] in self?.dropTarget.isHidden = true })
    }

    /// A drop on the window: files from the Cast or the Finder, each going where the router sends it from `surface`.
    /// A cast member, a style, a movie or a picture already cast is placed where it is dropped, and on a blank movie
    /// only a file Liven writes is; every other file is imported, all together. A file to place while the movie cannot
    /// take one is refused in a toast, and the rest still land.
    private func dropped(_ pasteboard: NSPasteboard, at point: NSPoint, on surface: DropRouting.Surface) -> Bool {
        guard !doc.isCastMember, DropRouting.takes(exporting: exporting != nil) else { return false }
        // A drop from the Finder leaves the Finder active: Liven comes forward, so a question the drop asks is seen.
        if #available(macOS 14.0, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
        window?.makeKeyAndOrderFront(nil)
        guard let files = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              !files.isEmpty, let scene = doc.sceneURL else { return false }
        // A cast member or a picture goes where it is dropped on the frame, and to the frame's center from anywhere else.
        let p = canvas.convert(point, from: nil)
        // A thing dropped on the frame goes on the picture plane under the pointer, which a camera's ray finds.
        let at: CGPoint? = canvas.frameRect.contains(p) ? {
            let q = canvas.scenePoint(p)
            guard let layout else { return q }
            return layout.inPlane(x: Double(q.x), y: Double(q.y)).map { CGPoint(x: $0.x, y: $0.y) }
        }() : nil
        let library = Settings().library
        let blank = self.blank
        let placed = files.filter { DropRouting.fate(of: $0, on: surface, blank: blank, scene: scene, library: library) == .placed }
        for file in placed {
            if doc.state != nil, refusedInState(.insert) { break }
            guard takesDrops else {
                tell(.refusal("`\(file.lastPathComponent)` is placed only while the movie reads; fix what the toast says first."))
                break
            }
            take(file, at: at)
        }
        let imported = files.filter { !placed.contains($0) }
        if !imported.isEmpty { importFiles(imported) }
        return true
    }

    /// A file placed: a cast member or a picture is used, a style is named, and anything else is refused in a toast with
    /// its line. A font or a drawing is imported.
    private func take(_ file: URL, at point: CGPoint?) {
        switch Dropping.read(file, library: Settings().library) {
        case .castMember(let castMember):
            insertCastMember(castMember, at: point)
        case .picture(let image):
            insertPicture(image, at: point)
        case .font, .drawing:
            importFiles([file])
        case .style(let style):
            guard let scene = doc.sceneURL else { return }
            pause()
            perform(Dropping.style(style, in: scene, styles: Settings().stylesFolder))
        case .refused(let why):
            tell(.refusal(why))
        }
    }

    /// Insert ▸ Cast Member: a use of the cast member the item names, at the center of the frame.
    @objc func insertCastMember(_ sender: Any?) {
        if refusedInState(.insert) { return }
        if let castMember = (sender as? NSMenuItem)?.representedObject as? URL { insertCastMember(castMember, at: nil) }
    }

    /// Insert ▸ Cast Member itself, which only opens its submenu: an action so that this window can hide it.
    @objc func castMembersMenu(_ sender: Any?) {}

    /// The cast member file a lone selected use is of, and the use: what Edit Cast Member opens. None for a use of a built-in,
    /// which has no file to edit.
    private var castMemberOfSelection: (file: URL, use: SceneFile.Address)? {
        guard !doc.isCastMember, selection.addresses.count == 1, let scene = doc.sceneURL, let file = doc.scene?.file,
              let name = Params.castMember(of: selection.addresses[0], in: file, drawing: drawing) else { return nil }
        let source = Params.source(of: name, sceneAt: scene, props: drawing?.env.props, styles: Settings().stylesFolder)
        return Cast.builtInName(of: source) == nil ? (source, selection.addresses[0]) : nil
    }

    /// Edit ▸ Edit Cast Member, and the button of a use's inspector: the cast member of the selected use opened in a window of
    /// its own, drawn in this scene with that use's `with`.
    @objc func editCastMember(_ sender: Any?) {
        guard let scene = doc.sceneURL, let castMember = castMemberOfSelection else { return }
        (NSApp.delegate as? AppDelegate)?.openCastMember(castMember.file, in: CastMemberDocument.Setting(scene: scene, use: castMember.use))
    }

    /// A cast member's window says in its subtitle that it is one, and how many scenes of its folder use it.
    private func showSubtitle() {
        guard let window else { return }
        let subtitle = doc.isCastMember ? (doc.sceneURL.map { CastMemberDocument.subtitle(for: $0) } ?? "Cast Member") : ""
        guard subtitle != window.subtitle else { return }
        // A subtitle makes the title bar taller and the window with it; what it adds is measured, so the size kept
        // for the next window is the one a window without it would have, and cast member windows do not grow one by one.
        let chrome = window.frame.height - window.contentLayoutRect.height
        window.subtitle = subtitle
        window.layoutIfNeeded()
        subtitleHeight += window.frame.height - window.contentLayoutRect.height - chrome
    }

    /// How much taller the subtitle has made the window's title bar.
    private var subtitleHeight: CGFloat = 0

    func windowDidBecomeMain(_ notification: Notification) { showSubtitle() }

    /// Make Cast for Script…: one prepared prompt sent in this scene's own conversation, over the scene's script or
    /// narration, or over a text file chosen here when it has neither, which changes nothing in its `[narration]`.
    /// The assistant lists what the script names and draws the missing members only once the list is confirmed.
    /// The cast annotations in the script are read against the cast first, and a script with a wrong one is sent
    /// nowhere: its problems are said, each with its line.
    @objc func makeCastForScript(_ sender: Any?) {
        commitScript()
        guard !doc.isCastMember, let scene = doc.sceneURL, let window else { return }
        let cast = CastList.read(scene: scene, library: Settings().library, styles: Settings().stylesFolder)
        func send(_ script: CastForScript.Script) throws {
            sendPrompt(CastForScript.prompt(script, annotations: try CastForScript.annotations(in: script.text, cast: cast),
                                            shots: drawing?.shots.map { ShotRows.rows(of: $0) } ?? []))
        }
        do {
            if let script = try CastForScript.script(for: scene) { return try send(script) }
        } catch {
            return say("\(error)")
        }
        let panel = NSOpenPanel()
        panel.message = "Choose the script to make the cast for. The movie's narration is not changed."
        panel.allowedContentTypes = [.text]
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, let file = panel.url else { return }
            do { try send(try CastForScript.script(chosen: file)) } catch { self.say("\(error)") }
        }
    }

    /// Check Transcription…: one prepared prompt sent in this movie's own conversation over the script made from its
    /// take, which asks for the likely mistranscriptions as a list and makes each fix as an edit of the script once
    /// the list is confirmed. Offered only where the words were heard from a take; a movie with heard words and no
    /// script yet gets the script made from them first, as the Script would make it.
    @objc func checkTranscription(_ sender: Any?) {
        commitScript()
        guard !doc.isCastMember, let scene = doc.sceneURL else { return }
        guard TranscriptionCheck.offered(scene: scene) else { return say(TranscriptionCheck.refusal) }
        makeOwedScript()
        guard let file = doc.scriptFile, let text = doc.scriptCommitted else { return say(TranscriptionCheck.refusal) }
        let named = ((try? NarrationSettings.read(scene: scene)) ?? nil)?.script ?? file.lastPathComponent
        sendPrompt(TranscriptionCheck.prompt(script: text, named: named))
    }

    /// Make Shots for Script…: one prepared prompt sent in this scene's own conversation, over the scene's script
    /// or narration, or over a text file chosen here, which goes with the prompt and so becomes the scene's narration,
    /// since a shot's cue quotes it. Where the file does not say how the video is shot, that is asked once. The
    /// assistant writes the shots and stops; with shots already there it keeps them, and with shots selected it
    /// proposes again for their stretch alone. Nothing is sent while a request runs, since a prompt that waits
    /// drops its script.
    @objc func makeShotsForScript(_ sender: Any?) {
        commitScript()
        guard !doc.isCastMember, let scene = doc.sceneURL, let file = doc.scene?.file, let window else { return }
        guard !doc.isPrompting else { return say(ShotsForScript.waiting) }
        if let refusal = ShotsForScript.refusal(for: file) { return say(refusal) }
        do {
            if let script = try CastForScript.script(for: scene) { return askShoot(for: script, attachments: []) }
        } catch {
            return say("\(error)")
        }
        let panel = NSOpenPanel()
        panel.message = ShotsForScript.choosing
        panel.allowedContentTypes = [.text]
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, let chosen = panel.url else { return }
            do {
                let text = try CastForScript.script(chosen: chosen).text
                // The sheet is still going away, and the next one waits for it.
                DispatchQueue.main.async {
                    self.askShoot(for: CastForScript.Script(text: text, source: .narration(chosen.lastPathComponent)),
                                  attachments: [Attachment(kind: .text, url: chosen)])
                }
            } catch {
                self.say("\(error)")
            }
        }
    }

    /// The shots Make Shots for Script… proposes again: where the Script shows with prose selected, the shots under
    /// the selection, else the shots selected.
    private func shotsToPropose() -> [String] {
        let selection = scriptPane.script.textView.selectedRange()
        if scriptShown, selection.length > 0, let place = scriptPlace {
            let under = place.shots(under: selection)
            if !under.isEmpty { return under }
        }
        return shotSelection.names
    }

    /// Asks how the video is shot where the file does not say, then sends the shots' prompt.
    private func askShoot(for script: CastForScript.Script, attachments: [Attachment]) {
        guard let file = doc.scene?.file, let window else { return }
        let send: (Shots.Shoot) -> Void = { [weak self] shoot in
            guard let self else { return }
            guard !self.doc.isPrompting else { return self.say(ShotsForScript.waiting) }
            let shots = self.drawing?.shots
            self.sendPrompt(ShotsForScript.prompt(script: script, shoot: shoot, about: shots?.about,
                                                      rows: shots.map { ShotRows.rows(of: $0) } ?? [],
                                                      scenes: shots.map(ShotRows.scenes(of:)) ?? [], selected: self.shotsToPropose()),
                            attachments: attachments)
        }
        guard ShotsForScript.needsShoot(file) else { return send(ShotsForScript.shoot(in: file) ?? .camera) }
        let alert = NSAlert()
        alert.messageText = "How is this video shot?"
        alert.informativeText = "To camera, a shot is the speaker, a full-frame drawing, a split beside the speaker, an overlay over them, a drawing with the speaker in a window, or footage from elsewhere. A voice-over has no camera, so every shot is a graphic or footage."
        alert.addButton(withTitle: "To Camera")
        alert.addButton(withTitle: "Voice-Over")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: window) { response in
            switch response {
            case .alertFirstButtonReturn: send(.camera)
            case .alertSecondButtonReturn: send(.voiceOver)
            default: break
            }
        }
    }

    /// One use of the cast member at `cast-member`, at a point of the frame or its center, selected. The scene's own copy is
    /// made first where it has none; where it has one of that name, that is the one used, and a toast says so. A
    /// built-in is used by name, with nothing copied.
    private func insertCastMember(_ castMember: URL, at point: CGPoint?) {
        guard doc.settled({ [weak self] in self?.insertCastMember(castMember, at: point) }) else { return }
        guard takesDrops, let scene = doc.sceneURL, let file = doc.scene?.file, let drawing else { return }
        do {
            var notice: Toast?
            let own: URL
            let taking = try Library.take(castMember, into: scene)
            switch taking {
            case .own(let url, let said):
                own = url
                notice = said.isEmpty ? nil : .note(said)
            case .copy(let copy):
                guard Asking.replace("Copy `\(copy.name)` beside this movie?", copy.differing) else { return }
                try copy.perform()
                own = copy.destination
                if !copy.left.isEmpty { notice = .done("`\(copy.name)` was copied without: " + copy.left.joined(separator: "; ") + ".", partial: true) }
            case .builtIn:
                own = castMember
            }
            let settings = Settings()
            let motion = try Dropping.motion(of: own, in: scene, styles: settings.stylesFolder, behaviors: settings.library?.folder(.behaviors), bingo: settings.library?.folder(.bingo))
            guard let target = insertTarget(at: point.map { (x: Double($0.x), y: Double($0.y)) }) else { return }
            let (edit, address) = Dropping.use(of: taking.name, at: target.at, in: file, until: drawing.until, frames: drawing.frames,
                                               still: drawing.isStill, motion: motion, list: target.list)
            performSelecting(edit, address) { [self] saved in
                if saved, let notice { tell(notice) }
            }
        } catch {
            tell(.failure("\(error)"))
        }
    }

    /// One `picture` shape of the image at `image`, at a point of the frame or its center, last and selected. An
    /// image from outside the scene's folder is copied into `pictures/` beside it first; where that has a picture of
    /// the name, that is the one used, and a toast says so.
    private func insertPicture(_ image: URL, at point: CGPoint?) {
        guard doc.settled({ [weak self] in self?.insertPicture(image, at: point) }) else { return }
        guard takesDrops, let scene = doc.sceneURL, let file = doc.scene?.file, let drawing else { return }
        do {
            var notice: Toast?
            let taking = try Dropping.take(picture: image, into: scene)
            switch taking {
            case .own(_, let said):
                notice = said.isEmpty ? nil : .note(said)
            case .copy(let copy):
                guard Asking.replace("Copy `\(copy.name)` beside this movie?", copy.differing) else { return }
                try copy.perform()
            }
            let pixels = NSImageRep(contentsOf: taking.file).map { Double($0.pixelsWide) }
            guard let target = insertTarget(at: point.map { (x: Double($0.x), y: Double($0.y)) }),
                  let (edit, address) = Dropping.use(ofPicture: taking.file, pixels: pixels, at: target.at, in: file, scene: scene, width: drawing.env.width,
                                                     height: drawing.env.height, until: drawing.until, frames: drawing.frames, still: drawing.isStill,
                                                     list: target.list) else { return }
            performSelecting(edit, address) { [self] saved in
                if saved, let notice { tell(notice) }
            }
        } catch {
            tell(.failure("\(error)"))
        }
    }

    /// A font file taken beside the scene, into its `fonts/`, unless it is there already. A lone `text` shape
    /// selected is then set in its first face; with none selected, `insert` adds a line of text in that face at the
    /// center of the frame, and without it a toast says the names its faces go by.
    private func insertFont(_ font: URL, at point: CGPoint?, insert: Bool) {
        guard doc.settled({ [weak self] in self?.insertFont(font, at: point, insert: insert) }) else { return }
        guard takesDrops, let scene = doc.sceneURL, let file = doc.scene?.file, let drawing else { return }
        var said: Toast?
        var taken = font
        if font.standardizedFileURL.deletingLastPathComponent() != Cast.fontsFolder(of: scene).standardizedFileURL {
            switch Dropping.onPanel(font: font, into: Cast.fontsFolder(of: scene), part: LibraryPanel.Part.scene.title) {
            case .nothing(let why):
                // The scene's own of that name is the one used; anything else is refused with its line.
                let own = Cast.fonts(of: scene).first { $0.name == font.deletingPathExtension().lastPathComponent }
                guard let own else { return tell(.refusal(why)) }
                taken = own.file
            case .copy(let copy):
                guard Asking.replace("Copy `\(copy.name)` beside this movie?", copy.differing) else { return }
                do { try copy.perform() } catch { return tell(.failure("\(error)")) }
                taken = copy.destination
                said = .done(Dropping.added(font: copy, to: LibraryPanel.Part.scene.title))
            }
        }
        guard let face = Cast.faces(of: taken).first?.name else { return tell(.refusal("\(taken.lastPathComponent) holds no face that reads.")) }
        if let one = selection.addresses.count == 1 ? selection.addresses[0] : nil, FieldValue.kind(of: one, in: file) == "text" {
            perform(FieldValue.set("font", named: "Font", to: face, of: one))
        } else if insert {
            let at = point.map { (x: Double($0.x), y: Double($0.y)) }
            guard let target = insertTarget(at: at),
                  let (edit, address) = Dropping.use(ofFont: face, at: target.list.shot == nil ? at : target.at, in: file, width: drawing.env.width,
                                                     height: drawing.env.height, until: drawing.until, frames: drawing.frames, still: drawing.isStill,
                                                     list: target.list) else { return }
            performSelecting(edit, address)
        } else {
            said = said ?? .note(Cast.fontUse(taken))
        }
        if let said { tell(said) }
    }

    // MARK: Import

    /// File ▸ Import…: files chosen in a sheet, several at once, each imported as what it is.
    @objc func importFile(_ sender: Any?) {
        guard !doc.isCastMember, doc.sceneURL != nil, doc.failure == nil, let window else { return }
        let panel = NSOpenPanel()
        panel.message = Importing.panelMessage
        panel.allowedContentTypes = [.image, .movie, .audio, .text, .svg, .font]
            + [.rtf, .pdf, .folder]
            + [UTType("net.daringfireball.markdown"), UTType(filenameExtension: "md"), UTType(filenameExtension: "doc"),
               UTType(filenameExtension: "docx"), UTType(filenameExtension: "srt"), UTType(filenameExtension: "vtt")].compactMap { $0 }
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.prompt = "Import"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            self?.importFiles(panel.urls)
        }
    }

    /// What Next?: the Import prompt with no file, asking what comes next for the movie as it stands.
    @objc func whatNext(_ sender: Any?) {
        importFiles([])
    }

    /// Compact Conversation, from Edit or a click on CONTEXT: the conversation summarized with no focus.
    @objc func compactConversation(_ sender: Any?) {
        compact(focus: "")
    }

    /// The one path every door to Compact Conversation takes, `/compact` with its focus among them. Refused, in the
    /// bar, while a request runs or before the conversation has a turn.
    private func compact(focus: String) {
        commitScript()
        if let refusal = Compacting.refusal(prompting: doc.isPrompting, transcript: doc.transcript) { return tell(.refusal(refusal)) }
        doc.compact(focus: focus) { [weak self] in self?.showPrompt() }
    }

    /// The one entry every door to Import calls: File ▸ Import…, a drop, a paste, the strip and What Next?. A folder
    /// is its files (`ImportSet.expand`); each file is sorted by what it is and the set resolved to one take and one
    /// script (`ImportSet.resolve`); a font or an SVG drawing lands in the Internal Cast at once, a file Liven writes
    /// or none of the kinds is named in a toast without stopping the rest, and what is left goes to the document, a
    /// script or a take to be made the narration and a picture, a document or a video to be read and proposed about.
    /// With no connection the by-rule landings are all an import does: a narration's turn ends on Open Script and Set Up AI…, and the bar names the rest.
    func importFiles(_ files: [URL], typed: String = "") {
        commitScript()
        guard !doc.isCastMember, doc.sceneURL != nil else { return }
        guard !doc.isPrompting else {
            waitingImport += files
            return tell(.note(Importing.waiting))
        }
        Task { @MainActor [weak self] in
            var sorted: [ImportSet.File] = []
            for file in ImportSet.expand(files) { sorted.append(await Importing.file(of: file)) }
            let set = ImportSet.resolve(sorted)
            self?.importSorted(set.files.map { ($0.url, $0.kind) }, leftOut: set.leftOut, asked: !files.isEmpty, typed: typed)
        }
    }

    /// The sorted files imported: what lands by rule landed now, the rest handed to the document in one turn.
    private func importSorted(_ files: [(url: URL, kind: Importing.Kind)], leftOut: [ImportSet.LeftOut], asked: Bool, typed: String) {
        guard !doc.isPrompting else {
            waitingImport += files.map(\.url)
            return tell(.note(Importing.waiting))
        }
        var narration: [Attachment] = []
        var read: [(url: URL, kind: Importing.Kind)] = []
        var unknown: [String] = [], said: [String] = []
        for (url, kind) in files {
            switch kind {
            case .font: insertFont(url, at: nil, insert: false)
            case .drawing: addDrawing(url)
            case .script: narration.append(Attachment(kind: .text, url: url))
            case .take: narration.append(Attachment(kind: .audio, url: url))
            case .picture, .document, .video: read.append((url, kind))
            case .liven: said.append(Importing.liven(name: url.lastPathComponent))
            case .other: unknown.append(url.lastPathComponent)
            }
        }
        // What was not imported is said once, in one line, and stops nothing else.
        if !unknown.isEmpty { said.append(Importing.refused(names: unknown)) }
        if !leftOut.isEmpty { said.append(ImportSet.report(leftOut)) }
        let refused = said.count > (leftOut.isEmpty ? 0 : 1)
        let say = { (more: String?) in
            let line = (said + [more].compactMap { $0 }).joined(separator: " ")
            if !line.isEmpty { self.tell(refused ? .refusal(line) : .note(line)) }
        }
        // Files that all landed by rule, or were refused, are the whole of the import.
        if asked, narration.isEmpty, read.isEmpty { return say(nil) }
        let propose = connectionReady == true
        let names = (read.isEmpty ? narration.map(\.url) : read.map(\.url)).map(\.lastPathComponent)
        guard propose || !narration.isEmpty else { return say(Importing.noConnection(names: names)) }
        doc.importing(read, narration: narration, typed: typed, propose: propose, context: promptContext(for: typed),
                      standing: { [weak self] in self?.standing() ?? (Development(), nil, CastForScript.Annotations()) }) { [weak self] in self?.showPrompt() }
        // With no connection the turn ends on its next step's buttons; the bar names only what was read and not proposed about.
        say(propose || read.isEmpty ? nil : Importing.noConnection(names: names))
    }

    /// Where the movie stands as it is now: what the Import prompt states, read when the import is asked.
    private func standing() -> Document.Standing {
        guard let scene = doc.sceneURL, let file = doc.scene?.file else { return (Development(), nil, CastForScript.Annotations()) }
        let cast = CastList.read(scene: scene, library: Settings().library, styles: Settings().stylesFolder)
        let development = Development.read(scene: scene, file: file, shots: drawing?.shots, cast: cast)
        let script = (try? CastForScript.script(for: scene)) ?? nil
        let annotations = script.flatMap { try? CastForScript.annotations(in: $0.text, cast: cast) } ?? CastForScript.Annotations()
        return (development, script?.text, annotations)
    }

    /// An SVG drawing converted into paths and written into the Internal Cast's `props/` as a cast member, the bar
    /// saying to drag it onto the Stage and what the conversion could not carry.
    private func addDrawing(_ svg: URL) {
        guard let scene = doc.sceneURL else { return }
        let props = Library.propsFolder(of: scene)
        switch Dropping.onPanel(drawing: svg, intoProps: props, part: Cast.internalPart) {
        case .nothing(let why):
            tell(.refusal(why))
        case .castMember(let text, let to, let report):
            do {
                try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
                try text.write(to: to, atomically: true, encoding: .utf8)
                let left = report.range(of: "not carried:").map { "Not carried:" + report[$0.upperBound...] } ?? ""
                tell(.done(Importing.addedDrawing(name: to.deletingPathExtension().lastPathComponent, report: left), partial: !left.isEmpty))
            } catch {
                tell(.failure("\(error)"))
            }
        }
    }

    /// Arrange ▸ Save Selection as Cast Member…: what is selected written as a cast member beside the scene under a name, and
    /// one use of it left where the selection stood, as one edit. With Add to Shared the cast member is copied to the library too.
    @objc func saveSelectionAsCastMember(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.saveSelectionAsCastMember(sender) }) else { return }
        guard let file = doc.scene?.file, let scene = drawing as? Scene, !selection.isEmpty else { return }
        if refusedInState(.saveAsCastMember) { return }
        do {
            // A selection that cannot be a cast member is refused before a name is asked for.
            _ = try CastMemberSaving(named: "member", of: selection.addresses, in: file, drawn: scene)
            let library = Settings().library
            guard let typed = Asking.name("Save Selection as Cast Member", detail: "The selection becomes a cast member in `props` beside the movie, and one sprite of it takes its place.",
                                          start: "", button: "Save", option: ("Add to External Cast", library != nil)) else { return }
            let saving = try CastMemberSaving(named: typed.name, of: selection.addresses, in: file, drawn: scene)
            if saving.replaces, !Asking.replace("Replace the cast member `\(saving.name)`?", [saving.file]) { return }
            try saving.write()
            performSelecting(saving.edit, saving.use) { [self] saved in
                guard saved else { return }
                var notes = [saving.notice].compactMap { $0 }
                if !saving.left.isEmpty { notes.append("Saved without: " + saving.left.joined(separator: "; ") + ".") }
                do {
                    if typed.option, let library {
                        let copy = try library.add(saving.file)
                        if !copy.isCurrent, Asking.replace("Replace `\(saving.name)` in the library?", copy.differing) { try copy.perform() }
                    }
                } catch {
                    return tell(.failure("\(error)"))
                }
                if !notes.isEmpty { tell(saving.left.isEmpty ? .note(notes.joined(separator: " ")) : .done(notes.joined(separator: " "), partial: true)) }
            }
        } catch {
            tell(.failure("\(error)"))
        }
    }

    // MARK: playing

    private func play() {
        // Play shows the scene in time: a state's picture gives way to it.
        if doc.state != nil { chooseState(nil) }
        // A drawing still baking plays once it is in.
        if doc.baking.running, doc.version != shown {
            doc.playWhenBaked()
            return
        }
        // A still has nothing to play.
        guard drawing != nil, !isStill, !playing, exporting == nil else { return }
        // Inside a shot, Play starts where the playhead is in it, and at its first frame from outside it or from
        // its last.
        let range = playRange
        if let range {
            if !range.contains(playhead) || playhead == range.upperBound { go(to: range.lowerBound) }
        } else if !loop && playhead == timeline.last {
            go(to: 0)
        }
        clock = PlayClock(timeline: timeline, start: playhead, loop: loop, range: range)
        clockStart = CACurrentMediaTime()
        anchored = false
        startSound()
        // The clock is looked at once for each refresh of the display, in step with it, so every frame is up for
        // the same number of refreshes; a timer of its own drifts across the refreshes and now and then is not.
        // The link is the window's, not the canvas's: a hidden view's link never fires, and the Script hides it.
        if #available(macOS 14, *) {
            let link = (window?.contentView ?? canvas).displayLink(target: self, selector: #selector(refreshed(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        } else {
            let timer = Timer(timeInterval: Self.tick, repeats: true) { [weak self] _ in self?.advance(now: CACurrentMediaTime()) }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
        canvas.onion = nil
        updateTransport()
    }

    private func pause() {
        let wasPlaying = playing
        shotOnce = false
        stretchOnce = nil
        timer?.invalidate()
        timer = nil
        if #available(macOS 14, *) { (link as? CADisplayLink)?.invalidate() }
        link = nil
        clock = nil
        stopSound()
        updateTransport()
        // The inspector held still while the scene played: it catches up with where the playhead stopped.
        if wasPlaying {
            tellInspector(layout)
            // Onion skin's ghosts are drawn while the scene stands still.
            if onionSkin {
                showOnion()
                pump()
            }
        }
    }

    /// A refresh of the display while playing: the frame for the moment it will be on the glass. The clock is set at
    /// the first refresh so that the scene's frames turn over midway between refreshes, never at one, where the same
    /// frame would be up for one refresh and then for three.
    @available(macOS 14, *)
    @objc private func refreshed(_ link: CADisplayLink) {
        phase = max(link.targetTimestamp - link.timestamp, 0) / 2
        if !anchored {
            anchored = true
            clockStart = link.targetTimestamp - phase
        }
        advance(now: link.targetTimestamp)
    }

    /// One look at the clock while playing, at `now`.
    private func advance(now: CFTimeInterval) {
        guard let clock else { return }
        let playing = sound?.isPlaying == true ? sound?.currentTime : nil
        let sounding = SoundClock(clock: clock, takeStart: soundStart, map: takeMap)
        var (f, ended) = sounding.frame(takeTime: playing, wall: now - clockStart)
        // The take is silent across time a shot adds: it stops where that time begins, the wall clock runs across
        // it, and the take starts again where it ends.
        var turned = false
        switch sounding.turn(playhead: f, takeTime: playing, sounding: playing != nil) {
        case .carryOn: break
        case .intoGap(let first):
            // Past the frames being played, their end comes first, and the frame above is the answer.
            if clock.span.contains(first) {
                (f, ended) = (first, false)
                turned = true
            }
        case .outOfGap: turned = true
        }
        if turned || (loop && f < playhead) {
            // Round to the start again, or across a turn: the clock and the take begin afresh at the frame.
            self.clock = PlayClock(timeline: clock.timeline, start: f, loop: loop, range: clock.range)
            clockStart = now - phase
            if f != playhead { go(to: f) }
            return startSound()
        }
        if f != playhead { go(to: f) }
        if ended { pause() }
    }

    /// The narration's take started at the playhead's time, where there is one, it is not muted and the playhead is
    /// within it; its own clock then drives the frames.
    private func startSound() {
        stopSound()
        guard !Settings().narrationMuted, let url = doc.narrationBlock?.take else { return }
        if sound?.url != url { sound = try? AVAudioPlayer(contentsOf: url) }
        guard let sound, let t = SoundClock.takeTime(of: playhead, in: timeline, takeLength: sound.duration, map: takeMap) else { return }
        sound.currentTime = t
        guard sound.play() else { return }
        soundStart = t
    }

    private func stopSound() {
        sound?.stop()
        soundStart = nil
    }

    // MARK: the Playback menu

    @objc func togglePlayback(_ sender: Any?) {
        playing ? pause() : play()
    }

    @objc func toggleLoop(_ sender: Any?) {
        loop.toggle()
        if let clock {
            // The clock restarts from here, under the new rule.
            self.clock = PlayClock(timeline: clock.timeline, start: playhead, loop: loop, range: clock.range)
            clockStart = CACurrentMediaTime()
            startSound()
        }
        updateTransport()
    }

    /// Play Shot Only: Play runs inside the chosen shot and Loop repeats it. A scene that is playing goes on from
    /// the playhead under the new rule, inside the shot or through the whole video.
    @objc func togglePlayShotOnly(_ sender: Any?) {
        playShotOnly.toggle()
        if let clock {
            let range = playRange
            if let range, !range.contains(playhead) { go(to: range.lowerBound) }
            self.clock = PlayClock(timeline: clock.timeline, start: playhead, loop: loop, range: range)
            clockStart = CACurrentMediaTime()
            startSound()
        }
        shotsPanel.show(playShotOnly: playShotOnly, enabled: chosenShot != nil)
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
        if item.action == #selector(zoomIn(_:)) || item.action == #selector(zoomOut(_:)) || item.action == #selector(zoomToFit(_:)) {
            // The Stage's, while it is up; Zoom to Fit's Shift-Z is a capital Z in text.
            if item.action == #selector(zoomToFit(_:)), window?.firstResponder is NSText { return false }
            return !canvas.isHidden && drawing != nil
        }
        if item.action == #selector(toggleSidebar(_:)) {
            item.title = sidebar.isHidden ? "Show Sidebar" : "Hide Sidebar"
            return true
        }
        if item.action == #selector(chooseSidebarTab(_:)) {
            let tab = (item.representedObject as? Int).flatMap(SidebarTab.init(rawValue:))
            item.state = !sidebar.isHidden && tab == sidebar.tab ? .on : .off
            // A cast member has no shots, so its window has no Shots.
            item.isHidden = tab == .shots && doc.isCastMember
            return !item.isHidden
        }
        if item.action == #selector(toggleInspector(_:)) {
            item.title = inspector.isHidden ? "Show Property Inspector" : "Hide Property Inspector"
            return true
        }
        if item.action == #selector(toggleTimeline(_:)) {
            item.title = timelineView.folded ? "Expand Score" : "Collapse Score"
            // A still's window has no Score to expand.
            return !isStill
        }
        if item.action == #selector(showWindowPart(_:)) {
            // A still's window has no Score and no transport; Format holds the behaviors only while a sprite is chosen.
            switch (item.representedObject as? Int).flatMap(WindowPart.init(rawValue:)) {
            case .score, .controlPanel: return !isStill
            case .shots, .script:
                item.isHidden = doc.isCastMember
                return !doc.isCastMember
            case .storyboard:
                item.isHidden = doc.isCastMember
                return storyboarded
            case .audition:
                item.isHidden = !AuditionWords.offered(isCastMember: doc.isCastMember)
                return !item.isHidden
            default: return true
            }
        }
        if item.action == #selector(toggleInvisibles(_:)) {
            item.state = UnderlingInvisibles.shown ? .on : .off
            return !doc.isCastMember
        }
        if item.action == #selector(toggleOnionSkin(_:)) {
            item.state = onionSkin ? .on : .off
            return drawing != nil && !isStill
        }
        if item.action == #selector(switchDayNight(_:)) {
            // Titled by the way it would switch; with no twin to switch to it stays as it was and is disabled.
            if doc.isCastMember, let setting = doc.castMember {
                guard CastMemberDocument.grounds(in: setting) != nil else { return false }
                item.title = CastMemberDocument.isNight(doc.look, in: setting) ? "Switch to Day" : "Switch to Night"
                return exporting == nil
            }
            let writable = DocumentFields.unwritable(file: doc.scene?.file, drawing: doc.scene?.drawing, failure: doc.failure) == nil
            guard !doc.isCastMember, writable, let file = doc.scene?.file,
                  let pair = Styling.twins(in: file, styles: Settings().stylesFolder) else { return false }
            item.title = pair.currentIsDay ? "Switch to Night" : "Switch to Day"
            return exporting == nil
        }
        if item.action == #selector(chooseRulerUnits(_:)) {
            item.state = item.representedObject as? String == timelineView.units.rawValue ? .on : .off
            return !isStill
        }
        if exporting != nil { return false }
        // A state does not add, remove or reorder things: those commands wait for Rest. Delete in point editing
        // takes points, which a state holds in its `d`.
        if let command = stateCommand(item.action), !(command == .delete && editing != nil), !StateFields.allows(command, in: doc.state) { return false }
        switch item.action {
        case #selector(togglePlayback(_:)):
            item.title = playing ? "Pause" : "Play"
            if isStill { return false }
        case #selector(toggleLoop(_:)):
            item.state = loop ? .on : .off
        case #selector(togglePlayShotOnly(_:)):
            item.state = playShotOnly ? .on : .off
            return chosenShot != nil
        case #selector(stepBackward(_:)), #selector(stepForward(_:)), #selector(goToStart(_:)), #selector(goToEnd(_:)):
            // While text is being typed, in the prompt or in a field of the inspector, the arrows, Home and End are
            // the text's: they move the insertion point, and neither step the playhead nor nudge the selection.
            if window?.firstResponder is NSText { return false }
        case #selector(mentionSelection(_:)):
            // The Script's selection, put into the prompt.
            return scriptShown && !doc.isCastMember && scriptPane.script.textView.selectedRange().length > 0
        case #selector(insertFile(_:)):
            // Files linked in the prompt, while it takes typing.
            return (prompt.field as? NSTextView)?.isEditable ?? false
        case #selector(insertShotNote(_:)):
            // In the Script of a movie, which shots are made in.
            return scriptShown && !doc.isCastMember && scriptPane.script.textView.isEditable
        case #selector(makeAllShotsFromComments(_:)):
            // Where the script asks for a shot the movie lacks.
            return doc.failure == nil && !pendingShots.isEmpty
        case #selector(previousShotHead(_:)), #selector(nextShotHead(_:)):
            // In the Script, among the heads of a movie with shots.
            return scriptShown && !scriptHeads.isEmpty
        case #selector(newShot(_:)):
            // In the Script at its caret, a movie's first shot among them; elsewhere a split at the playhead.
            return NewShot.enabled(inScript: scriptShown, reads: doc.failure == nil, hasFile: doc.scene?.file != nil,
                                   isCastMember: doc.isCastMember, hasShots: drawing?.shots != nil)
        case #selector(newSilentShot(_:)):
            // In the Script between two shots or inside one; elsewhere after the chosen shot.
            return NewShot.silentEnabled(inScript: scriptShown, reads: doc.failure == nil, hasFile: doc.scene?.file != nil,
                                         isCastMember: doc.isCastMember, hasShots: drawing?.shots != nil)
        case #selector(addBeatAtPlayhead(_:)), #selector(addStillAtPlayhead(_:)):
            // Both are markers of the ruler, which a still's window does not have.
            // A cast member file holds no beats and no stills: they are the scene's.
            return doc.failure == nil && doc.scene?.file != nil && drawing is Scene && !isStill && !doc.isCastMember
        case #selector(setPosterFrameAtPlayhead(_:)), #selector(setPosterFrameHere(_:)):
            // A movie's poster is one of its frames, which a still's window and a cast member do not have; the item's
            // tip says where the poster stands now.
            guard doc.failure == nil, let file = doc.scene?.file, drawing is Scene, !isStill, !doc.isCastMember else { return false }
            item.toolTip = Poster.text(in: file).map { "The poster frame is at \($0)" }
            return true
        case #selector(clearPosterFrame(_:)):
            return doc.failure == nil && !doc.isCastMember && doc.scene?.file.flatMap(Poster.text(in:)) != nil
        case #selector(exportMovie(_:)), #selector(exportFrames(_:)):
            // One frame makes no movie and no folder of frames; Export Frame is its export.
            return drawing.map(Exporting.moves) ?? false
        case #selector(exportStills(_:)):
            return drawing.map { !Exporting.stills(of: $0).isEmpty } ?? false
        case #selector(exportShots(_:)):
            return drawing?.shots != nil && doc.scene?.file?.url != nil && exporting == nil
        case #selector(exportStoryboard(_:)):
            return drawing?.shots != nil && doc.scene?.file?.url != nil
        case #selector(setBoardFrameAtPlayhead(_:)):
            return doc.failure == nil && doc.scene?.file != nil && drawing?.shots != nil
        case #selector(insertShape(_:)):
            guard doc.failure == nil, doc.scene?.file != nil, let drawing, drawing is Scene else { return false }
            let kind = item.representedObject as? String ?? ""
            let why = Inserting.refusal(kind, bindings: drawing.env.bindings)
            item.toolTip = why ?? ShapeKinds.all.first { $0.name == kind }?.summary
            return why == nil
        case #selector(insertCastMember(_:) as (Any?) -> Void):
            return takesDrops
        case #selector(castMembersMenu(_:)):
            item.isHidden = doc.isCastMember
            return takesDrops
        case #selector(checkTranscription(_:)):
            item.isHidden = doc.isCastMember
            guard !doc.isCastMember, let scene = doc.sceneURL, doc.failure == nil, !doc.isPrompting else { return false }
            return TranscriptionCheck.offered(scene: scene)
        case #selector(makeCastForScript(_:)), #selector(makeShotsForScript(_:)):
            item.isHidden = doc.isCastMember
            return !doc.isCastMember && doc.sceneURL != nil && doc.failure == nil && !doc.isPrompting
        case #selector(editCastMember(_:)):
            return castMemberOfSelection != nil
        case #selector(saveSelectionAsCastMember(_:)):
            return takesDrops && !selection.isEmpty
        case #selector(importFile(_:)):
            return !doc.isCastMember && doc.sceneURL != nil && doc.failure == nil
        case #selector(whatNext(_:)):
            return !doc.isCastMember && doc.sceneURL != nil && !doc.isPrompting
        case #selector(clearTranscript(_:)):
            return !doc.isPrompting && !doc.transcript.turns.isEmpty
        case #selector(compactConversation(_:)):
            return Compacting.enabled(prompting: doc.isPrompting, transcript: doc.transcript) && Settings().connection != nil
        case #selector(showAISettings(_:)):
            return window?.attachedSheet == nil && Settings().connection != nil
        case #selector(copy(_:)), #selector(cut(_:)):
            return doc.failure == nil && doc.scene?.file != nil && selectedBar != nil
        case #selector(paste(_:)):
            if pastedFiles != nil { return doc.sceneURL != nil && !doc.isPrompting }
            let types = NSPasteboard.general.types ?? []
            return doc.failure == nil && doc.scene?.file != nil && pasteRow != nil
                && (types.contains(.string) || types.contains(NSPasteboard.PasteboardType(TimelineClipping.pasteboardType)))
        case #selector(convertToPaths(_:)):
            guard doc.failure == nil, !doc.isCastMember, let file = doc.scene?.file else { return false }
            return Outlining.text(selection.addresses, in: file) != nil
        case #selector(convertToPenPath(_:)):
            guard doc.failure == nil, !doc.isCastMember, let file = doc.scene?.file else { return false }
            return Outlining.handText(selection.addresses, in: file, drawing: drawing) != nil
        case #selector(resetToRest(_:)):
            return doc.failure == nil && doc.state != nil && !overridden.isDisjoint(with: selection.addresses)
        case #selector(deleteSelection(_:)), #selector(duplicateSelection(_:)),
             #selector(bringToFront(_:)), #selector(bringForward(_:)), #selector(sendBackward(_:)), #selector(sendToBack(_:)):
            if item.action == #selector(deleteSelection(_:)), part != nil { return doc.failure == nil && doc.scene?.file != nil }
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
    private var sceneName: String { doc.sceneURL?.deletingPathExtension().lastPathComponent ?? "Movie" }

    /// The whole scene as a movie, in the format its panel says: ProRes 4444 with alpha until another is chosen,
    /// and after that the one the last export used.
    @objc func exportMovie(_ sender: Any?) {
        guard drawing != nil, let window else { return }
        pause()
        let panel = savePanel()
        let choice = MovieFormatView(Settings().movieFormat, for: panel)
        panel.accessoryView = choice
        panel.nameFieldStringValue = "\(sceneName).\(choice.format.fileExtension)"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            let format = choice.format
            Settings().movieFormat = format
            self?.export(to: url, heading: "Exporting \(url.lastPathComponent)") { drawing, url, progress in
                try writeMovie(drawing, to: url, format: format, progress: progress)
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

    /// The Size and Background of a frame's export, as the last export left them.
    private func exportOptions(for drawing: Drawing) -> ExportOptionsView {
        ExportOptionsView(Settings().exportOptions, width: drawing.env.width, height: drawing.env.height, hasGround: Exporting.hasGround(drawing.env.style))
    }

    /// The frame on screen as one PNG, at the size and with or without the ground its panel says. On a frame one of
    /// the scene's stills names, it is that still, at its own time and offered under its name.
    @objc func exportFrame(_ sender: Any?) {
        guard let drawing, let window else { return }
        pause()
        let stills = Exporting.stills(of: drawing)
        let t = Stills.still(onFrame: playhead, of: stills, fps: drawing.env.fps)?.time ?? timeline.time(of: playhead)
        let panel = savePanel()
        let choices = exportOptions(for: drawing)
        panel.accessoryView = choices
        panel.delegate = choices
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = Exporting.name(scene: sceneName, frame: playhead, stills: stills, fps: drawing.env.fps)
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            let options = choices.options
            Settings().exportOptions = options
            guard let self else { return }
            let written = self.exportDrawing()
            self.drawQueue.async {
                let result = Result { try autoreleasepool { try Exporting.write(written(), at: t, options: options, to: url) } }
                DispatchQueue.main.async {
                    if case .failure(let error) = result { self.alert("The frame was not exported.", error) }
                }
            }
        }
    }

    /// Every still of the scene as a PNG under its name, into a folder, with the options Export Frame has.
    @objc func exportStills(_ sender: Any?) {
        guard let drawing, let window else { return }
        pause()
        let panel = NSOpenPanel()
        panel.directoryURL = doc.fileURL?.deletingLastPathComponent()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Export"
        panel.message = "The stills are written into this folder, one PNG each, named for the movie and the still."
        let choices = exportOptions(for: drawing)
        panel.accessoryView = choices
        panel.isAccessoryViewDisclosed = true
        panel.delegate = choices
        let scene = sceneName
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            let options = choices.options
            Settings().exportOptions = options
            self?.export(to: url, heading: "Exporting the stills to \(url.lastPathComponent)", counting: "still") { drawing, url, progress in
                try Exporting.writeStills(drawing, scene: scene, options: options, to: url, progress: progress)
            }
        }
    }

    /// A movie with shots written out for an editor into a folder: the shots' movies, the shot list and the animatic, as
    /// the panel's checkboxes choose, read from the scene as edited. Asks once before replacing files, writes on the
    /// draw queue under a sheet with a bar and Cancel, and ends on the engine's report.
    @objc func exportShots(_ sender: Any?) {
        guard drawing?.shots != nil, let file = doc.scene?.file, let scene = file.url, let window, exporting == nil else { return }
        pause()
        let settings = Settings()
        let panel = savePanel()
        panel.nameFieldStringValue = ExportShots.folderName(scene: sceneName)
        panel.message = "The shots are written into a folder of this name."
        let choices = ShotsOptionsView(settings.shotsChoices)
        panel.accessoryView = choices
        panel.delegate = choices
        let text = file.text, options = doc.options, name = sceneName
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let folder = panel.url, let self else { return }
            let chosen = choices.choices
            settings.shotsChoices = chosen
            let sheet = ExportSheet(heading: ExportShots.heading(scene: name))
            self.exporting = sheet
            window.beginSheet(sheet)
            let flag = sheet.flag
            func ended(_ error: Error?) {
                window.endSheet(sheet)
                self.exporting = nil
                if let error, !(error is CancellationError) { self.alert("The shots were not exported.", error) }
            }
            // Reading the shots and its slates takes a moment too, so it is done under the sheet.
            self.drawQueue.async {
                let made = Result { try ExportShots.export(text: text, at: scene, into: folder, choices: chosen, options: options) }
                DispatchQueue.main.async {
                    let export: ShotsExport
                    switch made {
                    case .failure(let error): return ended(error)
                    case .success(let made): export = made
                    }
                    if flag.stopped { return ended(nil) }
                    if let question = ExportShots.question(export) {
                        let alert = NSAlert()
                        alert.messageText = question.message
                        alert.informativeText = question.detail
                        alert.addButton(withTitle: "Replace")
                        alert.addButton(withTitle: "Cancel")
                        guard alert.runModal() == .alertFirstButtonReturn else { return ended(nil) }
                    }
                    self.drawQueue.async {
                        let result = Result {
                            try autoreleasepool {
                                try export.run { done, total in
                                    DispatchQueue.main.async { sheet.progress(done: done, total: total) }
                                    return !flag.stopped
                                }
                            }
                        }
                        DispatchQueue.main.async {
                            switch result {
                            case .failure(let error): ended(error)
                            case .success(let report):
                                ended(nil)
                                let shown = BatchReportWindow(title: "Export Shots", heading: report.summary, lines: report.lines, out: folder)
                                shown.center()
                                shown.makeKeyAndOrderFront(nil)
                                self.shotsReport = shown
                            }
                        }
                    }
                }
            }
        }
    }

    /// A movie's storyboard as one picture, the engine's sheet `liven storyboard` writes, read from the scene as
    /// edited on the draw queue; a movie with shots with a broken shot is refused with that shot's reason.
    @objc func exportStoryboard(_ sender: Any?) {
        guard drawing?.shots != nil, let file = doc.scene?.file, let scene = file.url, let window else { return }
        pause()
        let panel = savePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = ExportStoryboard.fileName(scene: sceneName)
        let text = file.text, options = doc.options
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let out = panel.url, let self else { return }
            self.drawQueue.async {
                let result = Result { try autoreleasepool { try ExportStoryboard.write(text: text, at: scene, options: options, to: out) } }
                DispatchQueue.main.async {
                    if case .failure(let error) = result { self.alert("The storyboard was not exported.", error) }
                }
            }
        }
    }

    /// The drawing an export writes. The Stage shows a movie's camera shots as cards, and an export does not:
    /// a movie with shots is drawn again from the file in hand without them, and any other scene is the drawing on screen.
    /// A movie with shots with a broken shot is refused with that shot's reason (`SceneLoad.exportable`).
    /// What it reads is taken here, on the main thread, and the drawing made by the closure, which the export runs on
    /// its draw queue, so a movie with shots is read again there and not before the export's sheet shows.
    private func exportDrawing() -> () throws -> Drawing {
        guard let drawing else { return { throw LoadFailure("there is no movie to export") } }
        guard drawing.shots != nil, let file = doc.scene?.file else { return { try SceneLoad.exportable(drawing) } }
        let options = doc.options
        return { try SceneLoad.exportable(SceneLoad.draw(file, with: options, cards: false).get().drawing) }
    }

    /// Runs `write` on the draw queue under a sheet with a bar and Cancel, for the drawing on screen now, less the
    /// camera's cards.
    private func export(to url: URL, heading: String, counting noun: String = "frame", _ write: @escaping (Drawing, URL, @escaping WriteProgress) throws -> Void) {
        guard let shown = self.drawing, let window, exporting == nil else { return }
        pause()
        let exported = exportDrawing()
        let sheet = ExportSheet(heading: heading, counting: noun)
        // The cards an export leaves out are never hidden things, so the drawing on screen counts them.
        sheet.note = Hiding.exportNote(hidden: [(shown as? Scene)?.schedule.hiddenCount ?? 0])
        exporting = sheet
        window.beginSheet(sheet)
        let flag = sheet.flag
        drawQueue.async { [weak self] in
            let result = Result {
                try autoreleasepool {
                    try write(exported(), url) { done, total in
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
        prompt.show(doc.transcript, running: doc.isPrompting, ready: connectionReady, queued: queue.count)
        // The Audition keeps each picture while the assistant writes, and says what is refused once it has finished.
        auditionPane.holding = doc.isPrompting
        showInvitation()
        showChip()
        // The request ended: the next prompt that waited on it goes.
        if !doc.isPrompting, connectionReady == true, let next = queue.next() { sendPrompt(next) }
        // Or the files that waited on it are imported.
        if !doc.isPrompting, !waitingImport.isEmpty {
            let files = waitingImport
            waitingImport = []
            importFiles(files)
        }
    }

    /// The invitation, while the movie is blank, saved or not, and its conversation has no turn.
    private func showInvitation() {
        prompt.invite(!doc.isCastMember && Importing.invites(blank: blank, turns: doc.transcript.turns.count))
    }

    /// The document was saved, or renamed: the invitation goes once the movie has a file.
    override func synchronizeWindowTitleWithDocumentName() {
        super.synchronizeWindowTitleWithDocumentName()
        showInvitation()
    }

    /// The entry's chip: the connection in use over the model, effort and mode the scene's next prompt runs with.
    private func showChip() {
        let settings = Settings()
        guard let kind = settings.connection else { return prompt.showChip(header: "", summary: "") }
        let ai = doc.aiSettings(for: kind)
        let summary = kind == .claudeCode ? ai.summary(in: settings.claudeModels) : ai.summary(in: settings.apiModels, mode: false)
        prompt.showChip(header: AIPanelText.chipHeader(kind), summary: summary)
    }

    /// The chip was pressed, or View ▸ AI Settings… (⌃⌘I) chosen: the panel in a sheet, for this scene's conversation;
    /// OK keeps what it says.
    @objc func showAISettings(_ sender: Any?) { configureAI() }

    private func configureAI() {
        let settings = Settings()
        guard let window, window.attachedSheet == nil, let kind = settings.connection else { return }
        let catalog = kind == .claudeCode ? settings.claudeModels : settings.apiModels
        let sheet = AIConfigSheet(value: doc.aiSettings(for: kind), catalog: catalog, kind: kind)
        aiSheet = sheet
        sheet.begin(on: window) { [weak self] chosen in
            guard let self else { return }
            self.aiSheet = nil
            if let chosen { self.doc.setAISettings(chosen, for: kind) }
            self.showChip()
        }
    }

    /// A prompt sent while a request runs waits its turn behind it; one with attachments is never queued.
    private func sendPrompt(_ text: String, attachments: [Attachment] = [], prepared: String? = nil) {
        // `/compact`, with a focus after it, is Compact Conversation; typed while a request runs it waits its turn.
        if attachments.isEmpty, prepared == nil, let focus = Compacting.focus(of: text) {
            if doc.isPrompting {
                queue.add(text)
                return showPrompt()
            }
            prompt.sent()
            return compact(focus: focus)
        }
        commitScript()
        // Files on the strip sent with nothing typed are an import; with words, a script or a take and pictures go
        // with them as ever, and a document or a video is imported with the words carried as the user's.
        if !attachments.isEmpty, !doc.isCastMember, prepared == nil {
            let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let imported = attachments.contains { $0.kind == .file || ($0.kind == .audio && Attaching.isVideo($0.url)) }
            if said.isEmpty || imported {
                prompt.sent()
                return importFiles(attachments.map(\.url), typed: said)
            }
        }
        // A `#` mention that names nothing, or a link the connection cannot send, is said now, and nothing is sent:
        // the text goes back into the entry, which the entry emptied as it sent, so it can be fixed there. A queued
        // prompt is read again as it is sent. Every mention is read with the links blanked, so a `#`, `!` or `&` in a
        // path is never one.
        let bare = PromptLinks.blanked(text)
        let mentions: [String]
        let links: PromptLinks.Sent
        do {
            mentions = try scriptMentions(in: bare)
            links = try PromptLinks.read(text, connection: Settings().connection ?? .claudeCode)
        } catch {
            if prompt.draft.isEmpty { prompt.draft = text }
            // In the window's bar, which stands over the Script as over the Stage.
            return tell(.refusal("\(error)"))
        }
        if doc.isPrompting {
            queue.add(text)
            showPrompt()
            return
        }
        prompt.sent()
        var context = promptContext(for: bare)
        // A cast member's assistant only draws, so the motion a sentence names is not told it.
        if !doc.isCastMember, let completion = motionCompletion {
            let frame = drawing.map { (w: $0.env.width, h: $0.env.height) }
            context.motions = MotionMentions.definitions(in: bare, catalog: completion.catalog, behaviors: completion.behaviors, frame: frame)
        }
        if let fonts = fontCompletion { context.fonts = FontMentions.definitions(in: bare, fonts: fonts) }
        context.script = mentions
        context.scriptSelected = scriptSelected
        context.links = links.files
        context.boards = boardPictures(in: bare)
        auditioning(&context)
        // A kept mention of lines reaches the model as the lines it names as the script stands; the transcript keeps
        // the prompt as typed.
        let sent = prepared ?? (doc.isCastMember ? nil : ScriptMentions.plain(text, script: doc.scriptCommitted))
        doc.send(text, sent: sent, attachments: attachments, context: context) { [weak self] in self?.showPrompt() }
    }

    /// A choice the assistant proposed was pressed: what Liven carries out for it is done first, a script or take made
    /// the narration as an attachment of the prompt is, or a picture copied into the Internal Cast, and then the choice
    /// is sent as the next prompt, the transcript showing its label. A press while a request runs is refused, as is one
    /// whose landing's file Liven no longer holds.
    private func chose(_ id: String, _ choice: Proposal.Choice, of proposal: Proposal) {
        if doc.isPrompting { return tell(.refusal(Proposal.busy)) }
        let sent = proposal.sent(choice)
        guard Proposal.hadLanding(id) else { return sendPrompt(choice.label, prepared: sent) }
        guard let landing = choice.landing, let path = choice.file, FileManager.default.fileExists(atPath: path) else {
            return tell(.refusal(Proposal.lost))
        }
        let file = URL(fileURLWithPath: path)
        switch landing {
        case .narration:
            Task { @MainActor [weak self] in
                guard let attachment = await Attaching.attachment(for: file), Narrating.narrates([attachment]) else {
                    self?.tell(.refusal("`\(file.lastPathComponent)` is not a script or a take, so it was not made the narration."))
                    return
                }
                self?.sendPrompt(choice.label, attachments: [attachment], prepared: sent)
            }
        case .cast:
            guard let scene = doc.sceneURL else { return }
            do {
                let taking = try Dropping.take(picture: file, into: scene)
                if case .copy(let copy) = taking {
                    guard Asking.replace("Copy `\(copy.name)` beside this movie?", copy.differing) else { return }
                    try copy.perform()
                }
                let now = FilePaths.path(to: taking.file, from: scene)
                sendPrompt(choice.label, prepared: sent + " The picture is now `\(now)`, from the movie's folder.")
            } catch {
                tell(.refusal("\(error)"))
            }
        }
    }

    /// While the Audition is up and holds members, a prompt is the audition's: the context names the roster and its
    /// picture, the pane's first rows with both halves, stands in for the Stage's frame. A built-in's copy beside the
    /// movie is made first, so the file the request names is there to edit. With another editor up, nothing changes.
    private func auditioning(_ context: inout PromptContext) {
        guard !doc.isCastMember, editorUp == .audition, !audition.members.isEmpty else { return }
        do { try audition.copyBuiltIns() } catch { tell(.failure("A built-in's copy was not made beside the movie: \(error)")) }
        context.auditioned = audition.auditioned
        context.selection = []
        context.state = nil
        context.frame = auditionPane.picture(rowsUpTo: PromptContext.auditionPictured)
            .flatMap { $0.cgImage(forProposedRect: nil, context: nil, hints: nil) }
            .flatMap { PromptFrame.png($0, longest: PromptContext.auditionLongest) }
    }

    /// The board pictures of the shots the prompt names whole, each the frame its Storyboard board shows, drawn with
    /// its ground at the prompt frame's size and named by the shot; none for a broken shot, one with no frame of its
    /// own, or a cast member's window.
    private func boardPictures(in text: String) -> [PromptContext.Reference] {
        guard !doc.isCastMember, let drawing, let storyboard = drawing.storyboard else { return [] }
        let scale = min(1, Double(PromptFrame.longest) / Double(max(drawing.env.width, drawing.env.height, 1)))
        return ScriptMentions.pictured(in: text, shots: drawing.shots).compactMap { name in
            guard let board = storyboard.boards.first(where: { $0.name == name }), board.broken == nil, let time = board.time,
                  let image = try? drawing.image(at: time, scale: scale, ground: true),
                  let data = PromptFrame.png(image) else { return nil }
            return PromptContext.Reference(name: name, picture: data)
        }
    }

    /// The prompt's completions, made again as the scene or the library changes: `!` over the scene's moves and
    /// behaviors as it draws now (its own, the library's and the built-ins) and the curves, `&` over the faces a scene
    /// may name, and `#` over the cast, which the provider reads from its folders as it is asked, beside the script and
    /// the shots.
    private func showMotionCompletion() {
        let library = Settings().library?.folder(.moves)
        let behaviorsFolder = Settings().library?.folder(.behaviors), bingo = Settings().library?.folder(.bingo)
        let scene = doc.isCastMember ? nil : doc.sceneURL
        let catalog = drawing?.env.catalog
            ?? MotionCatalog(folders: (scene.map { [Library.movesFolder(of: $0)] } ?? []) + (library.map { [$0] } ?? []))
        let behaviors = drawing?.env.behaviorCatalog
            ?? BehaviorCatalog(folders: (scene.map { [Library.behaviorsFolder(of: $0)] } ?? []) + (behaviorsFolder.map { [$0] } ?? []))
        let completion = MotionCompletion(catalog: catalog, behaviors: behaviors, scene: scene, moves: library,
                                          behaviorsFolder: behaviorsFolder, bingo: bingo)
        motionCompletion = completion
        prompt.completion = completion
        let cast = CastCompletion(scene: scene, library: Settings().library, style: scene == nil ? nil : doc.scene?.file.map { Styling.current(in: $0, drawing: drawing) },
                                  styles: Settings().stylesFolder, carrying: castCompletion)
        castCompletion = cast
        scriptPane.castCompletion = doc.isCastMember ? nil : cast
        let fonts = FontCompletion(scene: scene, library: Settings().library)
        fontCompletion = fonts
        prompt.fontCompletion = fonts
        let roots = fileRoots()
        if let files = fileCompletion {
            files.roots = roots
        } else {
            fileCompletion = UnderlingFileCompletion(roots: roots)
        }
        prompt.fileCompletion = fileCompletion
        showScriptCompletion()
    }

    /// The folders `@` searches, in order, each once: the scene's own folder (none for an untitled scene, whose file
    /// is a draft), the folders of the files its `refer` names, and the library; a cast member's window searches its
    /// own folder and the library.
    private func fileRoots() -> [UnderlingFileRoot] {
        var folders: [URL] = []
        if let file = doc.fileURL { folders.append(file.deletingLastPathComponent()) }
        if !doc.isCastMember, let scene = doc.sceneURL {
            folders += Referring.named(by: scene).map { $0.deletingLastPathComponent() }
        }
        if let library = Settings().library?.folder { folders.append(library) }
        var seen = Set<String>()
        return folders.map(\.standardizedFileURL).filter { seen.insert($0.path).inserted }.map { UnderlingFileRoot(url: $0) }
    }

    /// A mention chip of a sent prompt clicked: the Script for the script; its lines selected and shown for lines, a
    /// section or a quote; the shots selected on the Storyboard, or the Stage where the scene has none, for a shot, a
    /// run or a part; a member's file opened as a linked file opens; and where what it named is gone, a toast says so.
    private func openMention(_ written: String) {
        let cast = CastList.read(scene: doc.sceneURL, library: Settings().library, styles: Settings().stylesFolder)
        commitScript()
        guard let target = ScriptMentions.target(of: written, script: doc.scriptCommitted, shots: drawing?.shots, cast: cast) else { return }
        switch target {
        case .script:
            show(editor: .script)
        case .lines(let lines):
            show(editor: .script)
            guard let script = doc.scriptCommitted, let first = ScriptAnnotating.range(ofLine: lines.lowerBound, in: script),
                  let last = ScriptAnnotating.range(ofLine: lines.upperBound, in: script) else { return }
            let range = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
            scriptPane.script.textView.setSelectedRange(range)
            scriptPane.script.reveal(range, placement: .third)
            window?.makeFirstResponder(scriptPane.script.textView)
        case .shots(let names):
            select(shots: names)
            show(editor: storyboarded ? .storyboard : .stage)
            if storyboarded { storyboardPane.show(selected: names) }
        case .member(let name):
            guard let file = cast.entries.first(where: { $0.name == name })?.file else { return }
            openLink(file)
        case .gone(let why):
            NSSound.beep()
            tell(.refusal(why))
        }
    }

    /// A link chip in the transcript clicked: a scene opened as a document, a cast member as Edit Cast Member opens one
    /// with this window's scene as its setting, and anything else as the Finder would; a file gone beeps and says so.
    private func openLink(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            NSSound.beep()
            return tell(.refusal("`\(url.lastPathComponent)` is not there now."))
        }
        switch LinkOpening.target(of: url) {
        case .scene:
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
                if let error { NSAlert(error: error).runModal() }
            }
        case .castMember:
            let scene = doc.isCastMember ? nil : doc.sceneURL
            (NSApp.delegate as? AppDelegate)?.openCastMember(url, in: CastMemberDocument.Setting(scene: scene))
        case .other:
            NSWorkspace.shared.open(url)
        }
    }

    /// Edit ▸ Insert File…: files chosen in a sheet, linked at the prompt's caret with the assistant shown.
    @objc func insertFile(_ sender: Any?) {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.prompt = "Insert"
        if let file = doc.fileURL { panel.directoryURL = file.deletingLastPathComponent() }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let self, !panel.urls.isEmpty else { return }
            self.choose(.assistant)
            self.prompt.insertLinks(panel.urls)
        }
    }

    /// The script as committed and the shots as they draw, for `#`; none for a cast member's window.
    private func showScriptCompletion() {
        let completion = doc.isCastMember ? nil : ScriptCompletion(scene: doc.sceneURL, script: doc.scriptCommitted, shots: drawing?.shots)
        scriptCompletion = completion
        showMentionCompletion()
    }

    /// `#` over the cast, the script and the shots, made of what the two before it keep; in a cast member's window the
    /// cast alone, the members to imitate.
    private func showMentionCompletion() {
        guard let cast = castCompletion else { return }
        let completion = MentionCompletion(cast: cast, script: scriptCompletion)
        mentionCompletion = completion
        prompt.mentionCompletion = completion
        // A sent prompt's chips follow the script and the shots as they stand.
        prompt.transcriptView.redrawMentionChips()
    }

    /// What the prompt's `#` mentions name, read against the script as committed now; throws every mention that names
    /// nothing.
    private func scriptMentions(in text: String) throws -> [String] {
        guard !doc.isCastMember else { return [] }
        return try ScriptMentions.definitions(in: text, script: doc.scriptCommitted, scriptName: doc.scriptFile?.lastPathComponent,
                                              shots: drawing?.shots, words: doc.narrationBlock?.narration, map: TakeMap(drawing?.shots),
                                              cast: CastList.read(scene: doc.sceneURL, library: Settings().library, styles: Settings().stylesFolder),
                                              storyboard: drawing?.storyboard)
    }

    /// The Script's selection as the prompt carries it, where the Script shows with text selected.
    private var scriptSelected: String? {
        guard scriptShown, !doc.isCastMember, let script = doc.scriptCommitted, !scriptPane.pending else { return nil }
        return ScriptMentions.selected(scriptPane.script.textView.selectedRange(), in: script, place: scriptPlace,
                                       words: doc.narrationBlock?.narration, map: TakeMap(drawing?.shots))
    }

    /// Mention Selection: the Script's selected lines put into the prompt as a kept chip, which names the same words
    /// after the script is edited, at its caret, with the assistant shown.
    @objc func mentionSelection(_ sender: Any?) {
        commitScript()
        guard scriptShown, let script = doc.scriptCommitted else { return }
        let selection = scriptPane.script.textView.selectedRange()
        guard selection.length > 0, NSMaxRange(selection) <= (script as NSString).length else { return }
        let mention = ScriptMentions.mention(of: selection, in: script)
        choose(.assistant)
        (prompt.field as? UnderlingEntryTextView)?.insertMention(mention)
    }

    /// The kept mention of a range of the Script, its typing committed first, which a drag of its selected lines or
    /// its selection carries to the prompt; nil where the scene names no script or the range is past it.
    private func scriptMention(of range: NSRange) -> String? {
        commitScript()
        guard let script = doc.scriptCommitted, range.length > 0, NSMaxRange(range) <= (script as NSString).length else { return nil }
        return ScriptMentions.mention(of: range, in: script)
    }

    /// Stop ends the request, and the prompts that waited on it go back into the editor instead of being sent.
    private func stopPrompt() {
        if queue.count > 0 { prompt.draft = queue.returned(over: prompt.draft) }
        doc.stopPrompt()
    }

    /// What the canvas shows now: the playhead, the selection, and the frame there, drawn as `liven still` draws it
    /// (the frame the cache holds is that image), with the cast as its folders hold it now, and each member `text`
    /// names with `#` with its picture as the Cast panel draws it, and the narration as its words file holds it now,
    /// with the words selected in it. A cast member's goes with the cast as members to imitate, Built In among them, and no
    /// narration. In a state the frame is the state's picture and the state is named.
    private func promptContext(for text: String) -> PromptContext {
        let cast = doc.isCastMember ? CastList.imitated(library: Settings().library) : CastList.read(scene: doc.sceneURL, library: Settings().library, styles: Settings().stylesFolder)
        let shotNames = Set(doc.isCastMember ? [] : (drawing?.shots?.shots.map(\.name) ?? []) + (drawing?.shots?.scenes.map(\.name) ?? []))
        let named = cast.named(inHash: text, shots: shotNames).map {
            PromptContext.Named(entry: $0.entry, picture: memberPicture($0.entry), written: $0.written)
        }
        let narration = NarrationList.read(scene: doc.isCastMember ? nil : doc.sceneURL)
        guard let drawing else {
            return PromptContext(selection: selection.addresses.map(\.description), cast: cast, named: named, narration: narration, wordsSelected: words.range, state: doc.state)
        }
        // The files the scene refers to, read only, and the castings they give.
        let referred = doc.isCastMember ? nil : doc.sceneURL.flatMap { ReferredList.read(drawing: drawing, scene: $0) }
        // The shots of a movie with shots, with the one chosen as the shot being worked in.
        let shotList = doc.isCastMember ? nil : drawing.shots.map { ShotList($0, chosen: shotSelection.chosen, narration: narration?.words) }
        // In a state the frame is the state's picture, as the canvas shows it.
        if let state = doc.state {
            return PromptContext(time: 0, selection: selection.addresses.map(\.description), frame: stateImage.flatMap { PromptFrame.png($0) },
                                 cast: cast, named: named, narration: narration, wordsSelected: words.range, state: state, referred: referred, shots: shotList)
        }
        let t = timeline.time(of: playhead)
        let image = cache[playhead] ?? (try? drawing.image(at: t, panels: []))
        return PromptContext(time: t, selection: selection.addresses.map(\.description), frame: image.flatMap { PromptFrame.png($0) },
                             cast: cast, named: named, narration: narration, wordsSelected: words.range, referred: referred, shots: shotList)
    }

    /// A named member's picture as the Cast panel draws it: a cast member in the scene's style, or in a cast member's prompt in
    /// the day look of the fallback manner; a picture as its image reads, as a PNG.
    private func memberPicture(_ entry: CastList.Entry) -> Data? {
        guard let file = entry.file else { return nil }
        let image: CGImage?
        switch entry.kind {
        case .castMember:
            let style = doc.isCastMember ? Manner.fallback?.day : doc.scene?.file.map { Styling.current(in: $0, drawing: drawing) }
            let settings = Settings()
            image = LibraryPictures.castMember(file, style: style, styles: settings.stylesFolder, behaviors: settings.library?.folder(.behaviors), bingo: settings.library?.folder(.bingo))
        case .picture:
            image = LibraryPictures.picture(file)
        case .font:
            image = LibraryPictures.font(file)
        }
        return image.flatMap { PromptFrame.png($0) }
    }

    // MARK: the inspector

    /// The inspector is told what is selected, where everything stands at the playhead, and the document: on a
    /// reload, a click and a step of the playhead. While the scene plays it is not told, and holds still.
    private func tellInspector(_ layout: SceneLayout?) {
        guard !playing else { return }
        // The Audition stands in the Stage's place, and the inspector follows the row selected there, not the Stage's.
        if editorUp == .audition {
            return inspector.tell(selection: [], layout: layout, document: doc, looking: auditionPane.looking)
        }
        inspector.tell(selection: selection.addresses, layout: layout, document: doc, looking: castMemberLooking)
    }

    /// A cast member's window showing its full form: the face it is drawn wearing, set only to look at.
    private var castMemberLooking: FaceLooking? {
        guard doc.isCastMember, doc.look.form == CastMemberDocument.full, let url = doc.sceneURL,
              let face = doc.scene?.drawing.faces.first(where: { $0.form == nil }) else { return nil }
        return FaceLooking(signature: Facing.signature(url.standardizedFileURL.path, face), title: nil,
                           face: { [weak self] in self?.doc.scene?.drawing.faces.first { $0.form == nil } },
                           wear: { [weak self] in self?.doc.look.wear ?? FaceWear() },
                           show: { [weak self] wear in
                               guard let self else { return }
                               var look = self.doc.look
                               look.wear = wear
                               self.doc.show(look)
                           })
    }

    /// The Markers section as the Score has its markers, the one selected there selected, in the ruler's units.
    private func showMarkers() {
        var selected: String?
        if case .beat(let name)? = part { selected = name }
        inspector.showMarkers(MarkerListing.rows(beats: timelineView.beats, file: doc.scene?.file), selected: selected,
                              units: timelineView.units, fps: timeline.fps)
    }

    /// A marker's row clicked in the Markers section: the marker selected, as a press on it in the Score selects it,
    /// and the playhead put on it.
    private func chooseMarker(_ name: String) {
        guard let marker = timelineView.beats.first(where: { $0.name == name }) else { return }
        picked { _, p in TimelinePicking.beat(name, part: &p) }
        go(to: timeline.frame(at: marker.time))
    }

    /// A change made in the inspector: saved at once as one edit, as a gesture on the canvas is. One the engine
    /// refuses leaves its reason in a toast.
    private func perform(_ edit: Edit, copying copy: MoveCopy? = nil, atRest: Bool = false, then: ((Bool) -> Void)? = nil) {
        pause()
        let landed: (Bool) -> Void = { saved in
            // A change that was not saved leaves the drawing as it was: its frame goes back over any preview.
            if !saved {
                self.doc.cancelPreview()
                self.canvas.image = self.cache[self.playhead] ?? self.canvas.image
                self.showOnion()
                if self.cache[self.playhead] == nil { self.go(to: self.playhead) } else { self.showSelection() }
            }
            then?(saved)
        }
        if let copy { doc.perform(edit, copying: copy, then: landed) } else { doc.perform(edit, atRest: atRest, then: landed) }
    }

    /// A change the inspector is in the middle of, drawn at the playhead and not saved.
    private func preview(_ edit: Edit) {
        pause()
        var shown = false
        if let gesture = edit.gesture, let layout { shown = showOverride(gesture, of: edit.needs, from: layout) }
        showPreview(of: edit, gesture: shown ? gestures : nil)
    }

    /// An edit under way drawn at the playhead without saving: read, drawn and measured off the main thread, and
    /// shown when it is ready, the frame on the Stage and the selection where the edit puts it, then `also`. Nothing
    /// is shown of an edit whose drag has ended or that has since been saved or refused.
    ///
    /// `gesture` is the count of the gesture the Stage has already answered with an override, where it has: a
    /// preview read from an older gesture than the newest is dropped, since the override shows a later place and
    /// the older picture would throw the thing back under a moving pointer.
    private func showPreview(of edit: Edit, gesture: Int? = nil, also: ((LoadedScene) -> Void)? = nil) {
        doc.previewLater(edit, at: timeline.time(of: playhead)) { [weak self] drawn, image, moved in
            guard let self else { return }
            if let gesture, gesture != self.gestures { return also?(drawn) ?? () }
            if let image {
                self.canvas.image = image
                self.canvas.onion = nil
            }
            if let moved { self.show(self.selection, in: moved) }
            also?(drawn)
        }
    }

    /// View ▸ Hide Property Inspector and Show Property Inspector: for every window, and kept for the next launch. The other windows
    /// hear of it from the defaults.
    @objc func toggleInspector(_ sender: Any?) {
        let shown = inspector.isHidden
        Settings().inspectorShown = shown
        showInspector(shown)
    }

    /// View ▸ Show Invisibles: the Script's spaces and tabs drawn or not, one choice kept for every window.
    @objc func toggleInvisibles(_ sender: Any?) {
        UnderlingInvisibles.shown.toggle()
    }

    /// View ▸ Reset Inspector Sections: the Property Inspector's sections in their first order, closed and open as
    /// they first were, in every window.
    @objc func resetInspectorSections(_ sender: Any?) {
        InspectorView.resetSections()
    }

    /// The inspector shown or hidden. The window keeps its size, so the canvas takes or gives the width; only the
    /// least width a window can be moves with it.
    private func showInspector(_ shown: Bool) {
        inspector.isHidden = !shown
        inspectorWidth.constant = shown ? InspectorView.width : 0
        fitLeastSize()
    }

    /// A mouse attached or taken away: the inspector is as wide as a pane and whatever room a scroller now takes.
    /// The Script and the Editor Header's pop-ups take the face and size now set.
    private func scriptTextChanged() {
        let text = Settings().scriptText
        if editorHeader.scriptText != text { editorHeader.scriptText = text }
        scriptPane.text = text
        scriptPane.script.textView.tabs = Settings().editorTabs.underling
    }

    @objc private func scrollerStyleChanged(_ note: Notification) {
        guard !inspector.isHidden else { return }
        showInspector(true)
    }

    /// View ▸ Hide Sidebar and Show Sidebar, and the toolbar's Sidebar: for every window, and kept for the next
    /// launch, as the inspector's is. The other windows hear of it from the defaults.
    @objc func toggleSidebar(_ sender: Any?) {
        let settings = Settings()
        settings.sidebarShown = sidebar.isHidden
        showSidebar(settings)
    }

    /// View ▸ Assistant and Library: the sidebar shows the tab chosen, and shows itself first
    /// where it was hidden, since choosing a tab is asking to see it.
    @objc func chooseSidebarTab(_ sender: Any?) {
        let raw = (sender as? NSMenuItem)?.representedObject as? Int ?? (sender as? NSSegmentedControl)?.selectedSegment
        guard let raw, let tab = SidebarTab(rawValue: raw) else { return }
        choose(tab)
    }

    /// View ▸ Clear Transcript… and the transcript's own menu: after asking, the scene's transcript is emptied and
    /// its conversation forgotten, so the next prompt begins a new one.
    @objc func clearTranscript(_ sender: Any?) {
        guard !doc.isPrompting, !doc.transcript.turns.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Clear the transcript of this movie?"
        alert.informativeText = "Its prompts, replies and pictures are removed, and the AI no longer remembers them. This cannot be undone."
        alert.addButton(withTitle: "Clear Transcript")
        alert.addButton(withTitle: "Cancel")
        let clear = { [weak self] (response: NSApplication.ModalResponse) in
            guard response == .alertFirstButtonReturn, let self else { return }
            self.doc.clearTranscript()
            self.showPrompt()
        }
        if let window { alert.beginSheetModal(for: window, completionHandler: clear) } else { clear(alert.runModal()) }
    }

    /// Window ▸ Stage, Script, Storyboard, Audition, Control Panel, Cast, Score, Property Inspector and Library Palette:
    /// the part shown in this window, which comes forward. Each only ever shows its part; hiding one again is View's,
    /// and the Stage, the Script, the Storyboard and the Audition each show in the others' place.
    @objc func showWindowPart(_ sender: Any?) {
        guard let raw = (sender as? NSMenuItem)?.representedObject as? Int, let part = WindowPart(rawValue: raw) else { return }
        window?.makeKeyAndOrderFront(nil)
        switch part {
        case .stage: show(editor: .stage)
        case .script: show(editor: .script)
        case .storyboard: show(editor: .storyboard)
        case .audition: show(editor: .audition)
        case .controlPanel: window?.toolbar?.isVisible = true
        case .cast: choose(.cast)
        case .shots: choose(.shots)
        case .score: if timelineView.folded { toggleTimeline(nil) }
        case .propertyInspector: if inspector.isHidden { toggleInspector(nil) }
        case .libraryPalette:
            if inspector.isHidden { toggleInspector(nil) }
            inspector.showTop()
        }
    }

    /// The editor shown in the middle of the window, which takes the keys: Window ▸ Stage, Script, Storyboard and
    /// Audition, and the Editor Header's switch. A cast member's window has no Script and no Audition, and only a movie
    /// with shots has a Storyboard.
    private func show(editor: EditorHeader.Editor) {
        switch editor {
        case .stage:
            showEditor(.stage)
            window?.makeFirstResponder(canvas)
        case .script:
            guard !doc.isCastMember else { return }
            showEditor(.script)
            window?.makeFirstResponder(scriptPane.script.textView)
        case .storyboard:
            guard storyboarded else { return }
            showEditor(.storyboard)
            window?.makeFirstResponder(storyboardPane)
        case .audition:
            guard AuditionWords.offered(isCastMember: doc.isCastMember) else { return }
            showEditor(.audition)
            window?.makeFirstResponder(auditionPane)
        }
    }

    /// The Script, the Storyboard or the Audition in the Stage's place, or the Stage back in its own, the Script's typing that waits
    /// committed first whenever it is left. The centered message is the Stage's, hidden while another editor shows,
    /// and the inspector's States section is dimmed; both are put back as the scene has them when the Stage returns.
    private func showEditor(_ editor: EditorHeader.Editor) {
        if editor != .script { commitScript() }
        guard editor != editorUp else { return }
        editorUp = editor
        if editor == .script {
            makeOwedScript()
            scriptPane.show(doc.scriptCommitted)
        }
        scriptPane.isHidden = editor != .script
        storyboardPane.isHidden = editor != .storyboard
        auditionPane.isHidden = editor != .audition
        if editor == .audition {
            rosterInHand()
            auditionPane.show(audition, styles: Settings().stylesFolder)
        }
        canvas.isHidden = editor != .stage
        message.isHidden = true
        showState()
        showFailure()
        tellInspector(layout)
        if editor == .script { showScriptPlace(reveal: .third) }
    }

    /// View ▸ Zoom In, Zoom Out and Zoom to Fit: the Stage's zoom, a level at a time about its middle, or fitted.
    @objc func zoomIn(_ sender: Any?) { canvas.zoom(to: StageZoom.zoomedIn(from: canvas.shownScale)) }
    @objc func zoomOut(_ sender: Any?) { canvas.zoom(to: StageZoom.zoomedOut(from: canvas.shownScale)) }
    @objc func zoomToFit(_ sender: Any?) { canvas.zoom(to: .fit) }

    /// Commits the Script's typing that waits.
    func commitScript() {
        scriptPane.commit()
    }

    /// Whether the Script's commit waits on the question of removing the shots it empties.
    private var askingScript = false
    /// Whether the Script's commit waits for an edit settling, to be built from the movie that edit leaves.
    private var scriptWaits = false

    /// The Script's `text` committed as one undo step. Where the edit empties shots that hold sprites, Remove Shot's
    /// question is asked first, and the commit waits on it: Remove writes the change, and Cancel puts the Script's
    /// text back to the committed text, writing nothing. Answers whether it was written now.
    private func commitScript(_ text: String) -> Bool {
        guard !askingScript, !scriptWaits else { return false }
        // While an edit settles, its file is not yet the one the change would be made against: the typing stays
        // pending, and is committed, as it then stands, once the edit has landed.
        guard doc.settling.mayRunNow else {
            scriptWaits = true
            doc.whenSettled { [weak self] in
                self?.scriptWaits = false
                self?.scriptPane.commit()
            }
            return false
        }
        guard var change = doc.scriptChange(text) else { return false }
        // The step is named for what the Script did: Typing, or a paste, cut, delete, drag or command made alone.
        if let name = scriptPane.script.textView.changeName { change.name = name }
        guard let question = change.question, let window else {
            let written = doc.changeScript(change)
            if written { showScriptCompletion() }
            return written
        }
        askingScript = true
        let ask = NSAlert()
        ask.messageText = question
        ask.informativeText = "Undo puts them back."
        ask.addButton(withTitle: "Remove")
        ask.addButton(withTitle: "Cancel")
        ask.beginSheetModal(for: window) { [weak self] response in
            guard let self else { return }
            self.askingScript = false
            if response == .alertFirstButtonReturn, self.doc.changeScript(change) { self.showScriptCompletion() } else if response != .alertFirstButtonReturn { self.scriptPane.revert() }
        }
        return false
    }

    /// Start Script: the scene a script beside it, named in its `[narration]`, as one undo step; the Script then
    /// holds it, the caret in it.
    private func startScript() {
        guard doc.settled({ [weak self] in self?.startScript() }) else { return }
        guard let scene = doc.sceneURL, let text = doc.scene?.file?.text else {
            return tell(.refusal("Start Script needs the movie to read; fix what the toast says first."))
        }
        do {
            guard doc.changeScript(try ScriptEditing.start(scene: scene, sceneText: text)) else { return }
            showScriptCompletion()
            window?.makeFirstResponder(scriptPane.script.textView)
        } catch {
            tell(.failure("Start Script: \(error)"))
        }
    }

    /// A movie narrated by a take, with words heard in it and no script, gets its script made from those words as the
    /// Script shows it, as one undo step and with no question (`ScriptEditing.owed`).
    private func makeOwedScript() {
        guard doc.settled({ [weak self] in self?.makeOwedScript() }) else { return }
        guard doc.scriptCommitted == nil, !doc.isCastMember, let scene = doc.sceneURL, let text = doc.scene?.file?.text,
              let change = ScriptEditing.owed(scene: scene, sceneText: text) else { return }
        _ = doc.changeScript(change)
    }

    /// The text the document committed, which the Script takes where it holds other text: an undo's or a redo's.
    func scriptCommitted(_ text: String) {
        placeMap = nil
        headsStale = true
        scriptPane.replace(with: text)
        showScriptCompletion()
    }

    /// The script changed on disk: the Script takes its text. Answers whether typing not yet committed was dropped.
    func takeScript(_ text: String) -> Bool {
        placeMap = nil
        headsStale = true
        defer { showScriptCompletion() }
        return scriptPane.replace(with: text)
    }

    /// The place map for the script as committed, the words as they stand and the drawing on screen; nil where the
    /// scene names no script.
    private var scriptPlace: ScriptPlace? {
        if let placeMap { return placeMap }
        guard let text = doc.scriptCommitted else { return nil }
        let made = ScriptPlace(places: Narration.scriptPlaces(script: text), words: doc.narrationBlock?.narration,
                               shots: drawing?.shots)
        placeMap = made
        return made
    }

    /// The Script marks the word spoken at the playhead, or inside a shot's added time that shot's head, and the
    /// chosen shot's head; and scrolls the word into view as `reveal` says, or not at all for nil. The heads are laid
    /// again first where anything under them changed. Nothing is done while the Stage shows, and the marks are put
    /// down when the Script comes back; nor while typing waits, whose text the places, read from the committed text,
    /// do not describe.
    private func showScriptPlace(reveal: UnderlingScriptView.Placement?) {
        guard scriptShown, !scriptPane.pending, let place = scriptPlace else { return }
        let t = timeline.time(of: playhead)
        let current = place.scriptWord(atVideo: t, map: takeMap).flatMap(place.range(ofScriptWord:))
        let gap = place.gapShot(atVideo: t, map: takeMap)
        let chosen = shotSelection.chosen
        if headsStale {
            headsStale = false
            showScriptHeads(place)
            scriptMarks = (current, chosen, gap)
            scriptPane.mark(current: current, shot: nil)
            scriptPane.want(place.wanting())
            scriptPane.mark(heads: chosen, current: gap)
            scriptPane.showStretch(chosen.flatMap { ScriptHeads.stretch(of: $0, place: place) })
        } else if current != scriptMarks.current || chosen != scriptMarks.chosen || gap != scriptMarks.gap {
            if current != scriptMarks.current { scriptPane.mark(current: current, shot: nil) }
            scriptMarks = (current, chosen, gap)
            scriptPane.mark(heads: chosen, current: gap)
            scriptPane.showStretch(chosen.flatMap { ScriptHeads.stretch(of: $0, place: place) })
        }
        guard let reveal, let range = current ?? gap.flatMap(gapShotPlace) else { return }
        // While playing, the Script turns over only when the word leaves what shows.
        if reveal == .third, playing, scriptPane.script.textView.visibleRect.contains(wordRect(range)) { return }
        scriptPane.script.reveal(range, placement: reveal)
    }

    /// A key a head took: ⌥← and ⌥→ move its cut a word, with Shift a sentence, between its neighbors, and Delete
    /// removes the shot as Remove Shot does, asking first where it holds sprites.
    private func headKey(_ shot: String, _ key: ScriptHeadView.Key) {
        guard doc.settled({ [weak self] in self?.headKey(shot, key) }) else { return }
        switch key {
        case .nudge(let forward, let sentence):
            guard let file = doc.scene?.file, let place = scriptPlace, let shots = place.shots,
                  let text = doc.scriptCommitted, let lane = timelineView.narration else { return }
            guard let word = ScriptHeads.nudged(shot, forward: forward, sentence: sentence, text: text, place: place) else {
                NSSound.beep()
                return
            }
            perform(shots: ScriptHeads.drop(shot, onto: word, lane: lane, shots: shots, in: file)) { [self] _ in
                scriptPane.focus(head: shot)
            }
        case .remove:
            select(shots: [shot])
            removeShots()
        }
    }

    /// Previous Shot and Next Shot, ⌃⌘↑ and ⌃⌘↓ in the Script: from the head that has the keys, or from the text's
    /// caret, to the head before or after, its shot selected and its head scrolled to with the keys.
    @objc func previousShotHead(_ sender: Any?) { goToHead(forward: false) }
    @objc func nextShotHead(_ sender: Any?) { goToHead(forward: true) }

    private func goToHead(forward: Bool) {
        commitScript()
        let caret = scriptPane.script.textView.selectedRange().location
        guard let shot = ScriptHeads.neighbor(of: scriptPane.headWithKeys, caret: caret, forward: forward, heads: scriptHeads) else {
            NSSound.beep()
            return
        }
        select(shots: [shot])
        scriptPane.focus(head: shot)
    }

    /// Where a shot's head stands in the script, as a place to scroll to.
    private func gapShotPlace(_ name: String) -> NSRange? {
        scriptHeads.first { $0.row.name == name }.map { NSRange(location: $0.location, length: 0) }
    }

    /// The heads laid last.
    private var scriptHeads: [ScriptHeads.Head] = []

    /// The heads of the movie's shots laid above their words; none for a scene that has no shots.
    private func showScriptHeads(_ place: ScriptPlace) {
        let length = (doc.scriptCommitted as NSString?)?.length ?? 0
        var scenes: [ScriptHeads.SceneMark] = []
        if let shots = place.shots {
            scriptHeads = ScriptHeads.heads(shots: shots, rows: ShotRows.rows(of: shots), place: place, textLength: length)
            scenes = ScriptHeads.scenes(of: shots, heads: scriptHeads)
        } else {
            scriptHeads = []
        }
        scriptPane.show(heads: scriptHeads, scenes: scenes, selected: shotSelection.chosen, current: nil, held: place.shots?.shots.first?.name)
        scriptPane.show(pending: pendingShots)
    }

    /// The shots the committed script's comments ask for that the movie lacks.
    private var pendingShots: [ScriptShotComments.Pending] {
        guard let text = doc.scriptCommitted, let file = doc.scene?.file, !doc.isCastMember else { return [] }
        return ScriptShotComments.pending(in: text, shots: Set(ShotsEditing.names(in: file)))
    }

    /// Make Shot, New Shot in a shot comment and Make All Shots from Comments: the shots made in the movie and their
    /// comments taken out of the script, as one undo step named `name`, the shots made selected. Those that cannot be
    /// made stay in the script, and why is said.
    private func make(pending asked: [ScriptShotComments.Pending], name: String) {
        commitScript()
        // The commit may wait on an edit settling; the shots are made from the script and movie it leaves.
        doc.whenSettled { [weak self] in self?.makeSettled(pending: asked, name: name) }
    }

    /// `make(pending:name:)` once nothing settles: its inputs taken here, the shots worked out off the main thread
    /// as a turn of the document's, and the change written as it lands.
    private func makeSettled(pending asked: [ScriptShotComments.Pending], name: String) {
        // Each read again from the script as committed now, which the commit may have moved.
        let fresh = pendingShots
        let pending = asked.compactMap { p in fresh.first { $0.name == p.name && $0.line == p.line } ?? fresh.first { $0.name == p.name } }
        guard let scene = doc.sceneURL, let scriptFile = doc.scriptFile, let script = doc.scriptCommitted,
              let sceneText = doc.scene?.file?.text, doc.failure == nil else {
            return tell(.refusal("\(name) needs the movie and its script to read; fix what the toast says first."))
        }
        let rate = (try? NarrationSettings.read(scene: scene))??.rate
        let words = doc.narrationBlock?.narration, lane = timelineView.narration
        doc.settling.turn { [weak self] landed in
            Settling.offMain {
                let made = ScriptShotComments.make(pending, name: name, scene: scene, sceneText: sceneText, scriptFile: scriptFile,
                                                   script: script, words: words, lane: lane, rate: rate) { text in
                    try? loadDrawing(text: text, at: scene, lenient: true, bake: .through(0)).shots
                }
                DispatchQueue.main.async {
                    self?.landMade(made)
                    landed()
                }
            }
        }
    }

    /// The shots Make Shot worked out, written: the change made as one undo step and the shots selected, and what
    /// could not be made said.
    private func landMade(_ made: Result<ScriptShotComments.Made, Placing.Refusal>) {
        switch made {
        case .failure(let refusal):
            tell(.refusal(refusal.message))
        case .success(let made):
            guard doc.changeScript(made.change) else { return }
            select(shots: made.made)
            let refused = made.refused.map { "`\($0.name)`: \($0.why)" }
            if !refused.isEmpty { tell(.refusal("Not made, so left in the script: " + refused.joined(separator: "; "))) }
        }
    }

    /// Insert Shot Note, in the Score menu and the Script's: a shot comment's frame typed on its own line before the
    /// caret's, its name selected so typing names the shot, as its own undo step.
    @objc func insertShotNote(_ sender: Any?) {
        guard scriptShown else { return }
        let view = scriptPane.script.textView
        let frame = ScriptShotComments.noteFrame(at: view.selectedRange().location, in: view.string)
        window?.makeFirstResponder(view)
        view.named("Insert Shot Note") {
            view.insertText(frame.text, replacementRange: NSRange(location: frame.location, length: 0))
        }
        view.setSelectedRange(frame.name)
    }

    /// Score ▸ Make All Shots from Comments: every shot the script's comments ask for, as one undo step.
    @objc func makeAllShotsFromComments(_ sender: Any?) {
        make(pending: pendingShots, name: ScriptShotComments.makeAllTitle)
    }

    /// The Script's own items in its contextual menu, New Shot and Mention Selection, and where its words were heard
    /// from a take the word menu's for the words under `character` or the selection, which the Script shows after
    /// Tug's.
    private func scriptMenu(at character: Int) -> NSMenu? {
        let menu = NSMenu()
        let here = NSMenuItem(title: NewShot.title, action: #selector(newShot(_:)), keyEquivalent: "\r")
        here.keyEquivalentModifierMask = .command
        here.target = self
        menu.addItem(here)
        let silent = NSMenuItem(title: NewShot.silentTitle, action: #selector(newSilentShot(_:)), keyEquivalent: "\r")
        silent.keyEquivalentModifierMask = [.shift, .command]
        silent.target = self
        menu.addItem(silent)
        let note = NSMenuItem(title: "Insert Shot Note", action: #selector(insertShotNote(_:)), keyEquivalent: "")
        note.target = self
        menu.addItem(note)
        let mention = NSMenuItem(title: "Mention Selection", action: #selector(mentionSelection(_:)), keyEquivalent: "")
        mention.target = self
        menu.addItem(mention)
        if !scriptPane.pending, let place = scriptPlace,
           let offer = ScriptWordMenu.offer(at: character, selection: scriptPane.script.textView.selectedRange(), place: place) {
            menu.addItem(.separator())
            for edit in [offer.markRewritten, offer.takeSaysThis].compactMap({ $0 }) {
                let item = NSMenuItem(title: edit.name, action: #selector(markWords(_:)), keyEquivalent: "")
                item.representedObject = WordEdit(edit)
                item.target = self
                menu.addItem(item)
            }
            let play = NSMenuItem(title: ScriptWordMenu.playStretchTitle, action: #selector(playStretch(_:)), keyEquivalent: "")
            play.representedObject = WordStretch(offer)
            play.target = self
            menu.addItem(play)
        }
        return menu
    }

    /// Mark as Rewritten or The Take Says This: the words file written as one undo step.
    @objc private func markWords(_ sender: NSMenuItem) {
        guard let edit = (sender.representedObject as? WordEdit)?.edit else { return }
        _ = doc.correct(edit)
    }

    /// Play This Stretch: Play held inside the frames of the words, from the first.
    @objc private func playStretch(_ sender: NSMenuItem) {
        guard let offer = (sender.representedObject as? WordStretch)?.offer, drawing != nil else { return }
        pause()
        stretchOnce = ScriptWordMenu.frames(of: offer, map: takeMap, timeline: timeline)
        if let range = stretchOnce { go(to: range.lowerBound) }
        play()
        if !playing { stretchOnce = nil }
    }

    /// A word menu item's edit, as a menu item holds it.
    private final class WordEdit: NSObject {
        let edit: NarrationEdit
        init(_ edit: NarrationEdit) { self.edit = edit }
    }

    /// Play This Stretch's words, as a menu item holds them.
    private final class WordStretch: NSObject {
        let offer: ScriptWordMenu.Offer
        init(_ offer: ScriptWordMenu.Offer) { self.offer = offer }
    }

    /// Score ▸ Set Board Frame at Playhead: the shot the playhead is in shows the playhead's frame on its board, at
    /// a marker's name where the playhead stands on one, from any editor; refused in a toast outside a shot and for a
    /// camera shot.
    @objc func setBoardFrameAtPlayhead(_ sender: Any?) {
        guard let storyboard = drawing?.storyboard else { return }
        switch StoryboardPin.board(atFrame: playhead, fps: timeline.fps, shot: currentShot, in: storyboard) {
        case .failure(let refusal): tell(.refusal(refusal.message))
        case .success(let made): setBoard(made.board, of: made.shot)
        }
    }

    /// A shot's board frame set at `pin`, or taken out for nil, as one undo step.
    private func setBoard(_ pin: Shots.Board?, of shot: String) {
        guard doc.settled({ [weak self] in self?.setBoard(pin, of: shot) }) else { return }
        guard let file = doc.scene?.file else { return }
        perform(shots: ShotsEditing.setBoard(pin, of: shot, in: file))
    }

    /// Score ▸ New Shot, ⌘Return: in the Script, a shot made at the caret or of the words selected, a movie's first
    /// where it has none, its head scrolled to and its name taking the keys; on the Stage, in the Score and in the
    /// Storyboard, Split at Playhead.
    @objc func newShot(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.newShot(sender) }) else { return }
        commitScript()
        // The commit reads the movie again: the shot is made from the script, words and drawing that read leaves.
        doc.whenSettled { [weak self] in self?.newShotCommitted() }
    }

    /// New Shot once the Script's typing is committed and read.
    private func newShotCommitted() {
        guard scriptShown else { return splitShot() }
        // The caret in a shot comment: the shot it asks for.
        if let asked = ScriptShotComments.pending(at: scriptPane.script.textView.selectedRange().location, in: pendingShots) {
            return make(pending: [asked], name: ScriptShotComments.makeTitle)
        }
        guard let file = doc.scene?.file, let place = scriptPlace else { return }
        let selection = scriptPane.script.textView.selectedRange()
        let hasWords = !(doc.narrationBlock?.narration?.words.isEmpty ?? true)
        let made = ScriptHeads.newShot(over: selection, place: place, lane: timelineView.narration, hasWords: hasWords, in: file)
        perform(shots: made.map(\.edit)) { [self] saved in
            guard saved, case .success(let shot) = made else { return }
            select(shots: [shot.name])
            scriptPane.name(shot: shot.name, returningTo: selection)
        }
    }

    /// Score ▸ New Silent Shot, ⇧⌘Return: in the Script, a silent shot at the caret, between two shots or splitting
    /// the one the caret is in, its head scrolled to and its name taking the keys; elsewhere a silent shot after the
    /// chosen shot, or the one the playhead is in.
    @objc func newSilentShot(_ sender: Any?) {
        guard doc.settled({ [weak self] in self?.newSilentShot(sender) }) else { return }
        commitScript()
        // The commit reads the movie again: the shot is made from the script, words and drawing that read leaves.
        doc.whenSettled { [weak self] in self?.newSilentShotCommitted() }
    }

    /// New Silent Shot once the Script's typing is committed and read.
    private func newSilentShotCommitted() {
        guard scriptShown else { return addShot() }
        guard let file = doc.scene?.file, let place = scriptPlace else { return }
        let selection = scriptPane.script.textView.selectedRange()
        let made = ScriptHeads.newSilentShot(atCharacter: selection.location, place: place, lane: timelineView.narration, in: file)
        perform(shots: made.map(\.edit)) { [self] saved in
            guard saved, case .success(let shot) = made else { return }
            select(shots: [shot.name])
            scriptPane.name(shot: shot.name, returningTo: selection)
        }
    }

    /// A shot's head dropped on a character of the Script: the shot cued on that character's word.
    private func cue(shot: String, atCharacter character: Int) {
        guard doc.settled({ [weak self] in self?.cue(shot: shot, atCharacter: character) }) else { return }
        guard let file = doc.scene?.file, let place = scriptPlace else { return }
        perform(shots: ScriptHeads.cue(shot, atCharacter: character, place: place, lane: timelineView.narration, in: file))
    }

    /// The rect a range of the Script's text is drawn in, in the text view's coordinates.
    private func wordRect(_ range: NSRange) -> NSRect {
        let view = scriptPane.script.textView
        guard let manager = view.layoutManager, let container = view.textContainer else { return .zero }
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        return manager.boundingRect(forGlyphRange: glyphs, in: container)
            .offsetBy(dx: view.textContainerOrigin.x, dy: view.textContainerOrigin.y)
    }

    /// The user put the Script's caret down: the playhead goes to the start of the word it stands for, paused.
    private func caretPlaced(_ caret: Int) {
        guard let place = scriptPlace, let narration = place.narration,
              let s = place.scriptWord(atCaret: caret), let w = place.narrationWord(ofScriptWord: s),
              let f = WordSelection.playhead(onWord: w, of: narration, in: timeline, map: takeMap), drawing != nil else { return }
        pause()
        placingFromCaret = true
        go(to: f)
        placingFromCaret = false
    }

    /// The tab this window's sidebar shows. A window opens on the tab last chosen in any window, and is then its own.
    private lazy var sidebarTab = Settings().sidebarTab
    /// The Score's height in this window while its rows show. A window opens at the height last dragged in any
    /// window, and is then its own.
    private lazy var timelineKept = CGFloat(Settings().timelineHeight)

    private func choose(_ tab: SidebarTab) {
        guard SidebarTab.shown(castMember: doc.isCastMember).contains(tab) else { return }
        let settings = Settings()
        sidebarTab = tab
        settings.sidebarTab = tab
        settings.sidebarShown = true
        showSidebar(settings)
        if tab == .assistant { window?.makeFirstResponder(prompt.field) }
    }

    /// A window opened on a blank scene, nothing drawn and nothing said yet, starts with the keyboard in the prompt,
    /// where such a scene begins, when the assistant shows.
    func focusPromptIfBlank() {
        guard (layout?.items.isEmpty ?? true), doc.transcript.turns.isEmpty, !sidebar.isHidden,
              sidebarTab == .assistant else { return }
        window?.makeFirstResponder(prompt.field)
    }

    /// The sidebar as the settings keep it, shown or hidden and its width, on this window's own tab. The window keeps its size, so the
    /// canvas takes or gives the width, as it does for the inspector.
    private func showSidebar(_ settings: Settings) {
        let shown = settings.sidebarShown
        let tab = sidebarTab.shown(castMember: doc.isCastMember)
        if sidebar.tab != tab { sidebar.show(tab: tab) }
        if sidebar.isHidden == shown { sidebar.shown(shown) }
        sidebarWidth.constant = shown ? sidebarKept : 0
        if shown, tab == .cast { tellLibrary() }
        fitLeastSize()
        window?.toolbar?.validateVisibleItems()
    }

    /// The sidebar's edge dragged to `width`, within its limits and leaving the canvas its least; kept for this
    /// window when the mouse comes up. A new window opens at its share again.
    private func dragSidebar(to width: CGFloat, ended: Bool) {
        let room = (window?.contentView?.bounds.width ?? width) - inspectorWidth.constant - Self.leastContent.width
        let w = min(SidebarWidth.clamp(width), max(SidebarWidth.least, room))
        sidebarWidth.constant = w
        if ended { sidebarKept = w } else { fitLeastSize() }
    }

    /// The least a window can be: the least content, beside whichever of the two panels show.
    private func fitLeastSize() {
        window?.contentMinSize = NSSize(width: Self.leastContent.width + inspectorWidth.constant + sidebarWidth.constant, height: Self.leastContent.height)
    }

    /// The timeline's height in this window: the strip and the ruler while folded, else as last dragged here.
    private func timelineShownHeight(_ settings: Settings) -> CGFloat {
        timelineView.folded ? CGFloat(timelineView.foldedHeight) : timelineKept
    }

    /// The folded track's markers packed into more lanes or fewer: the least height follows them, and a folded
    /// timeline is that tall at once, with no animation, as the Score zooms or a marker moves.
    private func foldedHeightChanged() {
        timelineLeast.constant = CGFloat(timelineView.foldedHeight)
        if timelineView.folded { timelineHeight.constant = timelineShownHeight(Settings()) }
    }

    /// View ▸ Expand Score and Collapse Score, and the strip's disclosure button: this window's alone, its
    /// rows shown or folded away. The window keeps its size, so the canvas takes or gives the height.
    @objc func toggleTimeline(_ sender: Any?) {
        guard !isStill else { return }
        timelineView.folded.toggle()
        showTimeline(Settings())
    }

    /// The timeline at the height the settings keep, folded or not as this window has it.
    private func showTimeline(_ settings: Settings) {
        timelineHeight.constant = timelineShownHeight(settings)
        timelineView.units = settings.rulerUnits
        showMarkers()
    }

    /// View ▸ Ruler Units: what every window's ruler and readout count in, kept for the next launch.
    @objc func chooseRulerUnits(_ sender: Any?) {
        guard let raw = (sender as? NSMenuItem)?.representedObject as? String, let units = RulerUnits(rawValue: raw) else { return }
        let settings = Settings()
        settings.rulerUnits = units
        showTimeline(settings)
    }

    /// The boundary with the canvas dragged to make the timeline `height` tall, the canvas keeping its least. A drag up
    /// from the folded Score shows its rows, and one that ends with less than a row showing folds it at the height it
    /// had. The height is this window's, and the next new window's, when the mouse comes up.
    private func dragTimeline(to height: CGFloat, ended: Bool) {
        if timelineView.folded {
            guard height > CGFloat(timelineView.foldedHeight) + 8 else { return }
            timelineView.folded = false
        }
        let available = Double(canvas.frame.height + timelineView.frame.height)
        let h = TimelineHeights.clamp(Double(height), available: available, leastCanvas: Double(Self.leastCanvas), lanes: timelineView.foldedLanes)
        timelineHeight.constant = CGFloat(h)
        guard ended else { return }
        if h < timelineView.foldedHeight + TimelineHeights.row {
            timelineView.folded = true
            timelineHeight.constant = timelineShownHeight(Settings())
        } else {
            timelineKept = CGFloat(h)
            Settings().timelineHeight = h
        }
    }

    // MARK: the window

    /// The document's own undo steps, one per saved change, for the Edit menu.
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { doc.undoer }

    /// A resize the user made is kept, and the next window opens at it.
    func windowDidEndLiveResize(_ notification: Notification) { keepWindowSize() }

    private func keepWindowSize() {
        guard let window else { return }
        var kept = window.contentRect(forFrameRect: window.frame).size
        kept.height -= subtitleHeight
        Settings().windowSize = kept
    }

    // MARK: the Audition's roster

    /// The roster of the movie this window shows, read from the store where it is not yet, or where the movie's file
    /// has moved, a draft saved somewhere at last among them.
    private func rosterInHand() {
        guard AuditionWords.offered(isCastMember: doc.isCastMember), let scene = doc.sceneURL,
              audition.scene.standardizedFileURL != scene.standardizedFileURL else { return }
        audition = auditionStore.load(scene)
    }

    /// The roster kept and shown again.
    private func rosterChanged() {
        do { try auditionStore.save(audition) } catch { tell(.failure("The Audition's roster was not kept: \(error)")) }
        if editorUp == .audition { auditionPane.show(audition, styles: Settings().stylesFolder) }
    }

    /// Members brought on from the Cast, each with its part, and the Audition brought up.
    private func comeOn(_ members: [(CastMember, CastList.Entry.Part)]) {
        guard AuditionWords.offered(isCastMember: doc.isCastMember) else { return }
        rosterInHand()
        let brought = members.filter { $0.0.kind == .castMember }
        for (member, part) in brought { audition.pin(member, part: part) }
        rosterChanged()
        show(editor: .audition)
        // The first member brought is selected and scrolled to, whether it came on now or was on already.
        if let (member, part) = brought.first { auditionPane.reveal(audition.editedFile(of: member, part: part)) }
    }

    /// What files dragged over the Audition do: a cast member of one of the cast's three parts comes on audition, and
    /// is never placed in the movie; a cast member's file in no part is refused in the toast; every other file is
    /// imported, as a drop on the window imports it.
    private func auditionDrop() -> UnderlingFileDrop {
        UnderlingFileDrop(over: { [weak self] sender in
            guard let self, !self.doc.isCastMember, self.doc.sceneURL != nil, DropRouting.takes(exporting: self.exporting != nil),
                  UnderlingFileDrop.carriesFiles(sender) else { return [] }
            return .copy
        }, drop: { [weak self] sender in
            guard let self, !self.doc.isCastMember, DropRouting.takes(exporting: self.exporting != nil), let scene = self.doc.sceneURL,
                  let files = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
                  !files.isEmpty else { return false }
            if #available(macOS 14.0, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
            self.window?.makeKeyAndOrderFront(nil)
            let settings = Settings()
            let sorted = Audition.arrivals(files, scene: scene, library: settings.library, styles: settings.stylesFolder)
            if !sorted.strays.isEmpty { self.tell(.refusal(AuditionWords.strays(sorted.strays))) }
            if !sorted.members.isEmpty { self.comeOn(sorted.members.map { ($0.member, $0.part) }) }
            if !sorted.others.isEmpty { self.importFiles(sorted.others) }
            return true
        })
    }

    /// Keep: each member's Now made its Before.
    private func keep(_ files: [URL]) {
        for file in files { audition.keep(file) }
        rosterChanged()
    }

    /// Discard: each member's file put back as it came on, and its Before kept as it was. A file changed between
    /// reading and writing is refused and said.
    private func discard(_ files: [URL]) {
        for file in files {
            do { try audition.discard(file) } catch { tell(.failure("\(audition.member(at: file)?.name ?? file.lastPathComponent) was not put back: \(error)")) }
        }
        rosterChanged()
    }

    /// A member taken off the roster, asked Keep or Discard first where it has changed.
    private func takeOff(_ file: URL) {
        guard let member = audition.member(at: file) else { return }
        guard member.changed else {
            do { try audition.takeOff(file) } catch { tell(.failure("\(member.name) was not taken off: \(error)")) }
            return rosterChanged()
        }
        ask(AuditionWords.takingOff(member)) { [weak self] answer in
            guard let self, answer < 2 else { return }
            if answer == 0 { self.audition.keep(file) } else { self.discard([file]) }
            self.audition.remove(file)
            self.rosterChanged()
        }
    }

    /// An Audition question as a sheet, answered by the index of the button pressed.
    private func ask(_ ask: AuditionWords.Ask, _ answered: @escaping (Int) -> Void) {
        let alert = NSAlert()
        alert.messageText = ask.message
        alert.informativeText = ask.info
        for title in ask.buttons { alert.addButton(withTitle: title) }
        alert.buttons.last?.keyEquivalent = "\u{1b}"
        let answer: (NSApplication.ModalResponse) -> Void = { response in answered(response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue) }
        if let window { alert.beginSheetModal(for: window, completionHandler: answer) } else { answer(alert.runModal()) }
    }

    /// A window with changed members on audition asks Keep All or Discard All before it closes.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Asked once for this close: a close the document then cancels asks again next time.
        if closingAsked {
            closingAsked = false
            return true
        }
        rosterInHand()
        let changed = audition.changed
        guard !changed.isEmpty, AuditionWords.offered(isCastMember: doc.isCastMember) else { return true }
        ask(AuditionWords.closing(changed)) { [weak self] answer in
            guard let self, answer < 2 else { return }
            if answer == 0 { self.keep(changed.map(\.file)) } else { self.discard(changed.map(\.file)) }
            self.closingAsked = true
            // The sheet is still attached while its answer runs, and a window with a sheet refuses to close.
            DispatchQueue.main.async { sender.performClose(nil) }
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        prompt.keepDraft()
        keepWindowSize()
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
        if let spaceMonitor { NSEvent.removeMonitor(spaceMonitor) }
        spaceMonitor = nil
        pause()
        generation += 1
        filling.removeAll()
        cache.removeAll()
    }
}
