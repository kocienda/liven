// The Storyboard: a movie's shots as an even grid of boards, one a shot in reading order, in the Stage's place
// between the Editor Header and the Score. It is the third editor beside the Stage and the Script, offered only for a
// scene that is a movie with shots (`StateChoice.storyboarded`). It is built as the Cast's grid is: every board the same
// size, filling the pane's width (`StoryboardGrid`), with a size slider at the pane's foot whose setting is kept.
// Each board draws its head (number, kind, name and stage), its picture, its length bar and its caption, all read from
// the engine's `Storyboard` (`StoryboardListing`). The pictures are the window's own drawing, cards on, at each
// board's frame, drawn off the main thread at the size the boards rest at and kept by shot, frame and size, so a
// change to the scene, its words or its style draws again only what moved. A broken shot's board shows its reason in
// its picture's place. A click on a board selects its shot everywhere and a double-click opens the Stage there; the
// selected shot's board is drawn selected and brought into view when it is chosen elsewhere, and the board the playhead
// is in is marked with a dot before its head. A board's play button plays its shot in place through the
// window's own Play, sound and all, the board showing the frames as they come; a board with nothing to play has its
// button off. Once the play ends or is paused, the board holds the frame it stopped on until it has been left alone
// for `StoryboardPlay.hold`, and then shows its board frame again. A board's bar is its shot's own timeline
// (`StoryboardScrubber`): a knob at the frame the board shows, the track filled in the accent up to it and a readout of
// its time against the shot's length; a press or a drag on the track puts the window's playhead on that frame of the
// shot, the board showing the window's frames as a play does, and once let go it holds as a play does.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class StoryboardPane: NSView {
    /// The room round the grid and between its boards.
    static let margin: CGFloat = 16, gap: CGFloat = 14
    /// The foot's height, which holds the slider.
    static let footer: CGFloat = 30
    private static let cellID = NSUserInterfaceItemIdentifier("Board")
    private static let headID = NSUserInterfaceItemIdentifier("SceneHead")
    /// A scene's head over its boards.
    static let sceneHead: CGFloat = 34
    /// A board dragged to another place carries its shot's name under this type.
    static let shotType = NSPasteboard.PasteboardType("com.kocienda.liven.storyboard-shot")

    private let scroll = NSScrollView()
    private let collection = NSCollectionView()
    private let flow = CastFlowLayout()
    private let slider = NSSlider()

    /// The drawing the boards are of, and a count bumped each time it is another, which the pictures are drawn for.
    private var drawing: Drawing?
    private var version = 0
    /// The version the boards were last listed at.
    private var listed = -2
    private var boards: [StoryboardListing.Board] = []
    /// The boards in their scenes, each section a section of the grid.
    private var sections: [Storyboard.Section] = []
    private var frameSize = CGSize(width: 1920, height: 1080)
    /// The width a board is asked for, the slider's value.
    private var size = StoryboardGrid.board
    /// The shots selected, by name, and the place of the shot the playhead is in with the playhead's time.
    private var selected: [String] = []
    private var current: Int?
    private var playhead: Double = 0
    /// A board clicked, by its shot's name; a board double-clicked.
    var onSelect: (String) -> Void = { _ in }
    var onOpen: (String) -> Void = { _ in }
    /// A shot split before a word of its caption, by the word's place among the shot's; a shot's note typed in place;
    /// a shot dropped at another place among the shots, from 0; Space on the boards.
    var onSplit: (String, Int) -> Void = { _, _ in }
    var onNote: (String, String) -> Void = { _, _ in }
    var onMove: (String, Int) -> Void = { _, _ in }
    /// New Silent Shot from a board's menu: a silent shot after the board's shot.
    var onNewSilent: (String) -> Void = { _ in }
    var onSpace: () -> Void = {}
    /// A board's pin set by a press or a drag on its bar, as the `board` key it writes; a board's pin taken out.
    var onPin: (String, Shots.Board) -> Void = { _, _ in }
    var onUnpin: (String) -> Void = { _ in }
    /// A frame of the drawing the window holds already, which a scrub shows before drawing its own.
    var cached: (Int) -> CGImage? = { _ in nil }
    /// A board's play button pressed, by its shot's name: the window plays the shot there, or pauses it.
    var onPlay: (String) -> Void = { _ in }
    /// A board's track pressed or dragged: the window's playhead put on frame `f` of the video, in that board's shot.
    var onSeek: (Int) -> Void = { _ in }
    /// The board whose track is held, which shows the playhead's frames as a playing board does.
    private var seeking: String?
    /// The board whose seek was let go before the window had drawn the frame it sought, as Back to Start's press is:
    /// it takes that frame when it comes in, then holds it as a seek's end does.
    private var settling: String?
    /// Whether the window is playing; the board that played last with the frame it shows, held there once the play
    /// stops until the hold runs out.
    private var playing = false
    private var played: (name: String, frame: BoardView.Scrub)?
    private var holding: Timer?
    /// The shot whose pin is chosen, which Delete takes out.
    private var chosenPin: String?
    /// The scrub asked for last, by board and frame, and whether a frame for one is being drawn.
    private var scrubbing: (view: BoardView, name: String, frame: Int)?
    private var scrubDrawing = false
    private let scrubQueue = DispatchQueue(label: "com.kocienda.liven.storyboard.scrub", qos: .userInteractive)

    /// A picture drawn: the version and the pixel width it was drawn at.
    private struct Drawn {
        let version: Int
        let width: Int
        let image: NSImage
    }
    /// The pictures drawn, by shot and frame.
    private var pictures: [String: Drawn] = [:]
    /// The pictures being drawn now, so one is not asked for twice.
    private var drawingJobs = Set<String>()
    /// The pixel width the boards' pictures are drawn at, once the boards' width has come to rest.
    private var settled: Int?
    private var laidWidth: CGFloat = 0
    private let drawQueue = DispatchQueue(label: "com.kocienda.liven.storyboard", qos: .userInitiated)

    override init(frame: NSRect) {
        super.init(frame: frame)
        flow.scrollDirection = .vertical
        flow.minimumInteritemSpacing = Self.gap
        flow.minimumLineSpacing = Self.gap
        flow.sectionInset = NSEdgeInsets(top: Self.margin, left: Self.margin, bottom: Self.margin, right: Self.margin)
        collection.collectionViewLayout = flow
        collection.dataSource = self
        collection.delegate = self
        collection.isSelectable = false
        collection.backgroundColors = [.clear]
        collection.register(BoardCell.self, forItemWithIdentifier: Self.cellID)
        collection.register(SceneBandView.self, forSupplementaryViewOfKind: NSCollectionView.elementKindSectionHeader, withIdentifier: Self.headID)
        collection.registerForDraggedTypes([Self.shotType])
        collection.setDraggingSourceOperationMask(.move, forLocal: true)
        scroll.documentView = collection
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)

        // The foot: a rule, and under it the slider between a small board and a large one, as the Cast's foot has.
        slider.minValue = StoryboardGrid.range.lowerBound
        slider.maxValue = StoryboardGrid.range.upperBound
        slider.doubleValue = size
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(resized(_:))
        slider.setAccessibilityLabel("Board Size")
        slider.toolTip = "The size of the Storyboard's boards"
        slider.controlSize = .small
        func glyph(_ points: CGFloat) -> NSImageView {
            let image = NSImage(systemSymbolName: "rectangle.grid.2x2", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: points, weight: .regular))
            let view = NSImageView(image: image ?? NSImage())
            view.contentTintColor = .secondaryLabelColor
            view.setContentHuggingPriority(.required, for: .horizontal)
            return view
        }
        let foot = NSStackView(views: [glyph(10), slider, glyph(15)])
        foot.spacing = 6
        foot.translatesAutoresizingMaskIntoConstraints = false
        addSubview(foot)
        let rule = NSBox()
        rule.boxType = .separator
        rule.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rule)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: rule.topAnchor),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.heightAnchor.constraint(equalToConstant: 1),
            rule.bottomAnchor.constraint(equalTo: foot.topAnchor),
            foot.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            foot.widthAnchor.constraint(equalToConstant: 180),
            foot.heightAnchor.constraint(equalToConstant: Self.footer),
            foot.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    override var acceptsFirstResponder: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.underPageBackgroundColor.setFill()
        dirtyRect.fill()
    }

    // MARK: the boards

    /// The window's drawing: the boards are listed from it while the pane shows, and when it next shows otherwise. A
    /// drawing installed anew, after a change to the scene, its words or its style, draws the pictures again.
    func show(drawing: Drawing?) {
        if (drawing as AnyObject?) !== (self.drawing as AnyObject?) {
            self.drawing = drawing
            version += 1
        }
        if !isHidden { list() }
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        // The size another window's slider may have left.
        size = StoryboardGrid.board
        slider.doubleValue = size
        list()
        // What was selected and played while it was hidden, on the boards already made.
        for view in visible {
            view.selected = view.board.map { selected.contains($0.name) } ?? false
            view.show(playhead: playhead, current: view.board.map { $0.model.number - 1 } == current)
            view.playing = playing && view.board.map { $0.model.number - 1 } == current
            view.played = view.board?.name == played?.name ? played?.frame : nil
        }
    }

    /// Lists the boards from the drawing, where it is another than the one last listed.
    private func list() {
        guard listed != version else { return }
        listed = version
        if let drawing, let storyboard = drawing.storyboard, let shots = drawing.shots {
            boards = StoryboardListing.boards(of: storyboard, shots: shots)
            sections = StoryboardListing.sections(of: storyboard)
            frameSize = CGSize(width: drawing.env.width, height: drawing.env.height)
        } else {
            boards = []
            sections = []
        }
        // A frame played from the drawing before is let go: the boards show their board frames of this one.
        letGo()
        // Pictures of shots and frames the scene no longer has are let go.
        let keys = Set(boards.map(pictureKey))
        pictures = pictures.filter { keys.contains($0.key) }
        settled = nil
        collection.reloadData()
        settle()
    }

    private func pictureKey(_ board: StoryboardListing.Board) -> String { "\(board.name) \(board.frame ?? -1)" }

    /// The shots selected: their boards are drawn selected, and a selection that changed brings its first board into
    /// view.
    func show(selected names: [String]) {
        guard names != selected else { return }
        selected = names
        for view in visible { view.selected = view.board.map { names.contains($0.name) } ?? false }
        release()
        guard !isHidden, let first = names.first, let i = boards.firstIndex(where: { $0.name == first }),
              let place = StoryboardListing.place(of: i, in: sections) else { return }
        collection.scrollToItems(at: [IndexPath(item: place.item, section: place.section)], scrollPosition: .nearestHorizontalEdge)
    }

    /// The playhead moved: the board it is in is marked, and its knob rides the playhead while the shot plays.
    func show(playhead time: Double, current shot: Int?) {
        let moved = shot != current || (shot != nil && time != playhead)
        playhead = time
        current = shot
        if playing || seeking != nil { takePlayed() } else if settling != nil { takeSought() }
        guard moved, !isHidden else { return }
        for view in visible {
            view.show(playhead: time, current: view.board.map { $0.model.number - 1 } == shot)
            view.playing = playing && view.board.map { $0.model.number - 1 } == shot
        }
    }

    // MARK: playing

    /// The window started or stopped playing: the board the playhead is in shows the frames as they come, and once
    /// the play stops it holds the last of them until it has been left alone for the hold.
    func show(playing now: Bool) {
        guard now != playing else { return }
        playing = now
        holding?.invalidate()
        holding = nil
        if now { settling = nil }
        if now { takePlayed() } else if played != nil { hold() }
        for view in visible { view.playing = now && view.board.map { $0.model.number - 1 } == current }
    }

    /// A frame the window has drawn: while playing, the playhead's may just have come in.
    func frameDrawn() {
        if playing || seeking != nil { takePlayed() } else if settling != nil { takeSought() }
    }

    /// The playhead's frame shown on the board it is in, where that board has anything to play and the window holds
    /// the frame; until it does, the board keeps the frame it showed. Another board that played lets its frame go.
    private func takePlayed() {
        guard !isHidden, let drawing, let k = current, boards.indices.contains(k), boards[k].playable,
              boards[k].model.number - 1 == k else { return letGo() }
        let name = boards[k].name
        if played?.name != name { letGo() }
        let f = Int((playhead * drawing.env.fps).rounded())
        guard let image = cached(f) else { return }
        let frame = BoardView.Scrub(image: NSImage(cgImage: image, size: .zero), time: playhead)
        played = (name, frame)
        for view in visible where view.board?.name == name { view.played = frame }
    }

    /// The wait before the board that played shows its board frame again, started afresh; none while that board is
    /// selected or under the pointer, which keeps the frame it played until it is neither.
    private func hold() {
        holding?.invalidate()
        holding = nil
        guard let name = played?.name, !kept(name) else { return }
        let timer = Timer(timeInterval: StoryboardPlay.hold, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.holding = nil
            if let name = self.played?.name, !self.kept(name) { self.letGo() }
        }
        RunLoop.main.add(timer, forMode: .common)
        holding = timer
    }

    /// Whether the board `name` keeps the frame it played: it is selected, or the pointer is over it.
    private func kept(_ name: String) -> Bool { selected.contains(name) || hovered == name }

    /// The board the pointer is over.
    private var hovered: String?

    /// A board that played and is no longer kept starts its wait, unless a play or a seek still holds it.
    private func release() {
        guard !playing, seeking == nil, holding == nil, played != nil else { return }
        hold()
    }

    /// The board that played shows its board frame again.
    private func letGo() {
        holding?.invalidate()
        holding = nil
        guard let name = played?.name else { return }
        played = nil
        for view in visible where view.board?.name == name { view.played = nil }
    }

    /// The pointer moved on a board or pressed it: a board holding the frame it played keeps it while it is there.
    private func touched(_ name: String) {
        if hovered != name {
            let left = hovered
            hovered = name
            if left != nil { release() }
        }
        if played?.name == name {
            holding?.invalidate()
            holding = nil
        }
    }

    /// The pointer left the board `name`: one that played starts its wait, unless it is selected.
    private func left(_ name: String) {
        guard hovered == name else { return }
        hovered = nil
        release()
    }

    /// A board's track pressed or dragged to the shot's own time `own`: the playhead put on the frame showing there,
    /// and the board shows the window's frames until the track is let go, when it holds the last of them.
    private func seek(_ name: String, own: Double) {
        guard let drawing, let k = boards.firstIndex(where: { $0.name == name }), let frames = drawing.shotFrames,
              frames.indices.contains(k) else { return }
        let board = boards[k].model
        guard let f = StoryboardScrubber.frame(atX: own, of: board, length: board.length, fps: drawing.env.fps, frames: frames[k]) else { return }
        seeking = name
        settling = nil
        onSeek(f)
        // The seek stops a play, whose end starts the hold: the board holds nothing until the track is let go.
        holding?.invalidate()
        holding = nil
        takePlayed()
    }

    /// Set as Board Frame on a board: the frame its knob stands at pinned as the shot's `board`, as Set Board Frame at
    /// Playhead pins it, and its flag chosen.
    private func setBoard(_ name: String, own: Double) {
        guard let drawing, let storyboard = drawing.storyboard, let k = storyboard.boards.firstIndex(where: { $0.name == name }),
              case .success(let made) = StoryboardFlag.pin(own: own, shot: k, in: storyboard, fps: drawing.env.fps) else { return }
        choose(pin: made.shot)
        onPin(made.shot, made.board)
    }

    /// The track let go: the board holds the frame the seek left it on, as a play's end does.
    private func endSeek(_ name: String) {
        guard seeking == name else { return }
        seeking = nil
        // A frame not yet drawn is taken when it comes in, and the hold waits for it.
        if played?.name != name || played?.frame.time != playhead {
            settling = name
            return
        }
        if !playing, played?.name == name { hold() }
    }

    /// A frame has come in or the playhead moved while a seek's end waits on its frame: the board takes the
    /// playhead's frame once the window holds it, and then holds it.
    private func takeSought() {
        guard let name = settling else { return }
        takePlayed()
        // The playhead left the shot, or its board has nothing to play: there is nothing to wait for.
        guard let k = current, boards.indices.contains(k), boards[k].name == name, boards[k].playable else {
            settling = nil
            return
        }
        guard played?.name == name, played?.frame.time == playhead else { return }
        settling = nil
        if !playing { hold() }
    }

    private var row: CastGrid.Row {
        StoryboardGrid.row(width: Double(scroll.contentSize.width), board: size, margin: Double(Self.margin), gap: Double(Self.gap))
    }

    private var visible: [BoardView] { collection.visibleItems().compactMap { $0.view as? BoardView } }

    /// The pane's width moved: the grid is laid out again by its layout, and the pictures are drawn at the new size
    /// once the width rests.
    override func layout() {
        super.layout()
        let width = scroll.contentSize.width
        guard width != laidWidth else { return }
        laidWidth = width
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(settle), object: nil)
        if settled == nil { settle() } else { perform(#selector(settle), with: nil, afterDelay: 0.2) }
    }

    /// The slider moved: the boards take the size at once, scaling the pictures they have, and the pictures are
    /// drawn again once, when the drag ends.
    @objc private func resized(_ sender: NSSlider) {
        size = StoryboardGrid.held(sender.doubleValue)
        StoryboardGrid.board = size
        flow.invalidateLayout()
        let dragging = NSApp.currentEvent.map { $0.type == .leftMouseDragged || $0.type == .leftMouseDown } ?? false
        if !dragging { settle() }
    }

    /// The boards' width has come to rest: the pictures on screen are drawn at it, where they are not already.
    @objc private func settle() {
        guard scroll.contentSize.width > 1, !boards.isEmpty else { return }
        let scale = Double(window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2)
        settled = StoryboardGrid.pixels(points: row.cell, scale: scale, frameWidth: frameSize.width, frameHeight: frameSize.height).width
        visible.forEach(picture(for:))
    }

    /// Shows the board's picture: the one already drawn, scaled where it was drawn at another size or of an older
    /// version, and one drawn now off the main thread where that is not current.
    private func picture(for view: BoardView) {
        guard let board = view.board else { return }
        let key = pictureKey(board)
        let had = pictures[key]
        view.image = had?.image
        guard let drawing, let time = board.time, board.broken == nil, let width = settled,
              had?.width != width || had?.version != version else { return }
        let job = "\(key) \(width) \(version)"
        guard drawingJobs.insert(job).inserted else { return }
        let pixels = StoryboardGrid.pixels(points: Double(width), scale: 1, frameWidth: frameSize.width, frameHeight: frameSize.height)
        let at = version
        drawQueue.async { [weak self] in
            let image = autoreleasepool { try? drawing.image(at: time, scale: pixels.scale, ground: true) }
            DispatchQueue.main.async { [weak self] in self?.drew(image, key: key, job: job, width: width, version: at) }
        }
    }

    // MARK: the pin and the scrub

    /// A board's pin chosen, or none: its ring shows, and Delete takes it out.
    private func choose(pin name: String?) {
        chosenPin = name
        for view in visible { view.pinChosen = view.board.map { $0.name == name } ?? false }
    }

    /// The plain arrows are the menus' frame steps elsewhere; while the boards have the keys they move the selection,
    /// so they are taken here before the menus see them. Space is the window's, which plays the selected shot here.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let plain = event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
        guard plain, window?.firstResponder === self, [123, 124, 125, 126].contains(event.keyCode) else {
            return super.performKeyEquivalent(with: event)
        }
        keyDown(with: event)
        return true
    }

    /// Delete on a chosen pin takes it out, and the board shows the frame Liven chooses again. Space plays the
    /// selected board's shot, and the arrows move the selection board by board, across a row and down a column.
    override func keyDown(with event: NSEvent) {
        let step: Int? = switch event.keyCode {
        case 123: -1
        case 124: 1
        case 126: -row.columns
        case 125: row.columns
        default: nil
        }
        if let step, !boards.isEmpty {
            let at = selected.first.flatMap { name in boards.firstIndex { $0.name == name } }
            let next = at.map { min(max($0 + step, 0), boards.count - 1) } ?? 0
            onSelect(boards[next].name)
            return
        }
        if event.keyCode == 49 { return onSpace() }
        let deletes = event.keyCode == 51 || event.keyCode == 117
        guard deletes, let name = chosenPin, boards.first(where: { $0.name == name })?.pinned == true else { return super.keyDown(with: event) }
        chosenPin = nil
        onUnpin(name)
    }

    /// The pointer across a board's picture: the frame `share` of the way through its shot is shown in the picture's
    /// place, the window's own where it holds it, else drawn here at the board's size, the last asked for winning; off
    /// the picture, the board frame comes back. Nothing is written and the playhead stays where it is.
    private func scrub(_ view: BoardView, share: Double?) {
        guard let share, let board = view.board, let drawing, let frames = drawing.shotFrames,
              frames.indices.contains(board.model.number - 1),
              let f = StoryboardPin.frame(atShare: share, of: frames[board.model.number - 1]) else {
            scrubbing = nil
            view.scrub = nil
            return
        }
        let time = Double(f) / drawing.env.fps
        if scrubbing?.frame == f, scrubbing?.view === view { return }
        scrubbing = (view, board.name, f)
        if let image = cached(f) {
            view.scrub = BoardView.Scrub(image: NSImage(cgImage: image, size: .zero), time: time)
            return
        }
        // The image already up stays until the frame asked for is drawn.
        view.scrub = BoardView.Scrub(image: view.scrub?.image, time: time)
        drawScrub()
    }

    private func drawScrub() {
        guard !scrubDrawing, let (view, name, f) = scrubbing, let drawing, let width = settled else { return }
        scrubDrawing = true
        let pixels = StoryboardGrid.pixels(points: Double(width), scale: 1, frameWidth: frameSize.width, frameHeight: frameSize.height)
        let time = Double(f) / drawing.env.fps
        scrubQueue.async { [weak self] in
            let image = autoreleasepool { try? drawing.image(at: time, scale: pixels.scale, ground: true) }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.scrubDrawing = false
                guard let now = self.scrubbing else { return }
                if let image, now.view === view, now.name == name, view.board?.name == name {
                    let scale = Double(self.window?.backingScaleFactor ?? 2)
                    view.scrub = BoardView.Scrub(image: NSImage(cgImage: image, size: NSSize(width: Double(image.width) / scale, height: Double(image.height) / scale)),
                                                 time: time)
                }
                // A frame asked for while this one was drawn is drawn next.
                if now.frame != f || now.view !== view { self.drawScrub() }
            }
        }
    }

    private func drew(_ image: CGImage?, key: String, job: String, width: Int, version at: Int) {
        drawingJobs.remove(job)
        // One drawn for a version or a size the boards have since left is kept only where there is none in its place.
        guard let image, (at == version && width == settled) || pictures[key] == nil else { return }
        let scale = Double(window?.backingScaleFactor ?? 2)
        let picture = NSImage(cgImage: image, size: NSSize(width: Double(image.width) / scale, height: Double(image.height) / scale))
        pictures[key] = Drawn(version: at, width: width, image: picture)
        for view in visible where view.board.map(pictureKey) == key { view.image = picture }
    }
}

