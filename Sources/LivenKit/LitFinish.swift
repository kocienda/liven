import Foundation
import CoreGraphics
import LivenEngine
import simd

extension MeshShape {
    /// A mesh's `finish = "lit"`: painted smooth in linear light from its one color rather than stepped in tones, with
    /// a highlight `highlight` strong and `highlight_size` broad, each from 0 to 1 and each, where it writes none,
    /// its material's (`Material.Look`, found through its `like` chain), and a terminator widened and tinted toward `scatter_color` by `scatter`,
    /// 0 to 1, each, where it writes none, its material's (none for most), and its light and sky darkened by `occlusion`, 0 to 1 (0, none), where the surfaces of its own use hide
    /// the hemisphere about a point within `occlusion_reach`, px in its member's own space (`Occlusion.reach`), cast once
    /// at rest (`Scene.opened`), and its light stepped into `bands`, 2 to 64 or 0 for smooth, for a lo-fi look, each
    /// step's edge as soft as `band_soft`, 0, hard, to 1, the smooth light again. `finish = "toned"`, or none, is the
    /// stepped tones every mesh has always been painted in.
    struct Finish {
        /// Its highlight's size and strength as written; nil takes its material's.
        var size: Double?
        var strength: Double?
        /// How much its terminator is widened toward `scatterColor` as written; nil takes its material's.
        var scatter: Double?
        var scatterColor: CGColor?
        /// Where a `scatter` written with no `scatter_color` stands, for the refusal made once the mesh's material is
        /// known (`Scene.checkMaterialLook`): nil where it writes a color or no scatter.
        var scatterWanting: String?
        /// How far its light and sky are darkened where its use's surfaces close it in, 0 for none, and how far, px in
        /// its member's own space, a ray looks for a surface that closes it.
        var occlusion: Double
        var reach: Double
        /// How many bands its light is stepped into, 0 for smooth, and how soft each step's edge is, 0 to 1.
        var bands: Int
        var bandSoft: Double
        /// How much its color is varied by blotches (`mottle`) of `mottle_size` px and by streaks (`grain`) of
        /// `grain_size` px long, each 0 to 1 and in px of its member's own space, as written; nil takes its
        /// material's. `grain_way` is the way the streaks run in its member's space; nil runs
        /// them along its loft.
        var mottle: Double?
        var mottleSize: Double?
        var grain: Double?
        var grainSize: Double?
        var grainWay: SIMD3<Double>?
        /// How much light it takes where it turns edge-on to the eye (`sheen`), 0 to 1, in `sheen_color`, and how
        /// bright a tight second highlight over its own is (`wet`), 0 to 1, as written; nil takes its material's,
        /// and a sheen with no color is white.
        var sheen: Double?
        var sheenColor: CGColor?
        var wet: Double?
        /// Whether the mesh has no axis for a grain to run along, a slab, a cage or a mesh of rings in space: its
        /// material's grain is dropped there unless it writes `grain_way`, and a written `grain` is refused.
        var axisless: Bool

        /// The keys of the finish beside `finish`, each read only under `finish = "lit"` and set aside under the tones,
        /// so a member may offer both finishes by a param and write the keys of each.
        static let keys = ["highlight", "highlight_size", "scatter", "scatter_color", "occlusion", "occlusion_reach", "bands", "band_soft",
                           "mottle", "mottle_size", "grain", "grain_size", "grain_way", "sheen", "sheen_color", "wet"]
        /// The keys of the stepped tones, which a lit finish paints nothing by and sets aside.
        static let toneKeys = ["tones", "smooth", "shine"]

        /// The neutral highlight, a key a mesh and its material's chain both leave out: a thing made of no material,
        /// or of one whose chain writes no highlight. The rest of the look's neutral values are none, and a blotch's or
        /// a streak's size 1 px. A material's own look is data, its `[material.<name>]` table (`Material.Look`).
        static let plain = (size: 0.35, strength: 0.3)
        /// The neutral size of a blotch and of a streak, px, where neither the mesh nor its material writes one.
        static let plainVariationSize = 1.0

        /// A color a material's look names, read in `style`; nil where it names none or one the style cannot read,
        /// which the load refuses first (`Scene.checkMaterialLook`).
        static func color(_ name: String?, in style: Style) -> CGColor? {
            guard let name, case .color(let c)? = try? Fill.named(name, style, at: "a material's color") else { return nil }
            return c
        }
        /// How much of the sky fills the side turned from the light, at a light whose shade is none (`amount` 0); a
        /// light of `amount` 1 fills none.
        static let skyShare = 0.5

