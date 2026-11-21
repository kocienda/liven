// The inspector's Document pane, shown while nothing is selected: the canvas size, the frame rate, the scene's end
// and its length, and the style it is drawn in. Each control is one edit (`DocumentFields`), saved at once. For a
// scene the app cannot write the controls are greyed under a line saying why.

import AppKit
import LivenAppCore
import LivenKit

@MainActor enum DocumentPane {
    /// The pane for `doc`. `why` is the reason its controls write nothing, or nil; `edit` makes and saves a change.
    static func make(_ doc: Document, why: String?, edit: @escaping (Edit) -> Void) -> NSView {
        guard doc.scene != nil else { return PaneStack("Document", [paneNote(why ?? "The scene did not open.")]) }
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

        let rate = ValueField(in: CGFloat(DocumentFields.rates.lowerBound)...CGFloat(DocumentFields.rates.upperBound),
                              width: Pane.wideField, suffix: "fps", get: { CGFloat(drawing()?.env.fps ?? 30) },
                              set: { edit(DocumentFields.frameRate(Int($0))) })

        let end = TextEntry(width: Pane.wideField + Pane.stepperGap + 15, get: { [weak doc] in
            doc?.scene?.file.map(DocumentFields.end(in:)) ?? ""
        }, placeholder: { drawing().map { TimeText.seconds($0.until) } ?? "" }, set: { edit(DocumentFields.end($0)) })
        end.alignment = .right
        let endRow = LabelRow("End", end)
        let length = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) {
            drawing().map { "Length: " + DocumentFields.length(until: $0.until, frames: $0.frames) } ?? ""
        }
        sized(length, Pane.content, 14)

        let style = LiveLabel(color: .secondaryLabelColor) { drawing().map { DocumentFields.style($0.env.style) } ?? "" }
        style.alignment = .right
        style.widthAnchor.constraint(lessThanOrEqualToConstant: 180).isActive = true

        var rows: [NSView] = [paneLabel("Canvas"), canvas, dimensions, LabelRow("Frame Rate", rate), endRow, length, LabelRow("Style", style)]
        if let why {
            rows.forEach(dim)
            rows.insert(paneNote(why), at: 0)
        }
        let pane = PaneStack("Document", rows)
        pane.setCustomSpacing(4, after: rows[rows.count - 7])
        pane.setCustomSpacing(4, after: endRow)
        return pane
    }
}
