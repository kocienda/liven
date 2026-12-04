// The timeline under the canvas, in the transport's place: top to bottom, the Score Header, a strip that is a player's transport, the
// disclosure button that expands and collapses the rows and the time and frame number at its left, the end's at its
// right, between them Go to Start, Back One Frame, Play or Pause,
// Forward One Frame and Go to End, and the loop toggle and a zoom slider at the far right; a ruler of seconds with
// the playhead's head, where a press puts the
// playhead and a drag scrubs; and the rows, a column of names at the left and the lanes to its right on the ruler's
// scale, scrolling sideways when zoomed. The playhead is one line from the ruler down through the rows.
//
// It holds no state of the scene's own: the window controller tells it what to show and hears what is pressed. None
// of it takes the keyboard, so Space and the arrows always reach the Playback menu. The scale fits the scene and half a
// second past its end (`TimelineScale`), and holds still while a drag on the timeline is under way. Along its top
// edge is the boundary with the canvas, which drags.
//
// What is selected is the window's (`TimelinePicking`): a click on a row's name, on a bar, on a beat's or a still's
// marker or on empty rows is told to the controller, which says back what is selected. A selected thing's row is
// highlighted and scrolled into view, its groups opened; a selected act's bar is outlined, and a selected beat's or
// still's marker filled.

import AppKit
import LivenAppCore
import LivenKit

final class TimelineView: NSView {
    /// The width of the names' column, which does not scroll sideways.
    static let namesWidth: CGFloat = 160

    var onPlay: () -> Void = {}
    /// The disclosure button pressed: the rows to expand or collapse.
    var onFold: () -> Void = {}
    /// One of the transport's buttons either side of Play.
    var onTransport: (TransportButton) -> Void = { _ in }
    enum TransportButton { case start, back, forward, end }
    var onLoop: () -> Void = {}
    /// A press or a drag on the ruler, at a frame.
    var onScrub: (Int) -> Void = { _ in }
    /// The boundary with the canvas dragged: the height the timeline is asked to be, and whether the drag has ended.
    var onHeight: (CGFloat, Bool) -> Void = { _, _ in }
    /// The folded height changed, as the markers in the folded track pack into more lanes or fewer.
    var onFoldedHeight: (Double) -> Void = { _ in }
    /// The folded height last told.
    private var foldedKept = TimelineHeights.folded
    /// A click on a row's name, with Shift or not.
    var onRow: (TimelineRow, Bool) -> Void = { _, _ in }
    /// A row's eye or lock pressed.
    var onFlag: (TimelineRow, Hiding.Key) -> Void = { _, _ in }
    /// A row dragged among its siblings and dropped.
    var onReorder: (TimelineRow, TimelineReordering.Place) -> Void = { _, _ in }
    /// A press on a bar of a row: on its body or its end's handle, at a time.
    var onBar: (TimelineBar, TimelineRow, TimelineDragging.Handle, Double) -> Void = { _, _, _, _ in }
    /// A press on a clock's handle on a row, at a time; it is dragged through `onBarDrag`, as a bar is.
    var onClock: (TimelineRow, Double) -> Void = { _, _ in }
    /// The bar pressed dragged, once it has gone 3 points, to a time with the keys held, and whether the mouse has
    /// come up: an end comes whether it went that far or not.
    var onBarDrag: (Double, NSEvent.ModifierFlags, Bool) -> Void = { _, _, _ in }
    /// A press on a marker of the ruler: a beat's, or the end's.
    var onMarker: (TimelineRulerView.Marker) -> Void = { _ in }
    /// The marker pressed dragged, once it has gone 3 points, by so many seconds with the keys held, and whether the
    /// mouse has come up: an end comes whether it went that far or not.
    var onMarkerDrag: (TimelineRulerView.Marker, Double, NSEvent.ModifierFlags, Bool) -> Void = { _, _, _, _ in }
    /// A double-click on empty ruler, at a time: a beat to add.
    var onAddBeat: (Double) -> Void = { _ in }
    /// A right-click on the ruler at a time, never before 0: the menu it shows, or none.
    var onRulerMenu: (Double) -> NSMenu? = { _ in nil }
    /// A double-click on the `k`th go's marker, which chooses the state it goes to on the canvas.
    var onGoChosen: (Int) -> Void = { _ in }
    /// A beat's or a still's name typed in its marker: the marker as it was named and the new name, or nil where
    /// the typing was canceled.
    var onRenamed: (TimelineRulerView.Marker, String?) -> Void = { _, _ in }
    /// A double-click on a row's name: the thing to name anew, which the window answers with `editName(ofRow:as:)`.
    var onRenameRow: (SceneFile.Address) -> Void = { _ in }
    /// A thing's name typed in its row: the thing and the new name, or nil where the typing was canceled.
    var onRowRenamed: (SceneFile.Address, String?) -> Void = { _, _ in }
    /// A click on empty rows.
    var onEmpty: () -> Void = {}

    private let strip = NSView()
    private let play = NSButton()
    private let disclosure = NSButton()
    private let toStart = NSButton(), back = NSButton(), forward = NSButton(), toEnd = NSButton()
    private let readout = NSTextField(labelWithString: "")
    private let endReadout = NSTextField(labelWithString: "")
    private let loop = NSButton()
    private let zoom = NSSlider()
    private let ruler = TimelineRulerView()
    private let narrationLane = TimelineNarrationView()
    private let names = TimelineNamesView()
    private let rows = NSScrollView()
    private let lanes = TimelineLanesView()
    private let boundary = TimelineBoundaryView()

    private var timeline = Timeline(fps: 30, frames: 1)
    private var playheadFrame = 0
    private var length = 0.0
    /// The scale a drag on the timeline found when it was pressed, kept until the mouse comes up.
    private var frozen: TimelineScale?
    /// The timeline's height when its boundary with the canvas was pressed.
    private var heightAtPress: CGFloat = 0
    /// Every row of the scene, groups open or closed.
    private var allRows: [TimelineRow] = []
    /// The groups closed by their triangles, kept while the window is open.
    private var closed: Set<SceneFile.Address> = []
    /// The things with copies that have been shown: each starts closed the first time it is, and is then left as
    /// its triangle leaves it.
    private var seenFolds: Set<SceneFile.Address> = []
    /// What is selected, as the controller last said.
    private var selected: [SceneFile.Address] = []
    /// A row's graph lanes, from the drawing's runs, as the controller gives them.
    var graphs: (TimelineRow) -> [TimelineGraph] = { _ in [] }
    /// The rows whose graph lanes are open, kept while the window is open, and the lanes worked out for them since
    /// the scene last changed.
    private var openGraphs: Set<TimelineGraphs.Key> = []
    private var graphCache: [TimelineGraphs.Key: [TimelineGraph]] = [:]
    /// The field a beat's or a still's name is typed in, over its marker, and the marker as it was named before.
    private var nameField: NSTextField?
    private var renaming: TimelineRulerView.Marker?
    /// The thing whose row's name is being typed in `nameField`, when it is a row's rather than a marker's.
    private var renamingRow: SceneFile.Address?
    /// One line in the strip saying why the timeline changes nothing: a pile, a `.json` scene. Nil for none.
    var note: String? {
        didSet {
            noteLabel.stringValue = note ?? ""
            noteLabel.isHidden = note == nil
            needsLayout = true
        }
    }
    /// The last drawing's timeline, kept under the bar while the file does not read: drawn faint, and it changes
    /// nothing. The strip and the ruler still play and scrub.
    var grayed = false {
        didSet {
            for v in [names, rows] as [NSView] { v.alphaValue = grayed ? 0.4 : 1 }
            ruler.grayed = grayed
            narrationLane.grayed = grayed
        }
    }
    private let noteLabel = NSTextField(labelWithString: "")

    /// What the ruler and the readout count in, as View ▸ Ruler Units last said for every window.
    var units = RulerUnits.seconds {
        didSet {
            guard units != oldValue else { return }
            ruler.units = units
            readout.stringValue = units.readout(frame: playheadFrame, timeline: timeline)
            endReadout.stringValue = units.end(timeline: timeline)
            needsLayout = true
        }
    }

