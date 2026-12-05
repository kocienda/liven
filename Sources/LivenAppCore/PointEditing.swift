// What a gesture on a path's points writes. A selected `path` written with `d` is taken into point editing, where
// its anchors and the handles that pull its curves are drawn and picked by the same engine geometry `--guides` draws
// (`Scene.pathPlace`). Each gesture is said in the frame and changes the points in the path's own box, and every one
// is one edit of `d`, rewritten whole as absolute `M`, `L`, `C` and `Z` with its numbers to two places: the first edit
// of a hand-written `d` changes how it is spelled, not what it draws. A quadratic is written as the cubic that draws
// it, so its one control is shown as two handles, one on each end.
//
// A path whose `d` is a cast member's `$` param, comes from a template, or that is built by `op` is not edited here, and
// nor is one at the end of a move that changes its `d`; the reason is said.

import CoreGraphics
import Foundation
import LivenKit

public enum PointEditing {
    /// A point of a path: its subpath, and its place in the subpath's points as they are listed, a closed subpath's
    /// first point once.
    public struct Ref: Hashable, Comparable {
        public let sub: Int
        public let index: Int
        public init(_ sub: Int, _ index: Int) {
            self.sub = sub
            self.index = index
        }
        public static func < (a: Ref, b: Ref) -> Bool { (a.sub, a.index) < (b.sub, b.index) }
    }

    /// What a press can take hold of: an anchor, or the handle on either side of it.
    public enum Grip: Hashable {
        case anchor(Ref), incoming(Ref), outgoing(Ref)

        public var ref: Ref {
            switch self {
            case .anchor(let r), .incoming(let r), .outgoing(let r): return r
            }
        }
    }

    /// A path's points in its own box: each anchor with the controls into and out of it. A segment with no control
    /// on either end is a line; any other is a cubic, a missing control standing at its anchor.
    public struct Outline: Equatable {
        public struct Sub: Equatable {
            public var points: [Guides.Point]
            public var closed: Bool
            public init(points: [Guides.Point], closed: Bool) {
                self.points = points
                self.closed = closed
            }
        }

        public var subs: [Sub]

        public init(subs: [Sub]) { self.subs = subs }

        /// The points of path data. A quadratic becomes the cubic that draws it, and a closed subpath whose last
        /// point comes back to its first lists that point once, with the last segment's control into it.
        public init(_ data: PathData) {
            subs = data.subpaths.map { sub in
                var out = [Guides.Point(anchor: sub.start)]
                for s in sub.segments {
                    let from = out[out.count - 1].anchor
                    switch s {
                    case .line(let p):
                        out.append(Guides.Point(anchor: p))
                    case .quad(let c, let p):
                        out[out.count - 1].outgoing = lerp(from, c, 2.0 / 3)
                        out.append(Guides.Point(anchor: p, incoming: lerp(p, c, 2.0 / 3)))
                    case .cubic(let c1, let c2, let p):
                        out[out.count - 1].outgoing = c1
                        out.append(Guides.Point(anchor: p, incoming: c2))
                    }
                }
                if sub.closed, out.count > 1, distance(out[out.count - 1].anchor, out[0].anchor) < 1e-6 {
                    out[0].incoming = out[out.count - 1].incoming
                    out.removeLast()
                }
                return Sub(points: out, closed: sub.closed)
            }
        }

        /// The outline as path data: a closed subpath comes back to its first point by a curve where either end of
        /// that last segment has a control, and by `Z` alone where it is a line.
        public var data: PathData {
            PathData(subpaths: subs.compactMap { sub in
                guard let first = sub.points.first else { return nil }
                var out = PathData.Subpath(start: first.anchor, closed: sub.closed)
                for (a, b) in zip(sub.points, sub.points.dropFirst()) { out.segments.append(Outline.segment(a, b)) }
                if sub.closed, sub.points.count > 1, let last = sub.points.last, last.outgoing != nil || first.incoming != nil {
                    out.segments.append(Outline.segment(last, first))
                }
                return out
            })
        }

