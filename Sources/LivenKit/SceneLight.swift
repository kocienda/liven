import CoreGraphics
import Foundation

/// How far a thing stands (`distance` on a group or a use): every color it paints mixed toward its light's sky by
/// `share`, component by component in sRGB as Bingo's `mix` does, its alpha kept. Nested distances combine as
/// `1 − (1 − a)(1 − b)`, which is two such mixes in a row.
struct Pull: Equatable, Sendable {
    /// The sky, as hex.
    var sky: String
    /// How much of the sky each color takes, more than 0 and at most 1.
    var share: Double

    /// `c` pulled, its alpha kept.
    func apply(_ c: CGColor) -> CGColor {
        let x = Ink.components(c), y = Ink.components(rgb(sky))
        let m = (0..<3).map { x[$0] + (y[$0] - x[$0]) * share }
        return CGColor(srgbRed: m[0], green: m[1], blue: m[2], alpha: x[3])
    }

    /// A `#rrggbb` or `#rrggbbaa` pulled, its alpha digits kept; anything else as written.
    func apply(hex: String) -> String {
        let digits = hex.dropFirst(), sky = self.sky.dropFirst()
        guard hex.hasPrefix("#"), digits.count == 6 || digits.count == 8, let v = UInt32(digits.prefix(6), radix: 16),
              sky.count >= 6, let s = UInt32(sky.prefix(6), radix: 16) else { return hex }
        let c = [16, 8, 0].map { shift -> Int in
            let a = Double((v >> UInt32(shift)) & 255), b = Double((s >> UInt32(shift)) & 255)
            return Int((a + (b - a) * share).rounded())
        }
        return String(format: "#%02x%02x%02x", c[0], c[1], c[2]) + (digits.count == 8 ? String(digits.suffix(2)) : "")
    }
}

extension CGColor {
    /// This color under `pull`, or itself where there is none.
    func pulled(by pull: Pull?) -> CGColor { pull.map { $0.apply(self) } ?? self }
}

/// A scene's own light: what a movie's `[light]` or a shot's `[shot.<name>.light]` states, or, on a panel, the
/// manner's fixed light (`panel(style:)`). A thing a light stands over is a scene's: the style's shadow is off for
/// it, and the light's readers and marks read this. Every value is fixed for the movie or the shot, read once
/// before any formula is worked out.
public struct SceneLight: Equatable, Sendable {
    /// The scene's sky, as hex: what a far thing is pulled toward.
    public var sky: String
    /// The direction toward the light, unit, in depth: x right, y up, z toward the viewer.
    public var from: SIMD3<Double>
    /// How deep its shade is, 0 to 1; 1 is the palette's tones.
    public var amount: Double
    /// How strong a shine is, 0 to 1.
    public var shine: Double
    /// Whether a movie or a shot stated it; false for the manner's fixed light on a panel.
    public var isScene: Bool
    /// Its lamps, each tinting the planes that name it in steps (`[[light.lamp]]`).
    public var lamps: [Lamp] = []
    /// How wide the edge of the shade one lit surface casts on another is, px of the world; 0 is hard.
    public var soft: Double = SceneLight.defaultSoft
    /// Its fill lights (`[[light.fill]]`), as many as it states: each lights a lit surface beside the main light, from
    /// its own way, in its own color, and casts no shade.
    public var fills: [Fill] = []

    /// A fill light: a way toward it, a color and how strong it is.
    public struct Fill: Equatable, Sendable {
        /// The direction toward it, unit, in depth as `from` is.
        public var from: SIMD3<Double>
        /// Its color, as hex.
        public var color: String
        /// How strong it is beside the main light, 0 or more; 1 is as strong as the main light.
        public var amount: Double

        static let keys = ["from", "color", "amount"]
        public static let defaultColor = "#ffffff"
        public static let defaultAmount = 0.5
    }

    /// A lamp of a scene's light: a place, a color, a reach and a count of steps, tinting the planes that name it,
    /// shown at the opacity its `glass` thing stands at in the frame, or throughout where it names none.
    public struct Lamp: Equatable, Sendable {
        public var id: String
        /// Where it stands, in the frame.
        public var x: Double, y: Double
        /// Its warm color, as hex.
        public var color: String
        /// How far its outermost step reaches, px.
        public var reach: Double
        /// How many steps it tints in, 1 to 6.
        public var steps: Int
        /// The id of the shape or group whose opacity its light shows at.
        public var glass: String?

