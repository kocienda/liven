// The list a completion offers, in a panel of its own under the caret's line: rows grouped under their sections, each
// with a small looping preview, the name in the entry's face and its one line in the muted tone, the highlighted row
// on the selection color. It never takes focus from the entry; the entry's keys move the highlight and accept, and a
// click on a row accepts it. Previews are asked of the provider once per section, name and size, off the main thread,
// so one name under two sections draws two previews; the highlighted row loops its frames on the panel's timer, from
// its first each time the highlight moves to it, and every other row shows the one frame its provider calls its rest.
import AppKit

/// The frames of each preview, kept by section, name and pixel size, asked for once each: a name under two sections,
/// as a move and a behavior may share one, is two previews.
final class UnderlingPreviewCache {
    private var frames: [String: [CGImage]] = [:]
    private var asked: Set<String> = []
    private let queue = DispatchQueue(label: "underling.completion.previews", qos: .userInitiated)

    private func key(_ item: UnderlingCompletionItem, _ pixels: Int) -> String { "\(item.section)/\(item.name)@\(pixels)" }

    /// The frames for an item at a size, when they are ready; the first call asks for them and gives nil.
    func frames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat,
                provider: UnderlingCompletionProvider, ready: @escaping () -> Void) -> [CGImage]? {
        let k = key(item, Int((side * scale).rounded()))
        if let found = frames[k] { return found }
        guard !asked.contains(k) else { return nil }
        asked.insert(k)
        queue.async { [weak self] in
            let drawn = provider.previewFrames(for: item, side: side, scale: scale)
            DispatchQueue.main.async {
                self?.frames[k] = drawn
                ready()
            }
        }
        return nil
    }
}

/// The rows of the list, drawn in one flipped view.
final class UnderlingCompletionListView: NSView {
    static let rowHeight: CGFloat = 40
    static let headingHeight: CGFloat = 22
    static let preview: CGFloat = 32

    var tokens = UnderlingTokens.standard
    var font: NSFont = UnderlingTokens.standard.entry
    weak var provider: UnderlingCompletionProvider?
    var onAccept: ((Int) -> Void)?
    let cache = UnderlingPreviewCache()
    /// The frame the highlighted row's preview shows now, counted from when the highlight moved to it.
    var tick = 0

    enum Line { case heading(String), row(Int) }
    private(set) var lines: [(line: Line, y: CGFloat, height: CGFloat)] = []
    private(set) var state = UnderlingCompletionState(items: [])

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Lays the rows out for a state: a heading wherever the section changes.
    func show(_ state: UnderlingCompletionState) {
        if state.highlighted != self.state.highlighted || state.items.map(\.name) != self.state.items.map(\.name) { tick = 0 }
        self.state = state
        var lines: [(Line, CGFloat, CGFloat)] = []
        var y: CGFloat = 4
        var section: String?
        for (index, item) in state.items.enumerated() {
            if item.section != section {
                section = item.section
                lines.append((.heading(item.section), y, Self.headingHeight))
                y += Self.headingHeight
            }
            lines.append((.row(index), y, Self.rowHeight))
            y += Self.rowHeight
        }
        self.lines = lines.map { (line: $0.0, y: $0.1, height: $0.2) }
        setFrameSize(NSSize(width: frame.width, height: y + 4))
        needsDisplay = true
    }

    /// Where row `index` stands.
    func rect(ofRow index: Int) -> NSRect? {
        for entry in lines {
            if case .row(let i) = entry.line, i == index {
                return NSRect(x: 0, y: entry.y, width: bounds.width, height: entry.height)
            }
        }
        return nil
    }

    /// A row's words with the letters a query matched set semibold in `color`, the rest as `attributes` set them.
    static func marked(_ text: String, _ marks: [NSRange], _ attributes: [NSAttributedString.Key: Any],
                       color: NSColor) -> NSAttributedString {
        let words = NSMutableAttributedString(string: text, attributes: attributes)
        let font = attributes[.font] as? NSFont ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let bold = NSFont.systemFont(ofSize: font.pointSize, weight: .semibold)
        for mark in marks where NSMaxRange(mark) <= words.length {
            words.addAttributes([.font: bold, .foregroundColor: color], range: mark)
        }
        return words
    }

