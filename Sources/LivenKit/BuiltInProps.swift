import Foundation

/// The props Liven carries, its built-in cast: each a whole prop file as a scene's `props/<name>.toml` would hold it,
/// read by the same reader. They are text rather than Swift so that a member is data wherever it comes from, and so
/// each is an example a prop is written from. A scene's use names one by name; a prop of that name beside the scene
/// wins over it (`Props.expand`). Each is drawn in the Carved manner (`docs/carved.md`) and names Carved's colors,
/// which every style has under its own (`Style.borrowed`). Each carries its `label`, the word a use with
/// `label = true` draws under it.
public enum BuiltInProps {
    /// The members by name.
    public static let all: [String: String] = [
        "arrow": arrow,
        "baker": baker,
        "cat": cat,
        "check": check,
        "chip": chip,
        "clock": clock,
        "code": code,
        "cross": cross,
        "document": document,
        "dog": dog,
        "face": face,
        "flamingo": flamingo,
        "folder": folder,
        "heart": heart,
        "kid": kid,
        "laptop": laptop,
        "lock": lock,
        "neighbor": neighbor,
        "robot": robot,
        "rooster": rooster,
        "uncle": uncle,
    ]

    /// Their names, in order.
    public static var names: [String] { all.keys.sorted() }

    /// The text of the member named `name`; nil for a name no member has.
    public static func text(_ name: String) -> String? { all[name] }

    /// Where a member's stand-in file is: a folder that is never on disk, so nothing is found beside it. A member
    /// has no file, and whatever lists props by file names one by its stand-in; the engine's own readers of a prop
    /// file, `PropFile(contentsOf:)` and `loadDrawing(prop:)`, read a stand-in as the member's text, so a caller
    /// handed a prop's file need not know which kind it holds.
    public static let standIns = URL(fileURLWithPath: "/Liven Built In/props", isDirectory: true)

    /// The stand-in file of the member named `name`.
    public static func file(named name: String) -> URL { standIns.appendingPathComponent(name).appendingPathExtension("toml") }

    /// The member a stand-in file is of; nil for any other file.
    public static func name(of file: URL) -> String? {
        guard file.deletingLastPathComponent().standardizedFileURL.path == standIns.standardizedFileURL.path else { return nil }
        let name = file.deletingPathExtension().lastPathComponent
        return all[name] == nil ? nil : name
    }

    /// A member's text, from its stand-in file; nil for any other file.
    public static func text(of file: URL) -> String? { name(of: file).flatMap(text) }

    static let document = """
        about = "a document in the Carved manner: a cream page with a bare folded corner, three lines of writing cut into it and a barn-red seal"
        label = "document"
        height = 240               # its drawn height, the page's, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [180, 240]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [180, 240]

        [template.mark]            # one struck mark, repeated with `each` and set a little off with `rand`
        kind = "rect"
        radius = 2
        color = "line"

        [[shape]]                  # the page, with the light edge
        like = "cut"
        d = "M 18 0 H 120 L 180 60 V 222 Q 180 240 162 240 H 18 Q 0 240 0 222 V 18 Q 0 0 18 0 Z"
        color = "cream"
        edge = true

        [[shape]]                  # the fold, bare
        like = "cut"
        d = "M 120 0 L 180 60 H 136 Q 120 60 120 44 Z"
        color = "hide"
        stroke_width = "detail"

        [[shape]]                  # the writing: three cut lines
        like = "cut"
        fill = false
        cap = "round"
        stroke_width = "detail"
        d = "M 32 92 H 96 M 32 126 H 148 M 32 160 H 112"

        [[shape]]                  # a signature, struck as a row of marks
        like = "mark"
        each = 5
        shed_below = 120
        at = ["= -58 + i * 13", "= 96 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= (rand(i, 2) - 0.5) * 22"
        size = [4, 14]

        [[shape]]                  # the seal, and the marks struck round it
        kind = "disc"
        color = "barn"
        stroke = "line"
        stroke_width = "detail"
        at = [48, 76]
        size = 46

        [[shape]]
        like = "mark"
        each = 8
        shed_below = 120
        at = "= [48, 76] + polar(13, i * 45)"
        tilt = "= i * 45 + 90"
        size = [3, 9]

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the page, its fold, two lines and the seal
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 11 3 H 27 L 37 13 V 45 H 11 Z"
        color = "cream"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 27 3 L 37 13 H 27 Z"
        color = "hide"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        cap = "round"
        stroke_width = "detail"
        d = "M 16 22 H 30 M 16 29 H 26"

        [[form.small.shape]]
        kind = "disc"
        color = "barn"
        stroke = "line"
        stroke_width = "detail"
        at = [6, 12]
        size = 9

        [form.mark]                # for a use under 32 px: the page, its fold and one line
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 2 H 14 L 18 6 V 22 H 6 Z"
        color = "cream"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 14 2 L 18 6 H 14 Z"
        color = "hide"
        stroke_width = "detail"

        [[form.mark.shape]]
        like = "mark-cut"
        fill = false
        cap = "round"
        stroke_width = "detail"
        d = "M 9 12 H 15"
        """

    static let folder = """
        about = "a folder in the Carved manner: bare hide with a tab, a cream paper showing over its stitched front pocket and a cobalt plate"
        label = "folder"
        height = 190               # its drawn height, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [240, 190]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [240, 190]

        [[shape]]                  # the back with its tab, bare, with the light edge
        like = "cut"
        d = "M 0 20 Q 0 0 20 0 H 88 L 114 28 H 220 Q 240 28 240 48 V 170 Q 240 190 220 190 H 20 Q 0 190 0 170 Z"
        color = "hide"
        edge = true

        [[shape]]                  # the paper inside
        like = "cut"
        d = "M 26 44 H 214 V 96 H 26 Z"
        color = "cream"
        stroke_width = "detail"

        [[shape]]                  # the front pocket, bare
        like = "cut"
        d = "M 0 84 Q 0 64 20 64 H 220 Q 240 64 240 84 V 170 Q 240 190 220 190 H 20 Q 0 190 0 170 Z"
        color = "hide"

        [[shape]]                  # its stitch, just inside
        like = "cut"
        fill = false
        stroke_width = 3
        dash = [9, 8]
        cap = "round"
        shed_below = 120
        d = "M 30 82 H 210 Q 220 82 220 92 V 162 Q 220 172 210 172 H 30 Q 20 172 20 162 V 92 Q 20 82 30 82 Z"

        [[shape]]                  # the plate
        like = "cut"
        d = "M 84 110 H 156 V 142 H 84 Z"
        color = "cobalt"
        stroke_width = "detail"

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the back and tab, the paper, the pocket and the plate
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 3 7 Q 3 4 6 4 H 18 L 22 9 H 42 Q 45 9 45 12 V 41 Q 45 44 42 44 H 6 Q 3 44 3 41 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 8 13 H 40 V 20 H 8 Z"
        color = "cream"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 3 20 Q 3 17 6 17 H 42 Q 45 17 45 20 V 41 Q 45 44 42 44 H 6 Q 3 44 3 41 Z"
        color = "hide"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 27 H 30 V 34 H 18 Z"
        color = "cobalt"
        stroke_width = "detail"

        [form.mark]                # for a use under 32 px: the back and tab, the pocket and the plate
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 2 4 Q 2 3 3 3 H 9 L 11 5.5 H 21 Q 22 5.5 22 6.5 V 21 Q 22 22 21 22 H 3 Q 2 22 2 21 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 2 10.5 Q 2 9.5 3 9.5 H 21 Q 22 9.5 22 10.5 V 21 Q 22 22 21 22 H 3 Q 2 22 2 21 Z"
        color = "hide"

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 9 14 H 15 V 17.5 H 9 Z"
        color = "cobalt"
        stroke_width = "detail"
        """

    static let clock = """
        about = "a clock in the Carved manner: a cobalt rim struck with a ring of cream and barn marks round a bare face, two cut hands and a sun star at their pivot"
        label = "clock"
        height = 224               # its drawn height, the rim's, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.tick]            # one struck mark of the ring, set a little off its place with `rand`
        kind = "rect"
        each = 12
        radius = 3
        shed_below = 120
        size = [10, 22]

        [[shape]]                  # the rim, painted, with the light edge
        kind = "disc"
        color = "cobalt"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 224

        [[shape]]                  # the ring of marks: cream on the hours, barn between
        like = "tick"
        color = "cream"
        at = "= polar(92, i * 30)"
        tilt = "= i * 30 + 90 + (rand(i, 6) - 0.5) * 12"

        [[shape]]
        like = "tick"
        color = "barn"
        at = "= polar(92, i * 30 + 15)"
        tilt = "= i * 30 + 105 + (rand(i, 7) - 0.5) * 12"

        [[shape]]                  # the face, bare
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = 152

        [[shape]]                  # the hands
        kind = "path"
        box = [220, 220]
        fill = false
        stroke = "line"
        stroke_width = "line"
        cap = "round"
        d = "M 110 110 V 54 M 110 110 L 152 135"
        at = [0, 0]
        size = [220, 220]

        [[shape]]                  # the star at their pivot
        kind = "path"
        box = [60, 60]
        d = "M 30 0 L 37 23 L 60 30 L 37 37 L 30 60 L 23 37 L 0 30 L 23 23 Z"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [54, 54]

        [template.hands]           # the hands of a smaller form, in its own box
        kind = "path"
        fill = false
        stroke = "line"
        stroke_width = "detail"
        cap = "round"
        at = [0, 0]

        [form.small]               # for a use under 80 px: the rim, the face, the hands and the star
        height = 48
        under = 80

        [[form.small.shape]]
        kind = "disc"
        color = "cobalt"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 44

        [[form.small.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = 30

        [[form.small.shape]]
        like = "hands"
        box = [48, 48]
        size = [48, 48]
        d = "M 24 24 V 13 M 24 24 L 32 29"

        [[form.small.shape]]
        kind = "path"
        box = [60, 60]
        d = "M 30 0 L 37 23 L 60 30 L 37 37 L 30 60 L 23 37 L 0 30 L 23 23 Z"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [12, 12]

        [form.mark]                # for a use under 32 px: the rim, the face and the hands
        height = 24
        under = 32

        [[form.mark.shape]]
        kind = "disc"
        color = "cobalt"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 22

        [[form.mark.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = 14

        [[form.mark.shape]]
        like = "hands"
        box = [24, 24]
        size = [24, 24]
        d = "M 12 12 V 6.5 M 12 12 L 16 14.5"
        """

