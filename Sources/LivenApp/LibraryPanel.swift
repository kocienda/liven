// The Cast, the sidebar's second tab: the members a scene can put on screen, cast members, pictures and fonts, in three parts.
// "This Scene" is what stands beside the open scene (`Cast.members(of:)`); "Shared" is the library folder's
// (`Library.members`); "Built In" is the cast of the scene's style, its style folder's `props/` and then the
// fallback styles' Liven carries, less any This Scene has its own of by name (`Cast.builtIns(besides:styles:)`),
// which a use names with nothing copied, and whose menu offers Insert in Scene alone.
// Each member is a picture, drawn by `LibraryPictures`, over its name and its note. The panel
// holds no state of its own: what it shows is what the folders hold, read again whenever one of them changes, so a
// file a person or a model adds appears. A part with no member is its head alone, and with no library folder chosen
// the External Cast is left out: Settings ▸ General chooses one.
//
// At its head are a search box and the arrangement's control (`CastListing`): each part's members by name in one
// run, or under a head for each category, and in either less those the search leaves out as it is typed.
//
// The members stand in a grid, a collection view whose sections are the parts and, by category, each part's groups:
// as many cells to a row as fit the panel at the thumbnail size, stretched so a row ends at the right margin
// (`CastGrid`), laid out again as the sidebar is dragged. A slider in the bar at the panel's foot sets that size,
// kept for every window; while it is dragged the pictures already drawn are scaled, and they are drawn again at the
// size shown once when the drag ends. At the small sizes a cell shows its name alone.
//
// An image dropped on a part joins it, copied into that part's `pictures/`, and a font file into its `fonts/`. A
// font's picture is its name in its own face. A member's menu inserts it in the scene,
// edits its note, and for one of This Scene copies it to Shared or updates it from there, asking before replacing a
// file that differs; a picture is also renamed, which carries every path in the scene that names it as one undo
// step, and moved to the Trash, said first where the scene still uses it. Styles are not cast: the
// Style pop-up is where they are used.
//
// A click selects a member and a Command- or Shift-click adds one to the selection or takes it out. Audition, on a
// cast member's menu, puts it on the window's Audition, or every cast member selected with it; on a category's head
// it puts the whole category on.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class LibraryPanel: NSView {

    static let margin: CGFloat = 12
    /// Between two cells of a row, and between two rows.
    static let gap: CGFloat = 8
    /// The bar at the panel's foot, which holds the thumbnail slider.
    static let footer: CGFloat = 30
    private static let cellID = NSUserInterfaceItemIdentifier("cast-cell")
    private static let headID = NSUserInterfaceItemIdentifier("cast-head")
    /// The height of a line of a cell's name or note.
    private static let line = ceil(NSLayoutManager().defaultLineHeight(for: .systemFont(ofSize: Pane.captionSize)))

    /// The panel's three parts.
    enum Part {
        case scene, shared, builtIn

        var title: String {
            switch self {
            case .scene: return Cast.internalPart
            case .shared: return Cast.externalPart
            case .builtIn: return Cast.builtInPart
            }
        }

        /// The part as the roster and a prompt name it.
        var entry: CastList.Entry.Part {
            switch self {
            case .scene: return .scene
            case .shared: return .shared
            case .builtIn: return .builtIn
            }
        }
    }

    /// A message for the window's bar, of its kind: what a copy did or left behind, that there was nothing to do,
    /// a refusal or a failure.
    var onNotice: (BarMessage) -> Void = { _ in }
    /// A cast member to add to the scene at the center of its frame: a double-click on one of Shared or Built In, or Insert
    /// in Scene.
    var onInsert: (URL) -> Void = { _ in }
    /// A picture to add to the scene at the center of its frame: a double-click on one, or Insert in Scene.
    var onInsertPicture: (URL) -> Void = { _ in }
    /// A font to use in the scene: a double-click on one, or Insert in Scene. A lone text shape selected is set in
    /// it, and otherwise a line of text in it is added.
    var onInsertFont: (URL) -> Void = { _ in }
    /// A cast member to open in a window of its own, and whether it is the scene's own: Edit Cast Member from a cast member's menu, or
    /// a double-click on one of This Scene.
    var onEdit: (URL, Bool) -> Void = { _, _ in }
    /// A picture's rename, to be made as one undo step of the window's document.
    var onRename: (PictureRename) -> Void = { _ in }
    /// Cast members put on the Audition, each with its part: Audition on a member's menu, on several selected, or on a
    /// category's head.
    var onAudition: ([(CastMember, CastList.Entry.Part)]) -> Void = { _ in }
    /// The members selected, by file, in the order they were chosen.
    private var selected: [CastEntry] = []


    private let scroll = NSScrollView()
    private let flow = CastFlowLayout()
    private let collection = NSCollectionView()
    /// The search box and the arrangement's control, at the panel's head above what scrolls.
    private let search = NSSearchField()
    private let arrange = NSSegmentedControl()
    /// The thumbnail size's slider, in the bar at the panel's foot.
    private let slider = NSSlider()
    /// The line shown in the grid's place where a search leaves no member.
    private let empty = NSTextField(wrappingLabelWithString: "")
    /// The parts as last read from their folders, which a search and the arrangement lay out again without reading.
    private var read: [(part: Part, members: [CastListing.Listed])] = []

    /// One section of the grid: a part's one run by name, or one of its groups by category. The first of a part
    /// opens it, and its head carries the part's title and buttons; a part with no member is its head alone.
    private struct Section {
        let part: Part
        let opensPart: Bool
        let title: String?
        let members: [CastListing.Listed]
    }

    /// The sections as laid out, which the collection view reads.
    private var sections: [Section] = []
    /// The width a cell is asked for, the slider's value.
    private var thumbnail = CastGrid.thumbnail
    private var scene: URL?
    private var style: String?
    /// The library as last listed, to tell when the setting has moved.
    private var library: Library?
    private var listed = false
    private var watcher: PathWatcher?

    /// A picture as drawn: its image and the size it was drawn at, nil once its file may have changed, so it is
    /// shown until it is drawn again.
    private struct Drawn {
        var size: LibraryPictures.Size?
        let image: NSImage
    }

    /// The pictures drawn, by what each is of.
    private var pictures: [String: Drawn] = [:]
    /// The pictures being drawn, by what each is of and its size.
    private var drawing: Set<String> = []
    /// The size the pictures are drawn at: the cell's as it last came to rest, in the screen's pixels. A cell of
    /// another width shows the picture scaled until the width rests.
    private var settled: LibraryPictures.Size?
    /// The grid's width as last laid out.
    private var laidWidth: CGFloat = 0
    /// Bumped when the pictures go stale, so one still being drawn from the older files lands nowhere.
    private var generation = 0
    private let drawQueue = DispatchQueue(label: "com.kocienda.liven.cast", qos: .utility)

    override init(frame: NSRect) {
        super.init(frame: frame)
        flow.scrollDirection = .vertical
        flow.minimumInteritemSpacing = Self.gap
        flow.minimumLineSpacing = Self.gap
        collection.collectionViewLayout = flow
        collection.dataSource = self
        collection.delegate = self
        collection.isSelectable = false
        collection.backgroundColors = [.clear]
        collection.register(CastCell.self, forItemWithIdentifier: Self.cellID)
        collection.register(CastHeadView.self, forSupplementaryViewOfKind: NSCollectionView.elementKindSectionHeader, withIdentifier: Self.headID)
        scroll.documentView = collection
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)

        search.placeholderString = "Search"
        search.font = Pane.label
        search.sendsSearchStringImmediately = true
        search.sendsWholeSearchString = false
        search.target = self
        search.action = #selector(searched(_:))
        search.setAccessibilityLabel("Search Cast")
        arrange.segmentCount = CastListing.Arrangement.allCases.count
        arrange.trackingMode = .selectOne
        arrange.segmentStyle = .rounded
        for (i, arrangement) in CastListing.Arrangement.allCases.enumerated() {
            arrange.setImage(NSImage(systemSymbolName: arrangement == .name ? "textformat.abc" : "square.grid.2x2", accessibilityDescription: arrangement.title), forSegment: i)
            arrange.setToolTip(arrangement.title, forSegment: i)
        }
        arrange.selectedSegment = CastListing.Arrangement.allCases.firstIndex(of: CastListing.arrangement) ?? 0
        arrange.target = self
        arrange.action = #selector(arranged(_:))
        arrange.setAccessibilityLabel("Arrange Cast")
        arrange.setContentHuggingPriority(.required, for: .horizontal)
        let head = NSStackView(views: [search, arrange])
        head.spacing = 6
        head.translatesAutoresizingMaskIntoConstraints = false
        addSubview(head)

        empty.font = Pane.caption
        empty.textColor = .secondaryLabelColor
        empty.isHidden = true
        empty.translatesAutoresizingMaskIntoConstraints = false
        addSubview(empty)

        // The foot: a rule, and under it the slider between a small picture and a large one, as Finder's icon view has.
        slider.minValue = CastGrid.range.lowerBound
        slider.maxValue = CastGrid.range.upperBound
        slider.doubleValue = thumbnail
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(resized(_:))
        slider.setAccessibilityLabel("Thumbnail Size")
        slider.toolTip = "The size of the Cast's pictures"
        func glyph(_ points: CGFloat) -> NSImageView {
            let image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: points, weight: .regular))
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
            head.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            head.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            head.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            scroll.topAnchor.constraint(equalTo: head.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: rule.topAnchor),
            empty.topAnchor.constraint(equalTo: scroll.topAnchor, constant: Self.margin),
            empty.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            empty.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.heightAnchor.constraint(equalToConstant: 1),
            rule.bottomAnchor.constraint(equalTo: foot.topAnchor),
            foot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            foot.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            foot.heightAnchor.constraint(equalToConstant: Self.footer),
            foot.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The scene the window shows and the style it names: whose folder is This Scene, and what a cast member's picture
    /// is drawn in.
    func show(scene: URL?, style: String?) {
        guard scene != self.scene || style != self.style else { return }
        self.scene = scene
        self.style = style
        if !isHidden { list() }
    }

    /// The panel shown or hidden. Hidden, it reads and watches nothing.
    func shown(_ shown: Bool) {
        if shown {
            if !listed || library != Settings().library { list() }
        } else {
            watcher?.stop()
            watcher = nil
            listed = false
        }
    }

    /// The settings changed: list again where the library folder is another.
    func settingsChanged() {
        if !isHidden, library != Settings().library { list() }
    }

    // MARK: listing

    /// Reads the folders, and lays the parts out from what they hold.
    private func list() {
        library = Settings().library
        listed = true
        read = []
        // The size another window's slider may have left.
        thumbnail = CastGrid.thumbnail
        slider.doubleValue = thumbnail
        var files: [URL] = []

        if let scene {
            let members = Cast.members(of: scene)
            files += members.flatMap(Self.files)
            read.append((.scene, CastListing.read(members)))
        }
        if let library {
            let members = library.members
            files += members.flatMap(Self.files)
            read.append((.shared, CastListing.read(members)))
        }
        let builtIns = Cast.builtIns(besides: scene, styles: Settings().stylesFolder)
        if !builtIns.isEmpty { read.append((.builtIn, CastListing.read(builtIns))) }
        layOut()

        let folders = library?.watched(scene: scene) ?? scene.map { [Library.propsFolder(of: $0), Cast.picturesFolder(of: $0), Cast.fontsFolder(of: $0)] } ?? []
        let watched = folders + files
        if let watcher { watcher.watch(watched) } else { watcher = PathWatcher(watched) { [weak self] in self?.filesChanged() } }
    }


    /// Lays the grid out from what was last read: each part's members in the arrangement chosen, less those the
    /// search leaves out. While a search is typed, a part with no member left is not shown, and one line says so
    /// where none of them has any. The cells on screen are used again for what is now shown; none is rebuilt.
    private func layOut() {
        let typed = search.stringValue.trimmingCharacters(in: .whitespaces)
        let arrangement = CastListing.arrangement
        var laid: [Section] = []
        for (part, members) in read {
            let groups = CastListing.groups(members, arrangement: arrangement, search: typed)
            if groups.isEmpty {
                if typed.isEmpty { laid.append(Section(part: part, opensPart: true, title: nil, members: [])) }
                continue
            }
            for (i, group) in groups.enumerated() {
                laid.append(Section(part: part, opensPart: i == 0, title: group.title, members: group.members))
            }
        }
        sections = laid
        empty.stringValue = "No member of the cast matches “\(typed)”."
        empty.isHidden = !laid.isEmpty
        collection.reloadData()
    }

    /// What is typed in the search box: the grid laid out again, from the top.
    @objc private func searched(_ sender: NSSearchField) {
        layOut()
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// The arrangement chosen: kept, and the grid laid out again.
    @objc private func arranged(_ sender: NSSegmentedControl) {
        let all = CastListing.Arrangement.allCases
        guard all.indices.contains(sender.selectedSegment) else { return }
        CastListing.arrangement = all[sender.selectedSegment]
        layOut()
    }

    /// The files a member is read from: itself, and a picture's note file where it has one.
    private static func files(_ member: CastMember) -> [URL] {
        let note = member.noteFile
        return note == member.file || !FileManager.default.fileExists(atPath: note.path) ? [member.file] : [member.file, note]
    }


    /// A folder gained or lost a file, or a file listed changed: every picture is drawn again from what is there,
    /// the one already drawn shown until it is.
    private func filesChanged() {
        pictures = pictures.mapValues { Drawn(size: nil, image: $0.image) }
        drawing = []
        generation += 1
        list()
    }

    /// New Cast Member… from a part's head: the starter written into its `props/` and opened, as the scene's own
    /// where the part is the Internal Cast.
    private func newCastMember(in part: Part) {
        guard let props = propsFolder(of: part) else { return }
        (NSApp.delegate as? AppDelegate)?.newCastMember(in: props, scene: part == .scene ? scene : nil, part: part.title)
    }

    /// A double-click on a member: the scene's own cast member is opened, and any other is put in the scene.
    private func open(_ entry: CastEntry) {
        switch (entry.member.kind, entry.part) {
        case (.castMember, .scene): onEdit(entry.member.file, true)
        case (.castMember, .shared), (.castMember, .builtIn): onInsert(entry.member.file)
        case (.picture, _): onInsertPicture(entry.member.file)
        case (.font, _): onInsertFont(entry.member.file)
        }
    }

    // MARK: the grid

    /// The row the grid holds at its width and the thumbnail size.
    private var row: CastGrid.Row {
        CastGrid.row(width: Double(scroll.contentSize.width), thumbnail: thumbnail, margin: Double(Self.margin), gap: Double(Self.gap))
    }

    /// Whether the cells show a note under the name, at the thumbnail size.
    private var showsNotes: Bool { CastGrid.showsNote(thumbnail: thumbnail) }

    /// The member views on screen.
    private var visible: [LibraryItemView] { collection.visibleItems().compactMap { $0.view as? LibraryItemView } }

    /// The panel's width moved: the grid is laid out for it by its layout, and the pictures are drawn again at the
    /// new cell's size once the width rests.
    override func layout() {
        super.layout()
        let width = scroll.contentSize.width
        guard width != laidWidth else { return }
        laidWidth = width
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(settle), object: nil)
        if settled == nil { settle() } else { perform(#selector(settle), with: nil, afterDelay: 0.2) }
    }

    /// The slider moved: the cells take the size at once, scaling the pictures they have, and the pictures are drawn
    /// again once, when the drag ends.
    @objc private func resized(_ sender: NSSlider) {
        thumbnail = CastGrid.held(sender.doubleValue)
        CastGrid.thumbnail = thumbnail
        let notes = showsNotes
        visible.forEach { $0.shows(note: notes) }
        flow.invalidateLayout()
        let dragging = NSApp.currentEvent.map { $0.type == .leftMouseDragged || $0.type == .leftMouseDown } ?? false
        if !dragging { settle() }
    }

    /// The cell's width has come to rest: the pictures on screen are drawn at it, where they were drawn at another.
    @objc private func settle() {
        guard scroll.contentSize.width > 1 else { return }
        let size = LibraryPictures.Size(points: row.cell, scale: Double(window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2))
        guard size != settled else { return }
        settled = size
        visible.forEach(picture(for:))
    }

    // MARK: pictures

    /// Shows the view's picture: the one already drawn, scaled where it was drawn at another size, and one drawn
    /// now off the main thread at the size the cells have come to rest at.
    private func picture(for view: LibraryItemView) {
        guard let member = view.entry?.member else { return }
        let settings = Settings(), styles = settings.stylesFolder, style = self.style, file = member.file
        let behaviors = settings.library?.folder(.behaviors), bingo = settings.library?.folder(.bingo)
        let key: String
        let draw: (LibraryPictures.Size) -> CGImage?
        switch member.kind {
        case .castMember:
            key = "castMember \(file.path) \(style ?? "")"
            draw = { LibraryPictures.castMember(file, style: style, styles: styles, behaviors: behaviors, bingo: bingo, size: $0) }
        case .picture:
            key = "picture \(file.path)"
            draw = { LibraryPictures.picture(file, size: $0) }
        case .font:
            // Its name in the label's color, which the appearance decides: the well is clear behind it.
            let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let ink = CGColor(gray: dark ? 0.92 : 0.12, alpha: 1)
            key = "font \(file.path) \(dark)"
            draw = { LibraryPictures.font(file, ink: ink, size: $0) }
        }
        view.pictureKey = key
        let had = pictures[key]
        view.image = had?.image
        guard let size = settled, had?.size != size else { return }
        let job = "\(key) \(size.width)"
        guard drawing.insert(job).inserted else { return }
        let gen = generation
        drawQueue.async { [weak self] in
            let image = autoreleasepool { draw(size) }
            DispatchQueue.main.async { [weak self] in self?.drew(image, key, job, size, generation: gen) }
        }
    }

    private func drew(_ image: CGImage?, _ key: String, _ job: String, _ size: LibraryPictures.Size, generation gen: Int) {
        guard gen == generation else { return }
        drawing.remove(job)
        // One drawn at a size the cells have since left is kept only where there is none to show in its place.
        guard let image, size == settled || pictures[key]?.size == nil else { return }
        let picture = NSImage(cgImage: image, size: NSSize(width: size.width / 2, height: size.height / 2))
        pictures[key] = Drawn(size: size, image: picture)
        for view in visible where view.pictureKey == key { view.image = picture }
    }

    /// A font's name is drawn in the appearance's ink, so it is drawn again when the appearance changes.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if listed { list() }
    }

    // MARK: a drop


    /// The part a point of the window falls in: the one whose head is the last above it, the first part above them
    /// all, and below the last member the External Cast where it is shown.
    private func part(at point: NSPoint) -> Part? {
        guard let first = sections.first?.part else { return nil }
        let y = collection.convert(point, from: nil).y
        if y > flow.collectionViewContentSize.height, sections.contains(where: { $0.part == .shared }) { return .shared }
        var found = first
        for (i, section) in sections.enumerated() {
            guard let head = collection.layoutAttributesForSupplementaryElement(ofKind: NSCollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: i)) else { continue }
            guard head.frame.minY <= y else { break }
            found = section.part
        }
        return found
    }

    /// The `pictures/` of a part, where it has one: Shared's only once a library is chosen.
    private func picturesFolder(of part: Part) -> URL? {
        switch part {
        case .scene: return scene.map(Cast.picturesFolder(of:))
        case .shared: return library?.folder(.pictures)
        case .builtIn: return nil
        }
    }

    private func propsFolder(of part: Part) -> URL? {
        switch part {
        case .scene: return scene.map(Library.propsFolder(of:))
        case .shared: return library?.folder(.props)
        case .builtIn: return nil
        }
    }

    /// The `fonts/` of a part, where it has one.
    private func fontsFolder(of part: Part) -> URL? {
        switch part {
        case .scene: return scene.map(Cast.fontsFolder(of:))
        case .shared: return library?.folder(.fonts)
        case .builtIn: return nil
        }
    }

    /// An SVG drawing dropped on a part: converted into paths and written into the part's `props/` as a cast member.
    private func importDrawing(_ file: URL, into props: URL, part: Part) -> Bool {
        switch Dropping.onPanel(drawing: file, intoProps: props, part: part.title) {
        case .nothing(let why):
            onNotice(.refusal(why))
            return false
        case .castMember(let text, let to, let report):
            do {
                try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
                try text.write(to: to, atomically: true, encoding: .utf8)
                onNotice(.done(report, partial: report.contains("not carried:")))
                filesChanged()
                return true
            } catch {
                onNotice(.failure("\(error)"))
                return false
            }
        }
    }

    private func dropped(_ sender: NSDraggingInfo) -> URL? {
        (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    /// What files the panel does not take into a part do: the window's, which imports them or places a cast file.
    var windowDrop: UnderlingFileDrop?
    /// Whether the movie is blank, when every file dropped anywhere is imported, a part's included.
    var blank: () -> Bool = { false }

    /// The part a lone dragged file joins, where the movie is under way and the part takes such a file.
    private func joining(_ sender: NSDraggingInfo) -> (file: URL, part: Part)? {
        guard !blank(), UnderlingFileDrop.carriesFiles(sender),
              let files = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              files.count == 1, let file = files.first, let part = part(at: sender.draggingLocation) else { return nil }
        return ownOperation(file, part) == [] ? nil : (file, part)
    }

    /// Whether the drag began in the panel itself: a member dragged out of the Cast and let go over it again is put
    /// down, never placed in the movie or imported.
    private func isOwn(_ sender: NSDraggingInfo) -> Bool {
        (sender.draggingSource as? NSView)?.isDescendant(of: self) == true
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard joining(sender) != nil else { return isOwn(sender) ? [] : windowDrop?.over(sender) ?? [] }
        windowDrop?.exited()
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { windowDrop?.exited() }
    override func draggingEnded(_ sender: NSDraggingInfo) { windowDrop?.exited() }

    /// What the part takes the file as: a font into its fonts, a drawing into its cast, a picture into its pictures.
    private func ownOperation(_ file: URL, _ part: Part) -> NSDragOperation {
        if Cast.isFont(file) { return fontsFolder(of: part) != nil ? .copy : [] }
        guard Cast.isImage(file) else { return [] }
        if Dropping.isDrawing(file) { return propsFolder(of: part) != nil ? .copy : [] }
        guard picturesFolder(of: part) != nil else { return [] }
        return .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard joining(sender) != nil else { return isOwn(sender) ? false : windowDrop?.drop(sender) ?? false }
        if let file = dropped(sender), Dropping.isDrawing(file), let part = part(at: sender.draggingLocation), let props = propsFolder(of: part) {
            return importDrawing(file, into: props, part: part)
        }
        guard let file = dropped(sender), let part = part(at: sender.draggingLocation) else { return false }
        let font = Cast.isFont(file)
        guard let folder = font ? fontsFolder(of: part) : picturesFolder(of: part) else { return false }
        switch font ? Dropping.onPanel(font: file, into: folder, part: part.title) : Dropping.onPanel(file, into: folder, part: part.title) {
        case .nothing(let why):
            onNotice(.refusal(why))
            return false
        case .copy(let copy):
            guard Asking.replace("Replace `\(copy.name)` in the \(part.title)?", copy.differing) else { return false }
            do {
                try copy.perform()
                onNotice(.done(font ? Dropping.added(font: copy, to: part.title) : "Added `\(copy.name)` to the \(part.title)."))
                filesChanged()
                return true
            } catch {
                onNotice(.failure("\(error)"))
                return false
            }
        }
    }

    // MARK: a member's menu

    private func menu(for item: CastEntry) -> NSMenu? {
        let member = item.member
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ title: String, _ action: Selector, enabled: Bool = true) {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
            i.target = self
            i.representedObject = item
            i.isEnabled = enabled
            menu.addItem(i)
        }
        add("Insert in Movie", #selector(insertInScene(_:)), enabled: scene != nil)
        if member.kind == .castMember {
            let several = auditioned(with: item)
            add(AuditionWords.comeOn(count: several.count), #selector(audition(_:)), enabled: scene != nil)
        }
        // A built-in is Liven's own: there is no file to edit, rename, note or trash.
        guard item.part != .builtIn else { return menu }
        switch member.kind {
        case .castMember: add("Edit Cast Member", #selector(editCastMember(_:)))
        case .picture: add("Rename…", #selector(rename(_:)))
        case .font: break
        }
        add("Edit Note…", #selector(editNote(_:)))
        if item.part == .scene {
            menu.addItem(.separator())
            add("Add to External Cast", #selector(addToShared(_:)), enabled: library != nil)
            // Offered only where Shared has a member of the name and a file of it differs from the scene's.
            add("Update from External Cast", #selector(updateFromShared(_:)), enabled: update(member) != nil)
        }
        if member.kind != .castMember {
            menu.addItem(.separator())
            add("Move to Trash…", #selector(moveToTrash(_:)))
        }
        return menu
    }

    /// The cast members a member's Audition brings on: every one selected where it is among them, else itself alone.
    private func auditioned(with item: CastEntry) -> [CastEntry] {
        let path = item.member.file.standardizedFileURL.path
        let castMembers = selected.filter { $0.member.kind == .castMember }
        return castMembers.contains { $0.member.file.standardizedFileURL.path == path } ? castMembers : [item]
    }

    @objc private func audition(_ sender: NSMenuItem) {
        guard let item = member(of: sender) else { return }
        onAudition(auditioned(with: item).map { ($0.member, $0.part.entry) })
    }

    /// A category's head's menu: its cast members put on the Audition whole.
    private func headMenu(for section: Section) -> NSMenu? {
        guard let title = section.title, scene != nil else { return nil }
        let members = section.members.map(\.member).filter { $0.kind == .castMember }
        guard !members.isEmpty else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: AuditionWords.comeOn(category: title.capitalized), action: #selector(auditionCategory(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = members.map { CastEntry(member: $0, part: section.part) }
        menu.addItem(item)
        return menu
    }

    @objc private func auditionCategory(_ sender: NSMenuItem) {
        guard let entries = sender.representedObject as? [CastEntry] else { return }
        onAudition(entries.map { ($0.member, $0.part.entry) })
    }

    /// A click on a member: it alone selected, or with `extending` added to the selection or taken out of it.
    private func select(_ entry: CastEntry, extending: Bool) {
        let path = entry.member.file.standardizedFileURL.path
        let index = selected.firstIndex { $0.member.file.standardizedFileURL.path == path }
        if extending {
            if let index { selected.remove(at: index) } else { selected.append(entry) }
        } else {
            selected = [entry]
        }
        showSelected()
    }

    private func isSelected(_ entry: CastEntry?) -> Bool {
        guard let path = entry?.member.file.standardizedFileURL.path else { return false }
        return selected.contains { $0.member.file.standardizedFileURL.path == path }
    }

    private func showSelected() {
        for item in collection.visibleItems() {
            guard let view = item.view as? LibraryItemView else { continue }
            view.selected = isSelected(view.entry)
        }
    }

    private func member(of sender: NSMenuItem) -> CastEntry? { sender.representedObject as? CastEntry }

    @objc private func insertInScene(_ sender: NSMenuItem) {
        guard let member = member(of: sender)?.member else { return }
        switch member.kind {
        case .castMember: onInsert(member.file)
        case .picture: onInsertPicture(member.file)
        case .font: onInsertFont(member.file)
        }
    }

    @objc private func editCastMember(_ sender: NSMenuItem) {
        if let item = member(of: sender) { onEdit(item.member.file, item.part == .scene) }
    }

    /// Rename…: the new name asked for, then the rename handed to the window, which makes it one undo step.
    @objc private func rename(_ sender: NSMenuItem) {
        guard let item = member(of: sender) else { return }
        let member = item.member
        let uses = item.part == .scene ? scene.map { Cast.uses(of: member.file, in: $0).count } ?? 0 : 0
        let carried = uses == 0 ? "" : uses == 1 ? " The one path in this movie that names it is rewritten." : " The \(uses) paths in this movie that name it are rewritten."
        guard let typed = Asking.name("Rename the picture `\(member.name)`", detail: "Its image and its note are renamed." + carried,
                                      start: member.name, button: "Rename")?.name else { return }
        do {
            onRename(try PictureRename(member, to: typed, in: item.part == .scene ? scene : nil))
            filesChanged()
        } catch {
            onNotice(.failure("\(error)"))
        }
    }

    /// Edit Note…: the note typed, one line saying what the member is; cleared where left empty. Undone from Edit.
    @objc private func editNote(_ sender: NSMenuItem) {
        guard let member = member(of: sender)?.member,
              let typed = Asking.name("The note on `\(member.name)`", detail: "One line saying what it is, which the assistant reads. Leave it empty for none.",
                                      start: member.note ?? "", button: "Save")?.name else { return }
        do {
            let change = try Cast.noteChange(typed, of: member)
            guard !change.isEmpty else { return }
            write(change)
        } catch {
            onNotice(.failure("\(error)"))
        }
    }

    /// A note's change written, with its undo.
    private func write(_ change: FileWrite) {
        do {
            try change.apply()
        } catch {
            onNotice(.failure("\(error)"))
            return
        }
        if let undo = undoManager {
            undo.registerUndo(withTarget: self) { panel in panel.write(change.reversed) }
            undo.setActionName("Edit Note")
        }
        filesChanged()
    }

    /// Move to Trash…: asked first, saying how many paths in the scene still name the picture.
    @objc private func moveToTrash(_ sender: NSMenuItem) {
        guard let item = member(of: sender) else { return }
        let removal = PictureRemoval(item.member, in: item.part == .scene ? scene : nil)
        let alert = NSAlert()
        alert.messageText = "Move `\(item.member.name)` to the Trash?"
        let what = item.member.kind == .font ? "Its font file" : "Its image"
        alert.informativeText = removal.uses == 0
            ? what + (removal.files.count > 1 ? " and its note go" : " goes") + " to the Trash."
                + (item.member.kind == .font && item.part == .scene ? " A text shape that names one of its faces finds it in the External Cast or on this Mac, or is refused." : "")
            : "This movie names it in \(removal.uses == 1 ? "one place" : "\(removal.uses) places"), which will draw nothing until they name another picture."
        alert.addButton(withTitle: "Move to Trash")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try removal.perform()
            onNotice(.done("Moved `\(item.member.name)` to the Trash."))
            filesChanged()
        } catch {
            onNotice(.failure("\(error)"))
        }
    }

    /// A copy of a member: what it is to ask about and what it carries.
    private struct Copying {
        let isCurrent: Bool
        let differing: [URL]
        let left: [String]
        let perform: () throws -> Void

        init(_ copy: CastMemberCopy) {
            isCurrent = copy.isCurrent
            differing = copy.differing
            left = copy.left
            perform = copy.perform
        }

        init(_ copy: PictureCopy) {
            isCurrent = copy.isCurrent
            differing = copy.differing
            left = []
            perform = copy.perform
        }
    }

    /// Update from Shared for a member of This Scene: nil where Shared has none of its name or the two are the same.
    private func update(_ member: CastMember) -> Copying? {
        guard let library else { return nil }
        switch member.kind {
        case .castMember: return ((try? library.update(member.file)) ?? nil).map(Copying.init)
        case .picture: return ((try? library.update(picture: member.file)) ?? nil).map(Copying.init)
        case .font: return ((try? library.update(font: member.file)) ?? nil).map(Copying.init)
        }
    }

    /// Add to Shared: the scene's member copied into the library, a cast member with the pictures it names and a picture
    /// with its note, asking first where a file there differs.
    @objc private func addToShared(_ sender: NSMenuItem) {
        guard let member = member(of: sender)?.member, let library else { return }
        copy(named: member.name, current: "The External Cast's `%@` is already the same.", question: "Replace `%@` in the External Cast?", done: "Added `%@` to the External Cast") {
            switch member.kind {
            case .castMember: return Copying(try library.add(member.file))
            case .picture: return Copying(try library.add(picture: member.file))
            case .font: return Copying(try library.add(font: member.file))
            }
        }
    }

    /// Update from Shared: Shared's member of the name copied over the scene's, asked first, since the scene's differs.
    @objc private func updateFromShared(_ sender: NSMenuItem) {
        guard let member = member(of: sender)?.member else { return }
        copy(named: member.name, current: "The Internal Cast's `%@` is already the External Cast's.", question: "Replace the Internal Cast's `%@` with the External Cast's?",
             done: "Updated `%@` from the External Cast") { self.update(member) }
    }

    private func copy(named name: String, current: String, question: String, done: String, _ make: () throws -> Copying?) {
        do {
            guard let copy = try make(), !copy.isCurrent else {
                onNotice(.note(String(format: current, name)))
                return
            }
            guard Asking.replace(String(format: question, name), copy.differing) else { return }
            try copy.perform()
            onNotice(.done(String(format: done, name) + (copy.left.isEmpty ? "." : ", without: " + copy.left.joined(separator: "; ") + "."), partial: !copy.left.isEmpty))
            filesChanged()
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}


extension LibraryPanel: NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout {
    func numberOfSections(in collectionView: NSCollectionView) -> Int { sections.count }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int { sections[section].members.count }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let cell = collectionView.makeItem(withIdentifier: Self.cellID, for: indexPath)
        guard let view = cell.view as? LibraryItemView else { return cell }
        let section = sections[indexPath.section]
        view.show(section.members[indexPath.item], part: section.part, note: showsNotes)
        view.onMenu = { [weak self] entry in self?.menu(for: entry) }
        view.onOpen = { [weak self] entry in self?.open(entry) }
        view.onSelect = { [weak self] entry, extending in self?.select(entry, extending: extending) }
        view.selected = isSelected(view.entry)
        picture(for: view)
        return cell
    }

    func collectionView(_ collectionView: NSCollectionView, viewForSupplementaryElementOfKind kind: NSCollectionView.SupplementaryElementKind, at indexPath: IndexPath) -> NSView {
        let view = collectionView.makeSupplementaryView(ofKind: kind, withIdentifier: Self.headID, for: indexPath)
        guard let head = view as? CastHeadView else { return view }
        let section = sections[indexPath.section], part = section.part
        // The Built-In Cast is Liven's own: nothing is made in it. Make Cast for Script… is the Internal Cast's.
        head.show(part: section.opensPart ? part.title : nil, new: section.opensPart && part != .builtIn,
                  script: section.opensPart && part == .scene, group: section.title)
        head.onNew = { [weak self] in self?.newCastMember(in: part) }
        head.onMenu = { [weak self] in self?.headMenu(for: section) }
        return view
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> NSSize {
        let cell = row.cell
        return NSSize(width: cell, height: CastGrid.pictureHeight(cell: cell) + 3 + Self.line + (showsNotes ? 1 + Self.line : 0))
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> NSSize {
        let s = sections[section]
        return NSSize(width: scroll.contentSize.width, height: CastHeadView.height(part: s.opensPart, group: s.title != nil, first: section == 0))
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout, insetForSectionAt section: Int) -> NSEdgeInsets {
        NSEdgeInsets(top: 0, left: Self.margin, bottom: section == sections.count - 1 ? Self.margin : 0, right: Self.margin)
    }
}

/// The grid's layout: a flow that lays out again, asking for the cells' size, whenever its width changes.
final class CastFlowLayout: NSCollectionViewFlowLayout {
    private var width: CGFloat = 0

    override func prepare() {
        super.prepare()
        width = collectionView?.bounds.width ?? 0
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: NSRect) -> Bool { newBounds.width != width }

    override func invalidationContext(forBoundsChange newBounds: NSRect) -> NSCollectionViewLayoutInvalidationContext {
        let context = super.invalidationContext(forBoundsChange: newBounds)
        (context as? NSCollectionViewFlowLayoutInvalidationContext)?.invalidateFlowLayoutDelegateMetrics = true
        return context
    }
}

/// A member as a cell shows it and its menu acts on it: which member, of which part.
final class CastEntry: NSObject {
    let member: CastMember
    let part: LibraryPanel.Part

    init(member: CastMember, part: LibraryPanel.Part) {
        self.member = member
        self.part = part
    }
}

/// A cell of the grid, whose view is a member's.
final class CastCell: NSCollectionViewItem {
    override func loadView() { view = LibraryItemView() }
}

/// A section's head: where the section opens a part, the part's title with its New Cast Member… button and, for
/// the Internal Cast, Make Cast for Script…, which the scene's window answers; and under it the group's title where
/// the part is arranged by category.
final class CastHeadView: NSView, NSCollectionViewElement {
    /// New Cast Member… pressed.
    var onNew: (() -> Void)?
    /// The head's menu, for a category's head: Audition All.
    var onMenu: (() -> NSMenu?)?

    private let title = NSTextField(labelWithString: "")
    private let group = NSTextField(labelWithString: "")
    private let new = NSButton()
    private let script = NSButton()
    private let partRow = NSStackView()

    private static let partHeight: CGFloat = 20, groupHeight: CGFloat = 16, between: CGFloat = 4, under: CGFloat = 6

    /// The height of a head: the part's row under the space that parts it from what is above, the group's title,
    /// and the space over the first row of cells.
    static func height(part: Bool, group: Bool, first: Bool) -> CGFloat {
        var height = under
        if part { height += (first ? LibraryPanel.margin : 14) + partHeight }
        if group { height += (part ? between : 12) + groupHeight }
        return height
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        title.font = Pane.title
        group.font = .systemFont(ofSize: Pane.captionSize, weight: .medium)
        group.textColor = .secondaryLabelColor
        new.image = NSImage(systemSymbolName: "plus", accessibilityDescription: "New Cast Member…")
        new.toolTip = "New Cast Member…"
        new.target = self
        new.action = #selector(pressedNew(_:))
        script.image = NSImage(systemSymbolName: "text.document", accessibilityDescription: CastForScript.title)
        script.toolTip = CastForScript.title
        script.target = nil
        script.action = #selector(DocumentWindowController.makeCastForScript(_:))
        for button in [new, script] {
            button.isBordered = false
            button.imagePosition = .imageOnly
        }
        partRow.setViews([title, new, script], in: .leading)
        partRow.spacing = 4
        let stack = NSStackView(views: [partRow, group])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = Self.between
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            partRow.heightAnchor.constraint(equalToConstant: Self.partHeight),
            group.heightAnchor.constraint(equalToConstant: Self.groupHeight),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: LibraryPanel.margin),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -LibraryPanel.margin),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.under),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Shows a part's title, nil where the section does not open one, its buttons, and a group's title or none.
    func show(part: String?, new showsNew: Bool, script showsScript: Bool, group name: String?) {
        title.stringValue = part ?? ""
        partRow.isHidden = part == nil
        new.isHidden = !showsNew
        script.isHidden = !showsScript
        group.stringValue = name ?? ""
        group.isHidden = name == nil
    }

    @objc private func pressedNew(_ sender: Any?) { onNew?() }

    override func menu(for event: NSEvent) -> NSMenu? { onMenu?() }
}

/// One member of the grid: its picture in a well, its name under it, and its note under that where it has one and
/// the cells are large enough to show it. It is dragged out as its file, as the Finder would drag it, so the window
/// takes either the same way. A view is used again for another member as the grid scrolls and is searched.
final class LibraryItemView: NSView, NSDraggingSource {
    /// The member shown.
    private(set) var entry: CastEntry?
    /// What its picture is of, by which a picture drawn finds the views that show it.
    var pictureKey: String?
    var onMenu: ((CastEntry) -> NSMenu?)?
    /// A double-click.
    var onOpen: ((CastEntry) -> Void)?
    /// A click, and whether it extends the selection (Command or Shift held).
    var onSelect: ((CastEntry, Bool) -> Void)?
    /// Whether the member is selected, which its well's outline shows.
    var selected = false {
        didSet { well.selected = selected }
    }
    /// The press a drag may start from.
    private var pressed: NSEvent?
    var image: NSImage? {
        get { well.picture.image }
        set { well.picture.image = newValue }
    }

    private let well = PictureWell()
    private let label = NSTextField(labelWithString: "")
    private let about = NSTextField(labelWithString: "")
    private var hasNote = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.font = Pane.caption
        label.alignment = .center
        label.lineBreakMode = .byTruncatingMiddle
        about.font = Pane.caption
        about.textColor = .secondaryLabelColor
        about.alignment = .center
        about.lineBreakMode = .byTruncatingTail
        for v in [well, label, about] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.leadingAnchor.constraint(equalTo: leadingAnchor).isActive = true
            v.trailingAnchor.constraint(equalTo: trailingAnchor).isActive = true
        }
        for text in [label, about] { text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) }
        NSLayoutConstraint.activate([
            well.topAnchor.constraint(equalTo: topAnchor),
            // A picture is 8 to 5 at every size.
            well.heightAnchor.constraint(equalTo: widthAnchor, multiplier: 5.0 / 8.0),
            label.topAnchor.constraint(equalTo: well.bottomAnchor, constant: 3),
            about.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 1),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Shows a member of a part, with its note where `shows` and it has one. The tooltip carries the note always.
    func show(_ listed: CastListing.Listed, part: LibraryPanel.Part, note shows: Bool) {
        let member = listed.member
        entry = CastEntry(member: member, part: part)
        pictureKey = nil
        image = nil
        label.stringValue = member.name
        about.stringValue = listed.note ?? ""
        hasNote = listed.note != nil
        toolTip = [member.name, listed.note, member.builtIn ? "In Liven's Built-In Cast" : member.file.path].compactMap { $0 }.joined(separator: "\n")
        self.shows(note: shows)
    }

    /// Whether the note is shown under the name, where there is one.
    func shows(note shows: Bool) { about.isHidden = !(shows && hasNote) }

    override func menu(for event: NSEvent) -> NSMenu? { entry.flatMap { onMenu?($0) } }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            pressed = nil
            if let entry { onOpen?(entry) }
        } else {
            pressed = event
            if let entry { onSelect?(entry, !event.modifierFlags.intersection([.command, .shift]).isEmpty) }
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let entry, let down = pressed, hypot(event.locationInWindow.x - down.locationInWindow.x, event.locationInWindow.y - down.locationInWindow.y) > 3 else { return }
        pressed = nil
        let dragged = NSDraggingItem(pasteboardWriter: entry.member.file as NSURL)
        dragged.setDraggingFrame(well.frame, contents: image)
        beginDraggingSession(with: [dragged], event: down, source: self)
    }

    override func mouseUp(with event: NSEvent) { pressed = nil }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}

/// The rounded well a picture sits in, in the appearance's own colors.
final class PictureWell: NSView {
    let picture = NSImageView()
    /// Drawn with the accent's outline while its member is selected.
    var selected = false {
        didSet { needsDisplay = true }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        picture.imageScaling = .scaleProportionallyUpOrDown
        picture.translatesAutoresizingMaskIntoConstraints = false
        addSubview(picture)
        NSLayoutConstraint.activate([
            picture.topAnchor.constraint(equalTo: topAnchor),
            picture.bottomAnchor.constraint(equalTo: bottomAnchor),
            picture.leadingAnchor.constraint(equalTo: leadingAnchor),
            picture.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = 5
        layer?.masksToBounds = true
        layer?.borderWidth = selected ? 2 : 1
        layer?.borderColor = (selected ? NSColor.controlAccentColor : NSColor.separatorColor).cgColor
        layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
    }
}
