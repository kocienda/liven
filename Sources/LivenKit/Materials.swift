import Foundation

/// A material's five numbers and nothing else, plain values with no reference in them: what the scene freezes for
/// each thing when it is read (`ActorCells`), so a reader in the sweep takes them where they stand.
struct MaterialNumbers: Equatable, Sendable {
    let bounce: Double
    let friction: Double
    let give: Double
    let ring: Double
    let weight: Double

    init(_ m: Material) {
        (bounce, friction, give, ring, weight) = (m.bounce, m.friction, m.give, m.ring, m.weight)
    }

    /// The number under `key`, as `Material`'s subscript gives it; nil for a key that is not one of the five.
    subscript(key: String) -> Double? {
        switch key {
        case "bounce": bounce
        case "friction": friction
        case "give": give
        case "ring": ring
        case "weight": weight
        default: nil
        }
    }
}

/// What a thing is made of, under a name, read from a style's or a movie's `[material.<name>]` table: five numbers
/// that say how it bounces, grips, gives, rings and weighs, which every reader of those numbers takes from it, and
/// its look under the lit finish (`Look`). A table may name its family with `like` and take every key it leaves out
/// from it, then from that one's family, and last at the neutral value; `Style.material(_:)` gives a material so
/// resolved.
public struct Material: Equatable, Sendable {
    /// How much speed it gives back as one side of a contact, from 0 to 1.
    public var bounce: Double
    /// How much it grips as one side of a contact, from 0 to 1.
    public var friction: Double
    /// How far it deforms, as a share of its size: under its own weight at rest, and in proportion when struck.
    public var give: Double
    /// How a deformation ends: 0 eases back once and stops, 1 wobbles past true several times.
    public var ring: Double
    /// How heavy it is beside other things of its size; 1 is what every body weighs with no material.
    public var weight: Double
    /// How it looks under the lit finish; each key nil where neither it nor its family writes one.
    public var look = Look()
    /// The material it is like, its family, which gives every key it leaves out; nil for none.
    public var like: String?
    /// The unit its pattern's lengths are written in: `mm`, millimeters, converted by its member's `mm` (px per
    /// millimeter at the member's written size), or nil for px of the member's own space, as every material was written
    /// before it (`[B07]`). Taken from its family where its own table leaves it out.
    public var unit: String?
    /// Its pattern, `pattern = { kind = … }`, at its caricature end, its `like` chain followed key by key; nil for none.
    public var pattern: MaterialPattern?
    /// Its real end, `[material.<name>.real]`: the look keys it writes there, each moved from the caricature's by the
    /// `real` dial (`dialed(_:style:)`), a key it leaves out the same at both ends.
    public var realLook = Look()
    /// Its real end's pattern values, each moved by its kind's curve for it; never its kind, placement, seed or field.
    public var realPattern: [String: MaterialPattern.Value] = [:]
    /// The keys its own table writes, `like` not among them: the rest are its family's, or neutral.
    var written: Set<String> = []
    /// Where its table is, the file and the table's path, for a refusal of its `like`.
    var source = ""
    var path = ""

    /// A material's look under the lit finish (`MeshShape.Finish`), each key as a mesh writes it and with its
    /// meaning, and `color` and `opacity`, which a lit mesh takes where it writes neither. A color is as written, a
    /// role or a hex, read in the style of the thing that takes it.
    public struct Look: Equatable, Sendable {
        public var color: String?
        public var opacity: Double?
        public var highlight: Double?
        public var highlightSize: Double?
        public var scatter: Double?
        public var scatterColor: String?
        public var mottle: Double?
        public var mottleSize: Double?
        public var grain: Double?
        public var grainSize: Double?
        public var sheen: Double?
        public var sheenColor: String?
        public var wet: Double?
        public var anisotropy: Double?
        public var coat: Double?
        public var coatSize: Double?
        public var fresnel: Double?
        /// How much of the sky and the ground it reflects: written at its real end alone, so the dial moves it from
        /// none at the caricature to the real end's own.
        public var reflection: Double?
        /// How worn it is where it stands proud and how much grime its hollows hold, 0 to 1, and the tone a worn
        /// place eases toward; nil lifts its own color.
        public var wear: Double?
        public var wearColor: String?
        public init() {}

