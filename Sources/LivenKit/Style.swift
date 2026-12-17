import AppKit

/// The look every scene is drawn in: the ground, the palette, the shadow, the timing and the type. A style is a TOML
/// file (`styles/overture/<name>.toml` in vids) or a look of a style folder (`StyleFolder`), as the carried looks
/// are, files in the engine's bundle; a scene names one and may override any key of it under `[style]`. The values
/// written here are `tug`'s, and the ones a style file leaves out.
public struct Style {
    public struct Ground {
        public var color = "#16181c"
        public var line = "#32353a"
        /// "grid", "dots", "plain", or "none" for no ground at all (the frames stay transparent).
        public var pattern = "grid"
        public var pitch = 48.0
        public var lineAlpha = 0.6
        public var lineWidth = 1.0
        /// A second color: the ground runs from `color` at the top to this at the bottom.
        public var to: String?
        /// The style's other ground, `second`, and the line its pattern is ruled in on it, `second_line`: a
        /// scene takes it with `use = "second"` in its `[style.ground]`. `first` is the ground's color as written,
        /// whichever of the two `color` now is.
        public var second: String?
        public var secondLine: String?
        public var first = "#16181c"
        /// Which ground is drawn, `first` or `second`.
        public var use = "first"
    }
    public struct Shadow {
        /// How far the shadow stands to the right, in px; 0, straight down, by default.
        public var dx = 0.0
        public var dy = -10.0
        public var blur = 30.0
        public var alpha = 0.55
    }
    public struct Motion {
        public var flight = 0.4     // a shape's flight in, ending at its `land`
        public var tuck = 0.5       // a shape's trip onto its cell
        public var clear = 0.4      // the ground's fade, from the clear
        public var move = 0.3       // a move between two poses
        public var spin = 3.0       // a shape takes off at this many times its resting tilt
        public var jaunt = 0.0      // how far past true a thing moves, 0 to 2, where neither it nor its movie sets one
        /// The carriage every thing in the style takes while a named move moves it and it writes none of its own:
        /// behavior uses, each a name or a table with `use`.
        public var carriage: [Any] = []
    }
    /// The hand a look draws in: the line an outline is drawn with, the detail inside it, the fine line a small thing's
    /// outline takes where the line would fill its parts in, the light edge behind it
    /// and the edge's offset, at `height` (the large register), and the same at smaller heights in `sizes`. Between
    /// two heights a value is read linearly, and past the ends it holds. A style's `[drawing]` table writes over
    /// these values key by key, and its `[[drawing.size]]` rows replace the rows here whole.
    public struct Drawing: Equatable {
        /// The values at a height below `Drawing.height`. A row that leaves out `detail`, `fine`, `edge` or `edgeOffset` has
        /// its line times the top-level value over the top-level line; one that leaves out `edgeTone` has the
        /// top-level tone.
        public struct Row: Equatable {
            public var height: Double
            public var line: Double
            public var detail: Double?
            public var fine: Double?
            public var edge: Double?
            public var edgeOffset: [Double]?
            public var edgeTone: Double?
            public init(height: Double, line: Double, detail: Double? = nil, fine: Double? = nil, edge: Double? = nil, edgeOffset: [Double]? = nil, edgeTone: Double? = nil) {
                self.height = height; self.line = line; self.detail = detail; self.fine = fine; self.edge = edge; self.edgeOffset = edgeOffset; self.edgeTone = edgeTone
            }
        }
        /// What a width is read for.
        public enum Column { case line, detail, fine, edge, edgeTone }

        public var height = 240.0
        public var line = 6.0
        public var detail = 4.0
        /// The line a small thing's outline takes, lighter than `detail`: a ring's wall or a jaw narrower than about
        /// twice the line would be filled in by it.
        public var fine = 3.0
        public var edge = 4.0
        public var edgeOffset = [3.0, 3.5]
        /// The light edge's opacity, 0 to 1: dimmer as a thing shrinks, since a thin bright edge reads hot.
        public var edgeTone = 1.0
        /// How far a moving outline strays, in pixels at `height`: 0, the default, is none. An outline is true at
        /// rest and redrawn by a hand while its thing moves, turns or scales, the more the faster, up to this value.
        public var wobble = 0.0
        public var sizes = [
            Row(height: 96, line: 4, edge: 2.5, edgeOffset: [2, 2.5], edgeTone: 0.85),
            Row(height: 48, line: 1.5, edge: 1, edgeOffset: [0.75, 1], edgeTone: 0.7),
            Row(height: 24, line: 1, edge: 0.75, edgeOffset: [0.5, 0.75], edgeTone: 0.6),
        ]

        public init() {}

