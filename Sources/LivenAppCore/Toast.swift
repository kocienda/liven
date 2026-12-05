// The toasts a document window shows in the top trailing corner of its editor area, without a window: the six kinds
// of message, how each is drawn and how long it stays, and the stack that holds them, newest first.

import Foundation

/// One message for a window's stack of toasts. Its sender names its kind; the card turns the kind into its icon, the
/// icon's color, its face and how long it stays, so no sender picks a color.
public struct Toast: Equatable {
    /// What a message is. Only a failure's icon is red, so red keeps meaning that something broke.
    public enum Kind: CaseIterable, Equatable {
        /// Something broke: the scene does not read, or an edit was not saved.
        case failure
        /// Work under way, as the physics bake is.
        case progress
        /// A fact that is not a fault: a missing style, missing beats, "already the same".
        case note
        /// What was asked is not allowed here.
        case refusal
        /// How to work the mode you are in, as the pen's instructions are.
        case guide
        /// An action worked.
        case done
    }

    /// The system color a card's icon is drawn in, at full strength. The card itself is neutral.
    public enum Tint: Equatable {
        case red, gray, amber, accent, green
    }

    /// How long a card stays.
    public enum Lifetime: Equatable {
        /// An event: the card goes after this many seconds of a clock that stops while it is held.
        case timed(seconds: Double)
        /// A condition: the card stays while the condition holds and goes when its sender withdraws it.
        case whileItHolds
    }

    /// What a message stands for, so a later message with the same key replaces its card in place rather than
    /// adding another.
    public enum Key: String, CaseIterable, Equatable {
        /// The scene's failure to read.
        case scene
        /// The physics bake's progress.
        case bake
        /// A read of the movie under way past a moment, over the picture it had.
        case reading
        /// The pen's instructions.
        case guide
        /// The note that a scene's style was found nowhere.
        case style
        /// The beats a cast member names that nothing supplies.
        case beats
        /// A drag's refusal, withdrawn when the drag moves somewhere it may land.
        case drag
        /// The document's last change, refused or not saved, withdrawn once a change saves or the file reads again.
        case edit
    }

    public var kind: Kind
    public var text: String
    public var key: Key?
    /// A done that left something behind ("…without: …"): its icon amber with a warning in place of the check.
    public var partial: Bool

    public init(_ kind: Kind, _ text: String, key: Key? = nil, partial: Bool = false) {
        self.kind = kind
        self.text = text
        self.key = key
        self.partial = kind == .done && partial
    }

    public static func failure(_ text: String, key: Key? = nil) -> Toast { Toast(.failure, text, key: key) }
    public static func progress(_ text: String, key: Key? = nil) -> Toast { Toast(.progress, text, key: key) }
    public static func note(_ text: String, key: Key? = nil) -> Toast { Toast(.note, text, key: key) }
    public static func refusal(_ text: String, key: Key? = nil) -> Toast { Toast(.refusal, text, key: key) }
    public static func guide(_ text: String, key: Key? = nil) -> Toast { Toast(.guide, text, key: key) }
    public static func done(_ text: String, key: Key? = nil, partial: Bool = false) -> Toast {
        Toast(.done, text, key: key, partial: partial)
    }

    /// The color the icon is drawn in.
    public var tint: Tint {
        switch kind {
        case .failure: return .red
        case .progress, .note: return .gray
        case .refusal: return .amber
        case .guide: return .accent
        case .done: return partial ? .amber : .green
        }
    }

    /// The SF Symbol drawn at the card's start; nil for progress, which turns a spinner instead.
    public var symbol: String? {
        switch kind {
        case .failure: return "xmark.octagon.fill"
        case .progress: return nil
        case .note: return "info.circle.fill"
        case .refusal: return "hand.raised.fill"
        case .guide: return "pencil.tip"
        case .done: return partial ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        }
    }

    /// Whether the text is set in a fixed-width face: a failure's alone, since it quotes the engine and the file.
    public var monospaced: Bool { kind == .failure }

    /// How many lines the text wraps to before it is cut: none for a failure, which wraps whole, three for the rest.
    public var lineLimit: Int? { kind == .failure ? nil : 3 }

    /// How long a done stays.
    public static let doneSeconds = 4.0
    /// How long a refusal stays.
    public static let refusalSeconds = 6.0

    /// How long the card stays: an event is timed, a condition stays while it holds.
    public var lifetime: Lifetime {
        switch kind {
        case .done: return .timed(seconds: Self.doneSeconds)
        case .refusal: return .timed(seconds: Self.refusalSeconds)
        case .failure, .progress, .note, .guide: return .whileItHolds
        }
    }

    /// Whether the message is a condition, which stays while it holds, rather than an event, which is timed.
    public var isCondition: Bool { lifetime == .whileItHolds }

    /// The seconds an event stays; nil for a condition.
    public var seconds: Double? {
        if case let .timed(seconds) = lifetime { return seconds }
        return nil
    }
}

