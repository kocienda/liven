import AppKit

/// The figures a model reasons in by numbers rather than path data: a `line` written by its two ends, part of an
/// ellipse (`arc`), a regular `polygon` and a `star`. Each is an outline about the shape's origin, painted by the
/// shared paint keys as a `path` is, so it takes a stroke, a `draw`, an `edge`, and may be clipped to, traced and
/// combined by `op`.

/// A figure with an outline, drawn as a `path` draws: filled by the nonzero rule, then stroked as far as its `draw`
/// has reached, its lines at the frame's line factor.
protocol Figure: Shape, Outlined, Tintable {}

extension Figure {
    var written: Tint { Tint(color: paint.fillInk, stroke: paint.strokeInk, strokeWidth: paint.width) }

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        let box = (f.path ?? outline(w: f.w, h: f.h, geometry: f.geometry)).boundingBox
        guard !box.isNull, !box.isInfinite else { return nil }
        let reach = paint.at(f).reach + (f.wobble?.amplitude ?? 0)
        return box.insetBy(dx: -reach, dy: -reach)
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let base = f.path ?? outline(w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.map { $0.displace(base) } ?? base
        let paint = self.paint.at(f)
        paint.fill(ctx, path, rule: .winding, w: f.w, h: f.h)
        paint.stroke(ctx, path, w: f.w, h: f.h, drawn: f.drawn)
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let base = f.path ?? outline(w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.map { $0.displace(base) } ?? base
        return paint.at(f).ops(path, f)
    }
}

/// The point at `degrees` clockwise from 12 o'clock on the ellipse `w` by `h` about the origin, times `k`.
private func onEllipse(_ degrees: Double, w: Double, h: Double, _ k: Double = 1) -> CGPoint {
    let r = degrees * .pi / 180
    return CGPoint(x: k * w / 2 * sin(r), y: -k * h / 2 * cos(r))
}

/// A whole number from `key`, from `range`, required.
private func whole(_ t: Table, _ key: String, _ range: ClosedRange<Int>, what: String) throws -> Int {
    let v = try t.require(key, try t.number(key))
    guard v == v.rounded(), v >= Double(range.lowerBound), v <= Double(range.upperBound) else {
        throw LivenError("\(t.here(key)) is \(what), a whole number from \(range.lowerBound) to \(range.upperBound)" + t.note(key))
    }
    return Int(v)
}

/// A straight line from `from` to `to`, in the space `at` would be written in. The engine stands it at their
/// midpoint, its length its width and its direction its tilt (`Scene.init`), so it moves and turns as any shape.
struct LineShape: Figure, TwoEnded {
    let from: [Double]
    let to: [Double]
    let paint: Paint

    init(_ t: Table, _ env: Env) throws {
        from = try t.require("from", try t.numbers("from", count: [2]))
        to = try t.require("to", try t.numbers("to", count: [2]))
        if from == to { throw LivenError("\(t.here("to")) is where `from` is: a line runs between two points") }
        paint = try Paint(t, env, color: nil)
    }

    var thickness: Double { paint.width }

    func outline(w: Double, h: Double) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -w / 2, y: 0))
        p.addLine(to: CGPoint(x: w / 2, y: 0))
        return p
    }
}

/// A shape written by its two ends, `from` and `to`, in the space `at` would be written in. The engine stands it
/// at their midpoint, its length its width, its `thickness` its height and its direction its tilt (`Scene.init`),
/// so it moves and turns as any shape and takes no `at`, `corner`, `size` or `tilt`.
protocol TwoEnded {
    var from: [Double] { get }
    var to: [Double] { get }
    /// The height of its box: how thick it is across its direction.
    var thickness: Double { get }
}

extension TwoEnded {
    var length: Double { TwoEnds.placed(from: (from[0], from[1]), to: (to[0], to[1])).w }
    var middle: (x: Double, y: Double) {
        let p = TwoEnds.placed(from: (from[0], from[1]), to: (to[0], to[1]))
        return (p.x, p.y)
    }
    /// Its direction, in degrees clockwise from pointing right.
    var angle: Double { TwoEnds.placed(from: (from[0], from[1]), to: (to[0], to[1])).tilt }
}

/// The one derivation between a two-ended shape's ends and its place: it stands at their middle, as long as they
/// are apart and turned their way. Its written ends are placed by it when the movie is read, and a `frame.from`
/// or `frame.to` by it in each frame, so the two agree to the bit.
enum TwoEnds {
    /// The middle, the length and the direction in degrees clockwise from pointing right of the ends `a` and `b`.
    static func placed(from a: (Double, Double), to b: (Double, Double)) -> (x: Double, y: Double, w: Double, tilt: Double) {
        ((a.0 + b.0) / 2, (a.1 + b.1) / 2, hypot(b.0 - a.0, b.1 - a.1), atan2(b.1 - a.1, b.0 - a.0) * 180 / .pi)
    }

