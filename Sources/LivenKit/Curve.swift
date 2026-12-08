import Foundation

/// The curve an act travels on: how far along its way it is at each moment of its time. A curve is named in a scene
/// as `ease`: a name (`"spring"`), a cubic bezier (`[x1, y1, x2, y2]`, as CSS writes one), or a spring of a chosen
/// bounce (`{ spring = { bounce = 0.3 } }`) or an anticipation of a chosen share (`{ anticipate = 0.12 }`). The three
/// cubics and `back` are the very functions of `Easing.swift`, called directly, so an `ease` that names an act's own
/// curve draws the frames it draws with none.
public indirect enum Curve: Equatable {
    public enum Power: String, CaseIterable { case quad, cubic, quart, expo }
    public enum Direction: String, CaseIterable { case `in`, out, inOut = "in-out" }

    case linear
    case power(Power, Direction)
    /// Overshoots its rest and comes back (`outBack`).
    case back
    /// Lands and bounces.
    case bounce
    /// Rings past its rest and settles.
    case elastic
    /// A damped oscillation fitted to the act's own time: its first swing passes rest by `bounce` of the travel, and
    /// it is exactly at rest when the act ends.
    case spring(bounce: Double)
    /// A cubic bezier from (0, 0) to (1, 1) through (x1, y1) and (x2, y2).
    case bezier(Double, Double, Double, Double)

    /// Goes back by `share` of the trip before it goes, then out and eased to rest: the law of anticipation. The wind
    /// takes the first quarter of the act's time at the named share and less in step with a smaller one, so a share of
    /// 0 is the plain ease it winds from, `out-cubic`, or with `back` true `back`, which passes its mark at the end.
    case anticipate(share: Double, back: Bool)

    /// The same wind before any other curve: back by `share` of the trip, then from there to the end on `base`,
    /// written `{ anticipate = 0.1, then = "in-cubic" }`. A share of 0 is `base` itself.
    case wound(share: Double, base: Curve)

    /// Another curve ended by a pass and return: it runs on `base`, passes its mark by `pass` of the trip and comes
    /// back, swinging `swings` half turns about true as it does, and is exactly at its mark when the act ends. It is
    /// the curve a go with `settle` gives each part by its material (`Settle.curve`), and no movie writes it.
    case settled(base: Curve, pass: Double, swings: Double)

    /// The named springs and their bounce.
    static let springs: [(name: String, bounce: Double)] = [("spring", 0.25), ("spring-soft", 0.1), ("spring-snappy", 0.4)]

    /// The share the named anticipations wind by: the law's 0.08 of the trip.
    public static let wind = 0.08
    /// The most a written anticipation may wind by.
    static let mostWind = 0.5
    /// The share of the act's time the wind takes at the named share.
    static let windTime = 0.25

    /// Every name a scene may give `ease`, in the order the reference lists them.
    public static let names: [String] = ["linear"]
        + Power.allCases.flatMap { p in Direction.allCases.map { "\($0.rawValue)-\(p.rawValue)" } }
        + ["back", "bounce", "elastic"]
        + springs.map(\.name)
        + ["anticipate", "anticipate-back"]

    /// The curve a name gives, or nil.
    public static func named(_ name: String) -> Curve? {
        switch name {
        case "linear": return .linear
        case "back": return .back
        case "bounce": return .bounce
        case "elastic": return .elastic
        case "anticipate": return .anticipate(share: wind, back: false)
        case "anticipate-back": return .anticipate(share: wind, back: true)
        default: break
        }
        if let s = springs.first(where: { $0.name == name }) { return .spring(bounce: s.bounce) }
        for p in Power.allCases {
            for d in Direction.allCases where name == "\(d.rawValue)-\(p.rawValue)" { return .power(p, d) }
        }
        return nil
    }

    /// The curve a scene's `ease` gives: nil when there is none. `path` is the key's whole address, for the error.
    public static func read(_ value: Any?, at path: String) throws -> Curve? {
        guard let value else { return nil }
        let shapes = "a curve's name, four numbers [x1, y1, x2, y2], { spring = { bounce = <0 to 0.9> } }, { anticipate = <0 to 0.5> } or { anticipate = <0 to 0.5>, then = <a curve> }"
        if let name = value as? String {
            guard let c = named(name) else {
                throw LivenError("`\(path)`: no curve `\(name)` (there are: \(names.joined(separator: ", ")))")
            }
            return c
        }
        if let list = value as? [Any] {
            let n = list.compactMap { Table.double($0) }
            guard n.count == 4, list.count == 4, n.allSatisfy(\.isFinite) else {
                throw LivenError("`\(path)` must be \(shapes); a bezier is four numbers, not \(list.count)")
            }
            guard (0...1).contains(n[0]), (0...1).contains(n[2]) else {
                throw LivenError("`\(path)`: a bezier's x1 and x2 are from 0 to 1, not \(fmt(n[0])) and \(fmt(n[2]))")
            }
            return .bezier(n[0], n[1], n[2], n[3])
        }
        if let table = value as? [String: Any] {
            if let key = ["anticipate", "anticipate-back"].first(where: { table[$0] != nil }), table.count == 1 || (table.count == 2 && table["then"] != nil) {
                guard let share = Table.double(table[key]!), share.isFinite else {
                    throw LivenError("`\(path).\(key)` must be a number, the share of the trip it winds back by (0 to \(fmt(mostWind)))")
                }
                guard share >= 0, share <= mostWind else {
                    throw LivenError("`\(path).\(key)` is from 0 to \(fmt(mostWind)), not \(fmt(share))")
                }
                guard let then = table["then"] else { return .anticipate(share: share, back: key == "anticipate-back") }
                guard key == "anticipate" else { throw LivenError("`\(path).then` goes with `anticipate`: `anticipate-back` winds from `back` already") }
                guard let base = try read(then, at: "\(path).then") else { throw LivenError("`\(path).then` must be the curve it goes on after its wind") }
                if case .wound = base { throw LivenError("`\(path).then` winds already: one wind a curve") }
                return share == 0 ? base : .wound(share: share, base: base)
            }
            guard table.count == 1, let spring = table["spring"] else {
                throw LivenError("`\(path)` must be \(shapes)")
            }
            guard let s = spring as? [String: Any] else { throw LivenError("`\(path).spring` must be a table, { bounce = <0 to 0.9> }") }
            if let other = s.keys.sorted().first(where: { $0 != "bounce" }) {
                throw LivenError("`\(path).spring` takes only `bounce`, not `\(other)`")
            }
            var bounce = 0.25
            if let b = s["bounce"] {
                guard let d = Table.double(b) else { throw LivenError("`\(path).spring.bounce` must be a number") }
                bounce = d
            }
            guard bounce >= 0, bounce <= 0.9 else {
                throw LivenError("`\(path).spring.bounce` is from 0 to 0.9, not \(fmt(bounce))")
            }
            return .spring(bounce: bounce)
        }
        throw LivenError("`\(path)` must be \(shapes)")
    }

    /// What a scene file says for this curve: its name, its four numbers, or its spring table.
    public var written: Any {
        switch self {
        case .linear: return "linear"
        case .power(let p, let d): return "\(d.rawValue)-\(p.rawValue)"
        case .back: return "back"
        case .bounce: return "bounce"
        case .elastic: return "elastic"
        case .spring(let b):
            if let s = Curve.springs.first(where: { $0.bounce == b }) { return s.name }
            return ["spring": ["bounce": b]]
        case .bezier(let x1, let y1, let x2, let y2): return [x1, y1, x2, y2]
        case .anticipate(let s, let back):
            let name = back ? "anticipate-back" : "anticipate"
            return s == Curve.wind ? name : [name: s]
        case .wound(let s, let base): return ["anticipate": s, "then": base.written] as [String: Any]
        case .settled(let base, _, _): return base.written
        }
    }

    /// How far along at `u`, the act's time as a fraction: 0 at its start, 1 at its end. `u` is clamped to [0, 1];
    /// the answer may pass 0 or 1 for a curve that overshoots.
    public func value(_ u: Double) -> Double {
        switch self {
        case .linear: return clamp(u)
        case .power(.cubic, .in): return inCubic(u)
        case .power(.cubic, .out): return outCubic(u)
        case .power(.cubic, .inOut): return inOutCubic(u)
        case .power(let p, let d): return Curve.power(p, d, clamp(u))
        case .back: return outBack(u)
        case .bounce: return Curve.outBounce(clamp(u))
        case .elastic: return Curve.outElastic(clamp(u))
        case .spring(let b): return Curve.spring(clamp(u), bounce: b)
        case .bezier(let x1, let y1, let x2, let y2): return Curve.bezier(clamp(u), x1, y1, x2, y2)
        case .anticipate(let s, let back): return Curve.anticipate(clamp(u), share: s, back: back)
        case .wound(let s, let base): return Curve.wound(clamp(u), share: s, base: base)
        case .settled(let base, let pass, let swings): return Curve.settled(clamp(u), base: base, pass: pass, swings: swings)
        }
    }

    // MARK: Strikes

    /// A moment a curve's speed breaks at: `at`, the act's time as a fraction, and `speed`, how much of the curve's
    /// speed is lost there at once, in trips per act (the slope before less the slope after).
    public struct Strike: Equatable {
        public var at: Double
        public var speed: Double
    }

    /// Where this curve strikes: each moment at its end or inside it, never its start, at which its speed changes at
    /// once, so the thing it carries is struck by that change. The one table of which curves strike: `linear` and the
    /// `in-` powers once, at the end, with the speed they end at; `bounce` at each of its landings, each softer; and
    /// a bezier written to end at speed once, at the end, with the slope it ends on; and every curve written to end
    /// at rest nothing. It has no `default`, so a new curve must answer.
    public var strikes: [Strike] {
        switch self {
        case .linear:
            return [Strike(at: 1, speed: 1)]
        case .power(let p, .in):
            switch p {
            case .quad: return [Strike(at: 1, speed: 2)]
            case .cubic: return [Strike(at: 1, speed: 3)]
            case .quart: return [Strike(at: 1, speed: 4)]
            case .expo: return [Strike(at: 1, speed: 10 * log(2.0))]
            }
        case .power(_, .out), .power(_, .inOut):
            return []
        case .bounce:
            // `outBounce`'s four arcs, each `n·w²` about its own middle: its slope is `2n·w`, and at a landing the
            // slope up into it less the slope down out of it is lost.
            let n = 7.5625, d = 2.75
            return [Strike(at: 1 / d, speed: 2 * n * 1.5 / d), Strike(at: 2 / d, speed: 2 * n * 0.75 / d),
                    Strike(at: 2.5 / d, speed: 2 * n * 0.375 / d), Strike(at: 1, speed: 2 * n * 0.125 / d)]
        case .wound(let s, let base):
            // The base's own, each later by the wind's time and harder by the longer trip in the shorter time.
            let f = Curve.windTime * min(1, s / Curve.wind)
            return base.strikes.map { Strike(at: f + (1 - f) * $0.at, speed: $0.speed * (1 + s) / (1 - f)) }
        case .bezier(_, _, let x2, let y2):
            // It ends on the line from its second handle to (1, 1). A handle straight under or over the end ends
            // upright, which is no speed a thing can be struck by.
            guard x2 < 1, y2 != 1 else { return [] }
            return [Strike(at: 1, speed: (1 - y2) / (1 - x2))]
        case .back, .elastic, .spring, .anticipate, .settled:
            return []
        }
    }

    // MARK: The arithmetic

    static func power(_ p: Power, _ d: Direction, _ v: Double) -> Double {
        switch p {
        case .expo:
            switch d {
            case .in: return v == 0 ? 0 : pow(2, 10 * v - 10)
            case .out: return v == 1 ? 1 : 1 - pow(2, -10 * v)
            case .inOut:
                if v == 0 { return 0 }
                if v == 1 { return 1 }
                return v < 0.5 ? pow(2, 20 * v - 10) / 2 : (2 - pow(2, -20 * v + 10)) / 2
            }
        default:
            let k: Double = p == .quad ? 2 : p == .cubic ? 3 : 4
            switch d {
            case .in: return pow(v, k)
            case .out: return 1 - pow(1 - v, k)
            case .inOut: return v < 0.5 ? pow(2, k - 1) * pow(v, k) : 1 - pow(-2 * v + 2, k) / 2
            }
        }
    }

    static func outBounce(_ v: Double) -> Double {
        let n = 7.5625, d = 2.75
        if v < 1 / d { return n * v * v }
        if v < 2 / d { let w = v - 1.5 / d; return n * w * w + 0.75 }
        if v < 2.5 / d { let w = v - 2.25 / d; return n * w * w + 0.9375 }
        let w = v - 2.625 / d
        return n * w * w + 0.984375
    }

    static func outElastic(_ v: Double) -> Double {
        if v == 0 { return 0 }
        if v == 1 { return 1 }
        return pow(2, -10 * v) * sin((v * 10 - 0.75) * (2 * .pi / 3)) + 1
    }

    /// The damped oscillation `x(u)`, divided by `x(1)` so it ends exactly at 1. Its decay `λ = ln(1000)` leaves a
    /// thousandth of the travel at the end, and its frequency puts the first overshoot at `bounce`.
    static func spring(_ v: Double, bounce b: Double) -> Double {
        if v <= 0 { return 0 }
        if v >= 1 { return 1 }
        let lambda = log(1000.0)
        func x(_ u: Double) -> Double {
            if b <= 0 { return 1 - exp(-lambda * u) * (1 + lambda * u) }
            let omega = lambda * .pi / log(1 / b)
            return 1 - exp(-lambda * u) * (cos(omega * u) + lambda / omega * sin(omega * u))
        }
        return x(v) / x(1)
    }

    /// Back to `-share` over the wind, eased in and out so it stops at its deepest, then from there to 1 by
    /// `out-cubic`, or `back` for the curve that passes its mark. The wind takes `windTime` of the time at the named
    /// share and less in step with a smaller one, so the curve runs on unbroken to the plain ease at 0.
    static func anticipate(_ v: Double, share s: Double, back: Bool) -> Double {
        let ease: (Double) -> Double = back ? { outBack($0) } : { outCubic($0) }
        let f = windTime * min(1, s / wind)
        if f <= 0 { return ease(v) }
        if v <= 0 { return 0 }
        if v >= 1 { return 1 }
        if v < f { return -s * (1 - cos(.pi * v / f)) / 2 }
        return -s + (1 + s) * ease((v - f) / (1 - f))
    }

    /// `anticipate`'s wind before `base`: back to `-share` over the wind, then from there to the end on `base`,
    /// and `base` itself at a share of 0.
    static func wound(_ v: Double, share s: Double, base: Curve) -> Double {
        let f = windTime * min(1, s / wind)
        if f <= 0 { return base.value(v) }
        if v <= 0 { return 0 }
        if v < f { return -s * (1 - cos(.pi * v / f)) / 2 }
        return -s + (1 + s) * base.value((v - f) / (1 - f))
    }

    /// `base` run in the first of the time, then a pass beyond the mark and back laid over its end: the settle takes
    /// `Settle.time` of the act's time at a pass of `Settle.fullPass` and less in step with a smaller one, so the
    /// curve runs on unbroken to `base` at 0. The pass begins `Settle.lead` of the settle's time before the base has
    /// landed, so the thing arrives still moving, is furthest past where `swing` first peaks, and its swing falls off
    /// as the square of the time left.
    static func settled(_ v: Double, base: Curve, pass: Double, swings: Double) -> Double {
        let tail = Settle.time * min(1, abs(pass) / Settle.fullPass)
        if tail <= 0 { return base.value(v) }
        if v <= 0 { return base.value(0) }
        if v >= 1 { return 1 }
        let landed = 1 - tail
        let e = base.value(min(1, v / landed))
        let start = landed - tail * Settle.lead
        guard v > start else { return e }
        return e + pass * Settle.swing((v - start) / (1 - start), swings: swings) / Settle.peak(swings: swings)
    }

    /// A CSS cubic bezier: find the t whose x is `v`, by Newton's method and then bisection, and give its y.
    static func bezier(_ v: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        if v <= 0 { return 0 }
        if v >= 1 { return 1 }
        // B(t) = 3(1-t)²t·p1 + 3(1-t)t²·p2 + t³, written as a cubic in t.
        func coeffs(_ p1: Double, _ p2: Double) -> (Double, Double, Double) {
            let c = 3 * p1, b = 3 * (p2 - p1) - c
            return (1 - c - b, b, c)
        }
        let (ax, bx, cx) = coeffs(x1, x2), (ay, by, cy) = coeffs(y1, y2)
        func sx(_ t: Double) -> Double { ((ax * t + bx) * t + cx) * t }
        func dx(_ t: Double) -> Double { (3 * ax * t + 2 * bx) * t + cx }
        let epsilon = 1e-7
        var t = v
        var solved = false
        for _ in 0..<8 {
            let err = sx(t) - v
            if abs(err) < epsilon { solved = true; break }
            let d = dx(t)
            if abs(d) < 1e-6 { break }
            t -= err / d
        }
        if !solved || t < 0 || t > 1 {
            var lo = 0.0, hi = 1.0
            t = v
            while hi - lo > epsilon {
                let x = sx(t)
                if abs(x - v) < epsilon { break }
                if x < v { lo = t } else { hi = t }
                t = (lo + hi) / 2
            }
        }
        return ((ay * t + by) * t + cy) * t
    }
}

private func fmt(_ d: Double) -> String { d == d.rounded() && abs(d) < 1e15 ? String(Int(d)) : String(d) }
