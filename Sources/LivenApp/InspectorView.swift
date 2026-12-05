// The inspector: the Property Inspector along a window's right edge, on Keynote's measurements (`Pane`). It is one
// accordion of sections (Underling's `UnderlingAccordionView`), each a pane of fields under a header that opens and
// closes it, behind a 1 pt separator on its leading edge. Above the list is its stretch of the window's top rail
// (`Pane.rail`), which says what is selected and where it is in the file, and under that the selection's name and the
// notes that say why its fields are locked or held by a state; none of these are sections. The States section (`StatesPane`) is the
// window's, kept across every build, and told the scene's states by the window apart from the rest.
//
// Which sections there are, their order at first and which start closed are `InspectorSections`'; a section that does
// not apply to the window or the selection is hidden and keeps its place. The order and what is closed are the
// user's, kept for every window under one autosave name, and View ▸ Reset Inspector Sections puts the first ones back.
//
// The window's controller tells it what is selected, where everything stands at the playhead, and the document,
// whenever any of the three changes. The selection's sections are built again only when what is selected changes kind
// or count, and the scene's when the document changes; otherwise the controls read what they show again, so a field
// being typed in keeps its text unless its value changed from elsewhere.

import AppKit
import LivenAppCore
import LivenKit
import Underling

final class InspectorView: NSView, UnderlingAccordionViewDelegate {
    /// The separator's width.
    static let separator: CGFloat = 1
    /// What the inspector takes of a window: the separator, a pane, and a scroller where scrollers always show.
    @MainActor static var width: CGFloat { separator + Pane.width + Pane.scroller }

    /// The name every window's sections are kept under in the user defaults.
    static let autosaveName = "Liven Inspector"
    /// Posted when the sections are put back as they first were, for every window's inspector to do the same.
    static let resetNotification = Notification.Name("LivenInspectorSectionsReset")

    /// View ▸ Reset Inspector Sections: the order and what is closed forgotten, in every window.
    static func resetSections() {
        UserDefaults.standard.removeObject(forKey: UnderlingAccordionArrangement.Saved.key(autosaveName))
        NotificationCenter.default.post(name: resetNotification, object: nil)
    }