    /// The two ends of a shape standing at `(x, y)`, `w` long and turned `tilt` degrees.
    static func ends(x: Double, y: Double, w: Double, tilt: Double) -> (from: (Double, Double), to: (Double, Double)) {
        let r = tilt * .pi / 180
        let dx = cos(r) * w / 2, dy = sin(r) * w / 2
        return ((x - dx, y - dy), (x + dx, y + dy))
    }
}

/// The kinds written by two ends (`TwoEnded`), which place themselves and so are moved with their ends.
public enum TwoEndedKinds {
    public static let names: Set<String> = ["line", "limb"]
}

/// The flesh on a bone: a tapered outline from `from` to `to`, each end a half round about its point, `width[0]`
/// across at `from` and `width[1]` at `to`, so two limbs that share a joint and a width meet in one round. `swell`
/// pushes each side out (or, negative, in) by that much at `belly` of the way along, the first side the one on the
/// left going from `from` to `to`: a muscle. An end `flat` names (`from`, `to` or `both`) is cut square at its point. Filled and
/// stroked by the paint keys as a `path` is.
struct LimbShape: Figure, TwoEnded {
    enum End: String, CaseIterable { case round, flat }
    let from: [Double]
    let to: [Double]
    /// Its widths at `from` and `to`, and the swell of each side: written, or a `frame.width` and `frame.swell`'s in
    /// a frame (`Scene.framedShape`).
    var width: [Double]
    var swell: [Double]
    let belly: Double
    let ends: [End]
    /// The share of its width the light falls on, 0 to 1, with `shade` the paint of the rest; nil draws it in its
    /// color alone, as a limb always drew.
    let lit: Double?
    let shade: Fill?
    let paint: Paint

    init(_ t: Table, _ env: Env) throws {
        from = try t.require("from", try t.numbers("from", count: [2]))
        to = try t.require("to", try t.numbers("to", count: [2]))
        if from == to { throw LivenError("\(t.here("to")) is where `from` is: a limb runs between two points") }
        /// One number, which is both ends' or both sides', or two.
        func pair(_ key: String) throws -> [Double]? {
            if t.values[key] is [Any] { return try t.numbers(key, count: [2]) }
            return try t.number(key).map { [$0, $0] }
        }
        width = try t.require("width", try pair("width"))
        guard width.allSatisfy({ $0 >= 0 }), width.contains(where: { $0 > 0 }) else {
            throw LivenError("\(t.here("width")) is how wide the limb is at `from` and at `to`, neither below 0 and one above it")
        }
        swell = try pair("swell") ?? [0, 0]
        belly = try t.number("belly", or: 0.4)
        guard (0.05...0.95).contains(belly) else {
            throw LivenError("\(t.here("belly")) is how far along the limb its swell is greatest, from 0.05 to 0.95 of the way" + t.note("belly"))
        }
        switch try t.string("flat") {
        case nil: ends = [.round, .round]
        case "from": ends = [.flat, .round]
        case "to": ends = [.round, .flat]
        case "both": ends = [.flat, .flat]
        case let other?: throw LivenError("\(t.here("flat")) is the end cut square, one of from, to, both, not `\(other)`")
        }
        paint = try Paint(t, env, color: "blue")
        lit = try t.number("lit")
        if let lit {
            guard (0...1).contains(lit) else {
                throw LivenError("\(t.here("lit")) is the share of the limb's width the light falls on, from 0 to 1" + t.note("lit"))
            }
            if case .gradient? = paint.fill {
                throw LivenError("\(t.here("lit")): a limb lit in two tones takes a color, not a gradient, as its `color`")
            }
            guard paint.fill != nil else {
                throw LivenError("\(t.here("lit")): a limb with `fill = false` has no body for the light to fall on")
            }
            guard let s = try Fill.read(t, "shade", env.style) else {
                throw LivenError("\(t.here("shade")) is missing: a lit limb's shade side is painted in it")
            }
            if case .gradient = s { throw LivenError("\(t.here("shade")) is a color, a role or hex, not a gradient") }
            shade = s
        } else {
            if t.has("shade") { throw LivenError("\(t.here("shade")) paints the side away from the light, so it goes with `lit`") }
            shade = nil
        }
    }