        static func segment(_ a: Guides.Point, _ b: Guides.Point) -> PathData.Segment {
            a.outgoing == nil && b.incoming == nil ? .line(b.anchor) : .cubic(a.outgoing ?? a.anchor, b.incoming ?? b.anchor, b.anchor)
        }

        /// `d` as an edit writes it: absolute `M`, `L`, `C` and `Z`, every number to two places.
        public var d: String {
            var words: [String] = []
            func pt(_ p: CGPoint) -> String { "\(PointEditing.written(p.x)) \(PointEditing.written(p.y))" }
            for sub in data.subpaths {
                words.append("M \(pt(sub.start))")
                for s in sub.segments {
                    switch s {
                    case .line(let p): words.append("L \(pt(p))")
                    case .quad(let c, let p): words.append("Q \(pt(c)) \(pt(p))")
                    case .cubic(let c1, let c2, let p): words.append("C \(pt(c1)) \(pt(c2)) \(pt(p))")
                    }
                }
                if sub.closed { words.append("Z") }
            }
            return words.joined(separator: " ")
        }

        subscript(_ r: Ref) -> Guides.Point {
            get { subs[r.sub].points[r.index] }
            set { subs[r.sub].points[r.index] = newValue }
        }

        /// Every point, by its ref.
        public var refs: [Ref] { subs.indices.flatMap { s in subs[s].points.indices.map { Ref(s, $0) } } }

        /// The points before and after one along its subpath, round the end of a closed one.
        func neighbors(_ r: Ref) -> (before: Guides.Point?, after: Guides.Point?) {
            let sub = subs[r.sub], n = sub.points.count
            let before = r.index > 0 ? sub.points[r.index - 1] : sub.closed && n > 1 ? sub.points[n - 1] : nil
            let after = r.index < n - 1 ? sub.points[r.index + 1] : sub.closed && n > 1 ? sub.points[0] : nil
            return (before, after)
        }
    }

    /// A path in point editing: where the scene file writes it, its points in its box, and the transform that lays the
    /// box in the frame as it stands now.
    public struct Target: Equatable {
        public let address: SceneFile.Address
        public var outline: Outline
        public let transform: CGAffineTransform

        public init(address: SceneFile.Address, outline: Outline, transform: CGAffineTransform) {
            self.address = address
            self.outline = outline
            self.transform = transform
        }

        /// The points as they stand in the frame, subpath by subpath, for the canvas to draw.
        public var framed: [[Guides.Point]] {
            outline.subs.map { sub in
                sub.points.map {
                    Guides.Point(anchor: $0.anchor.applying(transform), incoming: $0.incoming?.applying(transform),
                                 outgoing: $0.outgoing?.applying(transform))
                }
            }
        }

        func own(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y).applying(transform.inverted()) }

        /// A step in the frame as the same step in the box.
        func ownStep(_ dx: Double, _ dy: Double) -> CGPoint {
            let inverse = transform.inverted()
            let a = CGPoint.zero.applying(inverse), b = CGPoint(x: dx, y: dy).applying(inverse)
            return CGPoint(x: b.x - a.x, y: b.y - a.y)
        }

        /// Where a grip is in the frame.
        public func point(of grip: Grip) -> CGPoint? {
            let p = outline[grip.ref]
            switch grip {
            case .anchor: return p.anchor.applying(transform)
            case .incoming: return p.incoming?.applying(transform)
            case .outgoing: return p.outgoing?.applying(transform)
            }
        }

        /// The grip within `radius` of a point of the frame: an anchor before a handle, so a handle that stands on
        /// its anchor leaves the anchor to be taken; the nearest of each.
        public func hit(x: Double, y: Double, radius: Double) -> Grip? {
            let at = CGPoint(x: x, y: y)
            func nearest(_ grips: [Grip]) -> Grip? {
                grips.compactMap { g in point(of: g).map { (g, distance($0, at)) } }.filter { $0.1 <= radius }.min { $0.1 < $1.1 }?.0
            }
            let refs = outline.refs
            return nearest(refs.map { .anchor($0) }) ?? nearest(refs.flatMap { [.incoming($0), .outgoing($0)] })
        }

