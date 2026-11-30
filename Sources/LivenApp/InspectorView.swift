// The inspector: the pane along a window's right edge, on Keynote's measurements (`Pane`). It is one column of panes
// with rules between them, in a scroll view, behind a 1 pt separator on its leading edge.
//
// The window's controller tells it what is selected, where everything stands at the playhead, and the document,
// whenever any of the three changes. It builds its panes again only when what is selected changes kind or count;
// otherwise its controls read what they show again, so a field being typed in keeps its text unless its value
// changed from elsewhere. Which pane shows is chosen at the inspector's own head (`InspectorSegments`), as Keynote's Format,
// Animate and Document: Format, what is selected but its acts; Acts, its acts; and Document, the document under two
// tabs, Document and Style, as Keynote's document inspector has: the scene's size, rate, end and style, and the look
// it is drawn in. With nothing selected only Document is offered.

import AppKit
import LivenAppCore
import LivenKit

final class InspectorView: NSView {
    /// The separator's width.
    static let separator: CGFloat = 1
    /// What the inspector takes of a window: the separator, a pane, and a scroller where scrollers always show.
    @MainActor static var width: CGFloat { separator + Pane.width + Pane.scroller }

    private let scroll = NSScrollView()
    private let column = FlippedView()
    private let panes = NSStackView()
    /// The selector at the inspector's head, Format, Acts and Document, as the sidebar's head has its tabs.
    private let head = NSSegmentedControl(labels: InspectorSegment.allCases.map(\.title), trackingMode: .selectOne,
                                          target: nil, action: nil)

    /// A change a control makes, for the window to save.
    var onEdit: (Edit) -> Void = { _ in }
    /// A change that uses a library's move, saved with the move's copy beside the scene as one undo step.
    var onEditCopying: (Edit, MoveCopy) -> Void = { _, _ in }
    /// A change a control is in the middle of (a slider dragged, a stepper held), for the window to draw unsaved.
    var onPreview: (Edit) -> Void = { _ in }
    /// A thing renamed in the Name pane to what was typed, for the window to rename through the file or refuse.
    var onRename: (SceneFile.Address, String) -> Void = { _, _ in }
    /// A time to put the playhead on: a still clicked in the Document tab's list.
    var onGoTo: (Double) -> Void = { _ in }
    /// The segment shown, or the segments offered, changed.
    var onSegment: () -> Void = {}

    /// Which segment shows, moved by the selection and chosen at the inspector's head.
    private(set) var segments = InspectorSegments()
    /// The selection as last told, to tell a change of it from a step of the playhead.
    private var told: [SceneFile.Address]?

    /// What the panes read: the selection, the layout and the document as last told.
    private let context = Inspecting()
    /// The change being previewed, saved when the mouse comes up.
    private var tracked: Edit?
    /// What the panes were built for.
    private var showing: Showing?
    /// Which tab shows while nothing is selected: 0 the document, 1 its style.
    private var tab = 0
    /// The Style tab's rows as last read, and the version of the document they were read at: the style behind them
    /// is read from its file, which is not done again until the document changes.
    private var styleRows: (document: ObjectIdentifier, version: Int, rows: [String])?

    private enum Showing: Equatable {
        /// Nothing selected: the document's tab, with why its controls write nothing and the stills it lists.
        case document(why: String?, stills: [String])
        /// Nothing selected: the Style tab, with why its controls write nothing and the palette's rows it is built for.
        case style(why: String?, rows: [String])
        /// Nothing selected in a cast member's window: its params, with why they write nothing and the names it is built for.
        case params(why: String?, names: [String])
        /// Format: what is selected, by kind, and whether any of it is locked, which grays every field.
        case things([SceneLayout.Item.Kind?], locked: Bool, state: String?)
        /// Acts: the acts of what is selected, by kind, and whether any of it is locked.
        case acts([SceneLayout.Item.Kind?], locked: Bool, state: String?)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        context.edit = { [weak self] in self?.edit($0) }
        context.track = { [weak self] in self?.track($0) }
        context.editCopying = { [weak self] edit, copy in
            guard let self else { return }
            self.onEditCopying(edit, copy)
            refreshAll(in: self.panes)
        }
        context.rename = { [weak self] address, typed in
            guard let self else { return }
            self.onRename(address, typed)
            // A refused name goes back to the one the file has.
            refreshAll(in: self.panes)
        }
        let line = NSBox()
        line.boxType = .separator
        let headRule = NSBox()
        headRule.boxType = .separator
        head.target = self
        head.action = #selector(choseSegment)
        head.segmentDistribution = .fillEqually
        head.setAccessibilityLabel("Property Inspector")
        showHead()

        panes.orientation = .vertical
        panes.alignment = .leading
        panes.spacing = 0
        panes.edgeInsets = NSEdgeInsets(top: 0, left: Pane.margin, bottom: 0, right: Pane.margin)
        column.addSubview(panes)