    static let lock = """
        about = "a padlock in the Carved manner: a bare shackle over a leaf-green body, a sun plate with a keyhole, and a row of rivets"
        label = "lock"
        height = 232               # its drawn height, the shackle's top to the body's foot, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]

        [[shape]]                  # the shackle, bare, with the light edge
        kind = "path"
        box = [120, 100]
        d = "M 0 100 V 60 A 60 60 0 0 1 120 60 V 100 H 90 V 60 A 30 30 0 0 0 30 60 V 100 Z"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, -66]
        size = [120, 100]

        [[shape]]                  # the body, painted, with the light edge
        kind = "rect"
        radius = 30
        color = "leaf"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 46]
        size = [184, 140]

        [[shape]]                  # the plate and its keyhole
        kind = "disc"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 36]
        size = 62

        [[shape]]
        kind = "disc"
        color = "line"
        at = [0, 30]
        size = 18

        [[shape]]
        kind = "rect"
        radius = 2
        color = "line"
        at = [0, 44]
        size = [6, 24]

        [[shape]]                  # the rivets, struck in a row
        kind = "disc"
        each = 7
        color = "line"
        shed_below = 120
        at = ["= -60 + i * 20", 96]
        size = 8

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the shackle, the body and the plate
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 14 23 V 15 A 10 10 0 0 1 34 15 V 23 H 28.5 V 15 A 4.5 4.5 0 0 0 19.5 15 V 23 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 11 21 H 37 Q 42 21 42 26 V 40 Q 42 45 37 45 H 11 Q 6 45 6 40 V 26 Q 6 21 11 21 Z"
        color = "leaf"
        edge = true

        [[form.small.shape]]
        kind = "disc"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 9]
        size = 11

        [form.mark]                # for a use under 32 px: the shackle a bare tube, the body and a dot
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        fill = false
        stroke_width = 4
        core = "hide"
        core_width = 1.5
        d = "M 8 12 V 7.5 A 4 4 0 0 1 16 7.5 V 12"

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 5 11 H 19 Q 21 11 21 13 V 20 Q 21 22 19 22 H 5 Q 3 22 3 20 V 13 Q 3 11 5 11 Z"
        color = "leaf"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        color = "sun"
        at = [0, 4.5]
        size = 4.5
        """

    // The four people share one head and one deadpan face: a jaw and ears, lidded eyes, one brow up and a mouth
    // turned at one end. What tells them apart is hair, clothes and how they stand (`docs/carved.md`).

    static let neighbor = """
        about = "a standing person in the Carved manner: hair swept from a part, a deadpan face with a smirk, a sweater, hands on hips"
        label = "neighbor"
        height = 416               # its drawn height, the hair's top to the shoes, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]
        sweater = "cobalt"

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [300, 480]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [300, 480]

        [template.mark]            # one struck mark, repeated with `each` and set a little off with `rand`
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        # ---- arms, elbows out; the light edge follows the figure's outline

        [[shape]]
        like = "cut"
        d = "M 92 170 C 70 172 60 184 50 204 L 30 240 L 72 300 L 92 284 L 66 242 L 96 206 Z M 208 170 C 230 172 240 184 250 204 L 270 240 L 228 300 L 208 284 L 234 242 L 204 206 Z"
        color = "$sweater"
        edge = true

        # ---- trousers and shoes

        [[shape]]
        like = "cut"
        d = "M 96 300 H 204 L 210 420 H 160 L 150 336 L 140 420 H 90 Z"
        color = "walnut"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 84 420 H 144 V 440 H 76 Q 76 424 84 420 Z M 216 420 H 156 V 440 H 224 Q 224 424 216 420 Z"
        color = "coal"
        stroke_width = 5
        edge = true

        # ---- neck and sweater, wide at the shoulder

        [[shape]]
        like = "cut"
        d = "M 136 140 H 164 V 176 H 136 Z"
        color = "hide"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 104 164 H 196 C 214 164 222 176 220 190 L 204 300 H 96 L 80 190 C 78 176 86 164 104 164 Z"
        color = "$sweater"

        [[shape]]                  # the collar
        like = "fine"
        d = "M 128 165 Q 150 188 172 165"
        stroke = "cream"

        [[shape]]                  # two rows struck across the chest
        like = "mark"
        each = 8
        color = "cream"
        at = ["= -49 + i * 14", "= -24 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= (rand(i, 2) - 0.5) * 24"
        size = [4, 16]

        [[shape]]
        like = "mark"
        each = 7
        color = "sun"
        at = ["= -42 + i * 14", "= 2 + (rand(i, 3) - 0.5) * 4"]
        tilt = "= 90 + (rand(i, 4) - 0.5) * 20"
        size = [4, 9]

        [[shape]]                  # the belt and its buckle
        like = "cut"
        d = "M 95 290 H 205 V 306 H 95 Z"
        color = "coal"
        stroke_width = 5

        [[shape]]
        kind = "rect"
        radius = 2
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = [0, 58]
        size = [20, 18]

        [[shape]]                  # hands, on the hips
        kind = "disc"
        each = 2
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = ["= -68 + i * 136", 54]
        size = 28

        # ---- head: ears, a jaw, hair swept from a part

        [[shape]]
        kind = "disc"
        each = 2
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = ["= -51 + i * 102", -142]
        size = 24

        [[shape]]
        like = "cut"
        d = "M 102 60 C 102 20 198 20 198 60 V 104 C 198 134 172 152 150 152 C 128 152 102 134 102 104 Z"
        color = "hide"

        [[shape]]
        like = "cut"
        d = "M 100 78 C 90 10 210 10 200 78 C 196 58 176 46 140 62 C 124 50 106 58 100 78 Z"
        color = "walnut"
        edge = true

        [[shape]]
        like = "mark"
        each = 4
        color = "cream"
        at = ["= -24 + i * 11", "= -204 + (i - 2) * (i - 2) * 2"]
        tilt = "= 50 + i * 9 + (rand(i, 5) - 0.5) * 12"
        size = [3, 14]

        # ---- face: lidded eyes, one brow up, a mouth turned at one end

        [[shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -19 + i * 40", -139]
        size = 7

        [[shape]]
        like = "fine"
        d = "M 120 96 H 141 M 161 96 H 182 M 118 86 L 140 84 M 160 80 L 184 76 M 150 98 L 144 120 H 155 M 134 135 H 156 Q 165 135 169 126"

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: a large head, the body one silhouette with its elbows, dot eyes and a flat mouth
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 17 35 H 31 L 32 44 H 25.5 L 24 38 L 22.5 44 H 16 Z"
        color = "walnut"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 14 43.5 H 22.5 V 46 H 14 Z M 34 43.5 H 25.5 V 46 H 34 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 22 H 30 L 34 24 L 39.5 30 L 34 36 L 31 34 L 31 36 H 17 L 17 34 L 14 36 L 8.5 30 L 14 24 Z"
        color = "$sweater"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 16 8 C 16 2 32 2 32 8 V 13 C 32 18 28 21 24 21 C 20 21 16 18 16 13 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 15.5 9.5 C 14.5 0.5 33.5 0.5 32.5 9.5 C 29 6 26 6.5 24 7.5 C 21 6 18 6.5 15.5 9.5 Z"
        color = "walnut"
        stroke_width = "detail"

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -3.2 + i * 6.4", -11]
        size = 2.6

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke_width = 1
        cap = "round"
        d = "M 21.5 17 H 26.5"

        [form.mark]                # for a use under 32 px: a bust, which keeps the hair and the eyes
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 3 23 V 20 C 3 17 6 15.5 9 15.5 H 15 C 18 15.5 21 17 21 20 V 23 Z"
        color = "$sweater"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 7 6 C 7 1.5 17 1.5 17 6 V 10 C 17 13.5 14.5 16 12 16 C 9.5 16 7 13.5 7 10 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6.5 6.5 C 6 0.5 18 0.5 17.5 6.5 C 15 4.5 9 4.5 6.5 6.5 Z"
        color = "walnut"
        stroke_width = "detail"

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -2.2 + i * 4.4", -2]
        size = 2
        """

