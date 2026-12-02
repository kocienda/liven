// The Property Inspector's Markers section: every marker the Score draws under its time, earliest first, one row each
// (`MarkerListing.rows`), with its name, its time in the ruler's units and the words it quotes where it is cued. The
// selected row is the marker selected in the Score, and the two follow each other: a click on a row selects the
// marker and puts the playhead on it, a double-click on its name renames it in place, Delete removes the selected
// one, and the foot's + adds a marker at the playhead and − removes the selected one. Each is the edit the Score
// makes, as one undo step, made by the window.

import AppKit
import LivenAppCore

final class MarkersPane: NSView {
    /// A row clicked: its marker.
    var onChoose: (String) -> Void = { _ in }
    /// A marker's name typed over in its row: the old name and the new, for the window to rename or refuse.
    var onRename: (String, String) -> Void = { _, _ in }
    /// Delete, or the foot's −, on the selected marker.
    var onDelete: (String) -> Void = { _ in }
    /// The foot's +: a marker at the playhead.
    var onAdd: () -> Void = {}

    private let list = NSStackView()
    private let empty = paneNote("The movie has no markers. Add one at the playhead with +.")
    private let plusMinus = NSSegmentedControl(images: [NSImage(systemSymbolName: "plus", accessibilityDescription: "Add Marker")!,
                                                        NSImage(systemSymbolName: "minus", accessibilityDescription: "Remove Marker")!],
                                               trackingMode: .momentary, target: nil, action: nil)
    private var shown: [MarkerListing.Row] = []
    private var times: (units: RulerUnits, fps: Double) = (.seconds, 30)
    private var rows: [Row] = []
    private var selected: String?

