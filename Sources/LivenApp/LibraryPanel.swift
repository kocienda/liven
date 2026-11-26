// The Cast, the sidebar's second tab: the members a scene can put on screen, props, pictures and fonts, in three parts.
// "This Scene" is what stands beside the open scene (`Cast.members(of:)`); "Shared" is the library folder's
// (`Library.members`); "Built In" is the cast of the scene's style, its style folder's `props/` and then the
// fallback styles' Liven carries, less any This Scene has its own of by name (`Cast.builtIns(besides:styles:)`),
// which a use names with nothing copied, and whose menu offers Insert in Scene alone.
// Each member is a picture, drawn by `LibraryPictures`, over its name and its note. The panel
// holds no state of its own: what it shows is what the folders hold, read again whenever one of them changes, so a
// file a person or a model adds appears. With no library folder chosen, Shared says so beside a Choose… button.
//
// At its head are a search box and the arrangement's control (`CastListing`): each part's members by name in one
// run, or under a head for each category, and in either less those the search leaves out as it is typed.
//
// An image dropped on a part joins it, copied into that part's `pictures/`, and a font file into its `fonts/`. A
// font's picture is its name in its own face. A member's menu inserts it in the scene,
// edits its note, and for one of This Scene copies it to Shared or updates it from there, asking before replacing a
// file that differs; a picture is also renamed, which carries every path in the scene that names it as one undo
// step, and moved to the Trash, said first where the scene still uses it. Styles and templates are not cast: the
// Style pop-up and File's template items are where they are used.

import AppKit
import LivenAppCore
import LivenKit

