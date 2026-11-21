// Liven ▸ Settings…: one window of four panes, General, Timeline, Export and AI, chosen from its toolbar. Each pane is a
// form on a grid, labels right-aligned in the first column and controls sharing one leading edge in the second, and
// the window, a fixed width, takes each pane's own height when it is chosen. Every control writes to `Settings` at
// once, and each pane redraws from `Settings` whenever the defaults change, so the menus and the window never
// disagree. The AI pane is in `SettingsAIPane.swift`.

import AppKit
import LivenAppCore
import LivenKit

@MainActor
final class SettingsWindowController: NSWindowController, NSToolbarDelegate {
    static let shared = SettingsWindowController()

    /// The window's width, the same for every pane.
    static let width: CGFloat = 540

    enum Pane: Int, CaseIterable {
        case general, timeline, export, ai

        var title: String {
            switch self {
            case .general: return "General"
            case .timeline: return "Timeline"
            case .export: return "Export"
            case .ai: return "AI"
            }
        }

        var symbol: String {
            switch self {
            case .general: return "gearshape"
            case .timeline: return "timeline.selection"
            case .export: return "square.and.arrow.up"
            case .ai: return "sparkles"
            }
        }

        var identifier: NSToolbarItem.Identifier { NSToolbarItem.Identifier("settings.\(title)") }
    }

    private var panes: [Pane: SettingsPane] = [:]
    private(set) var shown: Pane = .general

    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 200), styleMask: [.titled, .closable],
                              backing: .buffered, defer: true)
        window.toolbarStyle = .preference
        super.init(window: window)
        let toolbar = NSToolbar(identifier: "Settings")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar
        select(.general, animated: false)
        // The saved frame keeps the window's place; its height was some pane's, or the old fixed window's, so the
        // window takes the shown pane's height again under the top it was given.
        window.setFrameAutosaveName("Settings")
        if let view = panes[shown]?.view { fitWindow(to: view, animated: false) }
    }

    required init?(coder: NSCoder) { fatalError("the settings window is made in code") }

    func show(pane: Pane? = nil) {
        if let pane { select(pane, animated: window?.isVisible == true) }
        if window?.isVisible != true { window?.center() }
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        // Nothing takes the keyboard when the window opens.
        window?.makeFirstResponder(nil)
    }

    /// Shows `pane`, the window's top staying where it is and its height becoming the pane's.
    func select(_ pane: Pane, animated: Bool) {
        guard let window else { return }
        let controller = panes[pane] ?? {
            let made: SettingsPane
            switch pane {
            case .general: made = GeneralPane()
            case .timeline: made = TimelinePane()
            case .export: made = ExportPane()
            case .ai: made = AIPane()
            }
            made.fit = { [weak self, weak made] in
                guard let self, let made, self.shown == pane else { return }
                self.fitWindow(to: made.view, animated: true)
            }
            panes[pane] = made
            return made
        }()
        shown = pane
        window.toolbar?.selectedItemIdentifier = pane.identifier
        window.title = pane.title
        // The old pane goes before the window changes size, so nothing is drawn squeezed.
        window.contentView = NSView()
        fitWindow(to: controller.view, animated: animated)
        window.contentView = controller.view
        window.makeFirstResponder(nil)
    }

    private func fitWindow(to view: NSView, animated: Bool) {
        guard let window else { return }
        view.layoutSubtreeIfNeeded()
        let height = view.fittingSize.height
        let content = window.contentRect(forFrameRect: window.frame)
        let frame = window.frameRect(forContentRect: NSRect(x: content.minX, y: content.maxY - height, width: Self.width, height: height))
        window.setFrame(frame, display: true, animate: animated && window.isVisible)
    }

    @objc private func chose(_ sender: NSToolbarItem) {
        guard let pane = Pane.allCases.first(where: { $0.identifier == sender.itemIdentifier }), pane != shown else { return }
        select(pane, animated: true)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let pane = Pane.allCases.first(where: { $0.identifier == id }) else { return nil }
        let item = NSToolbarItem(itemIdentifier: id)
        item.label = pane.title
        item.image = NSImage(systemSymbolName: pane.symbol, accessibilityDescription: pane.title)
        item.target = self
        item.action = #selector(chose(_:))
        return item
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { Pane.allCases.map(\.identifier) }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { Pane.allCases.map(\.identifier) }
    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { Pane.allCases.map(\.identifier) }
}

/// A pane: a form on a grid, which redraws from the settings whenever the defaults change, whoever changed them.
/// `fit` is called when rows show or hide, so the window takes the pane's new height.
@MainActor
class SettingsPane: NSViewController {
    private var observer: NSObjectProtocol?
    var fit: () -> Void = {}
    let grid = NSGridView(numberOfColumns: 2, rows: 0)