        /// The look keys as a table writes them, in the order they are printed.
        static let keys = ["color", "opacity", "highlight", "highlight_size", "scatter", "scatter_color", "mottle", "mottle_size",
                           "grain", "grain_size", "sheen", "sheen_color", "wet",
                           "anisotropy", "coat", "coat_size", "fresnel", "reflection", "wear", "wear_color"]
        /// The keys whose value is a color.
        static let colorKeys: Set<String> = ["color", "scatter_color", "sheen_color", "wear_color"]
        /// The keys whose value is a length, px of a member's own space, more than 0.
        static let lengthKeys: Set<String> = ["mottle_size", "grain_size"]

        /// The value under `key`: a `String` for a color, a `Double` for the rest; nil where it has none.
        subscript(key: String) -> Any? {
            get {
                switch key {
                case "color": color
                case "opacity": opacity
                case "highlight": highlight
                case "highlight_size": highlightSize
                case "scatter": scatter
                case "scatter_color": scatterColor
                case "mottle": mottle
                case "mottle_size": mottleSize
                case "grain": grain
                case "grain_size": grainSize
                case "sheen": sheen
                case "sheen_color": sheenColor
                case "wet": wet
                case "anisotropy": anisotropy
                case "coat": coat
                case "coat_size": coatSize
                case "fresnel": fresnel
                case "reflection": reflection
                case "wear": wear
                case "wear_color": wearColor
                default: nil
                }
            }
            set {
                switch key {
                case "color": color = newValue as? String
                case "opacity": opacity = newValue as? Double
                case "highlight": highlight = newValue as? Double
                case "highlight_size": highlightSize = newValue as? Double
                case "scatter": scatter = newValue as? Double
                case "scatter_color": scatterColor = newValue as? String
                case "mottle": mottle = newValue as? Double
                case "mottle_size": mottleSize = newValue as? Double
                case "grain": grain = newValue as? Double
                case "grain_size": grainSize = newValue as? Double
                case "sheen": sheen = newValue as? Double
                case "sheen_color": sheenColor = newValue as? String
                case "wet": wet = newValue as? Double
                case "anisotropy": anisotropy = newValue as? Double
                case "coat": coat = newValue as? Double
                case "coat_size": coatSize = newValue as? Double
                case "fresnel": fresnel = newValue as? Double
                case "reflection": reflection = newValue as? Double
                case "wear": wear = newValue as? Double
                case "wear_color": wearColor = newValue as? String
                default: break
                }
            }
        }
    }

    public init(bounce: Double = Material.neutral.bounce, friction: Double = Material.neutral.friction,
                give: Double = Material.neutral.give, ring: Double = Material.neutral.ring, weight: Double = Material.neutral.weight,
                look: Look = Look(), like: String? = nil) {
        self.bounce = bounce
        self.friction = friction
        self.give = give
        self.ring = ring
        self.weight = weight
        self.look = look
        self.like = like
    }

    private init(neutral: ()) {
        bounce = 0.5
        friction = 0.2
        give = 0
        ring = 0
        weight = 1
    }

    /// The values of a key a table leaves out, which are what a thing with no material does: a body's bounce and
    /// friction where `collide` writes neither, no give, no ring, and the mass every body has.
    public static let neutral = Material(neutral: ())

