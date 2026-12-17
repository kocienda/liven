import CoreGraphics
import Foundation
import LivenEngine

/// A material's pattern, `pattern = { kind = "rings", … }`, worked out by the lit finish at every point it paints:
/// its kind, where it is laid (`place`, in space or on the surface), its `seed` and its numbers and colors, each a key
/// its kind declares (`PatternKind`). Read with the material's table and chained through `like` key by key, so `wood`
/// names `rings`, `oak` sets oak's numbers and `pine` overrides them again.
public struct MaterialPattern: Equatable, Sendable {
    /// The kind, one of `PatternKind.all`; nil where the table leaves it to its family.
    public var kind: String?
    /// Where it is laid, `space` or `surface`; nil for its kind's own (`PatternKind.place`).
    public var place: String?
    /// The seed its noise is made from; nil for the mesh's own.
    public var seed: Double?
    /// Its numbers and colors by key, as written or as dialed.
    public var values: [String: Value] = [:]

    public init(kind: String? = nil, place: String? = nil, seed: Double? = nil, values: [String: Value] = [:]) {
        self.kind = kind
        self.place = place
        self.seed = seed
        self.values = values
    }

    /// One value of a pattern: a number, a color (a role or a hex, read in the style of the thing that takes it), a
    /// word, or a list of numbers (one an octave, or a point in its member's space).
    public enum Value: Equatable, Sendable {
        case number(Double)
        case color(String)
        case word(String)
        case list([Double])

        /// The value as a table writes it, for a listing.
        var written: String {
            switch self {
            case .number(let n): Style.Drawing.shown(n)
            case .color(let c), .word(let c): "\"\(c)\""
            case .list(let l): "[" + l.map { Style.Drawing.shown($0) }.joined(separator: ", ") + "]"
            }
        }
    }

    /// The pattern as an inline table, its own keys first and then the rest in name order.
    var inline: String {
        var parts: [String] = []
        if let kind { parts.append("kind = \"\(kind)\"") }
        if let place { parts.append("place = \"\(place)\"") }
        if let seed { parts.append("seed = \(Style.Drawing.shown(seed))") }
        parts += values.keys.sorted().map { "\($0) = \(values[$0]!.written)" }
        return "{ " + parts.joined(separator: ", ") + " }"
    }

    /// The keys every pattern takes besides its kind's.
    static let ownKeys = ["kind", "place", "seed"]

    /// The pattern an inline table writes, each value read by its shape alone: its kind's keys are checked once its
    /// `like` chain is followed (`checked(at:)`), since a table may leave its kind to its family. `real` is true for
    /// the pattern of a `.real` table, which may set none of the keys the dial never moves.
    init(_ t: Table, real: Bool) throws {
        if real {
            for key in MaterialPattern.ownKeys where t.has(key) {
                throw LivenError("\(t.here(key)) is the pattern's \(key == "kind" ? "kind" : key == "place" ? "placement" : "seed"), which the `real` dial never moves: write it in the material's own table")
            }
        }
        kind = try t.string("kind")
        if let kind, PatternKind.named(kind) == nil {
            throw LivenError("\(t.here("kind")) is `\(kind)`, which is no pattern (there are: \(PatternKind.all.map(\.name).joined(separator: ", ")))")
        }
        place = try t.string("place")
        if let place, !["space", "surface"].contains(place) {
            throw LivenError("\(t.here("place")) is `\(place)`: a pattern is laid in `space`, the member's own, or on the `surface`")
        }
        seed = try t.number("seed")
        for (key, any) in t.values where !MaterialPattern.ownKeys.contains(key) {
            if let n = Table.double(any) {
                values[key] = .number(n)
            } else if let s = any as? String {
                values[key] = .color(s)
            } else if let a = any as? [Any], !a.isEmpty, a.allSatisfy({ Table.double($0) != nil }) {
                values[key] = .list(a.compactMap(Table.double))
            } else {
                throw LivenError("\(t.here(key)) is a number, a color or a list of numbers")
            }
        }
    }

