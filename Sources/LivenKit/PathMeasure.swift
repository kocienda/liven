import CoreGraphics

/// An outline measured along its length: each line and curve with its length, so a share of the whole can be cut
/// from its start. A curve is measured by sampling it and cut exactly where its length runs out, by splitting it, so
/// what is kept is the same curve and not a run of short lines. A closed subpath's closing line counts as part of it.
struct PathMeasure {
    enum Piece {
        case line(CGPoint, CGPoint)
        case quad(CGPoint, CGPoint, CGPoint)
        case cubic(CGPoint, CGPoint, CGPoint, CGPoint)
    }
    struct Subpath {
        var start: CGPoint
        var pieces: [Piece] = []
        /// Each piece's cumulative length at its sample points, `samples + 1` of them from 0.
        var tables: [[Double]] = []
        var closed = false
        var length: Double { tables.reduce(0) { $0 + ($1.last ?? 0) } }
    }

    static let samples = 32

    let subpaths: [Subpath]
    let length: Double

    init(_ path: CGPath) {
        var subs: [Subpath] = []
        var current = CGPoint.zero
        func add(_ p: Piece) {
            if subs.isEmpty { subs.append(Subpath(start: current)) }
            subs[subs.count - 1].pieces.append(p)
            subs[subs.count - 1].tables.append(PathMeasure.table(p))
        }
        path.applyWithBlock { e in
            let pts = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint:
                current = pts[0]
                subs.append(Subpath(start: current))
            case .addLineToPoint:
                add(.line(current, pts[0])); current = pts[0]
            case .addQuadCurveToPoint:
                add(.quad(current, pts[0], pts[1])); current = pts[1]
            case .addCurveToPoint:
                add(.cubic(current, pts[0], pts[1], pts[2])); current = pts[2]
            case .closeSubpath:
                if let s = subs.last {
                    if current != s.start { add(.line(current, s.start)) }
                    subs[subs.count - 1].closed = true
                    current = s.start
                    // A command after a close starts again where the closed subpath began.
                    subs.append(Subpath(start: current))
                }
            @unknown default:
                break
            }
        }
        subpaths = subs.filter { !$0.pieces.isEmpty }
        length = subpaths.reduce(0) { $0 + $1.length }
    }

    static func point(_ p: Piece, _ t: Double) -> CGPoint {
        let u = 1 - t
        switch p {
        case .line(let a, let b):
            return CGPoint(x: a.x * u + b.x * t, y: a.y * u + b.y * t)
        case .quad(let a, let c, let b):
            return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * b.x, y: u * u * a.y + 2 * u * t * c.y + t * t * b.y)
        case .cubic(let a, let c1, let c2, let b):
            let w0 = u * u * u, w1 = 3 * u * u * t, w2 = 3 * u * t * t, w3 = t * t * t
            return CGPoint(x: w0 * a.x + w1 * c1.x + w2 * c2.x + w3 * b.x, y: w0 * a.y + w1 * c1.y + w2 * c2.y + w3 * b.y)
        }
    }

    static func table(_ p: Piece) -> [Double] {
        if case .line(let a, let b) = p { return [0, hypot(b.x - a.x, b.y - a.y)] }
        var out = [0.0], last = point(p, 0), sum = 0.0
        for i in 1...samples {
            let q = point(p, Double(i) / Double(samples))
            sum += hypot(q.x - last.x, q.y - last.y)
            out.append(sum)
            last = q
        }
        return out
    }

    /// The parameter at which a piece has run `distance` of its length, read from its table.
    static func parameter(_ table: [Double], at distance: Double) -> Double {
        let n = table.count - 1
        guard let total = table.last, total > 0 else { return 0 }
        if distance >= total { return 1 }
        var i = 1
        while i < n, table[i] < distance { i += 1 }
        let a = table[i - 1], b = table[i]
        let f = b > a ? (distance - a) / (b - a) : 0
        return (Double(i - 1) + f) / Double(n)
    }

    /// The first part of a piece, from its start to `t`.
    static func head(_ p: Piece, _ t: Double) -> Piece {
        func mix(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
        switch p {
        case .line(let a, let b):
            return .line(a, mix(a, b))
        case .quad(let a, let c, let b):
            let ac = mix(a, c), cb = mix(c, b)
            return .quad(a, ac, mix(ac, cb))
        case .cubic(let a, let c1, let c2, let b):
            let p1 = mix(a, c1), p2 = mix(c1, c2), p3 = mix(c2, b)
            let q1 = mix(p1, p2), q2 = mix(p2, p3)
            return .cubic(a, p1, q1, mix(q1, q2))
        }
    }

    static func add(_ p: Piece, to path: CGMutablePath) {
        switch p {
        case .line(_, let b): path.addLine(to: b)
        case .quad(_, let c, let b): path.addQuadCurve(to: b, control: c)
        case .cubic(_, let c1, let c2, let b): path.addCurve(to: b, control1: c1, control2: c2)
        }
    }

    /// The direction a piece runs in at `t`, in radians from the x axis. Where its tangent vanishes, as at the end
    /// of a curve whose control sits on that end, the direction is the chord's across a short stretch about `t`.
    static func direction(_ p: Piece, _ t: Double) -> Double {
        let u = 1 - t
        var d: CGPoint
        switch p {
        case .line(let a, let b):
            d = CGPoint(x: b.x - a.x, y: b.y - a.y)
        case .quad(let a, let c, let b):
            d = CGPoint(x: 2 * u * (c.x - a.x) + 2 * t * (b.x - c.x), y: 2 * u * (c.y - a.y) + 2 * t * (b.y - c.y))
        case .cubic(let a, let c1, let c2, let b):
            d = CGPoint(x: 3 * u * u * (c1.x - a.x) + 6 * u * t * (c2.x - c1.x) + 3 * t * t * (b.x - c2.x),
                        y: 3 * u * u * (c1.y - a.y) + 6 * u * t * (c2.y - c1.y) + 3 * t * t * (b.y - c2.y))
        }
        if hypot(d.x, d.y) < 1e-9 {
            let q0 = point(p, max(t - 0.01, 0)), q1 = point(p, min(t + 0.01, 1))
            d = CGPoint(x: q1.x - q0.x, y: q1.y - q0.y)
        }
        return atan2(d.y, d.x)
    }

    /// Where the outline is once `distance` of its length has been run from its start, and the direction it runs
    /// in there, in radians. A distance outside the outline's length is held at its start or its end; a jump from
    /// one subpath to the next is not run, as a stroke does not draw it.
    func locate(_ distance: Double) -> (point: CGPoint, angle: Double) {
        let pieces = subpaths.flatMap { zip($0.pieces, $0.tables) }
        guard let last = pieces.last else { return (subpaths.first?.start ?? .zero, 0) }
        var left = min(max(distance, 0), length)
        for (p, table) in pieces {
            let l = table.last ?? 0
            if l > 0, left <= l {
                let t = PathMeasure.parameter(table, at: left)
                return (PathMeasure.point(p, t), PathMeasure.direction(p, t))
            }
            left -= l
        }
        return (PathMeasure.point(last.0, 1), PathMeasure.direction(last.0, 1))
    }

    /// The outline from its start to `share` of its length, through each subpath in turn; nil where nothing of it is
    /// kept. A closed subpath kept whole stays closed, so its corner at the start is joined as it was.
    func trimmed(to share: Double) -> CGPath? {
        var left = length * min(max(share, 0), 1)
        guard left > 0 else { return nil }
        let out = CGMutablePath()
        for s in subpaths {
            guard left > 0 else { break }
            out.move(to: s.start)
            if s.length <= left {
                for p in s.pieces { PathMeasure.add(p, to: out) }
                if s.closed { out.closeSubpath() }
                left -= s.length
                continue
            }
            for (p, table) in zip(s.pieces, s.tables) {
                let l = table.last ?? 0
                if l <= left {
                    PathMeasure.add(p, to: out)
                    left -= l
                } else {
                    PathMeasure.add(PathMeasure.head(p, PathMeasure.parameter(table, at: left)), to: out)
                    left = 0
                    break
                }
            }
        }
        return out
    }
}
