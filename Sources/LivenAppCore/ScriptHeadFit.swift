// How a shot's head in the Script lays out its bar, as a row of the Shots tab does: the times, number, kind, name,
// the kind's own fields and the length on its first line, and the note under them the bar's whole width, on one line
// or two, past two ending in an ellipsis. The name is held at its text's width, growing as it is typed, from a floor
// up to all the room the first line has left. The bar stands as tall as its note needs. The view measures the text,
// and this works out the rest, again whenever the Script's width changes.

import CoreGraphics

public enum ScriptHeadFit {
    /// The first line's height: the times, number, kind, name, the kind's fields and the length.
    public static let oneLine: CGFloat = 30
    /// The least width a name is given, so a short or empty name still takes a click.
    public static let leastName: CGFloat = 80
    /// The room a field keeps past its text, for the caret and the field's own inset.
    public static let fieldSlack: CGFloat = 8
    /// The room under the note, inside the bar.
    public static let noteFoot: CGFloat = 8

    /// The width the first line gives the name, with `room` the width it has left once everything else on it and the
    /// spacing between are placed, and `name` the width of the name's text, which its field's box stands around. A name
    /// longer than the room is cut to it; a room narrower than the floor still gives the floor.
    public static func nameWidth(room: CGFloat, name: CGFloat) -> CGFloat {
        let wanted = max(leastName, (name + fieldSlack + FieldBox.width).rounded(.up))
        return max(leastName, min(wanted, room.rounded(.down)))
    }

    /// The width the note's text wraps at in a bar `width` wide: the bar's width less its field's box and the cell's
    /// own margin.
    public static func noteWrap(width: CGFloat) -> CGFloat {
        max(1, width - 4 - FieldBox.width)
    }

    /// The note field's height for `lines` lines of `line` points: its text and the box around it.
    public static func noteHeight(lines: Int, line: CGFloat) -> CGFloat {
        let notes = CGFloat(min(2, max(1, lines)))
        return (notes * line).rounded(.up) + 2 + FieldBox.height
    }

    /// How many lines a note of `text` points' height takes at `line` points a line: one or two, never more. An empty
    /// note takes one, the line its placeholder stands on.
    public static func lines(noteHeight text: CGFloat, line: CGFloat) -> Int {
        guard line > 0 else { return 1 }
        return text > line * 1.5 ? 2 : 1
    }

    /// The bar's height for a note of `lines` lines of `line` points: the first line, the note's lines in their field's
    /// box and the room under them.
    public static func barHeight(lines: Int, line: CGFloat) -> CGFloat {
        let notes = CGFloat(min(2, max(1, lines)))
        return (oneLine + notes * line + FieldBox.height + noteFoot).rounded(.up)
    }
}