extension StoryboardPane: NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout {
    func numberOfSections(in collectionView: NSCollectionView) -> Int { sections.count }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        sections.indices.contains(section) ? sections[section].boards.count : 0
    }

    /// A scene's head over its boards; the boards before the first scene have none.
    func collectionView(_ collectionView: NSCollectionView, viewForSupplementaryElementOfKind kind: NSCollectionView.SupplementaryElementKind,
                        at indexPath: IndexPath) -> NSView {
        let view = collectionView.makeSupplementaryView(ofKind: kind, withIdentifier: Self.headID, for: indexPath)
        if let band = view as? SceneBandView, sections.indices.contains(indexPath.section) { band.show(sections[indexPath.section]) }
        return view
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> NSSize {
        guard sections.indices.contains(section), sections[section].name != nil else { return .zero }
        return NSSize(width: collectionView.bounds.width, height: Self.sceneHead)
    }

    /// A section under a head stands close under it; one with none keeps the grid's margin above it.
    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, insetForSectionAt section: Int) -> NSEdgeInsets {
        let headed = sections.indices.contains(section) && sections[section].name != nil
        return NSEdgeInsets(top: headed ? 4 : Self.margin, left: Self.margin, bottom: Self.margin, right: Self.margin)
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let cell = collectionView.makeItem(withIdentifier: Self.cellID, for: indexPath)
        guard let view = cell.view as? BoardView,
              let k = StoryboardListing.board(section: indexPath.section, item: indexPath.item, in: sections), boards.indices.contains(k) else { return cell }
        let board = boards[k]
        view.show(board, frame: frameSize)
        view.selected = selected.contains(board.name)
        view.show(playhead: playhead, current: k == current)
        view.playing = playing && k == current
        view.played = played?.name == board.name ? played?.frame : nil
        view.onPlay = { [weak self] name in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
            self.onPlay(name)
        }
        view.onSeek = { [weak self] name, own in self?.seek(name, own: own) }
        view.onSeekEnded = { [weak self] name in self?.endSeek(name) }
        view.fps = drawing?.env.fps ?? 30
        view.onSetBoard = { [weak self] name, own in self?.setBoard(name, own: own) }
        view.onTouch = { [weak self] name in self?.touched(name) }
        view.onLeave = { [weak self] name in self?.left(name) }
        view.onClick = { [weak self] name, count in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
            count > 1 ? self.onOpen(name) : self.onSelect(name)
        }
        view.pinChosen = chosenPin == board.name
        view.onChoosePin = { [weak self] name in self?.choose(pin: name) }
        view.onPin = { [weak self] name, pin in self?.onPin(name, pin) }
        view.onUnpin = { [weak self] name in self?.onUnpin(name) }
        view.onScrub = { [weak self] view, share in self?.scrub(view, share: share) }
        view.onSplit = { [weak self] name, word in self?.onSplit(name, word) }
        view.onNewSilent = { [weak self] name in self?.onNewSilent(name) }
        view.onNote = { [weak self] name, note in self?.onNote(name, note) }
        view.onEndedNote = { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
        }
        picture(for: view)
        return cell
    }

    /// A board dragged over the grid drops between two boards, the gap drawn where it would land.
    func collectionView(_ collectionView: NSCollectionView, validateDrop info: NSDraggingInfo,
                        proposedIndexPath path: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
                        dropOperation operation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
        guard info.draggingPasteboard.string(forType: Self.shotType) != nil else { return [] }
        if operation.pointee == .on { operation.pointee = .before }
        return .move
    }

    /// The board dropped: its shot taken to the place of the gap, where that is another than its own.
    func collectionView(_ collectionView: NSCollectionView, acceptDrop info: NSDraggingInfo, indexPath: IndexPath,
                        dropOperation: NSCollectionView.DropOperation) -> Bool {
        guard let name = info.draggingPasteboard.string(forType: Self.shotType),
              let from = boards.firstIndex(where: { $0.name == name }),
              let gap = StoryboardListing.board(section: indexPath.section, item: indexPath.item, in: sections),
              let to = StoryboardGestures.place(moving: from, toGap: gap, count: boards.count) else { return false }
        onMove(name, to)
        return true
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> NSSize {
        let cell = row.cell
        return NSSize(width: cell, height: StoryboardGrid.boardHeight(cell: cell, frameWidth: frameSize.width, frameHeight: frameSize.height))
    }
}

