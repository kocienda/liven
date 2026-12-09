// The inspector's Document section, below the selection's sections: the canvas size, the frame rate (a pop-up of the
// standard rates, `FrameRates`), the scene's end
// and its length, and the style it is drawn in, a pop-up of the styles folder's styles that chooses one. Each
// control is one edit (`DocumentFields`, `Styling.choose`), saved at once. For a scene the app cannot write the
// controls are grayed under a line saying why. Under it the scene's stills are listed by name and time, where a
// click puts the playhead on one; for a pile, which has no `end` and keeps no stills, its five cells instead, each
// with where it comes from.

import AppKit
import UniformTypeIdentifiers
import LivenAppCore
import LivenKit

@MainActor enum DocumentPane {
    /// The pane for `doc`. `why` is the reason its controls write nothing, or nil; `edit` makes and saves a change.
    static func make(_ doc: Document, why: String?, edit: @escaping (Edit) -> Void) -> NSView {
        guard doc.scene != nil else { return PaneStack("Document", [paneNote(why ?? "The movie did not open.")]) }
        let drawing = { [weak doc] in doc?.scene?.drawing }
        let size = { () -> (width: Int, height: Int) in
            drawing().map { (Int($0.env.width), Int($0.env.height)) } ?? (0, 0)
        }
        let pixels = 1...CGFloat(CanvasSizes.largest)

        let width = ValueField(in: pixels, width: Pane.wideField, get: { CGFloat(size().width) },
                               set: { edit(DocumentFields.canvas(width: Int($0), height: size().height)) })
        let height = ValueField(in: pixels, width: Pane.wideField, get: { CGFloat(size().height) },
                                set: { edit(DocumentFields.canvas(width: size().width, height: Int($0))) })
        let sizes = CanvasSizes.all
        let canvas = Choices(sizes.map(\.label) + [nil, "Custom"], get: {
            CanvasSizes.named(width: size().width, height: size().height).flatMap { sizes.firstIndex(of: $0) } ?? sizes.count
        }, set: { [weak width] i in
            if i < sizes.count {
                edit(DocumentFields.canvas(width: sizes[i].width, height: sizes[i].height))
            } else if let field = width?.field {
                // Custom is typed: the width takes the keyboard.
                field.window?.makeFirstResponder(field)
            }
        })
        let dimensions = Beside([Captioned("Width", width: Pane.wideField, width), Captioned("Height", width: Pane.wideField, height)],
                                gap: 12, height: Pane.control + 16)

        let rate = FrameRatePopUp(fps: { drawing()?.env.fps ?? 30 }, set: { edit(DocumentFields.frameRate($0)) })

        let end = TextEntry(width: Pane.wideField + Pane.stepperGap + 15, get: { [weak doc] in
            doc?.scene?.file.map(DocumentFields.end(in:)) ?? ""
        }, placeholder: { drawing().map { TimeText.seconds($0.until) } ?? "" }, set: { edit(DocumentFields.end($0)) })
        end.alignment = .right
        let endRow = LabelRow("End", end)
        let length = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) {
            drawing().map { "Length: " + DocumentFields.length(until: $0.until, frames: $0.frames) } ?? ""
        }
        sized(length, Pane.content, 14)

        // The shutter is written pictures' alone, and the pane says so once under its fields.
        let shutter = ValueField(in: 0...1, step: 0.05, fraction: 2, width: Pane.wideField, get: { CGFloat(drawing()?.shutter?.open ?? 0) },
                                 set: { edit(DocumentFields.shutter(Double($0))) })
        shutter.isDefault = { drawing()?.shutter == nil }
        let samples = ValueField(in: CGFloat(Shutter.sampleRange.lowerBound)...CGFloat(Shutter.sampleRange.upperBound), width: Pane.wideField,
                                 get: { CGFloat(drawing()?.shutter?.samples ?? Shutter.defaultSamples) },
                                 set: { edit(DocumentFields.samples(Int($0))) })
        samples.isDefault = { drawing()?.shutter == nil }
        let shutterRow = Beside([Captioned("Shutter", width: Pane.wideField, shutter), Captioned("Samples", width: Pane.wideField, samples)],
                                gap: 12, height: Pane.control + 16)
        let shutterNote = paneNote(DocumentFields.shutterNote)