        scroll.documentView = column
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        for v in [line, head, headRule, scroll, column, panes] as [NSView] { v.translatesAutoresizingMaskIntoConstraints = false }
        addSubview(line)
        addSubview(head)
        addSubview(headRule)
        addSubview(scroll)
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.topAnchor.constraint(equalTo: topAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.widthAnchor.constraint(equalToConstant: Self.separator),
            // The head stands as the sidebar's does: 8 pt over and under it, 12 pt at its sides, a rule beneath.
            head.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            head.leadingAnchor.constraint(equalTo: line.trailingAnchor, constant: 12),
            head.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            headRule.topAnchor.constraint(equalTo: head.bottomAnchor, constant: 8),
            headRule.leadingAnchor.constraint(equalTo: line.trailingAnchor),
            headRule.trailingAnchor.constraint(equalTo: trailingAnchor),
            headRule.heightAnchor.constraint(equalToConstant: 1),
            scroll.topAnchor.constraint(equalTo: headRule.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: line.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            column.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            column.widthAnchor.constraint(equalToConstant: Pane.width),
            panes.topAnchor.constraint(equalTo: column.topAnchor),
            panes.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            panes.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            panes.bottomAnchor.constraint(equalTo: column.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = Pane.background.cgColor
        }
    }

    /// Shows these panes, top down, with a rule between each two.
    private func show(_ views: [NSView]) {
        panes.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, v) in views.enumerated() {
            if i > 0 {
                let rule = NSBox()
                rule.boxType = .separator
                panes.addArrangedSubview(sized(rule, Pane.content, 1))
            }
            panes.addArrangedSubview(v)
        }
    }

    /// The selection, the layout at the playhead and the document, as they are now.
    func tell(selection: [SceneFile.Address], layout: SceneLayout?, document: Document) {
        context.selection = selection
        context.layout = layout
        context.document = document
        if selection != told {
            told = selection
            let was = segments
            segments.selected(!selection.isEmpty)
            if segments != was {
                showHead()
                onSegment()
            }
        }
        let now: Showing
        switch segments.shown {
        case .document:
            let why = DocumentFields.unwritable(file: document.scene?.file, drawing: document.scene?.drawing, failure: document.failure)
            if document.isCastMember {
                now = .params(why: why, names: CastMemberParamsPane.names(document))
            } else if tab == 1 {
                if styleRows?.document != ObjectIdentifier(document) || styleRows?.version != document.version {
                    styleRows = (ObjectIdentifier(document), document.version, StylePane.signature(document))
                }
                now = .style(why: why, rows: styleRows?.rows ?? [])
            } else {
                now = .document(why: why, stills: DocumentPane.stills(document).map(\.name))
            }
        case .format, .acts:
            let locked = layout.map { l in selection.contains { l.index(of: $0).map { l.items[$0].locked } ?? false } } ?? false
            now = segments.shown == .acts ? .acts(selection.map(kind), locked: locked, state: document.state)
                : .things(selection.map(kind), locked: locked, state: document.state)
        }
        if now == showing {
            refreshAll(in: panes)
        } else {
            showing = now
            build(now)
            refreshAll(in: panes)
        }
        // What a state cannot change stays disabled, whatever a control's own refresh made of it.
        context.dimInert()
    }

    /// A segment chosen at the head: its pane built, as a change of selection builds it.
    func choose(_ segment: InspectorSegment) {
        let was = segments
        segments.choose(segment)
        showHead()
        guard segments != was, let document = context.document else { return }
        onSegment()
        tell(selection: context.selection, layout: context.layout, document: document)
    }

    /// The head shows the segment that shows and grays the ones not offered.
    private func showHead() {
        for s in InspectorSegment.allCases { head.setEnabled(segments.offers(s), forSegment: s.rawValue) }
        head.selectedSegment = segments.shown.rawValue
    }

    @objc private func choseSegment() {
        guard let segment = InspectorSegment(rawValue: head.selectedSegment) else { return }
        choose(segment)
    }

    /// Shows the Acts segment, as a press on an act's bar asks, and opens the row of the act `id` names
    /// (`Acting.Row.id`).
    func showAct(_ id: String) {
        choose(.acts)
        func find(_ v: NSView) -> ActsList? { (v as? ActsList) ?? v.subviews.lazy.compactMap(find).first }
        find(panes)?.show(id)
    }

    private func kind(_ address: SceneFile.Address) -> SceneLayout.Item.Kind? {
        context.layout.flatMap { l in l.index(of: address).map { l.items[$0].kind } }
    }

