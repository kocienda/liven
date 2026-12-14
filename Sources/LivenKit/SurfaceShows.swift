import Foundation
import simd
import LivenEngine

/// What shows through a surface from the ways it is seen: the vertices of the surfaces under it that a view sees with
/// the surface behind them. It is clearance as a picture has it, and reads no normal, so an under-surface's open
/// border or back face cannot turn its sign.
public struct ShowsThrough {
    public var surface: String
    /// One under-surface's count.
    public struct Under {
        public var name: String
        /// How many of its vertices show in front of the surface from some way.
        public var count: Int
    }
    public var under: [Under]
    /// How many vertices show in all.
    public var count: Int
    /// How far in front of the surface the one farthest in front stands, member px.
    public var deepest: Double
    /// The places farthest in front, each on its own under-surface, spaced.
    public var worst: [SurfacePlace]
}

extension SurfaceMeasures {
    /// How far behind a vertex, member px, the surface is looked for where a measure gives no `depth`.
    public static let showDepth = 30.0
    /// How many places `shows` reports.
    public static let showPlaces = 12

    /// The vertices of `over` that `sight` sees from some way with `surface` behind them along that way, within
    /// `depth` member px of it.
    public static func shows(through surface: SurfaceReading.Surface, over: [SurfaceReading.Surface], sight: SurfaceSight, depth reach: Double = showDepth,
                             rule: PlaceRule = .all) -> ShowsThrough {
        let skin = MeshRays(triangles: triangles(of: surface))
        let scale = surface.scale > 0 ? surface.scale : 1
        var under: [ShowsThrough.Under] = []
        var found: [(SurfaceReading.Surface, Int, Double)] = []
        for u in over {
            var count = 0
            for i in u.points.indices {
                let p = u.points[i]
                if rule.leaves(u.memberPoint(i)) { continue }
                var depth: Double?
                for d in sight.ways {
                    guard sight.sees(p, along: d), let back = Ray(from: Point3(p - d * sight.offset), along: Direction3(-d)),
                          let hit = skin.farthestHit(back, within: reach * scale) else { continue }
                    depth = max(depth ?? 0, hit.distance / scale)
                }
                if let depth { count += 1; found.append((u, i, depth)) }
            }
            under.append(ShowsThrough.Under(name: u.name, count: count))
        }
        found.sort { $0.2 > $1.2 }
        var kept: [SurfacePlace] = []
        let most = rule.limit(showPlaces)
        for (u, i, depth) in found where most > 0 {
            let m = u.memberPoint(i)
            if kept.contains(where: { simd_distance($0.member, m) < spacing }) { continue }
            let a = u.addresses[i]
            kept.append(SurfacePlace(surface: u.name, along: a.x, around: a.y, ring: u.ring(of: i), member: m, value: depth))
            if kept.count == most { break }
        }
        return ShowsThrough(surface: surface.name, under: under, count: found.count, deepest: found.first?.2 ?? 0, worst: kept)
    }

    /// The lines `liven measure` prints of what shows through.
    public static func lines(_ s: ShowsThrough, perMM: Double?) -> [String] {
        let by = s.under.filter { $0.count > 0 }.map { "\($0.name) \($0.count)" }.joined(separator: ", ")
        var lines = ["shows through \(s.surface): \(s.count) vertices" + (by.isEmpty ? "" : " (\(by)), the farthest \(length(s.deepest, perMM: perMM)) in front")]
        for p in s.worst {
            lines.append(line(p, value: "\(length(p.value, perMM: perMM)) in front, \(p.surface)", perMM: perMM))
        }
        return lines
    }
}

extension SurfaceSight {
    /// Whether `p`, a point in the world, is seen from the way `d`.
    func sees(_ p: SIMD3<Double>, along d: SIMD3<Double>) -> Bool {
        guard let rays, let ray = Ray(from: Point3(p + d * offset), along: Direction3(d)) else { return rays == nil }
        return rays.farthestHit(ray) == nil
    }
}