    static let baker = """
        about = "a standing woman in the Carved manner: bobbed hair, a deadpan face with a smirk, a dress and a struck apron, one hand on her hip"
        label = "baker"
        height = 416               # its drawn height, the hair's top to the shoes, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]
        dress = "leaf"

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [300, 480]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [300, 480]

        [template.mark]            # one struck mark, repeated with `each` and set a little off with `rand`
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        # ---- hair, behind the head; the light edge follows the figure's outline

        [[shape]]
        like = "cut"
        d = "M 92 90 C 82 8 218 8 208 90 L 214 152 H 86 Z"
        color = "coal"
        edge = true

        # ---- legs and shoes

        [[shape]]
        like = "cut"
        d = "M 118 376 H 140 V 426 H 118 Z M 160 376 H 182 V 426 H 160 Z"
        color = "hide"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 110 422 H 144 V 440 H 104 Q 104 426 110 422 Z M 190 422 H 156 V 440 H 196 Q 196 426 190 422 Z"
        color = "barn"
        stroke_width = 5
        edge = true

        # ---- arms: one straight, one elbow out

        [[shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = [80, 62]
        size = 28

        [[shape]]
        like = "cut"
        d = "M 92 170 C 70 172 60 184 50 204 L 30 240 L 72 300 L 92 284 L 66 242 L 96 206 Z M 208 170 C 232 174 238 190 238 210 L 244 296 H 216 L 206 214 Z"
        color = "$dress"
        edge = true

        # ---- neck, dress, apron

        [[shape]]
        like = "cut"
        d = "M 136 140 H 164 V 176 H 136 Z"
        color = "hide"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 108 164 H 192 C 208 164 216 174 216 188 L 200 262 L 236 380 H 64 L 100 262 L 84 188 C 84 174 92 164 108 164 Z"
        color = "$dress"
        edge = true

        [[shape]]                  # the collar
        like = "fine"
        d = "M 128 165 Q 150 188 172 165"
        stroke = "cream"

        [[shape]]
        like = "cut"
        d = "M 104 262 H 196 L 212 356 H 88 Z"
        color = "cream"
        stroke_width = 5

        [[shape]]                  # the apron's hem, struck
        like = "mark"
        each = 8
        at = ["= -49 + i * 14", "= 100 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= (rand(i, 2) - 0.5) * 24"
        size = [4, 14]

        [[shape]]                  # a row across the bodice
        like = "mark"
        each = 7
        color = "sun"
        at = ["= -42 + i * 14", "= -28 + (rand(i, 3) - 0.5) * 4"]
        tilt = "= 90 + (rand(i, 4) - 0.5) * 20"
        size = [4, 9]

        [[shape]]                  # the hand on the hip
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = [-66, 52]
        size = 28

        # ---- head, and the fringe over it

        [[shape]]
        like = "cut"
        d = "M 102 60 C 102 20 198 20 198 60 V 104 C 198 134 172 152 150 152 C 128 152 102 134 102 104 Z"
        color = "hide"

        [[shape]]
        like = "cut"
        d = "M 100 82 C 92 14 208 14 200 82 C 196 62 170 56 150 60 C 130 56 104 62 100 82 Z"
        color = "coal"

        [[shape]]
        like = "mark"
        each = 5
        color = "cream"
        at = ["= -28 + i * 14", "= -204 + (i - 2) * (i - 2) * 2.5"]
        tilt = "= (i - 2) * 16 + (rand(i, 5) - 0.5) * 12"
        size = [3, 14]

        # ---- face: lidded eyes, one brow up, the mouth turned at the other end

        [[shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -21 + i * 40", -139]
        size = 7

        [[shape]]
        like = "fine"
        d = "M 118 96 H 139 M 159 96 H 180 M 116 78 L 140 82 M 160 86 L 182 88 M 150 98 L 156 120 H 145 M 166 135 H 144 Q 135 135 131 126"

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: a large head with the bob, the dress one silhouette with its apron, dot eyes and a flat mouth
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 19 40 H 22.5 V 46 H 19 Z M 25.5 40 H 29 V 46 H 25.5 Z"
        color = "hide"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 44 H 23 V 46.5 H 18 Z M 25 44 H 30 V 46.5 H 25 Z"
        color = "barn"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 15 8 C 15 2 33 2 33 8 V 22 H 29 V 12 H 19 V 22 H 15 Z"
        color = "coal"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 22 H 30 L 34 24 L 38 31 L 33 34 L 32 30 L 36 42 H 12 L 16 30 L 15 34 L 10 31 L 14 24 Z"
        color = "$dress"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 32 H 30 L 32 42 H 16 Z"
        color = "cream"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 16 8 C 16 2 32 2 32 8 V 13 C 32 18 28 21 24 21 C 20 21 16 18 16 13 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 15.5 9.5 C 14.5 0.5 33.5 0.5 32.5 9.5 C 29 6 26 6.5 24 7.5 C 21 6 18 6.5 15.5 9.5 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -3.2 + i * 6.4", -11]
        size = 2.6

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke_width = 1
        cap = "round"
        d = "M 21.5 17 H 26.5"

        [form.mark]                # for a use under 32 px: a bust, which keeps the bob and the eyes
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 6 C 6 1.5 18 1.5 18 6 V 17 H 6 Z"
        color = "coal"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 3 23 V 20 C 3 17 6 15.5 9 15.5 H 15 C 18 15.5 21 17 21 20 V 23 Z"
        color = "$dress"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 7 6 C 7 1.5 17 1.5 17 6 V 10 C 17 13.5 14.5 16 12 16 C 9.5 16 7 13.5 7 10 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6.5 6.5 C 6 0.5 18 0.5 17.5 6.5 C 15 4.5 9 4.5 6.5 6.5 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -2.2 + i * 4.4", -2]
        size = 2
        """

    static let uncle = """
        about = "a standing older man in the Carved manner: bald with hair at the sides, spectacles and a moustache, a vest and bow tie, a cane"
        label = "uncle"
        height = 416               # its drawn height, the head's top to the shoes, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]
        vest = "walnut"

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [300, 480]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [300, 480]

        [template.mark]            # one struck mark, repeated with `each` and set a little off with `rand`
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        # ---- the cane, then the arms; the light edge follows the figure's outline

        [[shape]]
        like = "cut"
        d = "M 62 290 H 76 V 440 H 62 Z"
        color = "sun"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 92 170 C 68 174 62 190 62 210 L 56 296 H 84 L 94 214 Z M 208 170 C 232 174 238 190 238 210 L 244 296 H 216 L 206 214 Z"
        color = "cream"
        edge = true

        [[shape]]
        kind = "disc"
        each = 2
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = ["= -80 + i * 160", 62]
        size = 28

        # ---- trousers and shoes

        [[shape]]
        like = "cut"
        d = "M 96 300 H 204 L 210 420 H 160 L 150 336 L 140 420 H 90 Z"
        color = "coal"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 84 420 H 144 V 440 H 76 Q 76 424 84 420 Z M 216 420 H 156 V 440 H 224 Q 224 424 216 420 Z"
        color = "walnut"
        stroke_width = 5
        edge = true

        # ---- neck, shirt, vest, tie

        [[shape]]
        like = "cut"
        d = "M 136 140 H 164 V 176 H 136 Z"
        color = "hide"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 104 164 H 196 C 214 164 222 176 220 190 L 204 300 H 96 L 80 190 C 78 176 86 164 104 164 Z"
        color = "cream"

        [[shape]]
        like = "cut"
        d = "M 104 164 H 134 L 146 300 H 96 L 80 190 C 78 176 86 164 104 164 Z M 196 164 H 166 L 154 300 H 204 L 220 190 C 222 176 214 164 196 164 Z"
        color = "$vest"
        stroke_width = 5

        [[shape]]                  # the vest's pockets, struck
        like = "mark"
        each = 8
        color = "cream"
        at = ["= -44 + mod(i, 4) * 7 + floor(i / 4) * 66", "= 30 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= (rand(i, 2) - 0.5) * 20"
        size = [3, 12]

        [[shape]]                  # the shirt's buttons
        kind = "disc"
        each = 3
        color = "sun"
        stroke = "line"
        stroke_width = 3
        at = [0, "= -30 + i * 30"]
        size = 11

        [[shape]]                  # the bow tie
        like = "cut"
        d = "M 128 166 L 148 176 L 128 190 Z M 172 166 L 152 176 L 172 190 Z"
        color = "barn"
        stroke_width = "detail"

        # ---- head: bald, with hair at the sides

        [[shape]]
        kind = "disc"
        each = 2
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = ["= -51 + i * 102", -142]
        size = 24

        [[shape]]
        like = "cut"
        d = "M 102 60 C 102 20 198 20 198 60 V 104 C 198 134 172 152 150 152 C 128 152 102 134 102 104 Z"
        color = "hide"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 104 58 C 92 70 90 92 100 110 L 112 104 V 66 Z M 196 58 C 208 70 210 92 200 110 L 188 104 V 66 Z"
        color = "cream"
        stroke_width = 5

        # ---- face: spectacles, a brow up, a moustache set crooked

        [[shape]]
        kind = "disc"
        each = 2
        fill = false
        stroke = "line"
        stroke_width = "detail"
        at = ["= -20 + i * 40", -140]
        size = 30

        [[shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -19 + i * 40", -138]
        size = 7

        [[shape]]
        like = "fine"
        d = "M 145 100 H 155 M 121 96 H 141 M 161 96 H 181 M 116 78 L 140 76 M 160 72 L 184 66 M 150 106 L 145 122 H 155 M 132 46 Q 150 40 168 46"

        [[shape]]
        like = "cut"
        d = "M 122 132 Q 136 120 150 128 Q 164 118 180 126 Q 166 140 150 134 Q 136 142 122 132 Z"
        color = "cream"
        stroke_width = "detail"

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: a large bald head with its side hair and spectacles, the shirt and vest one silhouette, dot eyes and a flat mouth
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 17 35 H 31 L 32 46 H 25.5 L 24 38 L 22.5 46 H 16 Z"
        color = "coal"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 17 22 H 31 C 34 22 36 24 36 27 V 36 H 32 V 34 L 31 36 H 17 L 16 34 V 36 H 12 V 27 C 12 24 14 22 17 22 Z"
        color = "cream"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 22 H 30 L 31 36 H 17 Z"
        color = "$vest"
        stroke_width = "detail"

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = ["= -8 + i * 16", -11]
        size = 5

        [[form.small.shape]]
        like = "small-cut"
        d = "M 16 8 C 16 2 32 2 32 8 V 13 C 32 18 28 21 24 21 C 20 21 16 18 16 13 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke_width = 1
        d = "M 17.7 13 A 2.8 2.8 0 1 0 23.3 13 A 2.8 2.8 0 1 0 17.7 13 Z M 24.7 13 A 2.8 2.8 0 1 0 30.3 13 A 2.8 2.8 0 1 0 24.7 13 Z M 23.3 13 H 24.7"

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -3.5 + i * 7", -11]
        size = 2

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke_width = 1
        cap = "round"
        d = "M 21.5 18 H 26.5"

        [form.mark]                # for a use under 32 px: a bust, which keeps the side hair and the eyes
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 3 23 V 20 C 3 17 6 15.5 9 15.5 H 15 C 18 15.5 21 17 21 20 V 23 Z"
        color = "$vest"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "cream"
        at = ["= -5 + i * 10", -4]
        size = 3

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 7 6 C 7 1.5 17 1.5 17 6 V 10 C 17 13.5 14.5 16 12 16 C 9.5 16 7 13.5 7 10 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -2.2 + i * 4.4", -3]
        size = 2
        """