    /// This pattern with each key it leaves out taken from `family`'s, a pattern already followed; a pattern of
    /// another kind than its family's takes none of the family's numbers.
    func filled(from family: MaterialPattern?) -> MaterialPattern {
        guard let family else { return self }
        if let kind, let theirs = family.kind, kind != theirs { return self }
        var out = self
        out.kind = kind ?? family.kind
        out.place = place ?? family.place
        out.seed = seed ?? family.seed
        for (key, v) in family.values where out.values[key] == nil { out.values[key] = v }
        return out
    }

    /// This pattern written in millimeters, laid in px of its member's own space at `perMillimeter` px a millimeter:
    /// each value its kind's key table marks a length multiplied, a knot's along, start and death and nothing else of
    /// it, so the figure is the same at any `mm`, scaled (`[B07]`).
    func inPx(perMillimeter k: Double) -> MaterialPattern {
        guard let name = kind, let kind = PatternKind.named(name) else { return self }
        var out = self
        for (key, v) in values where kind.keys[key]?.millimeters == true {
            switch (kind.keys[key]!.shape, v) {
            case (.knot, .list(let l)) where l.count == 6 || l.count == 7:
                out.values[key] = .list([l[0] * k, l[1], l[2], l[3], l[4] * k, l[5] * k] + l.dropFirst(6))
            case (_, .number(let n)): out.values[key] = .number(n * k)
            case (_, .list(let l)): out.values[key] = .list(l.map { $0 * k })
            default: break
            }
        }
        return out
    }

    /// The pattern's real end's values over `values`, each key `real` leaves out the same at both ends.
    func checked(real: [String: Value], at here: String) throws {
        guard let name = kind else {
            if !values.isEmpty || !real.isEmpty || place != nil || seed != nil {
                throw LivenError("\(here) writes a pattern with no `kind`, and nothing it is `like` names one (there are: \(PatternKind.all.map(\.name).joined(separator: ", ")))")
            }
            return
        }
        let kind = PatternKind.named(name)!
        for (end, vs) in [("pattern", values), ("real pattern", real)] {
            for (key, v) in vs.sorted(by: { $0.key < $1.key }) {
                guard let k = kind.keys[key] else {
                    throw LivenError("\(here)'s \(end) has `\(key)`, which a `\(name)` pattern does not take (it takes: \(kind.order.joined(separator: ", ")))")
                }
                if let wrong = k.refusal(v) { throw LivenError("\(here)'s \(end) `\(key)` is \(wrong) (\(k.meaning))") }
                if end == "real pattern", k.curve == .field {
                    throw LivenError("\(here)'s real pattern sets `\(key)`, part of the pattern's field, which the `real` dial never moves: write it in the material's own pattern")
                }
            }
        }
        if let place, place == "surface", !kind.surface {
            throw LivenError("\(here)'s `\(name)` pattern is laid in space only, never on the surface")
        }
        for (key, k) in kind.keys where k.curve == .count {
            guard case .number(let r)? = real[key] else { continue }
            let c: Double
            if case .number(let n)? = values[key] { c = n } else { c = PatternKind.neutral(name, key) ?? 0 }
            if r < c {
                throw LivenError("\(here)'s real pattern has \(Style.Drawing.shown(r)) `\(key)` and its caricature \(Style.Drawing.shown(c)): the caricature's features are a subset of the real ones, so the real end has as many or more")
            }
        }
    }

    /// The pattern at `real`, 0 its caricature and 1 its real end, each key moved by its kind's curve for it, the
    /// field and the seed never moved; a color blended in `style`. A number the caricature leaves out is moved from
    /// the value the painter draws in its place (`PatternKind.neutral`), so the dial blends from what the caricature
    /// shows; a color it leaves out is the surface's own, which no word names, so the real end's is taken from the
    /// dial's middle on, as a look's color is.
    func dialed(_ r: Double, real ends: [String: Value], style: Style) -> MaterialPattern {
        guard let name = kind, let kind = PatternKind.named(name), !ends.isEmpty else { return self }
        var out = self
        let r = min(max(r, 0), 1)
        for (key, real) in ends {
            guard let k = kind.keys[key] else { continue }
            var from = values[key]
            if from == nil {
                switch real {
                case .number: from = PatternKind.neutral(name, key).map { .number($0) }
                case .color:
                    if r >= 0.5 { out.values[key] = real }
                    continue
                default: break
                }
            }
            out.values[key] = k.curve.moved(from, real, by: r, style: style)
        }
        return out
    }
}