    override init(frame: NSRect) {
        super.init(frame: frame)
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 0
        plusMinus.target = self
        plusMinus.action = #selector(pressedPlusMinus)
        plusMinus.setToolTip("Add a marker at the playhead", forSegment: 0)
        plusMinus.setToolTip("Remove the selected marker", forSegment: 1)
        plusMinus.refusesFirstResponder = true
        let foot = NSStackView(views: [plusMinus, NSView()])
        foot.orientation = .horizontal
        foot.distribution = .fill
        let stack = NSStackView(views: [list, empty, sized(foot, Pane.content, nil)])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = Pane.rowGap
        stack.edgeInsets = NSEdgeInsets(top: Pane.bodyTop, left: Pane.margin, bottom: Pane.bottom, right: Pane.margin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        setAccessibilityLabel("Markers")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    /// The rows for the markers, their times in the ruler's units, and the one selected in the Score.
    func show(_ markers: [MarkerListing.Row], selected: String?, units: RulerUnits, fps: Double) {
        if markers != shown || units != times.units || fps != times.fps {
            shown = markers
            times = (units, fps)
            rows.forEach { $0.removeFromSuperview() }
            rows = markers.map { marker in
                let row = Row(marker: marker, time: MarkerListing.time(marker.time, units: units, fps: fps), pane: self)
                list.addArrangedSubview(sized(row, Pane.content, marker.quote == nil ? Row.height : Row.quotedHeight))
                return row
            }
        }
        self.selected = selected
        for row in rows { row.show(selected: row.marker.name == selected) }
        empty.isHidden = !markers.isEmpty
        list.isHidden = markers.isEmpty
        plusMinus.setEnabled(selected.map { name in markers.contains { $0.name == name } } ?? false, forSegment: 1)
    }

    fileprivate func clicked(_ row: Row, count: Int) {
        window?.makeFirstResponder(self)
        if count == 2, row.marker.name == selected {
            row.beginRenaming()
        } else if count == 1 {
            onChoose(row.marker.name)
        }
    }

    fileprivate func renamed(_ row: Row, to typed: String) {
        let old = row.marker.name
        let name = typed.trimmingCharacters(in: .whitespaces)
        row.show(selected: old == selected)
        if name != old { onRename(old, name) }
    }

    override func keyDown(with event: NSEvent) {
        // Delete and Forward Delete take the selected marker.
        if [51, 117].contains(event.keyCode), let selected, shown.contains(where: { $0.name == selected }) {
            return onDelete(selected)
        }
        super.keyDown(with: event)
    }

    @objc private func pressedPlusMinus() {
        if plusMinus.selectedSegment == 0 { return onAdd() }
        if let selected { onDelete(selected) }
    }

    /// One row: a marker's name, typed over in place to rename it, its time against the trailing edge, and under them
    /// the words it quotes where it is cued; filled while it is the marker selected.
    fileprivate final class Row: NSView, NSTextFieldDelegate {
        static let height: CGFloat = 22
        static let quotedHeight: CGFloat = 38

        let marker: MarkerListing.Row
        private weak var pane: MarkersPane?
        private let name = NSTextField(labelWithString: "")
        private let time = NSTextField(labelWithString: "")
        private let quote = NSTextField(labelWithString: "")
        private var selected = false
        private var renaming = false

        init(marker: MarkerListing.Row, time text: String, pane: MarkersPane) {
            self.marker = marker
            self.pane = pane
            super.init(frame: .zero)
            name.font = Pane.label
            name.stringValue = marker.name
            name.lineBreakMode = .byTruncatingTail
            name.delegate = self
            time.font = NSFont.monospacedDigitSystemFont(ofSize: Pane.captionSize, weight: .regular)
            time.stringValue = text
            time.alignment = .right
            quote.font = Pane.caption
            quote.stringValue = marker.quote.map { "\u{201C}\($0)\u{201D}" } ?? ""
            quote.lineBreakMode = .byTruncatingTail
            quote.isHidden = marker.quote == nil
            for v in [name, time, quote] {
                v.translatesAutoresizingMaskIntoConstraints = false
                addSubview(v)
            }
            time.setContentCompressionResistancePriority(.required, for: .horizontal)
            NSLayoutConstraint.activate([
                name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
                name.trailingAnchor.constraint(lessThanOrEqualTo: time.leadingAnchor, constant: -8),
                name.centerYAnchor.constraint(equalTo: topAnchor, constant: Self.height / 2),
                time.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
                time.firstBaselineAnchor.constraint(equalTo: name.firstBaselineAnchor),
                quote.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
                quote.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -6),
                quote.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 1),
            ])
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
            setAccessibilityLabel(marker.name)
            toolTip = "Select \(marker.name) and go to it"
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override var isFlipped: Bool { true }

        func show(selected: Bool) {
            self.selected = selected
            if !renaming {
                name.stringValue = marker.name
                name.textColor = selected ? .alternateSelectedControlTextColor : .labelColor
            }
            time.textColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor
            quote.textColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor
            setAccessibilitySelected(selected)
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            guard selected, !renaming else { return }
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        }

        override func mouseDown(with event: NSEvent) {
            guard !renaming else { return super.mouseDown(with: event) }
            pane?.clicked(self, count: event.clickCount)
        }

        override func accessibilityPerformPress() -> Bool {
            pane?.clicked(self, count: 1)
            return true
        }

        /// The name made a field to type over, all of it selected.
        func beginRenaming() {
            renaming = true
            name.isEditable = true
            name.isBezeled = true
            name.drawsBackground = true
            name.textColor = .labelColor
            needsDisplay = true
            window?.makeFirstResponder(name)
            name.currentEditor()?.selectAll(nil)
        }

        private func endRenaming() {
            renaming = false
            name.isEditable = false
            name.isBezeled = false
            name.drawsBackground = false
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard renaming else { return }
            let typed = name.stringValue
            endRenaming()
            pane?.renamed(self, to: typed)
        }

        /// Escape puts the name back and types nothing.
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
            name.stringValue = marker.name
            endRenaming()
            window?.makeFirstResponder(nil)
            pane?.renamed(self, to: marker.name)
            return true
        }
    }
}
