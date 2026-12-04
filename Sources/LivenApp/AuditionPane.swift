// The Audition: the cast members put on audition, one row each, in the Stage's place between the Editor Header and
// the Score. It is the movie's fourth editor, offered for every movie (`WindowEditor.offered`), and is built as the
// Storyboard is: pictures drawn off the main thread and kept by what they are of, with a size slider at the pane's foot
// whose setting is kept. Every row is two halves, Before at the left, drawn from the bytes the member came on with,
// and Now at the right, drawn from its file as it stands; a member with no change shows its one picture across the
// row. Each half draws the same parts (`AuditionTakes.row`): the stage, the full form at the slider's size in the
// member's steady frame, then under it the strip of its poses, small. Under the halves, for a member that states its
// `height`, a Sizes disclosure, closed until opened and kept for every window (`AuditionKept`), folds the ladder at 240,
// 96, 48 and 24 px at their own size, each in the form a use that size would draw, Before over Now at each rung. A
// gesture's button plays it on the stage in both halves at once, and a pose's button goes to the pose from rest and
// back there; nothing else moves. A click on a pose in the strip holds it on the stage, in the same frame, and a click
// on it again or on the stage puts the stage back at rest; a play ends on what the stage held. The slider runs the
// stage from 240 to 720 pt, 480 to start (`AuditionKept.size`). A take the engine refuses keeps the last picture it drew, dimmed, with the
// message `liven check` prints under its half. A member of the External Cast carries the line that says its change
// reaches every movie that uses it. Each row has Keep and Discard, and the foot Keep All, Discard All, the size slider
// and the ground the pictures are drawn on, none of which writes a file. The selected row's member, where it wears a
// face, is offered to the Property Inspector's Face section (`looking`): the face set there is laid over every take and
// play of that row's halves, and is written to no file. The roster's files are watched, the library's among them, and
// a change draws Now again. The roster itself is the window's: it hands this pane what to show and
// carries out what its buttons ask.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class AuditionPane: NSView, NSMenuItemValidation {
    /// The room round the rows and between their parts.
    static let margin: CGFloat = 16, gap: CGFloat = 12
    /// The foot's height.
    static let footer: CGFloat = 30
    /// The height a pose in the strip is drawn at, or the stage's where that is smaller.
    static let strip: Double = 96
    /// Posted when a row's Sizes disclosure is opened or closed, so every window's rows follow it.
    static let sizesChanged = Notification.Name("AuditionSizesChanged")

    /// Keep or Discard pressed on a row, by the member's file.
    var onKeep: (URL) -> Void = { _ in }
    var onDiscard: (URL) -> Void = { _ in }
    var onKeepAll: () -> Void = {}
    var onDiscardAll: () -> Void = {}
    /// A row's menu: the member taken off, or its document opened.
    var onTakeOff: (URL) -> Void = { _ in }
    var onEdit: (Audition.Member) -> Void = { _ in }
    /// What files dragged over the pane do, the window's (`DropRouting.Surface.audition`).
    var fileDrop: UnderlingFileDrop?
    /// The selection, a face set on it, or the roster's files changed: what `looking` offers may be other.
    var onLookingChanged: () -> Void = {}

    /// The member selected, by its file's path: a click on its row puts it there, the arrows move it, and Delete takes
    /// it off.
    private(set) var selected: String? {
        didSet {
            for (id, row) in rows { row.isSelected = id == selected }
            if selected != oldValue { onLookingChanged() }
        }
    }

    private let scroll = NSScrollView()
    private let dropOutline = AuditionDropOutline()
    private let rowsView = Flipped()
    private let empty = NSTextField(wrappingLabelWithString: AuditionWords.empty)
    private let keepAll = NSButton(title: AuditionWords.keepAll, target: nil, action: nil)
    private let discardAll = NSButton(title: AuditionWords.discardAll, target: nil, action: nil)
    private let groundMenu = NSPopUpButton(frame: .zero, pullsDown: false)
    private let slider = NSSlider()

    private var audition: Audition?
    private var styles: URL?
    private var grounds: [AuditionTakes.Ground] = [.manner(night: false), .movie]
    private var ground: AuditionTakes.Ground = .manner(night: false)
    /// The stage's height in points, the slider's value, kept for every window.
    private var size = AuditionKept.size
    private var rows: [String: RowView] = [:]
    /// The pose each row's stage holds, clicked in its strip, by the member's file; a row absent is at rest.
    private var held: [String: String] = [:]
    private var watcher: PathWatcher?
    /// The face each member is shown wearing, by its file's path; a member not here wears its own resting face.
    private var wears: [String: FaceWear] = [:]
    /// The face each member's full form wears as last read, by what it was read from; nil for one that wears none.
    private var faces: [AuditionTakes.Key: FaceListing?] = [:]

    /// A picture as drawn, at its size in points.
    struct Picture {
        let image: NSImage
    }

    private var pictures: [AuditionTakes.Key: Picture] = [:]
    private var refusals: [AuditionTakes.Key: String] = [:]
    /// The last picture each take of each half drew, shown dimmed while the take is refused.
    private var lastGood: [String: Picture] = [:]
    /// Whether a turn is running. While one is, a take the engine refuses keeps its last picture as it was, with no
    /// message: a file the assistant is part way through writing is not yet anything to report. When the turn ends, a
    /// take still refused is dimmed and says why.
    var holding = false {
        didSet { if holding != oldValue { refresh() } }
    }
    private var drawing: Set<AuditionTakes.Key> = []
    /// Bumped when the ground or what is on changes, so a picture still being drawn for before lands nowhere.
    private var generation = 0
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.name = "com.kocienda.liven.audition"
        q.maxConcurrentOperationCount = 4
        q.qualityOfService = .userInitiated
        return q
    }()
    /// A gesture playing: the member's file and the frames of each half's full form, shown together.
    private var playing: (file: String, frames: [Half: [NSImage]], index: Int, timer: Timer)?

    /// One half of a row.
    enum Half: Int {
        case before, now, both
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.documentView = rowsView
        empty.font = Pane.label
        empty.textColor = .secondaryLabelColor
        empty.alignment = .center
        keepAll.target = self
        keepAll.action = #selector(pressedKeepAll)
        discardAll.target = self
        discardAll.action = #selector(pressedDiscardAll)
        groundMenu.target = self
        groundMenu.action = #selector(choseGround)
        groundMenu.toolTip = "The ground the members are drawn on"
        groundMenu.setAccessibilityLabel("Ground")
        slider.minValue = AuditionKept.sizes.lowerBound
        slider.maxValue = AuditionKept.sizes.upperBound
        slider.doubleValue = size
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(resized(_:))
        slider.controlSize = .small
        slider.toolTip = "The size of the stage"
        slider.setAccessibilityLabel("Picture Size")
        for control in [keepAll, discardAll, groundMenu] as [NSControl] {
            control.controlSize = .small
            control.font = Pane.caption
        }
        let rule = NSBox()
        rule.boxType = .separator
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let foot = NSStackView(views: [keepAll, discardAll, spacer, groundMenu, glyph(10), slider, glyph(15)])
        foot.spacing = 8
        foot.edgeInsets = NSEdgeInsets(top: 0, left: Self.margin, bottom: 0, right: Self.margin)
        for v in [scroll, empty, rule, foot, dropOutline] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: rule.topAnchor),
            dropOutline.topAnchor.constraint(equalTo: scroll.topAnchor),
            dropOutline.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            dropOutline.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            dropOutline.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            empty.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            empty.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
            empty.widthAnchor.constraint(lessThanOrEqualToConstant: 380),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: foot.topAnchor),
            foot.leadingAnchor.constraint(equalTo: leadingAnchor),
            foot.trailingAnchor.constraint(equalTo: trailingAnchor),
            foot.bottomAnchor.constraint(equalTo: bottomAnchor),
            foot.heightAnchor.constraint(equalToConstant: Self.footer),
            slider.widthAnchor.constraint(equalToConstant: 110),
        ])
        registerForDraggedTypes([.fileURL])
        NotificationCenter.default.addObserver(self, selector: #selector(sizesChanged), name: Self.sizesChanged, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func glyph(_ points: CGFloat) -> NSImageView {
        let view = NSImageView(image: NSImage(systemSymbolName: "person.fill", accessibilityDescription: nil) ?? NSImage())
        view.symbolConfiguration = .init(pointSize: points, weight: .regular)
        view.contentTintColor = .secondaryLabelColor
        return view
    }

    override var acceptsFirstResponder: Bool { true }

    // MARK: a drop

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { over(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { over(sender) }
    override func draggingExited(_ sender: NSDraggingInfo?) { left() }
    override func draggingEnded(_ sender: NSDraggingInfo) { left() }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dropOutline.isHidden = true
        return fileDrop?.drop(sender) ?? false
    }

    private func over(_ sender: NSDraggingInfo) -> NSDragOperation {
        let operation = fileDrop?.over(sender) ?? []
        dropOutline.isHidden = operation.isEmpty
        return operation
    }

    private func left() {
        dropOutline.isHidden = true
        fileDrop?.exited()
    }

    // MARK: the selection

    /// The row of the member edited in `file` selected and scrolled to, with the keys.
    func reveal(_ file: URL) {
        let id = file.standardizedFileURL.path
        guard let row = rows[id] else { return }
        selected = id
        rowsView.scrollToVisible(row.frame.insetBy(dx: 0, dy: -Self.margin))
        window?.makeFirstResponder(self)
    }

    private func select(_ file: URL) {
        selected = file.standardizedFileURL.path
        window?.makeFirstResponder(self)
    }

    private var selectedMember: Audition.Member? {
        guard let selected else { return nil }
        return audition?.members.first { $0.file.standardizedFileURL.path == selected }
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 51, 117: deleteSelection(nil)
        case 125, 126: step(event.keyCode == 125 ? 1 : -1)
        default: super.keyDown(with: event)
        }
    }

    /// Delete, the key or Edit ▸ Delete, while the pane has the keys: the selected member taken off, asked Keep or
    /// Discard first where it has changed.
    @objc func deleteSelection(_ sender: Any?) {
        guard let member = selectedMember else { return NSSound.beep() }
        onTakeOff(member.file)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action == #selector(deleteSelection(_:)) ? selectedMember != nil : true
    }

    /// The selection moved a row down or up, from the first or last row where there is none.
    private func step(_ by: Int) {
        guard let members = audition?.members, !members.isEmpty else { return }
        let at = members.firstIndex { $0.file.standardizedFileURL.path == selected }
        let next = at.map { min(max($0 + by, 0), members.count - 1) } ?? (by > 0 ? 0 : members.count - 1)
        reveal(members[next].file)
    }

    // MARK: what is shown

    /// The roster to show, for the movie at its `scene`, with the window's styles folder.
    func show(_ audition: Audition, styles: URL?) {
        let movedOn = self.audition?.scene != audition.scene || self.styles != styles
        self.audition = audition
        self.styles = styles
        if movedOn {
            grounds = AuditionTakes.grounds(of: audition.scene, styles: styles)
            if !grounds.contains(ground) { ground = grounds.first ?? .movie }
            groundMenu.removeAllItems()
            groundMenu.addItems(withTitles: grounds.map(\.title))
        }
        groundMenu.selectItem(at: grounds.firstIndex(of: ground) ?? 0)
        let files = audition.members.map(\.file)
        if let watcher { watcher.watch(files) } else {
            watcher = PathWatcher(files) { [weak self] in
                self?.refresh()
                self?.onLookingChanged()
            }
        }
        refresh()
        onLookingChanged()
    }

    /// Draws every row again from the roster and the files as they stand, asking for each picture not yet drawn.
    func refresh() {
        guard let audition else { return }
        empty.isHidden = !audition.members.isEmpty
        keepAll.isEnabled = !audition.changed.isEmpty
        discardAll.isEnabled = !audition.changed.isEmpty
        var kept: [String: RowView] = [:]
        for member in audition.members {
            let id = member.file.standardizedFileURL.path
            let row = rows[id] ?? makeRow()
            kept[id] = row
            row.show(member, halves: halves(of: member), sizesOpen: AuditionKept.sizesOpen, picture: { [weak self] half, take, text, staged in
                self?.picture(of: member, half: half, take: take, text: text, staged: staged) ?? .waiting
            })
            if row.superview == nil { rowsView.addSubview(row) }
        }
        for (id, row) in rows where kept[id] == nil { row.removeFromSuperview() }
        rows = kept
        wears = wears.filter { kept[$0.key] != nil }
        held = held.filter { kept[$0.key] != nil }
        if let selected, kept[selected] == nil { self.selected = nil }
        for (id, row) in rows { row.isSelected = id == selected }
        layoutRows()
    }

    /// The halves a member's row draws, with the text each is drawn from, the takes they share and what the stage holds.
    private func halves(of member: Audition.Member) -> RowView.Halves {
        let now = member.now
        let row = AuditionTakes.row(before: member.before, now: now)
        let halves: [(Half, String?)] = member.changed ? [(.before, member.before), (.now, now)] : [(.both, now)]
        return RowView.Halves(halves: halves, parts: row.parts, played: row.played,
                              stageTake: row.parts.stage(holding: held[member.file.standardizedFileURL.path]),
                              stage: CGFloat(height(of: .full)), strip: CGFloat(height(of: .pose(""))))
    }

    /// What a tile shows: the picture, the last one with the refusal, or nothing yet while it is drawn.
    enum Shown {
        case picture(Picture)
        case refused(Picture?, String)
        case waiting
    }

    /// The height in points a take is drawn at: the stage at the slider's size, a pose of the strip small, and a rung
    /// of the ladder at its own.
    private func height(of take: AuditionTakes.Take) -> Double {
        switch take {
        case .full: return size
        case .height(let h): return h
        case .pose: return min(Self.strip, size)
        }
    }

    private var backing: Double { Double(window?.backingScaleFactor ?? 2) }

    /// What a tile's last good picture is kept by: the stage's one place, whatever it shows, so a pose clicked onto it
    /// shows what it held until the pose is drawn; each other take its own.
    private func tileID(_ member: Audition.Member, _ half: Half, _ take: AuditionTakes.Take?) -> String {
        "\(member.file.standardizedFileURL.path)|\(half.rawValue)|\(take.map { "\($0)" } ?? "stage")"
    }

    /// A take's picture: on the stage (`staged`) at the slider's size in the member's steady frame, and elsewhere at
    /// the take's own size, fitted.
    private func picture(of member: Audition.Member, half: Half, take: AuditionTakes.Take, text: String, staged: Bool = false) -> Shown {
        let points = staged ? size : height(of: take)
        let frame: AuditionTakes.Frame? = staged ? .steady : nil
        let key = AuditionTakes.Key(file: member.file, text: text, ground: ground, wear: wear(of: member), take: take, frame: frame,
                                    pixels: Int(points * backing))
        let id = tileID(member, half, staged ? nil : take)
        if let picture = pictures[key] {
            lastGood[id] = picture
            return .picture(picture)
        }
        // The last picture this take drew: its own half's, or the other's where the row has just split in two or
        // closed up again, so a half that has drawn nothing yet starts from the member as it stood.
        let last = ([half, .both, .now, .before] as [Half]).lazy.compactMap { self.lastGood[self.tileID(member, $0, staged ? nil : take)] }.first
        if let refusal = refusals[key] {
            if holding { return last.map { .picture($0) } ?? .waiting }
            return .refused(last, refusal)
        }
        draw(key, take: take, text: text, file: member.file, points: points, frame: frame)
        return last.map { .picture($0) } ?? .waiting
    }

    /// A take drawn off the main thread, kept by its key; the rows are shown again when it lands.
    private func draw(_ key: AuditionTakes.Key, take: AuditionTakes.Take, text: String, file: URL, points: Double, frame: AuditionTakes.Frame?) {
        guard let scene = audition?.scene, !drawing.contains(key) else { return }
        drawing.insert(key)
        let (ground, styles, generation, scale) = (self.ground, self.styles, self.generation, backing)
        queue.addOperation { [weak self] in
            let result: Result<NSImage, LoadFailure> = autoreleasepool {
                AuditionTakes.draw(take, text: text, file: file, on: ground, scene: scene, styles: styles, wear: key.wear, frame: frame).flatMap { loaded in
                    Self.image(of: loaded.drawing, at: 0, points: points, take: take, scale: scale)
                }
            }
            DispatchQueue.main.async {
                guard let self, self.generation == generation else { return }
                self.drawing.remove(key)
                switch result {
                case .success(let image): self.pictures[key] = Picture(image: image)
                case .failure(let failure): self.refusals[key] = failure.description
                }
                self.refresh()
            }
        }
    }

    /// The drawing's frame at `t` as an image `points` tall: a rung of the ladder at the drawing's own size.
    private static func image(of drawing: Drawing, at t: Double, points: Double, take: AuditionTakes.Take, scale: Double)
        -> Result<NSImage, LoadFailure> {
        let height = max(drawing.env.height, 1)
        let shown: Double
        if case .height = take { shown = height } else { shown = points }
        let factor = shown / height
        do {
            let image = try drawing.image(at: t, scale: factor * scale, ground: true)
            return .success(NSImage(cgImage: image, size: NSSize(width: drawing.env.width * factor, height: shown)))
        } catch {
            return .failure(LoadFailure("\(error)"))
        }
    }

    // MARK: layout

    private func makeRow() -> RowView {
        let row = RowView()
        row.onKeep = { [weak self] file in self?.onKeep(file) }
        row.onDiscard = { [weak self] file in self?.onDiscard(file) }
        row.onTakeOff = { [weak self] file in self?.onTakeOff(file) }
        row.onEdit = { [weak self] member in self?.onEdit(member) }
        row.onSelect = { [weak self] file in self?.select(file) }
        row.onPlay = { [weak self] member, played in self?.play(played, of: member) }
        row.onHold = { [weak self] member, pose in self?.hold(pose, on: member) }
        row.onSizes = { open in
            AuditionKept.sizesOpen = open
            NotificationCenter.default.post(name: AuditionPane.sizesChanged, object: nil)
        }
        return row
    }

    @objc private func sizesChanged() { refresh() }

    /// A click on a pose in a row's strip, or on its stage (`pose` nil): the pose held on the stage, or rest again.
    private func hold(_ pose: String?, on member: Audition.Member) {
        let id = member.file.standardizedFileURL.path
        held[id] = AuditionTakes.Parts.held(held[id], clicked: pose)
        refresh()
    }

    override func layout() {
        super.layout()
        layoutRows()
    }

    private func layoutRows() {
        guard let audition else { return }
        let width = scroll.contentSize.width
        var y = Self.margin
        for member in audition.members {
            guard let row = rows[member.file.standardizedFileURL.path] else { continue }
            let height = row.layout(width: width - 2 * Self.margin)
            row.frame = NSRect(x: Self.margin, y: y, width: width - 2 * Self.margin, height: height)
            y += height + Self.gap
        }
        rowsView.frame = NSRect(x: 0, y: 0, width: width, height: max(y, scroll.contentSize.height))
    }

    // MARK: the foot

    @objc private func pressedKeepAll() { onKeepAll() }
    @objc private func pressedDiscardAll() { onDiscardAll() }

    @objc private func choseGround() {
        let chosen = grounds[max(groundMenu.indexOfSelectedItem, 0)]
        guard chosen != ground else { return }
        ground = chosen
        generation += 1
        drawing.removeAll()
        lastGood.removeAll()
        refresh()
        // The movie's look offers its own expressions, and a manner's does not.
        onLookingChanged()
    }

    /// The slider moved: the rows take the size at once, showing the pictures they have, and the pictures are drawn
    /// again at it once the slider is let go.
    @objc private func resized(_ sender: NSSlider) {
        size = sender.doubleValue.rounded()
        AuditionKept.size = size
        if NSApp.currentEvent?.type == .leftMouseUp || NSApp.currentEvent?.type == .keyDown {
            generation += 1
            drawing.removeAll()
        }
        refresh()
    }

    // MARK: a gesture played

    /// A gesture, or a pose gone to and back, played on each half's stage at once, in the member's steady frame: its
    /// frames drawn off the main thread, then shown together at the movie's rate, each stage back on what it held,
    /// rest or the pose clicked, when it ends.
    private func play(_ played: AuditionTakes.Played, of member: Audition.Member) {
        guard let scene = audition?.scene else { return }
        playing?.timer.invalidate()
        playing = nil
        let halves = halves(of: member).halves
        let (ground, styles, points, scale, wear) = (self.ground, self.styles, size, backing, wear(of: member))
        let file = member.file
        let (gesture, visit): (String?, String?)
        switch played {
        case .gesture(let name): (gesture, visit) = (name, nil)
        case .pose(let name): (gesture, visit) = (nil, name)
        }
        queue.addOperation { [weak self] in
            var frames: [Half: [NSImage]] = [:]
            var fps = 30.0
            for (half, text) in halves {
                guard let text, case .success(let loaded) = AuditionTakes.draw(.full, text: text, file: file, on: ground, scene: scene,
                                                                                styles: styles, play: gesture, visit: visit, wear: wear) else { continue }
                let drawing = loaded.drawing
                fps = drawing.env.fps
                let count = min(drawing.frames, 240)
                frames[half] = (0..<count).compactMap { f in
                    autoreleasepool { try? Self.image(of: drawing, at: Double(f) / fps, points: points, take: .full, scale: scale).get() }
                }
            }
            DispatchQueue.main.async { self?.started(frames, file: file, fps: fps) }
        }
    }

    private func started(_ frames: [Half: [NSImage]], file: URL, fps: Double) {
        let id = file.standardizedFileURL.path
        guard let row = rows[id], let length = frames.values.map(\.count).max(), length > 0 else { return }
        let timer = Timer(timeInterval: 1 / max(fps, 1), repeats: true) { [weak self] _ in self?.step() }
        RunLoop.main.add(timer, forMode: .common)
        playing = (id, frames, 0, timer)
        row.showPlaying(frames.mapValues { $0.first })
    }

    private func step() {
        guard var playing, let row = rows[playing.file] else { return stopPlaying() }
        playing.index += 1
        guard playing.index < (playing.frames.values.map(\.count).max() ?? 0) else { return stopPlaying() }
        self.playing = playing
        row.showPlaying(playing.frames.mapValues { $0.indices.contains(playing.index) ? $0[playing.index] : $0.last })
    }

    private func stopPlaying() {
        playing?.timer.invalidate()
        if let id = playing?.file { rows[id]?.showPlaying([:]) }
        playing = nil
        refresh()
    }

    // MARK: the face it is shown wearing

    private func wear(of member: Audition.Member) -> FaceWear { wears[member.file.standardizedFileURL.path] ?? FaceWear() }

    /// The face `member`'s full form wears as drawn now, with what is set laid over it: from Now, or from Before for
    /// a member whose file is gone. Nil for one that wears none.
    private func face(of member: Audition.Member) -> FaceListing? {
        guard let scene = audition?.scene, let text = member.now ?? member.before else { return nil }
        let wear = wear(of: member)
        let key = AuditionTakes.Key(file: member.file, text: text, ground: ground, wear: wear, take: .full, pixels: 0)
        if let read = faces[key] { return read }
        if faces.count > 32 { faces.removeAll() }
        let read = AuditionTakes.face(text: text, file: member.file, on: ground, scene: scene, styles: styles, wear: wear)
        faces[key] = read
        return read
    }

    /// The selected row's member for the Face section, where it wears a face: what the section reads and what it sets,
    /// laid over every take of the row.
    var looking: FaceLooking? {
        guard let member = selectedMember, let face = face(of: member) else { return nil }
        let id = member.file.standardizedFileURL.path
        let current = { [weak self] in self?.audition?.members.first { $0.file.standardizedFileURL.path == id } }
        return FaceLooking(signature: Facing.signature(id, face), title: member.name,
                           face: { [weak self] in current().flatMap { self?.face(of: $0) } },
                           wear: { [weak self] in self?.wears[id] ?? FaceWear() },
                           show: { [weak self] wear in
                               guard let self, (self.wears[id] ?? FaceWear()) != wear else { return }
                               self.wears[id] = wear.isRest ? nil : wear
                               self.refresh()
                               self.onLookingChanged()
                           })
    }

    // MARK: the picture a prompt carries

    /// The pane's rows as one picture, the first `limit` of them, for a prompt sent while the Audition is up.
    func picture(rowsUpTo limit: Int) -> NSImage? {
        guard let audition, !audition.members.isEmpty else { return nil }
        let shown = audition.members.prefix(limit).compactMap { rows[$0.file.standardizedFileURL.path] }
        guard let last = shown.last else { return nil }
        let bounds = NSRect(x: 0, y: 0, width: rowsView.bounds.width, height: last.frame.maxY + Self.margin)
        guard let rep = rowsView.bitmapImageRepForCachingDisplay(in: bounds) else { return nil }
        rowsView.cacheDisplay(in: bounds, to: rep)
        let image = NSImage(size: bounds.size)
        image.addRepresentation(rep)
        return image
    }

    /// The rows' document view, flipped so they run down from the top.
    private final class Flipped: NSView {
        override var isFlipped: Bool { true }
    }
}

