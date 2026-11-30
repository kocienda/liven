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
struct LineShape: Figure {
    let from: [Double]
    let to: [Double]
    let paint: Paint

    init(_ t: Table, _ env: Env) throws {
        from = try t.require("from", try t.numbers("from", count: [2]))
        to = try t.require("to", try t.numbers("to", count: [2]))
        if from == to { throw LivenError("\(t.here("to")) is where `from` is: a line runs between two points") }
        paint = try Paint(t, env, color: nil)
    }

    var length: Double { hypot(to[0] - from[0], to[1] - from[1]) }
    var middle: (x: Double, y: Double) { ((from[0] + to[0]) / 2, (from[1] + to[1]) / 2) }
    /// Its direction, in degrees clockwise from pointing right.
    var angle: Double { atan2(to[1] - from[1], to[0] - from[0]) * 180 / .pi }

    func outline(w: Double, h: Double) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -w / 2, y: 0))
        p.addLine(to: CGPoint(x: w / 2, y: 0))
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