    /// The control column's width: what is left of the window beside the labels and the margins.
    static let controls: CGFloat = 330

    override func loadView() {
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.rowSpacing = 8
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .leading
        grid.rowAlignment = .firstBaseline
        build()
        let view = NSView()
        view.addSubview(grid)
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: SettingsWindowController.width),
            grid.topAnchor.constraint(equalTo: view.topAnchor, constant: 20),
            grid.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20),
            grid.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            grid.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -40),
        ])
        grid.column(at: 1).width = Self.controls
        self.view = view
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    /// The pane's rows, added to `grid`.
    func build() {}

    func refresh() {}

    /// A row: its label, which gains its colon here, or none, and its control.
    @discardableResult
    func row(_ label: String?, _ control: NSView) -> NSGridRow {
        let title: NSView = label.map { NSTextField(labelWithString: $0 + ":") } ?? NSGridCell.emptyContentView
        return grid.addRow(with: [title, control])
    }

    /// A line of help under the control it explains: small, secondary and plain.
    @discardableResult
    func help(_ text: String) -> NSGridRow {
        let row = row(nil, Self.note(text))
        // Help sits close under its control.
        if grid.numberOfRows > 1 { grid.row(at: grid.numberOfRows - 2).bottomPadding = -4 }
        return row
    }

    /// Room between two groups of rows.
    func gap() {
        if grid.numberOfRows > 0 { grid.row(at: grid.numberOfRows - 1).bottomPadding = 12 }
    }

    static func note(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.textColor = .secondaryLabelColor
        field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        field.preferredMaxLayoutWidth = controls
        field.isSelectable = false
        return field
    }

    static func popUp(_ titles: [String], target: AnyObject, action: Selector) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.addItems(withTitles: titles)
        button.target = target
        button.action = action
        return button
    }

    static func checkbox(_ title: String, target: AnyObject, action: Selector) -> NSButton {
        NSButton(checkboxWithTitle: title, target: target, action: action)
    }
}

/// General: the library folder, as File ▸ Choose Library Folder… sets it, and the size and rate File ▸ New starts on.
/// The library's menu sends the File menu's own actions, so choosing here reopens every scene just as the menu does.
final class GeneralPane: SettingsPane, NSPathControlDelegate {
    private let library = NSPathControl()
    private let older = SettingsPane.note("")
    private var olderRow: NSGridRow?
    private var size: NSPopUpButton!
    private var rate: NSPopUpButton!

