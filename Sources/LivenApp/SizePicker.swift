// The canvas size, chosen from the table of standard sizes and their half widths, or typed as a custom width and
// height. File ▸ New puts it under its save panel, and Format ▸ Canvas Size under its sheet. Choosing a size from the
// menu fills the two fields; typing in them picks the size of the table they make, or Custom.

import AppKit
import LivenAppCore

final class SizePicker: NSView, NSTextFieldDelegate {
    private let sizes = NSPopUpButton(frame: .zero, pullsDown: false)
    private let widthField = NSTextField()
    private let heightField = NSTextField()
    private static let customTag = -1

    var width: Int { Self.number(widthField) }
    var height: Int { Self.number(heightField) }
    /// What a field says as a whole number, its digits grouped or not (`1,080`); 0 for anything else, which `refusal`
    /// refuses.
    private static func number(_ field: NSTextField) -> Int {
        let text = (field.currentEditor()?.string ?? field.stringValue).trimmingCharacters(in: .whitespaces)
        let grouping = Locale.current.groupingSeparator ?? ","
        return Int(text.replacingOccurrences(of: grouping, with: "").replacingOccurrences(of: ",", with: "")) ?? 0
    }
    /// Why the fields are not a canvas, or nil.
    var refusal: String? { CanvasSizes.refusal(width: width, height: height) }

    init(width: Int, height: Int) {
        super.init(frame: NSRect(x: 0, y: 0, width: 420, height: 64))
        for (i, size) in CanvasSizes.all.enumerated() {
            sizes.addItem(withTitle: size.label)
            sizes.lastItem?.tag = i
        }
        sizes.menu?.addItem(.separator())
        sizes.addItem(withTitle: "Custom")
        sizes.lastItem?.tag = Self.customTag
        sizes.target = self
        sizes.action = #selector(chose(_:))

        for field in [widthField, heightField] {
            field.delegate = self
            field.alignment = .right
        }
        widthField.stringValue = String(width)
        heightField.stringValue = String(height)

        let label = NSTextField(labelWithString: "Canvas:")
        let by = NSTextField(labelWithString: "×")
        let px = NSTextField(labelWithString: "pixels")
        let row = NSStackView(views: [widthField, by, heightField, px])
        row.spacing = 6
        let grid = NSGridView(views: [[label, sizes], [NSGridCell.emptyContentView, row]])
        grid.rowSpacing = 8
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing
        grid.translatesAutoresizingMaskIntoConstraints = false
        addSubview(grid)
        NSLayoutConstraint.activate([
            widthField.widthAnchor.constraint(equalToConstant: 64),
            heightField.widthAnchor.constraint(equalToConstant: 64),
            grid.centerXAnchor.constraint(equalTo: centerXAnchor),
            grid.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            grid.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 12),
        ])
        showName()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func chose(_ sender: Any?) {
        let tag = sizes.selectedTag()
        guard tag != Self.customTag else { return }
        let size = CanvasSizes.all[tag]
        widthField.stringValue = String(size.width)
        heightField.stringValue = String(size.height)
    }

    func controlTextDidChange(_ note: Notification) { showName() }

    /// The menu says which size of the table the fields are, or Custom.
    private func showName() {
        let i = CanvasSizes.named(width: width, height: height).flatMap { CanvasSizes.all.firstIndex(of: $0) }
        sizes.selectItem(withTag: i ?? Self.customTag)
    }
}