        /// The value of `column` at the height `h`: linear between the two heights about it, and held past the ends.
        public func value(_ column: Column, at h: Double) -> Double {
            read(at: h) { top, row in
                switch column {
                case .line: return row?.line ?? top.line
                case .detail: return row.map { $0.detail ?? $0.line * top.detail / top.line } ?? top.detail
                case .fine: return row.map { $0.fine ?? $0.line * top.fine / top.line } ?? top.fine
                case .edge: return row.map { $0.edge ?? $0.line * top.edge / top.line } ?? top.edge
                case .edgeTone: return row.map { $0.edgeTone ?? top.edgeTone } ?? top.edgeTone
                }
            }
        }

        public func line(at h: Double) -> Double { value(.line, at: h) }
        public func detail(at h: Double) -> Double { value(.detail, at: h) }
        public func fine(at h: Double) -> Double { value(.fine, at: h) }
        public func edge(at h: Double) -> Double { value(.edge, at: h) }
        public func edgeTone(at h: Double) -> Double { value(.edgeTone, at: h) }

        /// The light edge's offset at the height `h`, read component by component as `value(_:at:)` reads a width.
        public func edgeOffset(at h: Double) -> [Double] {
            (0..<2).map { i in
                read(at: h) { top, row in row.map { r in (r.edgeOffset ?? top.edgeOffset.map { r.line * $0 / top.line })[i] } ?? top.edgeOffset[i] }
            }
        }

        /// `pick` read at each height there is a value at, the top's as a nil row, then laid between the two about `h`.
        private func read(at h: Double, _ pick: (Drawing, Row?) -> Double) -> Double {
            let points = ([(height, pick(self, nil))] + sizes.map { ($0.height, pick(self, $0)) }).sorted { $0.0 < $1.0 }
            guard let low = points.first, let high = points.last else { return pick(self, nil) }
            if h <= low.0 { return low.1 }
            if h >= high.0 { return high.1 }
            for (a, b) in zip(points, points.dropFirst()) where h <= b.0 {
                return a.1 + (b.1 - a.1) * (h - a.0) / (b.0 - a.0)
            }
            return high.1
        }

        /// This drawing with `t`, a `[drawing]` table, written over it.
        init(_ t: Table, over base: Drawing) throws {
            self = base
            try t.only(["height", "line", "detail", "fine", "edge", "edge_offset", "edge_tone", "wobble", "size"])
            height = try Drawing.positive(t, "height") ?? height
            line = try Drawing.positive(t, "line") ?? line
            detail = try Drawing.positive(t, "detail") ?? detail
            fine = try Drawing.positive(t, "fine") ?? fine
            edge = try Drawing.positive(t, "edge") ?? edge
            edgeOffset = try Drawing.offset(t) ?? edgeOffset
            edgeTone = try Drawing.tone(t) ?? edgeTone
            wobble = try Drawing.nonNegative(t, "wobble") ?? wobble
            if t.has("size") {
                sizes = try t.tables("size").map { r in
                    try r.only(["height", "line", "detail", "fine", "edge", "edge_offset", "edge_tone"])
                    return Row(height: try r.require("height", try Drawing.positive(r, "height")),
                               line: try r.require("line", try Drawing.positive(r, "line")),
                               detail: try Drawing.positive(r, "detail"), fine: try Drawing.positive(r, "fine"), edge: try Drawing.positive(r, "edge"), edgeOffset: try Drawing.offset(r),
                               edgeTone: try Drawing.tone(r))
                }
            }
            var seen: Set<Double> = []
            for (i, row) in sizes.enumerated() {
                let at = "`\(t.path).size[\(i)].height`"
                guard row.height < height else {
                    throw LivenError("\(at) is \(Drawing.shown(row.height)), not below `\(t.path).height` (\(Drawing.shown(height))): a row is a smaller size")
                }
                guard seen.insert(row.height).inserted else { throw LivenError("\(at) is \(Drawing.shown(row.height)), the height of another row: a size has one row") }
            }
        }

        private static func positive(_ t: Table, _ key: String) throws -> Double? {
            guard let v = try t.number(key) else { return nil }
            guard v > 0 else { throw LivenError("\(t.here(key)) is more than 0, in pixels" + t.note(key)) }
            return v
        }

        private static func nonNegative(_ t: Table, _ key: String) throws -> Double? {
            guard let v = try t.number(key) else { return nil }
            guard v >= 0 else { throw LivenError("\(t.here(key)) is how far a moving outline strays, in pixels, not below 0" + t.note(key)) }
            return v
        }

        private static func offset(_ t: Table) throws -> [Double]? {
            guard let v = try t.numbers("edge_offset", count: [2]) else { return nil }
            guard v.allSatisfy({ $0 >= 0 }) else { throw LivenError("\(t.here("edge_offset")) is right and down in pixels, neither below 0" + t.note("edge_offset")) }
            return v
        }

        private static func tone(_ t: Table) throws -> Double? {
            guard let v = try t.number("edge_tone") else { return nil }
            guard v >= 0, v <= 1 else { throw LivenError("\(t.here("edge_tone")) is the light edge's opacity, 0 to 1" + t.note("edge_tone")) }
            return v
        }

        static func shown(_ x: Double) -> String { x == x.rounded() && abs(x) < 1e15 ? String(Int(x)) : "\(x)" }

