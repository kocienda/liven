import CoreGraphics
import Foundation
import simd

/// A region of a lofted surface's own skin that a carrier carries, as written: where on its host it lies, its region as
/// a relief's is, how its edge falls over its lip, which of the surface's carriers carries it, and the open relief of
/// the same surface whose hole its edge may run along. A place inside the region past its lip goes wholly with its
/// carrier, a place in its lip goes partly, and a place outside it rests: its share is the fall a relief of the same
/// region, edge and lip stands at, at a rise of 1.
public struct CarriedRegionSpec: Hashable, Sendable {
    public var address: SurfaceAddress
    /// An area or a line with a width, flat about the address as a relief's.
    public var region: ReliefSpec.Region
    public var edge: ShellSpec.Edge
    /// The width from a free edge the share rises over: more than 0 for `taper` and `round`, unread for `wall`.
    public var lip: Double
    /// How far a flattened curve of the region may stand from the curve.
    public var tolerance: Double
    /// Which of the surface's carriers carries it, an index below `SurfaceBones.mostCarriers`.
    public var carrier: Int
    /// The index among the same spec's reliefs of an open one whose hole the region's edge may run through: the parts
    /// of its free edges that lie in that hole are no edge, so the region carries wholly right up to the hole's rim.
    public var seam: Int?

    public init(address: SurfaceAddress, region: ReliefSpec.Region, edge: ShellSpec.Edge = .taper, lip: Double, tolerance: Double, carrier: Int, seam: Int? = nil) {
        self.address = address
        self.region = region
        self.edge = edge
        self.lip = lip
        self.tolerance = tolerance
        self.carrier = carrier
        self.seam = seam
    }

    /// The bytes the spec holds.
    var heldBytes: Int {
        let elements: Int
        switch region {
        case let .area(e, _), let .line(e, _): elements = e.count
        }
        return MemoryLayout<CarriedRegionSpec>.stride + elements * MemoryLayout<ExtrusionSpec.Element>.stride
    }
}

extension SurfaceHeight {
    /// A carried region's share on `loft`, the ringed surface: the relief height of its region at a rise of 1, whose
    /// fall is the share. Given the `seam`'s height, the region's free edges are cut into pieces no longer than a
    /// quarter of the seam's hole and a piece whose middle lies in that hole is no free edge.
    package init(carried spec: CarriedRegionSpec, on loft: Loft, seam: SurfaceHeight?) throws {
        guard spec.carrier >= 0, spec.carrier < SurfaceBones.mostCarriers else {
            throw LivenError("a carried region's carrier is one of at most \(SurfaceBones.mostCarriers), and \(spec.carrier) is not")
        }
        if spec.edge != .wall {
            guard spec.lip.isFinite, spec.lip > 0 else { throw LivenError("a carried region's lip must be more than 0, not \(spec.lip)") }
        }
        let relief = ReliefSpec(address: spec.address, region: spec.region, rise: 1, edge: spec.edge, lip: spec.edge == .wall ? 0 : spec.lip,
                                tolerance: spec.tolerance)
        try self.init(relief: relief, on: loft)
        guard let seam, let edges = free else { return }
        let piece = max(seam.line != nil ? (seam.reach - seam.lip) / 2 : seam.lip, 0.25)
        var kept: [SegmentGrid.Segment] = []
        for (a, b) in edges.segments {
            let p = SIMD2(Double(a.x), Double(a.y)), q = SIMD2(Double(b.x), Double(b.y))
            let count = max(1, Int((simd_distance(p, q) / piece).rounded(.up)))
            for k in 0 ..< count {
                let s = p + (q - p) * (Double(k) / Double(count)), e = p + (q - p) * (Double(k + 1) / Double(count))
                let m = (s + e) / 2
                let host = SurfaceAddress(address.along - m.y / perShare, address.around + m.x / perDegree)
                if seam.past(at: host) < 0 { kept.append((CGPoint(x: s.x, y: s.y), CGPoint(x: e.x, y: e.y))) }
            }
        }
        free = kept.isEmpty ? nil : SegmentGrid(kept)
    }
}

extension Loft {
    /// Each address's shares of the carriers that carry the surface's regions: for each carrier the largest share any
    /// of its regions gives, the four largest carriers kept and divided by their sum where it is over 1. Nil for a
    /// surface that carries no region.
    package func carriedShares(_ addresses: [SIMD2<Float>]) -> [CarriedShare]? {
        guard !carriedHeights.isEmpty else { return nil }
        let carriers = spec.carried.map(\.carrier)
        let heights = carriedHeights
        func share(_ i: Int) -> CarriedShare {
            let a = SurfaceAddress(Double(addresses[i].x), Double(addresses[i].y))
            var best: [Int: Double] = [:]
            for (k, height) in heights.enumerated() {
                let s = height.riseShare(at: a)
                if s > 0 { best[carriers[k]] = max(best[carriers[k]] ?? 0, s) }
            }
            guard !best.isEmpty else { return .none }
            let top = best.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(CarriedShare.most)
            let total = top.reduce(0) { $0 + $1.value }
            let scale = total > 1 ? 1 / total : 1
            var out = CarriedShare.none
            for (slot, pair) in top.enumerated() {
                out.share[slot] = Float(pair.value * scale)
                out.index[slot] = UInt8(pair.key)
            }
            return out
        }
        let count = addresses.count
        guard count >= 4096 else { return (0 ..< count).map(share) }
        let run = 512, runs = (count + run - 1) / run
        return [CarriedShare](unsafeUninitializedCapacity: count) { buffer, filled in
            let base = buffer.baseAddress!
            DispatchQueue.concurrentPerform(iterations: runs) { k in
                for i in k * run ..< min(count, (k + 1) * run) { (base + i).initialize(to: share(i)) }
            }
            filled = count
        }
    }
}