    private func build(_ showing: Showing) {
        context.forgetInert()
        guard let document = context.document else { return show([]) }
        let tabs = Segments(["Document", "Style"], get: { [weak self] in self?.tab ?? 0 }, set: { [weak self] in self?.choose(tab: $0) })
        let tabRow = PaneStack(nil, [sized(tabs, Pane.content, nil)])
        switch showing {
        case .params(let why, _):
            show(CastMemberParamsPane.panes(context, why: why))
        case .document(let why, _):
            show([tabRow, DocumentPane.make(document, why: why) { [weak self] in self?.edit($0) }]
                 + [DocumentPane.stillsPane(document) { [weak self] in self?.onGoTo($0) }, DocumentPane.dataPane(document), DocumentPane.referencesPane(document) { [weak self] in self?.edit($0) }, DocumentPane.cellsPane(document)].compactMap { $0 })
        case .style(let why, _):
            show([tabRow] + StylePane.panes(document, why: why, edit: { [weak self] in self?.edit($0) }, track: { [weak self] in self?.track($0) }))
        case .things(let kinds, let locked, let state), .acts(let kinds, let locked, let state):
            let show = { if case .acts = showing { self.showActs(kinds) } else { self.showThings(kinds) } }
            guard locked else {
                show()
                // In a state: what it cannot change is shown and disabled, under one line saying so.
                if state != nil, !kinds.isEmpty { panes.insertArrangedSubview(PaneStack(nil, [paneNote(StateFields.note)]), at: 0) }
                return
            }
            // A locked thing shows what it holds, grayed, and says why.
            show()
            for v in panes.arrangedSubviews { dim(v) }
            panes.insertArrangedSubview(PaneStack(nil, [paneNote("Locked: unlock it with its lock in the Score to change it.")]), at: 0)
        }
    }

    /// The head of a selection's panes: what is selected in a word or two, and where it is in the file.
    private func selectionHead() -> NSView {
        let title = LiveLabel(font: Pane.title) { [weak self] in self?.title ?? "" }
        let place = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) { [weak self] in
            self?.context.selection.map(\.description).joined(separator: ", ") ?? ""
        }
        for label in [title, place] { sized(label, Pane.content, nil) }
        return PaneStack(nil, gap: 2, [title, place])
    }

    /// The Acts segment: what is selected, and the acts of one thing; several things have no one list of acts.
    private func showActs(_ kinds: [SceneLayout.Item.Kind?]) {
        guard kinds.count == 1, kinds[0] != nil else {
            return show([selectionHead(), PaneStack(nil, [paneNote("Select one thing to see its acts.")])])
        }
        show([selectionHead(), context.held(ActsPane.make(context), StateFields.allows(.acts))])
    }

    /// The Format segment: the panes of what is selected, by kind, all but its acts.
    private func showThings(_ kinds: [SceneLayout.Item.Kind?]) {
        do {
            let head = selectionHead()
            // Several things: a count, and what they share.
            guard kinds.count == 1 else { return show([head] + SeveralPane.panes(context).map { context.held($0, StateFields.allows(.params)) }) }
            let rest = [context.held(NotePane.make(context), StateFields.allows(.note))]
            let name = [NamePane.make(context)].compactMap { $0 }.map { context.held($0, StateFields.allows(.name)) }
            switch kinds[0] {
            case .shape(let kind)?:
                // One shape: its title, its name, its kind's own fields, where it stands, and its note.
                show([ShapePane.title(context)] + name + ShapePane.panes(of: kind, context) + ArrangePane.panes(context, shape: true) + rest)
            case .group?:
                // One group: its name, where it stands, and its note.
                show([head] + name + ArrangePane.panes(context, shape: false) + rest)
            case .castMember(_, let castMember)?:
                // One cast member's use: the cast member's name, its own name, Edit Cast Member where the cast member is a file (a built-in
                // has none to edit), its params, where it stands, and its note.
                let open = LiveButton("Edit Cast Member", enabled: { true }) {
                    NSApp.sendAction(#selector(DocumentWindowController.editCastMember(_:)), to: nil, from: nil)
                }
                let builtIn = context.document?.sceneURL.map { Cast.builtInName(of: Params.source(of: castMember, sceneAt: $0, props: context.env?.props, styles: Settings().stylesFolder)) != nil } ?? false
                show([head] + name + (builtIn ? [] : [PaneStack(nil, [sized(open, Pane.content, nil)])])
                     + [ParamsPane.make(castMember: castMember, context)].compactMap { $0 }.map { context.held($0, StateFields.allows(.params)) }
                     + ArrangePane.panes(context, shape: false) + rest)
            case nil:
                show([head])
            }
        }
    }

    /// A tab chosen: the panes are built for it, as a change of selection builds them.
    private func choose(tab: Int) {
        guard tab != self.tab, let document = context.document else { return }
        self.tab = tab
        tell(selection: context.selection, layout: context.layout, document: document)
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

    /// A control's change, saved by the window; then every control shows what the file says, so one whose change
    /// was refused or changed nothing goes back.
    private func edit(_ edit: Edit) {
        tracked = nil
        onEdit(edit)
        refreshAll(in: panes)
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