/// A window's stack of toasts, newest first, with every rule of what stands and what goes: a post adds a card, a
/// keyed post replaces its card in place, a refusal that repeats one standing restarts its clock, a close takes a
/// card off, a condition closed by hand stays closed until its text changes, an event's clock runs only while
/// neither the window is in the background nor the pointer is over its card, and at most four cards stand, a fifth
/// pushing out the oldest timed one and then the oldest unkeyed condition, never a keyed one. An unkeyed message the
/// same as one standing adds no second card: an event restarts its clock and a condition changes nothing.
public struct ToastStack: Equatable {
    /// One card standing: its message, the id the view knows it by and, for an event, the seconds it has left.
    public struct Card: Equatable {
        public var id: Int
        public var toast: Toast
        public var remaining: Double?
    }

    /// What a post did, so the view knows whether to draw and announce a card.
    public enum Posted: Equatable {
        /// A new card stands on top with this id.
        case added(Int)
        /// The card with this id now says the message, in place.
        case replaced(Int)
        /// The card with this id already said it; an event's clock was restarted.
        case restarted(Int)
        /// The same message already stands, and nothing changed.
        case unchanged(Int)
        /// A condition closed by hand with the same text: nothing is shown.
        case suppressed
    }

    /// The most cards that stand at once, unless more conditions than that hold.
    public static let cap = 4

    /// The cards standing, newest first.
    public private(set) var cards: [Card] = []
    /// Whether the window is the key window; the clocks stop while it is not.
    public var windowIsKey = true
    /// The card the pointer is over, whose clock stops.
    public var hovered: Int?

    /// The text each key's condition had when it was closed by hand.
    private var closed: [Toast.Key: String] = [:]
    private var nextID = 1

    public init() {}

    /// The toasts standing, newest first.
    public var toasts: [Toast] { cards.map(\.toast) }

    /// Shows a message. A message whose key a card holds replaces that card in place; an unkeyed message the same as
    /// one standing restarts that card's clock, or for a condition changes nothing; a condition closed by hand stays
    /// closed until its text changes.
    @discardableResult
    public mutating func post(_ toast: Toast) -> Posted {
        if let key = toast.key {
            if toast.isCondition, closed[key] == toast.text {
                if let index = cards.firstIndex(where: { $0.toast.key == key }) { cards.remove(at: index) }
                return .suppressed
            }
            closed[key] = nil
            if let index = cards.firstIndex(where: { $0.toast.key == key }) {
                let id = cards[index].id
                if cards[index].toast == toast {
                    guard toast.seconds != nil else { return .unchanged(id) }
                    cards[index].remaining = toast.seconds
                    return .restarted(id)
                }
                cards[index].toast = toast
                cards[index].remaining = toast.seconds
                return .replaced(id)
            }
        } else if let index = cards.firstIndex(where: { $0.toast == toast }) {
            // An unkeyed message sent again, as a paste's note or an action's failure can be, is one card.
            guard toast.seconds != nil else { return .unchanged(cards[index].id) }
            cards[index].remaining = toast.seconds
            return .restarted(cards[index].id)
        }
        let id = nextID
        nextID += 1
        cards.insert(Card(id: id, toast: toast, remaining: toast.seconds), at: 0)
        trim(keeping: id)
        return .added(id)
    }

    /// Takes off the card a key holds, as a condition's sender does when the condition ends or a drag's refusal no
    /// longer applies. A condition closed by hand under that key may show again once it holds again.
    public mutating func withdraw(_ key: Toast.Key) {
        cards.removeAll { $0.toast.key == key }
        closed[key] = nil
    }

    /// Takes off a card by hand. A condition closed this way stays closed until its text changes.
    public mutating func close(_ id: Int) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        let card = cards.remove(at: index)
        if card.toast.isCondition, let key = card.toast.key { closed[key] = card.toast.text }
        if hovered == id { hovered = nil }
    }

    /// Whether a card's clock is stopped: the window is in the background, or the pointer is over the card.
    public func isHeld(_ id: Int) -> Bool { !windowIsKey || hovered == id }

    /// Runs the events' clocks by this many seconds, stopping any held, and takes off every event whose time is up.
    /// Returns the ids taken off.
    @discardableResult
    public mutating func advance(by seconds: Double) -> [Int] {
        var expired: [Int] = []
        for index in cards.indices {
            guard let remaining = cards[index].remaining, !isHeld(cards[index].id) else { continue }
            let left = remaining - seconds
            cards[index].remaining = left
            if left <= 0 { expired.append(cards[index].id) }
        }
        cards.removeAll { expired.contains($0.id) }
        if let hovered, expired.contains(hovered) { self.hovered = nil }
        return expired
    }

    /// The seconds until the next event's time is up, while its clock runs; nil when no clock is running.
    public var nextExpiry: Double? {
        cards.compactMap { card in isHeld(card.id) ? nil : card.remaining }.min()
    }

    /// Pushes out the oldest cards past the cap: timed ones first, then unkeyed conditions, which no sender can
    /// withdraw, never a keyed condition and never the card just posted.
    private mutating func trim(keeping id: Int) {
        while cards.count > Self.cap,
              let index = cards.lastIndex(where: { $0.toast.seconds != nil && $0.id != id })
                ?? cards.lastIndex(where: { $0.toast.key == nil && $0.id != id }) {
            cards.remove(at: index)
        }
    }
}