    /// The side toward the light, as a band in the outline's own space: past the line parallel to the bone at
    /// `(lit − 0.5)` of each end's width from it, on the side `away` does not point to. Nil where no light falls
    /// across the frame or the limb is not lit.
    func litBand(_ f: ShapeFrame) -> CGPath? {
        guard let lit, let away = f.away else { return nil }
        let k = thickness > 0 ? f.h / thickness : 1
        let r0 = width[0] / 2 * k, r1 = width[1] / 2 * k
        let x0 = -f.w / 2, x1 = f.w / 2
        let sigma: Double = away.dy < 0 ? -1 : 1
        let e0 = sigma * (lit - 0.5) * r0 * 2, e1 = sigma * (lit - 0.5) * r1 * 2
        // The edge carried straight past each end, and the band closed far out on the light's side.
        let reach = max(r0, r1) * 4 + 1 + (f.wobble?.amplitude ?? 0) * 2
        let slope = f.w > 0 ? (e1 - e0) / f.w : 0
        let a = CGPoint(x: x0 - reach, y: e0 - slope * reach), b = CGPoint(x: x1 + reach, y: e1 + slope * reach)
        let far = -sigma * (max(r0, r1) * 4 + reach + abs(e1 - e0))
        let p = CGMutablePath()
        p.move(to: a)
        p.addLine(to: b)
        p.addLine(to: CGPoint(x: b.x, y: far))
        p.addLine(to: CGPoint(x: a.x, y: far))
        p.closeSubpath()
        return p
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let base = f.path ?? outline(w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.map { $0.displace(base) } ?? base
        let paint = self.paint.at(f)
        if let shade = shadeAt(f), let band = litBand(f) {
            ctx.addPath(path)
            shade.fillAdded(ctx, rule: .winding, w: f.w, h: f.h)
            ctx.saveGState()
            ctx.addPath(band)
            ctx.clip()
            paint.fill(ctx, path, rule: .winding, w: f.w, h: f.h)
            ctx.restoreGState()
        } else {
            paint.fill(ctx, path, rule: .winding, w: f.w, h: f.h)
        }
        paint.stroke(ctx, path, w: f.w, h: f.h, drawn: f.drawn)
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let base = f.path ?? outline(w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.map { $0.displace(base) } ?? base
        let paint = self.paint.at(f)
        guard let shade = shadeAt(f), let band = litBand(f) else { return paint.ops(path, f) }
        let box = CGSize(width: f.w, height: f.h)
        return [.fill(path, rule: .winding, ink: shade, box: box), .beginClip(band, rule: .winding)]
            + paint.fillOps(path, w: f.w, h: f.h) + [.endClip]
            + paint.strokeOps(path, w: f.w, h: f.h, drawn: f.drawn)
    }

    /// The paint of its shade side in the frame `f`: the one its frame color carries, else its own.
    func shadeAt(_ f: ShapeFrame) -> Fill? {
        guard shade != nil else { return nil }
        return f.tint?.dark.map { Fill.color($0) } ?? shade
    }

    /// The widest it is written, which is its box's height: the outline is scaled by the box's height over this,
    /// so a limb in a scaled cast member keeps its shape.
    var thickness: Double {
        let mid = width[0] + (width[1] - width[0]) * belly
        return max(width[0], width[1], mid + 2 * max(swell[0], swell[1], 0))
    }

    func outline(w: Double, h: Double) -> CGPath {
        let k = thickness > 0 ? h / thickness : 1
        let r0 = width[0] / 2 * k, r1 = width[1] / 2 * k
        let x0 = -w / 2, x1 = w / 2
        let p = CGMutablePath()
        /// One side from `a` through `m` to `b`: two cubics that meet smoothly at `m`, straight where the three
        /// are in line.
        func side(_ a: CGPoint, _ m: CGPoint, _ b: CGPoint) {
            let t = CGPoint(x: (b.x - a.x) / 2, y: (b.y - a.y) / 2)
            p.addCurve(to: m, control1: CGPoint(x: a.x + (m.x - a.x) / 3, y: a.y + (m.y - a.y) / 3),
                       control2: CGPoint(x: m.x - t.x / 3, y: m.y - t.y / 3))
            p.addCurve(to: b, control1: CGPoint(x: m.x + t.x / 3, y: m.y + t.y / 3),
                       control2: CGPoint(x: b.x - (b.x - m.x) / 3, y: b.y - (b.y - m.y) / 3))
        }
        // A side leaves a round end where the two rounds' common tangent touches it, so a strong taper has no
        // kink there: the tangent leans by `lean` from square to the bone. A flat end is left at its point.
        let lean = w > 0 ? asin(max(-0.95, min(0.95, (r0 - r1) / w))) : 0
        let a0 = ends[0] == .round ? lean : 0, a1 = ends[1] == .round ? lean : 0
        let from = CGPoint(x: x0 + r0 * sin(a0), y: r0 * cos(a0)), to = CGPoint(x: x1 + r1 * sin(a1), y: r1 * cos(a1))
        /// The point of a side at `belly`, pushed out by its swell.
        func middle(_ sign: Double, _ swell: Double) -> CGPoint {
            CGPoint(x: from.x + (to.x - from.x) * belly, y: sign * (from.y + (to.y - from.y) * belly + swell * k))
        }
        // With y down and the limb running toward +x, the left side is the one at -y.
        p.move(to: CGPoint(x: from.x, y: -from.y))
        side(CGPoint(x: from.x, y: -from.y), middle(-1, swell[0]), CGPoint(x: to.x, y: -to.y))
        if ends[1] == .round, r1 > 0 {
            p.addArc(center: CGPoint(x: x1, y: 0), radius: r1, startAngle: -.pi / 2 + a1, endAngle: .pi / 2 - a1, clockwise: false)
        } else {
            p.addLine(to: to)
        }
        side(to, middle(1, swell[1]), from)
        if ends[0] == .round, r0 > 0 {
            p.addArc(center: CGPoint(x: x0, y: 0), radius: r0, startAngle: .pi / 2 - a0, endAngle: 3 * .pi / 2 + a0, clockwise: false)
        }
        p.closeSubpath()
        return p
    }
}

/// Part of the ellipse inscribed in the box, from `angles[0]` to `angles[1]` degrees clockwise from 12 o'clock;
/// open, or closed by a chord or through the center as `close` says.
struct ArcShape: Figure {
    enum Close: String, CaseIterable { case none, chord, pie }
    let angles: [Double]
    let close: Close
    let paint: Paint

    init(_ t: Table, _ env: Env) throws {
        angles = try t.require("angles", try t.numbers("angles", count: [2]))
        guard angles[1] > angles[0] else {
            throw LivenError("\(t.here("angles")) runs clockwise from its first angle to its second, which is past it")
        }
        guard angles[1] - angles[0] <= 360 else {
            throw LivenError("\(t.here("angles")) sweeps \(CastMembers.written(angles[1] - angles[0])) degrees: an arc sweeps at most 360")
        }
        let name = try t.string("close") ?? "none"
        guard let close = Close(rawValue: name) else {
            throw LivenError("\(t.here("close")) is one of \(Close.allCases.map(\.rawValue).joined(separator: ", ")), not `\(name)`")
        }
        self.close = close
        paint = try Paint(t, env, color: nil)
    }

    func outline(w: Double, h: Double) -> CGPath {
        let p = CGMutablePath()
        // On the unit circle, 12 o'clock is -90 degrees; with y down, an angle that grows runs clockwise.
        let scale = CGAffineTransform(scaleX: w / 2, y: h / 2)
        let start = (angles[0] - 90) * .pi / 180, end = (angles[1] - 90) * .pi / 180
        if close == .pie { p.move(to: .zero) }
        p.addArc(center: .zero, radius: 1, startAngle: start, endAngle: end, clockwise: false, transform: scale)
        if close != .none { p.closeSubpath() }
        return p
    }
}

/// A regular polygon of `sides` corners on the ellipse inscribed in the box, the first at 12 o'clock, each corner
/// rounded by `radius` (`Corners`).
struct PolygonShape: Figure {
    let sides: Int
    var radius: Double
    let paint: Paint

    init(_ t: Table, _ env: Env) throws {
        sides = try whole(t, "sides", 3...64, what: "how many corners it has")
        radius = try Corners.radius(t)
        paint = try Paint(t, env, color: "blue")
    }

    func outline(w: Double, h: Double) -> CGPath { outline(w: w, h: h, geometry: 1) }

    func outline(w: Double, h: Double, geometry: Double) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: (0..<sides).map { onEllipse(360 * Double($0) / Double(sides), w: w, h: h) })
        p.closeSubpath()
        return Corners.rounded(p, radius: radius * geometry)
    }
}

