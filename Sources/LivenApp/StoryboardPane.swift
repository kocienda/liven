// The Storyboard: a breakdown's shots as an even grid of boards, one a shot in reading order, in the Stage's place
// between the Editor Header and the Score. It is the third editor beside the Stage and the Script, offered only for a
// scene that is a breakdown (`StateChoice.storyboarded`). It is built as the Cast's grid is: every board the same
// size, filling the pane's width (`StoryboardGrid`), with a size slider at the pane's foot whose setting is kept.
// Each board draws its head (number, kind, name and stage), its picture, its length bar and its caption, all read from
// the engine's `Storyboard` (`StoryboardListing`). The pictures are the window's own drawing, cards on, at each
// board's frame, drawn off the main thread at the size the boards rest at and kept by shot, frame and size, so a
// change to the scene, its words or its style draws again only what moved. A broken shot's board shows its reason in
// its picture's place. A click on a board selects its shot everywhere and a double-click opens the Stage there; the
// selected shot's board is drawn selected and brought into view when it is chosen elsewhere, and the board the playhead
// is in is marked, a hairline on its bar at the playhead. A board's play button plays its shot in place through the
// window's own Play, sound and all, the board showing the frames as they come; a board with nothing to play has its
// button off. Once the play ends or is paused, the board holds the frame it stopped on until it has been left alone
// for `StoryboardPlay.hold`, and then shows its board frame again.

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
    var onSpace: () -> Void = {}
    /// A board's pin set by a press or a drag on its bar, as the `board` key it writes; a board's pin taken out.
    var onPin: (String, Breakdown.Board) -> Void = { _, _ in }
    var onUnpin: (String) -> Void = { _ in }
    /// A frame of the drawing the window holds already, which a scrub shows before drawing its own.
    var cached: (Int) -> CGImage? = { _ in nil }
    /// A board's play button pressed, by its shot's name: the window plays the shot there, or pauses it.
    var onPlay: (String) -> Void = { _ in }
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
        if let drawing, let storyboard = drawing.storyboard, let breakdown = drawing.breakdown {
            boards = StoryboardListing.boards(of: storyboard, breakdown: breakdown)
            frameSize = CGSize(width: drawing.env.width, height: drawing.env.height)
        } else {
            boards = []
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
        guard !isHidden, let first = names.first, let i = boards.firstIndex(where: { $0.name == first }) else { return }
        collection.scrollToItems(at: [IndexPath(item: i, section: 0)], scrollPosition: .nearestHorizontalEdge)
    }

    /// The playhead moved: the board it is in is marked, with a hairline on its bar at the playhead.
    func show(playhead time: Double, current shot: Int?) {
        let moved = shot != current || (shot != nil && time != playhead)
        playhead = time
        current = shot
        if playing { takePlayed() }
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
        if now { takePlayed() } else if played != nil { hold() }
        for view in visible { view.playing = now && view.board.map { $0.model.number - 1 } == current }
    }

    /// A frame the window has drawn: while playing, the playhead's may just have come in.
    func frameDrawn() {
        if playing { takePlayed() }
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

    /// The wait before the board that played shows its board frame again, started afresh.
    private func hold() {
        holding?.invalidate()
        let timer = Timer(timeInterval: StoryboardPlay.hold, repeats: false) { [weak self] _ in self?.letGo() }
        RunLoop.main.add(timer, forMode: .common)
        holding = timer
    }

    /// The board that played shows its board frame again.
    private func letGo() {
        holding?.invalidate()
        holding = nil
        guard let name = played?.name else { return }
        played = nil
        for view in visible where view.board?.name == name { view.played = nil }
    }

    /// The pointer moved on a board or pressed it: a board holding the frame it played waits the whole hold again.
    private func touched(_ name: String) {
        if !playing, holding != nil, played?.name == name { hold() }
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
    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int { boards.count }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let cell = collectionView.makeItem(withIdentifier: Self.cellID, for: indexPath)
        guard let view = cell.view as? BoardView else { return cell }
        let board = boards[indexPath.item]
        view.show(board, frame: frameSize)
        view.selected = selected.contains(board.name)
        view.show(playhead: playhead, current: indexPath.item == current)
        view.playing = playing && indexPath.item == current
        view.played = played?.name == board.name ? played?.frame : nil
        view.onPlay = { [weak self] name in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
            self.onPlay(name)
        }
        view.onTouch = { [weak self] name in self?.touched(name) }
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
              let to = StoryboardGestures.place(moving: from, toGap: indexPath.item, count: boards.count) else { return false }
        onMove(name, to)
        return true
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> NSSize {
        let cell = row.cell
        return NSSize(width: cell, height: StoryboardGrid.boardHeight(cell: cell, frameWidth: frameSize.width, frameHeight: frameSize.height))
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
    /// Where a press on the head or the picture fell, from which a drag carries the board away.
    private var pressed: NSPoint?
    /// The gap between two words the pointer is over, where a click would cut.
    private var cut: NSRect? {
        didSet { needsDisplay = true }
    }
    /// The pointer across its picture, from 0 at the left to 1 at the right, or off it.
    var onScrub: (BoardView, Double?) -> Void = { _, _ in }
    /// Its pin set where a press or a drag on its bar left it; its pin taken out; its pin chosen or let go.
    var onPin: (String, Breakdown.Board) -> Void = { _, _ in }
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
    /// Whether its pin is chosen, which Delete takes out: drawn ringed in the selection's color.
    var pinChosen = false {
        didSet { if pinChosen != oldValue { needsDisplay = true } }
    }
    /// The pin as a drag on the bar has it, written when the drag ends; whether the drag has moved it.
    private var dragged: Breakdown.Board?
    private var draggedMoved = false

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
        // The play button plays the shot, or pauses it; off, it does nothing.
        if playRect.insetBy(dx: -2, dy: -2).contains(point) {
            if board.playable { onPlay(board.name) }
            return
        }
        // A press on the bar of a shot with a frame of its own sets its pin there, or takes up the pin it presses.
        if let x = barX(at: point), board.broken == nil, board.model.kind.drawn, board.frame != nil {
            onClick(board.name, 1)
            let bar = board.bar(width: barWidth)
            let onPin = bar.solid && bar.pin.map { abs($0 - x) <= StoryboardPin.snap } == true
            onChoosePin(onPin ? board.name : nil)
            dragged = StoryboardPin.board(atX: x, of: board.model, bar: bar)
            draggedMoved = !onPin
            if onPin, let given = pinGiven { dragged = given }
            needsDisplay = true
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
        guard dragged != nil else {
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
        let x = min(max(StoryboardGrid.barPlace(ofPoint: Double(point.x)), 0), board.bar(width: barWidth).length)
        let now = StoryboardPin.board(atX: x, of: board.model, bar: board.bar(width: barWidth))
        if now != dragged { draggedMoved = true }
        dragged = now
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        pressed = nil
        guard let board, let pin = dragged else { return }
        dragged = nil
        needsDisplay = true
        if draggedMoved {
            onChoosePin(board.name)
            onPin(board.name, pin)
        }
    }

    /// The pin as the board shows it, written back as the key it would be: a marker's name where it stands on one.
    private var pinGiven: Breakdown.Board? {
        guard let board, let own = board.model.ownTime, board.model.pin == .pinned else { return nil }
        if let marker = board.model.markers.first(where: { abs($0.time - own) < 1e-6 }) { return .marker(marker.name) }
        return nil
    }

    /// The pin's menu, on its bar: Remove Board Frame, where the board has a pin of its own.
    override func menu(for event: NSEvent) -> NSMenu? {
        guard let board, barX(at: convert(event.locationInWindow, from: nil)) != nil, board.model.pin == .pinned else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: "Remove Board Frame", action: #selector(removePin(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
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
        // Over the gap between two words, the cut a click would make is shown there.
        let gap = dragged == nil ? captionHit(point)?.gapRect : nil
        if gap != cut { cut = gap }
        let picture = pictureRect
        // While its shot plays, the picture is the play's and the pointer scrubs nothing.
        guard dragged == nil, !playing, let board, board.broken == nil, board.frame != nil, picture.contains(point), picture.width > 0 else {
            if scrub != nil { onScrub(self, nil) }
            return
        }
        onScrub(self, Double((point.x - picture.minX) / picture.width))
    }

    override func mouseExited(with event: NSEvent) {
        cut = nil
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
        let top = pictureRect.maxY + StoryboardGrid.inset + StoryboardGrid.bar + StoryboardGrid.inset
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

    /// The bar's width, and the place along it of a point on it, from its left end; nil off the bar.
    private var barWidth: Double { StoryboardGrid.barWidth(board: Double(bounds.width)) }

    private func barX(at point: NSPoint) -> Double? {
        guard let board else { return nil }
        let top = pictureRect.maxY + StoryboardGrid.inset
        let bar = board.bar(width: barWidth)
        let x = StoryboardGrid.barPlace(ofPoint: Double(point.x))
        guard point.y >= top, point.y <= top + StoryboardGrid.bar, x >= -StoryboardPin.snap, x <= bar.length + StoryboardPin.snap else { return nil }
        return min(max(x, 0), bar.length)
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
        dragged = nil
        toolTip = board.broken
        needsDisplay = true
    }

    override var isFlipped: Bool { true }

    private var pictureRect: NSRect {
        let h = StoryboardGrid.pictureHeight(cell: Double(bounds.width), frameWidth: frameSize.width, frameHeight: frameSize.height)
        return NSRect(x: 0, y: StoryboardGrid.head, width: bounds.width, height: h)
    }

    /// The play button, at the left of the length bar's row.
    private var playRect: NSRect {
        let top = pictureRect.maxY + StoryboardGrid.inset
        return NSRect(x: 0, y: top + (StoryboardGrid.bar - StoryboardGrid.play) / 2, width: StoryboardGrid.play, height: StoryboardGrid.play)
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
        // The board the playhead is in carries a dot before its head, as the Breakdown tab's row does.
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

        // The bar is the shot's own time, start to cut, whatever the other shots' lengths: the play button, then a
        // track the whole width, filled as far as the playhead while it is in the shot, a notch a marker, and one
        // dot, the board frame. It stands in from both sides so the dot is whole at either end.
        let barTop = picture.maxY + StoryboardGrid.inset
        let bar = board.bar(width: barWidth)
        let start = CGFloat(StoryboardGrid.point(ofBarPlace: 0))
        let mid = barTop + StoryboardGrid.bar / 2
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
        NSColor.tertiaryLabelColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: start, y: mid - 2, width: bar.track, height: 4), xRadius: 2, yRadius: 2).fill()
        // The playhead in the shot: the track filled from the shot's start as far as it has come.
        if current, board.model.length > 0 {
            let share = min(max((playhead - board.model.start) / board.model.length, 0), 1)
            if share > 0 {
                NSColor.controlAccentColor.setFill()
                NSBezierPath(roundedRect: NSRect(x: start, y: mid - 2, width: max(bar.length * share, 4), height: 4), xRadius: 2, yRadius: 2).fill()
            }
        }
        // A marker inside the shot, a notch across the track.
        NSColor.secondaryLabelColor.setFill()
        for tick in bar.ticks { NSRect(x: start + tick - 0.5, y: mid - 4, width: 1, height: 8).fill() }
        // The pointer scrubbing the picture, a hairline at the frame it shows.
        if let scrub, board.model.length > 0 {
            let share = min(max((scrub.time - board.model.start) / board.model.length, 0), 1)
            NSColor.labelColor.setFill()
            NSRect(x: start + bar.length * share - 0.5, y: mid - 6, width: 1, height: 12).fill()
        }
        // The board frame, one dot, on a shot Liven draws: solid where the shot's `board` pins it, open where Liven
        // chose it, and in the selection's color while it is chosen. Dragged, it stands where the drag has it, on a
        // marker's notch where it snapped to one.
        let pinX = dragged.flatMap { StoryboardPin.x(of: $0, on: board.model, bar: bar) } ?? bar.pin
        if let pin = pinX, board.model.kind.drawn {
            let r = StoryboardGrid.pinDot / 2
            let dot = NSRect(x: start + pin - r, y: mid - r, width: 2 * r, height: 2 * r)
            // A rim of the ground under it, so the dot reads apart from the track and its fill.
            (selected ? NSColor.windowBackgroundColor : NSColor.underPageBackgroundColor).setFill()
            NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
            let ink: NSColor = pinChosen ? .selectedContentBackgroundColor : .labelColor
            if bar.solid || dragged != nil {
                ink.setFill()
                NSBezierPath(ovalIn: dot).fill()
            } else {
                ink.setStroke()
                let ring = NSBezierPath(ovalIn: dot.insetBy(dx: 1, dy: 1))
                ring.lineWidth = 2
                ring.stroke()
            }
        }
        let length = NSAttributedString(string: board.length, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular), .foregroundColor: NSColor.secondaryLabelColor])
        let lengthSize = length.size()
        length.draw(at: NSPoint(x: bounds.width - side - lengthSize.width, y: mid - lengthSize.height / 2))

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
