// The library panel, down the window's left side: Props, Styles and Templates, each a grid of items with a picture
// drawn by the engine and a name. Props has two parts, "This Scene", the `props/` beside the open scene, and
// "Library". The panel holds no state of its own: what it shows is what the folders hold, read again whenever one
// of them changes, so a file a person or a model adds appears. With no library folder chosen it says so beside a
// Choose… button, and still lists the scene's own props. A prop of "This Scene" has a menu: Add to Library copies
// it out, Update from Library copies the library's over it, and either asks before replacing a file that differs.

import AppKit
import LivenAppCore
import LivenKit

final class LibraryPanel: NSView {
    static let width: CGFloat = 228
    static let separator: CGFloat = 1
    static let margin: CGFloat = 12
    /// A picture's size in points: half the pixels the engine draws it at.
    static let picture = NSSize(width: LibraryPictures.width / 2, height: LibraryPictures.height / 2)

    /// A line for the window's bar: what a copy left behind, or that there was nothing to do.
    var onNotice: (String) -> Void = { _ in }
    /// A prop to add to the scene at the centre of its frame: a double-click on one of "Library", or Insert in
    /// Scene from a prop's menu.
    var onInsert: (URL) -> Void = { _ in }
    /// A template to start a new scene from: a double-click on one.
    var onTemplate: (URL) -> Void = { _ in }
    /// A prop to open in a window of its own, and whether it is the scene's own: Edit Prop from a prop's menu, or
    /// a double-click on one of "This Scene".
    var onEdit: (URL, Bool) -> Void = { _, _ in }

    private let scroll = NSScrollView()
    private let column = FlippedView()
    private let sections = NSStackView()
    private var scene: URL?
    private var style: String?
    /// The library as last listed, to tell when the setting has moved.
    private var library: Library?
    private var listed = false
    private var watcher: PathWatcher?
    /// The pictures drawn, by what each is of; emptied when a watched file changes.
    private var pictures: [String: NSImage] = [:]
    private var wells: [String: [LibraryItemView]] = [:]
    private var drawing: Set<String> = []
    /// Bumped when the pictures are emptied, so one still being drawn from the older files lands nowhere.
    private var generation = 0
    private let drawQueue = DispatchQueue(label: "com.kocienda.liven.library", qos: .utility)

