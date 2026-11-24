// New Prop…: a member of the cast begun from a name. It writes a short starter prop in the Carved manner into a
// part's `props/` and nothing else; the window opens it as a document, as Edit Prop does, and the drawing is
// made there, by hand or through the prop's own assistant. The starter is written as the built-in members are, so
// what the user and the assistant draw over is already the shape a finished member takes.

import Foundation
import LivenKit

/// New Prop…'s logic that needs no window: where the file goes, the name's check and the starter's text.
public enum NewProp {
    public typealias Refusal = PropSaving.Refusal

    /// The `props/` New Prop… writes into from the File menu: the scene's own where it has a file, and otherwise
    /// Shared's. Nil, which disables the item, where there is neither a saved scene nor a library.
    public static func folder(scene: URL?, library: Library?) -> URL? {
        if let scene { return Library.propsFolder(of: scene) }
        return library?.folder(.props)
    }

    /// The file a new prop named `typed` is written to in `props`, or the reason there is none: a name that is no
    /// file's name, or one a prop there already has.
    public static func file(named typed: String, in props: URL) throws -> URL {
        let name = try PropSaving.name(typed)
        let file = props.appendingPathComponent(name).appendingPathExtension("toml")
        if FileManager.default.fileExists(atPath: file.path) {
            throw Refusal(message: "There is a prop named `\(name)` there already. Choose another name, or open that one with Edit Prop.")
        }
        return file
    }

    /// Writes the starter named `typed` into `props`, making the folder where it is not there, and gives its file.
    @discardableResult
    public static func write(named typed: String, in props: URL) throws -> URL {
        let file = try file(named: typed, in: props)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try Data(starter(named: file.deletingPathExtension().lastPathComponent).utf8).write(to: file, options: .withoutOverwriting)
        return file
    }

    /// The starter prop's text for a member named `name`: an `about` and a `label`, the manner's height and lines,
    /// the template a part is cut from, and one small thing, a tag on a cord, drawn every way the manner draws, each
    /// way said in a comment beside it.
    public static func starter(named name: String) -> String {
        let label = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return """
            # A starter in the Carved manner (docs/carved.md): a tag on a cord, one small thing drawn every way the
            # manner draws, to be drawn over. Keep the ways the member needs and cut the rest, and once the member is
            # drawn, rewrite this comment and those beside the shapes to say what it is. Draw the full form first,
            # check it on the day and the night ground at the size it is used, and add a `[form.small]` and a
            # `[form.mark]` only when the member is used that small, as the built-in members do.

            about = "\(label): a new member in the Carved manner, a starter to draw over"
            label = "\(label)"
            height = 240               # its drawn height, in its own px: a use's `size` scales it from this
            lines = "scale"            # its lines follow the use's size, by the style's [drawing] table

            [params]

            [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
            kind = "path"
            box = [200, 240]
            stroke = "line"
            stroke_width = "line"
            at = [0, 0]
            size = [200, 240]

            [template.mark]            # one struck mark, repeated with `each` and set a little off with `rand`
            kind = "rect"
            radius = 2
            color = "cream"

            [[shape]]                  # the outer outline, bare hide, with the light edge drawn behind it
            like = "cut"
            d = "M 60 60 H 140 L 180 100 V 226 Q 180 240 166 240 H 34 Q 20 240 20 226 V 100 Z"
            color = "hide"
            edge = true

            [[shape]]                  # a part in one flat paint: the band across the foot
            like = "cut"
            d = "M 20 184 H 180 V 226 Q 180 240 166 240 H 34 Q 20 240 20 226 Z"
            color = "cobalt"

            [[shape]]                  # a part left bare: a plate of hide, its own outline cut round it
            like = "cut"
            d = "M 56 124 H 144 V 168 H 56 Z"
            color = "hide"
            stroke_width = "detail"

            [[shape]]                  # a cut line in `line`, a detail line inside the plate
            like = "cut"
            fill = false
            cap = "round"
            stroke_width = "detail"
            d = "M 72 146 H 128"

            [[shape]]                  # the hole the cord runs through
            like = "cut"
            d = "M 100 82 C 106 82 110 86 110 92 C 110 98 106 102 100 102 C 94 102 90 98 90 92 C 90 86 94 82 100 82 Z"
            color = "coal"
            stroke_width = "detail"

            [[shape]]                  # the cord: a tube, one stroke with a narrower line of paint down its core
            like = "cut"
            fill = false
            cap = "round"
            stroke_width = 12
            core = "sun"
            core_width = 5
            d = "M 100 92 C 64 52 72 8 100 8 C 128 8 136 52 100 92"

            [[shape]]                  # a row of struck marks on the band, left out below 120 px by `shed_below`
            like = "mark"
            each = 7
            shed_below = 120
            at = ["= -60 + i * 20", "= 92 + (rand(i, 1) - 0.5) * 4"]
            tilt = "= (rand(i, 2) - 0.5) * 22"
            size = [4, 16]

            """
    }
}
