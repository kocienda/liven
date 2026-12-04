// Liven ▸ Settings…: one window of five panes, General, Timeline, Export, Assistant and AI, chosen from its toolbar. Each pane is a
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
        case general, timeline, export, editing, assistant, ai

        var title: String {
            switch self {
            case .general: return "General"
            case .timeline: return "Score"
            case .export: return "Export"
            case .editing: return "Editing"
            case .assistant: return "Message"
            case .ai: return "AI"
            }
        }

        var symbol: String {
            switch self {
            case .general: return "gearshape"
            case .timeline: return "timeline.selection"
            case .export: return "square.and.arrow.up"
            case .editing: return "character.cursor.ibeam"
            case .assistant: return "text.bubble"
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
            case .editing: made = EditingPane()
            case .assistant: made = AssistantPane()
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
    private let settingsWatch = SettingsWatch()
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
            MainActor.assumeIsolated { if self?.settingsWatch.changed() == true { self?.refresh() } }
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
        field.font = .systemFont(ofSize: Pane.captionSize)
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

/// General: the library folder, which is chosen here, the size, rate and look File ▸ New writes, and
/// the preset folders the user added, each installed into the library or removed from it, and Add Preset…. The
/// library's menu sends the app delegate's actions, so choosing here reopens every scene.
final class GeneralPane: SettingsPane, NSPathControlDelegate {
    private let library = NSPathControl()
    private let older = SettingsPane.note("")
    private var olderRow: NSGridRow?
    private var size: NSPopUpButton!
    private var rate: NSPopUpButton!
    private var look: NSPopUpButton!
    private var appearance: NSPopUpButton!
    private var looks: [StyleChoice] = []
    /// The Presets row: one entry for each folder added, rebuilt on each refresh.
    private let presetList = NSStackView()
    /// The folders the entries stand for, in their order: what a button's tag indexes.
    private var added: [AddedPreset] = []

    override func build() {
        appearance = Self.popUp(AppAppearance.allCases.map(\.title), target: self, action: #selector(appearanceChosen))
        row("Appearance", appearance)
        help("System follows the Mac’s own setting; Light and Dark hold Liven to one look whatever the Mac is set to.")
        gap()
        library.pathStyle = .popUp
        library.isEditable = false
        library.delegate = self
        library.placeholderString = "No Library"
        library.widthAnchor.constraint(lessThanOrEqualToConstant: Self.controls).isActive = true
        row("Library", library)
        olderRow = row(nil, older)
        help("The library holds the styles and the External Cast every movie can use. A movie that names a style Liven does not build in is drawn with the library’s style of that name.")
        gap()
        size = Self.popUp(CanvasSizes.all.map(\.label), target: self, action: #selector(sizeChosen))
        rate = Self.popUp(FrameRates.standard.map(\.title), target: self, action: #selector(rateChosen))
        row("New movies", size)
        row(nil, rate)
        look = Self.popUp([], target: self, action: #selector(lookChosen))
        row(nil, look)
        help("File ▸ New starts on this Stage size and writes this tempo and look.")
        gap()
        presetList.orientation = .vertical
        presetList.alignment = .leading
        presetList.spacing = 8
        row("Presets", presetList)
        let add = NSButton(title: SettingsText.addPreset, target: self, action: #selector(addPreset))
        row(nil, add)
        help(SettingsText.presetsHelp)
    }

    /// The Presets row's entries for the folders added: each preset's name with Install or Remove, and Forget where
    /// it is not installed; a missing folder by its name, the line saying so, and Forget.
    private func fillPresets(_ settings: Settings) {
        presetList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        added = settings.addedPresets
        if added.isEmpty { presetList.addArrangedSubview(Self.note(SettingsText.noPresets)) }
        for (i, entry) in added.enumerated() {
            let installed = settings.installedPresets.contains(entry.id)
            var head: [NSView] = []
            let name: NSTextField
            let line: NSTextField
            switch entry {
            case .found(let preset):
                name = NSTextField(labelWithString: preset.name)
                line = Self.note(SettingsText.presetLine(preset, installed: installed))
            case .missing(let folder):
                name = NSTextField(labelWithString: folder.lastPathComponent)
                line = Self.note(SettingsText.missingLine(folder))
            }
            name.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
            head.append(name)
            var missing = true
            if case .found = entry {
                missing = false
                head.append(button(SettingsText.presetAction(installed: installed), i, #selector(presetPressed(_:))))
            }
            if missing || !installed { head.append(button(SettingsText.forget, i, #selector(forgetPressed(_:)))) }
            let top = NSStackView(views: head)
            top.spacing = 8
            top.alignment = .firstBaseline
            let stack = NSStackView(views: [top, line])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 2
            presetList.addArrangedSubview(stack)
        }
        fit()
    }

    private func button(_ title: String, _ tag: Int, _ action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.tag = tag
        return button
    }

    override func refresh() {
        let settings = Settings()
        library.url = settings.libraryFolder
        appearance.selectItem(at: AppAppearance.allCases.firstIndex(of: settings.appearance) ?? 0)
        // A styles folder chosen before there was a library keeps working until one is chosen.
        let styles = settings.libraryFolder == nil ? settings.stylesFolder : nil
        older.stringValue = styles.map { "Styles are read from \($0.path)." } ?? ""
        if olderRow?.isHidden != (styles == nil) {
            olderRow?.isHidden = styles == nil
            fit()
        }
        size.selectItem(at: CanvasSizes.all.firstIndex(of: settings.newSceneSize) ?? 0)
        rate.selectItem(at: FrameRates.standard.firstIndex(of: settings.newSceneRate) ?? 0)
        // The looks: the engine's own and the library's styles, and the one chosen where it is neither any more.
        looks = Styling.choices(in: settings.stylesFolder, current: settings.newSceneStyle)
        if !looks.contains(where: { $0.name == settings.newSceneStyle }) {
            looks.append(StyleChoice(name: settings.newSceneStyle, title: settings.newSceneStyle, file: nil))
        }
        look.removeAllItems()
        look.addItems(withTitles: looks.map(\.title))
        look.selectItem(at: looks.firstIndex { $0.name == settings.newSceneStyle } ?? 0)
        fillPresets(settings)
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
        let none = NSMenuItem(title: "Close Current Library", action: #selector(AppDelegate.clearLibrary(_:)), keyEquivalent: "")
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

    @objc private func appearanceChosen() {
        Settings().appearance = AppAppearance.allCases[appearance.indexOfSelectedItem]
    }

    @objc private func lookChosen() {
        Settings().newSceneStyle = looks[look.indexOfSelectedItem].name
    }

    /// Install or Remove, for the preset whose button it is. Install asks for a library where none is chosen, and
    /// names the files it would replace that differ before replacing them; Remove names the files it kept.
    @objc private func presetPressed(_ sender: NSButton) {
        let settings = Settings()
        guard added.indices.contains(sender.tag), case .found(let preset) = added[sender.tag] else { return }
        do {
            if settings.isInstalled(preset) {
                guard let library = settings.library else {
                    settings.installedPresets = settings.installedPresets.filter { $0 != preset.id }
                    return
                }
                let removal = preset.removal(from: library)
                try settings.remove(removal)
                if let words = SettingsText.removed(preset, left: removal.left, in: library) { tell(words) }
                return
            }
            if settings.library == nil {
                guard ask(SettingsText.needsLibrary(preset), confirm: "Choose…") else { return }
                NSApp.sendAction(#selector(AppDelegate.chooseLibraryFolder(_:)), to: nil, from: self)
            }
            guard let library = settings.library else { return }
            let install = preset.install(into: library)
            if !install.differing.isEmpty {
                guard ask(SettingsText.replacing(preset, install.differing, in: library), confirm: "Replace") else { return }
            }
            try settings.install(install)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    /// Add Preset…: asks for a folder holding a `preset.toml` and remembers it; a folder that is not a preset is
    /// said so, and nothing is remembered.
    @objc private func addPreset() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        panel.message = SettingsText.addPresetMessage
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            try Settings().addPreset(folder)
        } catch {
            tell(SettingsText.notAPreset(folder, error))
        }
    }

    /// Forget, for the folder whose button it is: no longer remembered, and its preset no longer installed.
    @objc private func forgetPressed(_ sender: NSButton) {
        guard added.indices.contains(sender.tag) else { return }
        Settings().forget(added[sender.tag])
    }

    private func ask(_ words: SettingsText.Alert, confirm: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = words.message
        alert.informativeText = words.info
        alert.addButton(withTitle: confirm)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func tell(_ words: SettingsText.Alert) {
        let alert = NSAlert()
        alert.messageText = words.message
        alert.informativeText = words.info
        alert.runModal()
    }
}

/// Timeline: whether a new window shows its rows, whether the narration's take plays with the scene, what the ruler
/// counts in and the onion skin's ghosts, both also under View, and what a drag snaps to.
final class TimelinePane: SettingsPane {
    private var expanded: NSButton!
    private var units: NSPopUpButton!
    private var count: NSPopUpButton!
    private var step: NSPopUpButton!
    private var steps: [Int] = []
    private var beats: NSButton!
    private var acts: NSButton!
    private var playhead: NSButton!
    private var sound: NSButton!

    override func build() {
        expanded = Self.checkbox("Expand the Score in new windows", target: self, action: #selector(expandedChosen))
        row("New windows", expanded)
        help("Collapsed, the Score shows its transport and ruler; its disclosure button or View ▸ Expand Score shows the channels.")
        gap()
        sound = Self.checkbox("Play the Sound channel’s take with the movie", target: self, action: #selector(soundChosen))
        row("Sound", sound)
        help("The take leads: the movie follows its time, and a frame not drawn in time is skipped.")
        gap()
        units = Self.popUp(RulerUnits.allCases.map(\.title), target: self, action: #selector(unitsChosen))
        row("Ruler units", units)
        gap()
        count = Self.popUp(OnionSkin.counts.map { "\($0) each side" }, target: self, action: #selector(countChosen))
        step = Self.popUp([], target: self, action: #selector(stepChosen))
        row("Onion skin", count)
        row(nil, step)
        help("View ▸ Onion Skin shows these ghosts around the playhead while the movie is paused.")
        gap()
        beats = Self.checkbox("Markers", target: self, action: #selector(snapChosen))
        acts = Self.checkbox("Acts’ starts and ends", target: self, action: #selector(snapChosen))
        playhead = Self.checkbox("Playhead", target: self, action: #selector(snapChosen))
        row("Snap to", beats)
        row(nil, acts)
        row(nil, playhead)
        help("Hold Command while dragging to drag without snapping.")
    }

    override func refresh() {
        let settings = Settings()
        expanded.state = settings.timelineExpanded ? .on : .off
        sound.state = settings.narrationMuted ? .off : .on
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

    @objc private func expandedChosen() { Settings().timelineExpanded = expanded.state == .on }
    @objc private func soundChosen() { Settings().narrationMuted = sound.state == .off }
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
    private static let kinds = ["Videos", "Frames", "Stills"]

    override func build() {
        format = Self.popUp(MovieFormat.allCases.map(\.title), target: self, action: #selector(formatChosen))
        row("Video format", format)
        help("Export Video… and Export Folder… start on this format.")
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

/// Editing: how Tab indents in both text editors, the Script and the prompt, spaces to the next stop or a tab
/// character, and how wide a stop is.
final class EditingPane: SettingsPane {
    private var soft: NSButton!
    private var width: NSPopUpButton!
    private let widths = Array(EditorTabs.widths)

    override func build() {
        soft = Self.checkbox("Tab inserts spaces", target: self, action: #selector(chosen))
        width = Self.popUp(widths.map(String.init), target: self, action: #selector(chosen))
        row("Tabs", soft)
        row("Tab width", width)
        help("In the Script and the prompt: Tab and Shift-Tab indent and outdent the selected lines, and Tab at the caret goes to the next stop.")
    }

    override func refresh() {
        let tabs = Settings().editorTabs
        soft.state = tabs.soft ? .on : .off
        width.selectItem(at: widths.firstIndex(of: tabs.width) ?? 0)
    }

    @objc private func chosen() {
        Settings().editorTabs = EditorTabs(soft: soft.state == .on, width: widths[width.indexOfSelectedItem])
    }
}

/// The assistant's text: how big the transcript and the prompt are set, and the face the prompt is typed in.
final class AssistantPane: SettingsPane {
    private var transcript: NSPopUpButton!
    private var prompt: NSPopUpButton!
    private var face: NSPopUpButton!
    private var numbers: NSButton!
    private let sizes = Array(AssistantText.sizes)

    override func build() {
        let titles = sizes.map { "\($0) pt" }
        transcript = Self.popUp(titles, target: self, action: #selector(chosen))
        prompt = Self.popUp(titles, target: self, action: #selector(chosen))
        face = Self.popUp(PromptFace.allCases.map(\.title), target: self, action: #selector(chosen))
        numbers = Self.checkbox("Show line numbers", target: self, action: #selector(chosen))
        row("Transcript text size", transcript)
        gap()
        row("Prompt text size", prompt)
        row("Prompt font", face)
        row("Prompt lines", numbers)
        help("The prompt is where you type; the transcript is what you and the AI have said.")
    }

    override func refresh() {
        let text = Settings().assistantText
        transcript.selectItem(at: sizes.firstIndex(of: text.transcriptSize) ?? 0)
        prompt.selectItem(at: sizes.firstIndex(of: text.promptSize) ?? 0)
        face.selectItem(at: PromptFace.allCases.firstIndex(of: text.promptFace) ?? 0)
        numbers.state = text.promptLineNumbers ? .on : .off
    }

    @objc private func chosen() {
        Settings().assistantText = AssistantText(transcriptSize: sizes[transcript.indexOfSelectedItem],
                                                 promptSize: sizes[prompt.indexOfSelectedItem],
                                                 promptFace: PromptFace.allCases[face.indexOfSelectedItem],
                                                 promptLineNumbers: numbers.state == .on)
    }
}
