import Foundation
import simd
import LivenEngine

/// Where two surfaces meet: along each one's open border that comes within `reach` of the other, how far it stands off
/// the other and how far their normals turn there.
public struct Seam {
    public var surface: String
    public var other: String
    /// How near, member px, a border vertex must come to the other surface to be counted part of the seam.
    public var reach: Double
    /// How many border vertices, of both surfaces, the seam holds.
    public var vertices: Int
    /// The widest gap along the seam, member px; 0 for a seam of no vertices.
    public var widest: Double
    /// The sharpest turn between the two surfaces' normals along the seam, degrees.
    public var sharpest: Double
    /// The widest gaps, widest first, spaced as `Clearance.worst` is.
    public var gaps: [SurfacePlace]
    /// The sharpest turns, sharpest first, spaced.
    public var turns: [SurfacePlace]
}

extension SurfaceMeasures {
    /// The seam between `surface` and `other`: each one's border vertices, those on an edge of one triangle alone once
    /// corners at one place are joined, that stand within `reach` member px of the other surface, each read for its
    /// distance to the other and the turn between its normal and the other's at the nearest point. With a `sight`, a
    /// border vertex is counted only where it is seen.
    public static func seam(of surface: SurfaceReading.Surface, and other: SurfaceReading.Surface, reach: Double,
                            sight: SurfaceSight? = nil, rule: PlaceRule = .all) -> Seam {
        var found: [(place: (SIMD3<Double>, Int, SurfaceReading.Surface), gap: Double, turn: Double)] = []
        for (from, to) in [(surface, other), (other, surface)] {
            let rays = MeshRays(triangles: triangles(of: to))
            let scale = from.scale > 0 ? from.scale : 1
            for i in border(of: from) where sight?.sees(from.points[i]) ?? true && !rule.leaves(from.memberPoint(i)) {
                guard let near = rays.nearest(to: from.points[i]) else { continue }
                let gap = near.distance / scale
                guard gap <= reach else { continue }
                let k = near.triangle * 3
                let a = Int(to.indices[k]), b = Int(to.indices[k + 1]), c = Int(to.indices[k + 2])
                let w = barycentric(near.point, to.points[a], to.points[b], to.points[c])
                let n = w.x * to.normals[a] + w.y * to.normals[b] + w.z * to.normals[c]
                let l = simd_length(n)
                let turn = l > 1e-12 ? acos(max(-1, min(1, simd_dot(from.normals[i], n / l)))) * 180 / .pi : 0
                found.append(((from.memberPoint(i), i, from), gap, turn))
            }
        }
        func kept(_ order: [Int], _ value: (Int) -> Double) -> [SurfacePlace] {
            var kept: [SurfacePlace] = []
            let most = rule.limit(places)
            for k in order where most > 0 {
                let (m, i, on) = found[k].place
                if kept.contains(where: { simd_distance($0.member, m) < spacing }) { continue }
                let a = on.addresses[i]
                kept.append(SurfacePlace(surface: on.name, along: a.x, around: a.y, ring: on.ring(of: i), member: m, value: value(k)))
                if kept.count == most { break }
            }
            return kept
        }
        let byGap = found.indices.sorted { found[$0].gap > found[$1].gap }
        let byTurn = found.indices.sorted { found[$0].turn > found[$1].turn }
        return Seam(surface: surface.name, other: other.name, reach: reach, vertices: found.count,
                    widest: byGap.first.map { found[$0].gap } ?? 0, sharpest: byTurn.first.map { found[$0].turn } ?? 0,
                    gaps: kept(byGap) { found[$0].gap }, turns: kept(byTurn) { found[$0].turn })
    }

    /// A surface's triangles as three points each, in the order of its indices.
    static func triangles(of s: SurfaceReading.Surface) -> [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] {
        stride(from: 0, to: s.indices.count - 2, by: 3).map { k in
            (s.points[Int(s.indices[k])], s.points[Int(s.indices[k + 1])], s.points[Int(s.indices[k + 2])])
        }
    }

    /// The vertices on a surface's open border: the ends of each edge one triangle alone has, corners at one place
    /// joined, one vertex a place.
    static func border(of s: SurfaceReading.Surface) -> [Int] {
        let welded = weld(s.points)
        var count: [UInt64: Int] = [:]
        var ends: [UInt64: (Int, Int)] = [:]
        for k in stride(from: 0, to: s.indices.count - 2, by: 3) {
            let t = [Int(s.indices[k]), Int(s.indices[k + 1]), Int(s.indices[k + 2])]
            for (p, q) in [(t[0], t[1]), (t[1], t[2]), (t[2], t[0])] {
                let a = welded[p], b = welded[q]
                guard a != b else { continue }
                let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
                count[key, default: 0] += 1
                if ends[key] == nil { ends[key] = (p, q) }
            }
        }
        var seen = Set<Int>(), out: [Int] = []
        for (key, n) in count where n == 1 {
            let (p, q) = ends[key]!
            for v in [p, q] where seen.insert(welded[v]).inserted { out.append(v) }
        }
        return out.sorted()
    }

    /// What `liven measure` prints of a seam.
    public static func lines(_ s: Seam, perMM: Double? = nil) -> [String] {
        var lines = ["seam of \(s.surface) and \(s.other): \(s.vertices) border vertices within \(length(s.reach, perMM: perMM)), the widest gap \(length(s.widest, perMM: perMM)), the sharpest turn \(String(format: "%.1f", s.sharpest))°"]
        if !s.gaps.isEmpty { lines.append("  widest:") }
        lines += s.gaps.map { line($0, value: length($0.value, perMM: perMM) + " on \($0.surface)", perMM: perMM) }
        if !s.turns.isEmpty { lines.append("  sharpest:") }
        lines += s.turns.map { line($0, value: String(format: "%.1f°", $0.value) + " on \($0.surface)", perMM: perMM) }
        return lines
    }
}