    /// Whether a body's mass is its material's `weight` times its area, in `areaUnit`s, rather than its `weight`
    /// alone. Alone, a `metal` coin and a `metal` cart weigh the same; by area, the cart outweighs the coin. Kept alone:
    /// a body's area changes as its shape is scaled and a spring reads its mass once, so a mass by area would be one
    /// mass in a contact and another on a spring. The Materials reel's first passage is where it is looked at.
    static let weighsByArea = false
    /// The area a body of `weight` 1 weighs 1 at, where mass is by area: a 100 px square.
    static let areaUnit = 100.0 * 100.0

    /// The five physics keys, in the order they are written and printed.
    public static let keys = ["bounce", "friction", "give", "ring", "weight"]
    /// Every key a table takes: `like`, the five, the look's, then its pattern's unit, its pattern and its real end.
    static let tableKeys = ["like"] + keys + Look.keys + ["unit", "pattern", "real"]
    /// The units a pattern's lengths may be written in.
    static let units = ["px", "mm"]
    /// Every key its real end takes: the look's and its pattern; the physics are what it is, at both ends.
    static let realKeys = Look.keys + ["pattern"]

    /// Two materials are one where every key they resolve to is: where their tables are, and which keys each writes
    /// itself, are no part of what they are.
    public static func == (a: Material, b: Material) -> Bool {
        a.bounce == b.bounce && a.friction == b.friction && a.give == b.give && a.ring == b.ring && a.weight == b.weight
            && a.look == b.look && a.like == b.like && a.unit == b.unit && a.pattern == b.pattern && a.realLook == b.realLook && a.realPattern == b.realPattern
    }

    /// What each key says, for a refusal and the listing.
    static let meanings = [
        "bounce": "how much speed it gives back as one side of a contact",
        "friction": "how much it grips as one side of a contact",
        "give": "how far it deforms, as a share of its size",
        "ring": "how a deformation ends, 0 easing back once and 1 wobbling past true",
        "weight": "how heavy it is beside other things of its size, 1 what a body weighs with no material",
    ]

    /// The number under `key`; nil for a key that is not one of the five.
    public subscript(key: String) -> Double? {
        switch key {
        case "bounce": bounce
        case "friction": friction
        case "give": give
        case "ring": ring
        case "weight": weight
        default: nil
        }
    }

    /// The material a `[material.<name>]` table writes, each key it leaves out the neutral value until its `like`
    /// chain is resolved (`resolved(_:in:)`). `source` names the file the table is in, for a refusal, which names the
    /// file, the table and the key.
    init(_ t: Table, source: String) throws {
        func refuse(_ key: String, _ range: String) -> LivenError {
            LivenError("\(source): \(t.here(key)) is \(range) (\(Material.meanings[key]!))")
        }
        do { try t.only(Material.tableKeys) } catch { throw LivenError("\(source): \(error)") }
        self = .neutral
        self.source = source
        path = t.path
        do { like = try t.string("like") } catch { throw LivenError("\(source): \(error)") }
        if let like, like.isEmpty { throw LivenError("\(source): \(t.here("like")) names the material it is like, its family, not an empty word") }
        for key in Material.keys {
            let n: Double?
            do { n = try t.number(key) } catch { throw LivenError("\(source): \(error)") }
            guard let n else { continue }
            written.insert(key)
            if key == "weight" {
                guard n > 0, n.isFinite else { throw refuse(key, "a number more than 0") }
                weight = n
                continue
            }
            guard (0...1).contains(n) else { throw refuse(key, "from 0 to 1") }
            switch key {
            case "bounce": bounce = n
            case "friction": friction = n
            case "give": give = n
            default: ring = n
            }
        }
        let (own, keys) = try Material.readLook(t, source: source)
        // A reflection is the real end's alone: the caricature's flat sky reflects nothing.
        if keys.contains("reflection") {
            throw LivenError("\(source): \(t.here("reflection")) is how much the material reflects at its real end alone, so the caricature reflects nothing: write it under its `real` table")
        }
        look = own
        written.formUnion(keys)
        let unit: String?
        do { unit = try t.string("unit") } catch { throw LivenError("\(source): \(error)") }
        if let unit {
            guard Material.units.contains(unit) else {
                throw LivenError("\(source): \(t.here("unit")) is `\(unit)`: a pattern's lengths are written in `px`, of the member's own space, or in `mm`, millimeters, which its member's `mm` converts")
            }
            self.unit = unit == "px" ? nil : unit
            written.insert("unit")
        }
        if t.has("pattern") {
            guard let p = try? t.table("pattern") else {
                throw LivenError("\(source): \(t.here("pattern")) is an inline table, `pattern = { kind = \"rings\", … }`")
            }
            do { pattern = try MaterialPattern(p, real: false) } catch { throw LivenError("\(source): \(error)") }
        }
        if t.has("real") {
            guard let r = try? t.table("real") else {
                throw LivenError("\(source): \(t.here("real")) is the material's real end, a table of the look keys and the `pattern` it moves to as the `real` dial rises")
            }
            for key in r.values.keys.sorted() where !Material.realKeys.contains(key) {
                let why = Material.keys.contains(key) || key == "like"
                    ? "is what the material is, the same at both ends of the dial: write it in its own table"
                    : "is no key of a material's real end (it takes: \(Material.realKeys.joined(separator: ", ")))"
                throw LivenError("\(source): \(r.here(key)) \(why)")
            }
            let (end, _) = try Material.readLook(r, source: source)
            realLook = end
            if r.has("pattern") {
                guard let p = try? r.table("pattern") else {
                    throw LivenError("\(source): \(r.here("pattern")) is an inline table of the pattern's numbers and colors at the real end")
                }
                do { realPattern = try MaterialPattern(p, real: true).values } catch { throw LivenError("\(source): \(error)") }
            }
        }
    }