        /// The anchors inside a rectangle of the frame, as a drag across empty canvas takes them.
        public func refs(in rect: CGRect) -> Set<Ref> {
            Set(outline.refs.filter { rect.contains(outline[$0].anchor.applying(transform)) })
        }

        /// The place on a segment within `radius` of a point of the frame: the subpath, the point the segment leaves
        /// (a closed subpath's last segment leaving its last point), and how far along it, from 0 to 1.
        public func segment(x: Double, y: Double, radius: Double) -> (sub: Int, from: Int, t: Double)? {
            let at = CGPoint(x: x, y: y)
            var best: (sub: Int, from: Int, t: Double, d: Double)?
            for (s, sub) in outline.subs.enumerated() {
                let n = sub.points.count
                guard n > 1 else { continue }
                for k in 0..<(sub.closed ? n : n - 1) {
                    let curve = PointEditing.curve(sub.points[k], sub.points[(k + 1) % n])
                    let framed = curve.map { $0.applying(transform) }
                    var t = 0.0, d = Double.infinity
                    for i in 0...200 {
                        let u = Double(i) / 200, e = distance(PointEditing.at(u, framed), at)
                        if e < d { (t, d) = (u, e) }
                    }
                    if d <= radius, d < best?.d ?? .infinity { best = (s, k, t, d) }
                }
            }
            return best.map { ($0.sub, $0.from, $0.t) }
        }

        // MARK: the gestures, each the outline it makes

        /// The anchors moved by a step of the frame, each with its handles.
        public func moving(_ refs: Set<Ref>, dx: Double, dy: Double) -> Outline {
            let v = ownStep(dx, dy)
            var out = outline
            for r in refs {
                var p = out[r]
                p.anchor = shifted(p.anchor, v)
                p.incoming = p.incoming.map { shifted($0, v) }
                p.outgoing = p.outgoing.map { shifted($0, v) }
                out[r] = p
            }
            return out
        }

        /// A handle dragged to a point of the frame. A smooth point turns its other handle with it, keeping that
        /// handle's length, unless `breaking`, as Option does; the anchor's grip moves the anchor as `moving` does.
        public func pulling(_ grip: Grip, to x: Double, _ y: Double, breaking: Bool) -> Outline {
            guard let from = point(of: grip) else { return outline }
            if case .anchor(let r) = grip { return moving([r], dx: x - from.x, dy: y - from.y) }
            var out = outline
            var p = out[grip.ref]
            let q = own(x, y)
            let smooth = PointEditing.smooth(p)
            switch grip {
            case .incoming:
                if smooth, !breaking, let other = p.outgoing { p.outgoing = opposite(q, about: p.anchor, length: distance(other, p.anchor)) }
                p.incoming = q
            case .outgoing:
                if smooth, !breaking, let other = p.incoming { p.incoming = opposite(q, about: p.anchor, length: distance(other, p.anchor)) }
                p.outgoing = q
            case .anchor: break
            }
            out[grip.ref] = p
            return out
        }

        /// A point added on a segment, `t` of the way along it, splitting a curve so the outline is drawn as it was;
        /// and the new point's ref.
        public func adding(sub s: Int, from k: Int, t: Double) -> (Outline, Ref) {
            var out = outline
            var points = out.subs[s].points
            let n = points.count, j = (k + 1) % n
            let a = points[k], b = points[j]
            let at = k + 1
            if a.outgoing == nil && b.incoming == nil {
                points.insert(Guides.Point(anchor: lerp(a.anchor, b.anchor, t)), at: at)
            } else {
                let p0 = a.anchor, c1 = a.outgoing ?? a.anchor, c2 = b.incoming ?? b.anchor, p3 = b.anchor
                let q0 = lerp(p0, c1, t), q1 = lerp(c1, c2, t), q2 = lerp(c2, p3, t)
                let r0 = lerp(q0, q1, t), r1 = lerp(q1, q2, t)
                points[k].outgoing = q0
                points[j].incoming = q2
                points.insert(Guides.Point(anchor: lerp(r0, r1, t), incoming: r0, outgoing: r1), at: at)
            }
            out.subs[s].points = points
            return (out, Ref(s, at))
        }