    override func build() {
        library.pathStyle = .popUp
        library.isEditable = false
        library.delegate = self
        library.placeholderString = "No Library"
        library.widthAnchor.constraint(lessThanOrEqualToConstant: Self.controls).isActive = true
        row("Library", library)
        olderRow = row(nil, older)
        help("The library holds the styles, props and templates every scene can use. A scene that names a style Liven does not build in is drawn with the library’s style of that name.")
        gap()
        size = Self.popUp(CanvasSizes.all.map(\.label), target: self, action: #selector(sizeChosen))
        rate = Self.popUp(FrameRates.standard.map(\.title), target: self, action: #selector(rateChosen))
        row("New scenes", size)
        row(nil, rate)
        help("File ▸ New starts on this size and writes this frame rate.")
    }

    override func refresh() {
        let settings = Settings()
        library.url = settings.libraryFolder
        // A styles folder chosen before there was a library keeps working until one is chosen.
        let styles = settings.libraryFolder == nil ? settings.stylesFolder : nil
        older.stringValue = styles.map { "Styles are read from \($0.path)." } ?? ""
        if olderRow?.isHidden != (styles == nil) {
            olderRow?.isHidden = styles == nil
            fit()
        }
        size.selectItem(at: CanvasSizes.all.firstIndex(of: settings.newSceneSize) ?? 0)
        rate.selectItem(at: FrameRates.standard.firstIndex(of: settings.newSceneRate) ?? 0)
    }

    func pathControl(_ pathControl: NSPathControl, willPopUp menu: NSMenu) {
        let settings = Settings()
        menu.autoenablesItems = false
        if menu.numberOfItems > 0 { menu.addItem(.separator()) }
        menu.addItem(NSMenuItem(title: "Choose…", action: #selector(AppDelegate.chooseLibraryFolder(_:)), keyEquivalent: ""))
        let reveal = NSMenuItem(title: "Reveal in Finder", action: #selector(reveal), keyEquivalent: "")
        reveal.target = self
        reveal.isEnabled = settings.libraryFolder != nil
        menu.addItem(reveal)
        let none = NSMenuItem(title: "No Library", action: #selector(AppDelegate.clearLibrary(_:)), keyEquivalent: "")
        none.isEnabled = settings.stylesFolder != nil
        menu.addItem(none)
    }

    @objc private func reveal() {
        if let url = Settings().libraryFolder { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }

    @objc private func sizeChosen() {
        Settings().newSceneSize = CanvasSizes.all[size.indexOfSelectedItem]
    }

    @objc private func rateChosen() {
        Settings().newSceneRate = FrameRates.standard[rate.indexOfSelectedItem]
    }
}

/// Timeline: what the ruler counts in and the onion skin's ghosts, both also under View, and what a drag snaps to.
final class TimelinePane: SettingsPane {
    private var units: NSPopUpButton!
    private var count: NSPopUpButton!
    private var step: NSPopUpButton!
    private var steps: [Int] = []
    private var beats: NSButton!
    private var acts: NSButton!
    private var playhead: NSButton!

    override func build() {
        units = Self.popUp(RulerUnits.allCases.map(\.title), target: self, action: #selector(unitsChosen))
        row("Ruler units", units)
        gap()
        count = Self.popUp(OnionSkin.counts.map { "\($0) each side" }, target: self, action: #selector(countChosen))
        step = Self.popUp([], target: self, action: #selector(stepChosen))
        row("Onion skin", count)
        row(nil, step)
        help("View ▸ Onion Skin shows these ghosts around the playhead while the scene is paused.")
        gap()
        beats = Self.checkbox("Beats", target: self, action: #selector(snapChosen))
        acts = Self.checkbox("Acts’ starts and ends", target: self, action: #selector(snapChosen))
        playhead = Self.checkbox("Playhead", target: self, action: #selector(snapChosen))
        row("Snap to", beats)
        row(nil, acts)
        row(nil, playhead)
        help("Hold Command while dragging to drag without snapping.")
    }

    override func refresh() {
        let settings = Settings()
        units.selectItem(at: RulerUnits.allCases.firstIndex(of: settings.rulerUnits) ?? 0)
        count.selectItem(at: settings.onionCount - OnionSkin.counts.lowerBound)
        let now = SettingsText.onionSteps(including: settings.onionStep)
        if now != steps {
            steps = now
            step.removeAllItems()
            step.addItems(withTitles: now.map { "Every " + SettingsText.frames($0) })
        }
        step.selectItem(at: steps.firstIndex(of: settings.onionStep) ?? 0)
        let snapping = settings.snapping
        beats.state = snapping.beats ? .on : .off
        acts.state = snapping.acts ? .on : .off
        playhead.state = snapping.playhead ? .on : .off
    }

    @objc private func unitsChosen() { Settings().rulerUnits = RulerUnits.allCases[units.indexOfSelectedItem] }
    @objc private func countChosen() { Settings().onionCount = OnionSkin.counts.lowerBound + count.indexOfSelectedItem }
    @objc private func stepChosen() { Settings().onionStep = steps[step.indexOfSelectedItem] }

    @objc private func snapChosen() {
        Settings().snapping = TimelineSnapping.Kinds(beats: beats.state == .on, acts: acts.state == .on, playhead: playhead.state == .on)
    }
}

/// Export: the format a movie export starts on, and what Export Folder… writes, the two its panels remember.
final class ExportPane: SettingsPane {
    private var format: NSPopUpButton!
    private var folder: NSPopUpButton!
    /// Export Folder…'s choices: a movie, in the format above, frames or stills.
    private static let kinds = ["Movies", "Frames", "Stills"]

    override func build() {
        format = Self.popUp(MovieFormat.allCases.map(\.title), target: self, action: #selector(formatChosen))
        row("Movie format", format)
        help("Export Movie… and Export Folder… start on this format.")
        gap()
        folder = Self.popUp(Self.kinds, target: self, action: #selector(folderChosen))
        row("Export Folder writes", folder)
        help("Choosing in Export Folder…’s panel changes these too.")
    }

    override func refresh() {
        let settings = Settings()
        format.selectItem(at: MovieFormat.allCases.firstIndex(of: settings.movieFormat) ?? 0)
        switch settings.batchKind {
        case .movie: folder.selectItem(at: 0)
        case .frames: folder.selectItem(at: 1)
        case .stills: folder.selectItem(at: 2)
        }
    }

    @objc private func formatChosen() {
        let settings = Settings()
        let chosen = MovieFormat.allCases[format.indexOfSelectedItem]
        if case .movie = settings.batchKind { settings.batchKind = .movie(chosen) } else { settings.movieFormat = chosen }
    }

    @objc private func folderChosen() {
        let settings = Settings()
        switch folder.indexOfSelectedItem {
        case 1: settings.batchKind = .frames
        case 2: settings.batchKind = .stills
        default: settings.batchKind = .movie(settings.movieFormat)
        }
    }
}