    /// The look keys `t` writes, each checked, and which they are.
    static func readLook(_ t: Table, source: String) throws -> (Look, Set<String>) {
        var look = Look()
        var written: Set<String> = []
        for key in Look.keys {
            if Look.colorKeys.contains(key) {
                let word: String?
                do { word = try t.string(key) } catch { throw LivenError("\(source): \(error)") }
                guard let word else { continue }
                guard !word.isEmpty else { throw LivenError("\(source): \(t.here(key)) is a color, a role or a hex, not an empty word") }
                look[key] = word
            } else {
                let n: Double?
                do { n = try t.number(key) } catch { throw LivenError("\(source): \(error)") }
                guard let n else { continue }
                if Look.lengthKeys.contains(key) {
                    guard n > 0, n.isFinite else { throw LivenError("\(source): \(t.here(key)) is a length, px of its member's own space, more than 0") }
                } else {
                    guard (0...1).contains(n) else { throw LivenError("\(source): \(t.here(key)) is from 0 to 1") }
                }
                look[key] = n
            }
            written.insert(key)
        }
        return (look, written)
    }

    /// This material with every key its own table leaves out taken from `family`, a material already resolved: what
    /// it is once its `like` is followed.
    func filled(from family: Material) -> Material {
        var out = self
        for key in Material.keys where !written.contains(key) {
            switch key {
            case "bounce": out.bounce = family.bounce
            case "friction": out.friction = family.friction
            case "give": out.give = family.give
            case "ring": out.ring = family.ring
            default: out.weight = family.weight
            }
        }
        for key in Look.keys where !written.contains(key) { out.look[key] = family.look[key] }
        if !written.contains("unit") { out.unit = family.unit }
        for key in Look.keys where realLook[key] == nil { out.realLook[key] = family.realLook[key] }
        // A pattern of another kind than its family's takes none of its family's numbers, at either end.
        let sameKind = pattern?.kind == nil || family.pattern?.kind == nil || pattern?.kind == family.pattern?.kind
        out.pattern = pattern.map { $0.filled(from: family.pattern) } ?? family.pattern
        if sameKind { for (key, v) in family.realPattern where out.realPattern[key] == nil { out.realPattern[key] = v } }
        return out
    }