    /// Whether only the strip and the ruler show, the rows folded away until the disclosure button expands them.
    var folded = false {
        didSet {
            rows.isHidden = folded
            names.isHidden = folded
            showDisclosure()
            window?.invalidateCursorRects(for: boundary)
            needsLayout = true
        }
    }

    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        for (button, symbol, tip, action) in [
            (toStart, "backward.end.fill", "Go to Start", #selector(pressStart)),
            (back, "backward.frame.fill", "Back One Frame", #selector(pressBack)),
            (play, "play.fill", "Play", #selector(pressPlay)),
            (forward, "forward.frame.fill", "Forward One Frame", #selector(pressForward)),
            (toEnd, "forward.end.fill", "Go to End", #selector(pressEnd)),
        ] as [(NSButton, String, String, Selector)] {
            button.bezelStyle = .texturedRounded
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
            button.symbolConfiguration = .init(pointSize: button === play ? 17 : 13, weight: .regular)
            button.contentTintColor = .secondaryLabelColor
            button.toolTip = tip
            button.target = self
            button.action = action
            button.refusesFirstResponder = true
        }
        play.contentTintColor = .labelColor

        disclosure.bezelStyle = .texturedRounded
        disclosure.isBordered = false
        disclosure.imagePosition = .imageOnly
        disclosure.symbolConfiguration = .init(pointSize: 11, weight: .semibold)
        disclosure.contentTintColor = .secondaryLabelColor
        disclosure.target = self
        disclosure.action = #selector(pressDisclosure)
        disclosure.refusesFirstResponder = true
        showDisclosure()

        for label in [readout, endReadout] {
            label.font = .monospacedDigitSystemFont(ofSize: Pane.body, weight: .regular)
            label.textColor = .secondaryLabelColor
        }

        loop.setButtonType(.pushOnPushOff)
        loop.bezelStyle = .texturedRounded
        loop.isBordered = false
        loop.imagePosition = .imageOnly
        loop.image = NSImage(systemSymbolName: "repeat", accessibilityDescription: "Loop")
        loop.toolTip = "Loop"
        loop.target = self
        loop.action = #selector(pressLoop)
        loop.refusesFirstResponder = true

        zoom.minValue = 0
        zoom.maxValue = 1
        zoom.doubleValue = 0
        zoom.isContinuous = true
        zoom.toolTip = "Zoom"
        zoom.target = self
        zoom.action = #selector(zoomed)
        zoom.refusesFirstResponder = true

        noteLabel.font = Pane.caption
        noteLabel.textColor = .secondaryLabelColor
        noteLabel.lineBreakMode = .byTruncatingTail
        noteLabel.isHidden = true
        for v in [disclosure, toStart, back, play, forward, toEnd, readout, endReadout, loop, zoom, noteLabel] as [NSView] { strip.addSubview(v) }

        rows.documentView = lanes
        rows.hasHorizontalScroller = true
        rows.hasVerticalScroller = true
        rows.autohidesScrollers = true
        rows.drawsBackground = false
        rows.horizontalScrollElasticity = .none
        rows.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: rows.contentView)

        for v in [strip, ruler, narrationLane, names, rows, boundary] as [NSView] { addSubview(v) }

        ruler.onPress = { [weak self] x, phase in self?.rulerPressed(x: x, phase: phase) }
        ruler.onMarker = { [weak self] marker in
            self?.freezeScale()
            self?.onMarker(marker)
        }
        ruler.onMarkerDrag = { [weak self] marker, delta, keys, ended in
            self?.onMarkerDrag(marker, delta, keys, ended)
            if ended {
                self?.lanes.guide = nil
                self?.thawScale()
            }
        }
        ruler.onMenu = { [weak self] x in
            guard let self else { return nil }
            return self.onRulerMenu(max(self.scale.time(at: Double(x - self.rulerLeft) + self.rulerOffset), 0))
        }
        ruler.onDoubleClick = { [weak self] marker, x in
            guard let self else { return }
            switch marker {
            case .beat(let name)?: self.editName(of: .beat(name))
            case .still(let name)?: self.editName(of: .still(name))
            case .go(let k)?: self.onGoChosen(k)
            case .end?, .shot?, .poster?: return
            case nil: self.onAddBeat(max(self.scale.time(at: Double(x - self.rulerLeft) + self.rulerOffset), 0))
            }
        }
        names.onToggle = { [weak self] address in self?.toggle(address) }
        names.onGraph = { [weak self] row in self?.toggleGraphs(row) }
        names.onRow = { [weak self] row, shift in self?.onRow(row, shift) }
        names.onFlag = { [weak self] row, key in self?.onFlag(row, key) }
        names.onReorder = { [weak self] row, place in self?.onReorder(row, place) }
        names.onRename = { [weak self] row in self?.onRenameRow(row.address) }
        names.onEmpty = { [weak self] in self?.onEmpty() }
        lanes.onBar = { [weak self] bar, row, handle, t in
            self?.freezeScale()
            self?.onBar(bar, row, handle, t)
        }
        lanes.onClock = { [weak self] row, t in
            self?.freezeScale()
            self?.onClock(row, t)
        }
        lanes.onDrag = { [weak self] t, keys, ended in
            self?.onBarDrag(t, keys, ended)
            if ended {
                self?.lanes.guide = nil
                self?.thawScale()
            }
        }
        lanes.onEmpty = { [weak self] in self?.onEmpty() }
        boundary.onPress = { [weak self] in self?.heightAtPress = self?.bounds.height ?? 0 }
        boundary.onDoubleClick = { [weak self] in self?.onFold() }
        boundary.onDrag = { [weak self] dy, ended in
            guard let self else { return }
            self.onHeight(self.heightAtPress + dy, ended)
        }
        update(frame: 0, timeline: Timeline(fps: 30, frames: 1), length: 0, playing: false, looping: false, enabled: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { NotificationCenter.default.removeObserver(self) }

    /// Shows the playhead at frame `f` of a scene `length` seconds long.
    /// Whether Play's button shows Pause; nil until it has been told.
    private var shownPlaying: Bool?

    func update(frame f: Int, timeline: Timeline, length: Double, playing: Bool, looping: Bool, enabled: Bool) {
        // Asked at every frame of a playing scene: Play's picture is made only when it changes.
        if playing != shownPlaying {
            shownPlaying = playing
            play.image = NSImage(systemSymbolName: playing ? "pause.fill" : "play.fill", accessibilityDescription: playing ? "Pause" : "Play")
            play.toolTip = playing ? "Pause" : "Play"
        }
        loop.state = looping ? .on : .off
        readout.stringValue = units.readout(frame: f, timeline: timeline)
        endReadout.stringValue = units.end(timeline: timeline)
        endReadout.isHidden = !enabled
        for c in [toStart, back, play, forward, toEnd, loop, zoom] as [NSControl] { c.isEnabled = enabled }
        ruler.enabled = enabled
        let rescale = timeline != self.timeline || length != self.length
        self.timeline = timeline
        self.playheadFrame = f
        self.length = length
        if rescale { needsLayout = true } else { showPlayhead() }
    }

    /// The scene's rows, from its schedule: none for a scene that has none.
    var sceneRows: [TimelineRow] {
        get { allRows }
        set {
            allRows = newValue
            graphCache = [:]
            let folds = TimelineRows.foldedAtFirst(newValue, chosen: chosenShot).subtracting(seenFolds)
            closed.formUnion(folds)
            seenFolds.formUnion(folds)
            showRows()
        }
    }

    /// The chosen shot, whose row stands open while every other shot's is one row.
    private var chosenShot: String?

    /// The chosen shot changed: its row is opened and the other shots' rows closed. With none chosen the rows stay
    /// as they are.
    func open(shot: String?) {
        chosenShot = shot
        ruler.selectedShot = shot
        guard let shot else { return }
        for row in allRows where row.shot != nil {
            if row.name == shot { closed.remove(row.address) } else if row.opens { closed.insert(row.address) }
            seenFolds.insert(row.address)
        }
        showRows()
    }

    /// A movie's shots, each a stretch of the ruler's band with its marker at its start; none for any other scene.
    var shots: [TimelineShots.Stretch] = [] {
        didSet {
            guard shots != oldValue else { return }
            let banded = ruler.band
            ruler.shots = shots
            if ruler.band != banded { needsLayout = true }
        }
    }

    /// A movie's scenes, each a stretch of a band over the shots'; none where it has no scenes.
    var scenes: [TimelineShots.SceneStretch] = [] {
        didSet {
            guard scenes != oldValue else { return }
            let banded = ruler.band
            ruler.scenes = scenes
            if ruler.band != banded { needsLayout = true }
        }
    }

    /// The take's time for each of the video's, by which the Sound channel draws the take's waveform.
    var takeMap: TakeMap {
        get { narrationLane.map }
        set { narrationLane.map = newValue }
    }

    /// The scene's narration, as the lane under the ruler draws it while the rows show; nil for none, and no lane.
    var narration: NarrationLane? {
        get { narrationLane.lane }
        set {
            let shown = narrationLane.lane != nil
            narrationLane.lane = newValue
            if shown != (newValue != nil) { needsLayout = true }
        }
    }

    /// Whether the pointer is over the narration's lane, where a beat dragged from the ruler is carried onto a word.
    var pointerOnNarration: Bool {
        guard !narrationLane.isHidden, let window else { return false }
        let p = narrationLane.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        return narrationLane.bounds.contains(p)
    }

    /// The word a beat's drag is over, lit on the lane; nil for none.
    var narrationTarget: Int? {
        get { narrationLane.target }
        set { narrationLane.target = newValue }
    }

    /// The words selected, outlined on the lane.
    var wordsSelected: ClosedRange<Int>? {
        get { narrationLane.selected }
        set { narrationLane.selected = newValue }
    }

    /// A press on the lane, on a word or on none, with or without Shift; and a drag across it reaching a word.
    var onWordPress: ((Int?, Bool) -> Void)? {
        get { narrationLane.onPress }
        set { narrationLane.onPress = newValue }
    }
    var onWordDrag: ((Int) -> Void)? {
        get { narrationLane.onDrag }
        set { narrationLane.onDrag = newValue }
    }

    /// The scene's beats, earliest first, as markers on the ruler and faint lines down the rows.
    var beats: [SceneSchedule.Beat] = [] {
        didSet {
            ruler.beats = beats
            lanes.beats = beats
        }
    }

    /// The time a drag has snapped to, drawn as a guide down the rows; nil for none.
    var guide: Double? {
        get { lanes.guide }
        set { lanes.guide = newValue }
    }

    /// The scene's stills, earliest first, as markers on the ruler, drawn apart from the beats'.
    var stills: [SceneSchedule.Still] {
        get { ruler.stills }
        set { ruler.stills = newValue }
    }
    /// The scene's gos, each a marker on the ruler.
    var goes: [SceneSchedule.Go] {
        get { ruler.goes }
        set { ruler.goes = newValue }
    }
    /// The gos that write no `to`, by their place among the gos: each sets a face and is labeled by it alone.
    var faceGoes: Set<Int> {
        get { ruler.faceGoes }
        set { ruler.faceGoes = newValue }
    }
    /// The movie's poster frame, drawn on the ruler as the Storyboard draws a board frame: a flag.
    var poster: Double? {
        get { ruler.poster }
        set { ruler.poster = newValue }
    }

    /// Whether the end is a marker that drags, which it is where the file says `end`.
    var endMarker: Bool {
        get { ruler.endMarker }
        set { ruler.endMarker = newValue }
    }

    /// The scene's length as a drag of the end has it, drawn on the frozen scale; nil puts back the drawing's.
    func previewLength(_ preview: Double?) {
        ruler.length = preview ?? length
        lanes.length = preview ?? length
    }

    /// Opens a beat's or a still's name for typing, in a field over its marker, the name selected. Return or a click
    /// away renames it to what was typed; Escape leaves it.
    func editName(of marker: TimelineRulerView.Marker) {
        finishNaming(commit: false)
        layoutSubtreeIfNeeded()
        guard marker != .end, let m = ruler.markers().first(where: { $0.marker == marker }) else { return }
        let field = NSTextField(string: m.name)
        field.font = TimelineRulerView.beatFont
        field.frame = NSRect(x: m.tag.minX, y: m.tag.minY - 1, width: max(m.tag.width + 24, 90), height: m.tag.height + 4)
        field.delegate = self
        ruler.addSubview(field)
        nameField = field
        renaming = marker
        window?.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    private func finishNaming(commit: Bool) {
        guard let field = nameField else { return }
        let typed = field.stringValue.trimmingCharacters(in: .whitespaces)
        if let row = renamingRow {
            nameField = nil
            renamingRow = nil
            field.removeFromSuperview()
            return onRowRenamed(row, commit ? typed : nil)
        }
        guard let old = renaming else { return }
        nameField = nil
        renaming = nil
        field.removeFromSuperview()
        onRenamed(old, commit ? typed : nil)
    }

    /// Opens a thing's name for typing, in a field over its row's name, the name it has (`name`, empty for a shape
    /// with none) selected. Return or a click away renames it to what was typed; Escape leaves it.
    func editName(ofRow address: SceneFile.Address, as name: String) {
        finishNaming(commit: false)
        layoutSubtreeIfNeeded()
        guard let r = names.nameRect(of: address) else { return }
        let field = NSTextField(string: name)
        field.placeholderString = "Unnamed"
        field.font = .systemFont(ofSize: Pane.rowName)
        field.frame = NSRect(x: r.minX - 3, y: r.midY - 10, width: max(r.width + 6, 90), height: 20)
        field.delegate = self
        names.addSubview(field)
        nameField = field
        renamingRow = address
        window?.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    /// The things the chosen state gives a value, whose rows carry a dot in the go markers' tint; none at Rest.
    var overridden: Set<SceneFile.Address> {
        get { names.overridden }
        set { names.overridden = newValue }
    }

    /// What is selected: the things, and the act or beat beside them. A thing newly selected has its row shown, its
    /// groups opened and the rows scrolled to it.
    func show(selected: [SceneFile.Address], part: TimelinePart?) {
        let changed = selected != self.selected
        self.selected = selected
        let set = Set(selected)
        names.selected = set
        lanes.selected = set
        lanes.part = part
        if case .beat(let name) = part { ruler.selectedBeat = name } else { ruler.selectedBeat = nil }
        if case .still(let name) = part { ruler.selectedStill = name } else { ruler.selectedStill = nil }
        if case .go(let k) = part { ruler.selectedGo = k } else { ruler.selectedGo = nil }
        ruler.selectedPoster = part == .poster
        if changed, let first = selected.first { reveal(first) }
    }

    /// Opens the groups a thing is in and scrolls its row into view.
    private func reveal(_ address: SceneFile.Address) {
        var up = allRows.first { $0.address == address }?.parent
        var opened = false
        while let group = up {
            if closed.remove(group) != nil { opened = true }
            up = allRows.first { $0.address == group }?.parent
        }
        if opened { showRows() }
        guard let i = names.rows.firstIndex(where: { $0.address == address }) else { return }
        layoutSubtreeIfNeeded()
        let h = CGFloat(TimelineHeights.row)
        let visible = rows.contentView.bounds
        let top = CGFloat(names.stack.top(of: i)), bottom = top + h
        var y = visible.minY
        if top < visible.minY { y = top } else if bottom > visible.maxY { y = bottom - visible.height }
        guard y != visible.minY else { return }
        rows.contentView.scroll(to: NSPoint(x: visible.minX, y: max(y, 0)))
        rows.reflectScrolledClipView(rows.contentView)
    }

    /// A group's triangle: its children hidden or shown.
    private func toggle(_ address: SceneFile.Address) {
        if closed.contains(address) { closed.remove(address) } else { closed.insert(address) }
        showRows()
    }

    /// A row's graph button: its lanes opened or closed.
    private func toggleGraphs(_ row: TimelineRow) {
        let key = TimelineGraphs.Key(row)
        if openGraphs.remove(key) == nil { openGraphs.insert(key) }
        showRows()
    }

    /// The lanes of a row, worked out once for the scene as it stands.
    private func lanes(of row: TimelineRow) -> [TimelineGraph] {
        let key = TimelineGraphs.Key(row)
        if let kept = graphCache[key] { return kept }
        let made = graphs(row)
        graphCache[key] = made
        return made
    }

    private func showRows() {
        let shown = TimelineRows.visible(allRows, closed: closed)
        var open: [Int: [TimelineGraph]] = [:]
        for (i, row) in shown.enumerated() where openGraphs.contains(TimelineGraphs.Key(row)) {
            let made = lanes(of: row)
            if !made.isEmpty { open[i] = made }
        }
        let stack = TimelineStack(count: shown.count) { open[$0]?.count ?? 0 }
        names.rows = shown
        names.closed = closed
        names.stack = stack
        names.graphs = open
        names.opened = openGraphs
        lanes.rows = shown
        lanes.stack = stack
        lanes.graphs = open
        needsLayout = true
    }

    // MARK: the scale

    /// The lanes' visible size: what the rows' frame leaves beside a vertical scroller, where the rows are taller than
    /// it and scrollers take room, so a scale that fits never scrolls sideways.
    private var visibleLanes: NSSize {
        let frame = rows.frame.size
        let tall = lanes.contentHeight > frame.height
        return NSScrollView.contentSize(forFrameSize: frame, horizontalScrollerClass: nil, verticalScrollerClass: tall ? NSScroller.self : nil,
                                        borderType: rows.borderType, controlSize: .regular, scrollerStyle: NSScroller.preferredScrollerStyle)
    }

    private var lanesWidth: Double { max(Double(visibleLanes.width), 1) }

    /// The scale on screen: the one a drag froze, else the one that fits the scene, at the zoom asked for while the
    /// rows show and across the whole track while they are folded away.
    var scale: TimelineScale {
        if let frozen { return frozen }
        guard folded else { return lanesScale }
        return foldedScale
    }

    /// The folded track's scale: the whole scene across it.
    private var foldedScale: TimelineScale {
        let width = max(Double(bounds.width) - 2 * TimelineHeights.foldedInset, 1)
        return TimelineScale.fitted(width: width, length: length, fps: timeline.fps)
    }

    /// The lanes the markers stand in across the folded track, whether or not the rows show, since the folded
    /// height is the least the window gives the timeline.
    var foldedLanes: Int { ruler.placement(at: foldedScale).lanes }
    /// The folded timeline's height: its track as tall as its lanes of markers.
    var foldedHeight: Double { TimelineHeights.folded(lanes: foldedLanes) }

    /// The rows' scale, kept at its zoom while they are folded away.
    private var lanesScale: TimelineScale {
        TimelineScale.fitted(width: lanesWidth, length: length, fps: timeline.fps, zoom: zoom.doubleValue)
    }

    /// Where the ruler's time begins: past the names' column, or at the folded track's edge.
    private var rulerLeft: CGFloat { folded ? CGFloat(TimelineHeights.foldedInset) : Self.namesWidth }
    /// The ruler's sideways scroll: the rows', and none while they are folded away, the track showing the whole scene.
    private var rulerOffset: Double { folded ? 0 : offset }

    /// Holds the scale still for a drag, whatever the scene's length becomes in the drag's preview.
    func freezeScale() { frozen = scale }

    /// Lets the scale fit the scene again, as the mouse comes up.
    func thawScale() {
        frozen = nil
        needsLayout = true
    }

    /// The lanes' horizontal scroll, in points.
    private var offset: Double { Double(rows.contentView.bounds.origin.x) }
    /// The rows' vertical scroll, in points, which the names follow.
    private var verticalOffset: CGFloat { rows.contentView.bounds.origin.y }

    override func layout() {
        super.layout()
        let w = bounds.width
        // The ruler is taller by its shots' band where the scene is a movie with shots and the rows show.
        self.ruler.banded = !folded
        // And as tall as the lanes its markers stand in at the scale on screen, which zooming changes at once.
        let s = scale
        self.ruler.scale = s
        self.ruler.length = length
        let strip = CGFloat(TimelineHeights.strip), ruler = CGFloat(TimelineHeights.ruler(lanes: self.ruler.lanes)) + self.ruler.band
        self.strip.frame = NSRect(x: 0, y: 0, width: w, height: strip)
        // As wide as the end's text, the widest the time can be in digits of one width, so a frame number gaining a
        // digit as the scene plays is never cut.
        readout.sizeToFit()
        readout.frame.size.width = max(readout.frame.width, endReadout.fittingSize.width)
        disclosure.frame = NSRect(x: 6, y: (strip - 24) / 2, width: 24, height: 24)
        readout.frame.origin = NSPoint(x: disclosure.frame.maxX + 4, y: (strip - readout.frame.height) / 2)
        // Folded, the track shows the whole scene, so there is nothing to zoom and the loop toggle ends the strip.
        zoom.isHidden = folded
        // The five buttons are centered on the strip, as a player's are, and kept clear of the readouts either side.
        let buttons = [toStart, back, play, forward, toEnd]
        let widths: [CGFloat] = buttons.map { $0 === play ? 36 : 30 }
        let total = widths.reduce(0, +)
        endReadout.sizeToFit()
        // In a narrow Stage the zoom slider gives up width first, so the end's readout stays clear of the buttons.
        let taken = readout.frame.maxX + 12 + total + 12 + endReadout.frame.width + 8 + 28 + 12 + 12
        let zoomWidth = min(120, max(48, w - taken)).rounded(.down)
        // As tall as the slider says it is, so its knob is never cut.
        let zoomHeight = min(max(zoom.fittingSize.height, 18), strip).rounded(.up)
        zoom.frame = NSRect(x: w - 12 - zoomWidth, y: ((strip - zoomHeight) / 2).rounded(), width: zoomWidth, height: zoomHeight)
        loop.frame = NSRect(x: (folded ? w - 8 : zoom.frame.minX - 12) - 28, y: (strip - 24) / 2, width: 28, height: 24)
        endReadout.frame.origin = NSPoint(x: loop.frame.minX - 8 - endReadout.frame.width, y: (strip - endReadout.frame.height) / 2)
        var x = max(min((w - total) / 2, endReadout.frame.minX - 12 - total), readout.frame.maxX + 12).rounded()
        for (button, width) in zip(buttons, widths) {
            button.frame = NSRect(x: x, y: (strip - 28) / 2, width: width, height: 28)
            x += width
        }
        noteLabel.sizeToFit()
        let noteLeft = toEnd.frame.maxX + 16
        let noteRight = (endReadout.isHidden ? loop.frame.minX : endReadout.frame.minX) - 16
        let noteWidth = min(noteLabel.frame.width, max(noteRight - noteLeft, 0))
        noteLabel.frame = NSRect(x: noteRight - noteWidth, y: (strip - noteLabel.frame.height) / 2, width: noteWidth, height: noteLabel.frame.height)
        self.ruler.frame = NSRect(x: 0, y: strip, width: w, height: folded ? max(bounds.height - strip, 0) : ruler)
        // The narration's lane stands under the ruler while the rows show and the scene has words.
        let laneHeight: CGFloat = folded || narrationLane.lane == nil ? 0 : CGFloat(NarrationLane.height)
        narrationLane.isHidden = laneHeight == 0
        narrationLane.frame = NSRect(x: 0, y: strip + ruler, width: w, height: laneHeight)
        let top = strip + ruler + laneHeight
        names.frame = NSRect(x: 0, y: top, width: Self.namesWidth, height: max(bounds.height - top, 0))
        rows.frame = NSRect(x: Self.namesWidth, y: top, width: max(w - Self.namesWidth, 0), height: max(bounds.height - top, 0))
        boundary.frame = NSRect(x: 0, y: 0, width: w, height: TimelineBoundaryView.height)
        let rowsScale = folded ? lanesScale : s
        let visible = visibleLanes
        // Floored, so a scale that fits by arithmetic never asks for a scroller by a rounding.
        lanes.frame = NSRect(x: 0, y: 0, width: max(CGFloat(rowsScale.contentWidth).rounded(.down), visible.width), height: max(lanes.contentHeight, visible.height))
        lanes.scale = rowsScale
        lanes.length = length
        self.ruler.scale = s
        self.ruler.length = length
        self.ruler.fps = timeline.fps
        self.ruler.left = rulerLeft
        self.ruler.right = folded ? CGFloat(TimelineHeights.foldedInset) : 0
        self.ruler.track = folded
        narrationLane.scale = s
        narrationLane.left = rulerLeft
        showPlayhead()
        // The window holds the timeline at least folded, and folded at that: tell it when the track's lanes move.
        let least = foldedHeight
        if least != foldedKept {
            foldedKept = least
            DispatchQueue.main.async { [weak self] in self?.onFoldedHeight(least) }
        }
    }

    private func showPlayhead() {
        let t = timeline.time(of: playheadFrame)
        ruler.playhead = t
        ruler.offset = rulerOffset
        lanes.playhead = t
        narrationLane.playhead = t
        narrationLane.offset = rulerOffset
    }

    @objc private func scrolled(_ note: Notification) {
        ruler.offset = rulerOffset
        narrationLane.offset = rulerOffset
        names.offset = verticalOffset
    }

    @objc private func zoomed(_ sender: Any?) { zoom(keeping: Double(rows.contentSize.width) / 2) }

    /// A pinch on the ruler or the rows widens or narrows the scale.
    override func magnify(with event: NSEvent) {
        guard zoom.isEnabled, !folded else { return }
        zoom.doubleValue = min(max(zoom.doubleValue + Double(event.magnification), 0), 1)
        let p = rows.contentView.convert(event.locationInWindow, from: nil)
        zoom(keeping: Double(p.x) - offset)
    }

    /// Lays the lanes out at the slider's zoom, keeping the time that was `x` points into the visible lanes there.
    private func zoom(keeping x: Double) {
        let before = TimelineScale.fitted(width: lanesWidth, length: length, fps: timeline.fps, zoom: zoom.doubleValue)
        let t = (offset + x) / (lanes.scale?.pointsPerSecond ?? before.pointsPerSecond)
        needsLayout = true
        layoutSubtreeIfNeeded()
        let most = max(Double(lanes.frame.width - rows.contentSize.width), 0)
        rows.contentView.scroll(to: NSPoint(x: min(max(t * scale.pointsPerSecond - x, 0), most), y: rows.contentView.bounds.origin.y))
        rows.reflectScrolledClipView(rows.contentView)
    }

    // MARK: scrubbing

    private func rulerPressed(x: CGFloat, phase: TimelineRulerView.Phase) {
        switch phase {
        case .down: freezeScale()
        case .up:
            thawScale()
            return
        case .drag: break
        }
        let t = scale.time(at: Double(x - rulerLeft) + rulerOffset)
        onScrub(timeline.clamp(Int((t * timeline.fps).rounded())))
    }

    @objc private func pressPlay(_ sender: Any?) { onPlay() }
    @objc private func pressDisclosure(_ sender: Any?) { onFold() }

    /// The disclosure button as the rows stand: right while they are folded away, down while they show, as a
    /// disclosure triangle's.
    private func showDisclosure() {
        let tip = folded ? "Expand Score" : "Collapse Score"
        disclosure.image = NSImage(systemSymbolName: folded ? "chevron.right" : "chevron.down", accessibilityDescription: tip)
        disclosure.toolTip = tip
    }
    @objc private func pressStart(_ sender: Any?) { onTransport(.start) }
    @objc private func pressBack(_ sender: Any?) { onTransport(.back) }
    @objc private func pressForward(_ sender: Any?) { onTransport(.forward) }
    @objc private func pressEnd(_ sender: Any?) { onTransport(.end) }
    @objc private func pressLoop(_ sender: Any?) { onLoop() }
}

extension TimelineView: NSTextFieldDelegate {
    func controlTextDidEndEditing(_ note: Notification) { finishNaming(commit: true) }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        finishNaming(commit: false)
        return true
    }
}

/// The ruler, in two bands `TimelineHeights` places: on top the time, in seconds, frames or timecode, with ticks
/// across the lanes and the playhead's head; under it, nearer the rows, the beats' markers, the stills' and the end's
/// where the file says it. Both are grayed past the scene's end. A still's marker is drawn apart from a beat's: an
/// outlined tag in orange under a small diamond, where a beat's is a filled tag in teal. A marker drags; a
/// double-click on a beat's or a still's names it anew, and one on empty ruler adds a beat there.
final class TimelineRulerView: NSView, NSViewToolTipOwner {
    enum Phase { case down, drag, up }
    /// A marker on the ruler: a beat or a still, by name, a movie's shot, by name, or the end.
    enum Marker: Equatable {
        case beat(String)
        case still(String)
        /// A `go`, by its place among the gos.
        case go(Int)
        /// A shot's start, which drags onto a word.
        case shot(String)
        /// The movie's poster frame: a flag in the time band, as the Storyboard's board frame is.
        case poster
        case end
    }
    var onPress: (CGFloat, Phase) -> Void = { _, _ in }
    /// A press on a marker.
    var onMarker: (Marker) -> Void = { _ in }
    /// The marker pressed dragged, once it has gone 3 points, by so many seconds, with the keys held, and whether
    /// the mouse has come up: an end comes whether it went that far or not.
    var onMarkerDrag: (Marker, Double, NSEvent.ModifierFlags, Bool) -> Void = { _, _, _, _ in }
    /// A double-click: on a marker, or on empty ruler at an x.
    var onDoubleClick: (Marker?, CGFloat) -> Void = { _, _ in }
    /// A right-click at an x in the lanes: the menu it shows, or none.
    var onMenu: (CGFloat) -> NSMenu? = { _ in nil }
    /// What the press under way is doing.
    private enum Press {
        case none
        case scrub
        case marker(Marker, x: CGFloat, traveled: Bool)
    }
    private var pressing = Press.none { didSet { needsDisplay = true } }
    /// The names of the shrunk markers, by the tip each shows on hover, and the rects and names they were made for.
    private var tips: [NSView.ToolTipTag: String] = [:]
    private var tipped: [(rect: NSRect, name: String)] = []

    var scale: TimelineScale? { didSet { needsDisplay = true } }
    var length = 0.0 { didSet { needsDisplay = true } }
    /// The scene's rate, which frames and timecode count by.
    var fps = 30.0 { didSet { if fps != oldValue { needsDisplay = true } } }
    /// What the time band counts in.
    var units = RulerUnits.seconds { didSet { if units != oldValue { needsDisplay = true } } }
    /// The playhead moves at every frame of a playing scene: only the strip it crossed is drawn again, its line and
    /// head where they were and where they are, and the track's wash between.
    var playhead = 0.0 {
        didSet {
            guard playhead != oldValue else { return }
            let a = x(of: oldValue), b = x(of: playhead)
            setNeedsDisplay(NSRect(x: min(a, b) - 8, y: 0, width: abs(b - a) + 16, height: bounds.height))
        }
    }
    var offset = 0.0 { didSet { if offset != oldValue { needsDisplay = true } } }
    /// Where the lanes begin, past the names' column.
    var left: CGFloat = 0 { didSet { needsDisplay = true } }
    /// What the ruler leaves at its right edge: none over the rows, the folded track's inset.
    var right: CGFloat = 0 { didSet { if right != oldValue { needsDisplay = true } } }
    /// Whether the ruler is the folded timeline's track: a rounded well standing alone, the whole scene in it, the
    /// time played washed in the accent, and its lines ending with it rather than running on to rows that are away.
    var track = false { didSet { if track != oldValue { needsDisplay = true } } }
    var enabled = false { didSet { needsDisplay = true } }
    var beats: [SceneSchedule.Beat] = [] { didSet { markersMoved() } }
    /// The beat selected, whose marker is filled.
    var selectedBeat: String? { didSet { if selectedBeat != oldValue { needsDisplay = true } } }
    /// A movie's shots, in order: each a stretch of the band at the ruler's top, alternately tinted, with its
    /// number, name and kind where they fit, and that tag the marker of its start.
    var shots: [TimelineShots.Stretch] = [] { didSet { needsDisplay = true } }
    /// A movie's scenes, in shot order: each a stretch of a band over the shots', with its name and note where
    /// they fit. A scene is read-only on the Score: its stretch is pressed through to nothing.
    var scenes: [TimelineShots.SceneStretch] = [] { didSet { needsDisplay = true } }
    /// The chosen shot, whose stretch is filled.
    var selectedShot: String? { didSet { if selectedShot != oldValue { needsDisplay = true } } }
    /// Whether the ruler has room for the shots' band: not while it is the folded track.
    var banded = true { didSet { if banded != oldValue { needsDisplay = true } } }
    /// The shots' band's height, and the scenes' over it; together `band`, none for a scene with no shots.
    static let shotBand: CGFloat = 18
    static let sceneBand: CGFloat = 16
    var sceneBand: CGFloat { banded && !shots.isEmpty && !scenes.isEmpty ? Self.sceneBand : 0 }
    var band: CGFloat { banded && !shots.isEmpty ? Self.shotBand + sceneBand : 0 }
    /// The scene's stills, earliest first.
    var stills: [SceneSchedule.Still] = [] { didSet { if stills != oldValue { markersMoved() } } }
    /// The still selected, whose marker is filled.
    var selectedStill: String? { didSet { if selectedStill != oldValue { needsDisplay = true } } }
    /// The scene's gos, earliest first: each a marker drawn as a still's, labeled with the state it goes to.
    var goes: [SceneSchedule.Go] = [] { didSet { if goes != oldValue { markersMoved() } } }
    var faceGoes: Set<Int> = [] { didSet { if faceGoes != oldValue { markersMoved() } } }
    /// The go selected, whose marker is filled.
    var selectedGo: Int? { didSet { if selectedGo != oldValue { needsDisplay = true } } }
    /// Whether the end is a marker, which it is where the file says `end`; else the edge is drawn plain.
    var endMarker = false { didSet { if endMarker != oldValue { markersMoved() } } }
    /// The movie's `poster`, a flag standing in the time band at its time; nil where the movie writes none.
    var poster: Double? { didSet { if poster != oldValue { needsDisplay = true } } }
    /// Whether the poster is selected, whose flag is drawn in the selection's color.
    var selectedPoster = false { didSet { if selectedPoster != oldValue { needsDisplay = true } } }
    /// The markers of a drawing kept while the file does not read: drawn faint, and a press on one scrubs.
    var grayed = false { didSet { if grayed != oldValue { needsDisplay = true } } }

    static let beatFont = NSFont.systemFont(ofSize: Pane.captionSize, weight: .medium)
    static let sceneFont = NSFont.systemFont(ofSize: Pane.captionSize, weight: .semibold)
    static let beatTint = NSColor.systemTeal
    static let stillTint = NSColor.systemOrange
    static let goTint = NSColor.systemPurple

    /// A marker's name's width in `beatFont`, measured once: the markers are placed at every draw and every press.
    private static var nameWidths: [String: CGFloat] = [:]
    private static func width(ofName name: String) -> CGFloat {
        if let known = nameWidths[name] { return known }
        let w = NSAttributedString(string: name, attributes: [.font: beatFont]).size().width
        nameWidths[name] = w
        return w
    }

    /// The markers changed: drawn again, and the timeline laid out again, since the lanes they stand in may have.
    private func markersMoved() {
        needsDisplay = true
        superview?.needsLayout = true
    }

    /// The markers that stand in the lanes under the time, each with its name, its time and its tag's width: the
    /// beats, the stills, the gos, then the end. A still's or a go's tag leaves room for its diamond.
    func lanedMarkers() -> [(marker: Marker, name: String, time: Double, width: CGFloat)] {
        func marker(_ m: Marker, _ name: String, _ t: Double) -> (marker: Marker, name: String, time: Double, width: CGFloat) {
            var still = false
            if case .still = m { still = true }
            if case .go = m { still = true }
            return (m, name, t, Self.width(ofName: name).rounded(.up) + (still ? 16 : 8))
        }
        return beats.map { marker(.beat($0.name), $0.name, $0.time) } + stills.map { marker(.still($0.name), $0.name, $0.time) }
            + goes.map { marker(.go($0.index), Goes.label($0, posed: !faceGoes.contains($0.index)), $0.time) } + (endMarker ? [marker(.end, "end", length)] : [])
    }

    /// Where the laned markers' tags stand at a scale, in the order `lanedMarkers` gives them, and the lanes in use.
    func placement(at scale: TimelineScale) -> MarkerLanes.Placement {
        MarkerLanes.place(lanedMarkers().map { MarkerLanes.Tag(x: scale.x(of: $0.time).rounded(), width: Double($0.width)) })
    }

    /// The lanes of markers in use at the ruler's scale: one with no scale.
    var lanes: Int { scale.map { placement(at: $0).lanes } ?? 1 }

    /// One marker as the ruler draws and presses it: its line's x, its name's tag, starting at its line, in its lane
    /// (a shrunk marker's in the first, drawn only while it is open), what a press finds it by, and whether it is
    /// shrunk to its line and a dot.
    typealias Placed = (marker: Marker, name: String, x: CGFloat, tag: NSRect, hit: NSRect, shrunk: Bool)

    /// Whether a marker is selected, whose tag is filled.
    func isSelected(_ m: Marker) -> Bool {
        selectedBeat.map { m == .beat($0) } ?? false || selectedStill.map { m == .still($0) } ?? false
            || selectedGo.map { m == .go($0) } ?? false || (selectedPoster && m == .poster)
    }

    /// Whether a shrunk marker shows its whole tag: while it is selected, or pressed and dragged.
    private func isOpen(_ m: Marker) -> Bool {
        if case .marker(let pressed, _, _) = pressing, pressed == m { return true }
        return isSelected(m)
    }

    /// Each marker: the shots' tags in the band on top, then the beats, the stills, the gos and the end each in its
    /// lane of the markers' band under the time, as `placement` stands them, then the shrunk markers' dots, over the
    /// tags they stand on, then a shrunk marker that is open, drawn over the rest and pressed before them, and last
    /// the poster's flag in the time band, pressed before anything.
    func markers() -> [Placed] {
        guard let scale else { return [] }
        let laned = lanedMarkers()
        let places = placement(at: scale).places
        let top = band + CGFloat(TimelineHeights.beatBandTop)
        let lane = CGFloat(TimelineHeights.lane)
        var standing: [Placed] = [], dots: [Placed] = [], open: [Placed] = []
        for (m, place) in zip(laned, places) {
            let x = self.x(of: m.time).rounded() + 0.5
            switch place {
            case .lane(let l):
                let tag = NSRect(x: x, y: top + CGFloat(l) * lane + 2, width: m.width, height: 15)
                standing.append((m.marker, m.name, x, tag, tag.insetBy(dx: -2, dy: -2), false))
            case .shrunk:
                let tag = NSRect(x: x, y: top + 2, width: m.width, height: 15)
                let dot = NSRect(x: x - 4, y: top, width: 8, height: lane)
                if isOpen(m.marker) { open.append((m.marker, m.name, x, tag, tag.insetBy(dx: -2, dy: -2), true)) }
                else { dots.append((m.marker, m.name, x, tag, dot, true)) }
            }
        }
        // A shot's marker is its stretch's tag in the band on top, no wider than the stretch.
        let tags = band == 0 ? [] : shots.map { s -> Placed in
            let x0 = self.x(of: s.start).rounded() + 0.5, x1 = self.x(of: s.end).rounded() + 0.5
            let w = min(Self.width(ofName: s.label).rounded(.up) + 10, max(x1 - x0 - 1, 0))
            let tag = NSRect(x: x0, y: sceneBand + 1, width: w, height: Self.shotBand - 2)
            return (.shot(s.name), s.label, x0, tag, tag.insetBy(dx: -2, dy: -2), false)
        }
        // The poster's flag: its pennant at the time band's top, taken up within the Storyboard's reach of its pole.
        let flag = poster.map { t -> Placed in
            let x = self.x(of: t).rounded() + 0.5
            let timeTop = band + CGFloat(TimelineHeights.timeBandTop), timeFoot = timeTop + CGFloat(TimelineHeights.timeBand)
            let tag = NSRect(x: x, y: timeTop + 1, width: CGFloat(StoryboardFlag.width), height: CGFloat(StoryboardFlag.height))
            let reach = CGFloat(StoryboardFlag.reach)
            return (.poster, "Poster frame", x, tag, NSRect(x: x - reach, y: timeTop, width: 2 * reach, height: timeFoot - timeTop), false)
        }
        return tags + standing + dots + open + (flag.map { [$0] } ?? [])
    }

    /// Each shrunk marker's line and dot names it on hover: the tips are made again where the shrunk markers moved.
    private func showTips(_ placed: [Placed]) {
        let now = placed.filter { ($0.shrunk && !isOpen($0.marker)) || $0.marker == .poster }.map { (rect: $0.hit, name: $0.name) }
        guard now.count != tipped.count || zip(now, tipped).contains(where: { $0.rect != $1.rect || $0.name != $1.name }) else { return }
        removeAllToolTips()
        tips = [:]
        tipped = now
        for t in now { tips[addToolTip(t.rect, owner: self, userData: nil)] = t.name }
    }

    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
        tips[tag] ?? ""
    }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Where a time stands in the ruler.
    func x(of t: Double) -> CGFloat { left + CGFloat((scale?.x(of: t) ?? 0) - offset) }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        // Where the time is drawn: over the lanes, or in the folded track.
        let field = NSRect(x: left, y: 0, width: max(bounds.width - left - right, 0), height: track ? CGFloat(TimelineHeights.foldedTrack(lanes: lanes)) : bounds.height)
        let well = NSBezierPath(roundedRect: field.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        if track {
            NSColor.labelColor.withAlphaComponent(0.05).setFill()
            well.fill()
            NSColor.separatorColor.setStroke()
            well.stroke()
        } else {
            NSColor.separatorColor.setFill()
            NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
            NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
        }
        guard let scale, enabled else { return }

        NSGraphicsContext.saveGraphicsState()
        if track { NSBezierPath(roundedRect: field.insetBy(dx: 1, dy: 1), xRadius: 5, yRadius: 5).addClip() } else { field.clip() }
        // Past the end: somewhere to drag to, grayed.
        let end = x(of: length)
        NSColor.quaternaryLabelColor.withAlphaComponent(0.25).setFill()
        NSRect(x: end, y: 0, width: max(field.maxX - end, 0), height: field.height).fill()
        // In the track, the time played: a wash of the accent up to the playhead, as a player's scrubber fills.
        if track {
            NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
            NSRect(x: field.minX, y: 0, width: max(x(of: playhead).rounded() - field.minX, 0), height: field.height).fill()
        }

        // The time band on top: its ticks stand on the band's foot, its labels over them; the markers' band under it.
        // Over both, in a movie with shots, the shots' band: each shot's stretch, alternately tinted, and its name.
        let timeTop = band + CGFloat(TimelineHeights.timeBandTop)
        let timeFoot = timeTop + CGFloat(TimelineHeights.timeBand)
        if band > 0 {
            // The scenes' band over the shots': each scene's stretch, its edges ruled and its name and note in it.
            let top = sceneBand
            for s in scenes where top > 0 {
                let x0 = x(of: s.start).rounded(), x1 = x(of: s.end).rounded()
                let stretch = NSRect(x: x0, y: 0, width: max(x1 - x0, 0), height: top)
                guard stretch.intersects(dirtyRect) else { continue }
                NSColor.labelColor.withAlphaComponent(0.07).setFill()
                stretch.fill()
                NSColor.secondaryLabelColor.withAlphaComponent(grayed ? 0.3 : 0.7).setFill()
                NSRect(x: x0, y: 0, width: 1, height: top).fill()
                NSRect(x: x1 - 1, y: 0, width: 1, height: top).fill()
                let name = NSAttributedString(string: s.name, attributes: [.font: Self.sceneFont, .foregroundColor: NSColor.labelColor.withAlphaComponent(grayed ? 0.4 : 1)])
                let label = NSMutableAttributedString(attributedString: name)
                if let note = s.note {
                    label.append(NSAttributedString(string: "  " + note, attributes: [.font: Self.beatFont, .foregroundColor: NSColor.secondaryLabelColor.withAlphaComponent(grayed ? 0.4 : 1)]))
                }
                NSGraphicsContext.saveGraphicsState()
                stretch.insetBy(dx: 1, dy: 0).clip()
                label.draw(at: NSPoint(x: x0 + 5, y: (top - label.size().height) / 2))
                NSGraphicsContext.restoreGraphicsState()
            }
            if top > 0 {
                NSColor.separatorColor.withAlphaComponent(0.5).setFill()
                NSRect(x: left, y: top - 1, width: field.width, height: 1).fill()
            }
            for (i, s) in shots.enumerated() {
                let x0 = x(of: s.start).rounded(), x1 = x(of: s.end).rounded()
                let stretch = NSRect(x: x0, y: top, width: max(x1 - x0, 0), height: Self.shotBand)
                guard stretch.intersects(dirtyRect) else { continue }
                let chosen = s.name == selectedShot
                (chosen ? NSColor.controlAccentColor.withAlphaComponent(grayed ? 0.4 : 0.85)
                        : NSColor.labelColor.withAlphaComponent(i % 2 == 0 ? 0.11 : 0.04)).setFill()
                stretch.fill()
                NSColor.separatorColor.setFill()
                NSRect(x: x0, y: top, width: 1, height: Self.shotBand).fill()
                let color = (chosen ? NSColor.white : NSColor.labelColor).withAlphaComponent(grayed ? 0.4 : 1)
                let label = NSAttributedString(string: s.label, attributes: [.font: Self.beatFont, .foregroundColor: color])
                NSGraphicsContext.saveGraphicsState()
                stretch.insetBy(dx: 1, dy: 0).clip()
                label.draw(at: NSPoint(x: x0 + 5, y: top + (Self.shotBand - label.size().height) / 2))
                NSGraphicsContext.restoreGraphicsState()
            }
            NSColor.separatorColor.withAlphaComponent(0.5).setFill()
            NSRect(x: left, y: band - 1, width: field.width, height: 1).fill()
        }
        NSColor.separatorColor.withAlphaComponent(0.5).setFill()
        NSRect(x: left, y: timeFoot - 1, width: field.width, height: 1).fill()
        let (minor, major) = scale.ticks(in: units, fps: fps)
        let first = max(0, ((offset - 1) / scale.pointsPerSecond / minor).rounded(.down))
        let last = ((offset + Double(bounds.width)) / scale.pointsPerSecond / minor).rounded(.up)
        let font = NSFont.monospacedDigitSystemFont(ofSize: Pane.captionSize, weight: .regular)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.secondaryLabelColor]
        var i = first
        while i <= last {
            let t = i * minor
            let px = x(of: t).rounded() + 0.5
            let isMajor = abs(t / major - (t / major).rounded()) < 1e-6
            NSColor.tertiaryLabelColor.setFill()
            let h: CGFloat = isMajor ? 8 : 4
            NSRect(x: px - 0.5, y: timeFoot - 1 - h, width: 1, height: h).fill()
            // A label out of what is being drawn again is not set: the playhead's strip holds one at most.
            if isMajor, NSRect(x: px, y: timeTop, width: 120, height: timeFoot - timeTop).intersects(dirtyRect) {
                NSAttributedString(string: units.label(t, step: major, fps: fps), attributes: attrs).draw(at: NSPoint(x: px + 3, y: timeTop + 3))
            }
            i += 1
        }

        // The playhead's line, from its head on the time band down through the markers' band to the rows, under the
        // markers' tags so a name is never struck through.
        let p = x(of: playhead).rounded()
        NSColor.controlAccentColor.setFill()
        NSRect(x: p - 0.5, y: timeFoot - 4, width: 1, height: field.height - (timeFoot - 4)).fill()

        // The markers, in the band under the time: the name in a tag in its lane, filled where the marker is
        // selected, the end's in gray, or a dot in the first lane where it is shrunk; and each marker's line, up
        // through the ticks and down its band to the rows, leaving the seconds' names clear. Every line is drawn
        // before any tag, so a line from a lower lane never strikes through a name above it.
        NSGraphicsContext.current?.cgContext.setAlpha(grayed ? 0.4 : 1)
        let placed = markers()
        showTips(placed)
        func tint(of m: Marker) -> NSColor {
            if isSelected(m) { return .controlAccentColor }
            switch m {
            case .end: return .secondaryLabelColor
            case .go: return Self.goTint
            case .still: return Self.stillTint
            default: return Self.beatTint
            }
        }
        for m in placed {
            if case .poster = m.marker { continue }
            if case .shot(let name) = m.marker {
                // A cut: a line from the shots' band down to the rows, at every shot's start but the first's.
                guard name != shots.first?.name else { continue }
                NSColor.secondaryLabelColor.setFill()
                NSRect(x: m.x - 0.5, y: band, width: 1, height: field.height - band).fill()
                continue
            }
            tint(of: m.marker).setFill()
            NSRect(x: m.x - 0.5, y: timeFoot - 9, width: 1, height: field.height - (timeFoot - 9)).fill()
        }
        for m in placed {
            if case .shot = m.marker { continue }
            if case .poster = m.marker { continue }
            var still = false
            if case .still = m.marker { still = true }
            if case .go = m.marker { still = true }
            let selected = isSelected(m.marker)
            let tint = tint(of: m.marker)
            if m.shrunk && !isOpen(m.marker) {
                guard m.hit.intersects(dirtyRect) else { continue }
                tint.setFill()
                // At the first lane's top edge, where it never covers the letters of a tag it stands on.
                NSBezierPath(ovalIn: NSRect(x: m.x - 2.5, y: m.hit.minY - 1.5, width: 5, height: 5)).fill()
                continue
            }
            guard m.tag.insetBy(dx: -2, dy: -2).intersects(dirtyRect) else { continue }
            let color = selected ? NSColor.white : NSColor.labelColor
            if still {
                // A still: the window's own ground under an outline, and a diamond before the name.
                (selected ? tint : NSColor.windowBackgroundColor).setFill()
                NSBezierPath(roundedRect: m.tag, xRadius: 3, yRadius: 3).fill()
                tint.setStroke()
                NSBezierPath(roundedRect: m.tag.insetBy(dx: 0.5, dy: 0.5), xRadius: 3, yRadius: 3).stroke()
                (selected ? NSColor.white : tint).setFill()
                let c = NSPoint(x: m.tag.minX + 7, y: m.tag.midY)
                let diamond = NSBezierPath()
                diamond.move(to: NSPoint(x: c.x, y: c.y - 3.5))
                diamond.line(to: NSPoint(x: c.x + 3.5, y: c.y))
                diamond.line(to: NSPoint(x: c.x, y: c.y + 3.5))
                diamond.line(to: NSPoint(x: c.x - 3.5, y: c.y))
                diamond.close()
                diamond.fill()
            } else {
                (selected ? tint : tint.withAlphaComponent(0.22)).setFill()
                NSBezierPath(roundedRect: m.tag, xRadius: 3, yRadius: 3).fill()
            }
            let label = NSAttributedString(string: m.name, attributes: [.font: Self.beatFont, .foregroundColor: color])
            label.draw(at: NSPoint(x: m.tag.minX + (still ? 12 : 4), y: m.tag.midY - label.size().height / 2))
        }
        // The poster frame, the Storyboard's flag: a pole down the time band with a solid pennant at its top, in the
        // selection's color while it is selected or dragged, and a faint line on down through the rows.
        if let flag = placed.last, flag.marker == .poster {
            let ink: NSColor = isOpen(.poster) ? .selectedContentBackgroundColor : .labelColor
            ink.withAlphaComponent(0.35).setFill()
            NSRect(x: flag.x - 0.5, y: timeFoot, width: 1, height: max(field.height - timeFoot, 0)).fill()
            ink.setFill()
            NSRect(x: flag.x - 0.75, y: flag.tag.minY, width: 1.5, height: timeFoot - flag.tag.minY).fill()
            let pennant = NSBezierPath()
            pennant.move(to: NSPoint(x: flag.x, y: flag.tag.minY))
            pennant.line(to: NSPoint(x: flag.tag.maxX, y: flag.tag.midY))
            pennant.line(to: NSPoint(x: flag.x, y: flag.tag.maxY))
            pennant.close()
            pennant.fill()
        }

        NSGraphicsContext.current?.cgContext.setAlpha(1)
        // The playhead's head, a small pennant on the time band's foot, over its line. The track lets it overhang
        // its edge, so the head is whole at the scene's start and its end.
        if track { NSGraphicsContext.restoreGraphicsState() }
        NSColor.controlAccentColor.setFill()
        let head = NSBezierPath()
        head.move(to: NSPoint(x: p - 5, y: timeFoot - 10))
        head.line(to: NSPoint(x: p + 5, y: timeFoot - 10))
        head.line(to: NSPoint(x: p, y: timeFoot - 4))
        head.close()
        head.fill()
        if !track { NSGraphicsContext.restoreGraphicsState() }
    }

    override func mouseDown(with event: NSEvent) { press(event, .down) }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard enabled, !grayed else { return nil }
        let p = convert(event.locationInWindow, from: nil)
        guard p.x >= left, p.x <= bounds.width - right else { return nil }
        return onMenu(p.x)
    }
    override func mouseDragged(with event: NSEvent) { press(event, .drag) }
    override func mouseUp(with event: NSEvent) { press(event, .up) }

    private func press(_ event: NSEvent, _ phase: Phase) {
        guard enabled else { return }
        let p = convert(event.locationInWindow, from: nil)
        if phase == .down {
            pressing = .none
            if p.x < left || p.x > bounds.width - right { return }
            // A marker is pressed on its tag, the end over a beat and a later beat over an earlier; anywhere else the
            // ruler scrubs. A double-click is the second press's alone, and scrubs nothing.
            let hit = grayed ? nil : markers().last(where: { $0.hit.contains(p) })
            if event.clickCount == 2 {
                if !grayed { onDoubleClick(hit?.marker, p.x) }
                return
            }
            if let hit {
                pressing = .marker(hit.marker, x: p.x, traveled: false)
                onMarker(hit.marker)
                return
            }
            pressing = .scrub
        }
        switch pressing {
        case .none: return
        case .scrub: onPress(min(max(p.x, left), bounds.width - right), phase)
        case .marker(let m, let x, var traveled):
            if phase == .drag && !traveled && abs(p.x - x) < 3 { return }
            if phase == .drag { traveled = true }
            let delta = traveled ? Double(p.x - x) / (scale?.pointsPerSecond ?? 1) : 0
            pressing = phase == .up ? .none : .marker(m, x: x, traveled: traveled)
            onMarkerDrag(m, delta, event.modifierFlags, phase == .up)
        }
    }
}

/// The names' column at the rows' left: each row's name, indented by the groups it is in, with a disclosure triangle on
/// a group that opens and the address in caption type. It follows the rows' vertical scroll.
final class TimelineNamesView: NSView {
    var rows: [TimelineRow] = [] { didSet { needsDisplay = true } }
    /// The groups closed by their triangles.
    var closed: Set<SceneFile.Address> = [] { didSet { needsDisplay = true } }
    /// The rows' vertical scroll, in points.
    var offset: CGFloat = 0 { didSet { if offset != oldValue { needsDisplay = true } } }
    /// A group's triangle pressed.
    var onToggle: (SceneFile.Address) -> Void = { _ in }
    /// A row's graph button pressed: its lanes opened or closed.
    var onGraph: (TimelineRow) -> Void = { _ in }
    /// Where the rows and the lanes open under them stand.
    var stack = TimelineStack(count: 0) { didSet { needsDisplay = true } }
    /// The lanes open, by the index of the row they stand under.
    var graphs: [Int: [TimelineGraph]] = [:] { didSet { needsDisplay = true } }
    /// The rows whose lanes are open, whose graph button is drawn lit.
    var opened: Set<TimelineGraphs.Key> = [] { didSet { needsDisplay = true } }
    /// A row's name pressed, with Shift or not.
    var onRow: (TimelineRow, Bool) -> Void = { _, _ in }
    /// A row's eye (`.hide`) or lock (`.lock`) pressed.
    var onFlag: (TimelineRow, Hiding.Key) -> Void = { _, _ in }
    /// A row dragged and dropped among its siblings.
    var onReorder: (TimelineRow, TimelineReordering.Place) -> Void = { _, _ in }
    /// A double-click on a row's name: the thing to name anew.
    var onRename: (TimelineRow) -> Void = { _ in }
    /// A press below the rows.
    var onEmpty: () -> Void = {}
    /// The things selected, whose rows are highlighted.
    var selected: Set<SceneFile.Address> = [] { didSet { if selected != oldValue { needsDisplay = true } } }
    /// The things the chosen state gives a value, marked with a dot before the name.
    var overridden: Set<SceneFile.Address> = [] { didSet { if overridden != oldValue { needsDisplay = true } } }

    static let indent: CGFloat = 12
    static let triangle: CGFloat = 12
    /// The side of the eye's and the lock's cells, at the column's right, the lock outermost.
    static let flag: CGFloat = 16

    /// The row pressed, where, and once it has gone 3 points up or down, the gap it would be dropped in.
    private var held: (row: TimelineRow, from: CGFloat, dragging: Bool)?
    private var drop: (gap: Int, place: TimelineReordering.Place)? { didSet { needsDisplay = true } }
    /// The cell a group's triangle is drawn with: AppKit's disclosure button, as `NSOutlineView` shows it.
    private let disclosure: NSButtonCell = {
        let cell = NSButtonCell()
        cell.bezelStyle = .disclosure
        cell.setButtonType(.pushOnPushOff)
        cell.title = ""
        return cell
    }()

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func left(_ row: TimelineRow) -> CGFloat { 6 + CGFloat(row.depth) * Self.indent }

    /// Where a row's eye or lock is drawn and pressed, the row at `y`.
    private func flagRect(_ key: Hiding.Key, y: CGFloat) -> NSRect {
        let h = CGFloat(TimelineHeights.row), right = bounds.width - 4 - (key == .lock ? 0 : Self.flag)
        return NSRect(x: right - Self.flag, y: y + (h - Self.flag) / 2, width: Self.flag, height: Self.flag)
    }

    /// Where a row's graph button is drawn and pressed, left of its eye, the row at `y`.
    private func graphRect(y: CGFloat) -> NSRect {
        let h = CGFloat(TimelineHeights.row), right = bounds.width - 4 - 2 * Self.flag
        return NSRect(x: right - Self.flag, y: y + (h - Self.flag) / 2, width: Self.flag, height: Self.flag)
    }

    /// Whether a row opens graph lanes: a thing a `frame` formula or a simulation moves.
    static func graphs(_ row: TimelineRow) -> Bool {
        !row.framed.isEmpty || row.bars.contains { $0.kind == .simulating }
    }

    /// The graph button: lit where the row's lanes are open, faint where they are not.
    private func drawGraphButton(open: Bool, y: CGFloat, emphasized: Bool) {
        let color: NSColor = emphasized ? .alternateSelectedControlTextColor : open ? .controlAccentColor : .tertiaryLabelColor
        let config = NSImage.SymbolConfiguration(pointSize: 10, weight: .regular).applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: "chart.xyaxis.line", accessibilityDescription: "Graph")?.withSymbolConfiguration(config) else { return }
        let cell = graphRect(y: y), size = image.size
        image.draw(in: NSRect(x: cell.midX - size.width / 2, y: cell.midY - size.height / 2, width: size.width, height: size.height),
                   from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    /// The color of a lane's line: the first of a point's, or a number's, in blue, the second in orange.
    static func lineColor(_ n: Int) -> NSColor { n == 0 ? .systemBlue : .systemOrange }

    /// The eye open or shut, the lock open or closed: the open ones faint, so a row that is neither reads as plain.
    private func drawFlag(_ key: Hiding.Key, on: Bool, y: CGFloat, emphasized: Bool) {
        let symbol = key == .hide ? (on ? "eye.slash" : "eye") : (on ? "lock.fill" : "lock.open")
        let color: NSColor = emphasized ? .alternateSelectedControlTextColor : on ? .labelColor : .tertiaryLabelColor
        let config = NSImage.SymbolConfiguration(pointSize: 10, weight: .regular).applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: key == .hide ? "Hide" : "Lock")?.withSymbolConfiguration(config) else { return }
        let cell = flagRect(key, y: y), size = image.size
        let r = NSRect(x: cell.midX - size.width / 2, y: cell.midY - size.height / 2, width: size.width, height: size.height)
        image.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        let h = CGFloat(TimelineHeights.row)
        let name: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: Pane.rowName), .foregroundColor: NSColor.labelColor]
        let caption: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: Pane.captionSize), .foregroundColor: NSColor.tertiaryLabelColor]
        for (i, row) in rows.enumerated() {
            let y = CGFloat(stack.top(of: i)) - offset
            // A lane's words: its key, and a point's two lines named in their colors.
            for (k, graph) in (graphs[i] ?? []).enumerated() {
                let ly = CGFloat(stack.top(of: i, lane: k)) - offset
                guard ly + CGFloat(TimelineGraphs.height) >= 0, ly <= bounds.height else { continue }
                let words = NSMutableAttributedString(string: graph.label, attributes: caption)
                for (n, line) in graph.lines.enumerated() where !line.name.isEmpty {
                    words.append(NSAttributedString(string: "  " + line.name, attributes: [.font: caption[.font]!, .foregroundColor: Self.lineColor(n)]))
                }
                words.draw(at: NSPoint(x: left(row) + Self.triangle, y: ly + 4))
                NSColor.separatorColor.withAlphaComponent(0.4).setFill()
                NSRect(x: 0, y: ly + CGFloat(TimelineGraphs.height) - 1, width: bounds.width - 1, height: 1).fill()
            }
            guard y + h >= 0, y <= bounds.height else { continue }
            let isSelected = selected.contains(row.address), key = window?.isKeyWindow ?? false
            if isSelected {
                (key ? NSColor.selectedContentBackgroundColor : NSColor.unemphasizedSelectedContentBackgroundColor).setFill()
                NSRect(x: 0, y: y, width: bounds.width - 1, height: h - 1).fill()
            }
            var name = name
            name[.foregroundColor] = isSelected && key ? NSColor.alternateSelectedControlTextColor : row.hidden ? NSColor.tertiaryLabelColor : NSColor.labelColor
            var caption = caption
            if isSelected && key { caption[.foregroundColor] = NSColor.alternateSelectedControlTextColor.withAlphaComponent(0.7) }
            var x = left(row)
            if row.opens {
                // AppKit's own disclosure triangle, the one an outline view draws.
                disclosure.state = closed.contains(row.address) ? .off : .on
                disclosure.backgroundStyle = isSelected && key ? .emphasized : .normal
                disclosure.draw(withFrame: NSRect(x: x - 1, y: y + (h - 14) / 2, width: 14, height: 14), in: self)
            }
            x += Self.triangle
            if overridden.contains(row.address) {
                TimelineRulerView.goTint.setFill()
                NSBezierPath(ovalIn: NSRect(x: x, y: y + h / 2 - 3, width: 6, height: 6)).fill()
                x += 9
            }
            let cap = NSAttributedString(string: row.caption, attributes: caption)
            let capWidth = cap.size().width
            let flags = bounds.width - 4 - 2 * Self.flag
            drawFlag(.hide, on: row.hidden, y: y, emphasized: isSelected && key)
            drawFlag(.lock, on: row.locked, y: y, emphasized: isSelected && key)
            let graphs = Self.graphs(row)
            if graphs { drawGraphButton(open: opened.contains(TimelineGraphs.Key(row)), y: y, emphasized: isSelected && key) }
            let room = (graphs ? flags - Self.flag : flags) - 4 - x
            // A thing worked out in each frame carries its `frame` keys after its name, in caption type; where the
            // name, the keys and the address do not all fit, the address gives way, since the keys say more.
            let shown = NSMutableAttributedString(string: row.shown, attributes: name)
            if !row.framed.isEmpty { shown.append(NSAttributedString(string: "  = " + row.framed.joined(separator: ", "), attributes: caption)) }
            let fitsCaption = row.framed.isEmpty ? room - capWidth - 6 > 40 : room - capWidth - 6 >= shown.size().width
            let nameRect = NSRect(x: x, y: y + (h - shown.size().height) / 2, width: max(fitsCaption ? room - capWidth - 6 : room, 0), height: shown.size().height)
            shown.draw(with: nameRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            if fitsCaption {
                cap.draw(at: NSPoint(x: (graphs ? flags - Self.flag : flags) - 4 - capWidth, y: y + (h - cap.size().height) / 2))
            }
        }
        // Where a dragged row would land: a line at the gap, indented to the row's depth.
        if let drop, let row = held?.row {
            NSColor.controlAccentColor.setFill()
            let y = CGFloat(stack.top(of: drop.gap)) - offset
            NSRect(x: left(row), y: y - 1, width: bounds.width - 6 - left(row), height: 2).fill()
        }
        NSColor.separatorColor.setFill()
        NSRect(x: bounds.width - 1, y: 0, width: 1, height: bounds.height).fill()
    }