/// A pattern kind and the keys it takes, each with what it is, its range and how the `real` dial moves it.
public struct PatternKind: Sendable {
    public let name: String
    /// Laid in space unless its pattern says otherwise: false for one laid on the surface by default.
    let space: Bool
    /// Whether it may be laid on the surface at all.
    let surface: Bool
    /// What it is, for `liven materials`.
    let meaning: String
    /// Its keys in the order they are listed.
    let order: [String]
    let keys: [String: Key]

    /// One key of a kind.
    struct Key: Sendable {
        let shape: Shape
        let curve: Curve
        let meaning: String
        /// Whether a material in millimeters writes it in millimeters (`[B07]`): every `length` but a weave's `scale`,
        /// which is a factor, the pith's place and a knot's three lengths; a way and every other number are as written.
        let millimeters: Bool

        /// What a value may be.
        enum Shape: Sendable {
            /// A number in a range.
            case number(ClosedRange<Double>)
            /// A length, px of its member's own space, more than 0.
            case length
            /// A whole count from 0 up to the most.
            case count(Double)
            /// A color, a role or a hex.
            case color
            /// A word, one of these.
            case word([String])
            /// One strength an octave, each from 0 to 1, at most 6.
            case octaves
            /// A point or a way in its member's space, three numbers.
            case point
            /// A knot: how far along the pith it leaves, px, which way round it, degrees, how far it rises toward the
            /// pith's way, degrees, its size, the knot's radius over the trunk's past its start, from 0 to 1, the
            /// trunk's radius where it springs, px, where it died, px, 0 for one that lives, and, as a seventh number
            /// if written, its check, how dark a split through its heart is, from 0 to 1.
            case knot
        }

        /// What is wrong with `v` for this key; nil where it fits.
        func refusal(_ v: MaterialPattern.Value) -> String? {
            switch (shape, v) {
            case (.number(let range), .number(let n)):
                return n.isFinite && range.contains(n) ? nil : "\(Style.Drawing.shown(n)), not from \(Style.Drawing.shown(range.lowerBound)) to \(Style.Drawing.shown(range.upperBound))"
            case (.length, .number(let n)):
                return n.isFinite && n > 0 ? nil : "\(Style.Drawing.shown(n)), not a length more than 0"
            case (.count(let most), .number(let n)):
                return n == n.rounded() && n >= 0 && n <= most ? nil : "\(Style.Drawing.shown(n)), not a whole count from 0 to \(Style.Drawing.shown(most))"
            case (.color, .color(let c)):
                return c.isEmpty ? "an empty word, not a color" : nil
            case (.word(let words), .color(let w)), (.word(let words), .word(let w)):
                return words.contains(w) ? nil : "`\(w)`, not one of \(words.map { "`\($0)`" }.joined(separator: ", "))"
            case (.octaves, .list(let l)):
                return l.count <= 6 && l.allSatisfy({ (0...1).contains($0) }) ? nil : "not one strength an octave, each from 0 to 1, at most 6"
            case (.octaves, .number(let n)):
                return (0...1).contains(n) ? nil : "\(Style.Drawing.shown(n)), not a strength from 0 to 1"
            case (.point, .list(let l)):
                return l.count == 3 && l.allSatisfy(\.isFinite) ? nil : "not three numbers, `[x, y, z]` in its member's space"
            case (.knot, .list(let l)):
                guard l.count == 6 || l.count == 7, l.allSatisfy(\.isFinite) else { return "not six or seven numbers, `[along, round, rise, size, start, dead]` and its `check`" }
                guard (-90...90).contains(l[2]) else { return "a rise of \(Style.Drawing.shown(l[2])), not from -90 to 90 degrees" }
                guard l[3] > 0, l[3] <= 1 else { return "a size of \(Style.Drawing.shown(l[3])), not more than 0 and at most 1" }
                guard l[4] >= 0, l[5] >= 0 else { return "a start or a death less than 0 px" }
                guard l.count < 7 || (0...1).contains(l[6]) else { return "a check of \(Style.Drawing.shown(l[6])), not from 0 to 1" }
                return l[5] == 0 || l[5] > l[4] ? nil : "dead at \(Style.Drawing.shown(l[5])) px, not past its start at \(Style.Drawing.shown(l[4])) px"
            default:
                return "\(v.written), the wrong kind of value"
            }
        }
    }