/// One member's row: its head, then its halves side by side, or its one half across the row where nothing has
/// changed, each its stage over its strip of poses; then, for a member with a ladder, the Sizes disclosure and, open,
/// the ladder of both halves together. Laid out by hand at the width it is given.
final class AuditionRowView: NSView {
    struct Halves {
        let halves: [(AuditionPane.Half, String?)]
        let parts: AuditionTakes.Parts
        let played: [AuditionTakes.Played]
        /// What the stage shows still: the full form, or the pose clicked in the strip, held.
        let stageTake: AuditionTakes.Take
        /// The heights in points the stage and the strip's poses are drawn at, which a tile with no picture yet holds
        /// its place at.
        let stage: CGFloat, strip: CGFloat
    }

    var onKeep: (URL) -> Void = { _ in }
    var onDiscard: (URL) -> Void = { _ in }
    var onTakeOff: (URL) -> Void = { _ in }
    var onEdit: (Audition.Member) -> Void = { _ in }
    var onPlay: (Audition.Member, AuditionTakes.Played) -> Void = { _, _ in }
    /// A click on a pose in the strip, its name, or on the stage, nil.
    var onHold: (Audition.Member, String?) -> Void = { _, _ in }
    /// A click anywhere on the row: it is selected.
    var onSelect: (URL) -> Void = { _ in }
    /// The Sizes disclosure pressed: open or closed, for every row.
    var onSizes: (Bool) -> Void = { _ in }

