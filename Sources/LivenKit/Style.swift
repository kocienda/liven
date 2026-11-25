import AppKit

/// The look every scene is drawn in: the ground, the palette, the shadow, the timing and the type. A style is a TOML
/// file (`styles/overture/<name>.toml` in vids); a scene names one and may override any key of it under `[style]`.
/// The values written here are the ones a style file leaves out.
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
    }
    public struct Shadow {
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
    }
    /// The hand a look draws in: the line an outline is drawn with, the detail inside it, the light edge behind it
    /// and the edge's offset, at `height` (the large register), and the same at smaller heights in `sizes`. Between
    /// two heights a value is read linearly, and past the ends it holds. A style's `[drawing]` table writes over
    /// these values key by key, and its `[[drawing.size]]` rows replace the rows here whole.
    public struct Drawing: Equatable {
        /// The values at a height below `Drawing.height`. A row that leaves out `detail`, `edge` or `edgeOffset` has
        /// its line times the top-level value over the top-level line; one that leaves out `edgeTone` has the
        /// top-level tone.
        public struct Row: Equatable {
            public var height: Double
            public var line: Double
            public var detail: Double?
            public var edge: Double?
            public var edgeOffset: [Double]?
            public var edgeTone: Double?
            public init(height: Double, line: Double, detail: Double? = nil, edge: Double? = nil, edgeOffset: [Double]? = nil, edgeTone: Double? = nil) {
                self.height = height; self.line = line; self.detail = detail; self.edge = edge; self.edgeOffset = edgeOffset; self.edgeTone = edgeTone
            }
        }
        /// What a width is read for.
        public enum Column { case line, detail, edge, edgeTone }

        public var height = 240.0
        public var line = 6.0
        public var detail = 4.0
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
                case .edge: return row.map { $0.edge ?? $0.line * top.edge / top.line } ?? top.edge
                case .edgeTone: return row.map { $0.edgeTone ?? top.edgeTone } ?? top.edgeTone
                }
            }
        }

        public func line(at h: Double) -> Double { value(.line, at: h) }
        public func detail(at h: Double) -> Double { value(.detail, at: h) }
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
            try t.only(["height", "line", "detail", "edge", "edge_offset", "edge_tone", "wobble", "size"])
            height = try Drawing.positive(t, "height") ?? height
            line = try Drawing.positive(t, "line") ?? line
            detail = try Drawing.positive(t, "detail") ?? detail
            edge = try Drawing.positive(t, "edge") ?? edge
            edgeOffset = try Drawing.offset(t) ?? edgeOffset
            edgeTone = try Drawing.tone(t) ?? edgeTone
            wobble = try Drawing.nonNegative(t, "wobble") ?? wobble
            if t.has("size") {
                sizes = try t.tables("size").map { r in
                    try r.only(["height", "line", "detail", "edge", "edge_offset", "edge_tone"])
                    return Row(height: try r.require("height", try Drawing.positive(r, "height")),
                               line: try r.require("line", try Drawing.positive(r, "line")),
                               detail: try Drawing.positive(r, "detail"), edge: try Drawing.positive(r, "edge"), edgeOffset: try Drawing.offset(r),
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
                       "edge = \(number(edge))", "edge_offset = \(pair(edgeOffset))", "edge_tone = \(number(edgeTone))"]
            if wobble != 0 { out.append("wobble = \(number(wobble))") }
            for row in sizes {
                out += ["", "[[drawing.size]]", "height = \(number(row.height))", "line = \(number(row.line))"]
                if let d = row.detail { out.append("detail = \(number(d))") }
                if let e = row.edge { out.append("edge = \(number(e))") }
                if let o = row.edgeOffset { out.append("edge_offset = \(pair(o))") }
                if let tone = row.edgeTone { out.append("edge_tone = \(number(tone))") }
            }
            return out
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
    /// The blends a `path`, `rect` or `disc` may name as its `color` or `stroke`, by name: `[gradient.<name>]`.
    public var gradients: [String: Gradient] = [:]
    /// The colors every style has under its own: Tooled's, by role, each a role this style's palette does not have.
    /// A role is looked up in `palette` first and here after it, so a thing drawn in Tooled's colors, a built-in
    /// member or a prop of the user's own, loads and looks right in any look, and a style's own color wins.
    /// `letter` and `edge` are the day's on a light ground and the night's on a dark one.
    public var borrowed: [String: String] {
        (night ? Style.tooledNightRoles : Style.tooledDayRoles).filter { palette[$0.key] == nil }
    }

    /// Whether the ground is a dark one, which takes the night's `letter` and `edge`.
    private var night: Bool { Style.lightness(ground.color) < 0.5 }
    private static let tooledDayRoles = tooledPalette(night: false).compactMapValues { $0 as? String }
    private static let tooledNightRoles = tooledPalette(night: true).compactMapValues { $0 as? String }

    /// Tooled's color for `role`, as this style's ground takes it; nil for a role Tooled has none of.
    private func tooled(_ role: String) -> String? {
        (night ? Style.tooledNightRoles : Style.tooledDayRoles)[role]
    }

    public init() {}

    /// The file this style was read from; none for the built-in look.
    public internal(set) var file: URL?

    public init(_ t: Table) throws {
        try t.only(["name", "twin", "ground", "palette", "shadow", "motion", "type", "gradient", "drawing"])
        name = try t.string("name") ?? name
        twin = try t.string("twin")
        if let twin, twin == name {
            throw LivenError("`twin` is \"\(twin)\", the style itself: a style's twin is its other half, another style")
        }
        if let g = try t.table("ground") {
            try g.only(["color", "line", "pattern", "pitch", "line_alpha", "line_width", "to"])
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
        }
        if let p = try t.table("palette") {
            for k in p.values.keys { palette[k] = try p.require(k, try p.string(k)) }
        }
        if let s = try t.table("shadow") {
            try s.only(["dy", "blur", "alpha"])
            shadow.dy = try s.number("dy", or: shadow.dy)
            shadow.blur = try s.number("blur", or: shadow.blur)
            shadow.alpha = try s.number("alpha", or: shadow.alpha)
        }
        if let m = try t.table("motion") {
            try m.only(["flight", "tuck", "clear", "move", "spin"])
            motion.flight = try m.number("flight", or: motion.flight)
            motion.tuck = try m.number("tuck", or: motion.tuck)
            motion.clear = try m.number("clear", or: motion.clear)
            motion.move = try m.number("move", or: motion.move)
            motion.spin = try m.number("spin", or: motion.spin)
        }
        if let ty = try t.table("type") {
            try ty.only(["font"])
            font = try ty.string("font") ?? font
        }
        if let d = try t.table("drawing") {
            drawing = try Drawing(d, over: drawing)
        }
        if let g = try t.table("gradient") {
            for name in g.values.keys.sorted() {
                guard let table = try g.table(name) else { continue }
                gradients[name] = try Gradient(table)
            }
        }
    }

    /// The color a scene asked for: a palette role, or "#rrggbb" written out.
    public func hex(_ role: String) throws -> String {
        if role.hasPrefix("#") { return role }
        guard let h = palette[role] ?? tooled(role) else {
            throw LivenError("no color `\(role)` in the palette of style `\(name)` (it has: \(palette.keys.sorted().joined(separator: ", ")))")
        }
        return h
    }

    /// Whether `role` names a color here: the palette's, or one of Tooled's under it.
    public func has(_ role: String) -> Bool { palette[role] != nil || tooled(role) != nil }

    /// How light a color written as hex is, from 0 to 1, by the eye's weights; a color that is not hex is 0.
    public static func lightness(_ hex: String) -> Double {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count >= 6, let v = UInt32(digits.prefix(6), radix: 16) else { return 0 }
        let r = Double((v >> 16) & 255), g = Double((v >> 8) & 255), b = Double(v & 255)
        return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
    }

    public func color(_ role: String, _ alpha: CGFloat = 1) throws -> CGColor { rgb(try hex(role), alpha) }

    /// The darker tone that goes with a role: `<role>-dark` from the palette, or the role at 70%.
    public func dark(_ role: String) throws -> String {
        if let h = palette["\(role)-dark"] ?? tooled("\(role)-dark") { return h }
        let digits = try hex(role).dropFirst()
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

    /// The looks built into the package, which a scene names with no file: `tug`, the values written in this type,
    /// `liven`, Liven's own, and Tooled's two, `tooled` by day and `tooled-night`.
    public static let builtIn = ["liven", "tooled", "tooled-night", "tug"]

    /// The keys each built-in look but `tug` writes over this type's values, by name.
    static let builtInValues: [String: [String: Any]] = ["liven": liven, "tooled": tooled, "tooled-night": tooledNight]

    /// The names Tooled's looks were first given, when the manner was called Carved, each the look it became: a
    /// scene or a command that still names one, with no file of that name to read, draws in the look by its new
    /// name. Never offered, never listed.
    static let formerNames = ["carved": "tooled", "carved-night": "tooled-night"]

    /// `liven`, Liven's own look, as the keys a style file would write over this type's values: a neutral dark
    /// ground with a dot grid, the palette's roles in the system's own colors (the same role names as `tug`, so
    /// every shape and every file draws in it), a softer shadow, and IBM Plex Sans Bold, built in.
    static let liven: [String: Any] = [
        "ground": ["color": "#1c1c1e", "line": "#3a3a3c", "pattern": "dots", "pitch": 40.0, "line_alpha": 0.7, "line_width": 1.5],
        "palette": [
            "blue": "#0a84ff", "blue-dark": "#0060c7", "amber": "#ffb340", "amber-dark": "#b87800", "green": "#30d158",
            "red": "#ff453a", "gray": "#aeaeb2", "white": "#f5f5f7", "ink": "#1c1c1e",
            "orange": "#ff9f0a", "yellow": "#ffd60a", "teal": "#40c8e0", "violet": "#bf5af2", "pink": "#ff375f",
        ],
        "shadow": ["dy": -8.0, "blur": 24.0, "alpha": 0.4],
        "type": ["font": FontCatalog.fallbackName],
    ]

    /// Tooled's palette (`docs/tooled.md`, "The palette"), the same by day and by night but for `letter`, the names,
    /// and `edge`, the light edge beside an outline, which by night is dimmed so it separates a thing from the dark
    /// ground without glaring: the bare hide, the cut and its light edge, and the eight paints. The roles every shape
    /// and file names that have a paint of Tooled's are that paint, each dark tone the paint at 70%, so a scene
    /// written for another look draws in Tooled's colors; the rest keep `tug`'s.
    static func tooledPalette(night: Bool) -> [String: Any] {
        [
            "hide": "#d39a55", "line": "#55300f", "edge": night ? "#9a7448" : "#f7dcaa", "letter": night ? "#f6efe0" : "#55300f",
            "cobalt": "#2a55c4", "barn": "#cf3b2b", "sun": "#f4c62e", "leaf": "#2e9457",
            "peony": "#e79ab8", "cream": "#f6efe0", "walnut": "#8a5630", "coal": "#33291f",
            "blue": "#2a55c4", "blue-dark": "#1d3b89", "amber": "#f4c62e", "amber-dark": "#aa8a20", "yellow": "#f4c62e",
            "red": "#cf3b2b", "green": "#2e9457", "pink": "#e79ab8", "white": "#f6efe0", "ink": "#33291f",
        ]
    }

    /// Tooled's hand at each height (`docs/tooled.md`, "Sizes"): the 6 px line at 240 px, thinning to 1 px at 24,
    /// the light edge a little over half the line, offset by about half of it, and dimmer as the thing shrinks.
    private static let tooledDrawing: [String: Any] = [
        "height": 240.0, "line": 6.0, "detail": 4.0, "edge": 4.0, "edge_offset": [3.0, 3.5], "edge_tone": 1.0, "wobble": 3.0,
        "size": [
            ["height": 96.0, "line": 4.0, "edge": 2.5, "edge_offset": [2.0, 2.5], "edge_tone": 0.85],
            ["height": 48.0, "line": 1.5, "edge": 1.0, "edge_offset": [0.75, 1.0], "edge_tone": 0.7],
            ["height": 24.0, "line": 1.0, "edge": 0.75, "edge_offset": [0.5, 0.75], "edge_tone": 0.6],
        ] as [Any],
    ]

    /// `tooled`, Tooled by day: every thing cut into one plain warm ground the color of `hide`, names in the cut's
    /// brown, no shadow, and IBM Plex Serif Bold. Its twin is `tooled-night`.
    static let tooled: [String: Any] = [
        "twin": "tooled-night",
        "ground": ["color": "#d39a55", "pattern": "plain"],
        "palette": tooledPalette(night: false),
        "shadow": ["alpha": 0.0],
        "type": ["font": "IBMPlexSerif-Bold"],
        "drawing": tooledDrawing,
    ]

    /// `tooled-night`, Tooled by night: the same drawings as pieces of hide lying on Liven's dark dotted ground, with
    /// cream names and a dimmed light edge. Only the ground, `letter` and `edge` differ from `tooled`, its twin.
    static let tooledNight: [String: Any] = [
        "twin": "tooled",
        "ground": ["color": "#1c1c1e", "line": "#3a3a3c", "pattern": "dots", "pitch": 40.0, "line_alpha": 0.7, "line_width": 1.5],
        "palette": tooledPalette(night: true),
        "shadow": ["alpha": 0.0],
        "type": ["font": "IBMPlexSerif-Bold"],
        "drawing": tooledDrawing,
    ]

    /// The style a scene is drawn in: the file `<name>.toml` in `dir` (or `name` as a path), under the scene's own
    /// `[style]` overrides. With no file to read, the name `tug` is the values written in this type and another
    /// built-in's name (`liven`, `tooled`, `tooled-night`, or a former name in `formerNames`) is that look. A path
    /// that is not absolute is read from `folder` (a scene's own, for a path the scene writes), or with none from
    /// the working directory.
    public static func load(name: String, dir: URL?, overrides: [String: Any], folder: URL? = nil) throws -> Style {
        var file: URL?
        if name.hasSuffix(".toml") { file = folder.map { URL(fileURLWithPath: name, relativeTo: $0).standardizedFileURL } ?? URL(fileURLWithPath: name) }
        else if let dir { file = dir.appendingPathComponent("\(name).toml") }
        var values: [String: Any] = ["name": name]
        if let file, FileManager.default.fileExists(atPath: file.path) {
            values = deepMerge(values, try TOML.parse(try String(contentsOf: file, encoding: .utf8)))
        } else if let builtIn = builtInValues[formerNames[name] ?? name] {
            values = deepMerge(["name": formerNames[name] ?? name], builtIn)
        } else if name != "tug" {
            throw LivenError("no style `\(name)`" + (file.map { " (looked for \($0.path))" } ?? " (no styles folder given)"))
        }
        var over = overrides
        over["name"] = nil
        // A gradient the scene's overrides name is replaced whole, not merged key by key: `stops` laid over a
        // file's `from` and `to` would be a gradient that says both.
        if let given = over["gradient"] as? [String: Any] {
            var all = values["gradient"] as? [String: Any] ?? [:]
            for (name, g) in given { all[name] = g }
            values["gradient"] = all
            over["gradient"] = nil
        }
        var style = try Style(Table(deepMerge(values, over), path: "style"))
        style.file = file.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
        return style
    }
}
