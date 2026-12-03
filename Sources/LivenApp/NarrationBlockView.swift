// A script's or a take's block in the transcript: the scene's narration as it stands now, read again whenever the
// scene is. A line naming the take and its length, or saying the times are estimated; Play and the take's waveform
// where there is a take; and the words as chips the user corrects in place, and selects with the window's words.
// A long narration starts folded to its first words, with a button that shows them all; unfolded, the words scroll
// in an area of a fixed height, so the transcript never holds a whole take's words down its length.
import AppKit
import LivenAppCore
import Underling

final class NarrationBlockView: NSView {
    /// The tallest the words of a long narration stand, unfolded; past it they scroll.
    static let wordsHeight: CGFloat = 320

    let header = NSTextField(labelWithString: "")
    let take: UnderlingTakeView
    let chips: UnderlingWordChipsView
    /// A correction made in the chips; answers whether it was kept.
    var onEdit: ((NarrationEdit) -> Bool)?
    /// A word clicked into, and a word a drag or a Shift-click reached, by place.
    var onPick: ((Int) -> Void)?
    var onReach: ((Int) -> Void)?

    private let scroll = WordsScrollView()
    private let fold = NSButton(title: "", target: nil, action: nil)
    private var cap: NSLayoutConstraint!
    private var block: NarrationBlock?
    /// Whether a long narration shows its first words alone. Kept by the view, for as long as it is on show.
    private(set) var folded = true

    init(tokens: UnderlingTokens) {
        take = UnderlingTakeView(tokens: tokens)
        chips = UnderlingWordChipsView(tokens: tokens)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        header.font = .systemFont(ofSize: tokens.stampSize)
        header.textColor = tokens.muted
        header.lineBreakMode = .byTruncatingMiddle
        header.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        chips.onEdit = { [weak self] edit in self?.onEdit?(edit) ?? false }
        chips.onPick = { [weak self] i in self?.onPick?(i) }
        chips.onReach = { [weak self] i in self?.onReach?(i) }
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.verticalScrollElasticity = .none
        scroll.documentView = chips
        fold.bezelStyle = .inline
        fold.controlSize = .small
        fold.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        fold.target = self
        fold.action = #selector(toggleFold(_:))
        fold.isHidden = true
        let stack = NSStackView(views: [header, take, scroll, fold])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        // The words' area is as tall as the words, up to the cap an unfolded long narration puts on it.
        let follow = scroll.heightAnchor.constraint(equalTo: chips.heightAnchor)
        follow.priority = NSLayoutConstraint.Priority(NSLayoutConstraint.Priority.defaultHigh.rawValue - 1)
        cap = scroll.heightAnchor.constraint(lessThanOrEqualToConstant: Self.wordsHeight)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            take.widthAnchor.constraint(equalTo: stack.widthAnchor),
            scroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
            chips.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            chips.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            chips.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            follow,
            header.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The narration as it stands now; nothing where the scene has none to show.
    func show(_ block: NarrationBlock?) {
        self.block = block
        header.stringValue = block?.header ?? "No words yet"
        take.show(block?.take)
        take.isHidden = block?.take == nil
        let long = block?.long ?? false
        let shown = block?.chips(folded: folded) ?? []
        chips.show(shown)
        scroll.isHidden = shown.isEmpty
        fold.isHidden = !long
        fold.title = block?.foldTitle(folded: folded) ?? ""
        cap.isActive = long && !folded
    }

    @objc private func toggleFold(_ sender: Any?) {
        folded.toggle()
        show(block)
        if folded { scroll.contentView.scroll(to: .zero) }
    }
}

/// The words' scroll area inside the transcript: the wheel scrolls the words while they have further to go that way,
/// and the transcript otherwise, so the pointer resting on a block never stops the transcript.
private final class WordsScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) {
        guard let words = documentView else { return super.scrollWheel(with: event) }
        let visible = contentView.bounds
        let dy = event.scrollingDeltaY
        let fits = words.frame.height <= visible.height + 0.5
        let atTop = visible.minY <= 0.5, atBottom = visible.maxY >= words.frame.height - 0.5
        if fits || abs(event.scrollingDeltaX) > abs(dy) || (dy > 0 && atTop) || (dy < 0 && atBottom) {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
