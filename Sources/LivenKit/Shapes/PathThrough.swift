import CoreGraphics
import Foundation

extension PathShape {
    /// A path written through points: `through`, 2 to 256 points in the path's box; `joins`, how the outline passes
    /// each, a corner, a smooth point or a round of a radius in box units; and `closed`, whether the last point joins
    /// the first. The outline's segments are fixed by the joins alone, so the points may change in every frame and a
    /// morph, a clip and a wobble see the same segments: each edge is one cubic, and each round one more.
    struct Through {
        enum Join: Equatable {
            case corner
            case smooth
            /// A round of this radius, in the box's units.
            case round(Double)
        }

        let points: [CGPoint]
        let joins: [Join]
        let closed: Bool

        static let counts = 2...256

        init(points: [CGPoint], joins: [Join], closed: Bool) {
            self.points = points
            self.joins = joins
            self.closed = closed
        }

        /// Reads `through`, `joins` and `closed` from a path's table, refusing what List L01 refuses; `closed` is
        /// `closedUnlessWritten` where the table writes none.
        init(_ t: Table, closedUnlessWritten: Bool = true) throws {
            let wanted = "a list of 2 to 256 points `[x, y]` in the path's box"
            guard let list = t.values["through"] as? [Any] else { throw LivenError("\(t.here("through")) is \(wanted)") }
            var points: [CGPoint] = []
            for v in list {
                guard let p = v as? [Any], p.count == 2, let x = Table.double(p[0]), let y = Table.double(p[1]) else {
                    throw LivenError("\(t.here("through")) is \(wanted)")
                }
                points.append(CGPoint(x: x, y: y))
            }
            guard Self.counts.contains(points.count) else {
                throw LivenError("\(t.here("through")) is \(wanted), not \(points.count) point\(points.count == 1 ? "" : "s")")
            }
            func join(_ v: Any) throws -> Join {
                if let word = v as? String {
                    switch word {
                    case "corner": return .corner
                    case "smooth": return .smooth
                    default: break
                    }
                } else if !(v is Bool), let r = Table.double(v), r >= 0 {
                    return .round(r)
                }
                throw LivenError("\(t.here("joins")) is \"corner\", \"smooth\" or a radius from 0 up, or a list of one for each point")
            }
            let joins: [Join]
            switch t.values["joins"] {
            case nil: joins = Array(repeating: .corner, count: points.count)
            case let many as [Any]:
                guard many.count == points.count else {
                    throw LivenError("\(t.here("joins")) is one join for each of the \(points.count) points, not \(many.count)")
                }
                joins = try many.map(join)
            case let one?: joins = Array(repeating: try join(one), count: points.count)
            }
            self.init(points: points, joins: joins, closed: try t.bool("closed", or: closedUnlessWritten))
        }

        /// The joins as the outline takes them: an open path's first and last points take no round.
        func join(_ i: Int) -> Join {
            if !closed, i == 0 || i == points.count - 1, case .round = joins[i] { return .corner }
            return joins[i]
        }

        /// The outline through `points`, one for each written point, joined as written: one subpath of `n` cubic edges
        /// (`n − 1` when open) and one cubic more for each round, whatever the points are.
        func data(_ points: [CGPoint]) -> PathData {
            let n = points.count
            guard n >= 2 else { return PathData(subpaths: []) }
            func at(_ i: Int) -> CGPoint { points[((i % n) + n) % n] }
            /// The neighbor before and after point `i`; an open path's end uses itself for the one it lacks.
            func before(_ i: Int) -> CGPoint { !closed && i == 0 ? points[0] : at(i - 1) }
            func after(_ i: Int) -> CGPoint { !closed && i == n - 1 ? points[n - 1] : at(i + 1) }
            // Each round's tangent points on its two edges and the arc between them.
            var rounds: [Int: (into: CGPoint, out: CGPoint, c1: CGPoint, c2: CGPoint)] = [:]
            for i in 0..<n {
                guard case .round(let r) = join(i) else { continue }
                rounds[i] = Through.round(before(i), at(i), after(i), radius: r)
            }
            /// Where the edge from point `i` starts, and where the edge into point `i` ends.
            func start(_ i: Int) -> CGPoint { rounds[i]?.out ?? at(i) }
            func end(_ i: Int) -> CGPoint { rounds[i]?.into ?? at(i) }
            func edge(_ i: Int) -> PathData.Segment {
                let j = i + 1
                let s = start(i), e = end(j)
                let c1: CGPoint, c2: CGPoint
                if join(i) == .smooth {
                    c1 = at(i) + (after(i) - before(i)) / 6
                } else {
                    c1 = s + (e - s) / 3
                }
                if join(j % n) == .smooth {
                    c2 = at(j) - (after(j % n) - before(j % n)) / 6
                } else {
                    c2 = e + (s - e) / 3
                }
                return .cubic(c1, c2, e)
            }
            var segments: [PathData.Segment] = []
            let edges = closed ? n : n - 1
            for i in 0..<edges {
                segments.append(edge(i))
                if let r = rounds[(i + 1) % n], closed || i + 1 < n - 1 {
                    segments.append(.cubic(r.c1, r.c2, r.out))
                }
            }
            return PathData(subpaths: [PathData.Subpath(start: start(0), segments: segments, closed: closed)])
        }

        /// A round of radius `r` at `p` between the edge from `a` and the edge to `b`: the tangent points, `r /
        /// tan(θ/2)` along each edge from `p` and held to half of each, and the cubic's controls that arc between them.
        /// A round of 0, across a straight line or on an edge of no length is a cubic of no length at `p`.
        static func round(_ a: CGPoint, _ p: CGPoint, _ b: CGPoint, radius r: Double) -> (into: CGPoint, out: CGPoint, c1: CGPoint, c2: CGPoint) {
            let none = (into: p, out: p, c1: p, c2: p)
            let ua = a - p, ub = b - p
            let la = ua.length, lb = ub.length
            guard r > 0, la > 0, lb > 0 else { return none }
            let da = ua / la, db = ub / lb
            let cosine = max(-1, min(1, Double(da.x * db.x + da.y * db.y)))
            let theta = acos(cosine)
            // A straight line has no corner to round, and a turn right back has no arc that fits.
            guard theta > 1e-9, theta < .pi - 1e-9 else { return none }
            let half = theta / 2
            let reach = min(r / tan(half), la / 2, lb / 2)
            let into = p + da * reach, out = p + db * reach
            // The radius the held reach gives, and the arc's turn, the corner's outside angle.
            let radius = reach * tan(half)
            let k = 4.0 / 3.0 * tan((.pi - theta) / 4) * radius
            return (into, out, into - da * k, out - db * k)
        }
    }
}

private extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: CGPoint, k: Double) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }
    static func / (a: CGPoint, k: Double) -> CGPoint { CGPoint(x: a.x / k, y: a.y / k) }
    var length: Double { hypot(Double(x), Double(y)) }
}