    /// The material `name` as found in `layers`, nearest first, its `like` chain followed and each key it leaves
    /// out taken from its family: nil where no layer has it. A `like` naming the material's own name is the one of
    /// that name in a layer further down, so a movie's `[material.wood]` with `like = "wood"` changes the lent wood by
    /// the keys it writes. A `like` naming no material, or a chain that comes back to itself, is refused, naming the
    /// chain.
    static func resolved(_ name: String, in layers: [[String: Material]]) throws -> Material? {
        guard let m = try resolved(name, from: 0, in: layers, chain: []) else { return nil }
        try m.checkPattern()
        return m
    }

    /// Its pattern checked once its chain is followed, when its kind is known: each key one its kind takes, in its
    /// range, the real end setting nothing the dial never moves and no fewer features than the caricature.
    func checkPattern() throws {
        do { try (pattern ?? MaterialPattern()).checked(real: realPattern, at: "`\(path)`") } catch { throw LivenError("\(source): \(error)") }
    }

    /// This material at `real`, 0 its caricature and 1 its real end (`[B08]`): each look key and pattern value its
    /// real end writes moved from its caricature by its curve, colors blended in `style`, and the field, the seed and
    /// every physics number as they are. At 0, or with no real end, it is itself.
    public func dialed(_ real: Double, style: Style) -> Material {
        guard real > 0, hasRealEnd else { return self }
        var out = self
        out.look = look.dialed(real, toward: realLook, style: style)
        out.pattern = pattern?.dialed(real, real: realPattern, style: style)
        return out
    }

    /// Whether it has a real end to dial toward.
    var hasRealEnd: Bool { realLook != Look() || !realPattern.isEmpty }

    private static func resolved(_ name: String, from start: Int, in layers: [[String: Material]], chain: [(name: String, layer: Int)]) throws -> Material? {
        guard let layer = layers.indices.dropFirst(start).first(where: { layers[$0][name] != nil }) else { return nil }
        let m = layers[layer][name]!
        let here = chain + [(name, layer)]
        guard let like = m.like else { return m }
        let next = like == name ? layer + 1 : 0
        let said = (here.map(\.name) + [like]).joined(separator: " ← ")
        if let k = layers.indices.dropFirst(next).first(where: { layers[$0][like] != nil }), here.contains(where: { $0.name == like && $0.layer == k }) {
            throw LivenError("\(m.source): `\(m.path).like` names `\(like)`, and its chain comes back to itself: \(said)")
        }
        guard let family = try resolved(like, from: next, in: layers, chain: here) else {
            let lent = like == name ? ", and none of that name is lent under it" : ", which no material is"
            throw LivenError("\(m.source): `\(m.path).like` names `\(like)`\(lent): \(said)")
        }
        return m.filled(from: family)
    }

    /// The materials a `material` table holds, by name: each `[material.<name>]` under it.
    static func read(_ t: Table, source: String) throws -> [String: Material] {
        var out: [String: Material] = [:]
        for name in t.values.keys.sorted() {
            // `[material] real` is the style's dial and `[material] tone` its tone curve, neither a material.
            if name == "tone" {
                guard t.values[name] is [String: Any] else { continue }
                throw LivenError("\(source): \(t.here(name)) is the tone curve a style sets, a number from 0 to 1; name the material otherwise")
            }
            if name == "real" {
                guard t.values[name] is [String: Any] else { continue }
                throw LivenError("\(source): \(t.here(name)) is the `real` dial a style sets, a number from 0 to 1; name the material otherwise")
            }
            let table: Table?
            do { table = try t.table(name) } catch { throw LivenError("\(source): \(error)") }
            guard let table else { continue }
            out[name] = try Material(table, source: source)
        }
        return out
    }

