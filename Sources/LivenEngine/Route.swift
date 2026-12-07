import simd

/// A route: a path through points in depth, its inner corners rounded into arcs, read by the distance along it. A
/// figure is carried along it by one number, and its heading is read off it.
///
/// Each inner corner is replaced by a circular arc tangent to both stretches that meet there, as `Corners` rounds a
/// flat outline: the arc reaches back along each stretch by `radius * tan(turn / 2)`, held to half the shorter of the
/// two, and where it is held its radius is the one that reach gives. A corner where the way does not change, or turns
/// straight back, is left sharp.
public struct Route: Equatable, Sendable {
    /// One piece of the route: a straight stretch, or an arc that turns its way by `angle` radians.
    public enum Piece: Equatable, Sendable {
        case line(from: Point3, to: Point3)
        /// An arc from `start`, setting off along `way`, bending toward `side` about a center `radius` off.
        case arc(start: Point3, way: Direction3, side: Direction3, radius: Double, angle: Double)

        public var length: Double {
            switch self {
            case let .line(a, b): return a.distance(to: b)
            case let .arc(_, _, _, r, angle): return r * angle
            }
        }

        func point(at s: Double) -> Point3 {
            switch self {
            case let .line(a, b):
                let n = length
                return n > 0 ? a.mixed(with: b, by: s / n) : a
            case let .arc(start, way, side, r, _):
                let u = s / r
                return start + way * (r * sin(u)) + side * (r * (1 - cos(u)))
            }
        }

        func direction(at s: Double) -> Direction3 {
            switch self {
            case let .line(a, b): return (b - a).unit ?? .zero
            case let .arc(_, way, side, r, _):
                let u = s / r
                return way * cos(u) + side * sin(u)
            }
        }
    }

    public let pieces: [Piece]
    /// The whole length along the route.
    public let length: Double

    /// The route through `points` with its inner corners rounded by `radius`; nil for fewer than two distinct points.
    /// A point the same as the one before it is passed over.
    public init?(through points: [Point3], radius: Double = 0) {
        var ps: [Point3] = []
        for p in points where ps.last.map({ $0.distance(to: p) > 1e-12 }) ?? true { ps.append(p) }
        guard ps.count >= 2 else { return nil }
        let r = radius.isFinite ? max(radius, 0) : 0

        // What each inner corner gives back along its two stretches, and its arc.
        var reaches = [Double](repeating: 0, count: ps.count)
        var arcs = [Piece?](repeating: nil, count: ps.count)
        if r > 0 {
            for i in 1..<(ps.count - 1) {
                guard let d1 = (ps[i] - ps[i - 1]).unit, let d2 = (ps[i + 1] - ps[i]).unit else { continue }
                let turn = d1.angle(to: d2)
                guard turn > 1e-9, turn < .pi - 1e-9, let side = (d2 - d1 * d2.dot(d1)).unit else { continue }
                let shorter = min(ps[i].distance(to: ps[i - 1]), ps[i + 1].distance(to: ps[i]))
                let reach = min(r * tan(turn / 2), shorter / 2)
                reaches[i] = reach
                arcs[i] = .arc(start: ps[i] - d1 * reach, way: d1, side: side, radius: reach / tan(turn / 2), angle: turn)
            }
        }

        var pieces: [Piece] = []
        var at = ps[0]
        for i in 1..<ps.count {
            let d = (ps[i] - ps[i - 1]).unit ?? .zero
            let end = ps[i] - d * reaches[i]
            if at.distance(to: end) > 1e-12 { pieces.append(.line(from: at, to: end)) }
            if let arc = arcs[i] {
                pieces.append(arc)
                guard let d2 = (ps[i + 1] - ps[i]).unit else { continue }
                at = ps[i] + d2 * reaches[i]
            } else {
                at = ps[i]
            }
        }
        self.pieces = pieces
        length = pieces.reduce(0) { $0 + $1.length }
    }

    /// The piece that holds the distance `d`, held to the route, and the distance into it.
    private func locate(_ d: Double) -> (Piece, Double) {
        var s = min(max(d.isFinite ? d : 0, 0), length)
        for piece in pieces.dropLast() {
            let n = piece.length
            if s <= n { return (piece, s) }
            s -= n
        }
        let last = pieces[pieces.count - 1]
        return (last, min(s, last.length))
    }

    /// The place `d` along the route; its first point before 0 and its last past its length.
    public func point(at d: Double) -> Point3 {
        let (piece, s) = locate(d)
        return piece.point(at: s)
    }

    /// The way the route goes at `d`, length 1, held to the route as `point(at:)` is.
    public func direction(at d: Double) -> Direction3 {
        let (piece, s) = locate(d)
        return piece.direction(at: s).unit ?? .zero
    }
}
