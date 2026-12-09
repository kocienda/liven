import CoreGraphics
import Foundation
import simd

/// A raised layer on a region of a lofted surface, as written: where on its host it lies, the region as a flat path
/// about that address, how far it stands off, how its edge comes down, and where it swells.
public struct ShellSpec: Hashable, Sendable {
    /// How a shell's free edge comes down to its host.
    public enum Edge: String, Hashable, Sendable, CaseIterable {
        /// Straight down, the full rise at the edge.
        case wall
        /// A quarter circle over the lip.
        case round
        /// A smooth fall over the lip, level at both of its ends.
        case taper
    }

    /// A place the shell stands higher, or lower: `rise` more at `at`, falling smoothly to nothing `reach` away.
    public struct Swell: Hashable, Sendable {
        public var at: SIMD2<Double>
        public var rise: Double
        public var reach: Double

        package init(at: SIMD2<Double>, rise: Double, reach: Double) {
            self.at = at
            self.rise = rise
            self.reach = reach
        }
    }

    /// The place on the host the region is written about.
    public var address: SurfaceAddress
    /// The region, flat about the address as art is: x px around, y px down the axis.
    public var elements: [ExtrusionSpec.Element]
    /// What of the region is filled: the even-odd rule, or else the nonzero winding rule.
    public var evenOdd: Bool
    /// How far the shell stands off the host, over the quarter px art stands at.
    public var rise: Double
    public var edge: Edge
    /// The width from a free edge the `round` or `taper` works over.
    public var lip: Double
    public var swells: [Swell]
    /// How far a flattened curve of the region may stand from the curve.
    public var tolerance: Double
    /// The longest edge the region is cut to.
    public var maxEdge: Double

    package init(address: SurfaceAddress, path: CGPath, evenOdd: Bool = false, rise: Double, edge: Edge = .round, lip: Double? = nil,
                 swells: [Swell] = [], tolerance: Double, maxEdge: Double) {
        self.address = address
        self.elements = ExtrusionSpec.elements(of: path)
        self.evenOdd = evenOdd
        self.rise = rise
        self.edge = edge
        self.lip = lip ?? rise
        self.swells = swells
        self.tolerance = tolerance
        self.maxEdge = maxEdge
    }

    /// The region's path.
    public var path: CGPath { ExtrusionSpec.path(of: elements) }
}