    /// The material's line in `liven materials`: its name padded to `width` and never cut, then its five numbers,
    /// then the look keys its own table writes, in the table's order.
    func line(named name: String, width: Int = 10) -> String {
        let numbers = Material.keys.map { "\($0) \(Style.Drawing.shown(self[$0]!))" }.joined(separator: "  ")
        let look = Look.keys.filter(written.contains)
        let real = Look.keys.filter { realLook[$0] != nil } + realPattern.keys.sorted().map { "pattern." + $0 }
        return "\(name.padding(toLength: max(width, name.count), withPad: " ", startingAt: 0)) \(numbers)"
            + (look.isEmpty ? "" : "  look " + look.joined(separator: ", "))
            + (pattern?.kind.map { "  pattern \($0)" + (unit.map { " in \($0)" } ?? "") } ?? "")
            + (real.isEmpty ? "" : "  real " + real.joined(separator: ", "))
    }

    /// The chain `name` is found by in `layers`, nearest first: the name, then each material it is `like` in turn, a
    /// `like` of its own name followed into the layer below and not said twice, so `oak` like `wood` is
    /// `["oak", "wood"]` and a material like nothing is itself alone. Its last name is its family.
    static func chain(_ name: String, in layers: [[String: Material]]) -> [String] {
        var out = [name], current = name, start = 0
        for _ in 0..<64 {
            guard let layer = layers.indices.dropFirst(start).first(where: { layers[$0][current] != nil }),
                  let like = layers[layer][current]!.like else { break }
            if like == current { start = layer + 1 } else { start = 0; out.append(like) }
            current = like
        }
        return out
    }

    /// The materials `names` by family, families in name order and each family's members under it in name order:
    /// a family is the last of a material's chain (`chain(_:in:)`), and a material like nothing is a family of its
    /// own, with or without members.
    static func families(of names: some Sequence<String>, in layers: [[String: Material]]) -> [(family: String, members: [String])] {
        var byFamily: [String: [String]] = [:]
        for name in names {
            let family = chain(name, in: layers).last!
            byFamily[family, default: []].append(contentsOf: family == name ? [] : [name])
        }
        return byFamily.keys.sorted().map { ($0, byFamily[$0]!.sorted()) }
    }
}

public extension Style {
    /// The materials laid under every style: the `[material.<name>]` tables of the `materials.toml` of the carried
    /// folders `StyleCast.underlayOrder` names, with any their own looks write, the first folder's winning, as `underlay` lays
    /// their colors, each with its `like` chain followed among them (`Material.resolved(_:in:)`). Read from the
    /// files once; empty where the engine's resource bundle is not found.
    static let underlayMaterials: [String: Material] = {
        let tables = underlayTables
        var out: [String: Material] = [:]
        for name in tables.keys { out[name] = (try? Material.resolved(name, in: [tables])) ?? nil }
        return out
    }()

    /// The materials laid under every style as their tables write them, each `like` not yet followed.
    static let underlayTables: [String: Material] = {
        var out: [String: Material] = [:]
        for folder in StyleCast.underlayFolders {
            // The folder's `materials.toml`, and under its look's own any its look still writes.
            var tables = (try? folder.materialTables()) ?? [:]
            var source = folder.url.appendingPathComponent(StyleFolder.materialsFile).path
            if let file = folder.file(ofLook: folder.name), let values = try? TOML.parse(String(contentsOf: file, encoding: .utf8)),
               let own = values["material"] as? [String: Any], !own.isEmpty {
                for (name, t) in own { tables[name] = t }
                source = file.path
            }
            guard let read = try? Material.read(Table(tables, path: "material"), source: source) else { continue }
            for (name, material) in read where out[name] == nil { out[name] = material }
        }
        return out
    }()

