import Foundation
import CoreGraphics
import LivenEngine
import simd

extension MeshShape {
    /// A mesh's `finish = "lit"`: painted smooth in linear light from its one color rather than stepped in tones, with
    /// a highlight `highlight` strong and `highlight_size` broad, each from 0 to 1 and each, where it writes none,
    /// its material's (`Finish.highlights`), and a terminator widened and tinted toward `scatter_color` by `scatter`,
    /// 0 to 1, each, where it writes none, its material's (`Finish.scatters`, none for most), and its light and sky darkened by `occlusion`, 0 to 1 (0, none), where the surfaces of its own use hide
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
        /// known (`Scene.checkScatter`): nil where it writes a color or no scatter.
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
        /// material's (`Finish.variations`). `grain_way` is the way the streaks run in its member's space; nil runs
        /// them along its loft.
        var mottle: Double?
        var mottleSize: Double?
        var grain: Double?
        var grainSize: Double?
        var grainWay: SIMD3<Double>?
        /// How much light it takes where it turns edge-on to the eye (`sheen`), 0 to 1, in `sheen_color`, and how
        /// bright a tight second highlight over its own is (`wet`), 0 to 1, as written; nil takes its material's
        /// (`Finish.glosses`), and a sheen with no color is white.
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

        /// A highlight's size and strength by the material a thing is made of: a material carries no finish
        /// (`Material`), so the lit finish keeps its own table by the material's name. A name not in it, and a thing
        /// made of none, takes `plain`. Settled by eye on the lit finish's reel.
        static let highlights: [String: (size: Double, strength: Double)] = [
            "metal": (0.15, 0.9), "glass": (0.08, 1), "plastic": (0.3, 0.5), "jelly": (0.2, 0.7),
            "rubber": (0.5, 0.15), "flesh": (0.45, 0.25), "stone": (0.6, 0.1), "wood": (0.5, 0.15),
            "clay": (0.7, 0.05), "paper": (0.8, 0.03), "cloth": (0.8, 0.03), "leaf": (0.4, 0.2), "air": (1, 0),
            "bone": (0.55, 0.12), "cartilage": (0.3, 0.4), "muscle": (0.3, 0.35),
        ]
        static let plain = (size: 0.35, strength: 0.3)
        /// How far a terminator is widened, and toward what color, by the material a thing is made of, for the
        /// materials light passes into: the living tissues. A material not in it scatters nothing unless the mesh
        /// writes `scatter`. A written `scatter` or `scatter_color` wins over its material's, each alone.
        static let scatters: [String: (amount: Double, color: CGColor)] = [
            "flesh": (0.3, srgb(0xb5_46_3a)), "muscle": (0.45, srgb(0x5a_0f_14)),
            "cartilage": (0.35, srgb(0xc4_6a_6a)), "bone": (0.15, srgb(0xc8_9a_6a)),
        ]
        /// How its color is varied by the material a thing is made of: blotches for bone's pores, skin and stone,
        /// streaks for muscle's fibers and wood, each an amount from 0 to 1 and a size in px of its member's own
        /// space. A material not in it varies nothing unless the mesh writes `mottle` or `grain`, and a written key
        /// wins over its material's, 0 among it. Settled by eye on the lit skull and the Lit reel.
        struct Variation {
            var mottle = 0.0, mottleSize = 1.0, grain = 0.0, grainSize = 1.0
        }
        static let variations: [String: Variation] = [
            "bone": Variation(mottle: 0.5, mottleSize: 6),
            "muscle": Variation(grain: 0.6, grainSize: 40),
            "flesh": Variation(mottle: 0.2, mottleSize: 10),
            "cartilage": Variation(mottle: 0.2, mottleSize: 8),
            "stone": Variation(mottle: 0.6, mottleSize: 12),
            "wood": Variation(grain: 0.7, grainSize: 60),
        ]
        /// How much sheen and how wet a thing is by the material it is made of: a film of water on muscle and
        /// cartilage, the fine hair on flesh and the nap of cloth. A material not in it takes neither unless the mesh
        /// writes `sheen` or `wet`, and a written key wins over its material's, 0 among it. Settled by eye on the lit
        /// skull and the Lit reel.
        static let glosses: [String: (sheen: Double, wet: Double)] = [
            "muscle": (0, 0.5), "cartilage": (0, 0.4), "flesh": (0.15, 0), "cloth": (0.5, 0),
        ]
        private static func srgb(_ hex: UInt32) -> CGColor {
            CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                    blue: CGFloat(hex & 0xff) / 255, alpha: 1)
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