        /// The table as a style file writes it: `[drawing]`, then each `[[drawing.size]]` row with what it states,
        /// each number written by `number`.
        public func lines(_ number: (Double) -> String) -> [String] {
            func pair(_ p: [Double]) -> String { "[" + p.map(number).joined(separator: ", ") + "]" }
            var out = ["[drawing]", "height = \(number(height))", "line = \(number(line))", "detail = \(number(detail))",
                       "fine = \(number(fine))", "edge = \(number(edge))", "edge_offset = \(pair(edgeOffset))", "edge_tone = \(number(edgeTone))"]
            if wobble != 0 { out.append("wobble = \(number(wobble))") }
            for row in sizes {
                out += ["", "[[drawing.size]]", "height = \(number(row.height))", "line = \(number(row.line))"]
                if let d = row.detail { out.append("detail = \(number(d))") }
                if let f = row.fine { out.append("fine = \(number(f))") }
                if let e = row.edge { out.append("edge = \(number(e))") }
                if let o = row.edgeOffset { out.append("edge_offset = \(pair(o))") }
                if let tone = row.edgeTone { out.append("edge_tone = \(number(tone))") }
            }
            return out
        }
    }

    /// A use's label, `[label]`: how the cast member's `label` word is set (`case`), its tracking, the role or hex it is
    /// painted in and the one it is painted in on the style's second ground, the least drawn height a label is drawn
    /// at, and the type's height in the frame by the use's drawn height, its rows read linearly between and held past
    /// the ends, as `[drawing]`'s are.
    public struct Label: Equatable {
        /// How the word is set: in capitals, small letters, title case, or as written.
        public enum Case: String, Equatable, CaseIterable { case upper, lower, title, none }

        public var wordCase = Case.upper
        public var tracking = 180.0
        public var color = "letter"
        /// The role or hex the label is painted in on the style's second ground, where it names one; `color` there
        /// when nil. A ground light and a ground dark hold no one color that reads on both.
        public var second: String?
        /// The label's color as written, whichever of the two `color` now is, as the ground's `first` is its own.
        public var first = "letter"
        public var least = 96.0
        /// The type's height by the drawn height, `(height, type)`.
        public var sizes: [(height: Double, type: Double)] = [(240, 19), (96, 10)]

        public init() {}

        public static func == (a: Label, b: Label) -> Bool {
            a.wordCase == b.wordCase && a.tracking == b.tracking && a.color == b.color && a.second == b.second && a.least == b.least
                && a.sizes.map(\.height) == b.sizes.map(\.height) && a.sizes.map(\.type) == b.sizes.map(\.type)
        }

        /// The type's height in the frame for a use drawn `h` tall.
        public func type(at h: Double) -> Double {
            let points = sizes.sorted { $0.height < $1.height }
            guard let low = points.first, let high = points.last else { return 10 }
            if h <= low.height { return low.type }
            if h >= high.height { return high.type }
            for (a, b) in zip(points, points.dropFirst()) where h <= b.height {
                return a.type + (b.type - a.type) * (h - a.height) / (b.height - a.height)
            }
            return high.type
        }

        /// The word as the label sets it.
        public func set(_ word: String) -> String {
            switch wordCase {
            case .upper: return word.uppercased()
            case .lower: return WordCase.lower.apply(word)
            case .title: return WordCase.title.apply(word)
            case .none: return word
            }
        }

        /// This label with `t`, a `[label]` table, written over it.
        init(_ t: Table, over base: Label) throws {
            self = base
            try t.only(["case", "tracking", "color", "second", "least", "size"])
            if let c = try t.string("case") {
                guard let read = Case(rawValue: c) else {
                    throw LivenError("\(t.here("case")) is how the label's word is set: one of upper, lower, title and none, not `\(c)`")
                }
                wordCase = read
            }
            tracking = try t.number("tracking") ?? tracking
            color = try t.string("color") ?? color
            first = color
            second = try t.string("second") ?? second
            if let l = try t.number("least") {
                guard l >= 0 else { throw LivenError("\(t.here("least")) is the least drawn height a label is drawn at, in pixels, not below 0") }
                least = l
            }
            if t.has("size") {
                let rows = try t.tables("size")
                guard !rows.isEmpty else { throw LivenError("\(t.here("size")) holds at least one row, a `height` and its `type`") }
                var seen: Set<Double> = []
                sizes = try rows.enumerated().map { i, r in
                    try r.only(["height", "type"])
                    func positive(_ key: String) throws -> Double {
                        let v = try r.require(key, try r.number(key))
                        guard v > 0 else { throw LivenError("\(r.here(key)) is more than 0, in pixels") }
                        return v
                    }
                    let height = try positive("height"), type = try positive("type")
                    guard seen.insert(height).inserted else {
                        throw LivenError("`\(t.path).size[\(i)].height` is \(Drawing.shown(height)), the height of another row: a size has one row")
                    }
                    return (height, type)
                }
            }
        }

