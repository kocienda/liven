// What drives the completion list from a text view: the list as it stands, the token it would replace, the panel it is
// shown in under that token's line, the keys it takes while it shows, and the token Escape closed it on. The prompt
// entry and the script view both complete through it, each finding its own token and accepting in its own way.
import AppKit

final class UnderlingCompletionDriver {
    /// The text view the list stands under.
    weak var view: NSTextView?
    /// The type and color the list is drawn in.
    var tokens: () -> UnderlingTokens
    /// An item accepted, with the token it replaces, the provider that offered it, if one did, and whether it was
    /// accepted with Tab, which may go into what the item holds.
    var accept: (UnderlingCompletionItem, NSRange, UnderlingCompletionProvider?, Bool) -> Void

    private lazy var panel = UnderlingCompletionPanel()
    private(set) var state: UnderlingCompletionState?
    private(set) var range: NSRange?
    /// The provider whose list is open, while one is; nil for a list a host gives with no provider.
    private(set) weak var provider: UnderlingCompletionProvider?
    /// The token whose list Escape closed: it stays closed until the caret leaves that token.
    private var dismissedAt: Int?

    init(view: NSTextView, tokens: @escaping () -> UnderlingTokens,
         accept: @escaping (UnderlingCompletionItem, NSRange, UnderlingCompletionProvider?, Bool) -> Void) {
        self.view = view
        self.tokens = tokens
        self.accept = accept
    }

    /// Whether the list is showing.
    var isShowing: Bool { state != nil && panel.isVisible }

    /// Opens, updates or closes the list for the token at the caret: nil where there is none, else its range, the
    /// items it offers in the order shown, and the provider that offers them.
    func update(_ found: (range: NSRange, items: [UnderlingCompletionItem], provider: UnderlingCompletionProvider?)?) {
        guard let found, let window = view?.window else {
            dismissedAt = nil
            close()
            return
        }
        if let dismissedAt {
            if dismissedAt == found.range.location { return }
            self.dismissedAt = nil
        }
        guard !found.items.isEmpty else {
            close()
            return
        }
        var next = UnderlingCompletionState(items: found.items)
        // The highlight stays on its item while the list it stands in is the same.
        if let old = state, provider === found.provider, old.items == found.items { next.highlighted = old.highlighted }
        provider = found.provider
        state = next
        range = found.range
        show(in: window)
    }

    /// The keys the list takes while it is open: Up and Down move the highlight, Return and Tab accept, Escape closes
    /// it. Any other key, or any key while it is closed, is the text view's.
    func handles(_ event: NSEvent) -> Bool {
        guard state != nil, panel.isVisible else { return false }
        switch event.keyCode {
        case 125: move(by: 1)
        case 126: move(by: -1)
        case 36, 76: choose(state?.highlighted ?? 0, descending: false)
        case 48: choose(state?.highlighted ?? 0, descending: true)
        case 53:
            dismissedAt = range?.location
            close()
        default: return false
        }
        return true
    }

    /// Takes the list down.
    func close() {
        state = nil
        range = nil
        provider = nil
        if panel.isVisible || panel.parent != nil { panel.close(from: view?.window) }
    }

    private func show(in window: NSWindow) {
        guard let view, let state, let range else { return }
        let tokens = tokens()
        let list = panel.list
        list.tokens = tokens
        list.font = view.font ?? tokens.entry
        list.provider = provider
        list.onAccept = { [weak self] index in self?.choose(index, descending: false) }
        let line = view.firstRect(forCharacterRange: range, actualRange: nil)
        panel.show(state, under: line, in: window, x: line.minX - 10 - UnderlingCompletionListView.preview - 10)
    }

    private func move(by step: Int) {
        guard var next = state, let window = view?.window else { return }
        next.move(by: step)
        state = next
        show(in: window)
    }

    private func choose(_ index: Int, descending: Bool) {
        guard let state, state.items.indices.contains(index), let range else { return }
        let item = state.items[index]
        let provider = provider
        close()
        accept(item, range, provider, descending)
    }
}
