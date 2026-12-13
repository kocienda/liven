import CoreGraphics
import Foundation
import simd

/// A raised or sunk part of a lofted surface's own skin, as written: where on its host it lies, its region as a flat
/// path about that address or a line with a width, how far it stands off (below where negative), how its edge comes
/// to the surface, and where it swells. A relief is the host's surface, not a mesh of its own: the host's loft adds
/// its height along the ringed surface's normal.
public struct ReliefSpec: Hashable, Sendable {
    /// What of the surface a relief shapes.
    public enum Region: Hashable, Sendable {
        /// A region filled by the even-odd rule, or else the nonzero winding rule.
        case area([ExtrusionSpec.Element], evenOdd: Bool)
        /// A ridge or a furrow: everything within half of `width` of an open line.
        case line([ExtrusionSpec.Element], width: Double)
    }

    /// The place on the host the region is written about.
    public var address: SurfaceAddress
    /// Flat about the address as art is: x px around, y px down the axis.
    public var region: Region
    /// How far it stands off the ringed surface: out where positive, in where negative.
    public var rise: Double
    public var edge: ShellSpec.Edge
    /// The width from a free edge the `round` or `taper` works over.
    public var lip: Double
    public var swells: [ShellSpec.Swell]
    /// How far a flattened curve of the region may stand from the curve.
    public var tolerance: Double
    /// Whether the host's surface is left out where the relief has come to its full rise, past its lip from its free
    /// edge: a hole through the host, its rim the relief's edge.
    public var open: Bool
    /// For an open relief: how thick the host reads at the hole's rim, px, a wall turned in from the rim that deep. 0
    /// leaves the rim a bare edge.
    public var thick: Double = 0

    /// `lip` is the rise's size for an area and half the width for a line, unless written.
    package init(address: SurfaceAddress, region: Region, rise: Double, edge: ShellSpec.Edge = .taper, lip: Double? = nil,
                 swells: [ShellSpec.Swell] = [], tolerance: Double, open: Bool = false) {
        self.address = address
        self.region = region
        self.rise = rise
        self.edge = edge
        switch region {
        case .area: self.lip = lip ?? abs(rise)
        case let .line(_, width): self.lip = lip ?? width / 2
        }
        self.swells = swells
        self.tolerance = tolerance
        self.open = open
    }

    /// An area's region from a path.
    package static func area(_ path: CGPath, evenOdd: Bool = false) -> Region { .area(ExtrusionSpec.elements(of: path), evenOdd: evenOdd) }

    /// A line's region from a path.
    package static func line(_ path: CGPath, width: Double) -> Region { .line(ExtrusionSpec.elements(of: path), width: width) }

    /// The bytes the spec holds.
    var heldBytes: Int {
        let elements: Int
        switch region {
        case let .area(e, _), let .line(e, _): elements = e.count
        }
        return MemoryLayout<ReliefSpec>.stride + elements * MemoryLayout<ExtrusionSpec.Element>.stride + swells.count * MemoryLayout<ShellSpec.Swell>.stride
    }
}