    override func mouseDragged(with event: NSEvent) {
        guard var held else { return }
        let p = convert(event.locationInWindow, from: nil)
        if !held.dragging {
            guard abs(p.y - held.from) >= 3 else { return }
            held.dragging = true
            self.held = held
        }
        let gap = stack.gap(at: Double(p.y + offset))
        drop = TimelineReordering.place(of: held.row, at: min(max(gap, 0), rows.count), in: rows).map { (min(max(gap, 0), rows.count), $0) }
    }

    override func mouseUp(with event: NSEvent) {
        let dropped = drop, row = held?.row
        held = nil
        drop = nil
        if let dropped, let row { onReorder(row, dropped.place) }
    }

    override func mouseDown(with event: NSEvent) {
        held = nil
        drop = nil
        let p = convert(event.locationInWindow, from: nil)
        // A press on a lane's words selects nothing, and moves nothing.
        guard let hit = stack.hit(at: Double(p.y + offset)) else { return onEmpty() }
        guard case .row(let i) = hit, rows.indices.contains(i) else { return }
        let x = left(rows[i])
        if rows[i].opens, p.x >= x - 2 && p.x <= x + Self.triangle + 2 { return onToggle(rows[i].address) }
        let y = CGFloat(stack.top(of: i)) - offset
        for key in [Hiding.Key.hide, .lock] where flagRect(key, y: y).insetBy(dx: -1, dy: -2).contains(p) { return onFlag(rows[i], key) }
        if Self.graphs(rows[i]), graphRect(y: y).insetBy(dx: -1, dy: -2).contains(p) { return onGraph(rows[i]) }
        // The first click selects the row; the second names it anew.
        if event.clickCount == 2 { return onRename(rows[i]) }
        onRow(rows[i], event.modifierFlags.contains(.shift))
        held = (rows[i], p.y, false)
    }