    private let scroll = NSScrollView()
    private var accordion = UnderlingAccordionView()
    private var items: [InspectorSection: UnderlingAccordionItem] = [:]
    /// The inspector's stretch of the top rail: what is selected in a word or two, and where it is in the file.
    private let rail = NSView()
    private lazy var railTitle = LiveLabel(font: Pane.title) { [weak self] in self?.headTitle ?? "" }
    private lazy var railPlace = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) { [weak self] in
        self?.headPlace ?? ""
    }
    /// What stands between the rail and the sections: the selection's name and the notes on it.
    private let head = NSStackView()
    private let headRule = NSBox()
    /// The States section's body: Rest and the scene's states, the one the Stage shows chosen.
    let states = StatesPane()
    /// The Markers section's body: the markers the Score draws, the one selected there selected here.
    let markers = MarkersPane()

    /// A change a control makes, for the window to save.
    var onEdit: (Edit) -> Void = { _ in }
    /// A change that uses a library's move, saved with the move's copy beside the scene as one undo step.
    var onEditCopying: (Edit, MoveCopy) -> Void = { _, _ in }
    /// A change a control is in the middle of (a slider dragged, a stepper held), for the window to draw unsaved.
    var onPreview: (Edit) -> Void = { _ in }
    /// A thing renamed in the Name pane to what was typed, for the window to rename through the file or refuse.
    var onRename: (SceneFile.Address, String) -> Void = { _, _ in }
    /// A time to put the playhead on: a still clicked in the Stills section.
    var onGoTo: (Double) -> Void = { _ in }

    /// What the panes read: the selection, the layout and the document as last told.
    private let context = Inspecting()
    /// The change being previewed, saved when the mouse comes up.
    private var tracked: Edit?
    /// What the selection's sections were built for, and the scene's.
    private var selectionShown: SelectionKey?
    private var sceneShown: SceneKey?
    /// The scene's key as last read, and the version of the document it was read at: the style behind it is read from
    /// its file, which is not done again until the document changes.
    private var sceneRead: (document: ObjectIdentifier, version: Int, key: SceneKey)?
    /// The sections with something in them, as last built.
    private var filled: Set<InspectorSection> = []
    /// The facts the sections are chosen by, as last built.
    private var situation = InspectorSections.Situation(window: .scene)
    /// The member shown alone whose face is set only to look at, as last told.
    private var looking: FaceLooking?

    private struct SelectionKey: Equatable {
        var kinds: [SceneLayout.Item.Kind?]
        /// Whether any of it is locked, which grays every field.
        var locked: Bool
        var state: String?
        var castMemberWindow: Bool
        /// The face set to look at, by what its section is built for (`FaceLooking.signature`).
        var looking: String?
    }

    private struct SceneKey: Equatable {
        /// Why the scene's controls write nothing.
        var why: String?
        var stills: [String]
        var data: [DataListing.Row]
        var references: [String]
        /// The Style section's palette rows, or a cast member's window's param names.
        var rows: [String]
    }

    /// The panes of the sections being built, and what goes above them.
    private struct Assembly {
        var head: [NSView] = []
        var bodies: [InspectorSection: [NSView]] = [:]

        /// The sections a pane titled so goes into, its title then said by the section's header.
        static let titled: [String: InspectorSection] = [
            "Font": .font, "Position": .position, "Size": .size, "Rotate": .rotate, "Clock": .clock,
            "In Each Frame": .inEachFrame, "Params": .params, "Face": .face, "Acts": .acts, "Note": .note,
            "Document": .document, "Stills": .stills, "Data": .data, "References": .references, "Cells": .cells,
            "Style": .style, "View": .view,
        ]

        /// Puts each pane in the section its title names, or one with no such title in `untitled`.
        mutating func put(_ views: [NSView], untitled: InspectorSection, named: [String: InspectorSection] = titled) {
            for view in views {
                let pane = view as? PaneStack
                if let pane, let title = pane.title, let section = named[title] {
                    if section.title == title { pane.dropTitle() }
                    bodies[section, default: []].append(view)
                } else {
                    bodies[untitled, default: []].append(view)
                }
            }
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        context.edit = { [weak self] in self?.edit($0) }
        context.track = { [weak self] in self?.track($0) }
        context.editCopying = { [weak self] edit, copy in
            guard let self else { return }
            self.onEditCopying(edit, copy)
            self.refreshShown()
        }
        context.rename = { [weak self] address, typed in
            guard let self else { return }
            self.onRename(address, typed)
            // A refused name goes back to the one the file has.
            self.refreshShown()
        }
        let line = NSBox()
        line.boxType = .separator
        headRule.boxType = .separator
        headRule.isHidden = true

        head.orientation = .vertical
        head.alignment = .leading
        head.spacing = 0
        head.edgeInsets = NSEdgeInsets(top: 0, left: Pane.margin, bottom: 0, right: Pane.margin)
        head.setAccessibilityLabel("Property Inspector")

        let railRule = RailRule()
        railPlace.alignment = .right
        railTitle.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        railTitle.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        for v in [railTitle, railPlace, railRule] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            rail.addSubview(v)
        }

        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        makeAccordion()
        for v in [line, rail, head, headRule, scroll] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.topAnchor.constraint(equalTo: topAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.widthAnchor.constraint(equalToConstant: Self.separator),
            rail.topAnchor.constraint(equalTo: topAnchor),
            rail.leadingAnchor.constraint(equalTo: line.trailingAnchor),
            rail.trailingAnchor.constraint(equalTo: trailingAnchor),
            rail.heightAnchor.constraint(equalToConstant: Pane.rail),
            railTitle.leadingAnchor.constraint(equalTo: rail.leadingAnchor, constant: Pane.railInset),
            railTitle.centerYAnchor.constraint(equalTo: rail.centerYAnchor),
            railPlace.leadingAnchor.constraint(equalTo: railTitle.trailingAnchor, constant: 8),
            railPlace.trailingAnchor.constraint(equalTo: rail.trailingAnchor, constant: -Pane.railInset),
            railPlace.firstBaselineAnchor.constraint(equalTo: railTitle.firstBaselineAnchor),
            railRule.leadingAnchor.constraint(equalTo: rail.leadingAnchor),
            railRule.trailingAnchor.constraint(equalTo: rail.trailingAnchor),
            railRule.bottomAnchor.constraint(equalTo: rail.bottomAnchor),
            railRule.heightAnchor.constraint(equalToConstant: 1),
            head.topAnchor.constraint(equalTo: rail.bottomAnchor),
            head.leadingAnchor.constraint(equalTo: line.trailingAnchor),
            head.trailingAnchor.constraint(equalTo: trailingAnchor),
            headRule.topAnchor.constraint(equalTo: head.bottomAnchor),
            headRule.leadingAnchor.constraint(equalTo: line.trailingAnchor),
            headRule.trailingAnchor.constraint(equalTo: trailingAnchor),
            headRule.heightAnchor.constraint(equalToConstant: 1),
            scroll.topAnchor.constraint(equalTo: head.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: line.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        NotificationCenter.default.addObserver(forName: Self.resetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reset() }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = Pane.background.cgColor
        }
    }

    /// A new accordion of every section, hidden until it applies, in the order and closed as kept.
    private func makeAccordion() {
        let accordion = UnderlingAccordionView(frame: NSRect(x: 0, y: 0, width: Pane.width, height: 0))
        accordion.autosaveName = Self.autosaveName
        accordion.delegate = self
        accordion.setAccessibilityLabel("Property Inspector sections")
        var items: [InspectorSection: UnderlingAccordionItem] = [:]
        for section in InspectorSections.order {
            let item = UnderlingAccordionItem(identifier: .init(section.rawValue), title: section.title,
                                              view: section == .states ? states : section == .markers ? markers : NSView())
            item.isCollapsed = InspectorSections.closed.contains(section)
            item.isHidden = true
            accordion.addItem(item)
            items[section] = item
        }
        self.accordion = accordion
        self.items = items
        scroll.documentView = accordion
        selectionShown = nil
        sceneShown = nil
        filled = []
    }

    /// The sections put back as they first were, and built again for what is shown.
    private func reset() {
        // What the States section's header says is the window's, told only when the state changes; it carries over.
        let statesDetail = items[.states]?.detail
        let markersDetail = items[.markers]?.detail
        makeAccordion()
        items[.states]?.detail = statesDetail
        items[.markers]?.detail = markersDetail
        guard let document = context.document else { return }
        tell(selection: context.selection, layout: context.layout, document: document, looking: looking)
    }

    /// The selection, the layout at the playhead and the document, as they are now, and the member shown alone whose
    /// face can be set to look at: a cast member's window's, or the Audition's selected row's while it is up.
    func tell(selection: [SceneFile.Address], layout: SceneLayout?, document: Document, looking: FaceLooking? = nil) {
        self.looking = looking
        context.selection = selection
        context.layout = layout
        context.document = document
        let locked = layout.map { l in selection.contains { l.index(of: $0).map { l.items[$0].locked } ?? false } } ?? false
        let selectionKey = SelectionKey(kinds: selection.map(kind), locked: locked, state: document.state,
                                        castMemberWindow: document.isCastMember, looking: looking?.signature)
        let sceneKey = readScene(document)
        var built = false
        if selectionKey != selectionShown {
            selectionShown = selectionKey
            buildSelection(selectionKey)
            built = true
        }
        if sceneKey != sceneShown {
            sceneShown = sceneKey
            buildScene(document, sceneKey)
            built = true
        }
        if built { showSections() }
        items[.style]?.detail = document.scene?.drawing.env.style.name
        refreshShown()
        // What a state cannot change stays disabled, whatever a control's own refresh made of it.
        context.dimInert()
    }

    /// What the scene's sections are built from, read again only when the document changes.
    private func readScene(_ document: Document) -> SceneKey {
        let why = DocumentFields.unwritable(file: document.scene?.file, drawing: document.scene?.drawing, failure: document.failure,
                                                opening: document.isOpening)
        if document.isCastMember {
            return SceneKey(why: why, stills: [], data: [], references: [], rows: CastMemberParamsPane.names(document))
        }
        if let read = sceneRead, read.document == ObjectIdentifier(document), read.version == document.version,
           read.key.why == why {
            return read.key
        }
        let key = SceneKey(why: why, stills: DocumentPane.stills(document).map(\.name),
                           data: document.scene.map { DataListing.rows(of: $0.drawing) } ?? [],
                           references: document.sceneURL.map { Referring.rows(file: document.scene?.file, scene: $0).map(\.written) } ?? [],
                           rows: StylePane.signature(document))
        sceneRead = (ObjectIdentifier(document), document.version, key)
        return key
    }

    /// Every control shown reads what it shows again. A closed section's are read as it opens.
    private func refreshShown() {
        refreshAll(in: rail)
        refreshAll(in: head)
        refreshAll(in: accordion)
    }

    private func kind(_ address: SceneFile.Address) -> SceneLayout.Item.Kind? {
        context.layout.flatMap { l in l.index(of: address).map { l.items[$0].kind } }
    }

    // MARK: Building

    /// The sections of what is selected, and what stands above them.
    private func buildSelection(_ key: SelectionKey) {
        context.forgetInert()
        var a = Assembly()
        let kinds = key.kinds
        if !kinds.isEmpty {
            let name = [NamePane.make(context)].compactMap { $0 }.map { context.held($0, StateFields.allows(.name)) }
            if kinds.count > 1 {
                // Several things: what they share and where they stand together.
                let panes = SeveralPane.panes(context).map { context.held($0, StateFields.allows(.params)) }
                a.put(Array(panes.dropLast()), untitled: .fields)
                a.put(Array(panes.suffix(1)), untitled: .arrange)
            } else {
                switch kinds[0] {
                case .shape(let kind)?:
                    // One shape: its name above, its kind's own fields and where it stands below.
                    a.head = name
                    a.put(ShapePane.panes(of: kind, context), untitled: .fields)
                    a.put(ArrangePane.panes(context, shape: true), untitled: .rotate)
                case .group?:
                    a.head = name
                    a.put(ArrangePane.panes(context, shape: false), untitled: .rotate)
                case .castMember(let sprite, let castMember)?:
                    // One cast member's use: Edit Cast Member above where the cast member is a file (a built-in has
                    // none to edit), its params and where it stands below.
                    let open = LiveButton("Edit Cast Member", enabled: { true }) {
                        NSApp.sendAction(#selector(DocumentWindowController.editCastMember(_:)), to: nil, from: nil)
                    }
                    let builtIn = context.document?.sceneURL.map { Cast.builtInName(of: Params.source(of: castMember, sceneAt: $0, props: context.env?.props, styles: Settings().stylesFolder)) != nil } ?? false
                    a.head = name + (builtIn ? [] : [PaneStack(nil, [sized(open, Pane.content, nil)])])
                    a.put([ParamsPane.make(castMember: castMember, context)].compactMap { $0 }.map { context.held($0, StateFields.allows(.params)) },
                          untitled: .params)
                    a.put([FacePane.make(sprite: sprite, context)].compactMap { $0 }.map { context.held($0, StateFields.allows(.face)) },
                          untitled: .face)
                    a.put(ArrangePane.panes(context, shape: false), untitled: .rotate)
                case nil:
                    break
                }
                if kinds[0] != nil {
                    a.put([context.held(ActsPane.make(context), StateFields.allows(.acts))], untitled: .acts)
                    a.put([context.held(NotePane.make(context), StateFields.allows(.note))], untitled: .note)
                }
            }
        }
        // A member drawn alone: the face it is shown wearing, where no sprite's face is already shown.
        var lookedAt = false
        if a.bodies[.face] == nil, let looking, let pane = FacePane.make(looking: looking) {
            a.put([pane], untitled: .face)
            lookedAt = true
        }
        situation.looking = lookedAt
        let sections = InspectorSections.order.prefix { $0 != .states }
        if key.locked {
            // A locked thing shows what it holds, grayed, and says why.
            for views in a.bodies.values { views.forEach(dim) }
            a.head.append(PaneStack(nil, [paneNote("Locked: unlock it with its lock in the Score to change it.")]))
        } else if key.state != nil, !kinds.isEmpty {
            // In a state: what it cannot change is shown and disabled, under one line saying so.
            a.head.append(PaneStack(nil, [paneNote(StateFields.note)]))
        }
        place(a, in: Array(sections))
        head.arrangedSubviews.forEach { $0.removeFromSuperview() }
        a.head.forEach(head.addArrangedSubview)
        headRule.isHidden = a.head.isEmpty

        var selected: InspectorSections.Selected = .nothing
        if kinds.count > 1 {
            selected = .several(shared: a.bodies[.fields] != nil)
        } else if let one = kinds.first {
            switch one {
            case .shape(let kind)?: selected = .shape(kind: kind)
            case .group?: selected = .group
            case .castMember?: selected = .castMemberUse(params: a.bodies[.params] != nil, face: a.bodies[.face] != nil)
            case nil: selected = .nothing
            }
        }
        situation.selected = selected
        if case .shape(let kind)? = kinds.first, kinds.count == 1 {
            items[.fields]?.title = InspectorSection.title(kind: kind)
        } else {
            items[.fields]?.title = InspectorSection.fields.title
        }
    }

    /// The scene's sections: the document's, or a cast member's window's View and Params.
    private func buildScene(_ document: Document, _ key: SceneKey) {
        var a = Assembly()
        let edit: (Edit) -> Void = { [weak self] in self?.edit($0) }
        if document.isCastMember {
            a.put(CastMemberParamsPane.panes(context, why: key.why), untitled: .castMemberParams,
                  named: ["View": .view, "Params": .castMemberParams])
        } else {
            a.put([DocumentPane.make(document, why: key.why, edit: edit)], untitled: .document)
            a.put([DocumentPane.stillsPane(document) { [weak self] in self?.onGoTo($0) }, DocumentPane.dataPane(document),
                   DocumentPane.referencesPane(document, edit: edit), DocumentPane.cellsPane(document)].compactMap { $0 },
                  untitled: .document)
            a.put(StylePane.panes(document, why: key.why, edit: edit, track: { [weak self] in self?.track($0) }),
                  untitled: .style, named: ["Style": .style])
        }
        // States and Markers are the window's own panes, told apart from the rest, and never built here.
        place(a, in: InspectorSections.order.drop { $0 != .states }.filter { $0 != .states && $0 != .markers })
        // References adds a file by the plus at its head, as the Cast's heads do.
        items[.references]?.accessoryView = document.isCastMember ? nil : DocumentPane.addReference(document, edit: edit)
        let pile = document.scene?.drawing.pileSchedule != nil
        situation.window = document.isCastMember ? .castMember
            : pile ? .pile : document.sceneURL?.pathExtension.lowercased() == "json" ? .json : .scene
        situation.opened = document.scene != nil
        situation.stills = !key.stills.isEmpty
        situation.data = !key.data.isEmpty
    }

    /// Each of `sections` given its panes as its body, a rule between each two.
    private func place(_ a: Assembly, in sections: [InspectorSection]) {
        for section in sections {
            guard let item = items[section] else { continue }
            let views = a.bodies[section] ?? []
            if views.isEmpty { filled.remove(section) } else { filled.insert(section) }
            let body = NSStackView()
            body.orientation = .vertical
            body.alignment = .leading
            body.spacing = 0
            body.edgeInsets = NSEdgeInsets(top: 0, left: Pane.margin, bottom: 0, right: Pane.margin)
            for (i, v) in views.enumerated() {
                if i > 0 {
                    let rule = NSBox()
                    rule.boxType = .separator
                    body.addArrangedSubview(sized(rule, Pane.content, 1))
                }
                body.addArrangedSubview(v)
            }
            item.view = body
        }
    }

    /// Each section shown where it applies and has something to show, and hidden, keeping its place, where not.
    private func showSections() {
        let shown = InspectorSections.shown(situation)
        for (section, item) in items {
            item.isHidden = shown[section] == nil || (section != .states && section != .markers && !filled.contains(section))
        }
    }

    /// The rail's title: what is selected in a word or two, or with nothing selected what the window holds.
    private var headTitle: String {
        let selection = context.selection
        if selection.isEmpty { return looking?.title ?? (context.document?.isCastMember == true ? "Cast Member" : "Movie") }
        if selection.count == 1, case .shape? = kind(selection[0]), let title = ShapePane.title(context) { return title }
        return title
    }

    /// The rail's second word: where the selection is in the file.
    private var headPlace: String {
        let selection = context.selection
        if selection.count == 1, case .shape? = kind(selection[0]), let place = ShapePane.place(context) { return place }
        return selection.map(\.description).joined(separator: ", ")
    }

    /// What is selected, in a word or two: the kind of a lone shape, a group's or a cast member's name, or a count.
    private var title: String {
        let selection = context.selection
        let kinds = selection.map(kind)
        if kinds.count == 1 {
            switch kinds[0] {
            case .shape(let k)?: return k.prefix(1).uppercased() + k.dropFirst()
            case .group(let name)?: return name
            case .castMember(_, let castMember)?: return castMember
            case nil: return selection[0].description
            }
        }
        let shapes = kinds.allSatisfy { if case .shape? = $0 { return true } else { return false } }
        let groups = kinds.allSatisfy { if case .group? = $0 { return true } else { return false } }
        return "\(kinds.count) \(shapes ? "shapes" : groups ? "groups" : "things")"
    }

    // MARK: Showing a section

    /// Opens the Acts section, as a press on an act's bar asks, opens the row of the act `id` names
    /// (`Acting.Row.id`), and scrolls it into view.
    func showAct(_ id: String) {
        guard let item = items[.acts], !item.isHidden else { return }
        if item.isCollapsed { accordion.setCollapsed(false, for: item, animated: true) }
        func find(_ v: NSView) -> ActsList? { (v as? ActsList) ?? v.subviews.lazy.compactMap(find).first }
        find(item.view)?.show(id)
        accordion.scrollItemToVisible(item)
    }

    /// The scene's states, the one chosen, and the rules of `StateChoice` the States section follows: absent where
    /// the window has none, dimmed where it takes no choice; its header says the state chosen.
    func showStates(_ list: [StateChoice.Item], chosen: String?, offered: Bool, live: Bool) {
        states.show(list, chosen: chosen, live: live)
        items[.states]?.detail = StateChoice.detail(chosen)
        guard offered != situation.statesOffered || live != situation.statesLive else { return }
        situation.statesOffered = offered
        situation.statesLive = live
        showSections()
    }

    /// The markers the Score draws, the one selected there, and the ruler's units their times are written in; the
    /// section's header says how many there are.
    func showMarkers(_ list: [MarkerListing.Row], selected: String?, units: RulerUnits, fps: Double) {
        markers.show(list, selected: selected, units: units, fps: fps)
        items[.markers]?.detail = MarkerListing.detail(count: list.count)
    }

    /// Opens the States section, as a click on the Editor Header's band asks, and scrolls it into view.
    func openStates() {
        guard let item = items[.states], !item.isHidden else { return }
        if item.isCollapsed { accordion.setCollapsed(false, for: item, animated: true) }
        accordion.scrollItemToVisible(item)
    }

    /// The list scrolled to its top, where the selection's sections begin.
    func showTop() {
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    // MARK: The accordion's delegate

    /// A section opened reads what it shows, since a closed one is not refreshed.
    func accordionView(_ accordionView: UnderlingAccordionView, willExpand item: UnderlingAccordionItem) {
        refreshAll(in: item.view)
        context.dimInert()
    }

    // MARK: Edits

    /// A control's change, saved by the window; then every control shows what the file says, so one whose change
    /// was refused or changed nothing goes back.
    private func edit(_ edit: Edit) {
        tracked = nil
        onEdit(edit)
        refreshShown()
    }

    /// A change shown now and saved once: a slider and a held stepper track the mouse in a loop of their own, and
    /// what is asked for here with no delay runs only when that loop ends, so the last change is the one saved.
    private func track(_ edit: Edit) {
        tracked = edit
        onPreview(edit)
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(settle), object: nil)
        perform(#selector(settle), with: nil, afterDelay: 0)
    }

    @objc private func settle() {
        if let edit = tracked { self.edit(edit) }
    }
}
