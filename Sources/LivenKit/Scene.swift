import AppKit

/// A graphic as a scene file declares it: shapes from the vocabulary, each with a resting pose and up to four
/// acts in order.
///
///     fly / appear   how it arrives: flown in to rest at `land`, or grown and faded in where it stands
///     move           one or more trips to another pose (a pile sorting itself, three pills closing into one)
///     tuck           the match cut: onto a cell of the real picture, fading onto it
///     exit           for a scene with no picture under it: off, or out
///
/// Times are seconds, or the name of a beat from `[beats]`, or a beat and an offset ("snap+0.3"). Every curve and
/// default duration comes from the style, so two scenes move alike without either saying so.
public final class Scene: Drawing {
    struct Fly { var land: Double, flight: Double, fromX: Double, fromY: Double, spin: Double, scale: Double, fade: Double }
    struct Appear { var at: Double, dur: Double, scale: Double }
    enum Enter { case still, fly(Fly), appear(Appear) }
    struct Move {
        var at: Double, stagger: Double, dur: Double
        var to: [Double]?, size: [Double]?, scale: Double?
        var tilt: Double, morph: Bool, fade: Double?, gone: Bool
        /// A thrown trip: steady across, and lifted this many px at its middle on a parabola (a ball's bounce).
        var arc: Double
    }
    struct Tuck { var at: Double, stagger: Double, dur: Double, cell: [Double], fit: String, light: Bool }
    struct Exit { var at: Double, dur: Double, by: [Double], fade: Bool }
    struct Actor {
        var name: String
        var shape: Shape
        var x: Double, y: Double, w: Double, h: Double, tilt: Double
        var index: Double
        var shadow: Bool
        var enter: Enter
        var moves: [Move]
        var tuck: Tuck?
        var exit: Exit?
    }
    struct Pose { var x: Double, y: Double, w: Double, h: Double, tilt: Double, alpha = 1.0, morph = 0.0 }

    public let env: Env
    public let until: Double
    let actors: [Actor]
    let beats: [String: Double]
    /// When the ground starts to clear; nil for a ground that stays.
    let clearAt: Double?
    /// When the last lit cell's shape is in, plus a breath: the cells' lights go out together from here.
    let allIn: Double?

    static let glow = 0.3
    static let shapeKeys = ["kind", "like", "at", "corner", "size", "tilt", "index", "shadow", "fly", "appear", "move", "tuck", "exit"]