        /// The points taken away. A subpath left with one point goes; nil where nothing would be left, for the path
        /// is the shape and Delete on the shape is what takes it all.
        public func deleting(_ refs: Set<Ref>) -> Outline? {
            var out = outline
            for s in out.subs.indices.reversed() {
                out.subs[s].points = out.subs[s].points.enumerated().filter { !refs.contains(Ref(s, $0.offset)) }.map(\.element)
                if out.subs[s].points.count < 2 {
                    out.subs.remove(at: s)
                } else if !out.subs[s].closed {
                    // An open subpath's ends have nothing past them to pull.
                    out.subs[s].points[0].incoming = nil
                    out.subs[s].points[out.subs[s].points.count - 1].outgoing = nil
                }
            }
            return out.subs.isEmpty ? nil : out
        }

        /// A point switched between corner and smooth: a point with a handle loses both; a corner gets handles in line
        /// along the way from the point before it to the point after, each a third of the way to its neighbor.
        public func switching(_ r: Ref) -> Outline {
            var out = outline
            var p = out[r]
            if p.incoming != nil || p.outgoing != nil {
                p.incoming = nil
                p.outgoing = nil
            } else {
                let (before, after) = out.neighbors(r)
                let from = before?.anchor ?? p.anchor, to = after?.anchor ?? p.anchor
                let way = CGPoint(x: to.x - from.x, y: to.y - from.y), length = hypot(way.x, way.y)
                guard length > 1e-9 else { return outline }
                let unit = CGPoint(x: way.x / length, y: way.y / length)
                if let before {
                    let k = distance(before.anchor, p.anchor) / 3
                    p.incoming = CGPoint(x: p.anchor.x - unit.x * k, y: p.anchor.y - unit.y * k)
                }
                if let after {
                    let k = distance(after.anchor, p.anchor) / 3
                    p.outgoing = CGPoint(x: p.anchor.x + unit.x * k, y: p.anchor.y + unit.y * k)
                }
            }
            out[r] = p
            return out
        }