        /// The table as a style file writes it: `[label]` and each `[[label.size]]` row, each number by `number`, its
        /// `color` the one written, so a style read on its second ground writes the file it was read from.
        public func lines(_ number: (Double) -> String) -> [String] {
            var out = ["[label]", "case = \"\(wordCase.rawValue)\"", "tracking = \(number(tracking))", "color = \"\(first)\""]
            if let second { out.append("second = \"\(second)\"") }
            out.append("least = \(number(least))")
            for row in sizes { out += ["", "[[label.size]]", "height = \(number(row.height))", "type = \(number(row.type))"] }
            return out
        }
    }

    /// The paints a diagram or a chart is drawn in, `[pen]`: by palette role or hex, a layer's band, a cell, a
    /// crossing's chip, the texts on each, the rule between a band's label and its cells, the connectors and the
    /// tube down them, the outline a box is cut with; whether boxes and connectors cast the light edge and the
    /// style's shadow; and the four tones, the accent and the eight series colors. The defaults are `tug`'s, so a
    /// look with no `[pen]` of its own draws a diagram in them.
    public struct Pen: Equatable {
        public var band = "#24272d"
        public var cell = "white"
        public var chip = "white"
        public var name = "white"
        public var sub = "gray"
        public var text = "ink"
        public var cellSub = "#5b616b"
        /// None draws no rule; a file writes it `none`.
        public var rule: String? = "#3a3f47"
        public var connector = "gray"
        /// A narrower line down each connector, a tube; none draws none.
        public var core: String?
        /// The role boxes are stroked in; none strokes them not at all.
        public var outline: String?
        public var edge = false
        public var shadow = false
        public var good = "green"
        public var bad = "red"
        public var caution = "amber"
        public var outside = "#3a3f47"
        public var accent = "blue"
        public var series = ["blue", "amber", "green", "pink", "teal", "violet", "orange", "red"]

        public init() {}

        /// The keys a `[pen]` table may write, in the order a style file writes them.
        static let keys = ["band", "cell", "chip", "name", "sub", "text", "cell_sub", "rule", "connector", "core", "outline",
                           "edge", "shadow", "good", "bad", "caution", "outside", "accent", "series"]

        /// This pen with `t`, a `[pen]` table, written over it, each color it then names one `style` has.
        init(_ t: Table, over base: Pen, style: Style) throws {
            self = base
            try t.only(Pen.keys)
            band = try t.string("band") ?? band
            cell = try t.string("cell") ?? cell
            chip = try t.string("chip") ?? chip
            name = try t.string("name") ?? name
            sub = try t.string("sub") ?? sub
            text = try t.string("text") ?? text
            cellSub = try t.string("cell_sub") ?? cellSub
            // `none` names no color: a look that draws no rule, no tube or no outline over a pen that has one.
            func optional(_ key: String, _ base: String?) throws -> String? {
                guard let v = try t.string(key) else { return base }
                return v == "none" ? nil : v
            }
            rule = try optional("rule", rule)
            connector = try t.string("connector") ?? connector
            core = try optional("core", core)
            outline = try optional("outline", outline)
            edge = try t.bool("edge", or: edge)
            shadow = try t.bool("shadow", or: shadow)
            good = try t.string("good") ?? good
            bad = try t.string("bad") ?? bad
            caution = try t.string("caution") ?? caution
            outside = try t.string("outside") ?? outside
            accent = try t.string("accent") ?? accent
            if let v = t.values["series"] {
                guard let list = v as? [Any], list.count == 8, list.allSatisfy({ $0 is String }) else {
                    throw LivenError("\(t.here("series")) is the eight series colors, a list of eight roles or hex colors")
                }
                series = list.map { $0 as! String }
            }
            for (key, role) in roles {
                guard style.has(role) || role.hasPrefix("#") else {
                    throw LivenError("\(t.here(key)) is `\(role)`, which is no color of style `\(style.name)`: a palette role or #rrggbb")
                }
            }
        }

        /// Every color it names, by the key a file writes it under: `series[0]` and on for the series.
        var roles: [(key: String, role: String)] {
            var out: [(String, String)] = [("band", band), ("cell", cell), ("chip", chip), ("name", name), ("sub", sub),
                                           ("text", text), ("cell_sub", cellSub)]
            if let rule { out.append(("rule", rule)) }
            out.append(("connector", connector))
            if let core { out.append(("core", core)) }
            if let outline { out.append(("outline", outline)) }
            out += [("good", good), ("bad", bad), ("caution", caution), ("outside", outside), ("accent", accent)]
            out += series.enumerated().map { ("series[\($0.offset)]", $0.element) }
            return out
        }