        /// The mesh's finish, read with its refusals: nil for the stepped tones.
        init?(_ t: Table, _ env: Env) throws {
            let word = try t.string("finish") ?? "toned"
            switch word {
            case "toned":
                return nil
            case "lit": break
            default: throw LivenError("\(t.here("finish")) is `toned`, its stepped tones, or `lit`, smooth in linear light, not `\(word)`")
            }
            func share(_ key: String, _ meaning: String) throws -> Double? {
                guard let n = try t.number(key) else { return nil }
                guard (0...1).contains(n) else { throw LivenError("\(t.here(key)) is \(meaning), from 0 to 1") }
                return n
            }
            strength = try share("highlight", "how bright the lit finish's highlight is at its middle, 0 for none")
            size = try share("highlight_size", "how broad the lit finish's highlight is, 0 a pin and 1 the whole side facing the light")
            scatter = try share("scatter", "how much the lit finish's terminator is widened and tinted toward `scatter_color`")
            occlusion = try share("occlusion", "how far the lit finish's light is darkened where the surfaces of its use close it in, 0 for none") ?? 0
            reach = try t.number("occlusion_reach") ?? Occlusion.reach
            guard reach > 0, reach.isFinite else {
                throw LivenError("\(t.here("occlusion_reach")) is how far, px, a ray looks for a surface of the mesh's use that closes it in, more than 0")
            }
            if let n = try t.number("bands") {
                guard n == n.rounded(), n == 0 || (2...64).contains(n) else {
                    throw LivenError("\(t.here("bands")) is how many bands the lit finish's light is stepped into, a whole number from 2 to 64, or 0 for smooth light")
                }
                bands = Int(n)
            } else {
                bands = 0
            }
            bandSoft = try share("band_soft", "how soft the edge of each of the lit finish's `bands` is, 0 hard and 1 the smooth light again") ?? 0
            if let name = try t.string("scatter_color") {
                guard case .color(let c) = try Fill.named(name, env.style, at: t.here("scatter_color")) else {
                    throw LivenError("\(t.here("scatter_color")) is one color, not a gradient")
                }
                scatterColor = c
            } else {
                scatterColor = nil
                scatterWanting = (scatter ?? 0) == 0 ? nil : t.here("scatter")
            }
            mottle = try share("mottle", "how much the lit finish's color is varied by blotches, 0 for none")
            grain = try share("grain", "how much the lit finish's color is varied by streaks along its grain, 0 for none")
            func length(_ key: String, _ meaning: String) throws -> Double? {
                guard let n = try t.number(key) else { return nil }
                guard n > 0, n.isFinite else { throw LivenError("\(t.here(key)) is \(meaning), px in its member's own space, more than 0") }
                return n
            }
            sheen = try share("sheen", "how much light the lit finish takes where it turns edge-on to the eye, 0 for none")
            wet = try share("wet", "how bright the lit finish's tight second highlight is, 0 for none")
            if let name = try t.string("sheen_color") {
                guard case .color(let c) = try Fill.named(name, env.style, at: t.here("sheen_color")) else {
                    throw LivenError("\(t.here("sheen_color")) is one color, not a gradient")
                }
                sheenColor = c
            } else {
                sheenColor = nil
            }
            mottleSize = try length("mottle_size", "how wide the lit finish's blotches are")
            grainSize = try length("grain_size", "how long the lit finish's streaks are")
            if t.has("grain_way") {
                guard let w = try? t.numbers("grain_way", count: [3]), w.allSatisfy(\.isFinite), w.contains(where: { $0 != 0 }) else {
                    throw LivenError("\(t.here("grain_way")) is the way the lit finish's grain runs, `[x, y, z]` in its member's space, not all 0")
                }
                grainWay = SIMD3(w[0], w[1], w[2])
            } else {
                grainWay = nil
            }
            let shape = MeshShape.writesShell(t) ? nil
                : MeshShape.writesCage(t) ? "a cage" : t.has("surface") ? "a mesh of rings in space" : t.has("d") ? "a slab" : nil
            axisless = shape != nil
            if let shape, grainWay == nil, (grain ?? 0) > 0 {
                throw LivenError("\(t.here("grain")) runs the lit finish's streaks along a loft's axis, and \(shape) has none: give it `grain_way = [x, y, z]`, the way they run in its member's space")
            }
        }

        /// The finish as the painter takes it, for a thing made of `material`, its look found through its `like`
        /// chain in `style` and its colors read there, under `light`, its noise seeded by
        /// `seed` and its grain's way carried into its surface's own space by `place`, the mesh's place in its
        /// member for a slab.
        /// `axis` is the way its loft's axis runs from end to end in the surface's own space, which a grain with no
        /// written way runs along.
        func lit(material: String?, style: Style, light: SceneLight, seed: UInt32 = 0, place: Transform3? = nil, axis: Direction3? = nil) -> SurfacePaint.Lit {
            let look = material.flatMap { style.material($0)?.look } ?? Material.Look()
            let tint = scatterColor ?? Self.color(look.scatterColor, in: style)
            var lit = SurfacePaint.Lit(size: size ?? look.highlightSize ?? Self.plain.size, strength: strength ?? look.highlight ?? Self.plain.strength,
                                    scatter: tint == nil ? 0 : scatter ?? look.scatter ?? 0,
                                    scatterColor: tint, sky: rgb(light.sky), ambient: Self.skyShare * (1 - min(max(light.amount, 0), 1)),
                                    occlusion: occlusion, soft: light.soft, bands: bands, bandSoft: bandSoft,
                                    fills: light.fills.map { .init(toward: Direction3($0.from), color: rgb($0.color), amount: $0.amount) })
            lit.mottle = mottle ?? look.mottle ?? 0
            lit.mottleSize = mottleSize ?? look.mottleSize ?? Self.plainVariationSize
            // A material's grain is dropped on a mesh with no axis for it to run along and no written way.
            lit.grain = grain ?? (axisless && grainWay == nil ? 0 : look.grain ?? 0)
            lit.grainSize = grainSize ?? look.grainSize ?? Self.plainVariationSize
            if let way = grainWay {
                let d = Direction3(way)
                lit.grainWay = place.flatMap { $0.inverse }.map { $0.applied(to: d) } ?? d
            } else {
                lit.grainWay = axis
            }
            lit.seed = seed
            lit.sheen = sheen ?? look.sheen ?? 0
            lit.sheenColor = sheenColor ?? Self.color(look.sheenColor, in: style)
            lit.wet = wet ?? look.wet ?? 0
            return lit
        }
    }
}

