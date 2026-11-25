import CoreGraphics

/// An outline's corners rounded: each corner where two straight segments meet is replaced by a circular arc tangent
/// to both, as `rect` rounds its corners. A join where either side is a curve is left as written, since the author
/// drew that join; an open subpath's two ends are not corners, and a closed subpath's closing corner is one. A curve
/// whose control points lie on the chord between its ends is straight, and is read as the line it draws: a morph
/// makes every segment a cubic, so a blended square's sides are such curves, and its corners are still corners.
///
/// The arc at a corner reaches back along each of its two segments by `radius / tan(angle / 2)`, and that reach is
/// held to half the shorter segment, so two neighboring corners never overlap; where it is held, the corner's radius
/// is the one that reach gives. At a right angle the reach is the radius itself, which is `rect`'s hold to half its
/// box. A radius of 0 gives the outline back unchanged.
enum Corners {
    /// The `radius` a `polygon`, a `star` or a `path` rounds its straight corners by, in pixels: 0, sharp, where none.
    static func radius(_ t: Table) throws -> Double {
        let r = try t.number("radius", or: 0)
        guard r >= 0, r.isFinite else {
            throw LivenError("\(t.here("radius")) is how far each corner is rounded, in pixels, 0 or more" + t.note("radius"))
        }
        return r
    }

    /// The segments of one subpath, every point absolute; a closed subpath's closing line made explicit.
    private struct Subpath {
        var start: CGPoint
        var segments: [PathData.Segment] = []
        var closed = false
    }

    /// The rounding at one corner: where the arc leaves the segment before it, and the arc's cubics after that.
    private struct Round {
        let enter: CGPoint
        let arc: [PathData.Segment]
        var leave: CGPoint { arc.last?.end ?? enter }
    }

    /// `path` with every corner between two straight segments rounded by `radius`, in the outline's own units.
    static func rounded(_ path: CGPath, radius: Double) -> CGPath {
        guard radius > 0, radius.isFinite else { return path }
        let out = CGMutablePath()
        for sub in subpaths(path) { add(sub, radius: radius, to: out) }
        return out
    }