        /// The table as a style file writes it: `[pen]` and every value, `none` where it names no color, each string
        /// by `quoted`.
        public func lines(_ quoted: (String) -> String) -> [String] {
            func say(_ key: String, _ role: String?) -> [String] { ["\(key) = \(quoted(role ?? "none"))"] }
            return ["[pen]"] + say("band", band) + say("cell", cell) + say("chip", chip) + say("name", name) + say("sub", sub)
                + say("text", text) + say("cell_sub", cellSub) + say("rule", rule) + say("connector", connector)
                + say("core", core) + say("outline", outline) + ["edge = \(edge)", "shadow = \(shadow)"]
                + say("good", good) + say("bad", bad) + say("caution", caution) + say("outside", outside) + say("accent", accent)
                + ["series = [" + series.map(quoted).joined(separator: ", ") + "]"]
        }
    }

    public var name = "tug"
    /// The style's other half, by name: the night of a day look or the day of a night one, which the app switches
    /// to in one gesture. A style names its twin with a top-level `twin`; none names no twin.
    public var twin: String?
    public var ground = Ground()
    public var palette: [String: String] = [
        "blue": "#3b82f6", "blue-dark": "#1d4fb8", "amber": "#f59e0b", "amber-dark": "#b56a06", "green": "#22b45a",
        "red": "#ff5f57", "gray": "#c9cdd3", "white": "#f4f5f7", "ink": "#0e0f12",
        "orange": "#ff6b2c", "yellow": "#ffc93c", "teal": "#19d3a2", "violet": "#a66bff", "pink": "#ff4f8b",
    ]
    public var shadow = Shadow()
    public var motion = Motion()
    public var font = "IBMPlexSans-Bold"
    /// The line, detail and light edge a thing is drawn with, by its height.
    public var drawing = Drawing()
    /// How a use's label is drawn: `[label]`.
    public var label = Label()
    /// The paints a diagram or a chart is drawn in: `[pen]`.
    public var pen = Pen()
    /// The blends a `path`, `rect` or `disc` may name as its `color` or `stroke`, by name: `[gradient.<name>]`.
    public var gradients: [String: Gradient] = [:]
    /// What a thing in this style may be made of, by name: `[material.<name>]`. A name it lacks is read from the
    /// materials laid under every style (`underlayMaterials`), as a role its palette lacks is (`borrowed`).
    public var materials: [String: Material] = [:]
    /// How far from each material's caricature toward its real end a thing in this style is drawn where neither it
    /// nor its movie sets a `real`: `[material] real`, 0 to 1, 0 where the style writes none (`Real`).
    public var real = 0.0
    /// The tone curve's shoulder a light in this style takes where it writes no `tone`: `[material] tone`, 0 to 1, 0
    /// where the style writes none (`Tone`).
    public var tone = 0.0
    /// The colors every style has under its own, by role, each a role this style's palette does not have: those of
    /// the `underlay` (`neomod`'s whole palette, then `formerRoles`), but for the pair a light ground takes
    /// (`lightPair`). A role is looked up in `palette` first and here
    /// after it, so a thing drawn in those colors, a member of the fallback cast or a cast member of the user's own, loads
    /// and looks right in any look, and a style's own color wins.
    public var borrowed: [String: String] {
        var out: [String: String] = [:]
        for role in Style.underlay.keys where palette[role] == nil { out[role] = underlaid(role) }
        return out
    }

    /// Whether the ground is a light one, which takes the underlay's dark pair for `letter` and `edge`.
    private var light: Bool { Style.lightness(ground.color) >= 0.5 }

    /// The roles laid under every style: the palette of the first carried folder `StyleCast.underlayOrder` names, its
    /// own look's, then, for each later folder it names in order, each role of its own look's palette that is
    /// neither laid already nor one of `tug`'s, the shared roles. The order is fixed, never the fallback cast's
    /// folder, so giving another folder a cast moves no color: the first palette's roles are never displaced and no
    /// shared role moves; only a role no style had before is added, at its one value whatever the ground. A name the
    /// carried folders lack is skipped. Read from the files once; empty where the engine's resource bundle is not
    /// found, but for `formerRoles`, which are written here.
    public static let underlay: [String: String] = {
        let folders = StyleCast.underlayFolders
        var out = folders.first.map { $0.palette(of: $0.name) } ?? [:]
        let shared = Style().palette
        for folder in folders.dropFirst() {
            for (role, hex) in folder.palette(of: folder.name) where out[role] == nil && shared[role] == nil {
                out[role] = hex
            }
        }
        for (role, hex) in formerRoles where out[role] == nil { out[role] = hex }
        return out
    }()

    /// The roles of Tooled's palette that Neomod's lacks, at the values Tooled gave them, laid under every style
    /// beneath the carried folders' so a member painted in them, from before Tooled was retired to a preset, still
    /// loads in any look. `line` and `cream` are also the pair a light ground reads (`lightPair`).
    public static let formerRoles: [String: String] = [
        "hide": "#d39a55", "line": "#2a1708", "edge": "#b48c5a", "cobalt": "#4a78f0", "barn": "#ec4a36",
        "sun": "#ffd23c", "leaf": "#3cbf6e", "peony": "#f5a8c8", "walnut": "#a65a2c", "coal": "#1e1914",
    ]