    static let kid = """
        about = "a standing child in the Carved manner: a sun cowlick, freckles, a deadpan face with a smirk, a striped shirt and shorts, hands in pockets"
        label = "kid"
        height = 436               # its drawn height, the cowlick's top to the shoes, in its own px
        lines = "scale"            # its lines follow the use's size

        [params]
        shirt = "barn"

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [300, 480]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [300, 480]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [300, 480]

        # ---- arms, hands in pockets; the light edge follows the figure's outline

        [[shape]]
        like = "cut"
        d = "M 96 170 C 76 174 72 188 72 204 L 78 268 H 100 L 100 210 Z M 204 170 C 224 174 228 188 228 204 L 222 268 H 200 L 200 210 Z"
        color = "$shirt"
        edge = true

        # ---- legs, socks, shoes

        [[shape]]
        like = "cut"
        d = "M 104 326 H 132 V 422 H 104 Z M 168 326 H 196 V 422 H 168 Z"
        color = "hide"
        stroke_width = 5
        edge = true

        [[shape]]
        like = "cut"
        d = "M 104 392 H 132 V 422 H 104 Z M 168 392 H 196 V 422 H 168 Z"
        color = "cream"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 92 420 H 138 V 440 H 84 Q 84 424 92 420 Z M 208 420 H 162 V 440 H 216 Q 216 424 208 420 Z"
        color = "coal"
        stroke_width = 5
        edge = true

        # ---- shorts, neck, shirt

        [[shape]]
        like = "cut"
        d = "M 96 262 H 204 L 208 330 H 158 L 150 300 L 142 330 H 92 Z"
        color = "cobalt"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 136 140 H 164 V 176 H 136 Z"
        color = "hide"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 108 164 H 192 C 208 164 214 174 212 188 L 204 266 H 96 L 88 188 C 86 174 92 164 108 164 Z"
        color = "$shirt"

        [[shape]]                  # stripes, and the collar
        like = "fine"
        d = "M 90 196 H 210 M 92 220 H 208 M 94 244 H 206 M 128 165 Q 150 186 172 165"
        stroke = "cream"

        [[shape]]                  # the pockets' mouths
        like = "fine"
        d = "M 100 276 L 112 292 M 200 276 L 188 292"
        stroke = "cream"

        # ---- head: ears, a jaw, a cowlick

        [[shape]]
        kind = "disc"
        each = 2
        color = "hide"
        stroke = "line"
        stroke_width = 5
        at = ["= -51 + i * 102", -142]
        size = 24

        [[shape]]
        like = "cut"
        d = "M 102 60 C 102 20 198 20 198 60 V 104 C 198 134 172 152 150 152 C 128 152 102 134 102 104 Z"
        color = "hide"

        [[shape]]
        like = "cut"
        d = "M 100 78 C 90 10 210 10 200 78 C 190 60 170 62 160 70 C 150 56 120 56 100 78 Z M 146 24 C 142 4 162 -4 174 8 C 162 10 158 18 160 28 Z"
        color = "sun"
        edge = true

        [[shape]]                  # the hair's marks
        kind = "rect"
        each = 4
        radius = 2
        color = "line"
        shed_below = 120
        at = ["= -26 + i * 14", "= -204 + (i - 2) * (i - 2) * 2"]
        tilt = "= -40 + i * 14 + (rand(i, 5) - 0.5) * 12"
        size = [3, 13]

        # ---- face: freckles, lidded eyes, one brow up, a mouth turned at one end

        [[shape]]
        kind = "disc"
        each = 6
        color = "line"
        shed_below = 120
        at = ["= -36 + mod(i, 3) * 8 + floor(i / 3) * 56", "= -122 + mod(i, 2) * 6"]
        size = 4

        [[shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -19 + i * 40", -139]
        size = 7

        [[shape]]
        like = "fine"
        d = "M 120 96 H 141 M 161 96 H 182 M 118 86 L 140 84 M 160 80 L 184 76 M 150 100 L 146 116 H 154 M 134 135 H 156 Q 165 135 169 126"

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: a large head with the cowlick, the shirt with two stripes, shorts, dot eyes and a flat mouth
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 18 36 H 22.5 V 44 H 18 Z M 25.5 36 H 30 V 44 H 25.5 Z"
        color = "hide"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 17 43 H 23 V 46 H 17 Z M 25 43 H 31 V 46 H 25 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 16 32 H 32 L 33 38 H 25.5 L 24 35 L 22.5 38 H 15 Z"
        color = "cobalt"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 17 20 H 31 C 34 20 36 22 36 25 V 33 H 32 V 32 H 16 V 33 H 12 V 25 C 12 22 14 20 17 20 Z"
        color = "$shirt"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke = "cream"
        stroke_width = 1
        d = "M 15 25 H 33 M 15 29 H 33"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 16 9 C 16 3 32 3 32 9 V 14 C 32 19 28 22 24 22 C 20 22 16 19 16 14 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 15.5 10 C 14.5 1 33.5 1 32.5 10 C 29 6.5 26 7 24 8 C 21 6.5 18 7 15.5 10 Z M 23 4 C 22.5 1.5 26 0.5 28 2 C 26 2.5 25 4 25 5.5 Z"
        color = "sun"
        stroke_width = "detail"

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -3.2 + i * 6.4", -10]
        size = 2.6

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke_width = 1
        cap = "round"
        d = "M 21.5 18 H 26.5"

        [form.mark]                # for a use under 32 px: a bust, which keeps the cowlick and the eyes
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 3 23 V 20 C 3 17 6 15.5 9 15.5 H 15 C 18 15.5 21 17 21 20 V 23 Z"
        color = "$shirt"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 7 7 C 7 2.5 17 2.5 17 7 V 11 C 17 14.5 14.5 17 12 17 C 9.5 17 7 14.5 7 11 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6.5 7.5 C 6 1.5 18 1.5 17.5 7.5 C 15 5.5 9 5.5 6.5 7.5 Z M 11.5 3.5 C 11 1.5 13.5 0.5 15 2 C 13.5 2.5 13 3.5 13 4.5 Z"
        color = "sun"
        stroke_width = "detail"

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -2.2 + i * 4.4", -1]
        size = 2
        """

    static let flamingo = """
        about = "a flamingo in the Carved manner, standing on one leg in profile, facing right: peony, with a bare beak and a deadpan face"
        label = "flamingo"
        height = 320               # its drawn height, from the head's top to the foot, in its 400 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [400, 400]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [400, 400]

        [template.tube]            # a thin part: a wide cut line with paint down its middle
        kind = "path"
        box = [400, 400]
        fill = false
        cap = "round"
        at = [0, 0]
        size = [400, 400]

        # ---- legs: one down, one folded

        [[shape]]
        like = "tube"
        stroke = "line"
        stroke_width = 13
        core = "peony"
        core_width = 5
        d = "M 192 230 V 350 H 220 M 214 230 L 240 284 L 204 300"

        # ---- neck, body, head

        [[shape]]
        like = "tube"
        stroke = "line"
        stroke_width = 26
        core = "peony"
        core_width = 14
        edge = true
        d = "M 246 186 C 304 170 304 118 264 104 C 232 92 236 58 266 54"

        [[shape]]                  # the beak, bare, with its dark tip
        like = "cut"
        d = "M 290 44 L 324 62 C 328 80 318 92 308 96 L 298 70 Z"
        color = "hide"
        stroke_width = 5
        edge = true

        [[shape]]
        like = "cut"
        d = "M 322 70 C 328 80 318 92 308 96 L 304 82 Z"
        color = "coal"
        stroke_width = "detail"

        [[shape]]
        like = "cut"
        d = "M 104 216 C 130 160 210 140 258 172 C 268 200 240 232 200 234 C 160 234 130 226 104 216 Z"
        color = "peony"
        edge = true

        [[shape]]                  # the neck's join: its paint over the body's cut, so the two read as one
        like = "tube"
        stroke = "peony"
        stroke_width = 14
        d = "M 240 190 C 304 170 304 118 264 104"

        [[shape]]
        like = "cut"               # the head, cut over the neck's end so the two join as one
        d = "M 256 70 C 246 56 256 36 276 34 C 298 32 308 50 302 68 C 296 82 270 84 256 70 Z"
        color = "peony"
        edge = true

        [[shape]]                  # the face: a dot eye under its lid, a nostril, the beak's line
        kind = "disc"
        color = "line"
        at = [84, -148]
        size = 8

        [[shape]]
        like = "fine"
        stroke_width = 3
        d = "M 277 44 H 291"

        [[shape]]
        kind = "disc"
        color = "line"
        at = [111, -140]
        size = 4

        [[shape]]
        like = "fine"
        d = "M 302 62 L 318 82"

        # ---- the wing: three feathers cut the way they lie, shed when it is drawn small

        [[shape]]
        id = "feathers"
        like = "fine"
        shed_below = 160
        d = "M 132 206 C 166 186 206 180 244 186 M 146 216 C 176 202 208 198 238 202 M 168 224 C 190 216 210 214 230 216"

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.small-tube]      # the small form's thin part, a cut line with paint down its middle
        kind = "path"
        box = [48, 48]
        fill = false
        cap = "round"
        stroke = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [template.mark-tube]
        kind = "path"
        box = [24, 24]
        fill = false
        cap = "round"
        stroke = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: one leg, the body, the neck, the head and the bare beak, a dot eye
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-tube"
        stroke_width = 3
        core = "peony"
        core_width = 1.5
        d = "M 23 28 V 42 H 26"

        [[form.small.shape]]
        like = "small-tube"
        stroke_width = 5
        core = "peony"
        core_width = 2.5
        edge = true
        d = "M 29 22 C 36 20 36 14 31 12.5 C 27 11 27.5 7 31 6.5"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 34.5 5 L 39 7.5 C 39.5 9.5 38.5 11 37 11.5 L 35.5 8.5 Z"
        color = "hide"
        stroke_width = "detail"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 12.5 26 C 15.5 19 25 17 31 21 C 32 24 29 28 24 28 C 19 28 15.5 27 12.5 26 Z"
        color = "peony"
        edge = true

        [[form.small.shape]]
        like = "small-tube"
        stroke = "peony"
        stroke_width = 3
        d = "M 28 22 C 36 20 36 14 31 12.5"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 30 8.5 C 29 6.5 30 4.5 32.5 4 C 35 4 36.5 6 35.5 8 C 35 9.5 32 10 30 8.5 Z"
        color = "peony"
        edge = true

        [[form.small.shape]]
        kind = "disc"
        color = "line"
        at = [9, -18]
        size = 1.8

        [form.mark]                # for a use under 32 px: the body, the neck, the head, the bare beak and one leg
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-tube"
        stroke_width = 1
        d = "M 11.5 14 V 21 H 13"

        [[form.mark.shape]]
        like = "mark-tube"
        stroke_width = 3
        core = "peony"
        core_width = 1.5
        edge = true
        d = "M 14.5 11 C 18 10 18 7 15.5 6.25 C 13.5 5.5 13.75 3.5 15.5 3.25"

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 17.25 2.5 L 19.5 3.75 C 19.75 4.75 19.25 5.5 18.5 5.75 L 17.75 4.25 Z"
        color = "hide"
        stroke_width = 0.75

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 13 C 7.5 9.5 12.5 8.5 15.5 10.5 C 16 12 14.5 14 12 14 C 9.5 14 7.5 13.5 6 13 Z"
        color = "peony"
        edge = true

        [[form.mark.shape]]
        like = "mark-tube"
        stroke = "peony"
        stroke_width = 1
        d = "M 14 11 C 18 10 18 7 15.5 6.25"

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 15 4.25 C 14.5 3.25 15 2.25 16.25 2 C 17.5 2 18.25 3 17.75 4 C 17.5 4.75 16 5 15 4.25 Z"
        color = "peony"
        edge = true
        """