/// How far a region of a lofted surface stands off it, worked from the surface as it is without what stands on it:
/// the one height a shell and a relief both read. A place inside the region stands its rise and the swells there,
/// brought down toward the nearest free edge by the edge's kind over its lip; a place outside stands 0.
///
/// The region is flat about its address, x px around and y px down the axis, each measured by the surface's lengths
/// at the address. A shell stands the quarter px art stands at over it and never below; a relief stands exactly its
/// height, out or in, and a ridge's free edge is the line's width away from it.
package struct SurfaceHeight: Sendable {
    /// Whose height this is.
    package enum Form: Sendable {
        /// Never under the host: art's quarter px over it, and the rise held to 0 or more.
        case shell
        /// The host's own surface, out or in.
        case relief
    }

    let form: Form
    let address: SurfaceAddress
    /// What it stands off at, before the edge's fall: the written rise, or a frame's (`Loft.risen`).
    var rise: Double
    let edge: ShellSpec.Edge
    let lip: Double
    let swells: [ShellSpec.Swell]
    /// Whether the host is left out where this has come to its full rise (`ReliefSpec.open`).
    private(set) var open = false
    /// How deep a wall an open relief's rim is given (`ReliefSpec.thick`).
    private(set) var thick = 0.0
    /// An area's region as closed lines of flat points; empty for a line.
    let outlines: [[SIMD2<Double>]]
    /// A line's segments, and half its width.
    let line: SegmentGrid?
    let reach: Double
    /// The free edges of an area, and a grid over them.
    var free: SegmentGrid?
    let perDegree: Double, perShare: Double
    /// Half a turn in flat px, and whether the region is sewn to itself there.
    let half: Double
    let wraps: Bool
    let across: Across
    /// A relief's flat box, its region grown by a ridge's reach: every place outside it stands 0, read with no test.
    private(set) var box: (lo: SIMD2<Double>, hi: SIMD2<Double>)?

    /// The host's width round its axis at each of `steps` + 1 shares along it, as a share of its width at the
    /// region's address: 1 there, less where the host narrows and 0 at an end that closes at a point. A flat px
    /// across is that share of a px on the surface, which is how far a swell reaches round a narrowing host.
    struct Across {
        static let steps = 64
        var shares: [Double]
        var along: Double
        var perShare: Double

        init(_ loft: Loft, at address: SurfaceAddress, perDegree: Double, perShare: Double) {
            shares = (0 ... Self.steps).map { k in
                loft.flatWays(at: SurfaceAddress(Double(k) / Double(Self.steps), address.around)).perDegree / perDegree
            }
            if loft.closedStart { shares[0] = 0 }
            if loft.closedEnd { shares[Self.steps] = 0 }
            along = address.along
            self.perShare = perShare
        }

        /// The share at the flat height `y`.
        func share(atFlat y: Double) -> Double {
            let u = min(max(along - y / perShare, 0), 1) * Double(Self.steps)
            let k = min(Int(u), Self.steps - 1)
            return shares[k] + (shares[k + 1] - shares[k]) * (u - Double(k))
        }
    }

    /// A shell's height, from the region its maker has cut.
    init(shell spec: ShellSpec, outlines: [[SIMD2<Double>]], free: SegmentGrid?, wraps: Bool, perDegree: Double, perShare: Double, half: Double, across: Across) {
        form = .shell
        address = spec.address
        rise = spec.rise
        edge = spec.edge
        lip = spec.lip
        swells = spec.swells
        self.outlines = outlines
        line = nil
        reach = 0
        self.free = free
        self.perDegree = perDegree
        self.perShare = perShare
        self.half = half
        self.wraps = wraps
        self.across = across
    }

    /// A relief's height on `loft`, which is read as the surface the relief stands on: the host's rings with no
    /// relief.
    package init(relief spec: ReliefSpec, on loft: Loft) throws {
        guard spec.rise.isFinite, spec.rise != 0 else { throw LivenError("a relief's rise must be a number other than 0, not \(spec.rise)") }
        guard spec.lip.isFinite, spec.lip >= 0 else { throw LivenError("a relief's lip must be 0 or more, not \(spec.lip)") }
        let ways = loft.flatWays(at: spec.address)
        let perDegree = max(ways.perDegree, 1e-9), perShare = max(ways.perShare, 1e-9)
        let half = 180 * perDegree
        let top = (spec.address.along - 1) * perShare, bottom = spec.address.along * perShare
        form = .relief
        open = spec.open
        thick = spec.thick
        address = spec.address
        rise = spec.rise
        edge = spec.edge
        lip = spec.lip
        swells = spec.swells
        self.perDegree = perDegree
        self.perShare = perShare
        self.half = half
        across = Across(loft, at: spec.address, perDegree: perDegree, perShare: perShare)
        switch spec.region {
        case let .area(elements, evenOdd):
            // What the host holds about the address: half a turn either way, and from its far end down to its near one.
            let path = ExtrusionSpec.path(of: elements)
            let held = path.intersection(CGPath(rect: CGRect(x: -half, y: top, width: 2 * half, height: bottom - top), transform: nil),
                                         using: evenOdd ? .evenOdd : .winding)
            let cut = Tessellator.solid(held, rule: .evenOdd, tolerance: spec.tolerance)
            guard !cut.triangles.isEmpty else { throw LivenError("a relief's region fills nothing on the mesh it lies on") }
            let halfF = Float(half), topF = Float(top), bottomF = Float(bottom)
            func snapped(_ p: CGPoint) -> SIMD2<Float> {
                var q = SIMD2(Float(p.x), Float(p.y))
                if abs(q.x - halfF) < 1e-3 { q.x = halfF } else if abs(q.x + halfF) < 1e-3 { q.x = -halfF }
                if abs(q.y - topF) < 1e-3 { q.y = topF } else if abs(q.y - bottomF) < 1e-3 { q.y = bottomF }
                return q
            }
            let lines = cut.outlines.map { $0.map(snapped) }
            let edges = Self.freeEdges(lines, half: halfF, top: topF, bottom: bottomF, poleTop: loft.closedEnd, poleBottom: loft.closedStart)
            outlines = lines.map { $0.map { SIMD2<Double>($0) } }
            free = edges.free
            wraps = edges.wraps
            line = nil
            reach = 0
        case let .line(elements, width):
            guard width.isFinite, width > 0 else { throw LivenError("a relief's width must be more than 0, not \(width)") }
            var segments: [SegmentGrid.Segment] = []
            for run in Tessellator.polylines(ExtrusionSpec.path(of: elements), tolerance: spec.tolerance) {
                for (p, q) in zip(run, run.dropFirst()) where p != q { segments.append((p, q)) }
            }
            guard !segments.isEmpty else { throw LivenError("a relief's line has no length") }
            outlines = []
            free = nil
            wraps = false
            line = SegmentGrid(segments)
            reach = width / 2
        }
        var points = outlines.flatMap { $0 }
        if let line { points += line.segments.flatMap { [SIMD2(Double($0.a.x), Double($0.a.y)), SIMD2(Double($0.b.x), Double($0.b.y))] } }
        if let first = points.first {
            let grow = SIMD2<Double>(repeating: reach + 1e-9)
            box = (points.reduce(first) { simd_min($0, $1) } - grow, points.reduce(first) { simd_max($0, $1) } + grow)
        }
    }

    /// The free edges of a region's snapped outlines: every edge but those sewn, where the region meets itself half a
    /// turn round or closes at a pole; and whether it is sewn half a turn round.
    static func freeEdges(_ outlines: [[SIMD2<Float>]], half: Float, top: Float, bottom: Float, poleTop: Bool, poleBottom: Bool) -> (free: SegmentGrid?, wraps: Bool) {
        func onSide(_ p: SIMD2<Float>) -> Bool { abs(p.x) == half }
        func onPole(_ p: SIMD2<Float>) -> Bool { (poleTop && p.y == top) || (poleBottom && p.y == bottom) }
        var segments: [SegmentGrid.Segment] = []
        var wraps = false
        for line in outlines {
            for i in line.indices {
                let p = line[i], q = line[(i + 1) % line.count]
                guard p != q else { continue }
                if (onSide(p) && onSide(q) && p.x == q.x) || (onPole(p) && onPole(q) && p.y == q.y) {
                    if onSide(p) { wraps = true }
                } else {
                    segments.append((CGPoint(x: Double(p.x), y: Double(p.y)), CGPoint(x: Double(q.x), y: Double(q.y))))
                }
            }
        }
        return (segments.isEmpty ? nil : SegmentGrid(segments), wraps)
    }

    /// The bytes the height holds.
    var heldBytes: Int {
        outlines.reduce(0) { $0 + $1.count * MemoryLayout<SIMD2<Double>>.stride }
            + ((free?.segments.count ?? 0) + (line?.segments.count ?? 0)) * 3 * MemoryLayout<SegmentGrid.Segment>.stride
            + swells.count * MemoryLayout<ShellSpec.Swell>.stride + across.shares.count * MemoryLayout<Double>.stride
    }

    /// How far a flat point stands from the line, for a ridge.
    private func fromLine(_ q: SIMD2<Double>) -> Double {
        guard let line else { return .infinity }
        let p = CGPoint(x: q.x, y: q.y)
        return Double(SegmentGrid.foot(p, line.segments[line.nearest(p)]).1).squareRoot()
    }

    /// The height at a flat point inside the region: its rise and the swells there, brought down toward the nearest
    /// free edge by the edge's kind. A swell's reach is measured on the surface: across by the host's width where the
    /// point stands, so a swell at an end that closes is one bump round the point and not a wedge of it.
    func height(flat q: SIMD2<Double>) -> Double {
        let shifts: [Double] = wraps ? [0, 2 * half, -2 * half] : [0]
        let factor = fallShare(flat: q)
        var rise = self.rise
        let wide = swells.isEmpty ? 1 : across.share(atFlat: q.y)
        for swell in swells where swell.reach > 0 {
            var u = Double.infinity
            for shift in shifts { u = min(u, simd_length(SIMD2((q.x + shift - swell.at.x) * wide, q.y - swell.at.y)) / swell.reach) }
            if u < 1 { rise += swell.rise * (1 - u * u) * (1 - u * u) }
        }
        switch form {
        case .shell: return SurfaceArt.lift + factor * max(0, rise)
        case .relief: return factor * rise
        }
    }

    /// The share of its rise a flat point inside the region stands at: 1, brought down toward the nearest free edge
    /// by the edge's kind over its lip.
    private func fallShare(flat q: SIMD2<Double>) -> Double {
        guard edge != .wall else { return 1 }
        var e = Double.infinity
        if line != nil {
            e = max(reach - fromLine(q), 0)
        } else if let free {
            for shift in wraps ? [0, 2 * half, -2 * half] : [0.0] {
                let p = CGPoint(x: q.x + shift, y: q.y)
                e = min(e, Double(SegmentGrid.foot(p, free.segments[free.nearest(p)]).1).squareRoot())
            }
        }
        return e.isFinite ? Self.fall(e, lip: lip, edge: edge) : 1
    }

    /// The share of the rise an edge of `edge`'s kind stands at `e` px inside its free edge, over `lip`.
    static func fall(_ e: Double, lip: Double, edge: ShellSpec.Edge) -> Double {
        guard edge != .wall else { return e > 0 ? 1 : 0 }
        let s = lip > 0 ? min(max(e, 0) / lip, 1) : 1
        return edge == .round ? (1 - (1 - s) * (1 - s)).squareRoot() : s * s * (3 - 2 * s)
    }

    /// The flat step, in px at the address, at which a grid of straight pieces holds this height within `tolerance`:
    /// the edge's fall from its free edge across its lip, at its largest rise, measured by laying an even grid at
    /// every offset over it, and each swell's bump by its bend at its top. A triangle's long side is a diagonal, so
    /// the step is that side over the square root of 2. A wall's cliff no grid holds, and gives the tolerance; a
    /// round edge's fall leaves its free edge upright, a crease an even grid holds only at a step near the tolerance
    /// too, so a round edge costs about what a wall does and a taper, which leaves level, far less.
    func flatStep(within tolerance: Double) -> Double {
        let most = abs(rise) + swells.reduce(0) { $0 + abs($1.rise) }
        // Across a line the fall rises from one free edge and comes down to the other, `2 * reach` apart.
        let span = line != nil ? 2 * reach : lip
        func profile(_ x: Double) -> Double {
            let e = line != nil ? min(x, span - x) : x
            return most * Self.fall(e, lip: lip, edge: edge)
        }
        func holds(_ h: Double) -> Bool {
            for k in 0 ..< 8 {
                var x = -h + h * Double(k) / 8
                while x < span + h {
                    let y0 = profile(x), y1 = profile(x + h)
                    for j in 1 ..< 8 {
                        let t = Double(j) / 8
                        if abs(profile(x + t * h) - (y0 + t * (y1 - y0))) > tolerance { return false }
                    }
                    x += h
                }
            }
            return true
        }
        var step = max(span, tolerance)
        if most > tolerance, edge != .wall || line != nil {
            var lo = tolerance, hi = max(span, tolerance)
            if !holds(lo) { step = lo } else if !holds(hi) {
                for _ in 0 ..< 24 {
                    let mid = (lo + hi) / 2
                    if holds(mid) { lo = mid } else { hi = mid }
                }
                step = lo
            }
        }
        if edge == .wall, most > tolerance { step = tolerance }
        // A swell's bump, `rise * (1 - u²)²`, bends most at its top, by `4 rise / reach²`.
        for swell in swells where swell.reach > 0 && swell.rise != 0 {
            step = min(step, (8 * tolerance * swell.reach * swell.reach / (4 * abs(swell.rise))).squareRoot())
        }
        return max(step / 2.squareRoot(), tolerance)
    }

    /// The flat point of the region that stands over a host address.
    package func flat(_ a: SurfaceAddress) -> SIMD2<Double> {
        var turn = (a.around - address.around).truncatingRemainder(dividingBy: 360)
        if turn > 180 { turn -= 360 }
        if turn < -180 { turn += 360 }
        return SIMD2(turn * perDegree, (address.along - min(max(a.along, 0), 1)) * perShare)
    }

    /// The height at a host address: inside the region its height, and 0 outside.
    package func height(at a: SurfaceAddress) -> Double {
        guard let q = inside(a) else { return 0 }
        return height(flat: q)
    }

    /// How far the height at a host address moves for each px its rise moves: the edge's fall there inside the region,
    /// which brings the rise and the swells down alike, and 0 outside.
    func riseShare(at a: SurfaceAddress) -> Double {
        guard let q = inside(a) else { return 0 }
        return fallShare(flat: q)
    }

    /// How far past the place its edge has come to its full rise a host address stands, in flat px: above 0 where an
    /// open relief leaves the host out, 0 on the hole's rim and below 0 outside it, falling steadily away from the
    /// rim so a grid's edge is cut where it crosses.
    package func past(at a: SurfaceAddress) -> Double {
        let q = flat(a)
        let fall = edge == .wall ? 0 : lip
        if line != nil { return reach - fromLine(q) - fall }
        guard let free else { return inside(a) != nil ? .infinity : -.infinity }
        if let box {
            let out = max(max(box.lo.x - q.x, q.x - box.hi.x), max(box.lo.y - q.y, q.y - box.hi.y))
            if out > 0, !wraps { return -out - fall }
        }
        var e = Double.infinity
        for shift in wraps ? [0, 2 * half, -2 * half] : [0.0] {
            let p = CGPoint(x: q.x + shift, y: q.y)
            e = min(e, Double(SegmentGrid.foot(p, free.segments[free.nearest(p)]).1).squareRoot())
        }
        return (inside(a) != nil ? e : -e) - fall
    }

    /// How far inside its free edge a host address stands, in flat px, signed with inside positive: 0 on the free
    /// edge and `lip` where the fall comes to its full rise, so a grid can be cut along either line. A place farther
    /// outside the region's box than `near` is given its distance to the box, which is no farther than its distance
    /// to the edge and still below 0, since no triangle that crosses either line reaches it. With it, the flat way
    /// that distance grows fastest, away from the nearest free edge, which turns about where two free edges are
    /// nearest alike: the fall's ridge, where a region narrower than twice its lip comes to its highest. Zero where
    /// read by the box alone.
    package func edgeDistance(at a: SurfaceAddress, near: Double) -> (distance: Double, way: SIMD2<Double>) {
        let q = flat(a)
        if let box, !wraps {
            let out = max(max(box.lo.x - q.x, q.x - box.hi.x), max(box.lo.y - q.y, q.y - box.hi.y))
            if out > near { return (-out, .zero) }
        }
        if let line {
            let p = CGPoint(x: q.x, y: q.y)
            let foot = SegmentGrid.foot(p, line.segments[line.nearest(p)])
            let from = q - SIMD2(Double(foot.0.x), Double(foot.0.y)), d = simd_length(from)
            return (reach - d, d > 1e-12 ? -from / d : .zero)
        }
        guard let free else { return (inside(a) != nil ? .infinity : -.infinity, .zero) }
        var e = Double.infinity, from = SIMD2<Double>.zero
        for shift in wraps ? [0, 2 * half, -2 * half] : [0.0] {
            let p = CGPoint(x: q.x + shift, y: q.y)
            let foot = SegmentGrid.foot(p, free.segments[free.nearest(p)])
            let d = Double(foot.1).squareRoot()
            if d < e {
                e = d
                from = SIMD2(q.x + shift - Double(foot.0.x), q.y - Double(foot.0.y))
            }
        }
        let way = e > 1e-12 ? from / e : .zero
        return inside(a) != nil ? (e, way) : (-e, -way)
    }

    /// The flat point over a host address where it stands inside the region; nil outside.
    private func inside(_ a: SurfaceAddress) -> SIMD2<Double>? {
        var q = flat(a)
        // A place on a side or an end of what the host holds is read a hair inside it.
        let inner = half * (1 - 1e-9)
        q.x = min(max(q.x, -inner), inner)
        let top = (address.along - 1) * perShare, bottom = address.along * perShare, hair = (bottom - top) * 1e-9
        q.y = min(max(q.y, top + hair), bottom - hair)
        if let box, q.x < box.lo.x || q.y < box.lo.y || q.x > box.hi.x || q.y > box.hi.y { return nil }
        if line != nil { return fromLine(q) < reach ? q : nil }
        var odd = false
        for line in outlines {
            var j = line.count - 1
            for i in 0 ..< line.count {
                let a = line[i], b = line[j]
                if (a.y > q.y) != (b.y > q.y), q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x { odd.toggle() }
                j = i
            }
        }
        return odd ? q : nil
    }
}