    /// Where a thing's row draws its name, from the triangle's end to the eye; nil for a row not shown.
    func nameRect(of address: SceneFile.Address) -> NSRect? {
        guard let i = rows.firstIndex(where: { $0.address == address }) else { return nil }
        let h = CGFloat(TimelineHeights.row), y = CGFloat(stack.top(of: i)) - offset
        guard y + h >= 0, y <= bounds.height else { return nil }
        let x = left(rows[i]) + Self.triangle
        return NSRect(x: x, y: y, width: max(bounds.width - 8 - 3 * Self.flag - x, 0), height: h)
    }
}

/// The lanes, on the ruler's scale: a row per shape or group, its acts as bars on the main lane and its gates on the
/// strip under it, over a faint band from when it arrives to when it leaves; grayed past the scene's end, with the
/// playhead's line down through them.
final class TimelineLanesView: NSView {
    var scale: TimelineScale? {
        didSet {
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
        }
    }
    var length = 0.0 { didSet { needsDisplay = true } }
    var rows: [TimelineRow] = [] {
        didSet {
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
        }
    }
    var playhead = 0.0 {
        didSet {
            guard playhead != oldValue, let scale else { return }
            for t in [oldValue, playhead] { setNeedsDisplay(NSRect(x: CGFloat(scale.x(of: t)) - 2, y: 0, width: 4, height: bounds.height)) }
        }
    }
    /// The height the rows take.
    var contentHeight: CGFloat { CGFloat(stack.height) }
    /// Where the rows and the lanes open under them stand.
    var stack = TimelineStack(count: 0) {
        didSet {
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
        }
    }
    /// The graph lanes open, by the index of the row they stand under.
    var graphs: [Int: [TimelineGraph]] = [:] { didSet { needsDisplay = true } }
    /// The lane the pointer is over and where, whose value at that time is read out.
    private var hover: (row: Int, lane: Int, x: CGFloat)? { didSet { needsDisplay = true } }
    var beats: [SceneSchedule.Beat] = [] { didSet { needsDisplay = true } }
    /// The things selected, whose rows are tinted.
    var selected: Set<SceneFile.Address> = [] { didSet { if selected != oldValue { needsDisplay = true } } }
    /// The act selected, whose bar is outlined.
    var part: TimelinePart? { didSet { if part != oldValue { needsDisplay = true } } }
    /// A press on a bar, on its body or one of its keyframe dots, at a time; and one on empty rows.
    var onBar: (TimelineBar, TimelineRow, TimelineDragging.Handle, Double) -> Void = { _, _, _, _ in }
    var onEmpty: () -> Void = {}
    /// A press on a clock's handle, at a time: it drags as a bar's body does, through `onDrag`.
    var onClock: (TimelineRow, Double) -> Void = { _, _ in }
    /// The bar pressed dragged to a time once the mouse has gone `slop` points, with the keys held, and whether it
    /// has come up.
    var onDrag: (Double, NSEvent.ModifierFlags, Bool) -> Void = { _, _, _ in }
    /// The time a drag has snapped to, drawn as a line down the rows in the canvas's guide color.
    var guide: Double? { didSet { if guide != oldValue { needsDisplay = true } } }
    /// How far the mouse goes from a press before it is a drag, in points: a click that wobbles writes nothing.
    static let slop: CGFloat = 3
    /// How near a keyframe dot a press takes it, in points.
    static let dotReach: CGFloat = 4
    /// A dot's width on the main lane and on the gating strip, and the least room between two dots drawn: one that
    /// would crowd its neighbor is not drawn, and a bar too short for two is drawn with none.
    static let dotSide: (lane: CGFloat, gate: CGFloat) = (6, 5)
    static let dotGap: CGFloat = 10
    /// Where the bar under way was pressed, and whether the mouse has gone far enough from there to be a drag.
    private var pressed: NSPoint?
    private var dragging = false

