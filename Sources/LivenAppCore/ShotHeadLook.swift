// How a shot's head in the Script looks, from where it stands: the section it draws behind its shot, tinted whole in
// the accent while the shot is selected, its bar tinted while the playhead is in the shot's added time, a broken shot's
// in the caution tone, and the quiet outline inside the bar while the head itself holds the keys. A field of the head
// that holds the keys draws its own box (`FieldBox`), so the outline never shows beside it.
//
// The look is read when the Script draws, after a gesture has settled both the selection and the keys, so a click
// that selects a shot and gives one of its fields the keys draws the tint and the box together, once.

import CoreGraphics

public struct ShotHeadLook: Equatable {
    /// The color a part of the section is drawn in.
    public enum Tone: Equatable {
        case accent, caution, label
    }

    /// A part's tone and opacity.
    public struct Paint: Equatable {
        public let tone: Tone
        public let alpha: CGFloat
        public init(_ tone: Tone, _ alpha: CGFloat) {
            self.tone = tone
            self.alpha = alpha
        }
    }

    /// The tint under the shot's text, nil for none.
    public let ground: Paint?
    /// The bar the head's fields stand on.
    public let bar: Paint
    /// The quiet outline inside the bar, nil for none.
    public let edge: Paint?

    /// Where the head stands: the shot selected, the playhead in its added time, its words gone, and who holds the
    /// keys.
    public struct State: Equatable {
        public var selected: Bool
        public var current: Bool
        public var broken: Bool
        public var keys: Keys
        public init(selected: Bool = false, current: Bool = false, broken: Bool = false, keys: Keys = .elsewhere) {
            self.selected = selected
            self.current = current
            self.broken = broken
            self.keys = keys
        }
    }

    /// Who holds the keys, as the head sees it.
    public enum Keys: Equatable {
        /// The head itself, as after a click on it or Return or Escape in one of its fields.
        case head
        /// One of the head's fields, which is being typed in.
        case field
        /// Anything else: the Script's text, another head, another part of the window.
        case elsewhere
    }

    public init(_ state: State) {
        ground = state.selected ? Paint(.accent, 0.10) : state.broken ? Paint(.caution, 0.06) : nil
        bar = state.selected ? Paint(.accent, 0.24)
            : state.current ? Paint(.accent, 0.16)
            : state.broken ? Paint(.caution, 0.14) : Paint(.label, 0.07)
        edge = state.keys == .head ? Paint(.accent, 0.4) : nil
    }
}
