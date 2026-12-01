// An accordion section's header: a band the whole width, all of it a target, a chevron that turns as the section
// opens, the title, and a word or a control at the trailing edge.
import AppKit

final class UnderlingAccordionHeaderView: NSView {
    weak var item: UnderlingAccordionItem?

    /// How open the section is drawn, 0 closed to 1 open: the chevron's turn, animated through the animator.
    @objc dynamic var openness: CGFloat = 1 {
        didSet {
            showDetail()
            needsDisplay = true
        }
    }

    /// Whether this is the first header shown, which draws no rule above it.
    var isFirst = false { didSet { if isFirst != oldValue { needsDisplay = true } } }
    /// Whether this is the last header shown, which draws a rule under it even while closed, where the band ends.
    var isLast = false { didSet { if isLast != oldValue { needsDisplay = true } } }
    /// Room at the right the band is drawn across and nothing is laid out in: a scroller's, kept while it is away.
    var trailingRoom: CGFloat = 0 { didSet { if trailingRoom != oldValue { needsLayout = true; needsDisplay = true } } }
    /// The right edge of what the header lays out.
    private var edge: CGFloat { bounds.maxX - trailingRoom }
    /// Whether the header is pinned over its body at the scroll's top, which draws a rule under it.
    var isFloating = false { didSet { if isFloating != oldValue { needsDisplay = true } } }

    private var hovered = false { didSet { if hovered != oldValue { needsDisplay = true } } }
    var pressed = false { didSet { if pressed != oldValue { needsDisplay = true } } }
    /// Whether the header is lifted by a drag, drawn with a shadow over the sections it passes.
    var isLifted = false {
        didSet {
            guard isLifted != oldValue else { return }
            if isLifted {
                let shadow = NSShadow()
                shadow.shadowBlurRadius = 6
                shadow.shadowOffset = NSSize(width: 0, height: -2)
                shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
                self.shadow = shadow
            } else {
                shadow = nil
            }
            needsDisplay = true
        }
    }

    private let titleField = NSTextField(labelWithString: "")
    private let detailField = NSTextField(labelWithString: "")

    init(item: UnderlingAccordionItem) {
        self.item = item
        super.init(frame: .zero)
        for field in [titleField, detailField] {
            field.lineBreakMode = .byTruncatingTail
            field.maximumNumberOfLines = 1
            field.cell?.usesSingleLineMode = true
            field.setAccessibilityElement(false)
            addSubview(field)
        }
        openness = item.collapsedState ? 0 : 1
    }

    required init?(coder: NSCoder) { fatalError("not from a nib") }

    override static func defaultAnimation(forKey key: NSAnimatablePropertyKey) -> Any? {
        key == "openness" ? CABasicAnimation() : super.defaultAnimation(forKey: key)
    }

    private var tokens: UnderlingTokens { item?.owner?.tokens ?? .standard }

    /// Takes the item's words, accessory and tooltip.
    func refresh() {
        guard let item else { return }
        let tokens = tokens
        titleField.stringValue = item.title
        titleField.font = tokens.accordionTitle
        titleField.textColor = tokens.text
        detailField.stringValue = item.detail ?? ""
        detailField.font = tokens.accordionDetail
        detailField.textColor = tokens.muted
        showDetail()
        if let accessory = item.accessoryView, accessory.superview !== self { addSubview(accessory) }
        toolTip = item.toolTip
        openness = item.collapsedState ? 0 : 1
        needsLayout = true
        needsDisplay = true
    }

    /// The detail is what a closed section says of its body, so it shows only while the section is closed (or
    /// more closed than open, as it animates), and never beside an accessory.
    private func showDetail() {
        guard let item else { return }
        let hidden = item.accessoryView != nil || (item.detail ?? "").isEmpty || openness > 0.5
        guard hidden != detailField.isHidden else { return }
        detailField.isHidden = hidden
        needsLayout = true
    }

    /// A header made narrower or wider, as when a scroller comes or goes, lays its words out again.
    override func setFrameSize(_ newSize: NSSize) {
        let resized = newSize.width != frame.width
        super.setFrameSize(newSize)
        if resized { needsLayout = true }
    }

    // MARK: Layout and drawing