    public init(_ t: Table, _ env: Env) throws {
        self.env = env
        try t.only(["size", "fps", "style", "beats", "template", "shape", "cells", "clear", "end", "choreography"])
        var beats: [String: Double] = [:]
        if let b = try t.table("beats") {
            for k in b.values.keys { beats[k] = try b.require(k, try b.number(k)) }
        }
        self.beats = beats
        func time(_ table: Table, _ key: String) throws -> Double? {
            guard let v = table.values[key] else { return nil }
            if let d = Table.double(v) { return d }
            guard let s = v as? String else { throw LivenError("\(table.here(key)) is a time: seconds, or a beat's name") }
            var name = s, offset = 0.0
            if let cut = s.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }) {
                name = String(s[..<cut]).trimmingCharacters(in: .whitespaces)
                guard let o = Double(s[cut...].replacingOccurrences(of: " ", with: "")) else { throw LivenError("\(table.here(key)): `\(s)` is not a beat and an offset") }
                offset = o
            }
            guard let at = beats[name] else {
                throw LivenError("\(table.here(key)) names the beat `\(name)`, which `[beats]` does not have (it has: \(beats.keys.sorted().joined(separator: ", ")))")
            }
            return offset == 0 ? at : at + offset
        }
        clearAt = try time(t, "clear") ?? beats["snap"]

        let templates = try t.table("template")
        let motion = env.style.motion
        var actors: [Actor] = []
        for (n, raw) in try t.tables("shape").enumerated() {
            var s = raw
            if let like = try raw.string("like") {
                guard let base = try templates?.table(like) else { throw LivenError("\(raw.here("like")) names the template `\(like)`, which `[template]` does not have") }
                s = Table(deepMerge(base.values, raw.values), path: raw.path)
            }
            let kind = try ShapeKinds.kind(try s.require("kind", try s.string("kind")))
            try s.only(Scene.shapeKeys + kind.keys)
            let shape = try kind.make(s, env)

            // The resting pose.
            var w: Double, h: Double
            if let one = Table.double(s.values["size"]) {
                w = one
                h = one * (shape.aspect ?? 1)
            } else {
                let wh = try s.require("size", try s.numbers("size", count: [2]))
                w = wh[0]; h = wh[1]
            }
            var x: Double, y: Double
            if let c = try s.numbers("corner", count: [2]) {
                x = c[0] + w / 2; y = c[1] + h / 2
            } else {
                let c = try s.require("at", try s.numbers("at", count: [2]))
                x = c[0]; y = c[1]
            }
            let tilt = try s.number("tilt", or: 0)

            var enter = Enter.still
            if let f = try s.table("fly") {
                try f.only(["land", "from", "from_at", "flight", "spin", "scale", "fade"])
                var fx = x, fy = y
                if let abs = try f.numbers("from_at", count: [2]) { fx = abs[0]; fy = abs[1] }
                else if let off = try f.numbers("from", count: [2]) { fx = x + off[0]; fy = y + off[1] }
                else { throw LivenError("\(f.path) needs `from` (an offset from rest) or `from_at` (a place in the frame)") }
                enter = .fly(Fly(
                    land: try f.require("land", try time(f, "land")), flight: try f.number("flight", or: motion.flight), fromX: fx, fromY: fy,
                    spin: try f.number("spin", or: motion.spin), scale: try f.number("scale", or: 1), fade: try f.number("fade", or: 0)))
            } else if let a = try s.table("appear") {
                try a.only(["at", "dur", "scale"])
                enter = .appear(Appear(at: try a.require("at", try time(a, "at")), dur: try a.number("dur", or: motion.move), scale: try a.number("scale", or: 0.72)))
            }

            var moves: [Move] = []
            for m in try s.tables("move") {
                try m.only(["at", "stagger", "dur", "to", "size", "scale", "tilt", "morph", "fade", "gone", "arc"])
                var size = try m.numbers("size", count: [1, 2])
                if let one = size, one.count == 1 { size = [one[0], one[0] * (shape.aspect ?? 1)] }
                moves.append(Move(
                    at: try m.require("at", try time(m, "at")), stagger: try m.number("stagger", or: 0), dur: try m.number("dur", or: motion.move),
                    to: try m.numbers("to", count: [2]), size: size, scale: try m.number("scale"),
                    tilt: try m.number("tilt", or: 0), morph: try m.bool("morph"), fade: try m.number("fade"), gone: try m.bool("gone"), arc: try m.number("arc", or: 0)))
            }

            var tuck: Tuck?
            if let k = try s.table("tuck") {
                try k.only(["cell", "at", "stagger", "dur", "fit", "light"])
                let fit = try k.string("fit") ?? (shape.aspect == nil ? "rect" : "width")
                guard ["rect", "width", "box"].contains(fit) else { throw LivenError("\(k.here("fit")) is one of rect, width, box") }
                guard let at = try time(k, "at") ?? beats["snap"] else { throw LivenError("\(k.path) needs `at`, or a beat named `snap`") }
                tuck = Tuck(
                    at: at, stagger: try k.number("stagger", or: 0), dur: try k.number("dur", or: motion.tuck),
                    cell: try env.rect(k.values["cell"], in: \.cells, what: "\(k.path): `cell`"), fit: fit, light: try k.bool("light"))
            }

            var exit: Exit?
            if let e = try s.table("exit") {
                try e.only(["at", "dur", "by", "fade"])
                exit = Exit(at: try e.require("at", try time(e, "at")), dur: try e.number("dur", or: motion.flight), by: try e.numbers("by", count: [2]) ?? [0, 0], fade: try e.bool("fade", or: true))
            }

            actors.append(Actor(
                name: "\(kind.name) \(n + 1)", shape: shape, x: x, y: y, w: w, h: h, tilt: tilt,
                index: try s.number("index", or: Double(n)), shadow: try s.bool("shadow", or: true),
                enter: enter, moves: moves, tuck: tuck, exit: exit))
        }
        guard !actors.isEmpty else { throw LivenError("the scene has no `[[shape]]`") }
        self.actors = actors

        let lit = actors.compactMap { a in a.tuck.flatMap { $0.light ? $0.at + a.index * $0.stagger + $0.dur : nil } }
        allIn = lit.max().map { $0 + 0.02 }

        if let end = try time(t, "end") {
            until = end
        } else {
            var last = 0.0
            for a in actors {
                let gone = Scene.gone(a)
                guard gone.isFinite else {
                    throw LivenError("\(a.name) never leaves (no tuck, no exit, no move with `gone`), so the scene has no end: give `end` at the top of the file")
                }
                last = max(last, gone)
            }
            if let allIn { last = max(last, allIn + Scene.glow) }
            if let clearAt { last = max(last, clearAt + motion.clear) }
            until = last
        }
    }

    /// When an actor leaves the frame for good.
    static func gone(_ a: Actor) -> Double {
        var g = Double.infinity
        for m in a.moves where m.gone { g = min(g, m.at + a.index * m.stagger + m.dur) }
        if let k = a.tuck { g = min(g, k.at + a.index * k.stagger + k.dur) }
        if let e = a.exit { g = min(g, e.at + e.dur) }
        return g
    }

    /// Where an actor is at `t`, and how long it has been at rest; nil while it is not in the frame.
    func pose(_ a: Actor, _ t: Double) -> (Pose, Double?)? {
        var p = Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt)
        var since: Double? = t
        switch a.enter {
        case .still:
            break
        case .fly(let e):
            let start = e.land - e.flight
            if t < start { return nil }
            if t < e.land {
                let u = outCubic((t - start) / e.flight)
                p.x = lerp(e.fromX, a.x, u)
                p.y = lerp(e.fromY, a.y, u)
                p.tilt = lerp(a.tilt * e.spin, a.tilt, u)
                if e.scale != 1 {
                    p.w = lerp(a.w * e.scale, a.w, u)
                    p.h = lerp(a.h * e.scale, a.h, u)
                }
                if e.fade > 0 { p.alpha = clamp((t - start) / e.fade) }
                since = nil
            } else {
                since = t - e.land
            }
        case .appear(let e):
            // Up from a smaller self and out of nothing, over the back two thirds of the move it answers.
            if t < e.at + e.dur * 0.3 { return nil }
            p.alpha = clamp(((t - e.at) / e.dur - 0.3) / 0.6)
            let grow = outCubic((t - e.at - e.dur * 0.3) / (e.dur * 0.9))
            p.w = lerp(a.w * e.scale, a.w, grow)
            p.h = lerp(a.h * e.scale, a.h, grow)
            since = t - e.at
        }

        // `rest` is where the actor stands once every move so far has run its course: the next act starts from it.
        var rest = Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt)
        for m in a.moves {
            let leave = m.at + a.index * m.stagger
            var after = rest
            if let to = m.to { after.x = to[0]; after.y = to[1] }
            if let size = m.size { after.w = size[0]; after.h = size[1] } else if let k = m.scale { after.w = rest.w * k; after.h = rest.h * k }
            after.tilt = m.tilt
            if m.morph { after.morph = 1 }
            if t > leave {
                if m.gone && t >= leave + m.dur { return nil }
                let raw = (t - leave) / m.dur
                let u = inOutCubic(raw)
                if m.arc != 0 {
                    let v = clamp(raw)
                    p.x = lerp(rest.x, after.x, v)
                    p.y = lerp(rest.y, after.y, v) - m.arc * 4 * v * (1 - v)
                } else {
                    p.x = lerp(rest.x, after.x, u)
                    p.y = lerp(rest.y, after.y, u)
                }
                if m.size != nil {
                    p.w = lerp(rest.w, after.w, u)
                    p.h = lerp(rest.h, after.h, u)
                } else if let k = m.scale {
                    let s = lerp(1, k, u)
                    p.w = rest.w * s
                    p.h = rest.h * s
                }
                p.tilt = lerp(rest.tilt, m.tilt, u)
                if m.morph { p.morph = u }
                if let f = m.fade { p.alpha = 1 - clamp((raw - f) / (1 - f)) }
            }
            rest = after
        }

        if let k = a.tuck {
            let leave = k.at + a.index * k.stagger
            if t >= leave + k.dur { return nil }
            if t > leave {
                let raw = (t - leave) / k.dur
                let u = inOutCubic(raw)
                let cell = k.cell
                p.x = lerp(rest.x, cell[0] + cell[2] / 2, u)
                p.y = lerp(rest.y, cell[1] + cell[3] / 2, u)
                switch k.fit {
                case "box":
                    p.w = lerp(rest.w, max(cell[2], cell[3]) * a.shape.inkShare, u)
                    p.h = p.w
                case "width":
                    p.w = lerp(rest.w, cell[2], u)
                    p.h = p.w * (rest.h / rest.w)
                default:
                    p.w = lerp(rest.w, cell[2], u)
                    p.h = lerp(rest.h, cell[3], u)
                }
                p.tilt = lerp(rest.tilt, 0, u)
                p.morph = rest.morph
                // On the real thing for the last third of the trip, and fading onto it.
                p.alpha = 1 - clamp((raw - 0.7) / 0.3)
            }
        }

        if let e = a.exit {
            if t >= e.at + e.dur { return nil }
            if t > e.at {
                let raw = (t - e.at) / e.dur
                let u = inCubic(raw)
                p.x += e.by[0] * u
                p.y += e.by[1] * u
                if e.fade { p.alpha *= 1 - clamp(raw) }
            }
        }
        return (p, since)
    }

    func groundAlpha(_ t: Double) -> Double {
        guard let clearAt else { return 1 }
        return 1 - clamp((t - clearAt) / env.style.motion.clear)
    }

    /// The shapes as they stand at `t`, over whatever is already in `ctx`. `ground` is how much of the ground is
    /// still there (the shadows go with it); `shadowScale` is for a still that draws the scene smaller.
    func paint(_ ctx: CGContext, _ t: Double, ground: Double, shadowScale: Double) throws {
        let shadow = env.style.shadow
        for a in actors {
            if let k = a.tuck, k.light, let allIn {
                // The cell's light: up as its shape arrives, held, then down with every other cell's on one clock.
                // The frame it is drawn in is fixed, so the camera under it must be still until it is out.
                let arrive = k.at + a.index * k.stagger + k.dur
                let lit = clamp((t - (arrive - 0.12)) / 0.12) * (1 - clamp((t - allIn) / Scene.glow))
                if lit > 0 {
                    let r = CGRect(x: k.cell[0] - 6, y: k.cell[1] - 6, width: k.cell[2] + 12, height: k.cell[3] + 12)
                    ctx.saveGState()
                    ctx.setShadow(offset: .zero, blur: 18, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.9 * lit))
                    ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: lit))
                    ctx.setLineWidth(3)
                    ctx.addPath(CGPath(roundedRect: r, cornerWidth: 12, cornerHeight: 12, transform: nil))
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
            guard let (p, since) = pose(a, t) else { continue }
            var land = 0.0
            if case .fly(let e) = a.enter { land = e.land } else if case .appear(let e) = a.enter { land = e.at }
            let frame = ShapeFrame(w: p.w, h: p.h, alpha: p.alpha, morph: p.morph, sinceLand: since, t: t, land: land, gone: Scene.gone(a), restW: a.w)
            ctx.saveGState()
            if a.shape.composited {
                if a.shadow {
                    ctx.setShadow(offset: CGSize(width: 0, height: shadow.dy * shadowScale), blur: shadow.blur * shadowScale, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: shadow.alpha * ground))
                }
                ctx.translateBy(x: p.x, y: p.y)
                if p.tilt != 0 { ctx.rotate(by: p.tilt * .pi / 180) }
                if p.alpha > 0 {
                    ctx.saveGState()
                    ctx.setAlpha(p.alpha)
                    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
                    try a.shape.draw(ctx, frame, env)
                    ctx.endTransparencyLayer()
                    ctx.restoreGState()
                }
            } else {
                ctx.translateBy(x: p.x, y: p.y)
                ctx.rotate(by: p.tilt * .pi / 180)
                try a.shape.draw(ctx, frame, env)
            }
            ctx.restoreGState()
        }
    }

    public func image(at t: Double, panels: [Panel]) throws -> CGImage {
        let ctx = try makeCanvas(env.width, env.height)
        if panels.isEmpty {
            let ground = groundAlpha(t)
            drawGround(ctx, env, ground)
            try paint(ctx, t, ground: ground, shadowScale: 1)
        } else {
            drawGround(ctx, env, 1)
            for panel in panels {
                ctx.saveGState()
                ctx.translateBy(x: env.width / 2, y: panel.to)
                ctx.scaleBy(x: panel.scale, y: panel.scale)
                ctx.translateBy(x: -env.width / 2, y: -panel.from)
                try paint(ctx, panel.t, ground: 1, shadowScale: panel.scale)
                ctx.restoreGState()
            }
        }
        guard let image = ctx.makeImage() else { throw LivenError("could not make the frame at t = \(t)") }
        return image
    }

    public var summary: [String] {
        func s(_ x: Double) -> String { String(format: "%.2f", x) }
        var out = ["style \(env.style.name), \(Int(env.width)) × \(Int(env.height)) at \(Int(env.fps)) fps, \(frames) frames, to \(s(until)) s"]
        if !beats.isEmpty { out.append("beats: " + beats.sorted { $0.value < $1.value }.map { "\($0.key) \(s($0.value))" }.joined(separator: ", ")) }
        for a in actors {
            var acts: [String] = []
            switch a.enter {
            case .still: acts.append("there from 0")
            case .fly(let e): acts.append("lands \(s(e.land))")
            case .appear(let e): acts.append("appears \(s(e.at))")
            }
            for m in a.moves { acts.append("moves \(s(m.at + a.index * m.stagger))" + (m.gone ? " and goes" : "")) }
            if let k = a.tuck { acts.append("tucks \(s(k.at + a.index * k.stagger))") }
            if let e = a.exit { acts.append("exits \(s(e.at))") }
            out.append("  \(a.name): " + acts.joined(separator: ", "))
        }
        return out
    }
}