    static let rooster = """
        about = "a rooster in the Carved manner, standing in profile, facing right: bare hide, a barn comb and wattle, a sun beak, a walnut wing, a tail of cobalt and barn feathers, and a deadpan face"
        label = "rooster"
        height = 296               # its drawn height, the comb's top to the feet, in its 400 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [400, 400]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [400, 400]

        [template.mark]            # a scratch of the coat, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        # ---- tail: three feathers, painted, each with its light edge and a rib in cream

        [[shape]]
        like = "cut"
        d = "M 120 230 C 60 200 40 120 90 60 C 80 120 100 170 150 205 Z"
        color = "cobalt"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 115 235 C 40 230 10 160 40 100 C 45 160 70 200 140 215 Z"
        color = "barn"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 115 245 C 50 270 10 230 10 180 C 30 220 70 235 135 225 Z"
        color = "cobalt"
        edge = true

        [[shape]]
        like = "fine"
        stroke = "cream"
        d = "M 84 96 C 80 140 96 174 128 204 M 44 132 C 50 170 74 198 112 214 M 22 204 C 44 228 76 236 110 232"

        # ---- legs and feet

        [[shape]]
        like = "cut"
        d = "M 176 286 H 188 V 346 H 176 Z M 216 282 H 228 V 346 H 216 Z"
        color = "sun"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 182 342 L 212 362 H 158 Z M 222 342 L 252 362 H 198 Z"
        color = "sun"
        stroke_width = 5

        # ---- comb and beak, tucked behind the head

        [[shape]]
        like = "cut"
        d = "M 246 96 C 240 70 262 66 264 84 C 266 60 290 60 286 84 C 296 68 312 80 300 100 Z"
        color = "barn"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 298 102 L 340 118 L 298 134 Z"
        color = "sun"
        edge = true

        # ---- body, bare, with the wattle and the wing on it

        [[shape]]
        like = "cut"
        d = "M 238 120 C 238 85 300 80 304 118 C 306 140 300 160 304 190 C 312 250 270 300 200 300 C 140 300 100 260 96 210 C 130 215 190 200 215 170 C 232 150 238 140 238 120 Z"
        color = "hide"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 300 130 C 316 138 314 168 302 168 C 290 168 290 140 300 130 Z"
        color = "barn"
        stroke_width = 5

        [[shape]]
        like = "cut"
        d = "M 146 226 C 176 198 240 204 252 236 C 232 272 178 278 146 226 Z"
        color = "walnut"
        stroke_width = 5

        [[shape]]                  # the wing's marks, in cream on the walnut
        like = "mark"
        each = 4
        color = "cream"
        at = ["= -24 + i * 15", "= 38 + (rand(i, 5) - 0.5) * 4"]
        tilt = "= 24 + (rand(i, 6) - 0.5) * 16"
        size = [4, 16]

        # ---- the face: a dot eye under its lid, a nostril, the beak's line

        [[shape]]
        kind = "disc"
        color = "line"
        at = [78, -92]
        size = 10

        [[shape]]
        like = "fine"
        stroke_width = 3
        d = "M 271 100 H 285"

        [[shape]]
        kind = "disc"
        color = "line"
        at = [112, -89]
        size = 4

        [[shape]]
        like = "fine"
        d = "M 303 117 L 336 118"

        # ---- hackle: two rows struck down the neck

        [[shape]]
        like = "mark"
        each = 6
        at = ["= 44 + i * 9", "= -36 + i * 2 + (rand(i, 1) - 0.5) * 5"]
        tilt = "= 14 + (rand(i, 2) - 0.5) * 18"
        size = [4, 18]

        [[shape]]
        like = "mark"
        each = 5
        at = ["= 36 + i * 11", "= -6 + i * 2 + (rand(i, 3) - 0.5) * 5"]
        tilt = "= 18 + (rand(i, 4) - 0.5) * 18"
        size = [4, 14]

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: two tail feathers, the body, the comb, the beak and wattle, the legs, a dot eye
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 15 30 C 6 25 4 14 10 6 C 10 14 13 20 20 25 Z M 13 31 C 5 29 2 20 5 13 C 6 20 9 25 17 28 Z"
        color = "cobalt"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 21 36 H 24 V 42 H 27 V 36 H 30 V 42 L 34 45 H 17 L 21 42 Z"
        color = "sun"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 30 11 C 29 8 32 7 32 9 C 32 6 35 6 35 9 C 36 7 38 8 37 11 Z"
        color = "barn"
        stroke_width = "detail"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 36 12 L 41 14 L 36 16 Z"
        color = "sun"
        stroke_width = "detail"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 29 14 C 29 10 37 10 37 14 C 37 18 36 20 37 23 C 38 30 33 36 24 36 C 17 36 12 31 12 25 C 16 26 23 24 26 20 C 28 18 29 17 29 14 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 36 16 C 38 17 38 20 36.5 20 C 35 20 35 17 36 16 Z"
        color = "barn"
        stroke_width = "detail"

        [[form.small.shape]]
        kind = "disc"
        color = "line"
        at = [9.5, -11.5]
        size = 2

        [form.mark]                # for a use under 32 px: one tail feather, the body, the comb and the legs
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 7 14 C 3 12 2 7 5 3 C 5 7 6.5 10 9 12 Z"
        color = "cobalt"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        fill = false
        stroke_width = 1
        d = "M 10.5 18 V 22 M 14 18 V 22"

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 15 5.5 C 14.5 4 16 3.5 16 4.5 C 16 3.5 17.5 3.5 17.5 4.5 C 18 3.5 19 4 18.5 5.5 Z"
        color = "barn"
        stroke_width = 0.75
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 14.5 7 C 14.5 5 18.5 5 18.5 7 C 18.5 9 18 10 18.5 11.5 C 19 15 16.5 18 12 18 C 8.5 18 6 15.5 6 12.5 C 8 13 11.5 12 13 10 C 14 9 14.5 8.5 14.5 7 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        fill = false
        stroke_width = 1
        d = "M 18.5 7.5 L 21 8.5 L 18.5 9.5"
        """

    static let dog = """
        about = "a dog in the Carved manner, standing in profile, facing right: bare hide, a walnut ear and saddle, a barn collar with a sun tag, and a deadpan face"
        label = "dog"
        height = 236               # its drawn height, the head's top to the feet, in its 400 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [400, 400]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [400, 400]

        [template.mark]            # a scratch of the coat, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        # ---- tail and far legs

        [[shape]]
        like = "cut"
        d = "M 100 186 C 70 170 60 130 76 104 C 84 130 96 156 118 172 Z"
        color = "hide"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 230 236 H 258 V 322 H 230 Z M 152 240 H 180 L 176 322 H 148 Z"
        color = "hide"
        stroke_width = 5

        # ---- body, with the saddle and the collar cut to it

        [[shape]]
        like = "cut"
        id = "body"
        d = "M 100 178 C 150 168 210 170 240 164 L 256 116 C 262 96 290 92 304 104 L 350 122 C 360 128 360 152 346 158 L 300 166 C 290 170 286 190 284 214 L 284 330 H 256 V 250 C 220 240 180 240 150 250 L 146 330 H 116 L 112 270 C 96 250 90 210 100 178 Z"
        color = "hide"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 124 160 C 160 160 200 160 226 160 C 222 204 150 214 124 160 Z"
        color = "walnut"
        stroke_width = 5
        clip = "body"

        [[shape]]
        like = "cut"
        d = "M 240 138 L 300 162 L 294 180 L 234 156 Z"
        color = "barn"
        stroke_width = 5
        clip = "body"

        [[shape]]                  # the tag
        kind = "disc"
        color = "sun"
        stroke = "line"
        stroke_width = 3
        at = [90, -14]
        size = 14

        [[shape]]                  # the ear, hanging
        like = "cut"
        d = "M 262 104 C 248 112 242 140 256 160 C 272 152 282 124 276 102 Z"
        color = "walnut"
        stroke_width = 5

        # ---- the face: a dot eye under its lid, the nose, a drop to a level mouth

        [[shape]]
        kind = "disc"
        color = "line"
        at = [98, -84]
        size = 9

        [[shape]]
        kind = "disc"
        color = "coal"
        stroke = "line"
        stroke_width = 3
        at = [150, -68]
        size = 16

        [[shape]]
        like = "fine"
        stroke_width = 3
        d = "M 291 108 H 305"

        [[shape]]
        like = "fine"
        stroke_width = 3
        d = "M 350 140 V 148 M 352 148 H 322"

        [[shape]]                  # the near legs' tops, scratched into the body
        like = "fine"
        d = "M 256 250 V 232 M 146 252 C 150 240 150 232 146 222"

        # ---- coat: ticks along the chest and the rump, and the toes

        [[shape]]
        like = "mark"
        each = 4
        at = ["= 70 + i * 2", "= 6 + i * 12 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= 72 + (rand(i, 2) - 0.5) * 18"
        size = [3, 12]

        [[shape]]
        like = "mark"
        each = 4
        at = ["= -86 + i * 3", "= 2 + i * 12 + (rand(i, 3) - 0.5) * 4"]
        tilt = "= 100 + (rand(i, 4) - 0.5) * 18"
        size = [3, 12]

        [[shape]]
        like = "mark"
        each = 4
        at = ["= mod(i, 2) * 10 + floor(i / 2) * 140 - 74", 124]
        size = [3, 9]

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the tail, the body one silhouette, the saddle, the ear and the collar, a dot eye and the nose
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 12 22 C 8 20 7 15 9 12 C 10 15 11.5 18 14 20 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 12 21 C 18 20 25 20 29 19.5 L 31 14 C 31.5 11.5 35 11 36.5 12 L 42 14.5 C 43 15 43 18 41.5 19 L 36 20 C 34.5 20.5 34 23 34 26 V 40 H 30.5 V 30 C 26 29 22 29 18 30 L 17.5 40 H 14 L 13.5 32 C 11.5 30 11 25 12 21 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 15 19 C 19 19 24 19 27 19 C 26.5 24 18 26 15 19 Z"
        color = "walnut"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 29 16.5 L 36 19.5 L 35.3 21.5 L 28.3 18.5 Z"
        color = "barn"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 31.5 12.5 C 30 13.5 29 17 30.5 19 C 32.5 18 34 14.5 33 12 Z"
        color = "walnut"
        stroke_width = "detail"

        [[form.small.shape]]
        kind = "disc"
        color = "line"
        at = [11.5, -10]
        size = 2

        [[form.small.shape]]
        kind = "disc"
        color = "coal"
        at = [17.5, -8.5]
        size = 2.5

        [form.mark]                # for a use under 32 px: the tail, the body one silhouette, the ear and a dot eye
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 10.5 C 4 9.5 3.5 7 4.5 5.5 C 5 7 6 8.5 7 9.5 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 10.5 C 9 10 12.5 10 14.5 9.75 L 15.5 7 C 15.75 5.75 17.5 5.5 18.25 6 L 21 7.25 C 21.5 7.5 21.5 9 20.75 9.5 L 18 10 C 17.25 10.25 17 11.5 17 13 V 20 H 15.25 V 15 C 13 14.5 11 14.5 9 15 L 8.75 20 H 7 L 6.75 16 C 5.75 15 5.5 12.5 6 10.5 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 15.75 6.25 C 15 6.75 14.5 8.5 15.25 9.5 C 16.25 9 17 7.25 16.5 6 Z"
        color = "walnut"
        stroke_width = 0.75

        [[form.mark.shape]]
        kind = "disc"
        color = "line"
        at = [5.5, -5]
        size = 1.5
        """