/// A scene's head over its boards: its name, and its note after it in the quieter tone, over a rule.
final class SceneBandView: NSView, NSCollectionViewElement {
    private let label = NSTextField(labelWithString: "")
    private let rule = NSBox()

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        rule.boxType = .separator
        for v in [label, rule] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: StoryboardPane.margin),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -StoryboardPane.margin),
            label.bottomAnchor.constraint(equalTo: rule.topAnchor, constant: -4),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor, constant: StoryboardPane.margin),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -StoryboardPane.margin),
            rule.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    func show(_ section: Storyboard.Section) {
        let said = NSMutableAttributedString(string: section.name ?? "", attributes: [
            .font: NSFont.systemFont(ofSize: Pane.body, weight: .semibold), .foregroundColor: NSColor.labelColor,
        ])
        if let note = section.note, !note.isEmpty {
            said.append(NSAttributedString(string: "   " + note, attributes: [.font: Pane.label, .foregroundColor: NSColor.secondaryLabelColor]))
        }
        label.attributedStringValue = said
        label.toolTip = section.note.map { "\(section.name ?? ""): \($0)" } ?? section.name
        setAccessibilityLabel("Scene \(section.name ?? "")")
    }
}

/// A cell of the grid, whose view is a board.
final class BoardCell: NSCollectionViewItem {
    override func loadView() { view = BoardView() }
}