    /// The roles a light ground reads from other roles of the underlay, so a name and a light edge stay readable on
    /// it: `letter` in the underlay's cut, `line`, and `edge` in its `cream`. The underlay is drawn for a dark ground.
    public static let lightPair = ["letter": "line", "edge": "cream"]

    /// The underlay's color for `role`, as this style's ground takes it; nil for a role it has none of.
    private func underlaid(_ role: String) -> String? {
        if light, let other = Style.lightPair[role] { return Style.underlay[other] }
        return Style.underlay[role]
    }

    public init() {}

    /// The file this style was read from; none for `tug` and for a look carried in the engine's bundle.
    public internal(set) var file: URL?

    /// The style folder this look was read from: a carried one or a library's; none for a flat style file and `tug`.
    public internal(set) var folder: StyleFolder?

    /// The style a scene named that was found nowhere, when this look is drawn in its place; nil otherwise. The
    /// scene's file still names it, so the scene is drawn in it again once it can be found.
    public internal(set) var missing: String?

    /// Where the style a scene named was looked for, as its refusal would have said, for the note.
    var missingLooked = ""

    /// The look a scene is drawn in when the style it names is found nowhere: the carried folder that holds the
    /// fallback cast, by its name, else `tug`.
    public static var fallbackLook: String { StyleCast.fallbackFolder?.name ?? "tug" }

    /// What `liven check` and the app say of a scene drawn in a stand-in look: a note that fails nothing.
    public var missingNote: String? {
        missing.map { "note: no style `\($0)` was found\(missingLooked); the movie is drawn in `\(name)` until it is (the movie draws as it is)" }
    }

    public init(_ t: Table) throws { try self.init(t, source: nil) }

    /// The style a table writes; `source` names the file it was read from, for a refusal of a material, the style
    /// by name where it was read from none.
    init(_ t: Table, source: String?) throws {
        try t.only(["name", "twin", "ground", "palette", "shadow", "motion", "type", "gradient", "drawing", "label", "pen", "material"])
        name = try t.string("name") ?? name
        twin = try t.string("twin")
        if let twin, twin == name {
            throw LivenError("`twin` is \"\(twin)\", the style itself: a style's twin is its other half, another style")
        }
        if let g = try t.table("ground") {
            try g.only(["color", "line", "pattern", "pitch", "line_alpha", "line_width", "to", "second", "second_line", "use"])
            ground.color = try g.string("color") ?? ground.color
            ground.line = try g.string("line") ?? ground.line
            ground.pattern = try g.string("pattern") ?? ground.pattern
            guard ["grid", "dots", "plain", "none"].contains(ground.pattern) else {
                throw LivenError("`ground.pattern` is one of grid, dots, plain, none")
            }
            ground.pitch = try g.number("pitch", or: ground.pitch)
            ground.lineAlpha = try g.number("line_alpha", or: ground.lineAlpha)
            ground.lineWidth = try g.number("line_width", or: ground.lineWidth)
            ground.to = try g.string("to")
            ground.second = try g.string("second")
            ground.secondLine = try g.string("second_line")
            ground.use = try g.string("use") ?? ground.use
            guard ["first", "second"].contains(ground.use) else {
                throw LivenError("`ground.use` is `first` or `second`, the ground of the style's two a movie is drawn on")
            }
        }
        ground.first = ground.color
        // A style with one ground is drawn on it whichever a scene asks for.
        if ground.use == "second", let second = ground.second {
            ground.color = second
            ground.line = ground.secondLine ?? ground.line
        }
        if let p = try t.table("palette") {
            for k in p.values.keys { palette[k] = try p.require(k, try p.string(k)) }
        }
        if let s = try t.table("shadow") {
            try s.only(["dx", "dy", "blur", "alpha"])
            shadow.dx = try s.number("dx", or: shadow.dx)
            shadow.dy = try s.number("dy", or: shadow.dy)
            shadow.blur = try s.number("blur", or: shadow.blur)
            shadow.alpha = try s.number("alpha", or: shadow.alpha)
        }
        if let m = try t.table("motion") {
            try m.only(["flight", "tuck", "clear", "move", "spin", "jaunt", "carriage"])
            motion.flight = try m.number("flight", or: motion.flight)
            motion.tuck = try m.number("tuck", or: motion.tuck)
            motion.clear = try m.number("clear", or: motion.clear)
            motion.move = try m.number("move", or: motion.move)
            motion.spin = try m.number("spin", or: motion.spin)
            motion.jaunt = try Jaunt.read(m) ?? motion.jaunt
            if let c = m.values["carriage"] { motion.carriage = try Move.carriageList(c, at: m.here("carriage")) }
        }
        if let ty = try t.table("type") {
            try ty.only(["font"])
            font = try ty.string("font") ?? font
        }
        if let d = try t.table("drawing") {
            drawing = try Drawing(d, over: drawing)
        }
        if let l = try t.table("label") {
            label = try Label(l, over: label)
        }
        // Read after the palette and the ground, so each color it names is looked up as the scene will look it up.
        if let p = try t.table("pen") {
            pen = try Pen(p, over: pen, style: self)
        }
        // On the second ground the label is painted in its second color, as the ground takes its second.
        if ground.use == "second", ground.second != nil, let second = label.second {
            label.color = second
        }
        if let g = try t.table("gradient") {
            for name in g.values.keys.sorted() {
                guard let table = try g.table(name) else { continue }
                gradients[name] = try Gradient(table)
            }
        }
        if let m = try t.table("material") {
            materials = try Material.read(m, source: source ?? "style `\(name)`")
            do { real = try Real.read(m) ?? real } catch { throw LivenError("\(source ?? "style `\(name)`"): \(error)") }
            do { tone = try Tone.read(m) ?? tone } catch { throw LivenError("\(source ?? "style `\(name)`"): \(error)") }
            try checkMaterials()
        }
    }