/// A shell made on its host: the region cut fine, each corner stood off the host along the host's normal by a height
/// that falls toward every free edge, and a skirt from each free edge down into the host. Every vertex carries the
/// host address it stands over, so the painter bends a shell with the bones of the surface under it.
///
/// The region is kept to what the host can hold about the address: half a turn to either side and no farther along
/// than the host's ends. Where the region reaches half a turn both ways the shell is sewn to itself there, and where
/// it reaches an end of the host that closes at a point it is sewn at that point; a sewn edge is no edge, and takes
/// no fall and no skirt.
package struct Shell: @unchecked Sendable {
    /// How far below the host's surface a skirt's foot stands, so nothing shows under a shell seen at a grazing
    /// angle.
    package static let sink = 0.5

    package let spec: ShellSpec
    package let mesh: SurfaceMesh
    /// How many of the mesh's first vertices are the shell's top; the rest are its skirt.
    package let topCount: Int
    /// The box that holds every vertex, in the host's space.
    package let bounds: (low: SIMD3<Float>, high: SIMD3<Float>)
    /// The greatest height any place of the shell stands off its host.
    package let highest: Double

    /// The region the host holds, as closed lines of flat points.
    let outlines: [[SIMD2<Double>]]
    /// The free edges, and a grid over them.
    let free: SegmentGrid?
    let perDegree: Double, perShare: Double
    /// Half a turn in flat px, and whether the region is sewn to itself there.
    let half: Double
    let wraps: Bool
    /// How wide the host is along its axis, as a share of its width at the address.
    let across: Across

    /// The host's width round its axis at each of `steps` + 1 shares along it, as a share of its width at the shell's
    /// address: 1 there, less where the host narrows and 0 at an end that closes at a point. A flat px across is
    /// that share of a px on the surface, which is how far a swell reaches round a narrowing host.
    struct Across {
        static let steps = 64
        var shares: [Double]
        var along: Double
        var perShare: Double

        init(_ loft: Loft, at address: SurfaceAddress, perDegree: Double, perShare: Double) {
            shares = (0 ... Self.steps).map { k in
                loft.tangents(at: SurfaceAddress(Double(k) / Double(Self.steps), address.around)).perDegree / perDegree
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

    /// The bytes the shell holds beside its mesh.
    var heldBytes: Int {
        outlines.reduce(0) { $0 + $1.count * MemoryLayout<SIMD2<Double>>.stride } + (free?.segments.count ?? 0) * 3 * MemoryLayout<SegmentGrid.Segment>.stride
            + MemoryLayout<ShellSpec>.stride + spec.elements.count * MemoryLayout<ExtrusionSpec.Element>.stride + spec.swells.count * MemoryLayout<ShellSpec.Swell>.stride
            + across.shares.count * MemoryLayout<Double>.stride
    }

    /// The height at a flat point of the region: the quarter px art stands at, and over it the rise and the swells
    /// there, brought down toward the nearest free edge by the edge's kind. A swell's reach is measured on the
    /// surface: across by the host's width where the point stands, so a swell at an end that closes is one bump
    /// round the point and not a wedge of it.
    func height(flat q: SIMD2<Double>) -> Double { Self.height(flat: q, spec: spec, free: free, half: half, wraps: wraps, across: across) }

    static func height(flat q: SIMD2<Double>, spec: ShellSpec, free: SegmentGrid?, half: Double, wraps: Bool, across: Across) -> Double {
        let shifts: [Double] = wraps ? [0, 2 * half, -2 * half] : [0]
        var factor = 1.0
        if spec.edge != .wall, let free {
            var e = Double.infinity
            for shift in shifts {
                let p = CGPoint(x: q.x + shift, y: q.y)
                e = min(e, Double(SegmentGrid.foot(p, free.segments[free.nearest(p)]).1).squareRoot())
            }
            let s = spec.lip > 0 ? min(e / spec.lip, 1) : 1
            factor = spec.edge == .round ? (1 - (1 - s) * (1 - s)).squareRoot() : s * s * (3 - 2 * s)
        }
        var rise = spec.rise
        let wide = spec.swells.isEmpty ? 1 : across.share(atFlat: q.y)
        for swell in spec.swells where swell.reach > 0 {
            var u = Double.infinity
            for shift in shifts { u = min(u, simd_length(SIMD2((q.x + shift - swell.at.x) * wide, q.y - swell.at.y)) / swell.reach) }
            if u < 1 { rise += swell.rise * (1 - u * u) * (1 - u * u) }
        }
        return SurfaceArt.lift + factor * max(0, rise)
    }

    /// The flat point of the region that stands over a host address.
    func flat(_ a: SurfaceAddress) -> SIMD2<Double> {
        var turn = (a.around - spec.address.around).truncatingRemainder(dividingBy: 360)
        if turn > 180 { turn -= 360 }
        if turn < -180 { turn += 360 }
        return SIMD2(turn * perDegree, (spec.address.along - min(max(a.along, 0), 1)) * perShare)
    }

    /// How far the shell stands off its host at a host address: its height inside its region, and 0 outside.
    package func height(at a: SurfaceAddress) -> Double {
        var q = flat(a)
        // A place on a side or an end of what the host holds is read a hair inside it.
        let inner = half * (1 - 1e-9)
        q.x = min(max(q.x, -inner), inner)
        let top = (spec.address.along - 1) * perShare, bottom = spec.address.along * perShare, hair = (bottom - top) * 1e-9
        q.y = min(max(q.y, top + hair), bottom - hair)
        var odd = false
        for line in outlines {
            var j = line.count - 1
            for i in 0 ..< line.count {
                let a = line[i], b = line[j]
                if (a.y > q.y) != (b.y > q.y), q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x { odd.toggle() }
                j = i
            }
        }
        return odd ? height(flat: q) : 0
    }

    package init(_ spec: ShellSpec, on loft: Loft) throws {
        guard spec.rise > 0, spec.rise.isFinite else { throw LivenError("a shell's rise must be more than 0, not \(spec.rise)") }
        let ways = loft.tangents(at: spec.address)
        let perDegree = max(ways.perDegree, 1e-9), perShare = max(ways.perShare, 1e-9)
        let half = 180 * perDegree
        // What the host holds about the address: half a turn either way, and from its far end down to its near one.
        let top = (spec.address.along - 1) * perShare, bottom = spec.address.along * perShare
        let rule: CGPathFillRule = spec.evenOdd ? .evenOdd : .winding
        let held = spec.path.intersection(CGPath(rect: CGRect(x: -half, y: top, width: 2 * half, height: bottom - top), transform: nil), using: rule)
        let cutting = Tessellator.solid(held, rule: .evenOdd, tolerance: spec.tolerance)
        guard !cutting.triangles.isEmpty else { throw LivenError("a shell's region fills nothing on the mesh it lies on") }

        // Points within a thousandth of a px of a side or an end are on it, exactly.
        let halfF = Float(half), topF = Float(top), bottomF = Float(bottom)
        func snapped(_ p: SIMD2<Float>) -> SIMD2<Float> {
            var q = p
            if abs(q.x - halfF) < 1e-3 { q.x = halfF } else if abs(q.x + halfF) < 1e-3 { q.x = -halfF }
            if abs(q.y - topF) < 1e-3 { q.y = topF } else if abs(q.y - bottomF) < 1e-3 { q.y = bottomF }
            return q
        }
        func onSide(_ p: SIMD2<Float>) -> Bool { abs(p.x) == halfF }
        let poleTop = loft.closedEnd, poleBottom = loft.closedStart
        func onPole(_ p: SIMD2<Float>) -> Bool { (poleTop && p.y == topF) || (poleBottom && p.y == bottomF) }
        func sewn(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> Bool { (onSide(p) && onSide(q) && p.x == q.x) || (onPole(p) && onPole(q) && p.y == q.y) }

        var triangles = cutting.triangles.map(snapped)
        let outlines = cutting.outlines.map { $0.map { snapped(SIMD2(Float($0.x), Float($0.y))) } }
        // The two sides are cut at the same places, so the shell meets itself there corner for corner.
        let levels = Set(triangles.filter(onSide).map(\.y)).sorted()
        if levels.count > 2 {
            var split: [SIMD2<Float>] = []
            split.reserveCapacity(triangles.count)
            var k = 0
            while k + 2 < triangles.count {
                let t = [triangles[k], triangles[k + 1], triangles[k + 2]]
                k += 3
                var done = false
                for e in 0 ..< 3 {
                    let a = t[e], b = t[(e + 1) % 3], c = t[(e + 2) % 3]
                    guard onSide(a), onSide(b), a.x == b.x, a.y != b.y else { continue }
                    var between = levels.filter { $0 > min(a.y, b.y) && $0 < max(a.y, b.y) }
                    if a.y > b.y { between.reverse() }
                    let stops = [a] + between.map { SIMD2(a.x, $0) } + [b]
                    for s in 0 ..< stops.count - 1 { split += [c, stops[s], stops[s + 1]] }
                    done = true
                    break
                }
                if !done { split += t }
            }
            triangles = split
        }

        // One place, one key: the two sides are one line, and an end that closes is one point.
        func key(_ p: SIMD2<Float>) -> UInt64 {
            if poleTop, p.y == topF { return SurfaceArt.bits(SIMD2(.infinity, topF)) }
            if poleBottom, p.y == bottomF { return SurfaceArt.bits(SIMD2(.infinity, bottomF)) }
            return SurfaceArt.bits(SIMD2((p.x == halfF ? -halfF : p.x) + 0, p.y + 0))
        }
        let longest = spec.edge == .wall ? spec.maxEdge : min(spec.maxEdge, spec.lip / 4)
        var corners: [SIMD2<Float>] = []
        let cut = SurfaceArt.cut(triangles: triangles, maxEdge: longest, key: key) { corners.append($0) }

        // The free edges of the region, for the fall toward them.
        var segments: [SegmentGrid.Segment] = []
        var wraps = false
        for line in outlines {
            for i in line.indices {
                let p = line[i], q = line[(i + 1) % line.count]
                guard p != q else { continue }
                if sewn(p, q) {
                    if onSide(p) { wraps = true }
                } else {
                    segments.append((CGPoint(x: Double(p.x), y: Double(p.y)), CGPoint(x: Double(q.x), y: Double(q.y))))
                }
            }
        }
        let free = segments.isEmpty ? nil : SegmentGrid(segments)
        self.spec = spec
        self.outlines = outlines.map { $0.map { SIMD2<Double>($0) } }
        self.free = free
        self.perDegree = perDegree
        self.perShare = perShare
        self.half = half
        self.wraps = wraps
        let across = Across(loft, at: spec.address, perDegree: perDegree, perShare: perShare)
        self.across = across

        // The top: each place once, stood off the host by its height.
        var index: [UInt64: UInt32] = [:]
        var welded: [UInt32] = []
        welded.reserveCapacity(corners.count)
        var flats: [SIMD2<Double>] = [], heights: [Double] = [], feet: [SIMD3<Double>] = [], outs: [SIMD3<Double>] = [], places: [SurfaceAddress] = []
        var highest = 0.0
        for corner in corners {
            let k = key(corner)
            if let found = index[k] {
                welded.append(found)
                continue
            }
            let q = SIMD2<Double>(corner)
            let here = SurfaceAddress(min(max(spec.address.along - q.y / perShare, 0), 1), spec.address.around + q.x / perDegree)
            let (point, normal) = loft.pointAndNormal(at: here)
            index[k] = UInt32(flats.count)
            welded.append(UInt32(flats.count))
            flats.append(q)
            feet.append(point)
            outs.append(normal)
            places.append(here)
            heights.append(0)
        }
        for i in flats.indices {
            heights[i] = Self.height(flat: flats[i], spec: spec, free: free, half: half, wraps: wraps, across: across)
            highest = max(highest, heights[i])
        }
        var positions = flats.indices.map { SIMD3<Float>(feet[$0] + outs[$0] * heights[$0]) }
        var sums = [SIMD3<Double>](repeating: .zero, count: flats.count)
        var indices: [UInt32] = []
        indices.reserveCapacity(cut.count)
        /// An edge of the top by its two places, and the triangle corners that have it.
        struct Rim: Hashable { let a: UInt32, b: UInt32 }
        var sides: [Rim: (count: Int, from: Int, to: Int, far: Int)] = [:]
        var k = 0
        while k + 2 < cut.count {
            let c = [Int(cut[k]), Int(cut[k + 1]), Int(cut[k + 2])]
            k += 3
            let v = c.map { welded[$0] }
            guard v[0] != v[1], v[1] != v[2], v[0] != v[2] else { continue }
            let p = v.map { feet[Int($0)] + outs[Int($0)] * heights[Int($0)] }
            var face = simd_cross(p[1] - p[0], p[2] - p[0])
            let out = outs[Int(v[0])] + outs[Int(v[1])] + outs[Int(v[2])]
            // Wound so its face looks out of the host.
            if simd_dot(face, out) < 0 {
                face = -face
                indices += [v[0], v[2], v[1]]
            } else {
                indices += v
            }
            for n in v { sums[Int(n)] += face }
            for e in 0 ..< 3 {
                let a = v[e], b = v[(e + 1) % 3]
                let rim = a < b ? Rim(a: a, b: b) : Rim(a: b, b: a)
                sides[rim] = ((sides[rim]?.count ?? 0) + 1, c[e], c[(e + 1) % 3], c[(e + 2) % 3])
            }
        }
        var normals = flats.indices.map { i -> SIMD3<Float> in
            simd_length(sums[i]) > 1e-12 ? SIMD3<Float>(simd_normalize(sums[i])) : SIMD3<Float>(outs[i])
        }
        var addresses = places.map { SIMD2<Float>(Float($0.along), Float($0.around)) }
        topCount = positions.count

        // The skirt: from every free edge of the top down into the host.
        struct Run { let a: UInt32, b: UInt32, out: SIMD2<Double> }
        var runs: [Run] = []
        var meeting: [UInt32: [SIMD2<Double>]] = [:]
        for (rim, side) in sides where side.count == 1 {
            let p = corners[side.from], q = corners[side.to], r = corners[side.far]
            guard !sewn(p, q) else { continue }
            let along = SIMD2<Double>(q - p)
            guard simd_length(along) > 0 else { continue }
            var out = simd_normalize(SIMD2(along.y, -along.x))
            if simd_dot(out, SIMD2<Double>(r - p)) > 0 { out = -out }
            runs.append(Run(a: rim.a, b: rim.b, out: out))
            meeting[rim.a, default: []].append(out)
            meeting[rim.b, default: []].append(out)
        }
        let crease = cos(ExtrusionSpec.creaseAngle * .pi / 180)
        for run in runs {
            let base = UInt32(positions.count)
            for end in [run.a, run.b] {
                let i = Int(end)
                // The edge's flat way out, shared with the edge it meets here where the two turn gently, and carried
                // into the host's space by the host's two ways at this very place.
                var out = run.out
                if let others = meeting[end], others.count == 2 {
                    let sum = others[0] + others[1]
                    if simd_dot(others[0], others[1]) > crease, simd_length(sum) > 0 { out = simd_normalize(sum) }
                }
                let ways = loft.tangents(at: places[i])
                let carried = out.x * ways.around.vector - out.y * ways.along.vector
                let normal = SIMD3<Float>(simd_length(carried) > 1e-12 ? simd_normalize(carried) : outs[i])
                positions.append(positions[i])
                positions.append(SIMD3<Float>(feet[i] - outs[i] * Shell.sink))
                normals += [normal, normal]
                addresses += [addresses[i], addresses[i]]
            }
            indices += [base, base + 2, base + 3, base, base + 3, base + 1]
        }
        var low = SIMD3<Float>(repeating: .infinity), high = SIMD3<Float>(repeating: -.infinity)
        for p in positions {
            low = simd_min(low, p)
            high = simd_max(high, p)
        }
        bounds = (low, high)
        self.highest = highest
        mesh = SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses)
    }
}