/// One board: its head, its picture, its length bar and its caption, drawn in the appearance's own colors.
final class BoardView: NSView {
    private(set) var board: StoryboardListing.Board?
    private var frameSize = CGSize(width: 1920, height: 1080)
    var image: NSImage? {
        didSet { if image !== oldValue { needsDisplay = true } }
    }
    /// Whether its shot is selected: drawn in the selection's color round the board.
    var selected = false {
        didSet { if selected != oldValue { needsDisplay = true } }
    }
    /// Whether the playhead is in its shot, and the playhead's time in the video.
    private var current = false
    private var playhead: Double = 0
    /// A click on it, with its shot's name and the click's count.
    var onClick: (String, Int) -> Void = { _, _ in }
    /// A click between two words of its caption, with the word after the gap; its note typed in place, and the
    /// field it was typed in gone.
    var onSplit: (String, Int) -> Void = { _, _ in }
    var onNote: (String, String) -> Void = { _, _ in }
    var onEndedNote: () -> Void = {}
    /// New Silent Shot chosen in its menu, with its shot's name.
    var onNewSilent: (String) -> Void = { _ in }
    /// Where a press on the head or the picture fell, from which a drag carries the board away.
    private var pressed: NSPoint?
    /// The gap between two words the pointer is over, where a click would cut.
    private var cut: NSRect? {
        didSet { needsDisplay = true }
    }
    /// The pointer across its picture, from 0 at the left to 1 at the right, or off it.
    var onScrub: (BoardView, Double?) -> Void = { _, _ in }
    /// Its pin set where a press or a drag on its bar left it; its pin taken out; its pin chosen or let go.
    var onPin: (String, Shots.Board) -> Void = { _, _ in }
    var onUnpin: (String) -> Void = { _ in }
    var onChoosePin: (String?) -> Void = { _ in }

