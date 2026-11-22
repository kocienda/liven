// Tug's icons, drawn as Tug draws them: Lucide's outlines on a 24-point grid, stroked 2 wide with round ends, as
// template images a view tints. Underling carries the four it needs rather than a library.
import AppKit

public enum UnderlingIcon: String, CaseIterable, Sendable {
    /// The user's row: Lucide `user`.
    case user
    /// The reply's row: Lucide `bot`.
    case bot
    /// Every Copy: Lucide `copy`.
    case copy
    /// A Copy just pressed: Lucide `check`.
    case check

    /// The icon at `size` points square, as a template image.
    public func image(size: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            let scale = rect.width / 24
            let path = self.path
            path.transform(using: AffineTransform(scale: scale))
            path.lineWidth = 2 * scale
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = rawValue
        return image
    }

    /// The outline on Lucide's grid, y down.
    var path: NSBezierPath {
        let path = NSBezierPath()
        switch self {
        case .user:
            // M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2, and the head, a circle of 4 at 12,7.
            path.move(to: NSPoint(x: 19, y: 21))
            path.line(to: NSPoint(x: 19, y: 19))
            path.appendArc(withCenter: NSPoint(x: 15, y: 19), radius: 4, startAngle: 0, endAngle: 270, clockwise: true)
            path.line(to: NSPoint(x: 9, y: 15))
            path.appendArc(withCenter: NSPoint(x: 9, y: 19), radius: 4, startAngle: 270, endAngle: 180, clockwise: true)
            path.line(to: NSPoint(x: 5, y: 21))
            path.appendOval(in: NSRect(x: 8, y: 3, width: 8, height: 8))
        case .bot:
            path.move(to: NSPoint(x: 12, y: 8))
            path.line(to: NSPoint(x: 12, y: 4))
            path.line(to: NSPoint(x: 8, y: 4))
            path.appendRoundedRect(NSRect(x: 4, y: 8, width: 16, height: 12), xRadius: 2, yRadius: 2)
            for (from, to) in [((2.0, 14.0), (4.0, 14.0)), ((20, 14), (22, 14)), ((15, 13), (15, 15)), ((9, 13), (9, 15))] {
                path.move(to: NSPoint(x: from.0, y: from.1))
                path.line(to: NSPoint(x: to.0, y: to.1))
            }
        case .copy:
            path.appendRoundedRect(NSRect(x: 8, y: 8, width: 14, height: 14), xRadius: 2, yRadius: 2)
            // M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2
            path.move(to: NSPoint(x: 4, y: 16))
            path.appendArc(withCenter: NSPoint(x: 4, y: 14), radius: 2, startAngle: 90, endAngle: 180, clockwise: false)
            path.line(to: NSPoint(x: 2, y: 4))
            path.appendArc(withCenter: NSPoint(x: 4, y: 4), radius: 2, startAngle: 180, endAngle: 270, clockwise: false)
            path.line(to: NSPoint(x: 14, y: 2))
            path.appendArc(withCenter: NSPoint(x: 14, y: 4), radius: 2, startAngle: 270, endAngle: 360, clockwise: false)
        case .check:
            path.move(to: NSPoint(x: 20, y: 6))
            path.line(to: NSPoint(x: 9, y: 17))
            path.line(to: NSPoint(x: 4, y: 12))
        }
        return path
    }
}

/// How a Copy is drawn where it stands: the icon alone on a code fence, and the icon with the word on the line that
/// ends a turn and on the foot of a prompt. A reply's row and a block's header carry none, since their words can be
/// selected and copied as any text is.
public enum UnderlingCopyForm: Equatable, Sendable {
    case icon
    case iconAndWord

    /// The places a Copy stands.
    public enum Place: CaseIterable, Sendable { case codeFence, turnEnd, prompt }

    public static func at(_ place: Place) -> UnderlingCopyForm {
        place == .codeFence ? .icon : .iconAndWord
    }

    /// The word beside the icon, in Tug's small capitals; empty for the icon alone.
    public var word: String { self == .iconAndWord ? "COPY" : "" }
}

/// A Copy button in Tug's form for its place: the copy icon, then the check for a moment once pressed. Under the
/// pointer it darkens on a soft ground, so it reads as something to press.
final class UnderlingCopyButton: NSButton {
    let form: UnderlingCopyForm
    private let tokens: UnderlingTokens
    private let payload: () -> String
    private var shownIcon = UnderlingIcon.copy
    private(set) var hovered = false {
        didSet {
            guard hovered != oldValue else { return }
            show(shownIcon)
        }
    }

    init(_ place: UnderlingCopyForm.Place, tokens: UnderlingTokens, copy: @escaping () -> String) {
        form = UnderlingCopyForm.at(place)
        self.tokens = tokens
        payload = copy
        super.init(frame: .zero)
        isBordered = false
        setButtonType(.momentaryChange)
        contentTintColor = tokens.muted
        toolTip = "Copy"
        setAccessibilityLabel("Copy")
        target = self
        action = #selector(press)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 4
        show(.copy)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Room round the icon and the word for the ground the pointer brings.
    override var intrinsicContentSize: NSSize {
        let size = super.intrinsicContentSize
        return NSSize(width: size.width + 8, height: size.height + 4)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    private func show(_ icon: UnderlingIcon) {
        shownIcon = icon
        let colour = hovered ? tokens.text : tokens.muted
        contentTintColor = colour
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = (hovered ? tokens.codeBackground : NSColor.clear).cgColor
        }
        image = icon.image(size: tokens.copyIconSize)
        if form == .iconAndWord {
            imagePosition = .imageLeading
            attributedTitle = NSAttributedString(string: form.word, attributes: [
                .font: NSFont.systemFont(ofSize: tokens.endLineSize - 1, weight: .medium),
                .foregroundColor: colour,
                .kern: 0.6,
            ])
        } else {
            imagePosition = .imageOnly
            title = ""
        }
    }

    @objc private func press() {
        underlingCopy(payload())
        show(.check)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.show(.copy) }
    }
}
