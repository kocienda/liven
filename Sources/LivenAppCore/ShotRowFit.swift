// How tall a shot's row in the Shots tab stands. The row is three parts: its number, name and length on the first
// line; its kind, the fields its kind alone has and its stage on the second; and its note under them, on one line or
// two, past two ending in an ellipsis. The row's height follows the note, so a short note keeps a short row. The view
// measures the note's text at the width it is given, and this works out the rest, again whenever the panel's width
// changes or a note is edited. The name and the note each stand in their field's box (`FieldBox`), which the row's
// height counts; the room above and under the row is less by the box's own, so the text stands where it would bare.

import CoreGraphics

public enum ShotRowFit {
    /// The room above the first line's field box.
    public static let top: CGFloat = 6 - FieldBox.vertical
    /// The first line's height: the name's field, its box's top inset included.
    public static let nameLine: CGFloat = 20 + FieldBox.vertical
    /// The second line's height: the kind's popup and the fields beside it.
    public static let kindLine: CGFloat = 24
    /// The room between the lines, and between the second line and the note.
    public static let gap: CGFloat = 3
    /// The room under the note's field box.
    public static let bottom: CGFloat = 8 - FieldBox.vertical

    /// The width a note's text wraps at in its field `room` points wide: less the field's box and the cell's own margin.
    public static func noteWrap(room: CGFloat) -> CGFloat {
        max(0, room - 4 - FieldBox.width)
    }

    /// How many lines a note of `text` points' height takes at `line` points a line: one or two, never more. An empty
    /// note takes one, the line its placeholder stands on.
    public static func lines(noteHeight text: CGFloat, line: CGFloat) -> Int {
        guard line > 0 else { return 1 }
        return text > line * 1.5 ? 2 : 1
    }

    /// The row's height with a note of `lines` lines of `line` points in its field's box.
    public static func height(lines: Int, line: CGFloat) -> CGFloat {
        let notes = CGFloat(min(2, max(1, lines)))
        return (top + nameLine + gap + kindLine + gap + notes * line + FieldBox.height + bottom).rounded(.up)
    }
}