        // How far past true every thing that sets none moves: the movie's own `jaunt`, or grayed its style's. The
        // slider's first half covers 0 to 0.5 (`JauntDial`), and a drag is one edit, made when it ends.
        let jauntNow = { () -> CGFloat in
            guard let j = drawing()?.movieJaunt else { return 0 }
            return CGFloat(j.own ?? j.style)
        }
        let jauntEdit = Settled { edit(DocumentFields.jaunt(Double($0))) }
        let jauntField = ValueField(in: 0...2, step: 0.05, fraction: 2, get: jauntNow, set: { edit(DocumentFields.jaunt(Double($0))) })
        jauntField.isDefault = { drawing()?.movieJaunt.own == nil }
        jauntField.cleared = { edit(DocumentFields.jaunt(nil)) }
        let jaunt = SliderRow("Jaunt", field: jauntField, in: 0...1, get: jauntNow, set: { jauntEdit.put($0) },
                              toValue: { CGFloat(JauntDial.jaunt(at: Double($0))) }, toTravel: { CGFloat(JauntDial.travel(of: Double($0))) })
        let style = StylePopUp(current: { [weak doc] in
            doc?.scene?.file.map { Styling.current(in: $0, drawing: drawing()) } ?? drawing()?.env.style.name ?? "tug"
        }, set: { [weak doc] in
            edit(Styling.choose($0, taken: Referring.taken("style.name", file: doc?.scene?.file, drawing: drawing()) != nil))
        })

