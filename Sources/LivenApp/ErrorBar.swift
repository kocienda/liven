// The bar across the top of the canvas when the scene stops reading: the engine's words, with the line they name,
// over the last good picture, which stays where it was. It goes when the file reads again.

import AppKit

final class ErrorBar: NSView {
    private let text = NSTextField(wrappingLabelWithString: "")

    var message: String? {
        didSet {
            text.stringValue = message ?? ""
            isHidden = message == nil
        }
    }

    /// A line that reports rather than warns, as a bake's progress does: drawn in a quiet grey, not red.
    var quiet = false {
        didSet { layer?.backgroundColor = tone.cgColor }
    }

    private var tone: NSColor {
        (quiet ? NSColor.darkGray : NSColor.systemRed).withAlphaComponent(0.92)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = tone.cgColor
        text.isSelectable = true
        text.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        text.textColor = .white
        text.translatesAutoresizingMaskIntoConstraints = false
        addSubview(text)
        NSLayoutConstraint.activate([
            text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            text.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            text.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            text.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -9),
        ])
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