    /// How the `real` dial moves a key from its caricature to its real end (`[B08]`).
    enum Curve: Equatable, Sendable {
        /// Part of the pattern's field, which the dial never moves: refused at the real end.
        case field
        /// A straight blend from one end to the other.
        case blend
        /// A feature that fades in over its own stretch of the dial, from nothing of the change to all of it.
        case fade(Double, Double)
        /// One strength an octave: an octave both ends have blends, and one the caricature lacks is its real
        /// strength times the dial.
        case octaves
        /// A count whose extra features each pass a threshold of their own, evenly over the dial, so the
        /// caricature's are always a subset of the real ones: the count at `r` is the caricature's plus the real's
        /// extra times `r`, the last feature in shown by its share past its threshold.
        case count

        /// `c` moved toward `real` by the dial at `r`; `c` nil where the caricature leaves the key out.
        func moved(_ c: MaterialPattern.Value?, _ real: MaterialPattern.Value, by r: Double, style: Style) -> MaterialPattern.Value {
            func mix(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }
            switch (self, c, real) {
            case (.field, _, _):
                return c ?? real
            case (.blend, .number(let a)?, .number(let b)), (.count, .number(let a)?, .number(let b)):
                return .number(mix(a, b, r))
            case (.count, nil, .number(let b)):
                return .number(b * r)
            case (.fade(let lo, let hi), .number(let a)?, .number(let b)):
                return .number(mix(a, b, PatternKind.smoothstep(lo, hi, r)))
            case (.fade(let lo, let hi), nil, .number(let b)):
                return .number(b * PatternKind.smoothstep(lo, hi, r))
            case (.blend, .color(let a)?, .color(let b)), (.fade, .color(let a)?, .color(let b)):
                let u = self == .blend ? r : { if case .fade(let lo, let hi) = self { PatternKind.smoothstep(lo, hi, r) } else { r } }()
                return .color(Material.Look.mixed(a, b, u, in: style))
            case (.octaves, _, _):
                let a = PatternKind.strengths(c), b = PatternKind.strengths(real)
                return .list((0..<max(a.count, b.count)).map { k in
                    let ck = k < a.count ? a[k] : nil
                    let rk = k < b.count ? b[k] : ck ?? 0
                    return ck.map { mix($0, rk, r) } ?? rk * r
                })
            default:
                return r < 0.5 ? c ?? real : real
            }
        }
    }

    static func smoothstep(_ lo: Double, _ hi: Double, _ x: Double) -> Double {
        guard hi > lo else { return x >= hi ? 1 : 0 }
        let t = min(max((x - lo) / (hi - lo), 0), 1)
        return t * t * (3 - 2 * t)
    }

    static func strengths(_ v: MaterialPattern.Value?) -> [Double] {
        switch v {
        case .list(let l)?: l
        case .number(let n)?: [n]
        default: []
        }
    }