    override init(frame: NSRect) {
        super.init(frame: frame)
        let line = NSBox()
        line.boxType = .separator
        sections.orientation = .vertical
        sections.alignment = .leading
        sections.spacing = 8
        sections.edgeInsets = NSEdgeInsets(top: Self.margin, left: Self.margin, bottom: Self.margin, right: Self.margin)
        column.addSubview(sections)
        scroll.documentView = column
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        for v in [line, scroll, column, sections] as [NSView] { v.translatesAutoresizingMaskIntoConstraints = false }
        addSubview(scroll)
        addSubview(line)
        NSLayoutConstraint.activate([
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.topAnchor.constraint(equalTo: topAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.widthAnchor.constraint(equalToConstant: Self.separator),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: line.leadingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            column.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            column.widthAnchor.constraint(equalToConstant: Self.width - Self.separator),
            sections.topAnchor.constraint(equalTo: column.topAnchor),
            sections.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            sections.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            sections.bottomAnchor.constraint(equalTo: column.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The scene the window shows and the style it names: whose `props/` is "This Scene", and what a prop's
    /// picture is drawn in.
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

    /// Reads the folders and builds the sections from what they hold.
    private func list() {
        library = Settings().library
        listed = true
        wells = [:]
        sections.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var files: [URL] = []

        add(head(Library.Section.props.title))
        if let scene {
            let own = Library.props(of: scene)
            files += own.map(\.file)
            add(subhead("This Scene"))
            add(grid(own.map { item(.sceneProp, $0.name, $0.file) }, none: "No props beside this scene."))
        }
        if let library {
            let props = library.props, styles = library.styles, templates = library.templates
            files += props.map(\.file) + styles.compactMap(\.file) + templates.map(\.file)
            add(subhead("Library"))
            add(grid(props.map { item(.libraryProp, $0.name, $0.file) }, none: "No props yet."))
            add(head(Library.Section.styles.title), above: 10)
            add(grid(styles.map { item(.style, $0.name, $0.file, title: $0.title) }, none: "No styles yet."))
            add(head(Library.Section.templates.title), above: 10)
            add(grid(templates.map { item(.template, $0.name, $0.file) }, none: "No templates yet."))
        } else {
            add(note("No library folder is chosen. A library holds the props, styles and templates every scene can use."), above: 10)
            add(NSButton(title: "Choose…", target: nil, action: #selector(AppDelegate.chooseLibraryFolder(_:))))
        }

        let folders = library?.watched(scene: scene) ?? scene.map { [Library.propsFolder(of: $0)] } ?? []
        let watched = folders + files
        if let watcher { watcher.watch(watched) } else { watcher = PathWatcher(watched) { [weak self] in self?.filesChanged() } }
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

    private func head(_ title: String) -> NSTextField {
        let l = NSTextField(labelWithString: title)
        l.font = .systemFont(ofSize: NSFont.systemFontSize(for: .small), weight: .semibold)
        return l
    }

    private func subhead(_ title: String) -> NSTextField {
        let l = NSTextField(labelWithString: title)
        l.font = .systemFont(ofSize: NSFont.systemFontSize(for: .mini), weight: .medium)
        l.textColor = .secondaryLabelColor
        return l
    }

    private func note(_ text: String) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: text)
        l.font = .systemFont(ofSize: NSFont.systemFontSize(for: .small))
        l.textColor = .secondaryLabelColor
        l.preferredMaxLayoutWidth = Self.width - 2 * Self.margin
        return l
    }

    /// The items two to a row; a line saying there are none where there are none.
    private func grid(_ items: [LibraryItemView], none: String) -> NSView {
        guard !items.isEmpty else { return note(none) }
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

    private func item(_ kind: LibraryItemView.Kind, _ name: String, _ file: URL?, title: String? = nil) -> LibraryItemView {
        let view = LibraryItemView(kind: kind, name: name, title: title ?? name, file: file)
        view.onMenu = { [weak self] item in self?.menu(for: item) }
        view.onOpen = { [weak self] item in
            guard let file = item.file else { return }
            switch item.kind {
            case .libraryProp: self?.onInsert(file)
            case .template: self?.onTemplate(file)
            case .sceneProp: self?.onEdit(file, true)
            case .style: break
            }
        }
        picture(for: view)
        return view
    }

    // MARK: pictures

    /// Shows the item's picture: the one already drawn, or one drawn now off the main thread.
    private func picture(for view: LibraryItemView) {
        let styles = Settings().stylesFolder, style = self.style, library = self.library
        let key: String
        let draw: () -> CGImage?
        switch view.kind {
        case .sceneProp, .libraryProp:
            guard let file = view.file else { return }
            key = "prop \(file.path) \(style ?? "")"
            draw = { LibraryPictures.prop(file, style: style, styles: styles) }
        case .style:
            let name = view.name, folder = library?.folder(.styles)
            key = "style \(name)"
            draw = { LibraryPictures.style(named: name, styles: folder) }
        case .template:
            guard let file = view.file, let library else { return }
            key = "template \(file.path)"
            draw = { LibraryPictures.template(file, library: library) }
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

    // MARK: a prop's menu

    private func menu(for item: LibraryItemView) -> NSMenu? {
        guard let file = item.file, item.kind != .style else { return nil }
        let menu = NSMenu()
        menu.autoenablesItems = false
        if item.kind == .template {
            let new = NSMenuItem(title: "New Scene from Template…", action: #selector(newFromTemplate(_:)), keyEquivalent: "")
            new.target = self
            new.representedObject = file
            menu.addItem(new)
            return menu
        }
        let insert = NSMenuItem(title: "Insert in Scene", action: #selector(insertInScene(_:)), keyEquivalent: "")
        insert.target = self
        insert.representedObject = file
        menu.addItem(insert)
        let edit = NSMenuItem(title: "Edit Prop", action: #selector(editProp(_:)), keyEquivalent: "")
        edit.target = self
        edit.representedObject = item
        menu.addItem(edit)
        guard item.kind == .sceneProp else { return menu }
        menu.addItem(.separator())
        let add = NSMenuItem(title: "Add to Library", action: #selector(addToLibrary(_:)), keyEquivalent: "")
        let update = NSMenuItem(title: "Update from Library", action: #selector(updateFromLibrary(_:)), keyEquivalent: "")
        for i in [add, update] {
            i.target = self
            i.representedObject = file
            menu.addItem(i)
        }
        add.isEnabled = library != nil
        // Offered only where the library has a prop of the name and a file of it differs from the scene's.
        update.isEnabled = ((try? library?.update(file)) ?? nil) != nil
        return menu
    }

    @objc private func insertInScene(_ sender: NSMenuItem) {
        if let file = sender.representedObject as? URL { onInsert(file) }
    }

    @objc private func editProp(_ sender: NSMenuItem) {
        if let item = sender.representedObject as? LibraryItemView, let file = item.file { onEdit(file, item.kind == .sceneProp) }
    }

    @objc private func newFromTemplate(_ sender: NSMenuItem) {
        if let file = sender.representedObject as? URL { onTemplate(file) }
    }

    /// Add to Library: the scene's prop copied into the library's `props/` with the pictures it names, asking
    /// first where a file there differs.
    @objc private func addToLibrary(_ sender: NSMenuItem) {
        guard let file = sender.representedObject as? URL, let library else { return }
        copy(named: file.deletingPathExtension().lastPathComponent, current: "The library's `%@` is already the same.",
             question: "Replace `%@` in the library?", done: "Added `%@` to the library") { try library.add(file) }
    }

    /// Update from Library: the library's prop of the name copied over the scene's, asked first, since the
    /// scene's differs.
    @objc private func updateFromLibrary(_ sender: NSMenuItem) {
        guard let file = sender.representedObject as? URL, let library else { return }
        copy(named: file.deletingPathExtension().lastPathComponent, current: "The scene's `%@` is already the library's.",
             question: "Replace this scene's `%@` with the library's?", done: "Updated `%@` from the library") { try library.update(file) }
    }

    private func copy(named name: String, current: String, question: String, done: String, _ make: () throws -> PropCopy?) {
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

/// One item of the panel: its picture in a well, and its name under it. It is dragged out as its file, as the
/// Finder would drag it, so the window takes either the same way; the built-in look, which has no file, goes as
/// its name.
final class LibraryItemView: NSView, NSDraggingSource {
    enum Kind { case sceneProp, libraryProp, style, template }
    /// A style dragged by its name, for one that has no file.
    static let styleName = NSPasteboard.PasteboardType("com.kocienda.liven.style-name")

    let kind: Kind
    /// The name it is used under; `title` is what is shown, which for the built-in look says so.
    let name: String
    let file: URL?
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

    init(kind: Kind, name: String, title: String, file: URL?) {
        self.kind = kind
        self.name = name
        self.file = file
        super.init(frame: .zero)
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: NSFont.systemFontSize(for: .mini))
        label.alignment = .center
        label.lineBreakMode = .byTruncatingMiddle
        toolTip = file?.path ?? title
        for v in [well, label] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: LibraryPanel.picture.width),
            well.topAnchor.constraint(equalTo: topAnchor),
            well.leadingAnchor.constraint(equalTo: leadingAnchor),
            well.trailingAnchor.constraint(equalTo: trailingAnchor),
            well.heightAnchor.constraint(equalToConstant: LibraryPanel.picture.height),
            label.topAnchor.constraint(equalTo: well.bottomAnchor, constant: 3),
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.trailingAnchor.constraint(equalTo: trailingAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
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
        let writer: NSPasteboardWriting
        if let file {
            writer = file as NSURL
        } else {
            let item = NSPasteboardItem()
            item.setString(name, forType: Self.styleName)
            writer = item
        }
        let dragged = NSDraggingItem(pasteboardWriter: writer)
        dragged.setDraggingFrame(well.frame, contents: image)
        beginDraggingSession(with: [dragged], event: down, source: self)
    }

    override func mouseUp(with event: NSEvent) { pressed = nil }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}

/// The rounded well a picture sits in, in the appearance's own colours.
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