        static let keys = ["id", "at", "color", "reach", "steps", "glass"]
        public static let defaultColor = "#fff3cf"

        /// Step `k` of `steps` (1 the outermost): its radius, and its share of the way from a plane's tone to the
        /// lamp's color.
        func step(_ k: Int) -> (radius: Double, share: Double) {
            (reach * Double(steps - k + 1) / Double(steps), Double(k) / Double(steps + 1))
        }
    }

    /// The manner's upper left, unit: `[-0.3, 0.15, 0.8]` normalized.
    public static let defaultFrom = unit(SIMD3(-0.3, 0.15, 0.8))
    public static let defaultAmount = 1.0
    public static let defaultShine = 0.5
    /// The width of a cast shade's edge where a light states none, px.
    public static let defaultSoft = 6.0

    /// The keys a `[light]` table takes.
    static let keys = ["sky", "from", "amount", "shine", "soft", "lamp", "fill"]

    /// The manner's fixed light, which a panel's things read: the default direction, the palette's tones, the
    /// style's ground as its sky.
    public static func panel(style: Style) -> SceneLight {
        let ground = (try? style.hex(style.ground.color)) ?? style.ground.color
        return SceneLight(sky: ground, from: defaultFrom, amount: defaultAmount, shine: defaultShine, isScene: false)
    }

    /// A string of its values, for a memo's key: two lights that give one key read the same.
    public var key: String {
        "\(sky)|\(from.x),\(from.y),\(from.z)|\(amount)|\(shine)|\(soft)|\(isScene)" + lamps.map { "|\($0.id)@\($0.x),\($0.y),\($0.color),\($0.reach),\($0.steps),\($0.glass ?? "")" }.joined()
            + fills.map { "|fill\($0.from.x),\($0.from.y),\($0.from.z),\($0.color),\($0.amount)" }.joined()
    }

    static func unit(_ v: SIMD3<Double>) -> SIMD3<Double> {
        let l = (v * v).sum().squareRoot()
        return l == 0 ? v : v / l
    }

    /// The movie's light and each shot's, read from a scene's values before its shots are lifted. A shot's table
    /// stands over the movie's key by key; a shot that states none takes the movie's, which may be none.
    /// A shot's own lamps stand in its own space, a split's at its half's corner, so they are moved there; `frame`
    /// is the frame's width and height.
    ///
    /// `under` is the light of the set the movie's camera sees it through (`ofSet`), laid under the movie's own key
    /// by key, and so under each shot's. Where the movie writes no `[light]`, the set's makes it a scene only if it
    /// states a `sky`; a shot's own light still takes the set's other keys. `shotUnder` is the same for a shot, by
    /// its name, that stands a set of its own under the view's sprite's name: that set's light in `under`'s place.
    static func read(_ values: [String: Any], shots: Shots?, style: Style, frame: (Double, Double) = (1080, 1920), under: [String: Any]? = nil, shotUnder: [String: [String: Any]] = [:]) throws -> (movie: SceneLight?, shots: [Int: SceneLight]) {
        let written = values["light"]
        if written != nil, !(written is [String: Any]) {
            throw LivenError("`light` is a table: `[light]`, with its `sky`")
        }
        let own = written as? [String: Any]
        if let own, under != nil { try check(Table(own, path: "light")) }
        let movieTable = under.map { $0.merging(own ?? [:]) { $1 } } ?? own
        let stated = own != nil || under?["sky"] != nil
        let movie = try stated ? movieTable.map { try read(Table($0, path: "light"), style: style) } : nil
        var byShot: [Int: SceneLight] = [:]
        if let shots {
            let shotTables = (values["shot"] as? [String: Any]) ?? [:]
            for (i, shot) in shots.shots.enumerated() {
                let table = (shotTables[shot.name] as? [String: Any]) ?? [:]
                // A shot that stands a set of its own under the view's name takes that set's light under the movie's.
                let below = shotUnder[shot.name]
                let base = below.map { $0.merging(own ?? [:]) { $1 } } ?? movieTable
                guard let own = table["light"] else {
                    if let below {
                        if written != nil || below["sky"] != nil { byShot[i] = try read(Table(base ?? [:], path: "light"), style: style) }
                    } else if let movie { byShot[i] = movie }
                    continue
                }
                guard let ownTable = own as? [String: Any] else {
                    throw LivenError("`shot.\(shot.name).light` is a table: `[shot.\(shot.name).light]`")
                }
                // The shot's own keys are checked as written, then read laid over the movie's.
                try check(Table(ownTable, path: "shot.\(shot.name).light"))
                let merged = (base ?? [:]).merging(ownTable) { $1 }
                var light = try read(Table(merged, path: "shot.\(shot.name).light"), style: style)
                if ownTable["lamp"] != nil, let half = Shots.half(of: shot, width: frame.0, height: frame.1) {
                    for k in light.lamps.indices { light.lamps[k].x += half.minX; light.lamps[k].y += half.minY }
                }
                byShot[i] = light
            }
        }
        return (movie, byShot)
    }