    init(_ name: String, space: Bool = true, surface: Bool = true, _ meaning: String, _ list: [(String, Key.Shape, Curve, String)]) {
        self.name = name
        self.space = space
        self.surface = surface
        self.meaning = meaning
        let common: [(String, Key.Shape, Curve, String)] = [
            ("bump", .number(0...1), .blend, "how far the pattern tilts the light, 0 for none"),
            ("gloss", .number(0...1), .blend, "how far the pattern moves the highlight's size and strength, 0 for none"),
            ("color_share", .number(0...1), .blend, "how much of the pattern's color is laid on the material's, 0 for none"),
        ]
        let all = list + common
        order = all.map(\.0)
        var keys: [String: Key] = [:]
        for (key, shape, curve, meaning) in all {
            let millimeters: Bool
            switch shape {
            case .length: millimeters = key != "scale"
            case .knot: millimeters = true
            case .point: millimeters = key == "pith"
            default: millimeters = false
            }
            keys[key] = Key(shape: shape, curve: curve, meaning: meaning, millimeters: millimeters)
        }
        self.keys = keys
    }

    /// The kind named `name`; nil for none.
    static func named(_ name: String) -> PatternKind? { all.first { $0.name == name } }

    /// The number the painter draws for a kind's number `key` where the pattern writes none (`MeshShape.Finish`'s
    /// readers, over the engine's `PatternPaint` defaults); nil for a key that is no number or has no one value, a
    /// list or a field key the dial never moves. A palette's shares are 0 here: once one share is written, a share
    /// left out is none.
    static func neutral(_ kind: String, _ key: String) -> Double? {
        switch key {
        case "bump", "gloss": return 0
        case "color_share": return 1
        default: break
        }
        switch kind {
        case "rings":
            let r = PatternPaint.Rings()
            return ["width": r.width, "spread": r.spread, "latewood": r.latewood, "latewood_edge": r.latewoodEdge, "sapwood": r.sapwood,
                    "pores": r.pores, "pore_size": r.poreSize, "pore_length": r.poreLength, "pore_dark": r.poreDark, "rays": r.rays, "ray_length": r.rayLength,
                    "ray_dark": r.rayDark][key]
        case "veins":
            let v = PatternPaint.Veins()
            return ["veins": v.veins, "width": v.width, "swell": v.swell, "dark": v.dark, "veinlets": v.veinlets, "veinlet_angle": v.veinletAngle,
                    "veinlet_reach": v.veinletReach, "cloud": v.cloud, "cloud_size": v.cloudSize, "depth": v.depth,
                    "breaks": v.breaks, "band_cloud": v.bandCloud][key]
        case "weave":
            let w = PatternPaint.Weave()
            return ["profile": w.profile, "slubs": w.slubs, "streaks": w.streaks, "fuzz": w.fuzz, "flecks": w.flecks, "rib": w.rib][key]
        case "cells":
            if key.hasPrefix("share_") { return 0 }
            let c = PatternPaint.Cells()
            return ["crease": c.crease, "crease_width": c.creaseWidth][key]
        default:
            return nil
        }
    }