final class LibraryPanel: NSView {
    /// The least it is laid out for: two pictures to a row and the margins.
    static let width: CGFloat = 228
    static let margin: CGFloat = 12
    /// A picture's size in points: half the pixels the engine draws it at.
    static let picture = NSSize(width: LibraryPictures.width / 2, height: LibraryPictures.height / 2)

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
    }

    /// A line for the window's bar: what a copy left behind, or that there was nothing to do.
    var onNotice: (String) -> Void = { _ in }
    /// A prop to add to the scene at the center of its frame: a double-click on one of Shared or Built In, or Insert
    /// in Scene.
    var onInsert: (URL) -> Void = { _ in }
    /// A picture to add to the scene at the center of its frame: a double-click on one, or Insert in Scene.
    var onInsertPicture: (URL) -> Void = { _ in }
    /// A font to use in the scene: a double-click on one, or Insert in Scene. A lone text shape selected is set in
    /// it, and otherwise a line of text in it is added.
    var onInsertFont: (URL) -> Void = { _ in }
    /// A prop to open in a window of its own, and whether it is the scene's own: Edit Prop from a prop's menu, or
    /// a double-click on one of This Scene.
    var onEdit: (URL, Bool) -> Void = { _, _ in }
    /// A picture's rename, to be made as one undo step of the window's document.
    var onRename: (PictureRename) -> Void = { _ in }

    private let scroll = NSScrollView()
    private let column = FlippedView()
    private let sections = NSStackView()
    /// The search box and the arrangement's control, at the panel's head above what scrolls.
    private let search = NSSearchField()
    private let arrange = NSSegmentedControl()
    /// The parts as last read from their folders, which a search and the arrangement lay out again without reading.
    private var read: [(part: Part, members: [CastListing.Listed])] = []
    private var scene: URL?
    private var style: String?
    /// The library as last listed, to tell when the setting has moved.
    private var library: Library?
    private var listed = false
    private var watcher: PathWatcher?
    /// Each part as laid out, to tell which one a drop falls on.
    private var parts: [(part: Part, view: NSView)] = []
    /// The pictures drawn, by what each is of; emptied when a watched file changes.
    private var pictures: [String: NSImage] = [:]
    private var wells: [String: [LibraryItemView]] = [:]
    private var drawing: Set<String> = []
    /// Bumped when the pictures are emptied, so one still being drawn from the older files lands nowhere.
    private var generation = 0
    private let drawQueue = DispatchQueue(label: "com.kocienda.liven.cast", qos: .utility)

    override init(frame: NSRect) {
        super.init(frame: frame)
        sections.orientation = .vertical
        sections.alignment = .leading
        sections.spacing = 8
        sections.edgeInsets = NSEdgeInsets(top: Self.margin, left: Self.margin, bottom: Self.margin, right: Self.margin)
        column.addSubview(sections)
        scroll.documentView = column
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        for v in [scroll, column, sections] as [NSView] { v.translatesAutoresizingMaskIntoConstraints = false }
        addSubview(scroll)
        search.placeholderString = "Search"
        search.controlSize = .small
        search.font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
        search.sendsSearchStringImmediately = true
        search.sendsWholeSearchString = false
        search.target = self
        search.action = #selector(searched(_:))
        search.setAccessibilityLabel("Search Cast")
        arrange.segmentCount = CastListing.Arrangement.allCases.count
        arrange.trackingMode = .selectOne
        arrange.controlSize = .small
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
        NSLayoutConstraint.activate([
            head.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            head.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            head.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            scroll.topAnchor.constraint(equalTo: head.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            column.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            sections.topAnchor.constraint(equalTo: column.topAnchor),
            sections.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            sections.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            sections.bottomAnchor.constraint(equalTo: column.bottomAnchor),
        ])
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The scene the window shows and the style it names: whose folder is This Scene, and what a prop's picture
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

    /// Builds the parts from what was last read: each part's members in the arrangement chosen, less those the
    /// search leaves out. While a search is typed, a part with no member left is not shown, and one line says so
    /// where none of them has any.
    private func layOut() {
        wells = [:]
        parts = []
        sections.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let typed = search.stringValue.trimmingCharacters(in: .whitespaces)
        let arrangement = CastListing.arrangement
        for (part, members) in read {
            let groups = CastListing.groups(members, arrangement: arrangement, search: typed)
            if groups.isEmpty, !typed.isEmpty { continue }
            let none = part == .scene ? "Nothing beside this scene yet. Drop an image here to add a picture, or a font file to add a font."
                : "Nothing in the External Cast yet. Drop an image or a font file here, or add a cast member of the Internal Cast from its menu."
            var views: [NSView] = [part == .builtIn ? head(part.title) : withNewProp(part)]
            if groups.isEmpty { views.append(note(none, width: Self.width)) }
            for group in groups {
                if let title = group.title { views.append(subhead(title)) }
                views.append(grid(group.members.map { item($0, part) }, none: none))
            }
            add(self.part(part, views), above: 10)
        }
        if library == nil, typed.isEmpty {
            let choose = NSButton(title: "Choose…", target: nil, action: #selector(AppDelegate.chooseLibraryFolder(_:)))
            let shared = self.part(.shared, [head(Part.shared.title),
                                             note("No library folder is chosen. A library holds the External Cast: the cast members, pictures and fonts every scene can use.", width: Self.width), choose])
            // The External Cast stands under the Internal Cast, above the Built-In Cast.
            let at = sections.arrangedSubviews.count - (read.contains { $0.part == .builtIn } ? 1 : 0)
            sections.insertArrangedSubview(shared, at: max(0, at))
            sections.setCustomSpacing(10, after: shared)
        }
        if sections.arrangedSubviews.isEmpty { add(note("No member of the cast matches “\(typed)”.", width: Self.width)) }
    }

    /// What is typed in the search box: the parts laid out again, from the top.
    @objc private func searched(_ sender: NSSearchField) {
        layOut()
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// The arrangement chosen: kept, and the parts laid out again.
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

    /// A folder gained or lost a file, or a file listed changed: every picture is drawn again from what is there.
    private func filesChanged() {
        pictures = [:]
        drawing = []
        generation += 1
        list()
    }

    private func add(_ view: NSView, above: CGFloat? = nil) {
        if let above, let last = sections.arrangedSubviews.last { sections.setCustomSpacing(above, after: last) }
        sections.addArrangedSubview(view)
    }

    /// A part: its views one under another, kept to tell which part a drop falls on.
    private func part(_ part: Part, _ views: [NSView]) -> NSView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        parts.append((part, stack))
        return stack
    }

    private func head(_ title: String) -> NSTextField {
        let l = NSTextField(labelWithString: title)
        l.font = .systemFont(ofSize: NSFont.systemFontSize(for: .small), weight: .semibold)
        return l
    }

    /// A group's head within a part: its category's title.
    private func subhead(_ title: String) -> NSTextField {
        let l = NSTextField(labelWithString: title)
        l.font = .systemFont(ofSize: NSFont.systemFontSize(for: .mini), weight: .medium)
        l.textColor = .secondaryLabelColor
        return l
    }

    /// A part's head with a New Prop… button at its end, which writes into that part's `props/`.
    /// This Scene's carries Make Cast for Script… beside it, which the scene's window answers.
    private func withNewProp(_ part: Part) -> NSView {
        let button = NSButton(image: NSImage(systemSymbolName: "plus", accessibilityDescription: "New Cast Member…") ?? NSImage(), target: self, action: #selector(newProp(_:)))
        button.isBordered = false
        button.toolTip = "New Cast Member…"
        button.tag = part == .scene ? 0 : 1
        var views = [head(part.title), button]
        if part == .scene {
            let script = NSButton(image: NSImage(systemSymbolName: "text.document", accessibilityDescription: CastForScript.title) ?? NSImage(),
                                  target: nil, action: #selector(DocumentWindowController.makeCastForScript(_:)))
            script.isBordered = false
            script.toolTip = CastForScript.title
            views.append(script)
        }
        let row = NSStackView(views: views)
        row.spacing = 4
        return row
    }

    /// New Prop… from a part's head: the starter written into its `props/` and opened, as the scene's own where the
    /// part is This Scene.
    @objc private func newProp(_ sender: NSButton) {
        let part: Part = sender.tag == 0 ? .scene : .shared
        guard let props = propsFolder(of: part) else { return }
        (NSApp.delegate as? AppDelegate)?.newProp(in: props, scene: part == .scene ? scene : nil, part: part.title)
    }

    private func note(_ text: String, width: CGFloat) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: text)
        l.font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
        l.textColor = .secondaryLabelColor
        l.preferredMaxLayoutWidth = width - 2 * Self.margin
        return l
    }

    /// The items two to a row; a line saying there are none where there are none.
    private func grid(_ items: [LibraryItemView], none: String) -> NSView {
        guard !items.isEmpty else { return note(none, width: Self.width) }
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 8
        for start in stride(from: 0, to: items.count, by: 2) {
            let row = NSStackView(views: Array(items[start ..< min(start + 2, items.count)]))
            row.spacing = Self.margin
            row.alignment = .top
            rows.addArrangedSubview(row)
        }
        return rows
    }

    private func item(_ listed: CastListing.Listed, _ part: Part) -> LibraryItemView {
        let view = LibraryItemView(member: listed.member, note: listed.note, part: part)
        view.onMenu = { [weak self] item in self?.menu(for: item) }
        view.onOpen = { [weak self] item in
            switch (item.member.kind, item.part) {
            case (.prop, .scene): self?.onEdit(item.member.file, true)
            case (.prop, .shared), (.prop, .builtIn): self?.onInsert(item.member.file)
            case (.picture, _): self?.onInsertPicture(item.member.file)
            case (.font, _): self?.onInsertFont(item.member.file)
            }
        }
        picture(for: view)
        return view
    }

    // MARK: pictures

    /// Shows the item's picture: the one already drawn, or one drawn now off the main thread.
    private func picture(for view: LibraryItemView) {
        let settings = Settings(), styles = settings.stylesFolder, style = self.style, file = view.member.file
        let behaviors = settings.library?.folder(.behaviors), bingo = settings.library?.folder(.bingo)
        let key: String
        let draw: () -> CGImage?
        switch view.member.kind {
        case .prop:
            key = "prop \(file.path) \(style ?? "")"
            draw = { LibraryPictures.prop(file, style: style, styles: styles, behaviors: behaviors, bingo: bingo) }
        case .picture:
            key = "picture \(file.path)"
            draw = { LibraryPictures.picture(file) }
        case .font:
            // Its name in the label's color, which the appearance decides: the well is clear behind it.
            let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let ink = CGColor(gray: dark ? 0.92 : 0.12, alpha: 1)
            key = "font \(file.path) \(dark)"
            draw = { LibraryPictures.font(file, ink: ink) }
        }
        if let drawn = pictures[key] {
            view.image = drawn
            return
        }
        wells[key, default: []].append(view)
        guard drawing.insert(key).inserted else { return }
        let gen = generation
        drawQueue.async { [weak self] in
            let image = autoreleasepool(invoking: draw)
            DispatchQueue.main.async { [weak self] in self?.drew(image, key, generation: gen) }
        }
    }

    private func drew(_ image: CGImage?, _ key: String, generation gen: Int) {
        guard gen == generation else { return }
        drawing.remove(key)
        guard let image else { return }
        let picture = NSImage(cgImage: image, size: Self.picture)
        pictures[key] = picture
        wells[key]?.forEach { $0.image = picture }
    }

    /// A font's name is drawn in the appearance's ink, so it is drawn again when the appearance changes.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if listed { list() }
    }

    // MARK: a drop

    /// The part a point of the window falls in: the one under it, and otherwise This Scene above Shared's top and
    /// Shared below it.
    private func part(at point: NSPoint) -> Part? {
        for (part, view) in parts where view.bounds.contains(view.convert(point, from: nil)) { return part }
        guard let shared = parts.first(where: { $0.part == .shared }) else { return parts.first?.part }
        let top = shared.view.convert(shared.view.bounds, to: nil).maxY
        return point.y <= top || !parts.contains { $0.part == .scene } ? .shared : .scene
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

    /// An SVG drawing dropped on a part: converted into paths and written into the part's `props/` as a prop.
    private func importDrawing(_ file: URL, into props: URL, part: Part) -> Bool {
        switch Dropping.onPanel(drawing: file, intoProps: props, part: part.title) {
        case .nothing(let why):
            onNotice(why)
            return false
        case .prop(let text, let to, let report):
            do {
                try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
                try text.write(to: to, atomically: true, encoding: .utf8)
                onNotice(report)
                filesChanged()
                return true
            } catch {
                onNotice("\(error)")
                return false
            }
        }
    }

    private func dropped(_ sender: NSDraggingInfo) -> URL? {
        (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let file = dropped(sender), let part = part(at: sender.draggingLocation) else { return [] }
        if Cast.isFont(file) { return fontsFolder(of: part) != nil ? .copy : [] }
        guard Cast.isImage(file) else { return [] }
        if Dropping.isDrawing(file) { return propsFolder(of: part) != nil ? .copy : [] }
        guard picturesFolder(of: part) != nil else { return [] }
        return .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let file = dropped(sender), Dropping.isDrawing(file), let part = part(at: sender.draggingLocation), let props = propsFolder(of: part) {
            return importDrawing(file, into: props, part: part)
        }
        guard let file = dropped(sender), let part = part(at: sender.draggingLocation) else { return false }
        let font = Cast.isFont(file)
        guard let folder = font ? fontsFolder(of: part) : picturesFolder(of: part) else { return false }
        switch font ? Dropping.onPanel(font: file, into: folder, part: part.title) : Dropping.onPanel(file, into: folder, part: part.title) {
        case .nothing(let why):
            onNotice(why)
            return false
        case .copy(let copy):
            guard Asking.replace("Replace `\(copy.name)` in the \(part.title)?", copy.differing) else { return false }
            do {
                try copy.perform()
                onNotice(font ? Dropping.added(font: copy, to: part.title) : "Added `\(copy.name)` to the \(part.title).")
                filesChanged()
                return true
            } catch {
                onNotice("\(error)")
                return false
            }
        }
    }

    // MARK: a member's menu

    private func menu(for item: LibraryItemView) -> NSMenu? {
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
        add("Insert in Scene", #selector(insertInScene(_:)), enabled: scene != nil)
        // A built-in is Liven's own: there is no file to edit, rename, note or trash.
        guard item.part != .builtIn else { return menu }
        switch member.kind {
        case .prop: add("Edit Cast Member", #selector(editProp(_:)))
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
        if member.kind != .prop {
            menu.addItem(.separator())
            add("Move to Trash…", #selector(moveToTrash(_:)))
        }
        return menu
    }

    private func member(of sender: NSMenuItem) -> LibraryItemView? { sender.representedObject as? LibraryItemView }

    @objc private func insertInScene(_ sender: NSMenuItem) {
        guard let member = member(of: sender)?.member else { return }
        switch member.kind {
        case .prop: onInsert(member.file)
        case .picture: onInsertPicture(member.file)
        case .font: onInsertFont(member.file)
        }
    }

    @objc private func editProp(_ sender: NSMenuItem) {
        if let item = member(of: sender) { onEdit(item.member.file, item.part == .scene) }
    }

    /// Rename…: the new name asked for, then the rename handed to the window, which makes it one undo step.
    @objc private func rename(_ sender: NSMenuItem) {
        guard let item = member(of: sender) else { return }
        let member = item.member
        let uses = item.part == .scene ? scene.map { Cast.uses(of: member.file, in: $0).count } ?? 0 : 0
        let carried = uses == 0 ? "" : uses == 1 ? " The one path in this scene that names it is rewritten." : " The \(uses) paths in this scene that name it are rewritten."
        guard let typed = Asking.name("Rename the picture `\(member.name)`", detail: "Its image and its note are renamed." + carried,
                                      start: member.name, button: "Rename")?.name else { return }
        do {
            onRename(try PictureRename(member, to: typed, in: item.part == .scene ? scene : nil))
            filesChanged()
        } catch {
            onNotice("\(error)")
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
            onNotice("\(error)")
        }
    }

    /// A note's change written, with its undo.
    private func write(_ change: FileWrite) {
        do {
            try change.apply()
        } catch {
            onNotice("\(error)")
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
            : "This scene names it in \(removal.uses == 1 ? "one place" : "\(removal.uses) places"), which will draw nothing until they name another picture."
        alert.addButton(withTitle: "Move to Trash")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try removal.perform()
            onNotice("Moved `\(item.member.name)` to the Trash.")
            filesChanged()
        } catch {
            onNotice("\(error)")
        }
    }

    /// A copy of a member: what it is to ask about and what it carries.
    private struct Copying {
        let isCurrent: Bool
        let differing: [URL]
        let left: [String]
        let perform: () throws -> Void

        init(_ copy: PropCopy) {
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
        case .prop: return ((try? library.update(member.file)) ?? nil).map(Copying.init)
        case .picture: return ((try? library.update(picture: member.file)) ?? nil).map(Copying.init)
        case .font: return ((try? library.update(font: member.file)) ?? nil).map(Copying.init)
        }
    }

    /// Add to Shared: the scene's member copied into the library, a prop with the pictures it names and a picture
    /// with its note, asking first where a file there differs.
    @objc private func addToShared(_ sender: NSMenuItem) {
        guard let member = member(of: sender)?.member, let library else { return }
        copy(named: member.name, current: "The External Cast's `%@` is already the same.", question: "Replace `%@` in the External Cast?", done: "Added `%@` to the External Cast") {
            switch member.kind {
            case .prop: return Copying(try library.add(member.file))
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
                onNotice(String(format: current, name))
                return
            }
            guard Asking.replace(String(format: question, name), copy.differing) else { return }
            try copy.perform()
            onNotice(String(format: done, name) + (copy.left.isEmpty ? "." : ", without: " + copy.left.joined(separator: "; ") + "."))
            filesChanged()
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

/// One member of the panel: its picture in a well, its name under it, and its note under that where it has one. It
/// is dragged out as its file, as the Finder would drag it, so the window takes either the same way.
final class LibraryItemView: NSView, NSDraggingSource {
    let member: CastMember
    let part: LibraryPanel.Part
    var onMenu: ((LibraryItemView) -> NSMenu?)?
    /// A double-click.
    var onOpen: ((LibraryItemView) -> Void)?
    /// The press a drag may start from.
    private var pressed: NSEvent?
    var image: NSImage? {
        get { well.picture.image }
        set { well.picture.image = newValue }
    }

    private let well = PictureWell()

    init(member: CastMember, note: String?, part: LibraryPanel.Part) {
        self.member = member
        self.part = part
        super.init(frame: .zero)
        let label = NSTextField(labelWithString: member.name)
        label.font = .systemFont(ofSize: NSFont.systemFontSize(for: .mini))
        label.alignment = .center
        label.lineBreakMode = .byTruncatingMiddle
        let about = NSTextField(labelWithString: note ?? "")
        about.font = .systemFont(ofSize: NSFont.systemFontSize(for: .mini))
        about.textColor = .secondaryLabelColor
        about.alignment = .center
        about.lineBreakMode = .byTruncatingTail
        about.isHidden = note == nil
        toolTip = [member.name, note, member.builtIn ? "In Liven's Built-In Cast" : member.file.path].compactMap { $0 }.joined(separator: "\n")
        let lines = NSStackView(views: [label, about])
        lines.orientation = .vertical
        lines.spacing = 1
        for v in [well, lines] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: LibraryPanel.picture.width),
            well.topAnchor.constraint(equalTo: topAnchor),
            well.leadingAnchor.constraint(equalTo: leadingAnchor),
            well.trailingAnchor.constraint(equalTo: trailingAnchor),
            well.heightAnchor.constraint(equalToConstant: LibraryPanel.picture.height),
            lines.topAnchor.constraint(equalTo: well.bottomAnchor, constant: 3),
            lines.leadingAnchor.constraint(equalTo: leadingAnchor),
            lines.trailingAnchor.constraint(equalTo: trailingAnchor),
            lines.bottomAnchor.constraint(equalTo: bottomAnchor),
            label.widthAnchor.constraint(equalTo: lines.widthAnchor),
            about.widthAnchor.constraint(equalTo: lines.widthAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func menu(for event: NSEvent) -> NSMenu? { onMenu?(self) }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            pressed = nil
            onOpen?(self)
        } else {
            pressed = event
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let down = pressed, hypot(event.locationInWindow.x - down.locationInWindow.x, event.locationInWindow.y - down.locationInWindow.y) > 3 else { return }
        pressed = nil
        let dragged = NSDraggingItem(pasteboardWriter: member.file as NSURL)
        dragged.setDraggingFrame(well.frame, contents: image)
        beginDraggingSession(with: [dragged], event: down, source: self)
    }

    override func mouseUp(with event: NSEvent) { pressed = nil }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}

/// The rounded well a picture sits in, in the appearance's own colors.
final class PictureWell: NSView {
    let picture = NSImageView()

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
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
    }
}
