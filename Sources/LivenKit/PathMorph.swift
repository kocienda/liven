import CoreGraphics

/// One outline becoming another, as a `move` on a `path` that gives `d` draws it: both made of cubics alone, their
/// subpaths paired in order, a subpath with fewer segments given more by splitting its longest until the two have
/// as many, and then each point blended with its partner.
extension PathData {
    /// Why two outlines cannot be paired: their subpaths differ in number, or one of a pair is closed and the other
    /// open. Subpaths are counted from 1.
    enum Mismatch: Error, Equatable {
        case subpaths(from: Int, to: Int)
        case closed(subpath: Int, from: Bool)
    }

    /// The same outline with every segment a cubic: a line's controls a third and two thirds along it, a quad's
    /// raised to the cubic that draws it. A closed subpath whose last point is not its start gains the closing line
    /// as a segment, so it blends as the other points do.
    func cubics() -> PathData {
        PathData(subpaths: subpaths.map { s in
            var out = Subpath(start: s.start, closed: s.closed)
            var from = s.start
            func third(_ a: CGPoint, _ b: CGPoint, _ k: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k) }
            func line(to p: CGPoint) -> Segment { .cubic(third(from, p, 1 / 3), third(from, p, 2 / 3), p) }
            for seg in s.segments {
                switch seg {
                case .line(let p): out.segments.append(line(to: p))
                case .quad(let c, let p): out.segments.append(.cubic(third(from, c, 2 / 3), third(p, c, 2 / 3), p))
                case .cubic: out.segments.append(seg)
                }
                from = seg.end
            }
            if s.closed, from != s.start { out.segments.append(line(to: s.start)) }
            return out
        })
    }

    /// A cubic subpath with `count` segments, its longest split in half, one at a time, until it has them. The
    /// outline it draws does not change. A subpath with none is given segments that stay at its start.
    static func split(_ s: Subpath, to count: Int) -> Subpath {
        var s = s
        if s.segments.isEmpty {
            s.segments = Array(repeating: .cubic(s.start, s.start, s.start), count: count)
            return s
        }
        func mix(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        while s.segments.count < count {
            // Each segment's length, near enough, as its control polygon's.
            var longest = 0, most = -1.0, from = s.start
            for (i, seg) in s.segments.enumerated() {
                guard case .cubic(let c1, let c2, let p) = seg else { continue }
                let l = hypot(c1.x - from.x, c1.y - from.y) + hypot(c2.x - c1.x, c2.y - c1.y) + hypot(p.x - c2.x, p.y - c2.y)
                if l > most { most = l; longest = i }
                from = p
            }
            let start = longest == 0 ? s.start : s.segments[longest - 1].end
            guard case .cubic(let c1, let c2, let p) = s.segments[longest] else { break }
            let p1 = mix(start, c1), p2 = mix(c1, c2), p3 = mix(c2, p)
            let q1 = mix(p1, p2), q2 = mix(p2, p3), m = mix(q1, q2)
            s.segments.replaceSubrange(longest...longest, with: [.cubic(p1, q1, m), .cubic(q2, p3, p)])
        }
        return s
    }

    /// The two outlines as cubics with their subpaths paired and each pair of equal length, ready to blend.
    static func paired(_ a: PathData, _ b: PathData) throws -> (PathData, PathData) {
        guard a.subpaths.count == b.subpaths.count else { throw Mismatch.subpaths(from: a.subpaths.count, to: b.subpaths.count) }
        var x = a.cubics(), y = b.cubics()
        for i in x.subpaths.indices {
            guard x.subpaths[i].closed == y.subpaths[i].closed else { throw Mismatch.closed(subpath: i + 1, from: x.subpaths[i].closed) }
            let n = max(x.subpaths[i].segments.count, y.subpaths[i].segments.count)
            x.subpaths[i] = split(x.subpaths[i], to: n)
            y.subpaths[i] = split(y.subpaths[i], to: n)
        }
        return (x, y)
    }

    /// The outline `u` of the way from `a` to `b`, two outlines `paired` has made alike. `u` past 0 or 1, as a
    /// spring gives, carries on past them.
    static func blend(_ a: PathData, _ b: PathData, _ u: Double) -> PathData {
        func mix(_ p: CGPoint, _ q: CGPoint) -> CGPoint { CGPoint(x: p.x + (q.x - p.x) * u, y: p.y + (q.y - p.y) * u) }
        return PathData(subpaths: zip(a.subpaths, b.subpaths).map { s, t in
            Subpath(start: mix(s.start, t.start), segments: zip(s.segments, t.segments).map { g, h in
                guard case .cubic(let a1, let a2, let ap) = g, case .cubic(let b1, let b2, let bp) = h else { return g }
                return .cubic(mix(a1, b1), mix(a2, b2), mix(ap, bp))
            }, closed: s.closed)
        })
    }
}