    /// The main lane's top and height in a row, and the gating strip's under it.
    static let lane: (top: CGFloat, height: CGFloat) = (1, 19)
    static let gate: (top: CGFloat, height: CGFloat) = (21, 4)
    /// The least width a bar is drawn at, however short its act.
    static let leastBar: CGFloat = 6

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    static func tint(_ kind: TimelineBar.Kind) -> NSColor {
        switch kind {
        case .arriving: return .systemGreen
        case .moving: return .systemBlue
        case .leaving: return .systemOrange
        case .gating: return .systemPurple
        case .simulating: return .systemTeal
        }
    }

    /// Where a bar from `start` to `end` stands across the lanes: at least `leastBar` wide, and an end past the
    /// lanes drawn to their edge.
    func span(_ start: Double, _ end: Double) -> (x: CGFloat, width: CGFloat)? {
        guard let scale else { return nil }
        let x = CGFloat(scale.x(of: start))
        let right = end.isFinite ? CGFloat(scale.x(of: end)) : bounds.width
        return (x, max(right - x, Self.leastBar))
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        dirtyRect.fill()
        guard let scale else { return }
        let h = CGFloat(TimelineHeights.row)
        let first = stack.row(at: Double(dirtyRect.minY)) ?? (dirtyRect.minY < 0 ? 0 : rows.count)
        let last = min(stack.row(at: Double(dirtyRect.maxY)) ?? rows.count - 1, rows.count - 1)
        let font = NSFont.systemFont(ofSize: Pane.captionSize, weight: .medium)
        if first <= last {
            for i in first...last {
                let row = rows[i], y = CGFloat(stack.top(of: i))
                for (k, graph) in (graphs[i] ?? []).enumerated() { drawGraph(graph, top: CGFloat(stack.top(of: i, lane: k)), dirty: dirtyRect, reading: hover.flatMap { $0.row == i && $0.lane == k ? $0.x : nil }) }
                // A hidden row keeps its bars, faint.
                let fade: CGFloat = row.hidden ? 0.35 : 1
                if selected.contains(row.address) {
                    NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
                    NSRect(x: dirtyRect.minX, y: y, width: dirtyRect.width, height: h - 1).fill()
                }
                NSColor.separatorColor.withAlphaComponent(0.4).setFill()
                NSRect(x: dirtyRect.minX, y: y + h - 1, width: dirtyRect.width, height: 1).fill()
                // When it is in the frame.
                if let band = span(row.arrives, row.leaves) {
                    NSColor.labelColor.withAlphaComponent(0.06).setFill()
                    NSRect(x: band.x, y: y + 1, width: band.width, height: h - 2).fill()
                }
                // The acts that move it, later over earlier.
                if let clock = row.clock {
                    // What runs on its clock: solid on the first pass, and a third as strong, unlabeled, on each later.
                    for (bars, alpha, labeled) in [(clock.inside, 0.85, true), (clock.ghosts, 0.85 / 3, false)] {
                        for bar in bars {
                            guard let s = span(bar.start, bar.end) else { continue }
                            let r = NSRect(x: s.x, y: y + Self.lane.top, width: s.width, height: Self.lane.height)
                            guard r.intersects(dirtyRect) else { continue }
                            Self.tint(bar.kind).withAlphaComponent(alpha * fade).setFill()
                            NSBezierPath(roundedRect: r, xRadius: 3, yRadius: 3).fill()
                            guard labeled else { continue }
                            let label = NSAttributedString(string: bar.label, attributes: [.font: font, .foregroundColor: NSColor.white])
                            let size = label.size()
                            if size.width + 8 <= r.width { label.draw(at: NSPoint(x: r.minX + 4, y: r.midY - size.height / 2)) }
                        }
                    }
                }
                for bar in row.bars {
                    guard let s = span(bar.start, bar.end) else { continue }
                    let r = NSRect(x: s.x, y: y + Self.lane.top, width: s.width, height: Self.lane.height)
                    guard r.intersects(dirtyRect) else { continue }
                    Self.tint(bar.kind).withAlphaComponent(0.85 * fade).setFill()
                    NSBezierPath(roundedRect: r, xRadius: 3, yRadius: 3).fill()
                    if bar.template != nil { Self.hatch(r) }
                    let label = NSAttributedString(string: bar.label, attributes: [.font: font, .foregroundColor: NSColor.white])
                    let size = label.size()
                    if size.width + 8 <= r.width { label.draw(at: NSPoint(x: r.minX + 4, y: r.midY - size.height / 2)) }
                    drawDots(of: bar, in: r, side: Self.dotSide.lane)
                    if part?.names(bar, on: row) == true { Self.outline(r) }
                }
                // What gates it: a blink's dark spells, a line's typing.
                for gate in row.gates {
                    Self.tint(gate.kind).withAlphaComponent(fade).setFill()
                    let spans = gate.dark.isEmpty ? [SceneSchedule.Span(start: gate.start, end: gate.end)] : gate.dark
                    for spell in spans {
                        guard let s = span(spell.start, spell.end) else { continue }
                        let r = NSRect(x: s.x, y: y + Self.gate.top, width: s.width, height: Self.gate.height)
                        r.fill()
                        if gate.template != nil {
                            Self.hatch(r)
                            Self.tint(gate.kind).withAlphaComponent(fade).setFill()
                        }
                    }
                    if part?.names(gate, on: row) == true, let s = span(gate.start, gate.end) {
                        Self.outline(NSRect(x: s.x, y: y + Self.gate.top, width: s.width, height: Self.gate.height))
                        Self.tint(gate.kind).setFill()
                    }
                    if let s = span(gate.start, gate.end) {
                        drawDots(of: gate, in: NSRect(x: s.x, y: y + Self.gate.top, width: s.width, height: Self.gate.height), side: Self.dotSide.gate)
                    }
                }
                // The handle at its clock's start, over everything on the row.
                if let clock = row.clock, clock.hasHandle {
                    let x = CGFloat(scale.x(of: clock.start)).rounded()
                    let r = NSRect(x: x - 2, y: y + 1, width: 4, height: h - 3)
                    if r.insetBy(dx: -3, dy: 0).intersects(dirtyRect) {
                        NSColor.labelColor.withAlphaComponent(fade).setFill()
                        NSBezierPath(roundedRect: r, xRadius: 2, yRadius: 2).fill()
                        if part == .clock(thing: row.address) { Self.outline(r) }
                    }
                }
            }
        }
        let end = CGFloat(scale.x(of: length))
        NSColor.quaternaryLabelColor.withAlphaComponent(0.25).setFill()
        NSRect(x: end, y: 0, width: max(bounds.width - end, 0), height: bounds.height).intersection(dirtyRect).fill()
        // The beats, faintly down the rows.
        TimelineRulerView.beatTint.withAlphaComponent(0.35).setFill()
        for beat in beats { NSRect(x: CGFloat(scale.x(of: beat.time)).rounded(), y: 0, width: 1, height: bounds.height).intersection(dirtyRect).fill() }
        NSColor.controlAccentColor.setFill()
        NSRect(x: CGFloat(scale.x(of: playhead)).rounded() - 0.5, y: 0, width: 1, height: bounds.height).fill()
        if let guide {
            NSColor.systemYellow.setFill()
            NSRect(x: CGFloat(scale.x(of: guide)).rounded() - 0.5, y: 0, width: 1, height: bounds.height).fill()
        }
    }

