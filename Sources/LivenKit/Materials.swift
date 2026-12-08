import Foundation

/// What a thing is made of: five numbers under a name, read from a style's or a movie's `[material.<name>]` table.
/// A material carries no finish and no color; it says how a thing bounces, grips, gives, rings and weighs, and every
/// reader of those numbers takes them from it.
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

    public init(bounce: Double = Material.neutral.bounce, friction: Double = Material.neutral.friction,
                give: Double = Material.neutral.give, ring: Double = Material.neutral.ring, weight: Double = Material.neutral.weight) {
        self.bounce = bounce
        self.friction = friction
        self.give = give
        self.ring = ring
        self.weight = weight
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

    /// The five keys, in the order they are written and printed.
    public static let keys = ["bounce", "friction", "give", "ring", "weight"]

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

    /// The material a `[material.<name>]` table writes, each key it leaves out the neutral value. `source` names the
    /// file the table is in, for a refusal, which names the file, the table and the key.
    init(_ t: Table, source: String) throws {
        func refuse(_ key: String, _ range: String) -> LivenError {
            LivenError("\(source): \(t.here(key)) is \(range) (\(Material.meanings[key]!))")
        }
        do { try t.only(Material.keys) } catch { throw LivenError("\(source): \(error)") }
        self = .neutral
        for key in Material.keys {
            let n: Double?
            do { n = try t.number(key) } catch { throw LivenError("\(source): \(error)") }
            guard let n else { continue }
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
    }

    /// The materials a `material` table holds, by name: each `[material.<name>]` under it.
    static func read(_ t: Table, source: String) throws -> [String: Material] {
        var out: [String: Material] = [:]
        for name in t.values.keys.sorted() {
            let table: Table?
            do { table = try t.table(name) } catch { throw LivenError("\(source): \(error)") }
            guard let table else { continue }
            out[name] = try Material(table, source: source)
        }
        return out
    }

    /// The material's line in `liven materials`: its name and its five numbers.
    func line(named name: String) -> String {
        let numbers = Material.keys.map { "\($0) \(Style.Drawing.shown(self[$0]!))" }.joined(separator: "  ")
        return "\(name.padding(toLength: 10, withPad: " ", startingAt: 0)) \(numbers)"
    }
}

public extension Style {
    /// The materials laid under every style: the `[material.<name>]` tables of the carried folders
    /// `StyleCast.underlayOrder` names, each folder's own look's, the first folder's winning, as `underlay` lays
    /// their colors. Read from the files once; empty where the engine's resource bundle is not found.
    static let underlayMaterials: [String: Material] = {
        var out: [String: Material] = [:]
        for folder in StyleCast.underlayFolders {
            guard let file = folder.file(ofLook: folder.name),
                  let values = try? TOML.parse(String(contentsOf: file, encoding: .utf8)),
                  let tables = values["material"] as? [String: Any],
                  let read = try? Material.read(Table(tables, path: "material"), source: file.path) else { continue }
            for (name, material) in read where out[name] == nil { out[name] = material }
        }
        return out
    }()

    /// The material named `name`: this style's own, else the one laid under every style; nil where neither has it.
    func material(_ name: String) -> Material? { materials[name] ?? Style.underlayMaterials[name] }

    /// Every material a thing in this style may name, by name: the ones laid under every style, this style's own over
    /// them.
    var allMaterials: [String: Material] { Style.underlayMaterials.merging(materials) { _, own in own } }

    /// The names of every material a thing in this style may name, in name order: what the inspector's Material
    /// pop-up offers.
    public var materialNames: [String] { allMaterials.keys.sorted() }

    /// The names of the materials laid under every style, in name order: those a thing may name in any look.
    public static var underlayMaterialNames: [String] { underlayMaterials.keys.sorted() }

    /// The refusal of a material named nowhere, with the names there are.
    func unknownMaterial(_ name: String) -> LivenError {
        LivenError("no material `\(name)` in style `\(self.name)` or the ones laid under it (it has: \(allMaterials.keys.sorted().joined(separator: ", ")))")
    }

    /// `liven materials`' lines: each material a thing may name, in name order, with its five numbers, then what the
    /// keys say and the neutral values.
    var materialsText: [String] {
        let all = allMaterials
        return all.keys.sorted().map { all[$0]!.line(named: $0) } + [
            "",
            "a shape, a group, a part, a cast member or a use names one with material = \"<name>\"; the nearest wins",
        ] + Material.keys.map { "\($0): \(Material.meanings[$0]!), \(Style.Drawing.shown(Material.neutral[$0]!)) where a table leaves it out" }
    }
}