    /// The four kinds, in the order they are listed.
    public static let all: [PatternKind] = [
        PatternKind("rings", surface: false, "a log's growth, its rings about a pith", [
            ("pith", .point, .field, "a point on the pith, in its member's space"),
            ("way", .point, .field, "the way the pith runs, in its member's space"),
            ("lean", .number(-1...1), .field, "how far the pith leans across its length"),
            ("bend", .number(-1...1), .field, "how far the pith bows across its length"),
            ("width", .length, .blend, "a ring's width, px"),
            ("spread", .number(0...1), .blend, "how far ring widths vary across the years"),
            ("waver", .octaves, .octaves, "how far the rings waver, a strength an octave"),
            ("latewood", .number(0...1), .blend, "the share of a ring that is latewood"),
            ("latewood_edge", .number(0...1), .blend, "how steeply latewood starts, 1 a hard edge"),
            ("early_color", .color, .blend, "earlywood's color"),
            ("late_color", .color, .blend, "latewood's color"),
            ("sapwood", .length, .blend, "the radius past which the wood is sapwood, px"),
            ("sapwood_color", .color, .blend, "sapwood's color"),
            ("pores", .count(64), .count, "pores in the earlywood, a count a ring"),
            ("pore_size", .length, .blend, "a pore's width across, px; a share of the ring where it is left out"),
            ("pore_length", .length, .blend, "a pore's length along the fiber, px"),
            ("pore_dark", .number(0...1), .blend, "how dark a pore is"),
            ("rays", .count(64), .count, "rays across the rings, a count round the pith"),
            ("ray_length", .length, .blend, "a ray's length across the rings, px"),
            ("ray_dark", .number(0...1), .fade(0.4, 1), "how dark a ray is"),
            ("taper", .number(0...1), .field, "how far a ring's radius grows a px along the pith, so rings are cones and a face along it shows one cathedral"),
            ("knot_flow", .number(0...16), .field, "how far round a knot the trunk's rings swirl, in the knot's own sizes; written, a knot's rise is measured along its own way, so a face stretches it by 1 over the sine between them"),
        ] + (1...8).map { k -> (String, Key.Shape, Curve, String) in
            ("knot_\(k)", .knot, .field, "a knot, a branch from the pith: `[along, round, rise, size, start, dead]` and a `check` if written, px along the pith, degrees round it and up toward its way, its radius over the trunk's, the trunk's radius it springs at and where it died, 0 for alive, and how dark a split through its heart is")
        }),
        PatternKind("veins", surface: false, "sheets of vein through a stone", [
            ("way", .point, .field, "the way the main veins' sheets face, in its member's space"),
            ("spacing", .length, .field, "the stretch along the way each count of main veins lies in, px; the first vein stands in its middle"),
            ("veins", .count(16), .count, "how many main veins lie in each spacing"),
            ("warp", .octaves, .octaves, "how far the sheets are bent, a strength an octave"),
            ("width", .length, .blend, "a vein's width, px"),
            ("swell", .number(0...1), .blend, "how far a vein's width swells and thins along it"),
            ("dark", .number(0...1), .blend, "how dark a vein is at its middle"),
            ("vein_color", .color, .blend, "a vein's color"),
            ("veinlets", .count(64), .count, "veinlets branching from each main vein, a count in each stretch of it as long as the longest veinlet"),
            ("veinlet_angle", .number(0...90), .blend, "the most a veinlet turns from its vein, degrees"),
            ("veinlet_reach", .length, .blend, "how far a veinlet reaches from its vein, px"),
            ("cloud", .number(0...1), .blend, "how much a cloud falls off either side of a vein"),
            ("cloud_size", .length, .blend, "how wide a vein's cloud reaches, px"),
            ("depth", .number(0...1), .fade(0.3, 1), "how far a vein lying deeper in the stone is softened"),
            ("ground_color", .color, .blend, "the stone's own color between veins"),
            ("ground", .octaves, .octaves, "how far the ground's color varies, a strength an octave"),
            ("breaks", .number(0...1), .blend, "how far a vein's strength falls along it, down to gaps"),
            ("bands", .length, .field, "the stretch along the way between two bands the veins gather into, px, clear stone between"),
            ("band_width", .length, .field, "a band's width, px; 0.35 of the stretch between bands where it is left out"),
            ("band_cloud", .number(0...1), .blend, "how far a band is clouded toward the vein's color"),
        ]),
        PatternKind("weave", space: false, "threads in a sheet, laid on its surface", [
            ("weave", .word(["plain", "twill", "satin"]), .field, "how the threads cross: `plain`, `twill` or `satin`"),
            ("twill_count", .count(8), .field, "how many threads a twill's or a satin's float passes; a satin's passes 4 at least"),
            ("twill_angle", .number(-90...90), .field, "the angle a twill's line runs at from the weft, degrees, 45 unless written; drawn at the nearest whole step a row, or as threads at its angle, held to 15 to 80"),
            ("drawn", .word(["cells", "threads"]), .field, "how a twill or a satin is drawn: `cells`, as before, or `threads`, round floats at the twill's angle with the weft in flecks, a rib of its own and its round fitted to a whole count of threads on a closed surface"),
            ("pitch", .length, .field, "the space between two threads, px"),
            ("turn", .number(-360...360), .field, "how far the weave is turned on the surface, degrees"),
            ("scale", .length, .field, "how far the weave's lengths are scaled, 1 as written"),
            ("warp_color", .color, .blend, "the warp's color"),
            ("weft_color", .color, .blend, "the weft's color"),
            ("profile", .number(0...1), .blend, "how round a thread stands, its bump's share"),
            ("slubs", .number(0...1), .blend, "how much a thread thickens and thins along its length"),
            ("streaks", .number(0...1), .blend, "how much the dye streaks down the warp"),
            ("fuzz", .number(0...1), .fade(0.5, 1), "how much loose fiber lifts off the threads, through `sheen`"),
            ("flecks", .number(0...1), .blend, "drawn as threads, how much of each dip's weft the seed may hide under the warp beside it, so the weft shows in scattered flecks"),
            ("rib", .number(0...1), .blend, "drawn as threads, how strongly a twill's rib stands, a ridge across its line kept once its threads are under the pixel"),
        ]),
        PatternKind("cells", "cells, for granite, sandstone, terrazzo and pebbled leather", [
            ("size", .length, .field, "a cell's size, px"),
            ("jitter", .number(0...1), .field, "how far a cell's middle strays from a grid's"),
            ("color_1", .color, .blend, "the first color of the palette"),
            ("color_2", .color, .blend, "the second color of the palette"),
            ("color_3", .color, .blend, "the third color of the palette"),
            ("color_4", .color, .blend, "the fourth color of the palette"),
            ("share_1", .number(0...1), .blend, "the share of cells in the first color; with every share left out, the written colors share evenly"),
            ("share_2", .number(0...1), .blend, "the share of cells in the second color"),
            ("share_3", .number(0...1), .blend, "the share of cells in the third color"),
            ("share_4", .number(0...1), .blend, "the share of cells in the fourth color"),
            ("crease", .number(0...1), .blend, "how deep the crease where cells meet is"),
            ("crease_width", .length, .blend, "how wide the crease where cells meet is, px"),
        ]),
    ]