    /// A graph lane: its lines over the scene, each scaled to its own range, a gap where the thing has no value; its
    /// least and greatest marked with their values; and where the pointer is, a line down the lane and the value then.
    private func drawGraph(_ graph: TimelineGraph, top: CGFloat, dirty: NSRect, reading x: CGFloat?) {
        guard let scale else { return }
        let height = CGFloat(TimelineGraphs.height)
        let lane = NSRect(x: dirty.minX, y: top, width: dirty.width, height: height)
        guard lane.intersects(dirty) else { return }
        NSColor.labelColor.withAlphaComponent(0.03).setFill()
        lane.fill()
        NSColor.separatorColor.withAlphaComponent(0.4).setFill()
        NSRect(x: dirty.minX, y: top + height - 1, width: dirty.width, height: 1).fill()
        let font = NSFont.monospacedDigitSystemFont(ofSize: Pane.captionSize, weight: .regular)
        func point(_ k: Int, _ v: Double, _ line: TimelineGraph.Line) -> NSPoint {
            NSPoint(x: CGFloat(scale.x(of: Double(k) / graph.fps)), y: top + CGFloat(TimelineGraphs.y(v, of: line)))
        }
        for (n, line) in graph.lines.enumerated() {
            let color = TimelineNamesView.lineColor(n)
            let path = NSBezierPath()
            var drawing = false
            for (k, v) in line.values.enumerated() {
                guard let v else {
                    drawing = false
                    continue
                }
                let p = point(k, v, line)
                if drawing { path.line(to: p) } else { path.move(to: p) }
                drawing = true
            }
            color.setStroke()
            path.lineWidth = 1.25
            path.stroke()
            // The least and the greatest: a dot on the line, and the value beside it, kept inside the lane.
            for mark in [line.least, line.greatest].compactMap({ $0 }) {
                let p = point(mark.frame, mark.value, line)
                color.setFill()
                NSBezierPath(ovalIn: NSRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)).fill()
                let text = NSAttributedString(string: ValueText.short(.number(mark.value)), attributes: [.font: font, .foregroundColor: color])
                let size = text.size()
                let above = mark.value == line.greatest?.value && line.least?.value != line.greatest?.value
                let ty = above ? max(p.y - size.height - 1, top) : min(p.y + 1, top + height - size.height - 1)
                text.draw(at: NSPoint(x: min(p.x + 4, bounds.width - size.width - 2), y: ty))
            }
        }
        // The pointer's reading.
        if let x {
            NSColor.labelColor.withAlphaComponent(0.5).setFill()
            NSRect(x: x.rounded() - 0.5, y: top, width: 1, height: height - 1).fill()
            let text = NSAttributedString(string: graph.reading(at: scale.time(at: Double(x))), attributes: [.font: font, .foregroundColor: NSColor.labelColor])
            let size = text.size()
            let box = NSRect(x: min(x + 6, bounds.width - size.width - 10), y: top + 2, width: size.width + 6, height: size.height + 2)
            NSColor.textBackgroundColor.withAlphaComponent(0.9).setFill()
            NSBezierPath(roundedRect: box, xRadius: 3, yRadius: 3).fill()
            text.draw(at: NSPoint(x: box.minX + 3, y: box.minY + 1))
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self))
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateTrackingAreas()
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if case .lane(let i, let k)? = stack.hit(at: Double(p.y)) { hover = (i, k, p.x) } else if hover != nil { hover = nil }
    }

    override func mouseExited(with event: NSEvent) { hover = nil }

    /// A template's act: stripes across its bar, since it is shown and not changed here.
    static func hatch(_ r: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: r, xRadius: 3, yRadius: 3).addClip()
        NSColor.white.withAlphaComponent(0.45).setStroke()
        let path = NSBezierPath()
        var x = r.minX - r.height
        while x < r.maxX {
            path.move(to: NSPoint(x: x, y: r.maxY))
            path.line(to: NSPoint(x: x + r.height, y: r.minY))
            x += 5
        }
        path.lineWidth = 1.5
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// The dots of a bar that shows them: a bar the file writes, at this zoom.
    func dots(of bar: TimelineBar) -> [TimelineDot] {
        guard let scale, bar.template == nil else { return [] }
        return TimelineDot.shown(bar, pointsPerSecond: scale.pointsPerSecond, gap: Double(Self.dotGap))
    }

    /// A bar's keyframes, as small round dots on its middle line, light on its tint and ringed by it.
    private func drawDots(of bar: TimelineBar, in r: NSRect, side: CGFloat) {
        guard let scale else { return }
        for dot in dots(of: bar) {
            let x = CGFloat(scale.x(of: dot.time)).rounded()
            let d = NSRect(x: x - side / 2, y: r.midY - side / 2, width: side, height: side)
            NSColor.white.setFill()
            NSBezierPath(ovalIn: d).fill()
            Self.tint(bar.kind).setStroke()
            let ring = NSBezierPath(ovalIn: d.insetBy(dx: 0.5, dy: 0.5))
            ring.lineWidth = 1
            ring.stroke()
        }
    }

    /// The selected act's outline about its bar.
    static func outline(_ r: NSRect) {
        NSColor.labelColor.setStroke()
        let path = NSBezierPath(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), xRadius: 4, yRadius: 4)
        path.lineWidth = 2
        path.stroke()
    }

    /// The bar under a point, on the main lane or the strip under it, a later one over an earlier; nil off the bars.
    func bar(at p: NSPoint) -> (TimelineBar, TimelineRow)? {
        guard case .row(let i)? = stack.hit(at: Double(p.y)), rows.indices.contains(i) else { return nil }
        let row = rows[i], y = p.y - CGFloat(stack.top(of: i))
        func hit(_ bar: TimelineBar) -> Bool {
            guard let s = span(bar.start, bar.end) else { return false }
            return p.x >= s.x - 2 && p.x <= s.x + s.width + 2
        }
        let onGate = y >= Self.gate.top - 1
        let first = onGate ? row.gates : row.bars, then = onGate ? row.bars : row.gates
        if let b = first.last(where: hit) ?? then.last(where: hit) { return (b, row) }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        pressed = nil
        dragging = false
        // A graph lane is read, never pressed: a press on it selects nothing and moves nothing.
        if case .lane? = stack.hit(at: Double(p.y)) { return }
        // A clock's handle is taken before any bar under it.
        if let scale, case .row(let i)? = stack.hit(at: Double(p.y)), rows.indices.contains(i),
           TimelinePicking.onHandle(rows[i], at: Double(p.x), scale: scale) {
            pressed = p
            return onClock(rows[i], scale.time(at: Double(p.x)))
        }
        guard let scale, let (bar, row) = bar(at: p) else { return onEmpty() }
        pressed = p
        onBar(bar, row, dot(of: bar, at: p).map { .dot($0) } ?? .body, scale.time(at: Double(p.x)))
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressed, let scale else { return }
        let p = convert(event.locationInWindow, from: nil)
        if !dragging {
            guard hypot(p.x - start.x, p.y - start.y) >= Self.slop else { return }
            dragging = true
        }
        onDrag(scale.time(at: Double(p.x)), event.modifierFlags, false)
    }

    override func mouseUp(with event: NSEvent) {
        guard pressed != nil, let scale else { return }
        pressed = nil
        let p = convert(event.locationInWindow, from: nil)
        onDrag(scale.time(at: Double(p.x)), event.modifierFlags, true)
        dragging = false
    }

    /// The span about a keyframe dot, across its row, where a press takes the dot.
    private func dotRect(_ dot: TimelineDot, in row: Int) -> NSRect? {
        guard let scale else { return nil }
        let x = CGFloat(scale.x(of: dot.time)).rounded()
        let h = CGFloat(TimelineHeights.row)
        return NSRect(x: x - Self.dotReach, y: CGFloat(stack.top(of: row)), width: 2 * Self.dotReach, height: h)
    }

    /// The dot of the bar pressed under a point, the nearest where two reach it; nil on the bar's body.
    private func dot(of bar: TimelineBar, at p: NSPoint) -> TimelineDot? {
        guard let scale else { return nil }
        guard let i = stack.row(at: Double(p.y)) else { return nil }
        return dots(of: bar).filter { dotRect($0, in: i)?.contains(p) == true }
            .min { abs(scale.x(of: $0.time) - Double(p.x)) < abs(scale.x(of: $1.time) - Double(p.x)) }
    }

    override func resetCursorRects() {
        let visible = self.visibleRect
        for (i, row) in rows.enumerated() {
            for bar in row.bars + row.gates {
                for dot in dots(of: bar) {
                    if let r = dotRect(dot, in: i)?.intersection(visible), !r.isEmpty { addCursorRect(r, cursor: .resizeLeftRight) }
                }
            }
        }
    }
}