    static let cat = """
        about = "a cat in the Carved manner, sitting side-on with its head turned to us: coal, with a bare bib, a barn collar with a sun bell, and a deadpan face"
        label = "cat"
        height = 264               # its drawn height, the ears' tips to the tail's underside, in its 400 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [400, 400]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [400, 400]

        [template.fine]            # detail scratched into the coal, in cream, and the face's lines
        kind = "path"
        box = [400, 400]
        stroke = "cream"
        stroke_width = "detail"
        at = [0, 0]
        size = [400, 400]

        [template.mark]            # a scratch of the coat, in cream on the coal, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "cream"
        shed_below = 120

        # ---- tail, then body, with the bib cut to it

        [[shape]]
        like = "cut"
        d = "M 200 330 C 120 340 80 300 96 250 C 100 236 122 236 122 252 C 114 290 150 306 200 306 Z"
        color = "coal"
        edge = true

        [[shape]]
        like = "cut"
        id = "body"
        d = "M 250 170 C 290 170 304 200 304 250 V 330 H 196 C 150 330 130 290 140 240 C 150 195 200 172 250 170 Z"
        color = "coal"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 236 176 C 258 192 288 192 310 180 V 300 C 280 292 244 252 236 176 Z"
        color = "hide"
        stroke_width = 5
        clip = "body"

        [[shape]]                  # the collar, and its bell
        like = "cut"
        d = "M 226 164 C 250 180 280 180 302 164 L 304 184 C 280 198 248 198 224 184 Z"
        color = "barn"
        stroke_width = 5

        [[shape]]
        kind = "disc"
        color = "sun"
        stroke = "line"
        stroke_width = 3
        at = [64, -4]
        size = 15

        [[shape]]                  # the haunch and the leg, scratched into the coal
        like = "fine"
        d = "M 200 328 C 190 290 212 262 246 262 M 268 328 V 280"

        # ---- the head, turned to us: two ears, two eyes, a nose, a level mouth

        [[shape]]
        like = "cut"
        d = "M 212 122 L 214 70 L 244 92 C 256 88 270 88 282 92 L 312 70 L 314 122 C 316 152 294 172 263 172 C 232 172 210 152 212 122 Z"
        color = "coal"
        edge = true

        [[shape]]                  # inside the ears
        like = "cut"
        d = "M 222 106 L 223 86 L 237 97 Z M 304 106 L 303 86 L 289 97 Z"
        color = "peony"
        stroke_width = 3

        [[shape]]                  # eyes, each with a slit and a lid across its top
        kind = "disc"
        each = 2
        color = "sun"
        stroke = "line"
        stroke_width = 3
        at = ["= 43 + i * 40", -76]
        size = 21

        [[shape]]
        kind = "rect"
        each = 2
        radius = 1
        color = "line"
        at = ["= 43 + i * 40", -75]
        size = [4, 14]

        [[shape]]
        like = "fine"
        d = "M 230 113 H 256 M 270 113 H 296"

        [[shape]]                  # nose
        like = "cut"
        d = "M 255 138 H 271 L 263 148 Z"
        color = "peony"
        stroke_width = 3

        [[shape]]                  # mouth: a drop from the nose and a level line
        like = "fine"
        stroke_width = 3
        d = "M 263 149 V 156 M 254 157 H 272"

        [[shape]]                  # whiskers, three a side
        like = "mark"
        each = 6
        at = ["= 63 + (floor(i / 3) * 2 - 1) * 46", "= -50 + (mod(i, 3) - 1) * 8"]
        tilt = "= 90 + (floor(i / 3) * 2 - 1) * (mod(i, 3) - 1) * 12"
        size = [3, 34]

        # ---- coat: ticks down the back, and round the tail

        [[shape]]
        like = "mark"
        each = 5
        at = ["= -44 + i * 15", "= 36 - i * 14 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= 48 + (rand(i, 2) - 0.5) * 18"
        size = [3, 13]

        [[shape]]
        like = "mark"
        each = 4
        at = ["= -92 + i * 22", "= 86 + i * 9"]
        tilt = "= -30 + i * 14"
        size = [3, 11]

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the tail, the body with its bib, the turned head with two eyes, a nose and a flat mouth
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 16 44 C 6 45 2 39 4 33 C 5 31 8 31 8 33 C 7 38 11 41 16 41 Z"
        color = "coal"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        id = "body"
        d = "M 30 22 C 38 22 41 27 41 34 V 44 H 15 C 9 44 7 36 10 30 C 13 25 20 22 30 22 Z"
        color = "coal"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 27 23 C 32 27 37 27 41 24 V 40 C 36 38 29 33 27 23 Z"
        color = "hide"
        stroke_width = "detail"
        clip = "body"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 22 11 L 23 4 L 28 8 C 30 7 34 7 36 8 L 41 4 L 42 11 C 43 18 39 23 32 23 C 25 23 21 18 22 11 Z"
        color = "coal"
        edge = true

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "sun"
        at = ["= 4 + i * 8", -10.5]
        size = 3.5

        [[form.small.shape]]
        kind = "disc"
        color = "peony"
        at = [8, -6.5]
        size = 2.5

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke = "cream"
        stroke_width = 1
        cap = "round"
        d = "M 29.5 20 H 34.5"

        [form.mark]                # for a use under 32 px: the silhouette with its ears, the bib and two eyes
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 8 22 C 3 22.5 1 19.5 2 16.5 C 2.5 15.5 4 15.5 4 16.5 C 3.5 19 5.5 20.5 8 20.5 Z"
        color = "coal"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        id = "body"
        d = "M 15 11.5 C 19 11.5 21 14 21 17 V 22 H 7.5 C 4.5 22 3.5 18 5 15 C 6.5 12.5 10 11.5 15 11.5 Z"
        color = "coal"
        edge = true

        [[form.mark.shape]]
        kind = "path"
        box = [24, 24]
        at = [0, 0]
        size = [24, 24]
        d = "M 13.5 12 C 16 14 19 14 21 12.5 V 20 C 18 19 14.5 16.5 13.5 12 Z"
        color = "hide"
        clip = "body"

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 11 6 L 11.5 2 L 14.5 4.5 C 15.5 4 17.5 4 18.5 4.5 L 21.5 2 L 22 6 C 22.5 10 20 12 16.5 12 C 13 12 10.5 10 11 6 Z"
        color = "coal"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "sun"
        at = ["= 2.5 + i * 4", -5]
        size = 2
        """

    static let laptop = """
        about = "a laptop in the Carved manner: a bare case open to us, a cobalt screen with the compass star on it, and keys struck in two rows"
        label = "laptop"
        height = 174               # its drawn height, the lid's top to the base's foot, in its 260 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [260, 260]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [260, 260]

        [template.mark]            # one struck mark, repeated with `each`, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        [template.star]            # the compass star, the manner's one ornament
        kind = "path"
        box = [60, 60]
        d = "M 30 0 L 37 23 L 60 30 L 37 37 L 30 60 L 23 37 L 0 30 L 23 23 Z"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"

        # ---- the lid, bare, its screen painted; the light edge follows the case

        [[shape]]
        like = "cut"
        d = "M 44 40 H 216 Q 228 40 228 52 V 168 H 32 V 52 Q 32 40 44 40 Z"
        color = "hide"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 48 56 H 212 V 154 H 48 Z"
        color = "cobalt"
        stroke_width = "detail"

        [[shape]]
        like = "star"
        at = [0, -25]
        size = [56, 56]

        # ---- the base, bare, with its keys

        [[shape]]
        like = "cut"
        d = "M 10 168 H 250 L 240 206 Q 238 214 228 214 H 32 Q 22 214 20 206 Z"
        color = "hide"
        edge = true

        [[shape]]
        like = "mark"
        each = 18
        at = ["= -80 + mod(i, 9) * 20", "= 50 + floor(i / 9) * 14 + (rand(i, 1) - 0.5) * 2"]
        tilt = "= (rand(i, 2) - 0.5) * 12"
        size = [12, 5]

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the case, the screen with its star, the base
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 10 9 H 38 Q 40 9 40 11 V 31 H 8 V 11 Q 8 9 10 9 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 12.5 13.5 H 35.5 V 27 H 12.5 Z"
        color = "cobalt"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "star"
        at = [0, -3.8]
        size = [11, 11]

        [[form.small.shape]]
        like = "small-cut"
        d = "M 3 31 H 45 L 43 38 Q 42.5 40 40.5 40 H 7.5 Q 5.5 40 5 38 Z"
        color = "hide"
        edge = true

        [form.mark]                # for a use under 32 px: a painted screen on a bare base, a dot for the star
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 5 4.5 H 19 V 15.5 H 5 Z"
        color = "cobalt"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 2 15.5 H 22 L 21 19.5 H 3 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        color = "sun"
        at = [0, -2]
        size = 3.5
        """

    static let code = """
        about = "a code window in the Carved manner: a bare frame with three barn buttons, a coal screen of struck bars for lines of code, a sun keyword leading each, and a leaf prompt with its cursor"
        label = "code"
        height = 200               # its drawn height, the frame's, in its 260 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [260, 260]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [260, 260]

        [template.fine]            # detail inside an outline
        kind = "path"
        box = [260, 260]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [260, 260]

        [template.bar]             # a word of code: a struck bar, never a letter
        kind = "rect"
        radius = 3

        # ---- the frame, bare, with the light edge, and its buttons

        [[shape]]
        like = "cut"
        d = "M 20 30 H 240 Q 252 30 252 42 V 218 Q 252 230 240 230 H 20 Q 8 230 8 218 V 42 Q 8 30 20 30 Z"
        color = "hide"
        edge = true

        [[shape]]
        kind = "disc"
        each = 3
        color = "barn"
        stroke = "line"
        stroke_width = 3
        at = ["= -100 + i * 22", -82]
        size = 13

        # ---- the screen, and the code on it: a keyword, then the rest of the line

        [[shape]]
        like = "cut"
        d = "M 22 66 H 238 V 216 H 22 Z"
        color = "coal"
        stroke_width = "detail"

        [[shape]]
        like = "bar"
        each = 4
        color = "sun"
        at = ["= -74 + mod(i, 3) * 16", "= -44 + i * 24"]
        tilt = "= (rand(i, 2) - 0.5) * 5"
        size = [30, 7]

        [[shape]]
        like = "bar"
        each = 4
        color = "cream"
        at = ["= -51 + mod(i, 3) * 16 + (40 + rand(i, 1) * 50) / 2", "= -44 + i * 24"]
        tilt = "= (rand(i, 3) - 0.5) * 4"
        size = ["= 40 + rand(i, 1) * 50", 7]

        # ---- the prompt and its cursor

        [[shape]]
        like = "fine"
        d = "M 36 186 L 48 195 L 36 204"
        stroke = "leaf"
        stroke_width = 5

        [[shape]]
        like = "bar"
        color = "cream"
        at = [-66, 65]
        size = [12, 18]

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the frame, the screen and three lines of code, each a keyword and its rest
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 6 6 H 42 Q 45 6 45 9 V 42 Q 45 45 42 45 H 6 Q 3 45 3 42 V 9 Q 3 6 6 6 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 6 13 H 42 V 42 H 6 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "bar"
        each = 3
        radius = 1
        color = "sun"
        at = ["= -14 + mod(i, 2) * 3", "= -3 + i * 6"]
        size = [6, 2]

        [[form.small.shape]]
        like = "bar"
        each = 3
        radius = 1
        color = "cream"
        at = ["= -2 + mod(i, 2) * 3 + rand(i, 1) * 3", "= -3 + i * 6"]
        size = ["= 10 + rand(i, 1) * 6", 2]

        [form.mark]                # for a use under 32 px: the frame, the screen and two bars
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 4 3 H 20 Q 22 3 22 5 V 20 Q 22 22 20 22 H 4 Q 2 22 2 20 V 5 Q 2 3 4 3 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 4 7 H 20 V 20 H 4 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.mark.shape]]
        like = "bar"
        each = 2
        radius = 0.5
        color = "cream"
        at = ["= -3 + i * 2", "= 0 + i * 3.5"]
        size = ["= 7 - i * 2", 1.2]
        """

