// How a shot's head in the Script shares its bar between its name and its note, and how tall the bar stands. The name
// is held at its text's width, growing as it is typed, between a floor and a share of the bar; the note takes the
// rest. A note that does not fit on one line wraps to two, and the bar grows from one line's height to two lines'
// height to hold it; past two lines it ends in an ellipsis. The view measures the text, and this works out the rest,
// again whenever the Script's width changes.

import CoreGraphics

public enum ScriptHeadFit {
    /// The bar's height with a note of one line.
    public static let oneLine: CGFloat = 30
    /// The least width a name is given, so a short or empty name still takes a click.
    public static let leastName: CGFloat = 80
    /// The share of the bar a name may take at most.
    public static let mostNameShare: CGFloat = 0.4
    /// The room a field keeps past its text, for the caret and the field's own inset.
    public static let fieldSlack: CGFloat = 8
    /// The room above and below two lines of note inside the bar.
    public static let twoLinePadding: CGFloat = 8

    /// The widths a bar of `bar` points gives its name and its note, with `fixed` the summed width of everything
    /// else on it and the spacing between, and `name` the width of the name's text.
    public static func widths(bar: CGFloat, fixed: CGFloat, name: CGFloat) -> (name: CGFloat, note: CGFloat) {
        let most = max(leastName, (bar * mostNameShare).rounded(.down))
        let nameWidth = min(most, max(leastName, (name + fieldSlack).rounded(.up)))
        return (nameWidth, max(0, bar - fixed - nameWidth))
    }

    /// How many lines a note of `text` points' height takes at `line` points a line: one or two, never more.
    public static func lines(noteHeight text: CGFloat, line: CGFloat) -> Int {
        guard line > 0 else { return 1 }
        return text > line * 1.5 ? 2 : 1
    }

    /// The bar's height for a note of `lines` lines of `line` points: one line's height for one, two lines' and
    /// their padding for two, and never less than one line's.
    public static func barHeight(lines: Int, line: CGFloat) -> CGFloat {
        lines < 2 ? oneLine : max(oneLine, (2 * line + twoLinePadding).rounded(.up))
    }
}