extension Scene {
    /// Mesh `n`'s lit finish as the painter takes it, by its material and its light, its noise seeded by its name
    /// and its group's, so it stays put as the file is edited; nil for one in its tones. `loft` is the loft it was
    /// made from, a shell's its host's, whose axis a grain with no written way runs along.
    func litFinish(_ n: Int, _ mesh: MeshShape, loft: Loft? = nil) -> SurfacePaint.Lit? {
        guard let finish = mesh.finish else { return nil }
        var h: UInt32 = 2_166_136_261
        let name = (actors[n].parent.map { groups[$0].name + "/" } ?? "") + actors[n].name
        for byte in name.utf8 { h = (h ^ UInt32(byte)) &* 16_777_619 }
        return finish.lit(material: actors[n].madeOf, style: env.style, light: actors[n].light ?? SceneLight.panel(style: env.style), seed: h, place: mesh.place,
                          axis: loft.flatMap { Scene.grainAxis($0.spec.axis) })
    }

    /// A mesh's table with its material's `color` and `opacity` written in where it is lit (`finish = "lit"`) and
    /// writes neither itself: a material is its color as much as its numbers, so `material = "oak"` draws oak. A
    /// mesh in its tones, and one made of no material or of one that gives neither, is its table as written. A
    /// material's color is read in the mesh's style, and a color the style cannot read is refused naming the
    /// material.
    static func litMaterialLook(_ s: Table, madeOf name: String?, style: Style) throws -> Table {
        guard s.values["finish"] as? String == "lit", let name, let m = style.material(name) else { return s }
        var values = s.values
        if !s.has("color"), let color = m.look.color {
            do { _ = try Fill.named(color, style, at: "material `\(name)`'s `color`") } catch {
                throw LivenError("\(s.path) is made of `\(name)`, whose `color` is `\(color)`: \(error)")
            }
            values["color"] = color
        }
        if !s.has("opacity"), let opacity = m.look.opacity { values["opacity"] = opacity }
        return values.count == s.values.count ? s : Table(values, path: s.path, written: s.written)
    }

    /// The one way a loft's grain runs: its axis from its first point to its last, in the space it is built in, or
    /// nil where the two ends meet. One way for the whole surface, since streaks stretched along a way that turned
    /// from place to place would be moved by the turn times the distance from the space's origin and step at every
    /// triangle; a loft bent through joints is read at rest, where its axis is.
    static func grainAxis(_ axis: [Point3]) -> Direction3? {
        guard let first = axis.first, let last = axis.last else { return nil }
        let way = last - first
        return simd_length(way.vector) > 1e-9 ? way : nil
    }

    /// A lit mesh's material's look, checked once each thing's material is resolved: a `scatter` with no color to
    /// tint toward is refused where neither the mesh nor its material's chain gives one (a mesh that writes no
    /// `scatter_color` takes its material's), and a `scatter_color` or `sheen_color` the material names that the
    /// style cannot read is refused naming the material, so the painter never meets one.
    static func checkMaterialLook(_ actors: [Actor], style: Style) throws {
        for a in actors {
            guard let finish = (a.shape as? MeshShape)?.finish else { continue }
            let look = a.madeOf.flatMap { style.material($0)?.look }
            if let name = a.madeOf, let look {
                for (key, color) in [("scatter_color", look.scatterColor), ("sheen_color", look.sheenColor)] {
                    guard let color else { continue }
                    do { _ = try Fill.named(color, style, at: "material `\(name)`'s `\(key)`") } catch {
                        throw LivenError("the mesh `\(a.name)` is made of `\(name)`, whose `\(key)` is `\(color)`: \(error)")
                    }
                }
            }
            guard let here = finish.scatterWanting, look?.scatterColor == nil else { continue }
            throw LivenError("\(here) tints the terminator toward `scatter_color`, and \(a.madeOf.map { "its material, `\($0)`, gives none" } ?? "it is made of no material that gives one"): give the mesh one")
        }
    }
}