    /// The placement a pattern of this kind is laid by where it names none.
    var place: String { space ? "space" : "surface" }

    /// The lines `liven materials` ends with: each kind, what it is and where it is laid, and under it each key it
    /// takes, in the table's order, with what it means.
    static var listing: [String] {
        var lines = ["", "pattern = { kind = \"<kind>\", place = \"space\" | \"surface\", seed = <n>, … }, a kind's keys under it:",
                     "a length and the pith's place are px, or millimeters in a material whose `unit` is `mm`, converted by its member's `mm`"]
        for kind in all {
            lines.append("\(kind.name): \(kind.meaning); laid \(kind.space ? "in space" : "on the surface") unless it says")
            lines += kind.order.map { "  \($0): \(kind.keys[$0]!.meaning)" }
        }
        return lines
    }
}

/// The `real` dial (`[B08]`): how far from a material's caricature toward its real end a thing is drawn, 0 to 1. Read
/// as `jaunt` is, from a thing's own `real` (a shape, a group or a use), the nearest group's above it, the movie's
/// top-level `real`, its style's `[material] real`, and 0. Fixed for the movie.
public enum Real {
    /// The `real` a table writes, checked: a number from 0 to 1; nil where it writes none.
    static func read(_ t: Table, _ key: String = "real") throws -> Double? {
        guard t.has(key) else { return nil }
        guard let r = Table.double(t.values[key]), r.isFinite, (0...1).contains(r) else {
            throw LivenError("\(t.here(key)) is how far from a material's caricature toward its real end a thing is drawn, a number from 0 (the caricature) to 1 (the real end)" + t.note(key))
        }
        return r
    }
}