    static let robot = """
        about = "a robot in the Carved manner: plates and bolts, a bare head with the deadpan face and a grille, a cobalt body with a cream plate and a sun dial, an antenna with a barn tip"
        label = "robot"
        height = 237               # its drawn height, the antenna's tip to the feet, in its 260 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [260, 260]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [260, 260]

        [template.fine]            # detail inside an outline, and the face's lines
        kind = "path"
        box = [260, 260]
        stroke = "line"
        stroke_width = "detail"
        at = [0, 0]
        size = [260, 260]

        [template.mark]            # one struck mark, repeated with `each`, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        # ---- the antenna, and the bolts for ears

        [[shape]]
        like = "fine"
        d = "M 130 20 V 44"
        stroke_width = 5

        [[shape]]
        kind = "disc"
        color = "barn"
        stroke = "line"
        stroke_width = "detail"
        at = [0, -114]
        size = 18

        [[shape]]
        kind = "disc"
        each = 2
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = ["= -70 + i * 140", -46]
        size = 22

        # ---- arms and feet; the light edge follows the head, the body and the arms

        [[shape]]
        like = "cut"
        d = "M 26 140 H 46 V 204 H 26 Z M 214 140 H 234 V 204 H 214 Z"
        color = "hide"
        stroke_width = 5
        edge = true

        [[shape]]
        like = "cut"
        d = "M 78 222 H 112 V 244 H 78 Z M 148 222 H 182 V 244 H 148 Z"
        color = "coal"
        stroke_width = 5

        # ---- the head, bare: eyes under level brow plates, each with a lid line a third down, and the grille

        [[shape]]
        like = "cut"
        d = "M 74 44 H 186 Q 198 44 198 56 V 112 Q 198 124 186 124 H 74 Q 62 124 62 112 V 56 Q 62 44 74 44 Z"
        color = "hide"
        edge = true

        [[shape]]
        kind = "disc"
        each = 2
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = ["= -28 + i * 56", -54]
        size = 28

        [[shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -28 + i * 56", -54]
        size = 9

        [[shape]]
        like = "fine"
        d = "M 88 54 H 116 M 144 54 H 172 M 90 67 H 114 M 146 67 H 170"

        [[shape]]
        kind = "rect"
        radius = 3
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = [0, -24]
        size = [58, 15]

        [[shape]]
        like = "mark"
        each = 4
        at = ["= -18 + i * 12", -24]
        size = [3, 11]

        # ---- the body, painted, with a plate, a dial and two bolts

        [[shape]]
        like = "cut"
        d = "M 66 132 H 194 Q 206 132 206 144 V 214 Q 206 226 194 226 H 66 Q 54 226 54 214 V 144 Q 54 132 66 132 Z"
        color = "cobalt"
        edge = true

        [[shape]]
        like = "cut"
        d = "M 72 150 H 138 V 206 H 72 Z"
        color = "cream"
        stroke_width = "detail"

        [[shape]]
        like = "mark"
        each = 5
        at = ["= -48 + i * 11", "= 48 + (rand(i, 1) - 0.5) * 6"]
        tilt = "= (rand(i, 2) - 0.5) * 20"
        size = [4, "= 22 + rand(i, 3) * 16"]

        [[shape]]
        kind = "disc"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"
        at = [42, 34]
        size = 34

        [[shape]]                  # the dial's needle
        like = "mark"
        tilt = 35
        at = [45, 30]
        size = [4, 14]

        [[shape]]
        kind = "disc"
        each = 2
        color = "barn"
        stroke = "line"
        stroke_width = 3
        at = ["= 30 + i * 24", 72]
        size = 12

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: the head with its eyes and grille, the body with its plate, the arms, the feet and the antenna
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        fill = false
        stroke_width = "detail"
        d = "M 24 3 V 8"

        [[form.small.shape]]
        kind = "disc"
        color = "line"
        at = [0, -21]
        size = 3.5

        [[form.small.shape]]
        like = "small-cut"
        d = "M 5 28 H 9 V 39 H 5 Z M 39 28 H 43 V 39 H 39 Z"
        color = "hide"
        stroke_width = "detail"
        edge = true

        [[form.small.shape]]
        like = "small-cut"
        d = "M 14 43 H 21 V 47 H 14 Z M 27 43 H 34 V 47 H 27 Z"
        color = "coal"
        stroke_width = "detail"

        [[form.small.shape]]
        like = "small-cut"
        d = "M 14 8 H 34 Q 36 8 36 10 V 22 Q 36 24 34 24 H 14 Q 12 24 12 22 V 10 Q 12 8 14 8 Z"
        color = "hide"
        edge = true

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = ["= -5 + i * 10", -9]
        size = 6

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -5 + i * 10", -9]
        size = 2

        [[form.small.shape]]
        kind = "rect"
        radius = 1
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = [0, -3]
        size = [11, 3]

        [[form.small.shape]]
        like = "small-cut"
        d = "M 12 26 H 36 Q 38 26 38 28 V 42 Q 38 44 36 44 H 12 Q 10 44 10 42 V 28 Q 10 26 12 26 Z"
        color = "cobalt"
        edge = true

        [[form.small.shape]]
        kind = "rect"
        radius = 1
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = [-4, 11]
        size = [10, 10]

        [[form.small.shape]]
        kind = "disc"
        color = "cream"
        stroke = "line"
        stroke_width = "detail"
        at = [7, 11]
        size = 6

        [form.mark]                # for a use under 32 px: the head with dot eyes, the body, the arms and the antenna
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        fill = false
        stroke_width = 1
        d = "M 12 2 V 4"

        [[form.mark.shape]]
        kind = "disc"
        color = "line"
        at = [0, -10.5]
        size = 2

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 2.5 14 H 4.5 V 19.5 H 2.5 Z M 19.5 14 H 21.5 V 19.5 H 19.5 Z"
        color = "hide"
        stroke_width = 0.75
        edge = true

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 7 4 H 17 Q 18 4 18 5 V 11 Q 18 12 17 12 H 7 Q 6 12 6 11 V 5 Q 6 4 7 4 Z"
        color = "hide"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -2.5 + i * 5", -4]
        size = 2

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 13 H 18 Q 19 13 19 14 V 21 Q 19 22 18 22 H 6 Q 5 22 5 21 V 14 Q 5 13 6 13 Z"
        color = "cobalt"
        edge = true
        """

    static let chip = """
        about = "a chip in the Carved manner: a coal package with five bare pins a side, a stitch in sun just inside its edge, the compass star at its middle and a cream dot at its first pin"
        label = "chip"
        height = 186               # its drawn height, pin tip to pin tip, in its 260 box
        lines = "scale"            # its lines follow the use's size

        [params]

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [260, 260]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [260, 260]

        [template.star]            # the compass star, the manner's one ornament
        kind = "path"
        box = [60, 60]
        d = "M 30 0 L 37 23 L 60 30 L 37 37 L 30 60 L 23 37 L 0 30 L 23 23 Z"
        color = "sun"
        stroke = "line"
        stroke_width = "detail"

        # ---- pins, five a side, bare, behind the package

        [[shape]]
        kind = "rect"
        each = 20
        radius = 3
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = "= polar(78, floor(i / 5) * 90) + polar((mod(i, 5) - 2) * 22, floor(i / 5) * 90 + 90)"
        tilt = "= floor(i / 5) * 90 + 90"
        size = [11, 30]

        # ---- the package, painted, with the light edge, its stitch and its star

        [[shape]]
        like = "cut"
        d = "M 70 62 H 190 Q 198 62 198 70 V 190 Q 198 198 190 198 H 70 Q 62 198 62 190 V 70 Q 62 62 70 62 Z"
        color = "coal"
        edge = true

        [[shape]]                  # the stitch, in sun on the coal, left out when it is drawn small
        like = "cut"
        fill = false
        stroke = "sun"
        stroke_width = 3
        dash = [9, 8]
        cap = "round"
        shed_below = 120
        d = "M 80 80 H 180 V 180 H 80 Z"

        [[shape]]
        like = "star"
        at = [0, 0]
        size = [58, 58]

        [[shape]]
        kind = "disc"
        color = "cream"
        at = [-38, -38]
        size = 9

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [form.small]               # for a use under 80 px: three pins a side, the package, the star and the dot
        height = 48
        under = 80

        [[form.small.shape]]
        kind = "rect"
        each = 12
        radius = 1
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = "= polar(19, floor(i / 3) * 90) + polar((mod(i, 3) - 1) * 9, floor(i / 3) * 90 + 90)"
        tilt = "= floor(i / 3) * 90 + 90"
        size = [4, 8]

        [[form.small.shape]]
        like = "small-cut"
        d = "M 11 10 H 37 Q 39 10 39 12 V 36 Q 39 38 37 38 H 11 Q 9 38 9 36 V 12 Q 9 10 11 10 Z"
        color = "coal"
        edge = true

        [[form.small.shape]]
        like = "star"
        at = [0, 0]
        size = [14, 14]

        [[form.small.shape]]
        kind = "disc"
        color = "cream"
        at = [-9, -9]
        size = 2.5

        [form.mark]                # for a use under 32 px: two pins a side, the package and the star
        height = 24
        under = 32

        [[form.mark.shape]]
        kind = "rect"
        each = 8
        radius = 0.5
        color = "hide"
        stroke = "line"
        stroke_width = 0.75
        at = "= polar(9.5, floor(i / 2) * 90) + polar((mod(i, 2) - 0.5) * 5, floor(i / 2) * 90 + 90)"
        tilt = "= floor(i / 2) * 90 + 90"
        size = [2, 4]

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 6 5 H 18 Q 19 5 19 6 V 18 Q 19 19 18 19 H 6 Q 5 19 5 18 V 6 Q 5 5 6 5 Z"
        color = "coal"
        edge = true

        [[form.mark.shape]]
        kind = "path"
        box = [60, 60]
        d = "M 30 0 L 37 23 L 60 30 L 37 37 L 30 60 L 23 37 L 0 30 L 23 23 Z"
        color = "sun"
        at = [0, 0]
        size = [8, 8]
        """