        /// A drag of a grip by a step of the frame, snapped as a shape's sizing handle is: the grip's place snaps on
        /// each axis to a line within `reach`. The step it makes and the lines it went to.
        public func snapped(_ grip: Grip, dx: Double, dy: Double, to lines: (xs: [Double], ys: [Double]), reach: Double) -> (dx: Double, dy: Double, guides: [Snapping.Guide]) {
            guard let from = point(of: grip) else { return (dx, dy, []) }
            let s = Snapping.point(x: Double(from.x) + dx, y: Double(from.y) + dy, to: lines, reach: reach)
            return (s.x - Double(from.x), s.y - Double(from.y), s.guides)
        }
    }

    /// The path at `address` as point editing takes it at `t`, or why it is not edited on the canvas.
    public static func target(_ address: SceneFile.Address, in scene: Scene, layout: SceneLayout, file: SceneFile, at t: Double) -> Result<Target, Placing.Refusal> {
        if let r = refusal(address, in: scene, layout: layout, file: file, at: t) { return .failure(r) }
        let place = scene.pathPlace(address, at: t)!
        return .success(Target(address: address, outline: Outline(place.data), transform: place.transform))
    }

    /// Why the thing at `address` has no points to edit on the canvas at `t`; nil when it has.
    public static func refusal(_ address: SceneFile.Address, in scene: Scene, layout: SceneLayout, file: SceneFile, at t: Double) -> Placing.Refusal? {
        guard let i = layout.index(of: address) else { return Placing.Refusal(message: "`\(address)` is not in the movie") }
        guard case .shape("path") = layout.items[i].kind else {
            return Placing.Refusal(message: "only a `path` has points to edit: `\(address)` is not one")
        }
        if Placing.current(address + "op", file) != nil {
            return Placing.Refusal(message: "`\(address)` is built by `op` from the shapes in its `of`: its outline is theirs, so edit them")
        }
        if Placing.current(address + "through", file) != nil {
            return Placing.Refusal(message: "`\(address)` is written through its points in `through`: edit them in the file")
        }
        let d = address + "d"
        guard let own = file.value(at: d) else {
            if Placing.current(d, file) != nil {
                let like = (file.value(at: address + "like") as? String).map { " `\($0)`" } ?? ""
                return Placing.Refusal(message: "`\(address)`'s `d` comes from its template\(like): give the shape a `d` of its own to edit it here")
            }
            return Placing.Refusal(message: "`\(address)` has no `d` to edit")
        }
        if let name = Placing.param(in: own) {
            return Placing.Refusal(message: "`\(address)`'s `d` is held by the param `$\(name)`: change the param, or release the field to a plain value")
        }
        if let r = Placing.refusal(address, in: layout) { return r }
        guard let place = scene.pathPlace(address, at: t) else {
            return Placing.Refusal(message: "`\(address)` is not in the frame at this time")
        }
        if place.morphed {
            return Placing.Refusal(message: "`\(address)` stands at the end of a move that changes its `d`: edit that move's `d`, or its points where it has not moved")
        }
        return nil
    }

    /// The edit that writes an outline as the path's `d`, named for its gesture.
    public static func edit(_ name: String, _ outline: Outline, of address: SceneFile.Address) -> Edit {
        let d = outline.d
        return Edit(name, needs: [address]) { file in try file.set(d, at: address + "d") }
    }

    /// A number as `d` is written: to two places, whole where it is whole, and never `-0`.
    static func written(_ x: Double) -> String {
        let r = (x * 100).rounded() / 100
        if r == 0 { return "0" }
        if r == r.rounded(), abs(r) < 1e15 { return String(Int(r)) }
        return String(r)
    }

    /// Whether a point is smooth: both its handles are there, apart from it, and in line on either side of it.
    static func smooth(_ p: Guides.Point) -> Bool {
        guard let a = p.incoming, let b = p.outgoing else { return false }
        let u = CGPoint(x: a.x - p.anchor.x, y: a.y - p.anchor.y), v = CGPoint(x: b.x - p.anchor.x, y: b.y - p.anchor.y)
        let lu = hypot(u.x, u.y), lv = hypot(v.x, v.y)
        guard lu > 1e-9, lv > 1e-9 else { return false }
        return abs(u.x * v.y - u.y * v.x) / (lu * lv) < 1e-3 && u.x * v.x + u.y * v.y < 0
    }

    /// The four points of the segment from one point to the next, a line's controls at its ends.
    static func curve(_ a: Guides.Point, _ b: Guides.Point) -> [CGPoint] {
        [a.anchor, a.outgoing ?? a.anchor, b.incoming ?? b.anchor, b.anchor]
    }

    /// A point of a cubic, `t` of the way along it.
    static func at(_ t: Double, _ c: [CGPoint]) -> CGPoint {
        let u = 1 - t
        let a = u * u * u, b = 3 * u * u * t, d = 3 * u * t * t, e = t * t * t
        return CGPoint(x: a * c[0].x + b * c[1].x + d * c[2].x + e * c[3].x, y: a * c[0].y + b * c[1].y + d * c[2].y + e * c[3].y)
    }
}

private func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}

private func distance(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

private func shifted(_ p: CGPoint, _ v: CGPoint) -> CGPoint { CGPoint(x: p.x + v.x, y: p.y + v.y) }

/// A handle on the far side of an anchor from `q`, `length` from it.
private func opposite(_ q: CGPoint, about a: CGPoint, length: Double) -> CGPoint {
    let v = CGPoint(x: a.x - q.x, y: a.y - q.y), l = hypot(v.x, v.y)
    guard l > 1e-9 else { return a }
    return CGPoint(x: a.x + v.x / l * length, y: a.y + v.y / l * length)
}
