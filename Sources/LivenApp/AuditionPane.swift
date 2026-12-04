// The Audition: the cast members put on audition, one row each, in the Stage's place between the Editor Header and
// the Score. It is the movie's fourth editor, offered for every movie (`WindowEditor.offered`), and is built as the
// Storyboard is: pictures drawn off the main thread and kept by what they are of, with a size slider at the pane's foot
// whose setting is kept. Every row is two halves, Before at the left, drawn from the bytes the member came on with,
// and Now at the right, drawn from its file as it stands; a member with no change shows its one picture across the
// row. Each half draws the same takes (`AuditionTakes.row`): the full form at the slider's size, then the ladder at
// 240, 96, 48 and 24 px at their own size, each in the form a use that size would draw, then each pose. A gesture's
// button plays it in both halves at once, and a pose's button goes to the pose from rest and back. A take the engine refuses keeps the last picture it drew, dimmed, with the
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
    /// The full form's height the slider sets, kept for every window.
    static let sizes: ClosedRange<Double> = 96...360
    private static let sizeKey = "AuditionSize"
    private static var keptSize: Double {
        get {
            let kept = UserDefaults.standard.double(forKey: sizeKey)
            return kept == 0 ? 180 : min(max(kept, sizes.lowerBound), sizes.upperBound)
        }
        set { UserDefaults.standard.set(newValue, forKey: sizeKey) }
    }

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
    /// The full form's height in points, the slider's value.
    private var size = AuditionPane.keptSize
    private var rows: [String: RowView] = [:]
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
        slider.minValue = Self.sizes.lowerBound
        slider.maxValue = Self.sizes.upperBound
        slider.doubleValue = size
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(resized(_:))
        slider.controlSize = .small
        slider.toolTip = "The size of the full form"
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
            row.show(member, halves: halves(of: member), picture: { [weak self] half, take, text in
                self?.picture(of: member, half: half, take: take, text: text) ?? .waiting
            })
            if row.superview == nil { rowsView.addSubview(row) }
        }
        for (id, row) in rows where kept[id] == nil { row.removeFromSuperview() }
        rows = kept
        wears = wears.filter { kept[$0.key] != nil }
        if let selected, kept[selected] == nil { self.selected = nil }
        for (id, row) in rows { row.isSelected = id == selected }
        layoutRows()
    }

    /// The halves a member's row draws, with the text each is drawn from and the takes they share.
    private func halves(of member: Audition.Member) -> RowView.Halves {
        let now = member.now
        let row = AuditionTakes.row(before: member.before, now: now)
        let halves: [(Half, String?)] = member.changed ? [(.before, member.before), (.now, now)] : [(.both, now)]
        return RowView.Halves(halves: halves, takes: row.takes, played: row.played)
    }

    /// What a tile shows: the picture, the last one with the refusal, or nothing yet while it is drawn.
    enum Shown {
        case picture(Picture)
        case refused(Picture?, String)
        case waiting
    }

    /// The height in points a take is drawn at: the full form at the slider's size, a pose at most of it, and a rung of
    /// the ladder at its own.
    private func height(of take: AuditionTakes.Take) -> Double {
        switch take {
        case .full: return size
        case .height(let h): return h
        case .pose: return (size * 0.6).rounded()
        }
    }

    private var backing: Double { Double(window?.backingScaleFactor ?? 2) }

    private func tileID(_ member: Audition.Member, _ half: Half, _ take: AuditionTakes.Take) -> String {
        "\(member.file.standardizedFileURL.path)|\(half.rawValue)|\(take)"
    }

    private func picture(of member: Audition.Member, half: Half, take: AuditionTakes.Take, text: String) -> Shown {
        let points = height(of: take)
        let key = AuditionTakes.Key(file: member.file, text: text, ground: ground, wear: wear(of: member), take: take,
                                    pixels: Int(points * backing))
        let id = tileID(member, half, take)
        if let picture = pictures[key] {
            lastGood[id] = picture
            return .picture(picture)
        }
        // The last picture this take drew: its own half's, or the other's where the row has just split in two or
        // closed up again, so a half that has drawn nothing yet starts from the member as it stood.
        let last = ([half, .both, .now, .before] as [Half]).lazy.compactMap { self.lastGood[self.tileID(member, $0, take)] }.first
        if let refusal = refusals[key] {
            if holding { return last.map { .picture($0) } ?? .waiting }
            return .refused(last, refusal)
        }
        draw(key, take: take, text: text, file: member.file, points: points)
        return last.map { .picture($0) } ?? .waiting
    }

    /// A take drawn off the main thread, kept by its key; the rows are shown again when it lands.
    private func draw(_ key: AuditionTakes.Key, take: AuditionTakes.Take, text: String, file: URL, points: Double) {
        guard let scene = audition?.scene, !drawing.contains(key) else { return }
        drawing.insert(key)
        let (ground, styles, generation, scale) = (self.ground, self.styles, self.generation, backing)
        queue.addOperation { [weak self] in
            let result: Result<NSImage, LoadFailure> = autoreleasepool {
                AuditionTakes.draw(take, text: text, file: file, on: ground, scene: scene, styles: styles, wear: key.wear).flatMap { loaded in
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
        return row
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
        Self.keptSize = size
        if NSApp.currentEvent?.type == .leftMouseUp || NSApp.currentEvent?.type == .keyDown {
            generation += 1
            drawing.removeAll()
        }
        refresh()
    }

    // MARK: a gesture played

    /// A gesture, or a pose gone to and back, played in each half's full form at once: its frames drawn off the main
    /// thread, then shown together at the movie's rate, each half back on its still picture when it ends.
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

/// One member's row: its head, then its halves side by side, or its one picture across the row where nothing has
/// changed. Laid out by hand at the width it is given, each half flowing its takes left to right.
final class AuditionRowView: NSView {
    struct Halves {
        let halves: [(AuditionPane.Half, String?)]
        let takes: [AuditionTakes.Take]
        let played: [AuditionTakes.Played]
    }

    var onKeep: (URL) -> Void = { _ in }
    var onDiscard: (URL) -> Void = { _ in }
    var onTakeOff: (URL) -> Void = { _ in }
    var onEdit: (Audition.Member) -> Void = { _ in }
    var onPlay: (Audition.Member, AuditionTakes.Played) -> Void = { _, _ in }
    /// A click anywhere on the row: it is selected.
    var onSelect: (URL) -> Void = { _ in }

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
        for v in [close, name, part, reach, keep, discard] as [NSView] { addSubview(v) }
        wantsLayer = true
        let click = NSClickGestureRecognizer(target: self, action: #selector(clicked))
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

    func show(_ member: Audition.Member, halves: Halves, picture: (AuditionPane.Half, AuditionTakes.Take, String) -> AuditionPane.Shown) {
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
            view.show(half: half, changed: member.changed, takes: text == nil ? [] : halves.takes,
                      nothing: text == nil ? AuditionWords.nothing(before: half == .before) : nil) { take in
                picture(half, take, text ?? "")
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
        for button in gestureButtons.reversed() {
            button.sizeToFit()
            x -= button.frame.width
            button.frame.origin = NSPoint(x: x, y: inset - 2)
            x -= 4
        }
        close.sizeToFit()
        close.frame.origin = NSPoint(x: inset, y: inset + 1)
        name.sizeToFit()
        name.frame.origin = NSPoint(x: close.frame.maxX + 6, y: inset)
        part.sizeToFit()
        part.frame.origin = NSPoint(x: name.frame.maxX + 8, y: inset + 2)
        var y = inset + Self.headHeight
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
        return y + tallest + inset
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
    @objc private func clicked() { if let member { onSelect(member.file) } }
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

/// One half of a row: its caption, its takes flowed left to right with their captions, and under them the first
/// refusal the engine gave, or the line said where the half has nothing to draw.
final class AuditionHalfView: NSView {
    private(set) var half: AuditionPane.Half = .both
    private let caption = NSTextField(labelWithString: "")
    private let message = NSTextField(wrappingLabelWithString: "")
    private var tiles: [Tile] = []
    private var playingImage: NSImage?

    private final class Tile {
        let take: AuditionTakes.Take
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
    }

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

    func show(half: AuditionPane.Half, changed: Bool, takes: [AuditionTakes.Take], nothing: String?,
              picture: (AuditionTakes.Take) -> AuditionPane.Shown) {
        self.half = half
        caption.stringValue = AuditionWords.half(before: half == .before, changed: changed)
        if tiles.map(\.take) != takes {
            for tile in tiles { tile.picture.removeFromSuperview(); tile.label.removeFromSuperview() }
            tiles = takes.map(Tile.init)
            for tile in tiles { addSubview(tile.picture); addSubview(tile.label) }
        }
        var refusal = nothing
        for tile in tiles {
            switch picture(tile.take) {
            case .picture(let shown):
                tile.picture.image = shown.image
                tile.picture.alphaValue = 1
                tile.picture.toolTip = nil
                tile.size = shown.image.size
            case .refused(let last, let why):
                tile.picture.image = last?.image
                tile.picture.alphaValue = 0.35
                tile.picture.toolTip = why
                if let last { tile.size = last.image.size }
                else if tile.size == .zero { tile.size = Self.placeholder(tile.take) }
                refusal = refusal ?? why
            case .waiting:
                tile.picture.image = nil
                if tile.size == .zero { tile.size = Self.placeholder(tile.take) }
            }
        }
        message.stringValue = refusal ?? ""
        message.isHidden = refusal == nil
        if let playingImage, let full = tiles.first(where: { $0.take == .full }) { full.picture.image = playingImage }
    }

    /// The box a take with no picture yet holds its place with: a rung's own height, else a small square.
    private static func placeholder(_ take: AuditionTakes.Take) -> NSSize {
        let h: CGFloat
        if case .height(let rung) = take { h = rung } else { h = 120 }
        return NSSize(width: h, height: h)
    }

    func showPlaying(_ image: NSImage?) {
        playingImage = image
        guard let full = tiles.first(where: { $0.take == .full }) else { return }
        if let image { full.picture.image = image } else { needsLayout = true }
    }

    /// Lays the half out at `width` and answers its height.
    func layout(width: CGFloat) -> CGFloat {
        caption.sizeToFit()
        caption.frame.origin = .zero
        var y = caption.frame.height + 6
        var x: CGFloat = 0, line: CGFloat = 0
        let labelHeight: CGFloat = 15, between: CGFloat = 12
        for tile in tiles {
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