    private static func subpaths(_ path: CGPath) -> [Subpath] {
        var subs: [Subpath] = []
        var current = CGPoint.zero
        func add(_ s: PathData.Segment) {
            if subs.isEmpty || subs[subs.count - 1].closed { subs.append(Subpath(start: current)) }
            subs[subs.count - 1].segments.append(s)
            current = s.end
        }
        path.applyWithBlock { e in
            let pts = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint:
                current = pts[0]
                subs.append(Subpath(start: current))
            case .addLineToPoint: add(.line(pts[0]))
            case .addQuadCurveToPoint:
                add(straight(current, [pts[0]], pts[1]) ? .line(pts[1]) : .quad(pts[0], pts[1]))
            case .addCurveToPoint:
                add(straight(current, [pts[0], pts[1]], pts[2]) ? .line(pts[2]) : .cubic(pts[0], pts[1], pts[2]))
            case .closeSubpath:
                guard !subs.isEmpty, !subs[subs.count - 1].closed else { break }
                let start = subs[subs.count - 1].start
                if current != start { add(.line(start)) }
                subs[subs.count - 1].closed = true
                current = start
            @unknown default: break
            }
        }
        return subs
    }

    /// Whether the curve from `a` to `b` by `controls` is straight: each control point on the chord between its ends,
    /// within a millionth of its length.
    private static func straight(_ a: CGPoint, _ controls: [CGPoint], _ b: CGPoint) -> Bool {
        let dx = b.x - a.x, dy = b.y - a.y, length = hypot(dx, dy)
        guard length > 1e-9 else { return false }
        let tolerance = 1e-6 * max(1, length)
        return controls.allSatisfy { c in
            let along = ((c.x - a.x) * dx + (c.y - a.y) * dy) / length
            let off = abs((c.x - a.x) * dy - (c.y - a.y) * dx) / length
            return off <= tolerance && along >= -tolerance && along <= length + tolerance
        }
    }

    private static func add(_ sub: Subpath, radius: Double, to out: CGMutablePath) {
        let n = sub.segments.count
        // A subpath with no segments, or a closed one of a single segment, has no corner to round.
        guard n > 0 else { out.move(to: sub.start); return }
        func from(_ i: Int) -> CGPoint { i == 0 ? sub.start : sub.segments[i - 1].end }
        // The corner at the end of segment `i`, between it and the segment after it.
        func corner(_ i: Int) -> Round? {
            let next = i + 1 < n ? i + 1 : (sub.closed ? 0 : nil)
            guard let j = next, j != i,
                  case .line(let v) = sub.segments[i], case .line(let b) = sub.segments[j] else { return nil }
            return round(from(i), v, b, radius: radius)
        }
        let rounds = (0..<n).map(corner)
        // A closed subpath whose closing corner is rounded starts where that corner's arc ends.
        let begin = sub.closed ? (rounds[n - 1]?.leave ?? sub.start) : sub.start
        out.move(to: begin)
        for (i, s) in sub.segments.enumerated() {
            if let r = rounds[i] {
                out.addLine(to: r.enter)
                for a in r.arc { append(a, to: out) }
            } else {
                append(s, to: out)
            }
        }
        if sub.closed { out.closeSubpath() }
    }

    private static func append(_ s: PathData.Segment, to out: CGMutablePath) {
        switch s {
        case .line(let p): out.addLine(to: p)
        case .quad(let c, let p): out.addQuadCurve(to: p, control: c)
        case .cubic(let c1, let c2, let p): out.addCurve(to: p, control1: c1, control2: c2)
        }
    }

    /// The rounding of the corner at `v` between the line from `a` and the line to `b`, or nil where there is none
    /// to make: a segment of no length, or two lines running straight on or straight back.
    private static func round(_ a: CGPoint, _ v: CGPoint, _ b: CGPoint, radius: Double) -> Round? {
        let l1 = hypot(a.x - v.x, a.y - v.y), l2 = hypot(b.x - v.x, b.y - v.y)
        guard l1 > 1e-9, l2 > 1e-9 else { return nil }
        // Unit vectors from the corner back along each segment.
        let u1 = CGPoint(x: (a.x - v.x) / l1, y: (a.y - v.y) / l1)
        let u2 = CGPoint(x: (b.x - v.x) / l2, y: (b.y - v.y) / l2)
        let cosine = max(-1, min(1, u1.x * u2.x + u1.y * u2.y))
        let angle = acos(cosine)  // the corner's inner angle
        guard angle > 1e-6, angle < .pi - 1e-6 else { return nil }
        let half = tan(angle / 2)
        let reach = min(radius / half, min(l1, l2) / 2)
        guard reach > 1e-9 else { return nil }
        let r = reach * half
        let enter = CGPoint(x: v.x + u1.x * reach, y: v.y + u1.y * reach)
        let leave = CGPoint(x: v.x + u2.x * reach, y: v.y + u2.y * reach)
        // The center lies along the bisector, `r / sin(angle / 2)` from the corner.
        let bx = u1.x + u2.x, by = u1.y + u2.y, bl = hypot(bx, by)
        let d = r / sin(angle / 2)
        let center = CGPoint(x: v.x + bx / bl * d, y: v.y + by / bl * d)
        let a0 = atan2(enter.y - center.y, enter.x - center.x)
        var sweep = atan2(leave.y - center.y, leave.x - center.x) - a0
        if sweep > .pi { sweep -= 2 * .pi }
        if sweep < -.pi { sweep += 2 * .pi }
        // The arc in cubics of at most a quarter turn each, the last ending exactly at `leave`; a right angle's
        // quarter turn, a hair over by rounding, is still one.
        let pieces = max(1, Int((abs(sweep) / (.pi / 2) - 1e-9).rounded(.up)))
        let step = sweep / Double(pieces), k = 4.0 / 3.0 * tan(step / 4) * r
        var arc: [PathData.Segment] = []
        for p in 0..<pieces {
            let t0 = a0 + step * Double(p), t1 = t0 + step
            let p0 = CGPoint(x: center.x + r * cos(t0), y: center.y + r * sin(t0))
            let p1 = p == pieces - 1 ? leave : CGPoint(x: center.x + r * cos(t1), y: center.y + r * sin(t1))
            let c1 = CGPoint(x: p0.x - k * sin(t0), y: p0.y + k * cos(t0))
            let c2 = CGPoint(x: p1.x + k * sin(t1), y: p1.y - k * cos(t1))
            arc.append(.cubic(c1, c2, p1))
        }
        return Round(enter: enter, arc: arc)
    }
}