    /// The light of the set a movie's `[camera] view` names, as the set's file writes it but for its `from`, turned
    /// from the member's space into the world by the sprite's written `tilt`. Nil where the movie's camera names no
    /// view, the view's sprite is none of the movie's own top-level uses (or, with `shot`, none of that shot's), or
    /// its member writes no `[light]`; a
    /// name or a file that cannot be read is left for the scene's own refusal. `member` reads a member's values by
    /// its name.
    static func ofSet(_ values: [String: Any], shot: String? = nil, style: Style, member: (String) throws -> [String: Any]?) throws -> [String: Any]? {
        guard let view = (values["camera"] as? [String: Any])?["view"] as? String, let dot = view.lastIndex(of: ".") else { return nil }
        let sprite = String(view[..<dot])
        let file = Table(values, path: "")
        // A shot's own sprite of the name is the one its camera sees through, as the view itself is found.
        var listed = file
        if let shot {
            guard let table = (values["shot"] as? [String: Any])?[shot] as? [String: Any] else { return nil }
            listed = Table(table, path: "shot.\(shot)")
        }
        guard let shapes = try? listed.tables("shape"),
              let entries = try? Templates.castings(shapes, templates: file.table("template")),
              let use = entries.first(where: { e in
                  guard let name = e.values["cast-member"] as? String else { return false }
                  return (e.values["id"] as? String ?? name) == sprite
              }), let name = use.values["cast-member"] as? String, let read = try member(name),
              var light = try SetFile.light(read, member: name) else { return nil }
        if let sky = light["sky"] as? String {
            do { _ = try style.hex(sky) } catch { throw LivenError("cast member \(name): light.sky: \(error)") }
        }
        // A tilt turns the picture clockwise, which with y up is a turn the other way about z.
        if let from = light["from"] as? [Any], from.count == 3, let x = Table.double(from[0]), let y = Table.double(from[1]),
           let tilt = Table.double(use.values["tilt"]), tilt != 0 {
            let a = tilt * .pi / 180
            light["from"] = [x * cos(a) + y * sin(a), -x * sin(a) + y * cos(a), from[2]]
        }
        return light
    }

    /// The refusals a light's own keys meet before they are read: an unknown key and a formula.
    static func check(_ t: Table) throws {
        try t.only(keys)
        try fixed(t)
        if let lamps = t.values["lamp"] {
            guard let list = lamps as? [Any], list.allSatisfy({ $0 is [String: Any] }) else {
                throw LivenError("\(t.here("lamp")) is a list of lamps: `[[\(t.path).lamp]]` tables")
            }
            for (k, l) in list.enumerated() {
                let lamp = Table(l as! [String: Any], path: "\(t.path).lamp[\(k)]")
                try lamp.only(Lamp.keys)
                try fixed(lamp)
            }
        }
        if let fills = t.values["fill"] {
            guard let list = fills as? [Any], list.allSatisfy({ $0 is [String: Any] }) else {
                throw LivenError("\(t.here("fill")) is a list of fill lights: `[[\(t.path).fill]]` tables")
            }
            for (k, f) in list.enumerated() {
                let fill = Table(f as! [String: Any], path: "\(t.path).fill[\(k)]")
                try fill.only(Fill.keys)
                try fixed(fill)
            }
        }
    }