/// The tone curve (`[B06]`): a filmic shoulder laid on once where the lit finish's color is encoded, so light past its
/// knee rolls into white rather than clipping. Its strength is a light's `tone`, else its style's `[material] tone`,
/// else 0, none. Flat art is never toned.
public enum Tone {
    /// The `tone` a table writes, checked: a number from 0 to 1; nil where it writes none.
    static func read(_ t: Table, _ key: String = "tone") throws -> Double? {
        guard t.has(key) else { return nil }
        guard let r = Table.double(t.values[key]), r.isFinite, (0...1).contains(r) else {
            throw LivenError("\(t.here(key)) is the tone curve's shoulder, how far bright light under the lit finish rolls into white, a number from 0 (none, clipped as it always was) to 1" + t.note(key))
        }
        return r
    }
}

extension Material.Look {
    /// `a` and `b` blended at `u` as two colors in `style`, written as a hex word; `a` where either cannot be read,
    /// which the load refuses first (`Scene.checkMaterialLook`).
    static func mixed(_ a: String, _ b: String, _ u: Double, in style: Style) -> String {
        guard u > 0, a != b else { return a }
        guard u < 1 else { return b }
        guard let x = MeshShape.Finish.color(a, in: style), let y = MeshShape.Finish.color(b, in: style) else { return a }
        return Bingo.hexWord(Ink.mix(x, y, u))
    }

    /// The value a lit mesh takes for the number `key` where neither it nor its material writes one.
    static func neutral(_ key: String) -> Double {
        switch key {
        case "opacity": 1
        case "highlight": MeshShape.Finish.plain.strength
        case "highlight_size": MeshShape.Finish.plain.size
        case "mottle_size", "grain_size": MeshShape.Finish.plainVariationSize
        default: 0
        }
    }

    /// This look at `r` toward `real`, each key `real` writes moved straight from its caricature, a key it leaves
    /// out the same at both ends.
    func dialed(_ r: Double, toward real: Material.Look, style: Style) -> Material.Look {
        var out = self
        let r = min(max(r, 0), 1)
        guard r > 0 else { return out }
        for key in Material.Look.keys {
            guard let b = real[key] else { continue }
            if let to = b as? String {
                out[key] = (self[key] as? String).map { Material.Look.mixed($0, to, r, in: style) } ?? (r < 0.5 ? nil : to)
            } else if let to = b as? Double {
                let from = self[key] as? Double ?? Material.Look.neutral(key)
                out[key] = from + (to - from) * r
            }
        }
        return out
    }
}

extension Scene {
    /// Each thing's `realOf`: its own `real`, else the nearest group's above it, else `movie`, the movie's own or its
    /// style's. A cast member's use is a group, so a use's `real` reaches every part and shape of it.
    static func resolveReals(groups: inout [Actor], actors: inout [Actor], movie: Double) {
        var known: [Int: Double] = [:]
        func ofGroup(_ g: Int) -> Double {
            if let k = known[g] { return k }
            var seen: Set<Int> = []
            var up: Int? = g
            var found = movie
            while let u = up, seen.insert(u).inserted {
                if let own = groups[u].real { found = own; break }
                up = groups[u].parent
            }
            known[g] = found
            return found
        }
        for g in groups.indices { groups[g].realOf = ofGroup(g) }
        for i in actors.indices { actors[i].realOf = actors[i].real ?? actors[i].parent.map(ofGroup) ?? movie }
    }

    /// The `real:` line of `liven check`, where some lit mesh is made of a material with a real end or a pattern: the
    /// movie's dial, where it comes from, and how many things set their own. Nil where none is, as every movie
    /// written before the dial is, since no material had a real end to move toward.
    var realLine: String? {
        let dialed = actors.contains { a in
            guard (a.shape as? MeshShape)?.finish != nil, let name = a.madeOf, let m = env.style.material(name) else { return false }
            return m.hasRealEnd || m.pattern != nil
        }
        guard dialed else { return nil }
        let from = real != nil ? "the movie's" : env.style.real > 0 ? "the style's" : "none set"
        let own = (groups + actors).filter { $0.real != nil }.count
        let things = own == 0 ? "" : own == 1 ? ", 1 thing sets its own" : ", \(own) things set their own"
        return "real: \(Jaunt.written(real ?? env.style.real)) (\(from))\(things)"
    }
}