    // The glyphs: signs and emoji, each the silhouette of one thing, drawn so that more can be made in their shape.
    // Each takes its paint through `paint`, a scene's `with = { paint = "cobalt" }`.

    static let arrow = """
        about = "an arrow in the Carved manner, pointing right: its bare silhouette with marks struck along the shaft; a use tilts it to point elsewhere, and `paint` paints it"
        label = "arrow"
        height = 120               # its drawn height, the head's, in its 200 box
        lines = "scale"            # its lines follow the use's size

        [params]
        paint = "hide"             # the arrow's paint; "hide" leaves it bare

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [200, 200]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [200, 200]

        [template.mark]            # one struck mark, repeated with `each`, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "line"
        shed_below = 120

        [template.small-cut]       # the small form's outline, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [[shape]]                  # the arrow, with the light edge
        like = "cut"
        d = "M 20 75 H 115 V 40 L 185 100 L 115 160 V 125 H 20 Z"
        color = "$paint"
        edge = true

        [[shape]]                  # marks struck along the shaft
        like = "mark"
        each = 4
        at = ["= -66 + i * 22", "= (rand(i, 1) - 0.5) * 6"]
        tilt = "= (rand(i, 2) - 0.5) * 16"
        size = [4, 22]

        [form.small]               # for a use under 80 px: the silhouette alone
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 5 18 H 28 V 9 L 44 24 L 28 39 V 30 H 5 Z"
        color = "$paint"
        edge = true

        [form.mark]                # for a use under 32 px
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 2.5 9 H 14 V 4.5 L 22 12 L 14 19.5 V 15 H 2.5 Z"
        color = "$paint"
        edge = true
        """

    static let check = """
        about = "a check in the Carved manner, the sign for yes: a tube of leaf paint in a bare ring; `paint` paints the tube"
        label = "check"
        height = 190               # its drawn height, the ring's, in its 200 box
        lines = "scale"            # its lines follow the use's size

        [params]
        paint = "leaf"             # the tube's paint

        [template.tube]            # a thin part: a wide cut line with paint down its middle
        kind = "path"
        fill = false
        cap = "round"
        stroke = "line"
        at = [0, 0]

        [[shape]]                  # the ring, bare, with the light edge
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 190

        [[shape]]                  # the check, a tube
        like = "tube"
        box = [200, 200]
        size = [200, 200]
        stroke_width = 26
        core = "$paint"
        core_width = 12
        d = "M 55 102 L 88 135 L 148 65"

        [form.small]               # for a use under 80 px: the ring and the tube
        height = 48
        under = 80

        [[form.small.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 44

        [[form.small.shape]]
        like = "tube"
        box = [48, 48]
        size = [48, 48]
        stroke_width = 5
        core = "$paint"
        core_width = 2.5
        d = "M 13 24.5 L 21 32.5 L 35 16"

        [form.mark]                # for a use under 32 px
        height = 24
        under = 32

        [[form.mark.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 22

        [[form.mark.shape]]
        like = "tube"
        box = [24, 24]
        size = [24, 24]
        stroke_width = 3
        core = "$paint"
        core_width = 1.5
        d = "M 6.5 12.5 L 10.5 16.5 L 17.5 8"
        """

    static let cross = """
        about = "a cross in the Carved manner, the sign for no: a tube of barn paint in a bare ring; `paint` paints the tube"
        label = "cross"
        height = 190               # its drawn height, the ring's, in its 200 box
        lines = "scale"            # its lines follow the use's size

        [params]
        paint = "barn"             # the tube's paint

        [template.tube]            # a thin part: a wide cut line with paint down its middle
        kind = "path"
        fill = false
        cap = "round"
        stroke = "line"
        at = [0, 0]

        [[shape]]                  # the ring, bare, with the light edge
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 190

        [[shape]]                  # the cross, two tubes
        like = "tube"
        box = [200, 200]
        size = [200, 200]
        stroke_width = 26
        core = "$paint"
        core_width = 12
        d = "M 65 65 L 135 135 M 135 65 L 65 135"

        [form.small]               # for a use under 80 px: the ring and the tubes
        height = 48
        under = 80

        [[form.small.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 44

        [[form.small.shape]]
        like = "tube"
        box = [48, 48]
        size = [48, 48]
        stroke_width = 5
        core = "$paint"
        core_width = 2.5
        d = "M 15 15 L 33 33 M 33 15 L 15 33"

        [form.mark]                # for a use under 32 px
        height = 24
        under = 32

        [[form.mark.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 22

        [[form.mark.shape]]
        like = "tube"
        box = [24, 24]
        size = [24, 24]
        stroke_width = 3
        core = "$paint"
        core_width = 1.5
        d = "M 7.5 7.5 L 16.5 16.5 M 16.5 7.5 L 7.5 16.5"
        """

    static let heart = """
        about = "a heart in the Carved manner, an emoji: a barn heart with a bare highlight and marks struck down one lobe; `paint` paints it"
        label = "heart"
        height = 160               # its drawn height, in its 200 box
        lines = "scale"            # its lines follow the use's size

        [params]
        paint = "barn"             # the heart's paint

        [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
        kind = "path"
        box = [200, 200]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [200, 200]

        [template.mark]            # one struck mark, repeated with `each`, in cream on the paint, left out when it is drawn small
        kind = "rect"
        radius = 2
        color = "cream"
        shed_below = 120

        [template.small-cut]       # the small form's outline or part, in its 48 px box
        kind = "path"
        box = [48, 48]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [48, 48]

        [template.mark-cut]        # the mark form's, in its 24 px box
        kind = "path"
        box = [24, 24]
        stroke = "line"
        stroke_width = "line"
        at = [0, 0]
        size = [24, 24]

        [[shape]]                  # the heart, with the light edge
        like = "cut"
        d = "M 100 180 C 60 150 15 115 15 70 C 15 40 40 20 65 20 C 82 20 95 30 100 42 C 105 30 118 20 135 20 C 160 20 185 40 185 70 C 185 115 140 150 100 180 Z"
        color = "$paint"
        edge = true

        [[shape]]                  # the highlight, bare
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = [-40, -42]
        size = 24

        [[shape]]                  # marks struck down the far lobe
        like = "mark"
        each = 4
        at = ["= 44 + i * 5", "= -34 + i * 15 + (rand(i, 1) - 0.5) * 4"]
        tilt = "= 34 + (rand(i, 2) - 0.5) * 16"
        size = [4, 16]

        [form.small]               # for a use under 80 px: the heart and its highlight
        height = 48
        under = 80

        [[form.small.shape]]
        like = "small-cut"
        d = "M 24 43 C 14 36 4 27 4 17 C 4 10 10 5 16 5 C 20 5 23 7.5 24 10 C 25 7.5 28 5 32 5 C 38 5 44 10 44 17 C 44 27 34 36 24 43 Z"
        color = "$paint"
        edge = true

        [[form.small.shape]]
        kind = "disc"
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = [-9, -10]
        size = 5

        [form.mark]                # for a use under 32 px
        height = 24
        under = 32

        [[form.mark.shape]]
        like = "mark-cut"
        d = "M 12 21.5 C 7 18 2 13.5 2 8.5 C 2 5 5 2.5 8 2.5 C 10 2.5 11.5 3.75 12 5 C 12.5 3.75 14 2.5 16 2.5 C 19 2.5 22 5 22 8.5 C 22 13.5 17 18 12 21.5 Z"
        color = "$paint"
        edge = true

        [[form.mark.shape]]
        kind = "disc"
        color = "hide"
        at = [-4.5, -5]
        size = 2.5
        """

    static let face = """
        about = "a face in the Carved manner, the manner's emoji: a sun disc with the deadpan face, bare eyes under their lids, one brow up and a mouth turned at one end; `paint` paints the disc"
        label = "face"
        height = 190               # its drawn height, the disc's, in its 200 box
        lines = "scale"            # its lines follow the use's size

        [params]
        paint = "sun"              # the disc's paint

        [template.fine]            # the face's lines
        kind = "path"
        fill = false
        stroke = "line"
        stroke_width = "detail"
        cap = "round"
        at = [0, 0]

        [[shape]]                  # the disc, with the light edge
        kind = "disc"
        color = "$paint"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 190

        [[shape]]                  # eyes, bare, each a dot under its lid
        kind = "disc"
        each = 2
        color = "hide"
        stroke = "line"
        stroke_width = "detail"
        at = ["= -32 + i * 64", -18]
        size = 32

        [[shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -32 + i * 64", -16]
        size = 10

        [[shape]]                  # the lids, the brows, one up, and the mouth turned at one end
        like = "fine"
        box = [200, 200]
        size = [200, 200]
        d = "M 52 76 H 84 M 116 76 H 148 M 50 58 L 84 54 M 116 50 L 150 44 M 72 140 H 118 Q 134 140 140 126"

        [form.small]               # for a use under 80 px: the disc, dot eyes, brows and a flat mouth
        height = 48
        under = 80

        [[form.small.shape]]
        kind = "disc"
        color = "$paint"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 44

        [[form.small.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -7 + i * 14", -5]
        size = 4

        [[form.small.shape]]
        like = "fine"
        box = [48, 48]
        size = [48, 48]
        d = "M 13 14 H 20 M 28 13 L 35 11.5 M 17 32 H 31"

        [form.mark]                # for a use under 32 px: the disc and two dot eyes
        height = 24
        under = 32

        [[form.mark.shape]]
        kind = "disc"
        color = "$paint"
        stroke = "line"
        stroke_width = "line"
        edge = true
        at = [0, 0]
        size = 22

        [[form.mark.shape]]
        kind = "disc"
        each = 2
        color = "line"
        at = ["= -3.5 + i * 7", -2.5]
        size = 2.2
        """
}