/// A star of `points` points on the ellipse inscribed in the box, the first at 12 o'clock, its inner corners on
/// the same ellipse scaled by `inner`; its points and its inner corners rounded alike by `radius` (`Corners`).
struct StarShape: Figure {
    let points: Int
    let inner: Double
    var radius: Double
    let paint: Paint

    init(_ t: Table, _ env: Env) throws {
        points = try whole(t, "points", 2...64, what: "how many points it has")
        inner = try t.number("inner", or: 0.4)
        guard (0.05...0.95).contains(inner) else {
            throw LivenError("\(t.here("inner")) is how far out its inner corners are, from 0.05 to 0.95 of the way" + t.note("inner"))
        }
        radius = try Corners.radius(t)
        paint = try Paint(t, env, color: "blue")
    }

    func outline(w: Double, h: Double) -> CGPath { outline(w: w, h: h, geometry: 1) }

    func outline(w: Double, h: Double, geometry: Double) -> CGPath {
        let p = CGMutablePath()
        let step = 180 / Double(points)
        p.addLines(between: (0..<(2 * points)).map { onEllipse(step * Double($0), w: w, h: h, $0.isMultiple(of: 2) ? 1 : inner) })
        p.closeSubpath()
        return Corners.rounded(p, radius: radius * geometry)
    }
}