    private var rightToLeft: Bool { userInterfaceLayoutDirection == .rightToLeft }

    /// The chevron's box, centered in its column at the leading edge.
    private var triangleBox: NSRect {
        let tokens = tokens
        let size = tokens.accordionTriangleSize
        let x = rightToLeft ? edge - tokens.accordionInset - size : tokens.accordionInset
        return NSRect(x: x, y: (bounds.height - size) / 2, width: size, height: size)
    }

    override func layout() {
        super.layout()
        guard let item else { return }
        let tokens = tokens
        let inset = tokens.accordionInset
        let lead = inset + tokens.accordionTriangleSize + tokens.accordionTriangleGap
        var trailing: CGFloat = 0
        if let accessory = item.accessoryView {
            let size = accessory.fittingSize
            let width = min(size.width, edge / 2)
            let x = rightToLeft ? inset : edge - inset - width
            accessory.frame = NSRect(x: x, y: ((bounds.height - size.height) / 2).rounded(), width: width,
                                     height: size.height)
            trailing = width + 8
        } else if !detailField.isHidden {
            // The cell's own size, which holds the words whole; a label's intrinsic width is short of it.
            let cell = detailField.cell?.cellSize ?? detailField.intrinsicContentSize
            let size = NSSize(width: cell.width.rounded(.up), height: detailField.intrinsicContentSize.height)
            let width = min(size.width, (edge / 3).rounded(.down))
            let x = rightToLeft ? inset : edge - inset - width
            detailField.frame = NSRect(x: x, y: ((bounds.height - size.height) / 2).rounded(), width: width,
                                       height: size.height)
            trailing = width + 8
        }
        let height = titleField.intrinsicContentSize.height
        let width = max(edge - lead - inset - trailing, 0)
        let x = rightToLeft ? edge - lead - width : lead
        titleField.alignment = rightToLeft ? .right : .left
        titleField.frame = NSRect(x: x, y: ((bounds.height - height) / 2).rounded(), width: width, height: height)
    }

    override func draw(_ dirtyRect: NSRect) {
        let tokens = tokens
        tokens.accordionSurface.setFill()
        bounds.fill()
        tokens.accordionBand.setFill()
        bounds.fill(using: .sourceOver)
        if pressed {
            tokens.accordionPressed.setFill()
            bounds.fill(using: .sourceOver)
        } else if hovered {
            tokens.accordionHover.setFill()
            bounds.fill(using: .sourceOver)
        }
        let rule = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? tokens.muted : tokens.rule
        rule.setFill()
        let hair = 1 / (window?.backingScaleFactor ?? 2)
        // The band's edges: a rule at the top of each header but the first, which the one above's closed band
        // shares, and one under a header whose body is open or opening, the last header, and one floating over
        // its body.
        if !isFirst { NSRect(x: 0, y: bounds.maxY - hair, width: bounds.width, height: hair).fill() }
        if isFloating || isLast || openness > 0 { NSRect(x: 0, y: 0, width: bounds.width, height: hair).fill() }
        if item?.canCollapse ?? true { drawChevron(tokens) }
    }

    /// A stroked chevron pointing to the trailing edge when closed, turned down as the section opens.
    private func drawChevron(_ tokens: UnderlingTokens) {
        let box = triangleBox
        let half = box.width / 2
        let path = NSBezierPath()
        // Pointing right, about the box's center; turned clockwise to point down, mirrored for right to left.
        path.move(to: NSPoint(x: -half * 0.35, y: half * 0.7))
        path.line(to: NSPoint(x: half * 0.35, y: 0))
        path.line(to: NSPoint(x: -half * 0.35, y: -half * 0.7))
        var transform = AffineTransform(translationByX: box.midX, byY: box.midY)
        if rightToLeft { transform.scale(x: -1, y: 1) }
        transform.rotate(byDegrees: -90 * openness)
        path.transform(using: transform)
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        (pressed ? tokens.text : tokens.muted).setStroke()
        path.stroke()
    }

