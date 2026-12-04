// What can be changed while a state is chosen. A state holds where a thing is and how it is painted (`at`, `size`,
// `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke`, `stroke_width`, a path's `d`), so only the inspector's
// fields of those keys stay live; every other field is shown and disabled under one line saying so. And a state does
// not add or remove things, nor change their order, so Insert, Delete, Duplicate, Arrange's order and the commands
// that add a thing (a paste, a drop, a conversion, Save Selection as Cast Member) are disabled while one is chosen.

import Foundation

public enum StateFields {
    /// The keys a state may give a thing, a shape's or a group's.
    public static let keys: Set<String> = Set(StateEditing.shapeKeys + StateEditing.groupKeys)

    /// The line over the inspector's panes while a state is chosen.
    public static let note = "In a state only where a thing is and how it is painted can change: its text, its radius and everything else are changed at Rest."

    /// Whether the inspector's field of `key` can be changed in a state.
    public static func allows(key: String) -> Bool { keys.contains(key) }

    /// The keys of a kind's own fields (`ShapeFields.of`) that can be changed in a state, in the fields' order.
    public static func live(of kind: String) -> [String] { ShapeFields.of(kind).map(\.key).filter(allows(key:)) }

    /// The parts of the inspector that are not one kind's own fields.
    public enum Section: CaseIterable {
        case name, position, size, rotate, skew, pivot, opacity, shadow, clip, trace, font, clock, frame, params, face, acts, note
    }

    /// Whether a section can be changed in a state: those that write `at`, `size`, `scale`, `tilt`, `skew` or `opacity`.
    public static func allows(_ section: Section) -> Bool {
        switch section {
        case .position, .size, .rotate, .skew, .opacity: return true
        case .name, .pivot, .shadow, .clip, .trace, .font, .clock, .frame, .params, .face, .acts, .note: return false
        }
    }

    /// The commands that add, remove or reorder things.
    public enum Command: CaseIterable {
        case insert, delete, duplicate, order, paste, drop, convert, saveAsCastMember

        var verb: String {
            switch self {
            case .insert, .drop, .paste: return "add a thing"
            case .delete: return "delete a thing"
            case .duplicate: return "duplicate a thing"
            case .order: return "change the draw order"
            case .convert: return "convert a thing"
            case .saveAsCastMember: return "save a cast member from the selection"
            }
        }
    }

    /// Why `command` is refused in `state`, or nil at Rest.
    public static func refusal(_ command: Command, in state: String?) -> String? {
        guard let state else { return nil }
        return "A state does not add, remove or reorder things: choose Rest to \(command.verb) (the Stage shows \u{201C}\(state)\u{201D})."
    }

    /// Whether `command` can be given in `state`.
    public static func allows(_ command: Command, in state: String?) -> Bool { refusal(command, in: state) == nil }
}