    override func draw(_ dirtyRect: NSRect) {
        let scale = window?.backingScaleFactor ?? 2
        let muted = NSFont.systemFont(ofSize: max(font.pointSize - 1, 9))
        for entry in lines where NSRect(x: 0, y: entry.y, width: bounds.width, height: entry.height).intersects(dirtyRect) {
            switch entry.line {
            case .heading(let title):
                let heading = NSFont.systemFont(ofSize: max(font.pointSize - 2, 9), weight: .semibold)
                title.uppercased().draw(at: NSPoint(x: 10, y: entry.y + 6),
                                        withAttributes: [.font: heading, .foregroundColor: tokens.muted])
            case .row(let index):
                let item = state.items[index]
                let row = NSRect(x: 4, y: entry.y, width: bounds.width - 8, height: entry.height)
                if index == state.highlighted {
                    NSColor.selectedContentBackgroundColor.setFill()
                    NSBezierPath(roundedRect: row, xRadius: 5, yRadius: 5).fill()
                }
                let picture = NSRect(x: 10, y: entry.y + (entry.height - Self.preview) / 2, width: Self.preview, height: Self.preview)
                drawPreview(item, in: picture, scale: scale, playing: index == state.highlighted)
                let highlighted = index == state.highlighted
                let left = picture.maxX + 10
                let width = bounds.width - left - 10
                let nameAttributes: [NSAttributedString.Key: Any] = [
                    .font: font, .foregroundColor: highlighted ? NSColor.alternateSelectedControlTextColor : tokens.text,
                ]
                let detailStyle = NSMutableParagraphStyle()
                detailStyle.lineBreakMode = .byTruncatingTail
                let detailAttributes: [NSAttributedString.Key: Any] = [
                    .font: muted, .paragraphStyle: detailStyle,
                    .foregroundColor: highlighted ? NSColor.alternateSelectedControlTextColor.withAlphaComponent(0.8) : tokens.muted,
                ]
                let markColor = highlighted ? NSColor.alternateSelectedControlTextColor : tokens.accent
                Self.marked(item.shown, item.marks, nameAttributes, color: markColor)
                    .draw(in: NSRect(x: left, y: entry.y + 3, width: width, height: font.pointSize + 6))
                Self.marked(item.detail, item.detailMarks, detailAttributes, color: markColor)
                    .draw(in: NSRect(x: left, y: entry.y + font.pointSize + 8, width: width, height: muted.pointSize + 6))
            }
        }
    }

    private func drawPreview(_ item: UnderlingCompletionItem, in rect: NSRect, scale: CGFloat, playing: Bool) {
        let well = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
        tokens.codeBackground.setFill()
        well.fill()
        guard let provider, let frames = cache.frames(for: item, side: Self.preview, scale: scale, provider: provider,
                                                      ready: { [weak self] in self?.needsDisplay = true }),
              !frames.isEmpty, let context = NSGraphicsContext.current?.cgContext else { return }
        let rest = min(max(provider.restingFrame(for: item, count: frames.count), 0), frames.count - 1)
        let image = frames[playing ? tick % frames.count : rest]
        context.saveGState()
        well.addClip()
        // The view is flipped; an image is drawn the right way up by flipping it back about its own rect.
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
        context.restoreGState()
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        for entry in lines where point.y >= entry.y && point.y < entry.y + entry.height {
            if case .row(let index) = entry.line { onAccept?(index) }
            return
        }
    }
}

/// The panel the list stands in, a child of the entry's window that never becomes key.
public final class UnderlingCompletionPanel: NSPanel {
    static let width: CGFloat = 360
    /// The list is up to this many rows tall, then scrolls.
    static let visibleRows = 8

    let list = UnderlingCompletionListView()
    private let scroll = NSScrollView()
    private var timer: Timer?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 100),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        hidesOnDeactivate = true
        hasShadow = true
        isOpaque = false
        backgroundColor = .clear
        let effect = NSVisualEffectView()
        effect.material = .menu
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 8
        effect.layer?.masksToBounds = true
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = list
        scroll.autoresizingMask = [.width, .height]
        list.frame = NSRect(x: 0, y: 0, width: Self.width, height: 100)
        list.autoresizingMask = [.width]
        effect.addSubview(scroll)
        contentView = effect
        scroll.frame = effect.bounds
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }

    /// Shows a state under `line`, a rect in screen coordinates, as a child of `parent`; above it when there is no
    /// room below.
    func show(_ state: UnderlingCompletionState, under line: NSRect, in parent: NSWindow, x: CGFloat) {
        list.show(state)
        let content = list.frame.height
        let cap = CGFloat(Self.visibleRows) * UnderlingCompletionListView.rowHeight + UnderlingCompletionListView.headingHeight + 8
        let height = min(content, cap)
        let screen = parent.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .infinite
        var origin = NSPoint(x: min(x, screen.maxX - Self.width), y: line.minY - 4 - height)
        if origin.y < screen.minY { origin.y = line.maxY + 4 }
        setFrame(NSRect(origin: origin, size: NSSize(width: Self.width, height: height)), display: true)
        list.setFrameSize(NSSize(width: scroll.contentSize.width, height: content))
        if let rect = list.rect(ofRow: state.highlighted) { list.scrollToVisible(rect) }
        if parent.childWindows?.contains(self) != true { parent.addChildWindow(self, ordered: .above) }
        orderFront(nil)
        startTimer()
    }

    /// Takes the panel down and stops its timer.
    func close(from parent: NSWindow?) {
        timer?.invalidate()
        timer = nil
        parent?.removeChildWindow(self)
        orderOut(nil)
    }

    /// One 24 fps timer advances the highlighted row's preview, the one row it redraws.
    private func startTimer() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 24, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.list.tick += 1
            if let row = self.list.rect(ofRow: self.list.state.highlighted) { self.list.setNeedsDisplay(row) }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