    /// The color a scene asked for: a palette role, or "#rrggbb" written out.
    /// Under a pull (`pulled(toward:by:)`), the color mixed toward the sky.
    public func hex(_ role: String) throws -> String {
        let h = try written(role)
        return pull.map { $0.apply(hex: h) } ?? h
    }

    /// The far thing's pull this style gives every color it resolves, or nil for the style as written.
    var pull: Pull? = nil

    /// This style with every color it resolves, roles and hex alike, mixed toward `sky` by `share`: the style a far
    /// thing's shapes are read in. A share of 0 or less is the style as written.
    func pulled(toward sky: String, by share: Double) -> Style {
        var s = self
        s.pull = share > 0 ? Pull(sky: sky, share: min(1, share)) : nil
        return s
    }

    /// The color as the style writes it, before any pull.
    private func written(_ role: String) throws -> String {
        if role.hasPrefix("#") { return role }
        guard let h = palette[role] ?? underlaid(role) else {
            throw LivenError("no color `\(role)` in the palette of style `\(name)` (it has: \(palette.keys.sorted().joined(separator: ", ")))")
        }
        return h
    }

    /// Whether `role` names a color here: the palette's, or one of the underlay's under it.
    public func has(_ role: String) -> Bool { palette[role] != nil || underlaid(role) != nil }

    /// How light a color written as hex is, from 0 to 1, by the eye's weights; a color that is not hex is 0.
    public static func lightness(_ hex: String) -> Double {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count >= 6, let v = UInt32(digits.prefix(6), radix: 16) else { return 0 }
        let r = Double((v >> 16) & 255), g = Double((v >> 8) & 255), b = Double(v & 255)
        return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
    }

    public func color(_ role: String, _ alpha: CGFloat = 1) throws -> CGColor { rgb(try hex(role), alpha) }

    /// The darker tone that goes with a role: `<role>-dark` from the palette, or the role at 70%.
    /// Under a pull, the pull of that tone, never the darkening of a pulled color.
    public func dark(_ role: String) throws -> String {
        let h = try writtenDark(role)
        return pull.map { $0.apply(hex: h) } ?? h
    }

    private func writtenDark(_ role: String) throws -> String {
        if let h = palette["\(role)-dark"] ?? underlaid("\(role)-dark") { return h }
        let digits = try written(role).dropFirst()
        let v = UInt32(digits.prefix(6), radix: 16) ?? 0
        let c = [(v >> 16) & 255, (v >> 8) & 255, v & 255].map { Int(Double($0) * 0.7) }
        return String(format: "#%02x%02x%02x", c[0], c[1], c[2]) + (digits.count == 8 ? String(digits.suffix(2)) : "")
    }

    public func type(_ size: Double) -> NSFont {
        if font == Style.systemFont { return NSFont.boldSystemFont(ofSize: size) }
        if let face = FontCatalog.builtIn(postScript: font) { return face.font(size) }
        return NSFont(name: font, size: size) ?? FontCatalog.fallback(size)
    }

    /// The face a style names to be set in the system's own bold: Apple's SF, which content is set in only where a
    /// style or a shape names it.
    public static let systemFont = "system"

    /// The looks built into the package, which a scene names with no file: the looks of the carried style folders
    /// in the engine's bundle (`StyleFolder.carried`), `neomod` first and each folder's own look before its night
    /// look, less those `withheld`, then `tug`, the values written in this type. Today `neomod` and `tug`.
    public static let builtIn = StyleFolder.carried.flatMap(\.looks).filter { !withheld.contains($0) } + ["tug"]

    /// The carried looks loaded by name and never offered: `liven`, the old dark look Liven once fell back to.
    /// A scene that names one draws in it; no list of looks to choose from names it.
    public static let withheld: Set<String> = ["liven"]

    /// The names looks were once given, each the look it is now: `carved`, from when Tooled was called Carved, and
    /// `tooled-night` and `carved-night`, from when Tooled had a night look, both now its one look. A scene or a
    /// command that still names one, with no file of that name to read, draws in the look it is now, which since
    /// Tooled was retired is found only where a library holds the Tooled preset's style folder. Never offered, never
    /// listed.
    static let formerNames = ["carved": "tooled", "carved-night": "tooled", "tooled-night": "tooled"]