    // MARK: The pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let item, let owner = item.owner, let window else { return }
        pressed = true
        var inside = true
        var dragging = false
        var last = event
        let start = owner.convert(event.locationInWindow, from: nil)
        defer { if dragging { NSEvent.stopPeriodicEvents() } }
        while let next = window.nextEvent(matching: [.leftMouseUp, .leftMouseDragged, .keyDown, .periodic]) {
            switch next.type {
            case .keyDown where next.keyCode == 53:
                // Escape puts a lifted section back; before a drag it is a press let go.
                if dragging { owner.endDrag(cancelled: true) }
                pressed = false
                return
            case .keyDown:
                continue
            case .periodic:
                if dragging { owner.autoscrollDrag(with: last) }
                continue
            default:
                break
            }
            if next.type != .leftMouseUp { last = next }
            let point = owner.convert(next.locationInWindow, from: nil)
            if !dragging, owner.allowsReordering, next.type == .leftMouseDragged,
               UnderlingAccordionHeaderView.isDrag(from: start, to: point) {
                dragging = true
                pressed = false
                owner.beginDrag(item, at: start)
                NSEvent.startPeriodicEvents(afterDelay: 0.1, withPeriod: 0.05)
            }
            if dragging {
                if next.type == .leftMouseUp {
                    owner.endDrag(cancelled: false)
                    return
                }
                owner.dragged(to: point)
                continue
            }
            inside = bounds.contains(convert(next.locationInWindow, from: nil))
            pressed = inside
            if next.type == .leftMouseUp { break }
        }
        pressed = false
        if inside { owner.headerClicked(item, option: event.modifierFlags.contains(.option)) }
    }

    /// How far a press has to move, in points, before it lifts the section rather than clicking it.
    static let dragDistance: CGFloat = 4

    /// Whether a press at `start` that has reached `point` has become a drag.
    static func isDrag(from start: NSPoint, to point: NSPoint) -> Bool {
        hypot(point.x - start.x, point.y - start.y) > dragDistance
    }

    // MARK: The keyboard

    override var acceptsFirstResponder: Bool { NSApp.isFullKeyboardAccessEnabled }
    override var canBecomeKeyView: Bool { NSApp.isFullKeyboardAccessEnabled }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { bounds.fill() }

    override func keyDown(with event: NSEvent) {
        guard let item, let owner = item.owner else { return super.keyDown(with: event) }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let moving = flags.contains(.command) && flags.contains(.option)
        switch event.specialKey {
        case .upArrow?, .downArrow?:
            let up = event.specialKey == .upArrow
            if moving {
                if owner.moveByOne(item, up: up) { window?.makeFirstResponder(self) }
            } else if let next = owner.header(from: item, offset: up ? -1 : 1) {
                window?.makeFirstResponder(next)
                next.scrollToVisible(next.bounds)
            }
        case .leftArrow?:
            owner.setOpen(rightToLeft, for: item)
        case .rightArrow?:
            owner.setOpen(!rightToLeft, for: item)
        case .carriageReturn?, .enter?:
            owner.headerClicked(item, option: flags.contains(.option))
        default:
            if event.charactersIgnoringModifiers == " " {
                owner.headerClicked(item, option: flags.contains(.option))
            } else {
                super.keyDown(with: event)
            }
        }
    }

    // MARK: Accessibility

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .disclosureTriangle }
    override func accessibilityLabel() -> String? { item?.title }
    override func accessibilityValue() -> Any? { NSNumber(value: item.map { !$0.isCollapsed } ?? false) }
    override func isAccessibilityExpanded() -> Bool { !(item?.isCollapsed ?? true) }
    override func isAccessibilityEnabled() -> Bool { item?.canCollapse ?? false }

    override func accessibilityPerformPress() -> Bool {
        guard let item, let owner = item.owner, item.canCollapse else { return false }
        owner.headerClicked(item, option: false)
        return true
    }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        guard let item, let owner = item.owner, owner.allowsReordering else { return nil }
        return [
            NSAccessibilityCustomAction(name: "Move Up") { [weak item, weak owner] in
                guard let item, let owner else { return false }
                return owner.moveByOne(item, up: true)
            },
            NSAccessibilityCustomAction(name: "Move Down") { [weak item, weak owner] in
                guard let item, let owner else { return false }
                return owner.moveByOne(item, up: false)
            },
        ]
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let item, let owner = item.owner else { return nil }
        return owner.menu(for: item)
    }
}