    /// A picture scrubbed to: the frame's image while it is drawn, and its time in the video.
    struct Scrub {
        var image: NSImage?
        var time: Double
    }
    var scrub: Scrub? {
        didSet { needsDisplay = true }
    }
    /// The frame shown while its shot plays, and held once the play stops; a scrub stands over it.
    var played: Scrub? {
        didSet { needsDisplay = true }
    }
    /// Whether the window is playing with the playhead in its shot: its button says Pause.
    var playing = false {
        didSet { if playing != oldValue { needsDisplay = true } }
    }
    /// Its play button pressed, where it has anything to play; the pointer moved on it or a press on it.
    var onPlay: (String) -> Void = { _ in }
    var onTouch: (String) -> Void = { _ in }
    /// The pointer left the board.
    var onLeave: (String) -> Void = { _ in }
    /// Whether its pin is chosen, which Delete takes out: drawn ringed in the selection's color.
    var pinChosen = false {
        didSet { if pinChosen != oldValue { needsDisplay = true } }
    }
    /// A press or a drag on its track: the shot's own time under the pointer, which the window's playhead is sent to,
    /// and the seek let go of. While the track is held, the knob stands under the pointer.
    var onSeek: (String, Double) -> Void = { _, _ in }
    var onSeekEnded: (String) -> Void = { _ in }
    private var seekOwn: Double?
    /// Set as Board Frame pressed, with the shot's own time the knob stands at; the frames a second, which says when
    /// the knob stands far enough from the flag for it to be offered.
    var onSetBoard: (String, Double) -> Void = { _, _ in }
    var fps: Double = 30
    /// The flag as a drag has it, written when the drag ends; whether the drag has moved it.
    private var draggedPin: Shots.Board?
    private var draggedPinMoved = false

