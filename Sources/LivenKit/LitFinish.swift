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
        /// The real end's terms, each 0 to 1 as written; nil takes its material's: how far its highlight is drawn
        /// out across its way, its clear coat's strength and size, how much its highlight grows toward grazing, and
        /// how much of the sky and the ground it reflects, which is painted at its `real` times this, so a reflection a
        /// mesh writes is none at the caricature end as a material's is.
        var anisotropy: Double?
        var coat: Double?
        var coatSize: Double?
        var fresnel: Double?
        var reflection: Double?
        /// How worn it is where it stands proud and how much grime its hollows hold, 0 to 1, and the tone a worn place
        /// eases toward, as written; nil takes its material's, and a wear with no color lifts its own.
        var wear: Double?
        var wearColor: CGColor?
        /// Whether the mesh has no axis for a grain to run along, a slab, a cage or a mesh of rings in space: its
        /// material's grain is dropped there unless it writes `grain_way`, and a written `grain` is refused.
        var axisless: Bool
        /// Its own `pattern = { … }`, laid over its material's key by key, the seed among them; nil where it writes
        /// none. Where it stands, for a refusal made once its material is known.
        var pattern: MaterialPattern?
        var patternHere: String?
        /// Whether the mesh is a cage with no chart, so no `lay` for a pattern laid on the surface; a cage that writes
        /// `seams` or pins a point on its chart has one (`MeshShape.writesChart`).
        var cage: Bool

        /// The keys of the finish beside `finish`, each read only under `finish = "lit"` and set aside under the tones,
        /// so a member may offer both finishes by a param and write the keys of each.
        static let keys = ["highlight", "highlight_size", "scatter", "scatter_color", "occlusion", "occlusion_reach", "bands", "band_soft",
                           "mottle", "mottle_size", "grain", "grain_size", "grain_way", "sheen", "sheen_color", "wet",
                           "anisotropy", "coat", "coat_size", "fresnel", "reflection", "wear", "wear_color"]
        /// The keys of the stepped tones, which a lit finish paints nothing by and sets aside.
        static let toneKeys = ["tones", "tone", "tone_reach", "shaded", "smooth", "shine"]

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
            anisotropy = try share("anisotropy", "how far the lit finish's highlight is drawn out across its pattern's or its grain's way, 0 round")
            coat = try share("coat", "how bright the lit finish's clear coat's highlight is, 0 for none")
            coatSize = try share("coat_size", "how broad the lit finish's clear coat's highlight is, 0 a pin and 1 the whole side facing the light")
            fresnel = try share("fresnel", "how much the lit finish's highlight grows as it is seen edge-on, 0 not at all")
            reflection = try share("reflection", "how much of the sky above and the ground below the lit finish reflects at the real end, 0 for none")
            wear = try share("wear", "how worn the lit finish is where it stands proud and how much grime its hollows hold, 0 for none")
            if let name = try t.string("wear_color") {
                guard case .color(let c) = try Fill.named(name, env.style, at: t.here("wear_color")) else {
                    throw LivenError("\(t.here("wear_color")) is one color, not a gradient")
                }
                wearColor = c
            } else {
                wearColor = nil
            }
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
            cage = MeshShape.writesCage(t) && !MeshShape.writesChart(t)
            if MeshShape.writesMaterialPattern(t) {
                guard let p = try? t.table("pattern") else { throw LivenError("\(t.here("pattern")) is an inline table of the pattern's numbers") }
                pattern = try MaterialPattern(p, real: false)
                patternHere = t.here("pattern")
            }
            if let shape, grainWay == nil, (grain ?? 0) > 0 {
                throw LivenError("\(t.here("grain")) runs the lit finish's streaks along a loft's axis, and \(shape) has none: give it `grain_way = [x, y, z]`, the way they run in its member's space")
            }
        }

        /// The finish as the painter takes it, for a thing made of `material` dialed `real` toward its real end, its look found through its `like`
        /// chain in `style` and its colors read there, under `light`, its noise seeded by
        /// `seed`, and `restToMember` its surface's own space at rest to its member's (`Scene.restToMember`), by
        /// which a written grain's way, in the member's space, is carried into the surface's own.
        /// `axis` is the way its loft's axis runs from end to end in the surface's own space, which a grain with no
        /// written way runs along.
        func lit(material: String?, real: Double = 0, mm: Double? = nil, style: Style, light: SceneLight, seed: UInt32 = 0, restToMember: Transform3 = .identity, axis: Direction3? = nil) -> SurfacePaint.Lit {
            let look = material.flatMap { style.material($0)?.dialed(real, style: style).look } ?? Material.Look()
            let tint = scatterColor ?? Self.color(look.scatterColor, in: style)
            var lit = SurfacePaint.Lit(size: size ?? look.highlightSize ?? Self.plain.size, strength: strength ?? look.highlight ?? Self.plain.strength,
                                    scatter: tint == nil ? 0 : scatter ?? look.scatter ?? 0,
                                    scatterColor: tint, sky: rgb(light.sky), ambient: Self.skyShare * (1 - min(max(light.amount, 0), 1)),
                                    occlusion: occlusion, soft: light.soft, bands: bands, bandSoft: bandSoft,
                                    fills: light.fills.map { .init(toward: Direction3($0.from), color: rgb($0.color), amount: $0.amount, size: $0.size) })
            lit.tone = light.tone
            lit.panels = light.panels.map { .init(toward: Direction3($0.from), width: $0.width, height: $0.height, brightness: $0.brightness, color: rgb($0.color)) }
            lit.mottle = mottle ?? look.mottle ?? 0
            lit.mottleSize = mottleSize ?? look.mottleSize ?? Self.plainVariationSize
            // A material's grain is dropped on a mesh with no axis for it to run along and no written way.
            lit.grain = grain ?? (axisless && grainWay == nil ? 0 : look.grain ?? 0)
            lit.grainSize = grainSize ?? look.grainSize ?? Self.plainVariationSize
            if let way = grainWay {
                let d = Direction3(way)
                lit.grainWay = restToMember.inverse.map { $0.applied(to: d) } ?? d
            } else {
                lit.grainWay = axis
            }
            lit.seed = seed
            lit.lightSize = light.size
            lit.restToMember = restToMember
            lit.sheen = sheen ?? look.sheen ?? 0
            lit.sheenColor = sheenColor ?? Self.color(look.sheenColor, in: style)
            lit.wet = wet ?? look.wet ?? 0
            lit.anisotropy = anisotropy ?? look.anisotropy ?? 0
            lit.coat = coat ?? look.coat ?? 0
            lit.coatSize = coatSize ?? look.coatSize ?? 0
            lit.fresnel = fresnel ?? look.fresnel ?? 0
            // A material's reflection is its real end's alone, moved from 0 by the dial; one the mesh writes is
            // dialed the same way, from none at the caricature to all of it at the real end.
            lit.reflection = reflection.map { $0 * min(max(real, 0), 1) } ?? look.reflection ?? 0
            lit.wear = wear ?? look.wear ?? 0
            lit.wearColor = wearColor ?? Self.color(look.wearColor, in: style)
            lit.pattern = Self.pattern(of: material, own: pattern, real: real, mm: mm, style: style).flatMap { Self.paint($0, seed: seed, style: style) }
            return lit
        }

        /// The pattern a mesh made of `material` at `real` is painted with: its material's, dialed, with the mesh's own
        /// laid over it key by key; nil where neither names a kind. A material written in millimeters is laid in px at
        /// `mm` px a millimeter, its member's, before the mesh's own px are laid over it (`[B07]`).
        static func pattern(of material: String?, own: MaterialPattern?, real: Double, mm: Double? = nil, style: Style) -> MaterialPattern? {
            let m = material.flatMap { style.material($0) }
            var dialed = m?.dialed(real, style: style).pattern
            if m?.unit == "mm" { dialed = dialed?.inPx(perMillimeter: mm ?? 1) }
            let p = own.map { $0.filled(from: dialed) } ?? dialed
            return p?.kind == nil ? nil : p
        }

        /// A pattern as the painter takes it, its seed its own or else `seed`, the mesh's. Its weights are its
        /// `color_share`, all of its color where it writes none, its `bump` and its `gloss`; on the surface, its
        /// `turn` and `scale`. Each kind lays its own numbers out, its colors read in `style`.
        static func paint(_ p: MaterialPattern, seed: UInt32, style: Style) -> PatternPaint? {
            guard let name = p.kind, let kind = PatternKind.named(name), let engine = Self.kinds[name] else { return nil }
            func number(_ key: String) -> Double? { if case .number(let n)? = p.values[key] { n } else { nil } }
            var out = PatternPaint(kind: engine, onSurface: (p.place ?? kind.place) == "surface",
                                   seed: p.seed.map { UInt32(truncatingIfNeeded: Int64($0)) } ?? seed)
            out.color = number("color_share") ?? 1
            out.bump = number("bump") ?? 0
            out.gloss = number("gloss") ?? 0
            out.turn = number("turn") ?? 0
            out.scale = number("scale") ?? 1
            if engine == .rings { out.words = rings(p, style: style).words }
            if engine == .veins { out.words = veins(p, style: style).words }
            if engine == .weave { out.words = weave(p, style: style).words }
            if engine == .cells { out.words = cells(p, style: style).words }
            return out
        }

        /// A rings pattern's numbers as the painter lays them out, each key it leaves out its neutral: a pith through
        /// the member's origin running up, rings 6 px wide, a third of each latewood, and no pores, rays or knots.
        static func rings(_ p: MaterialPattern, style: Style) -> PatternPaint.Rings {
            func number(_ key: String) -> Double? { if case .number(let n)? = p.values[key] { n } else { nil } }
            func list(_ key: String) -> [Double]? {
                switch p.values[key] {
                case .list(let l)?: l
                case .number(let n)?: [n]
                default: nil
                }
            }
            func point(_ key: String) -> SIMD3<Double>? { list(key).flatMap { $0.count == 3 ? SIMD3($0[0], $0[1], $0[2]) : nil } }
            func color(_ key: String) -> SIMD3<Double>? { linear(p, key, style: style) }
            var r = PatternPaint.Rings()
            r.pith = point("pith") ?? r.pith
            r.way = point("way") ?? r.way
            r.lean = number("lean") ?? 0
            r.bend = number("bend") ?? 0
            r.width = number("width") ?? r.width
            r.spread = number("spread") ?? 0
            r.waver = list("waver") ?? []
            r.latewood = number("latewood") ?? r.latewood
            r.latewoodEdge = number("latewood_edge") ?? r.latewoodEdge
            r.earlyColor = color("early_color")
            r.lateColor = color("late_color")
            r.sapwoodColor = color("sapwood_color")
            r.sapwood = number("sapwood") ?? 0
            r.pores = number("pores") ?? 0
            r.poreSize = number("pore_size") ?? 0
            r.poreLength = number("pore_length") ?? r.poreLength
            r.poreDark = number("pore_dark") ?? 0
            r.rays = number("rays") ?? 0
            r.rayLength = number("ray_length") ?? r.rayLength
            r.rayDark = number("ray_dark") ?? 0
            r.taper = number("taper") ?? 0
            r.knotFlow = number("knot_flow") ?? 0
            r.knots = (1...8).compactMap { k in
                list("knot_\(k)").flatMap { l in
                    l.count == 6 || l.count == 7
                        ? PatternPaint.Rings.Knot(along: l[0], round: l[1], rise: l[2], size: l[3], start: l[4], dead: l[5], check: l.count == 7 ? l[6] : 0)
                        : nil
                }
            }
            return r
        }

        /// A pattern's color `key` in linear light, read in `style`; nil where it writes none.
        static func linear(_ p: MaterialPattern, _ key: String, style: Style) -> SIMD3<Double>? {
            guard case .color(let name)? = p.values[key], let c = Self.color(name, in: style) else { return nil }
            let k = Ink.components(c)
            func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
            return SIMD3(linear(k[0]), linear(k[1]), linear(k[2]))
        }

        /// A veins pattern's numbers as the painter lays them out, each key it leaves out its neutral: one vein 4 px
        /// wide in every 120 px across the member's space, with no warp, veinlets, cloud or depth.
        static func veins(_ p: MaterialPattern, style: Style) -> PatternPaint.Veins {
            func number(_ key: String) -> Double? { if case .number(let n)? = p.values[key] { n } else { nil } }
            func list(_ key: String) -> [Double]? {
                switch p.values[key] {
                case .list(let l)?: l
                case .number(let n)?: [n]
                default: nil
                }
            }
            var v = PatternPaint.Veins()
            if let l = list("way"), l.count == 3 { v.way = SIMD3(l[0], l[1], l[2]) }
            v.spacing = number("spacing") ?? v.spacing
            v.veins = number("veins") ?? v.veins
            v.warp = list("warp") ?? []
            v.width = number("width") ?? v.width
            v.swell = number("swell") ?? 0
            v.dark = number("dark") ?? v.dark
            v.veinColor = linear(p, "vein_color", style: style)
            v.groundColor = linear(p, "ground_color", style: style)
            v.veinlets = number("veinlets") ?? 0
            v.veinletAngle = number("veinlet_angle") ?? v.veinletAngle
            v.veinletReach = number("veinlet_reach") ?? v.veinletReach
            v.cloud = number("cloud") ?? 0
            v.cloudSize = number("cloud_size") ?? v.cloudSize
            v.depth = number("depth") ?? 0
            v.breaks = number("breaks") ?? 0
            v.bands = number("bands") ?? 0
            v.bandWidth = number("band_width") ?? 0
            v.bandCloud = number("band_cloud") ?? 0
            v.ground = list("ground") ?? []
            return v
        }

        /// A weave pattern's numbers as the painter lays them out, each key it leaves out its neutral: a plain weave
        /// with a thread every 4 px in the surface's own color, the weft a little darker, standing half round.
        static func weave(_ p: MaterialPattern, style: Style) -> PatternPaint.Weave {
            func number(_ key: String) -> Double? { if case .number(let n)? = p.values[key] { n } else { nil } }
            var w = PatternPaint.Weave()
            // A quoted value is read as a color until its key says otherwise, so a word may come as either.
            switch p.values["weave"] {
            case .word(let cross)?, .color(let cross)?: w.cross = cross == "twill" ? .twill : cross == "satin" ? .satin : .plain
            default: break
            }
            w.count = number("twill_count") ?? w.count
            w.angle = number("twill_angle") ?? w.angle
            w.pitch = number("pitch") ?? w.pitch
            w.warpColor = linear(p, "warp_color", style: style)
            w.weftColor = linear(p, "weft_color", style: style)
            w.profile = number("profile") ?? w.profile
            w.slubs = number("slubs") ?? 0
            w.streaks = number("streaks") ?? 0
            w.fuzz = number("fuzz") ?? 0
            switch p.values["drawn"] {
            case .word(let drawn)?, .color(let drawn)?: w.threads = drawn == "threads"
            default: break
            }
            w.flecks = number("flecks") ?? 0
            w.rib = number("rib") ?? 0
            return w
        }

        /// A cells pattern's numbers as the painter lays them out, each key it leaves out its neutral: cells 24 px
        /// across, jittered whole, in the surface's own color, with no crease. A palette whose shares are all left out
        /// shares its written colors evenly.
        static func cells(_ p: MaterialPattern, style: Style) -> PatternPaint.Cells {
            func number(_ key: String) -> Double? { if case .number(let n)? = p.values[key] { n } else { nil } }
            var c = PatternPaint.Cells()
            c.size = number("size") ?? c.size
            c.jitter = number("jitter") ?? c.jitter
            c.crease = number("crease") ?? 0
            c.creaseWidth = number("crease_width") ?? c.creaseWidth
            c.colors = (1...4).map { linear(p, "color_\($0)", style: style) }
            let written = (1...4).map { number("share_\($0)") }
            if written.contains(where: { $0 != nil }) {
                c.shares = written.map { $0 ?? 0 }
            } else if c.colors.contains(where: { $0 != nil }) {
                c.shares = c.colors.enumerated().map { $0.offset == 0 || $0.element != nil ? 1 : 0 }
            }
            return c
        }

        /// Each pattern kind's name to the painter's.
        static let kinds: [String: PatternPaint.Kind] = ["rings": .rings, "veins": .veins, "weave": .weave, "cells": .cells]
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
        let light = actors[n].light ?? SceneLight.panel(style: env.style)
        var lit = finish.lit(material: actors[n].madeOf, real: actors[n].realOf, mm: actors[n].mmOf, style: env.style, light: light, seed: h,
                             restToMember: restToMember(n, mesh),
                             axis: loft.flatMap { Scene.grainAxis($0.spec.axis) })
        if let bounce = Scene.bounceFill(light, floor: bounceFloor(n)) { lit.fills.append(bounce) }
        return lit
    }

    /// How wide the ground's bounce is as a source, degrees: the ground is a broad lamp under a thing, so its
    /// highlight is a soft glow along the underside and never a pin.
    static let bounceSize = 120.0
    /// The share of the sky the ground returns where a thing names no floor and its light names no `ground`: the
    /// ground a lit surface's reflection shows (`litGround` in the shader).
    static let groundShare = 0.3

    /// The light a lit surface takes back from the ground under `light`: a fill from straight below, as strong as the
    /// light's `amount` times its `bounce`, in the floor's color where the thing stands on one, else in the light's
    /// `ground`, else in its sky at `groundShare`. Nil where the light has no bounce.
    static func bounceFill(_ light: SceneLight, floor: CGColor?) -> SurfacePaint.Lit.FillLight? {
        guard light.bounce > 0 else { return nil }
        let amount = light.amount * light.bounce
        if let floor { return .init(toward: Direction3(0, -1, 0), color: floor, amount: amount, size: bounceSize) }
        if let ground = light.ground { return .init(toward: Direction3(0, -1, 0), color: rgb(ground), amount: amount, size: bounceSize) }
        return .init(toward: Direction3(0, -1, 0), color: rgb(light.sky), amount: amount * groundShare, size: bounceSize)
    }

    /// The color of the floor mesh `n` stands on, which its bounce takes: the floor its own `floor` names, else its
    /// use's or the nearest use's holding it (`pressFloor`), the floor's own flat color; nil where none names one.
    func bounceFloor(_ n: Int) -> CGColor? {
        let floor = actors[n].floor ?? formPlaces[n].flatMap { pressFloor(ofUse: $0.use)?.floor }
        guard let floor, let outlined = actors[floor].shape as? Outlined, case .color(let c)? = outlined.paint.fill else { return nil }
        return c
    }

    /// Mesh `n`'s own space at rest carried into its member's: the rest skeleton's place of the part it stands in,
    /// every turn none, after a slab's place in that part. A shell, a relief and a lock are made in their part's
    /// space, as a loft is. Identity for a mesh in no use.
    func restToMember(_ n: Int, _ mesh: MeshShape) -> Transform3 {
        let slab = mesh.thick != nil ? mesh.place ?? .identity : .identity
        guard let place = formPlaces[n], let rig = useRigs[place.use] else { return slab }
        let rest = rig.skeleton.worlds(root: .identity, turns: [])
        return (place.part < rest.count ? rest[place.part] : .identity) * slab
    }

    /// A mesh's table with its material's `color` and `opacity` written in where it is lit (`finish = "lit"`) and
    /// writes neither itself: a material is its color as much as its numbers, so `material = "oak"` draws oak. A
    /// mesh in its tones, and one made of no material or of one that gives neither, is its table as written. A
    /// material's color is read in the mesh's style, and a color the style cannot read is refused naming the
    /// material.
    static func litMaterialLook(_ s: Table, madeOf name: String?, real: Double = 0, style: Style) throws -> Table {
        guard s.values["finish"] as? String == "lit", let name, let m = style.material(name)?.dialed(real, style: style) else { return s }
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

    /// A lit mesh's pattern, checked once its material is known: its own `pattern` table must name a kind or lay
    /// itself over a material that does, take only its kind's keys and name colors the style reads; and a pattern laid
    /// on the surface is refused on a cage with no chart, which has no `lay` to lay it by.
    static func checkOwnPattern(_ a: Actor, _ finish: MeshShape.Finish, style: Style) throws {
        let p = MeshShape.Finish.pattern(of: a.madeOf, own: finish.pattern, real: a.realOf, mm: a.mmOf, style: style)
        if a.mmOf == nil, let name = a.madeOf, let m = style.material(name), m.unit == "mm", m.pattern?.kind != nil {
            throw LivenError("the mesh `\(a.name)` is made of `\(name)`, whose pattern is written in millimeters, and nothing above it says how many px a millimeter is: give its cast member a top-level `mm`, or its use or a group above it one")
        }
        if let own = finish.pattern, let here = finish.patternHere {
            guard let p else {
                throw LivenError("\(here) writes a pattern with no `kind`, and \(a.madeOf.map { "its material, `\($0)`, names none" } ?? "it is made of no material that names one") (there are: \(PatternKind.all.map(\.name).joined(separator: ", ")))")
            }
            // Its own keys alone: what it lays itself over is its material's, dialed, whose counts may stand between
            // two whole features.
            var written = own
            written.kind = p.kind
            try written.checked(real: [:], at: here)
            let kind = PatternKind.named(p.kind ?? "")
            for (key, v) in own.values.sorted(by: { $0.key < $1.key }) {
                guard case .color(let c) = v, case .color? = kind?.keys[key]?.shape else { continue }
                _ = try Fill.named(c, style, at: "\(here)'s `\(key)`")
            }
        }
        if let p, finish.cage, (p.place ?? PatternKind.named(p.kind ?? "")?.place) == "surface" {
            throw LivenError("the mesh `\(a.name)` is a cage, which has no `lay` to lay its `\(p.kind ?? "")` pattern on its surface by: give its `cage` a chart, `seams` along the edges it is cut at (`seams = []` for one that lies flat uncut), or place it in space, `pattern = { place = \"space\" }`")
        }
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
    /// `scatter_color` takes its material's), and a `scatter_color` or `sheen_color` the material names, any color
    /// its real end names and any color of its pattern at either end, that the style cannot read is refused naming
    /// the material, so the painter never meets one.
    static func checkMaterialLook(_ actors: [Actor], style: Style) throws {
        for i in actors.indices {
            // Read through the array, so a thing that is no mesh is never copied whole.
            guard let finish = (actors[i].shape as? MeshShape)?.finish else { continue }
            let a = actors[i]
            let material = a.madeOf.flatMap { style.material($0) }
            let look = material?.dialed(a.realOf, style: style).look
            if let name = a.madeOf, let material {
                // Both ends' colors, each blended by the dial, and the pattern's at both ends.
                var colors: [(String, String?)] = [("scatter_color", material.look.scatterColor), ("sheen_color", material.look.sheenColor),
                              ("wear_color", material.look.wearColor), ("real.wear_color", material.realLook.wearColor),
                              ("real.color", material.realLook.color), ("real.scatter_color", material.realLook.scatterColor),
                              ("real.sheen_color", material.realLook.sheenColor)]
                let kind = PatternKind.named(material.pattern?.kind ?? "")
                for (end, values) in [("pattern", material.pattern?.values ?? [:]), ("real.pattern", material.realPattern)] {
                    for (key, v) in values.sorted(by: { $0.key < $1.key }) {
                        guard case .color(let c) = v, case .color? = kind?.keys[key]?.shape else { continue }
                        colors.append(("\(end).\(key)", c))
                    }
                }
                for (key, color) in colors {
                    guard let color else { continue }
                    do { _ = try Fill.named(color, style, at: "material `\(name)`'s `\(key)`") } catch {
                        throw LivenError("the mesh `\(a.name)` is made of `\(name)`, whose `\(key)` is `\(color)`: \(error)")
                    }
                }
            }
            try checkOwnPattern(a, finish, style: style)
            guard let here = finish.scatterWanting, look?.scatterColor == nil else { continue }
            throw LivenError("\(here) tints the terminator toward `scatter_color`, and \(a.madeOf.map { "its material, `\($0)`, gives none" } ?? "it is made of no material that gives one"): give the mesh one")
        }
    }
}