        // A pile's length is its `until` and fade, which the timeline's markers drag; it writes no `end`.
        let isPile = drawing()?.pileSchedule != nil
        let canvasLabel = paneLabel("Stage")
        // A long pop-up takes the pane's width on a row of its own under its label, as Keynote's Color Fill does.
        let styleLabel = paneLabel("Style")
        style.setAccessibilityLabel("Style")
        // A value the scene takes from a file it refers to says so under it; writing it writes the scene's own.
        func from(_ key: String) -> [NSView] {
            guard Referring.caption(key, file: doc.scene?.file, drawing: drawing(), scene: doc.sceneURL) != nil else { return [] }
            let caption = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) { [weak doc] in
                Referring.caption(key, file: doc?.scene?.file, drawing: doc?.scene?.drawing, scene: doc?.sceneURL) ?? ""
            }
            caption.setAccessibilityLabel("\(key) taken")
            sized(caption, Pane.content, 14)
            return [caption]
        }
        var rows: [NSView] = [canvasLabel, canvas, dimensions] + from("size") + [LabelRow("Tempo", rate)] + from("fps")
            + (isPile ? [] : [endRow]) + [length] + (isPile ? [] : [shutterRow, shutterNote, jaunt]) + [styleLabel, style] + from("style.name")
        if let why {
            rows.forEach(dim)
            rows.insert(paneNote(why), at: 0)
        }
        let pane = PaneStack("Document", rows)
        pane.setCustomSpacing(4, after: canvasLabel)
        pane.setCustomSpacing(4, after: styleLabel)
        if !isPile { pane.setCustomSpacing(4, after: endRow) }
        return pane
    }

    /// The Cells pane of a pile: the four slots and the tray it needs, each with where it comes from (the bindings
    /// beside the scene, or the scene's own `[cells]`), and what a missing one means. Nil for a scene of shapes.
    static func cellsPane(_ doc: Document) -> NSView? {
        guard doc.scene?.drawing.pileSchedule != nil else { return nil }
        let beside = doc.sceneURL.map(SceneBindings.file(for:))
        let bindings = beside.flatMap { FileManager.default.fileExists(atPath: $0.path) ? try? Bindings(json: $0) : nil } ?? Bindings()
        let cells = PileTimeline.cells(in: doc.scene?.file, bindings: bindings)
        let rows: [NSView] = cells.map { cell in
            let name = NSTextField(labelWithString: cell.name)
            name.font = .monospacedSystemFont(ofSize: Pane.captionSize, weight: .regular)
            let given = NSTextField(labelWithString: cell.given.text)
            given.font = Pane.caption
            given.textColor = cell.given == .none ? .systemRed : .secondaryLabelColor
            return Between(name, given, height: 18)
        }
        return PaneStack("Cells", gap: 4, rows + [paneNote(PileTimeline.cellsNote(cells))])
    }

    /// The Data pane: a row a list the scene draws from, its name and how many of what from where (`team`,
    /// `5 rows · in the scene`). Nil for a scene with no data.
    static func dataPane(_ doc: Document) -> NSView? {
        guard let drawing = doc.scene?.drawing else { return nil }
        let listed = DataListing.rows(of: drawing)
        guard !listed.isEmpty else { return nil }
        let rows: [NSView] = listed.map { row in
            let name = NSTextField(labelWithString: row.name)
            name.font = .monospacedSystemFont(ofSize: Pane.captionSize, weight: .regular)
            let detail = NSTextField(labelWithString: row.detail)
            detail.font = Pane.caption
            detail.textColor = .secondaryLabelColor
            return Between(name, detail, height: 18)
        }
        return PaneStack("Data", gap: 4, rows)
    }

    /// The References pane: a row a file the scene's `refer` names, its own icon and its name, whole, with the path as
    /// written its tooltip, and Open and Remove as two small icons at its right; a file that is not there is named in
    /// the caution color, its tooltip says so, and it has Remove alone. Add is the plus at the section's head
    /// (`addReference`). Shown for every scene that opened, a pile's too.
    static func referencesPane(_ doc: Document, edit: @escaping (Edit) -> Void) -> NSView? {
        guard doc.scene != nil, let scene = doc.sceneURL else { return nil }
        let rows: [NSView] = Referring.rows(file: doc.scene?.file, scene: scene).map { row in
            let icon = NSImageView(image: row.missing ? NSWorkspace.shared.icon(for: sceneType) : NSWorkspace.shared.icon(forFile: row.url.path))
            icon.imageScaling = .scaleProportionallyUpOrDown
            sized(icon, 16, 16)
            let name = NSTextField(labelWithString: row.name)
            name.font = Pane.label
            name.textColor = row.missing ? .systemOrange : .labelColor
            name.lineBreakMode = .byTruncatingTail
            name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let file = NSStackView(views: [icon, name])
            file.spacing = 6
            file.toolTip = row.help
            file.setAccessibilityElement(true)
            file.setAccessibilityRole(.staticText)
            file.setAccessibilityLabel(row.missing ? "\(row.name), not found" : row.name)
            let remove = iconButton("minus.circle", help: "Remove Reference to \(row.name)") { edit(Referring.remove(row.written)) }
            let buttons = row.missing ? [remove] : [iconButton("arrow.up.forward.square", help: "Open \(row.name)") {
                NSDocumentController.shared.openDocument(withContentsOf: row.url, display: true) { _, _, _ in }
            }, remove]
            let trailing = NSStackView(views: buttons)
            trailing.spacing = 4
            return Between(file, trailing, height: 24)
        }
        let empty = rows.isEmpty ? [paneNote("The movie refers to no other movie file.")] : []
        return PaneStack("References", gap: 4, rows + empty)
    }

    /// The plus at the References section's head, as the Cast's heads have one: it chooses a scene file to refer to.
    /// Nil where the References section has no pane.
    static func addReference(_ doc: Document, edit: @escaping (Edit) -> Void) -> NSButton? {
        guard doc.scene != nil, let scene = doc.sceneURL else { return nil }
        let add = iconButton("plus", help: "Add Reference…") { [weak doc] in
            let panel = NSOpenPanel()
            panel.allowedContentTypes = SceneFiles.extensions.compactMap { UTType(filenameExtension: $0) }
            panel.directoryURL = scene.deletingLastPathComponent()
            panel.message = "Choose a movie file this movie shares with."
            guard let window = doc?.windowControllers.first?.window else { return }
            panel.beginSheetModal(for: window) { answer in
                guard answer == .OK, let url = panel.url else { return }
                edit(Referring.add(url, to: scene))
            }
        }
        add.setAccessibilityLabel("Add Reference")
        return add
    }

    /// The scene type's icon, for a referred file that is not there to show its own.
    private static var sceneType: UTType { UTType("com.kocienda.liven-scene") ?? UTType(filenameExtension: SceneFiles.own) ?? .data }

    /// A small borderless button of one symbol, its tooltip and its accessibility label the same words.
    private static func iconButton(_ symbol: String, help: String, _ act: @escaping () -> Void) -> NSButton {
        let button = LiveButton("", enabled: { true }, act)
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: help)
        button.imagePosition = .imageOnly
        button.isBordered = false
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = help
        button.setAccessibilityLabel(help)
        return button
    }

    /// The scene's stills, earliest first; none for a pile or a scene that did not open.
    static func stills(_ doc: Document) -> [SceneSchedule.Still] {
        (doc.scene?.drawing as? Scene)?.schedule.stills ?? []
    }

    /// The Stills pane: a row a still, its name and its time as the file writes it; a click goes to it. Nil where
    /// the scene keeps none.
    static func stillsPane(_ doc: Document, goTo: @escaping (Double) -> Void) -> NSView? {
        let stills = stills(doc)
        guard !stills.isEmpty else { return nil }
        let rows: [NSView] = stills.map { still in
            let name = still.name
            let time = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) { [weak doc] in
                let written = doc?.scene?.file.map { Stills.text(of: name, in: $0) } ?? ""
                let now = doc.map { DocumentPane.stills($0).first { $0.name == name }?.time ?? still.time } ?? still.time
                let seconds = TimeText.seconds(now) + " s"
                return written.isEmpty || written == TimeText.seconds(now) ? seconds : "\(written) · \(seconds)"
            }
            let button = LiveButton(name, enabled: { true }) { [weak doc] in
                goTo(doc.map { DocumentPane.stills($0).first { $0.name == name }?.time ?? still.time } ?? still.time)
            }
            button.isBordered = false
            button.contentTintColor = .labelColor
            button.alignment = .left
            button.image = NSImage(systemSymbolName: "diamond.fill", accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.imageScaling = .scaleProportionallyDown
            button.toolTip = "Go to \(name)"
            return Between(button, time, height: 18)
        }
        return PaneStack("Stills", gap: 4, rows)
    }
}

