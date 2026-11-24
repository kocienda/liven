// A script's or a take's block in the transcript: the scene's narration as it stands now, read again whenever the
// scene is. A line naming the take and its length, or saying the times are estimated; Play and the take's waveform
// where there is a take; and the words as chips the user corrects in place, and selects with the window's words.
import AppKit
import LivenAppCore
import Underling

final class NarrationBlockView: NSView {
    let header = NSTextField(labelWithString: "")
    let take: UnderlingTakeView
    let chips: UnderlingWordChipsView
    /// A correction made in the chips; answers whether it was kept.
    var onEdit: ((NarrationEdit) -> Bool)?
    /// A word clicked into, and a word a drag or a Shift-click reached, by place.
    var onPick: ((Int) -> Void)?
    var onReach: ((Int) -> Void)?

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
        let stack = NSStackView(views: [header, take, chips])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            take.widthAnchor.constraint(equalTo: stack.widthAnchor),
            chips.widthAnchor.constraint(equalTo: stack.widthAnchor),
            header.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The narration as it stands now; nothing where the scene has none to show.
    func show(_ block: NarrationBlock?) {
        header.stringValue = block?.header ?? "No words yet"
        take.show(block?.take)
        take.isHidden = block?.take == nil
        chips.show(block?.chips ?? [])
        chips.isHidden = block?.chips.isEmpty ?? true
    }
}