    func show(playhead time: Double, current now: Bool) {
        guard now != current || (now && time != playhead) else { return }
        current = now
        playhead = time
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        guard let board else { return }
        let point = convert(event.locationInWindow, from: nil)
        onTouch(board.name)
        // Back to Start puts the knob and the playhead on the shot's first frame, and a play carries on from there.
        if rewindRect.insetBy(dx: -2, dy: -2).contains(point) {
            guard seeks else { return }
            let was = playing
            onSeek(board.name, 0)
            onSeekEnded(board.name)
            if was { onPlay(board.name) }
            return
        }
        // The play button plays the shot, or pauses it; off, it does nothing.
        if playRect.insetBy(dx: -2, dy: -2).contains(point) {
            if board.playable { onPlay(board.name) }
            return
        }
        // Set as Board Frame, where the knob stands away from the flag: the frame shown pinned.
        if offersSet, buttonRect.insetBy(dx: -2, dy: -2).contains(point) {
            onClick(board.name, 1)
            return setBoardFrame(nil)
        }
        // A press on the flag takes it up, to be dragged to another frame; a press on the track below seeks there.
        if let x = trackX(at: point), seeks,
           StoryboardFlag.hits(x: x, y: Double(point.y - barRowTop), flag: flagPlace, trackTop: trackTopInRow) {
            onClick(board.name, 1)
            onChoosePin(board.model.pin == .pinned ? board.name : nil)
            let track = board.track(length: trackLength)
            draggedPin = pinGiven ?? StoryboardPin.board(atX: flagPlace ?? x, of: board.model, bar: track)
            draggedPinMoved = false
            needsDisplay = true
            return
        }
        if let x = trackX(at: point), seeks {
            onClick(board.name, 1)
            onChoosePin(nil)
            seek(toX: x)
            return
        }
        onChoosePin(nil)
        // On the caption: a double-click on the note edits it, a click in the gap between two words splits the shot
        // there, and anything else selects as a click elsewhere on the board does.
        if let hit = captionHit(point) {
            if let word = hit.gap, event.clickCount == 1 {
                onClick(board.name, 1)
                onSplit(board.name, word)
                return
            }
            if event.clickCount == 2, hit.inNote || (board.note.isEmpty && hit.gap == nil) { return editNote() }
            return onClick(board.name, 1)
        }
        pressed = point
        onClick(board.name, event.clickCount)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let board else { return }
        // A drag from the board's head or picture carries its shot to another place among the boards.
        guard seekOwn != nil || draggedPin != nil else {
            let point = convert(event.locationInWindow, from: nil)
            guard let from = pressed, hypot(point.x - from.x, point.y - from.y) > 4 else { return }
            pressed = nil
            let item = NSPasteboardItem()
            item.setString(board.name, forType: StoryboardPane.shotType)
            // Dropped on the prompt, the board is its shot's mention.
            item.setString("#" + board.name, forType: UnderlingMentions.pasteboardType)
            let dragging = NSDraggingItem(pasteboardWriter: item)
            let picture = bitmapImageRepForCachingDisplay(in: bounds).map { rep -> NSImage in
                cacheDisplay(in: bounds, to: rep)
                let image = NSImage(size: bounds.size)
                image.addRepresentation(rep)
                return image
            }
            dragging.setDraggingFrame(bounds, contents: picture)
            beginDraggingSession(with: [dragging], event: event, source: self)
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        if draggedPin != nil {
            let x = min(max(StoryboardGrid.barPlace(ofPoint: Double(point.x)), 0), trackLength)
            let now = StoryboardPin.board(atX: x, of: board.model, bar: board.track(length: trackLength))
            if now != draggedPin { draggedPinMoved = true }
            draggedPin = now
            needsDisplay = true
            return
        }
        seek(toX: StoryboardGrid.barPlace(ofPoint: Double(point.x)))
    }

    override func mouseUp(with event: NSEvent) {
        pressed = nil
        if let board, let pin = draggedPin {
            draggedPin = nil
            needsDisplay = true
            if draggedPinMoved {
                onChoosePin(board.name)
                onPin(board.name, pin)
            }
            return
        }
        guard let board, seekOwn != nil else { return }
        seekOwn = nil
        needsDisplay = true
        onSeekEnded(board.name)
    }

    /// Whether its track seeks: a shot Liven draws, whose cue lands and which holds a frame.
    private var seeks: Bool {
        guard let board else { return false }
        return board.model.kind.drawn && board.broken == nil && board.frame != nil
    }

    /// The knob put under `x` points along the track, and the window's playhead sent to the shot's time there.
    private func seek(toX x: Double) {
        guard let board else { return }
        let own = StoryboardScrubber.ownTime(atX: x, of: board.model, length: trackLength)
        if own == seekOwn { return }
        seekOwn = own
        needsDisplay = true
        onSeek(board.name, own)
    }

    /// The flag as the board shows it, written back as the key it would be: a marker's name where it stands on one.
    private var pinGiven: Shots.Board? {
        guard let board, let own = board.model.ownTime, board.model.pin == .pinned else { return nil }
        if let marker = board.model.markers.first(where: { abs($0.time - own) < 1e-6 }) { return .marker(marker.name) }
        return nil
    }

    /// Where the flag stands along the track, the board frame's place; nil where the board has none to pin.
    private var flagPlace: Double? {
        guard let board, seeks else { return nil }
        return StoryboardFlag.place(of: board.model, length: trackLength)
    }

    /// Whether Set as Board Frame is offered: the knob stands away from the flag, and the track is not held.
    private var offersSet: Bool {
        guard let board, seeks, seekOwn == nil, draggedPin == nil else { return false }
        return StoryboardFlag.offersSet(shown, of: board.model, fps: fps)
    }

    /// Set as Board Frame: the frame the knob stands at pinned as the shot's `board`.
    @objc private func setBoardFrame(_ sender: Any?) {
        guard let board, let own = StoryboardScrubber.ownTime(shown, of: board.model) else { return }
        onSetBoard(board.name, own)
    }

    /// The board's menu: New Silent Shot, a silent shot after the board's; Set as Board Frame where the knob stands
    /// away from the flag, and Remove Board Frame where the board has a pin of its own.
    override func menu(for event: NSEvent) -> NSMenu? {
        guard let board else { return nil }
        let menu = NSMenu()
        let silent = NSMenuItem(title: NewShot.silentTitle, action: #selector(newSilentShot(_:)), keyEquivalent: "")
        silent.target = self
        menu.addItem(silent)
        if offersSet {
            let item = NSMenuItem(title: "Set as Board Frame", action: #selector(setBoardFrame(_:)), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        if board.model.pin == .pinned {
            let item = NSMenuItem(title: "Remove Board Frame", action: #selector(removePin(_:)), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        return menu.items.isEmpty ? nil : menu
    }

    @objc private func newSilentShot(_ sender: Any?) {
        guard let board else { return }
        onNewSilent(board.name)
    }

    @objc private func removePin(_ sender: Any?) {
        guard let board else { return }
        onUnpin(board.name)
    }

    // The pointer across the picture scrubs the shot; leaving it brings the board frame back.
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let board { onTouch(board.name) }
        // On a marker's notch, its name.
        let tip = tip(at: point)
        if toolTip != tip { toolTip = tip }
        // Over the gap between two words, the cut a click would make is shown there.
        let gap = seekOwn == nil && draggedPin == nil ? captionHit(point)?.gapRect : nil
        if gap != cut { cut = gap }
        let picture = pictureRect
        // While its shot plays, the picture is the play's and the pointer scrubs nothing.
        guard seekOwn == nil, draggedPin == nil, !playing, let board, board.broken == nil, board.frame != nil, picture.contains(point), picture.width > 0 else {
            if scrub != nil { onScrub(self, nil) }
            return
        }
        onScrub(self, Double((point.x - picture.minX) / picture.width))
    }

    override func mouseExited(with event: NSEvent) {
        cut = nil
        if let board { onLeave(board.name) }
        if let board, toolTip != board.broken { toolTip = board.broken }
        if scrub != nil { onScrub(self, nil) }
    }

    // MARK: the caption

    /// The caption as drawn: the note in bold, then the words spoken across the shot.
    private var caption: NSAttributedString {
        let caption = NSMutableAttributedString()
        guard let board else { return caption }
        if !board.note.isEmpty {
            caption.append(NSAttributedString(string: board.note, attributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]))
        }
        if !board.words.isEmpty {
            if caption.length > 0 { caption.append(NSAttributedString(string: "  ", attributes: [.font: NSFont.systemFont(ofSize: 11)])) }
            caption.append(NSAttributedString(string: board.words, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor]))
        }
        return caption
    }

    private var captionRect: NSRect {
        let top = pictureRect.maxY + StoryboardGrid.inset + StoryboardGrid.bar + StoryboardScrubber.times + StoryboardGrid.inset
        return NSRect(x: Self.side, y: top, width: bounds.width - 2 * Self.side, height: StoryboardGrid.captionLine * Double(StoryboardGrid.captionLines))
    }

    /// What a point on the caption stands on: the note, or the gap between two words with the word after it and
    /// the gap's place, or neither; nil off the caption.
    private func captionHit(_ point: NSPoint) -> (inNote: Bool, gap: Int?, gapRect: NSRect?)? {
        guard let board, board.broken == nil, captionRect.contains(point) else { return nil }
        let storage = NSTextStorage(attributedString: caption)
        guard storage.length > 0 else { return (false, nil, nil) }
        let layout = NSLayoutManager(), container = NSTextContainer(size: captionRect.size)
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        let local = NSPoint(x: point.x - captionRect.minX, y: point.y - captionRect.minY)
        var fraction: CGFloat = 0
        let glyph = layout.glyphIndex(for: local, in: container, fractionOfDistanceThroughGlyph: &fraction)
        guard layout.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container).insetBy(dx: -4, dy: 0).contains(local) else {
            return (false, nil, nil)
        }
        let char = layout.characterIndexForGlyph(at: glyph)
        let note = board.note.utf16.count
        if char < note { return (true, nil, nil) }
        let offset = note == 0 ? 0 : note + 2
        let texts = board.model.words.map(\.text)
        // The glyph under the pointer on either side: a space, or a word's first or last letter beside one.
        let near = char - offset
        guard char >= offset, let word = StoryboardGestures.word(splittingAt: near + (fraction > 0.5 ? 1 : 0), words: texts)
                ?? StoryboardGestures.word(splittingAt: near + (fraction > 0.5 ? 0 : 1), words: texts) else {
            return (false, nil, nil)
        }
        // Only near the space itself, so a click on a word selects.
        let space = layout.glyphIndexForCharacter(at: offset + StoryboardGestures.starts(of: texts)[word] - 1)
        let rect = layout.boundingRect(forGlyphRange: NSRange(location: space, length: 1), in: container)
        guard local.x >= rect.minX - 4, local.x <= rect.maxX + 4, local.y >= rect.minY, local.y <= rect.maxY else { return (false, nil, nil) }
        return (false, word, rect.offsetBy(dx: captionRect.minX, dy: captionRect.minY))
    }

    /// The note edited in place, one line over the caption's first: Return or leaving it writes it, Escape lets it be.
    private var noteField: NSTextField?
    private var noteCancelled = false

    private func editNote() {
        guard let board, noteField == nil else { return }
        let field = NSTextField(string: board.note)
        field.font = NSFont.boldSystemFont(ofSize: 11)
        field.placeholderString = "Note"
        field.focusRingType = .exterior
        field.delegate = self
        field.frame = NSRect(x: captionRect.minX - 2, y: captionRect.minY - 2, width: captionRect.width + 4, height: 20)
        addSubview(field)
        noteField = field
        noteCancelled = false
        needsDisplay = true
        window?.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    private func endNote() {
        guard let field = noteField, let board else { return }
        noteField = nil
        let text = field.stringValue
        field.removeFromSuperview()
        needsDisplay = true
        if !noteCancelled, text != board.note { onNote(board.name, text) }
        onEndedNote()
    }

    /// The track's length, the shot from its start to its cut, and the place along it of a point on it, from its
    /// left end; nil off the track, which reaches a knob's half beyond either end.
    private var trackLength: Double { StoryboardScrubber.trackLength(board: Double(bounds.width)) }

    /// The bar's row's top, and the track's top within the row, above which a press takes up the flag.
    private var barRowTop: CGFloat { pictureRect.maxY + StoryboardGrid.inset }
    private var trackTopInRow: Double { StoryboardScrubber.trackTop }

    /// The times' row, under the bar's row; Set as Board Frame's button stands in its middle, under the track's.
    private var timesTop: Double { Double(barRowTop) + StoryboardGrid.bar }
    private var buttonRect: NSRect {
        let size = StoryboardScrubber.button
        return NSRect(x: StoryboardGrid.point(ofBarPlace: trackLength / 2) - size / 2, y: timesTop + (StoryboardScrubber.times - size) / 2, width: size, height: size)
    }

    private func trackX(at point: NSPoint) -> Double? {
        guard board != nil else { return nil }
        let top = pictureRect.maxY + StoryboardGrid.inset
        let x = StoryboardGrid.barPlace(ofPoint: Double(point.x)), reach = StoryboardScrubber.knob / 2
        guard point.y >= top, point.y <= top + StoryboardGrid.bar, x >= -reach, x <= trackLength + reach else { return nil }
        return min(max(x, 0), trackLength)
    }

    /// The frame the board shows, which the knob stands at: under the pointer while its track is held, the playhead's
    /// while its shot plays, the frame it played while it holds it, else its board frame.
    private var shown: StoryboardScrubber.Shown {
        if let seekOwn { return .seeking(seekOwn) }
        if playing, current { return .played(playhead) }
        if let played { return .played(played.time) }
        return .rest
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The room either side of the head and the caption; the bar stands in by the pin's ring, `StoryboardGrid.barInset`.
    private static let side: CGFloat = 2

    func show(_ board: StoryboardListing.Board, frame: CGSize) {
        self.board = board
        frameSize = frame
        image = nil
        scrub = nil
        played = nil
        playing = false
        seekOwn = nil
        draggedPin = nil
        toolTip = board.broken
        needsDisplay = true
    }

    override var isFlipped: Bool { true }

    /// The tip the pointer rests under: a button's name, a marker's name on its notch, from the track's top to the
    /// row's foot, the whole caption over the caption, which the board cuts at its lines, else a broken shot's reason.
    private func tip(at point: NSPoint) -> String? {
        guard let board else { return nil }
        if rewindRect.insetBy(dx: -2, dy: -2).contains(point) { return "Back to Start" }
        if playRect.insetBy(dx: -2, dy: -2).contains(point) { return playing ? "Pause" : "Play" }
        let top = pictureRect.maxY + StoryboardGrid.inset
        if point.y >= top + StoryboardScrubber.trackTop, point.y <= top + StoryboardGrid.bar,
           let marker = StoryboardScrubber.marker(atX: StoryboardGrid.barPlace(ofPoint: Double(point.x)), of: board.model, length: trackLength) {
            return marker.name
        }
        if board.broken == nil, captionRect.contains(point) {
            let whole = [board.note, board.words].filter { !$0.isEmpty }.joined(separator: "\n\n")
            if !whole.isEmpty { return whole }
        }
        return board.broken
    }

    private var pictureRect: NSRect {
        let h = StoryboardGrid.pictureHeight(cell: Double(bounds.width), frameWidth: frameSize.width, frameHeight: frameSize.height)
        return NSRect(x: 0, y: StoryboardGrid.head, width: bounds.width, height: h)
    }

    /// Back to Start, at the left of the length bar's row.
    private var rewindRect: NSRect {
        let top = pictureRect.maxY + StoryboardGrid.inset
        return NSRect(x: 0, y: top + StoryboardScrubber.trackMid - StoryboardGrid.play / 2, width: StoryboardGrid.play, height: StoryboardGrid.play)
    }

    /// The play button, after Back to Start.
    private var playRect: NSRect {
        rewindRect.offsetBy(dx: StoryboardGrid.play, dy: 0)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let board else { return }
        let side = Self.side, width = bounds.width - 2 * side
        let picture = pictureRect

        // Selected, the board stands on a wash of the selection's color, outlined in it.
        if selected {
            let ground = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
            NSColor.selectedContentBackgroundColor.withAlphaComponent(0.18).setFill()
            ground.fill()
            NSColor.selectedContentBackgroundColor.setStroke()
            ground.lineWidth = 1
            ground.stroke()
        }

        // The head: number, kind and name, and the stage at the right.
        let stage = NSAttributedString(string: board.stage.rawValue, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        let stageWidth = stage.size().width
        stage.draw(at: NSPoint(x: bounds.width - side - stageWidth, y: 4))
        // The board the playhead is in carries a dot before its head, as the Shots tab's row does.
        let lead: CGFloat = current ? 12 : 0
        if current {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(ovalIn: NSRect(x: side + 1, y: 7, width: 7, height: 7)).fill()
        }
        let head = NSAttributedString(string: board.head, attributes: [.font: NSFont.boldSystemFont(ofSize: 12), .foregroundColor: NSColor.labelColor])
        head.draw(with: NSRect(x: side + lead, y: 3, width: width - stageWidth - 8 - lead, height: 16), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        // The picture, in a rounded well; a broken shot's reason in its place.
        let well = NSBezierPath(roundedRect: picture, xRadius: 4, yRadius: 4)
        NSGraphicsContext.saveGraphicsState()
        well.addClip()
        if let reason = board.broken {
            NSColor.systemOrange.withAlphaComponent(0.22).setFill()
            picture.fill()
            let text = NSAttributedString(string: reason, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor])
            text.draw(with: picture.insetBy(dx: 10, dy: 10), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        } else if let image = scrub?.image ?? played?.image ?? image {
            image.draw(in: picture, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        } else {
            NSColor.quaternaryLabelColor.setFill()
            picture.fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        NSColor.separatorColor.setStroke()
        well.lineWidth = 1
        well.stroke()

        // The bar is the shot's own time, start to cut, whatever the other shots' lengths: the play button, then the
        // track, a notch a marker, filled in the accent from the shot's start to the knob, which stands at the frame
        // the board shows, and the readout of the knob's time against the shot's length at the right. The track
        // stands in from its start so the knob is whole there.
        let barTop = picture.maxY + StoryboardGrid.inset
        let track = CGFloat(trackLength)
        let start = CGFloat(StoryboardGrid.point(ofBarPlace: 0))
        let mid = barTop + StoryboardScrubber.trackMid
        // Back to Start, drawn faint where the track does not seek.
        if let glyph = NSImage(systemSymbolName: "backward.end.fill", accessibilityDescription: "Back to Start")?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 10, weight: .regular).applying(.init(paletteColors: [seeks ? .labelColor : .tertiaryLabelColor]))) {
            let place = rewindRect, size = glyph.size
            glyph.draw(in: NSRect(x: place.midX - size.width / 2, y: place.midY - size.height / 2, width: size.width, height: size.height),
                       from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        // The play button, Pause while its shot plays, drawn faint where there is nothing to play.
        let symbol = playing ? "pause.fill" : "play.fill"
        let tint: NSColor = board.playable ? .labelColor : .tertiaryLabelColor
        if let glyph = NSImage(systemSymbolName: symbol, accessibilityDescription: playing ? "Pause" : "Play")?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 11, weight: .regular).applying(.init(paletteColors: [tint]))) {
            let place = playRect
            let size = glyph.size
            glyph.draw(in: NSRect(x: place.midX - size.width / 2, y: place.midY - size.height / 2, width: size.width, height: size.height),
                       from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        let thick = CGFloat(StoryboardScrubber.track)
        NSColor.tertiaryLabelColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: start, y: mid - thick / 2, width: track, height: thick), xRadius: thick / 2, yRadius: thick / 2).fill()
        let shown = self.shown
        let knob = StoryboardScrubber.knob(shown, of: board.model, length: Double(track)).map { CGFloat($0) }
        // The track filled in the accent from the shot's start to the knob.
        if let knob, knob > 0 {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: start, y: mid - thick / 2, width: max(knob, thick), height: thick), xRadius: thick / 2, yRadius: thick / 2).fill()
        }
        // A marker inside the shot, a short notch under the track, named when the pointer rests on it.
        NSColor.secondaryLabelColor.setFill()
        let notch = CGFloat(StoryboardScrubber.notchWidth)
        for marker in board.model.markers {
            let x = start + CGFloat(StoryboardScrubber.place(ofOwn: marker.time, of: board.model, length: Double(track)))
            NSRect(x: x - notch / 2, y: barTop + CGFloat(StoryboardScrubber.notchTop), width: notch, height: CGFloat(StoryboardScrubber.notch)).fill()
        }
        // The pointer glancing across the picture, a hairline at the frame it shows; the playhead stays put.
        if let scrub, seekOwn == nil {
            let x = start + CGFloat(StoryboardScrubber.place(ofOwn: scrub.time - board.model.start, of: board.model, length: Double(track)))
            NSColor.labelColor.setFill()
            NSRect(x: x - 0.5, y: mid - 6, width: 1, height: 12).fill()
        }
        // The board frame, a flag above the track where the knob comes home: solid where the shot's `board` pins it,
        // hollow where Liven chose it, and in the selection's color while it is chosen. Dragged, it stands where the
        // drag has it, on a marker's notch where it snapped to one.
        let flagAt = draggedPin.flatMap { StoryboardPin.x(of: $0, on: board.model, bar: board.track(length: Double(track))) } ?? flagPlace
        if let flagAt {
            let x = start + CGFloat(flagAt), top = barTop + 1
            let w = CGFloat(StoryboardFlag.width), h = CGFloat(StoryboardFlag.height)
            let ink: NSColor = pinChosen || draggedPin != nil ? .selectedContentBackgroundColor : .labelColor
            ink.setFill()
            NSRect(x: x - 0.75, y: top, width: 1.5, height: mid - thick / 2 - top).fill()
            let pennant = NSBezierPath()
            pennant.move(to: NSPoint(x: x, y: top))
            pennant.line(to: NSPoint(x: x + w, y: top + h / 2))
            pennant.line(to: NSPoint(x: x, y: top + h))
            pennant.close()
            if board.model.pin == .pinned || draggedPin != nil {
                pennant.fill()
            } else {
                ink.setStroke()
                pennant.lineWidth = 1
                pennant.stroke()
            }
        }
        // The knob, the one big handle: white on a rim of shadow, standing at the frame the board shows.
        if let knob {
            let r = CGFloat(StoryboardScrubber.knob) / 2
            let dot = NSRect(x: start + knob - r, y: mid - r, width: 2 * r, height: 2 * r)
            NSColor.black.withAlphaComponent(0.25).setFill()
            NSBezierPath(ovalIn: dot.insetBy(dx: -0.5, dy: -0.5).offsetBy(dx: 0, dy: 0.5)).fill()
            NSColor.white.setFill()
            NSBezierPath(ovalIn: dot).fill()
            NSColor.controlAccentColor.setStroke()
            let rim = NSBezierPath(ovalIn: dot.insetBy(dx: 0.75, dy: 0.75))
            rim.lineWidth = 1.5
            rim.stroke()
        }
        // The times, under the track: the knob's time in the shot under its start, the shot's length under its end.
        let own = StoryboardScrubber.ownTime(shown, of: board.model)
        let digits = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        let at = NSAttributedString(string: StoryboardScrubber.readout(own: own, of: board.model, compact: true),
                                    attributes: [.font: digits, .foregroundColor: shown == .rest ? NSColor.secondaryLabelColor : NSColor.labelColor])
        let total = NSAttributedString(string: StoryboardScrubber.clock(board.model.length), attributes: [.font: digits, .foregroundColor: NSColor.secondaryLabelColor])
        let timesY = CGFloat(timesTop) + (CGFloat(StoryboardScrubber.times) - at.size().height) / 2
        at.draw(at: NSPoint(x: start, y: timesY))
        total.draw(at: NSPoint(x: start + track - total.size().width, y: timesY))
        // Set as Board Frame, while the knob stands away from the flag.
        if offersSet, let glyph = NSImage(systemSymbolName: "flag.fill", accessibilityDescription: "Set as Board Frame")?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 10, weight: .regular).applying(.init(paletteColors: [.controlAccentColor]))) {
            let place = buttonRect, size = glyph.size
            glyph.draw(in: NSRect(x: place.midX - size.width / 2, y: place.midY - size.height / 2, width: size.width, height: size.height),
                       from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }

        // The caption: the note first, then the words spoken across the shot, cut at the board's lines.
        if noteField == nil { caption.draw(with: captionRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]) }
        // Over a gap between two words, the cut a click would make there.
        if let cut {
            NSColor.controlAccentColor.setFill()
            NSRect(x: cut.midX - 1, y: cut.minY - 1, width: 2, height: cut.height + 2).fill()
        }
    }
}

extension BoardView: NSDraggingSource, NSTextFieldDelegate {
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? [.move, .copy] : []
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.cancelOperation(_:)) {
            noteCancelled = true
            window?.makeFirstResponder(nil)
            return true
        }
        if selector == #selector(NSResponder.insertNewline(_:)) {
            window?.makeFirstResponder(nil)
            return true
        }
        return false
    }

    func controlTextDidEndEditing(_ obj: Notification) { endNote() }
}