    /// The style a scene is drawn in, under the scene's own `[style]` overrides, its name `name` read in order:
    /// `name` as a path to a style file when it ends in `.toml` (read from `folder`, a scene's own, when it is not
    /// absolute, or else from the working directory); the flat file `<name>.toml` in `dir`; a style folder in `dir`
    /// that holds the look (`<name>/style.toml`, or `<name less -night>/style-night.toml`); the same in the carried
    /// folders of the engine's bundle; a former name in `formerNames`, as the look it became, in `dir` or carried; and `tug`,
    /// the values written in this type. A flat file's own `name` key wins over `name`; a folder's look is named by
    /// its folder, `<folder>` or `<folder>-night`, whatever its file says. With `standIn`, as for the style a scene
    /// names, a name found nowhere is drawn in `fallbackLook` instead, under the same overrides, with `missing` the
    /// name asked for; without it, as for a style named on the command line or asked for by name, it is refused.
    public static func load(name: String, dir: URL?, overrides: [String: Any], folder: URL? = nil, standIn: Bool = false) throws -> Style {
        func standing(_ looked: String) throws -> Style {
            guard standIn else { throw LivenError("no style `\(name)`" + looked) }
            var style = try load(name: fallbackLook, dir: nil, overrides: overrides)
            style.missing = name
            style.missingLooked = looked
            return style
        }
        var file: URL?
        var lookFolder: StyleFolder?
        var values: [String: Any] = ["name": name]
        func read(_ url: URL) throws -> [String: Any] { try TOML.parse(try String(contentsOf: url, encoding: .utf8)) }
        func readLook(_ found: (folder: StyleFolder, file: URL), named look: String) throws {
            values = deepMerge(try read(found.file), ["name": look])
            lookFolder = found.folder
            // A library's style folder's `materials.toml` is its looks' own, under what a look writes; a carried
            // folder's is lent to every style already (`underlayMaterials`).
            guard !StyleCast.underlayFolders.contains(found.folder) else { return }
            let shared = try found.folder.materialTables()
            guard !shared.isEmpty else { return }
            // Read against the file they are written in first, so a refusal of one names `materials.toml` and not
            // the look they are merged under.
            let file = found.folder.url.appendingPathComponent(StyleFolder.materialsFile).path
            for (name, t) in shared where (values["material"] as? [String: Any])?[name] == nil {
                _ = try Material.read(Table([name: t], path: "material"), source: file)
            }
            var all = shared
            for (name, t) in values["material"] as? [String: Any] ?? [:] { all[name] = t }
            values["material"] = all
        }
        if name.hasSuffix(".toml") {
            let path = folder.map { URL(fileURLWithPath: name, relativeTo: $0).standardizedFileURL } ?? URL(fileURLWithPath: name)
            guard FileManager.default.fileExists(atPath: path.path) else { return try standing(" (looked for \(path.path))") }
            file = path
            if let held = StyleFolder.holding(look: path), let look = held.look(ofFile: path) {
                try readLook((held, path), named: look)
            } else {
                values = deepMerge(values, try read(path))
            }
        } else if let dir, FileManager.default.fileExists(atPath: dir.appendingPathComponent("\(name).toml").path) {
            file = dir.appendingPathComponent("\(name).toml")
            values = deepMerge(values, try read(file!))
        } else if let found = StyleFolder.find(look: name, in: dir) {
            file = found.file
            try readLook(found, named: name)
        } else if let found = StyleFolder.find(look: name, in: StyleFolder.carriedRoot) {
            try readLook(found, named: name)
        } else if let new = formerNames[name], let found = StyleFolder.find(look: new, in: dir) ?? StyleFolder.find(look: new, in: StyleFolder.carriedRoot) {
            try readLook(found, named: new)
        } else if name != "tug" {
            let looked = dir.map { " (looked for \($0.appendingPathComponent("\(name).toml").path))" } ?? " (no styles folder given)"
            let bundle = StyleFolder.carriedRoot == nil ? "; the engine's resource bundle, \(EngineBundle.name), was not found" : ""
            return try standing(looked + bundle)
        }
        var over = overrides
        over["name"] = nil
        // A gradient the scene's overrides name is replaced whole, not merged key by key: `stops` laid over a
        // file's `from` and `to` would be a gradient that says both.
        // So is a material: a key a scene leaves out is the neutral value, never the file's.
        for key in ["gradient", "material"] {
            guard let given = over[key] as? [String: Any] else { continue }
            var all = values[key] as? [String: Any] ?? [:]
            for (name, g) in given { all[name] = g }
            values[key] = all
            over[key] = nil
        }
        let source = (file ?? lookFolder?.file(ofLook: values["name"] as? String ?? name))?.path
        var style = try Style(Table(deepMerge(values, over), path: "style"), source: source)
        style.file = file
        style.folder = lookFolder
        return style
    }
}