/// The boundary between the canvas and the timeline: a band along the timeline's top that drags, drawn as a hairline
/// with a grip at its middle. A double-click folds the timeline's rows away or shows them.
final class TimelineBoundaryView: NSView {
    /// How far up the mouse has gone since the press, and whether the drag has ended.
    var onDrag: (CGFloat, Bool) -> Void = { _, _ in }
    var onPress: () -> Void = {}
    var onDoubleClick: () -> Void = {}
    private var start: CGFloat = 0
    var enabled = true
    /// The band's height, the room a press has.
    static let height: CGFloat = 7

    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: bounds.maxY - 1, width: bounds.width, height: 1).fill()
        NSColor.tertiaryLabelColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: bounds.midX - 18, y: bounds.midY - 1.5, width: 36, height: 3), xRadius: 1.5, yRadius: 1.5).fill()
    }

    override func resetCursorRects() {
        if enabled { addCursorRect(bounds, cursor: .resizeUpDown) }
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { onDoubleClick(); return }
        start = event.locationInWindow.y
        onPress()
    }
    override func mouseDragged(with event: NSEvent) {
        if enabled { onDrag(event.locationInWindow.y - start, false) }
    }
    override func mouseUp(with event: NSEvent) {
        if enabled { onDrag(event.locationInWindow.y - start, true) }
    }
}