    /// Whether the row is the pane's selection, outlined in the accent.
    var isSelected = false {
        didSet { if isSelected != oldValue { needsDisplay = true } }
    }

    private let close = NSButton()
    private let name = NSTextField(labelWithString: "")
    private let part = NSTextField(labelWithString: "")
    private let reach = NSTextField(labelWithString: "")
    private let keep = NSButton(title: AuditionWords.keep, target: nil, action: nil)
    private let discard = NSButton(title: AuditionWords.discard, target: nil, action: nil)
    private var gestureButtons: [NSButton] = []
    private var played: [AuditionTakes.Played] = []
    private var halfViews: [HalfView] = []
    private let sizes = NSButton()
    private let sizesLabel = NSButton(title: AuditionWords.sizes, target: nil, action: nil)
    private let ladder = AuditionLadderView()
    private var member: Audition.Member?

    private static let headHeight: CGFloat = 24, reachHeight: CGFloat = 16

    override init(frame: NSRect) {
        super.init(frame: frame)
        name.font = Pane.title
        part.font = Pane.caption
        part.textColor = .secondaryLabelColor
        reach.font = Pane.caption
        reach.textColor = .systemOrange
        reach.lineBreakMode = .byTruncatingTail
        keep.target = self
        keep.action = #selector(pressedKeep)
        discard.target = self
        discard.action = #selector(pressedDiscard)
        for button in [keep, discard] {
            button.controlSize = .small
            button.font = Pane.caption
            button.bezelStyle = .push
        }
        close.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: AuditionWords.takeOff)
        close.imagePosition = .imageOnly
        close.isBordered = false
        close.contentTintColor = .tertiaryLabelColor
        close.symbolConfiguration = .init(pointSize: 13, weight: .regular)
        close.target = self
        close.action = #selector(takeOff)
        close.setAccessibilityLabel(AuditionWords.takeOff)
        sizes.bezelStyle = .disclosure
        sizes.setButtonType(.pushOnPushOff)
        sizes.title = ""
        sizes.target = self
        sizes.action = #selector(toggledSizes(_:))
        sizes.toolTip = AuditionWords.sizesTip
        sizes.setAccessibilityLabel(AuditionWords.sizes)
        sizesLabel.isBordered = false
        sizesLabel.font = .systemFont(ofSize: Pane.captionSize, weight: .medium)
        sizesLabel.contentTintColor = .secondaryLabelColor
        sizesLabel.target = self
        sizesLabel.action = #selector(toggledSizes(_:))
        sizesLabel.toolTip = AuditionWords.sizesTip
        for v in [close, name, part, reach, keep, discard, sizes, sizesLabel, ladder] as [NSView] { addSubview(v) }
        wantsLayer = true
        let click = NSClickGestureRecognizer(target: self, action: #selector(clicked(_:)))
        click.delaysPrimaryMouseButtonEvents = false
        addGestureRecognizer(click)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = 8
        layer?.borderWidth = isSelected ? 2 : 1
        layer?.borderColor = (isSelected ? NSColor.controlAccentColor : NSColor.separatorColor).cgColor
        layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.4).cgColor
    }

    override var wantsUpdateLayer: Bool { true }

    /// Shows the member; `picture` answers a take of a half, on the stage (its last argument true) or elsewhere.
    func show(_ member: Audition.Member, halves: Halves, sizesOpen: Bool,
              picture: (AuditionPane.Half, AuditionTakes.Take, String, Bool) -> AuditionPane.Shown) {
        self.member = member
        name.stringValue = member.name
        close.toolTip = AuditionWords.takeOffTip(member.name)
        part.stringValue = member.part.title
        reach.stringValue = member.reach ?? ""
        reach.isHidden = member.reach == nil
        keep.isEnabled = member.changed
        discard.isEnabled = member.changed
        keep.toolTip = "Make what \(member.name) draws now its Before"
        discard.toolTip = member.before == nil ? "Remove \(member.name), made new on audition" : "Put \(member.name)'s file back as it came on"
        if played != halves.played {
            played = halves.played
            gestureButtons.forEach { $0.removeFromSuperview() }
            gestureButtons = halves.played.enumerated().map { index, played in
                let button = NSButton(title: played.title, target: self, action: #selector(pressedGesture(_:)))
                button.tag = index
                button.controlSize = .small
                button.font = Pane.caption
                button.bezelStyle = .push
                if case .pose = played {
                    button.image = NSImage(systemSymbolName: "figure.stand", accessibilityDescription: "Go to pose")
                } else {
                    button.image = NSImage(systemSymbolName: "play.fill", accessibilityDescription: "Play")
                }
                button.imagePosition = .imageLeading
                button.toolTip = played.help
                addSubview(button)
                return button
            }
        }
        while halfViews.count < halves.halves.count {
            let view = HalfView()
            addSubview(view)
            halfViews.append(view)
        }
        while halfViews.count > halves.halves.count { halfViews.removeLast().removeFromSuperview() }
        for (view, (half, text)) in zip(halfViews, halves.halves) {
            view.show(half: half, changed: member.changed, stage: text == nil ? nil : halves.stageTake, strip: text == nil ? [] : halves.parts.strip,
                      heights: (halves.stage, halves.strip), nothing: text == nil ? AuditionWords.nothing(before: half == .before) : nil) { take, staged in
                picture(half, take, text ?? "", staged)
            }
        }
        // The ladder, folded under Sizes: its pictures are asked for only while it is open.
        let hasLadder = !halves.parts.ladder.isEmpty
        sizes.isHidden = !hasLadder
        sizesLabel.isHidden = !hasLadder
        sizes.state = sizesOpen ? .on : .off
        ladder.isHidden = !(hasLadder && sizesOpen)
        if !ladder.isHidden {
            ladder.show(rungs: halves.parts.ladder, halves: halves.halves.map(\.0), changed: member.changed) { half, take in
                guard let text = halves.halves.first(where: { $0.0 == half })?.1 else { return nil }
                return picture(half, take, text, false)
            }
        }
    }

    /// The frames a gesture shows in each half's full form, or none to put the halves' still pictures back.
    func showPlaying(_ frames: [AuditionPane.Half: NSImage?]) {
        for view in halfViews { view.showPlaying(frames[view.half] ?? nil) }
    }

    /// Lays the row out at `width` and answers its height.
    func layout(width: CGFloat) -> CGFloat {
        let inset: CGFloat = 10
        var x = width - inset
        for button in [discard, keep] {
            button.sizeToFit()
            x -= button.frame.width
            button.frame.origin = NSPoint(x: x, y: inset - 2)
            x -= 6
        }
        close.sizeToFit()
        close.frame.origin = NSPoint(x: inset, y: inset + 1)
        name.sizeToFit()
        name.frame.origin = NSPoint(x: close.frame.maxX + 6, y: inset)
        part.sizeToFit()
        part.frame.origin = NSPoint(x: name.frame.maxX + 8, y: inset + 2)
        var y = inset + Self.headHeight
        // The buttons that play stand beside the name where they fit, and on a line of their own under it where they
        // would run over it.
        gestureButtons.forEach { $0.sizeToFit() }
        let playing = gestureButtons.map(\.frame.width).reduce(0, +) + 4 * CGFloat(max(gestureButtons.count - 1, 0))
        if x - playing >= part.frame.maxX + 12 {
            for button in gestureButtons.reversed() {
                x -= button.frame.width
                button.frame.origin = NSPoint(x: x, y: inset - 2)
                x -= 4
            }
        } else {
            var left = name.frame.minX
            for button in gestureButtons {
                if left > name.frame.minX, left + button.frame.width > width - inset {
                    left = name.frame.minX
                    y += button.frame.height + 4
                }
                button.frame.origin = NSPoint(x: left, y: y - 4)
                left += button.frame.width + 4
            }
            y += (gestureButtons.first?.frame.height ?? 0) + 4
        }
        if !reach.isHidden {
            reach.frame = NSRect(x: inset, y: y - 4, width: width - 2 * inset, height: Self.reachHeight)
            y += Self.reachHeight
        }
        let columns = CGFloat(max(halfViews.count, 1))
        let column = (width - 2 * inset - (columns - 1) * AuditionPane.gap) / columns
        var tallest: CGFloat = 0
        for (i, view) in halfViews.enumerated() {
            let height = view.layout(width: column)
            view.frame = NSRect(x: inset + CGFloat(i) * (column + AuditionPane.gap), y: y, width: column, height: height)
            tallest = max(tallest, height)
        }
        y += tallest
        if !sizes.isHidden {
            sizes.sizeToFit()
            sizesLabel.sizeToFit()
            y += 8
            sizes.frame.origin = NSPoint(x: inset - 4, y: y)
            sizesLabel.frame.origin = NSPoint(x: sizes.frame.maxX, y: y + (sizes.frame.height - sizesLabel.frame.height) / 2)
            y += max(sizes.frame.height, sizesLabel.frame.height)
            if !ladder.isHidden {
                let height = ladder.layout(width: width - 2 * inset)
                ladder.frame = NSRect(x: inset, y: y + 6, width: width - 2 * inset, height: height)
                y += 6 + height
            }
        }
        return y + inset
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        if let member { onSelect(member.file) }
        menu.addItem(withTitle: AuditionWords.takeOff, action: #selector(takeOff), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Edit Cast Member", action: #selector(edit), keyEquivalent: "").target = self
        return menu
    }

    @objc private func pressedKeep() { if let member { onKeep(member.file) } }
    @objc private func pressedDiscard() { if let member { onDiscard(member.file) } }
    @objc private func takeOff() { if let member { onTakeOff(member.file) } }
    @objc private func edit() { if let member { onEdit(member) } }
    /// A click selects the row, and on a pose in a strip holds it on the stage, or on the stage puts it back at rest.
    @objc private func clicked(_ recognizer: NSClickGestureRecognizer) {
        guard let member else { return }
        onSelect(member.file)
        for view in halfViews {
            if let hit = view.hit(recognizer.location(in: view)) { return onHold(member, hit) }
        }
    }
    @objc private func toggledSizes(_ sender: NSButton) {
        if sender === sizesLabel { sizes.state = sizes.state == .on ? .off : .on }
        onSizes(sizes.state == .on)
    }
    @objc private func pressedGesture(_ sender: NSButton) {
        if let member, played.indices.contains(sender.tag) { onPlay(member, played[sender.tag]) }
    }
}

extension AuditionPane {
    typealias RowView = AuditionRowView
}

/// The pane while files it would take are dragged over it: an outline round the rows and the words "Drop to audition".
/// It takes no event and no drag, so the pane under it gets them.
final class AuditionDropOutline: NSView {
    private let label = NSTextField(labelWithString: AuditionWords.dropToAudition)

    override init(frame: NSRect) {
        super.init(frame: frame)
        isHidden = true
        wantsLayer = true
        label.font = .systemFont(ofSize: 20, weight: .semibold)
        label.textColor = .controlAccentColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = 10
        layer?.borderWidth = 3
        layer?.borderColor = NSColor.controlAccentColor.cgColor
        layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.08).cgColor
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// One picture of a row, a take with its caption: what it shows, refused or waiting, at the size it was drawn.
final class AuditionTile {
    var take: AuditionTakes.Take
    let picture = NSImageView()
    let label = NSTextField(labelWithString: "")
    var size: NSSize = .zero

    init(take: AuditionTakes.Take) {
        self.take = take
        picture.imageScaling = .scaleProportionallyUpOrDown
        label.font = Pane.caption
        label.textColor = .secondaryLabelColor
        label.alignment = .center
        label.stringValue = take.title
    }

    func add(to view: NSView) { view.addSubview(picture); view.addSubview(label) }
    func remove() { picture.removeFromSuperview(); label.removeFromSuperview() }

    /// Marks the tile as the pose the stage holds: outlined and captioned in the accent.
    func mark(_ on: Bool) {
        picture.wantsLayer = true
        picture.layer?.cornerRadius = 4
        picture.layer?.borderWidth = on ? 2 : 0
        picture.layer?.borderColor = NSColor.controlAccentColor.cgColor
        label.textColor = on ? .controlAccentColor : .secondaryLabelColor
    }

    /// Shows what the pane has of the take, a square `placeholder` points tall holding its place until it has a
    /// picture; answers the refusal where the engine refused it.
    func apply(_ shown: AuditionPane.Shown, placeholder: CGFloat) -> String? {
        switch shown {
        case .picture(let drawn):
            picture.image = drawn.image
            picture.alphaValue = 1
            picture.toolTip = nil
            size = drawn.image.size
            return nil
        case .refused(let last, let why):
            picture.image = last?.image
            picture.alphaValue = 0.35
            picture.toolTip = why
            if let last { size = last.image.size } else if size == .zero { size = NSSize(width: placeholder, height: placeholder) }
            return why
        case .waiting:
            picture.image = nil
            if size == .zero { size = NSSize(width: placeholder, height: placeholder) }
            return nil
        }
    }
}

/// One half of a row: its caption, its stage, the full form large, under it its strip of poses, small, flowed left
/// to right with their captions, and under them the first refusal the engine gave, or the line said where the half
/// has nothing to draw.
final class AuditionHalfView: NSView {
    private(set) var half: AuditionPane.Half = .both
    private let caption = NSTextField(labelWithString: "")
    private let message = NSTextField(wrappingLabelWithString: "")
    private var stage: AuditionTile?
    private var strip: [AuditionTile] = []
    private var playingImage: NSImage?
    private var heights: (stage: CGFloat, strip: CGFloat) = (180, 96)
    /// The pose held on the stage, whose tile in the strip is marked.
    private var held: String?

    override init(frame: NSRect) {
        super.init(frame: frame)
        caption.font = .systemFont(ofSize: Pane.captionSize, weight: .medium)
        caption.textColor = .secondaryLabelColor
        message.font = .monospacedSystemFont(ofSize: Pane.captionSize, weight: .regular)
        message.textColor = .systemOrange
        message.maximumNumberOfLines = 3
        message.lineBreakMode = .byTruncatingTail
        addSubview(caption)
        addSubview(message)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    func show(half: AuditionPane.Half, changed: Bool, stage: AuditionTakes.Take?, strip: [AuditionTakes.Take],
              heights: (stage: CGFloat, strip: CGFloat), nothing: String?, picture: (AuditionTakes.Take, Bool) -> AuditionPane.Shown) {
        self.half = half
        caption.stringValue = AuditionWords.half(before: half == .before, changed: changed)
        if heights != self.heights {
            self.heights = heights
            // A tile still waiting holds its place at the new size.
            for tile in [self.stage].compactMap({ $0 }) + self.strip where tile.picture.image == nil { tile.size = .zero }
        }
        // The stage keeps its tile whatever it shows, so a pose clicked onto it replaces the picture in place.
        if (self.stage == nil) != (stage == nil) {
            self.stage?.remove()
            self.stage = stage.map(AuditionTile.init)
            self.stage?.add(to: self)
            self.stage?.label.isHidden = true
        }
        if let stage { self.stage?.take = stage }
        if case .pose(let name) = stage { held = name } else { held = nil }
        if self.strip.map(\.take) != strip {
            self.strip.forEach { $0.remove() }
            self.strip = strip.map(AuditionTile.init)
            self.strip.forEach { $0.add(to: self) }
        }
        var refusal = nothing
        if let tile = self.stage, let why = tile.apply(picture(tile.take, true), placeholder: heights.stage) { refusal = refusal ?? why }
        for tile in self.strip {
            if let why = tile.apply(picture(tile.take, false), placeholder: heights.strip) { refusal = refusal ?? why }
            tile.mark(tile.take == .pose(held ?? ""))
        }
        message.stringValue = refusal ?? ""
        message.isHidden = refusal == nil
        if let playingImage { self.stage?.picture.image = playingImage }
    }

    func showPlaying(_ image: NSImage?) {
        playingImage = image
        guard let stage else { return }
        if let image { stage.picture.image = image } else { needsLayout = true }
    }

    /// What a click at `point` lands on: a pose of the strip, its name; the stage, nil; or nothing, none.
    func hit(_ point: NSPoint) -> String?? {
        for tile in strip where tile.picture.frame.union(tile.label.frame).contains(point) {
            if case .pose(let name) = tile.take { return .some(name) }
        }
        if let stage, stage.picture.frame.contains(point) { return .some(nil) }
        return .none
    }

    /// Lays the half out at `width` and answers its height.
    func layout(width: CGFloat) -> CGFloat {
        caption.sizeToFit()
        caption.frame.origin = .zero
        var y = caption.frame.height + 6
        if let stage {
            var size = stage.size
            if size.width > width { size = NSSize(width: width, height: size.height * width / max(size.width, 1)) }
            stage.picture.frame = NSRect(x: (width - size.width) / 2, y: y, width: size.width, height: size.height)
            y += size.height + (strip.isEmpty ? 0 : 10)
        }
        var x: CGFloat = 0, line: CGFloat = 0
        let labelHeight: CGFloat = 15, between: CGFloat = 12
        for tile in strip {
            var size = tile.size
            if size.width > width { size = NSSize(width: width, height: size.height * width / max(size.width, 1)) }
            let cell = max(size.width, 36)
            if x > 0, x + cell > width {
                y += line + between
                x = 0
                line = 0
            }
            tile.picture.frame = NSRect(x: x + (cell - size.width) / 2, y: y, width: size.width, height: size.height)
            tile.label.frame = NSRect(x: x - 6, y: y + size.height + 2, width: cell + 12, height: labelHeight)
            line = max(line, size.height + 2 + labelHeight)
            x += cell + between
        }
        y += line
        if !message.isHidden {
            message.preferredMaxLayoutWidth = width
            let fit = message.sizeThatFits(NSSize(width: width, height: 60))
            message.frame = NSRect(x: 0, y: y + 6, width: width, height: fit.height)
            y += 6 + fit.height
        }
        return y
    }
}

extension AuditionRowView {
    typealias HalfView = AuditionHalfView
}

/// The ladder under a row's Sizes disclosure: a column a rung, 240, 96, 48 and 24 px left to right, each at its own
/// size, with Before over Now in it where the member has changed, so the two are compared at every size. A row of
/// many rungs too wide for the row is drawn smaller as a whole.
final class AuditionLadderView: NSView {
    private var lines: [(half: AuditionPane.Half, caption: NSTextField, tiles: [AuditionTile])] = []
    private var labels: [NSTextField] = []

    override var isFlipped: Bool { true }

    /// The rungs for each half, in the row's order: a half with no text draws none of its rungs.
    func show(rungs: [AuditionTakes.Take], halves: [AuditionPane.Half], changed: Bool,
              picture: (AuditionPane.Half, AuditionTakes.Take) -> AuditionPane.Shown?) {
        if lines.map(\.half) != halves || lines.first?.tiles.map(\.take) != rungs {
            for line in lines { line.caption.removeFromSuperview(); line.tiles.forEach { $0.remove() } }
            labels.forEach { $0.removeFromSuperview() }
            lines = halves.map { half in
                let caption = NSTextField(labelWithString: AuditionWords.half(before: half == .before, changed: changed))
                caption.font = .systemFont(ofSize: Pane.captionSize, weight: .medium)
                caption.textColor = .secondaryLabelColor
                addSubview(caption)
                let tiles = rungs.map(AuditionTile.init)
                for tile in tiles { addSubview(tile.picture); tile.label.isHidden = true }
                return (half, caption, tiles)
            }
            labels = rungs.map { take in
                let label = NSTextField(labelWithString: take.title)
                label.font = Pane.caption
                label.textColor = .secondaryLabelColor
                label.alignment = .center
                addSubview(label)
                return label
            }
        }
        for line in lines {
            line.caption.isHidden = lines.count < 2
            for tile in line.tiles {
                let placeholder: CGFloat
                if case .height(let h) = tile.take { placeholder = h } else { placeholder = 96 }
                if let shown = picture(line.half, tile.take) {
                    _ = tile.apply(shown, placeholder: placeholder)
                } else {
                    tile.picture.image = nil
                    tile.size = .zero
                }
            }
        }
    }

    /// Lays the ladder out at `width` and answers its height.
    func layout(width: CGFloat) -> CGFloat {
        guard let first = lines.first else { return 0 }
        let between: CGFloat = 16, labelHeight: CGFloat = 15
        let lead: CGFloat = lines.count > 1 ? (lines.map { $0.caption.fittingSize.width }.max() ?? 0) + 10 : 0
        let columns = first.tiles.indices.map { i in max(lines.map { $0.tiles[i].size.width }.max() ?? 0, 36) }
        let rows = lines.map { line in line.tiles.map(\.size.height).max() ?? 0 }
        let natural = columns.reduce(0, +) + between * CGFloat(max(columns.count - 1, 0))
        let factor = min(1, max(width - lead, 1) / max(natural, 1))
        var y: CGFloat = 0
        for (line, height) in zip(lines, rows) {
            line.caption.sizeToFit()
            line.caption.frame.origin = NSPoint(x: 0, y: y + (height * factor - line.caption.frame.height) / 2)
            var x = lead
            for (tile, column) in zip(line.tiles, columns) {
                let size = NSSize(width: tile.size.width * factor, height: tile.size.height * factor)
                tile.picture.frame = NSRect(x: x + (column * factor - size.width) / 2, y: y + (height - tile.size.height) * factor, width: size.width, height: size.height)
                x += (column + between) * factor
            }
            y += height * factor + 6
        }
        var x = lead
        for (label, column) in zip(labels, columns) {
            label.frame = NSRect(x: x - 6, y: y, width: column * factor + 12, height: labelHeight)
            x += (column + between) * factor
        }
        return y + labelHeight
    }
}