        /// The finish as the painter takes it, for a thing made of `material` under `light`, its noise seeded by
        /// `seed` and its grain's way carried into its surface's own space by `place`, the mesh's place in its
        /// member for a slab.
        /// `axis` is the way its loft's axis runs from end to end in the surface's own space, which a grain with no
        /// written way runs along.
        func lit(material: String?, light: SceneLight, seed: UInt32 = 0, place: Transform3? = nil, axis: Direction3? = nil) -> SurfacePaint.Lit {
            let fallback = material.flatMap { Self.highlights[$0] } ?? Self.plain
            let scattering = material.flatMap { Self.scatters[$0] }
            let tint = scatterColor ?? scattering?.color
            var lit = SurfacePaint.Lit(size: size ?? fallback.size, strength: strength ?? fallback.strength,
                                    scatter: tint == nil ? 0 : scatter ?? scattering?.amount ?? 0,
                                    scatterColor: tint, sky: rgb(light.sky), ambient: Self.skyShare * (1 - min(max(light.amount, 0), 1)),
                                    occlusion: occlusion, soft: light.soft, bands: bands, bandSoft: bandSoft,
                                    fills: light.fills.map { .init(toward: Direction3($0.from), color: rgb($0.color), amount: $0.amount) })
            let varied = material.flatMap { Self.variations[$0] } ?? Variation()
            lit.mottle = mottle ?? varied.mottle
            lit.mottleSize = mottleSize ?? varied.mottleSize
            // A material's grain is dropped on a mesh with no axis for it to run along and no written way.
            lit.grain = grain ?? (axisless && grainWay == nil ? 0 : varied.grain)
            lit.grainSize = grainSize ?? varied.grainSize
            if let way = grainWay {
                let d = Direction3(way)
                lit.grainWay = place.flatMap { $0.inverse }.map { $0.applied(to: d) } ?? d
            } else {
                lit.grainWay = axis
            }
            lit.seed = seed
            let gloss = material.flatMap { Self.glosses[$0] }
            lit.sheen = sheen ?? gloss?.sheen ?? 0
            lit.sheenColor = sheenColor
            lit.wet = wet ?? gloss?.wet ?? 0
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
        return finish.lit(material: actors[n].madeOf, light: actors[n].light ?? SceneLight.panel(style: env.style), seed: h, place: mesh.place,
                          axis: loft.flatMap { Scene.grainAxis($0.spec.axis) })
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

    /// A lit mesh's `scatter` with no color to tint toward, refused once each thing's material is resolved: one that
    /// writes no `scatter_color` takes its material's (`Finish.scatters`), so `scatter` alone is refused only where
    /// neither the mesh nor what it is made of gives one.
    static func checkScatter(_ actors: [Actor]) throws {
        for a in actors {
            guard let here = (a.shape as? MeshShape)?.finish?.scatterWanting else { continue }
            guard a.madeOf.flatMap({ MeshShape.Finish.scatters[$0] }) == nil else { continue }
            throw LivenError("\(here) tints the terminator toward `scatter_color`, and \(a.madeOf.map { "its material, `\($0)`, gives none" } ?? "it is made of no material that gives one"): give the mesh one")
        }
    }
}
