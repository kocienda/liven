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

    public var name = "tug"
    public var ground = Ground()
    public var palette: [String: String] = [
        "blue": "#3b82f6", "blue-dark": "#1d4fb8", "amber": "#f59e0b", "amber-dark": "#b56a06", "green": "#22b45a",
        "red": "#ff5f57", "gray": "#c9cdd3", "white": "#f4f5f7", "ink": "#0e0f12",
        "orange": "#ff6b2c", "yellow": "#ffc93c", "teal": "#19d3a2", "violet": "#a66bff", "pink": "#ff4f8b",
    ]
    public var shadow = Shadow()
    public var motion = Motion()
    public var font = "IBMPlexSans-Bold"
    /// The blends a `path`, `rect` or `disc` may name as its `color` or `stroke`, by name: `[gradient.<name>]`.
    public var gradients: [String: Gradient] = [:]

    public init() {}

    /// The file this style was read from; none for the built-in look.
    public internal(set) var file: URL?

    public init(_ t: Table) throws {
        try t.only(["name", "ground", "palette", "shadow", "motion", "type", "gradient"])
        name = try t.string("name") ?? name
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
        guard let h = palette[role] else {
            throw LivenError("no color `\(role)` in the palette of style `\(name)` (it has: \(palette.keys.sorted().joined(separator: ", ")))")
        }
        return h
    }

    public func color(_ role: String, _ alpha: CGFloat = 1) throws -> CGColor { rgb(try hex(role), alpha) }

    /// The darker tone that goes with a role: `<role>-dark` from the palette, or the role at 70%.
    public func dark(_ role: String) throws -> String {
        if let h = palette["\(role)-dark"] { return h }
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
    /// and `liven`, Liven's own.
    public static let builtIn = ["liven", "tug"]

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

    /// The style a scene is drawn in: the file `<name>.toml` in `dir` (or `name` as a path), under the scene's own
    /// `[style]` overrides. With no file to read, the name `tug` is the values written in this type and the name
    /// `liven` is Liven's own look. A path that is not absolute is read from `folder` (a scene's own, for a path the
    /// scene writes), or with none from the working directory.
    public static func load(name: String, dir: URL?, overrides: [String: Any], folder: URL? = nil) throws -> Style {
        var file: URL?
        if name.hasSuffix(".toml") { file = folder.map { URL(fileURLWithPath: name, relativeTo: $0).standardizedFileURL } ?? URL(fileURLWithPath: name) }
        else if let dir { file = dir.appendingPathComponent("\(name).toml") }
        var values: [String: Any] = ["name": name]
        if let file, FileManager.default.fileExists(atPath: file.path) {
            values = deepMerge(values, try TOML.parse(try String(contentsOf: file, encoding: .utf8)))
        } else if name == "liven" {
            values = deepMerge(values, liven)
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
