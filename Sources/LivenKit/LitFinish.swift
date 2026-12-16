import Foundation
import CoreGraphics
import LivenEngine

extension MeshShape {
    /// A mesh's `finish = "lit"`: painted smooth in linear light from its one color rather than stepped in tones, with
    /// a highlight `highlight` strong and `highlight_size` broad, each from 0 to 1 and each, where it writes none,
    /// its material's (`Finish.highlights`), and a terminator widened and tinted toward `scatter_color` by `scatter`,
    /// 0 to 1 (0), and its light and sky darkened by `occlusion`, 0 to 1 (0, none), where the surfaces of its own use hide
    /// the hemisphere about a point within `occlusion_reach`, px in its member's own space (`Occlusion.reach`), cast once
    /// at rest (`Scene.opened`), and its light stepped into `bands`, 2 to 64 or 0 for smooth, for a lo-fi look, each
    /// step's edge as soft as `band_soft`, 0, hard, to 1, the smooth light again. `finish = "toned"`, or none, is the
    /// stepped tones every mesh has always been painted in.
    struct Finish {
        /// Its highlight's size and strength as written; nil takes its material's.
        var size: Double?
        var strength: Double?
        /// How much its terminator is widened toward `scatterColor`; 0 for none.
        var scatter: Double
        var scatterColor: CGColor?
        /// How far its light and sky are darkened where its use's surfaces close it in, 0 for none, and how far, px in
        /// its member's own space, a ray looks for a surface that closes it.
        var occlusion: Double
        var reach: Double
        /// How many bands its light is stepped into, 0 for smooth, and how soft each step's edge is, 0 to 1.
        var bands: Int
        var bandSoft: Double

        /// The keys of the finish beside `finish`, each read only under `finish = "lit"` and set aside under the tones,
        /// so a member may offer both finishes by a param and write the keys of each.
        static let keys = ["highlight", "highlight_size", "scatter", "scatter_color", "occlusion", "occlusion_reach", "bands", "band_soft"]
        /// The keys of the stepped tones, which a lit finish paints nothing by and sets aside.
        static let toneKeys = ["tones", "smooth", "shine"]

        /// A highlight's size and strength by the material a thing is made of: a material carries no finish
        /// (`Material`), so the lit finish keeps its own table by the material's name. A name not in it, and a thing
        /// made of none, takes `plain`. Settled by eye on the lit finish's reel.
        static let highlights: [String: (size: Double, strength: Double)] = [
            "metal": (0.15, 0.9), "glass": (0.08, 1), "plastic": (0.3, 0.5), "jelly": (0.2, 0.7),
            "rubber": (0.5, 0.15), "flesh": (0.45, 0.25), "stone": (0.6, 0.1), "wood": (0.5, 0.15),
            "clay": (0.7, 0.05), "paper": (0.8, 0.03), "cloth": (0.8, 0.03), "leaf": (0.4, 0.2), "air": (1, 0),
        ]
        static let plain = (size: 0.35, strength: 0.3)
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
            scatter = try share("scatter", "how much the lit finish's terminator is widened and tinted toward `scatter_color`") ?? 0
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
                guard scatter == 0 else {
                    throw LivenError("\(t.here("scatter")) tints the terminator toward `scatter_color`: give the mesh one")
                }
                scatterColor = nil
            }
        }

        /// The finish as the painter takes it, for a thing made of `material` under `light`.
        func lit(material: String?, light: SceneLight) -> SurfacePaint.Lit {
            let fallback = material.flatMap { Self.highlights[$0] } ?? Self.plain
            return SurfacePaint.Lit(size: size ?? fallback.size, strength: strength ?? fallback.strength, scatter: scatter,
                                    scatterColor: scatterColor, sky: rgb(light.sky), ambient: Self.skyShare * (1 - min(max(light.amount, 0), 1)),
                                    occlusion: occlusion, soft: light.soft, bands: bands, bandSoft: bandSoft)
        }
    }
}

extension Scene {
    /// Mesh `n`'s lit finish as the painter takes it, by its material and its light; nil for one in its tones.
    func litFinish(_ n: Int, _ mesh: MeshShape) -> SurfacePaint.Lit? {
        mesh.finish?.lit(material: actors[n].madeOf, light: actors[n].light ?? SceneLight.panel(style: env.style))
    }
}