    /// The material named `name`, its `like` chain followed: this style's own, else the one laid under every style;
    /// nil where neither has it, or where its chain is refused (`checkMaterials`, which every load runs). A name is
    /// found in the style's own first at every link of a chain, so a style or a movie that writes `wood` changes
    /// every lent material `like` it.
    func material(_ name: String) -> Material? {
        guard !materials.isEmpty else { return Style.underlayMaterials[name] }
        return (try? Material.resolved(name, in: [materials, Style.underlayTables])) ?? nil
    }

    /// Each of this style's own materials resolved, so a `like` naming no material, or a chain that comes back to
    /// itself, is refused when the style or the movie that writes it is read, naming the file and the chain.
    func checkMaterials() throws {
        for name in materials.keys.sorted() { _ = try Material.resolved(name, in: [materials, Style.underlayTables]) }
    }

    /// Every material a thing in this style may name, by name: the ones laid under every style, this style's own over
    /// them.
    var allMaterials: [String: Material] {
        guard !materials.isEmpty else { return Style.underlayMaterials }
        var out: [String: Material] = [:]
        for name in Set(materials.keys).union(Style.underlayTables.keys) { out[name] = material(name) }
        return out
    }

    /// The names of every material a thing in this style may name, in name order: what the inspector's Material
    /// pop-up offers.
    var materialNames: [String] { allMaterials.keys.sorted() }

    /// The names of the materials laid under every style, in name order: those a thing may name in any look.
    static var underlayMaterialNames: [String] { underlayMaterials.keys.sorted() }

    /// The chain the material `name` is found by, nearest first, `["oak", "wood"]`: this style's own tables, then
    /// those laid under every style (`Material.chain(_:in:)`).
    func materialChain(_ name: String) -> [String] {
        Material.chain(name, in: materials.isEmpty ? [Style.underlayTables] : [materials, Style.underlayTables])
    }

    /// Every material a thing in this style may name, by family: each family in name order with its members under it,
    /// what `liven materials` lists and the inspector's Material pop-up offers.
    var materialFamilies: [(family: String, members: [String])] {
        Material.families(of: allMaterials.keys, in: materials.isEmpty ? [Style.underlayTables] : [materials, Style.underlayTables])
    }

    /// The materials laid under every style, by family: those a thing may name in any look.
    static var underlayMaterialFamilies: [(family: String, members: [String])] {
        Material.families(of: underlayMaterials.keys, in: [underlayTables])
    }

    /// The refusal of a material named nowhere, with the names there are.
    func unknownMaterial(_ name: String) -> LivenError {
        LivenError("no material `\(name)` in style `\(self.name)` or the ones laid under it (it has: \(allMaterials.keys.sorted().joined(separator: ", ")))")
    }

    /// `liven materials`' lines: each family a thing may name in name order, its members under it indented, each line
    /// its five numbers as found and the look keys its own table writes, then what the keys say and the neutral values.
    var materialsText: [String] {
        let all = allMaterials
        let width = (all.keys.map(\.count).max() ?? 10) + 2
        var lines: [String] = []
        for (family, members) in materialFamilies {
            lines.append(all[family]!.line(named: family, width: width))
            lines += members.map { all[$0]!.line(named: "  " + $0, width: width) }
        }
        return lines + [
            "",
            "a shape, a group, a part, a cast member or a use names one with material = \"<name>\"; the nearest wins",
            "a member stands under its family, which gives each key its own table leaves out; look: the look keys its own table writes",
            "pattern: the kind its pattern is; real: the keys its real end, [material.<name>.real], moves toward as the `real` dial rises",
            "unit: what its pattern's lengths are written in, px of its member's own space unless it says `mm`, millimeters, which a cast member's top-level `mm`, px per millimeter at its written size, converts",
            "real: \(Jaunt.written(real)), how far toward its real end a thing is drawn where neither it nor its movie sets `real`, 0 to 1",
        ] + Material.keys.map { "\($0): \(Material.meanings[$0]!), \(Style.Drawing.shown(Material.neutral[$0]!)) where a table leaves it out" }
            + PatternKind.listing
    }
}
