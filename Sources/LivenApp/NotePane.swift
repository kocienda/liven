// The inspector's Note pane, under the others for a shape, a group or a prop's use: the comment lines above the
// thing's table in the file, in a field four lines tall that grows to eight. Leaving the field, or ⌘Return, saves
// what it holds as one edit; emptied, the note is taken away. Return starts a new line, as in any note.

import AppKit
import LivenAppCore
import LivenKit

@MainActor enum NotePane {
    /// The pane for the lone thing selected.
    static func make(_ ctx: Inspecting) -> NSView {
        let field = NoteField(get: { [weak ctx] in
            guard let ctx, let one = ctx.one, let file = ctx.file else { return "" }
            return Noting.text(of: one, in: file)
        }, target: { [weak ctx] in ctx?.one }, set: { [weak ctx] text, address in
            ctx?.edit(Noting.edit(text, of: address))
        })
        return PaneStack("Note", [field])
    }
}

/// A text view that hands ⌘Return to its field, where a plain Return is a new line.
final class NoteText: NSTextView {
    var onCommit: () -> Void = {}

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if window?.firstResponder === self, flags == .command, event.keyCode == 36 || event.keyCode == 76 {
            onCommit()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// Several lines of text in a bordered field, four lines tall and growing with its text to eight, after which it
/// scrolls. It writes what it holds when it is left and on ⌘Return, to the thing that was selected when the typing
/// began, and only when that is not what it last showed.
final class NoteField: NSView, NSTextViewDelegate, Refreshing, Enabling {
    private let scroll = NSScrollView()
    private let text: NoteText
    private let get: () -> String
    private let target: () -> SceneFile.Address?
    private let set: (String, SceneFile.Address) -> Void
    private var height: NSLayoutConstraint!
    /// The text the field last showed, which tells a change made elsewhere from one being typed.
    private var shown: String?
    /// The thing whose note is being typed.
    private var typingFor: SceneFile.Address?

    private static let font = NSFont.systemFont(ofSize: 12)
    private static let inset: CGFloat = 4
    private static var line: CGFloat { ceil(NSLayoutManager().defaultLineHeight(for: font)) }

    init(get: @escaping () -> String, target: @escaping () -> SceneFile.Address?, set: @escaping (String, SceneFile.Address) -> Void) {
        self.get = get
        self.target = target
        self.set = set
        text = NoteText(frame: NSRect(x: 0, y: 0, width: 0, height: 4 * Self.line))
        super.init(frame: .zero)

        text.font = Self.font
        text.isRichText = false
        text.allowsUndo = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticTextReplacementEnabled = false
        text.textContainerInset = NSSize(width: 0, height: Self.inset)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.textContainer?.widthTracksTextView = true
        text.delegate = self
        text.onCommit = { [weak self] in self?.commit() }
        text.setAccessibilityLabel("Note")

        scroll.documentView = text
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.drawsBackground = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)
        height = heightAnchor.constraint(equalToConstant: 4 * Self.line + 2 * Self.inset + 2)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            height,
        ])
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The text is as wide as the field shows, so its lines wrap at the field's edge.
    override func layout() {
        super.layout()
        let wide = scroll.contentSize.width
        guard wide > 0, text.frame.width != wide else { return }
        text.setFrameSize(NSSize(width: wide, height: text.frame.height))
        fit()
    }

    var isEnabled = true {
        didSet {
            text.isEditable = isEnabled
            text.textColor = isEnabled ? .textColor : .disabledControlTextColor
        }
    }

    func refresh() {
        let v = get()
        // A note being typed keeps its text, unless the file's changed from elsewhere.
        guard v != shown else { return }
        shown = v
        text.string = v
        fit()
    }

    /// The field as tall as its text, between four lines and eight.
    private func fit() {
        guard let manager = text.layoutManager, let container = text.textContainer else { return }
        manager.ensureLayout(for: container)
        let lines = max(4, min(8, ceil(manager.usedRect(for: container).height / Self.line)))
        let tall = lines * Self.line + 2 * Self.inset + 2
        if height.constant != tall { height.constant = tall }
    }

    private func commit() {
        let typed = Noting.tidy(text.string)
        guard let address = typingFor ?? target(), typed != shown else { return }
        shown = typed
        set(typed, address)
    }

    func textDidBeginEditing(_ notification: Notification) { typingFor = target() }

    func textDidChange(_ notification: Notification) {
        if typingFor == nil { typingFor = target() }
        fit()
    }

    func textDidEndEditing(_ notification: Notification) {
        commit()
        typingFor = nil
    }

    /// Tab leaves the field, as it leaves every other in the pane; a note has no use for a tab. Where there is no
    /// other field to go to, the note is left all the same, which saves it.
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertTab(_:)): window?.selectNextKeyView(nil)
        case #selector(NSResponder.insertBacktab(_:)): window?.selectPreviousKeyView(nil)
        default: return false
        }
        if window?.firstResponder === text { window?.makeFirstResponder(nil) }
        return true
    }
}