    /// A light's fill lights, each checked: a `from` of three numbers not all 0, a `color` and an `amount` of 0 or more.
    static func fills(_ t: Table, style: Style) throws -> [Fill] {
        guard let list = t.values["fill"] as? [Any] else { return [] }
        var out: [Fill] = []
        for (k, f) in list.enumerated() {
            let fill = Table(f as! [String: Any], path: "\(t.path).fill[\(k)]")
            let from = try fill.require("from", try fill.numbers("from", count: [3]))
            let v = SIMD3(from[0], from[1], from[2])
            guard (v * v).sum() > 0 else { throw LivenError("\(fill.here("from")) is the way toward the fill light, so not all 0") }
            let amount = try fill.number("amount", or: Fill.defaultAmount)
            guard amount >= 0 else { throw LivenError("\(fill.here("amount")) is how strong the fill light is, 0 or more") }
            out.append(Fill(from: unit(v), color: try style.hex(try fill.string("color") ?? Fill.defaultColor), amount: amount))
        }
        return out
    }

    /// The refusal of a formula among a table's values.
    static func fixed(_ t: Table) throws {
        for key in t.values.keys.sorted() {
            if let s = t.values[key] as? String, BingoValues.isExpression(s) {
                throw LivenError("\(t.here(key)) is fixed for the movie: a light is read before any formula is worked out, so it takes a value, not `=`")
            }
        }
    }

    /// A light's lamps, each checked: an `id` given once, `at`, a `reach` more than 0 and `steps` whole, 1 to 6.
    static func lamps(_ t: Table, style: Style) throws -> [Lamp] {
        guard let list = t.values["lamp"] as? [Any] else { return [] }
        var out: [Lamp] = []
        for (k, l) in list.enumerated() {
            let lamp = Table(l as! [String: Any], path: "\(t.path).lamp[\(k)]")
            let id = try lamp.require("id", try lamp.string("id"))
            if out.contains(where: { $0.id == id }) { throw LivenError("\(lamp.here("id")) is `\(id)`, which another lamp of this light is already called") }
            let at = try lamp.require("at", try lamp.numbers("at", count: [2]))
            let reach = try lamp.require("reach", try lamp.number("reach"))
            guard reach > 0 else { throw LivenError("\(lamp.here("reach")) is how far its light reaches, px, so more than 0") }
            let steps = try lamp.number("steps", or: 2)
            guard steps == steps.rounded(), (1...6).contains(steps) else {
                throw LivenError("\(lamp.here("steps")) is how many steps its light tints in, a whole number from 1 to 6")
            }
            out.append(Lamp(id: id, x: at[0], y: at[1], color: try style.hex(try lamp.string("color") ?? Lamp.defaultColor),
                            reach: reach, steps: Int(steps), glass: try lamp.string("glass")))
        }
        return out
    }

    static func read(_ t: Table, style: Style) throws -> SceneLight {
        try check(t)
        guard let skyName = try t.string("sky") else {
            throw LivenError("\(t.here("sky")) is missing: a light states its scene's sky, a role or hex such as \"#b9dfea\"")
        }
        let sky = try style.hex(skyName)
        let n = try numbers(t)
        let soft = try t.number("soft", or: defaultSoft)
        guard soft >= 0 else { throw LivenError("\(t.here("soft")) is how wide a cast shade's edge is, px, 0 or more") }
        return SceneLight(sky: sky, from: n.from, amount: n.amount, shine: n.shine, isScene: true, lamps: try lamps(t, style: style), soft: soft,
                          fills: try fills(t, style: style))
    }

    /// A light's direction, amount and shine, each checked, a key left out at its default.
    static func numbers(_ t: Table) throws -> (from: SIMD3<Double>, amount: Double, shine: Double) {
        var from = defaultFrom
        if let f = try t.numbers("from", count: [3]) {
            let v = SIMD3(f[0], f[1], f[2])
            guard v != .zero else {
                throw LivenError("\(t.here("from")) is the direction toward the light, [x, y, z], so not all three 0")
            }
            from = unit(v)
        }
        let amount = try t.number("amount", or: defaultAmount)
        guard (0...1).contains(amount) else {
            throw LivenError("\(t.here("amount")) is how deep its shade is, from 0 to 1; 1 is the palette's own tones")
        }
        let shine = try t.number("shine", or: defaultShine)
        guard (0...1).contains(shine) else {
            throw LivenError("\(t.here("shine")) is how strong a shine is, from 0 to 1")
        }
        return (from, amount, shine)
    }
}