/// The Frame Rate row's pop-up: the standard rates, and the file's own after them when it is none of them, rebuilt
/// when the file's rate changes. Choosing what is shown writes nothing.
final class FrameRatePopUp: NSPopUpButton, Refreshing {
    private let fps: () -> Double
    private let set: (FrameRate) -> Void
    private var items: [FrameRate] = []

    init(fps: @escaping () -> Double, set: @escaping (FrameRate) -> Void) {
        self.fps = fps
        self.set = set
        super.init(frame: .zero, pullsDown: false)
        font = Pane.label
        target = self
        action = #selector(chose(_:))
        sized(self, 150, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func chose(_ sender: Any?) {
        let i = indexOfSelectedItem
        guard items.indices.contains(i), i != FrameRates.chosen(for: fps(), in: items) else { return }
        set(items[i])
    }

    func refresh() {
        let now = FrameRates.items(for: fps())
        if now != items {
            items = now
            removeAllItems()
            addItems(withTitles: now.map(\.title))
        }
        selectItem(at: FrameRates.chosen(for: fps(), in: items))
    }
}

/// The Style row's pop-up: every style of the styles folder by name, `tug · built-in` where the folder has no `tug`,
/// and "Choose Library Folder…" last. Choosing a style writes the scene's `style.name`. A style the scene names that
/// the folder does not have, one named by its path say, is an item of its own. The folder is read when the pop-up is
/// built, when it opens, and when the scene names a style the list does not have.
final class StylePopUp: NSPopUpButton, Refreshing, NSMenuDelegate {
    private let current: () -> String
    private let set: (String) -> Void
    private var names: [String] = []

    init(current: @escaping () -> String, set: @escaping (String) -> Void) {
        self.current = current
        self.set = set
        super.init(frame: .zero, pullsDown: false)
        font = Pane.label
        target = self
        action = #selector(chose(_:))
        menu?.delegate = self
        sized(self, Pane.content, nil)
        fill()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func fill() {
        let now = current()
        var choices = Styling.choices(in: Settings().stylesFolder, current: now)
        if !choices.contains(where: { $0.name == now }) {
            choices.insert(StyleChoice(name: now, title: now, file: nil), at: 0)
        }
        names = choices.map(\.name)
        removeAllItems()
        for (i, choice) in choices.enumerated() {
            let item = NSMenuItem(title: choice.title, action: nil, keyEquivalent: "")
            item.tag = i
            menu?.addItem(item)
        }
        menu?.addItem(.separator())
        let folder = NSMenuItem(title: "Choose Library Folder…", action: nil, keyEquivalent: "")
        folder.tag = -1
        menu?.addItem(folder)
        selectItem(withTag: names.firstIndex(of: now) ?? 0)
    }

    func menuNeedsUpdate(_ menu: NSMenu) { fill() }

    @objc private func chose(_ sender: Any?) {
        let tag = selectedTag()
        guard names.indices.contains(tag) else {
            // The library is chosen as Settings ▸ General chooses it, and the scene opens again with it.
            selectItem(withTag: names.firstIndex(of: current()) ?? 0)
            NSApp.sendAction(#selector(AppDelegate.chooseLibraryFolder(_:)), to: nil, from: self)
            fill()
            return
        }
        if names[tag] != current() { set(names[tag]) }
    }

    func refresh() {
        let now = current()
        if let i = names.firstIndex(of: now) { selectItem(withTag: i) } else { fill() }
    }
}
