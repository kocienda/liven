import Foundation
import simd
import LivenEngine

/// A place on a surface where a measure found something: the surface's name, the address there, for a mesh of rings
/// in space its ring and place round as its member's `surface` function counts them, the point in its member's own
/// space and what the measure read there.
public struct SurfacePlace {
    public var surface: String
    /// The share from the surface's first ring to its last.
    public var along: Double
    /// Degrees round.
    public var around: Double
    /// For a mesh of rings in space, `along · (rows − 1)` and `round · around`, the `j` and `v` its function is
    /// written in.
    public var ring: (ring: Double, round: Double)?
    /// In its member's own space, px.
    public var member: SIMD3<Double>
    /// What the measure read here: a distance in member px, or an angle in degrees.
    public var value: Double
}

/// How far a surface stands off the surfaces under it.
public struct Clearance {
    public var surface: String
    public var over: [String]
    /// The thickness, member px, under which a vertex is counted.
    public var floor: Double
    /// How many vertices were measured.
    public var vertices: Int
    /// The least signed distance, member px: negative where an under-surface stands outside the surface.
    public var least: Double
    /// How many vertices stand nearer than `floor`.
    public var under: Int
    /// The worst places, least first, no two nearer than `SurfaceMeasures.spacing` member px.
    public var worst: [SurfacePlace]
}

/// Where a surface folds: its grid turning sharply between neighboring cells, and crossing itself.
public struct Folds {
    public var surface: String
    /// The turn, degrees, past which two neighboring cells are counted.
    public var angle: Double
    /// How many edges between two cells turn past `angle`.
    public var edges: Int
    /// The sharpest turn between two neighboring cells, degrees.
    public var sharpest: Double
    /// The sharpest turns past `angle`, sharpest first, spaced as `Clearance.worst` is.
    public var turns: [SurfacePlace]
    /// How many pairs of the surface's triangles that share no corner cross each other.
    public var crossings: Int
    /// Where the surface crosses itself, spaced.
    public var crossed: [SurfacePlace]
}

/// Which places a measure lists and counts: how many it lists, and spheres in the member's own space inside which no
/// place is listed or counted, so a surface's known places, which are no fault, leave its counts to the faults alone.
public struct PlaceRule {
    /// A sphere in the member's own space, px.
    public struct Sphere {
        public var at: SIMD3<Double>
        public var radius: Double
        public init(at: SIMD3<Double>, radius: Double) {
            self.at = at
            self.radius = radius
        }
    }
    /// How many places each measure lists; nil for each measure's own, `SurfaceMeasures.places` and for what shows
    /// through `SurfaceMeasures.showPlaces`.
    public var count: Int?
    public var except: [Sphere]
    public init(count: Int? = nil, except: [Sphere] = []) {
        self.count = count
        self.except = except
    }
    /// Every place, each measure listing its own number of them.
    public static let all = PlaceRule()

    /// Whether `member`, a point in the member's own space, is left out: inside one of the spheres.
    public func leaves(_ member: SIMD3<Double>) -> Bool {
        except.contains { simd_distance($0.at, member) <= $0.radius }
    }

    /// How many places a measure whose own number is `standard` lists.
    func limit(_ standard: Int) -> Int { count ?? standard }

    /// `seen`, a vertex's own sight or nil for all, with every vertex of `surface` this rule leaves out unseen; nil
    /// where nothing is left out and nothing was unseen.
    func kept(_ seen: [Bool]?, of surface: SurfaceReading.Surface) -> [Bool]? {
        guard !except.isEmpty else { return seen }
        return surface.points.indices.map { (seen?[$0] ?? true) && !leaves(surface.memberPoint($0)) }
    }
}

/// The measures `liven measure` prints over a `SurfaceReading`, each in its member's own px.
public enum SurfaceMeasures {
    /// How many places a measure reports.
    public static let places = 5
    /// How near, member px, two reported places may stand: a fault is one place, not every vertex of it.
    public static let spacing = 8.0

    /// For each vertex of `surface`, its signed distance to the nearest of the `over` surfaces, positive where it
    /// stands outside them and negative where one stands through it, the sign read off the under-surface's normal at
    /// the nearest point. With a `sight`, a vertex is counted only where it or that nearest point is seen.
    public static func clearance(of surface: SurfaceReading.Surface, over: [SurfaceReading.Surface], floor: Double,
                                 sight: SurfaceSight? = nil, rule: PlaceRule = .all) -> Clearance {
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
        var corners: [(SurfaceReading.Surface, UInt32, UInt32, UInt32)] = []
        for u in over {
            for k in stride(from: 0, to: u.indices.count - 2, by: 3) {
                let a = u.indices[k], b = u.indices[k + 1], c = u.indices[k + 2]
                triangles.append((u.points[Int(a)], u.points[Int(b)], u.points[Int(c)]))
                corners.append((u, a, b, c))
            }
        }
        let rays = MeshRays(triangles: triangles)
        let scale = surface.scale > 0 ? surface.scale : 1
        var values: [Double] = Array(repeating: .infinity, count: surface.points.count)
        for i in surface.points.indices {
            let p = surface.points[i]
            if rule.leaves(surface.memberPoint(i)) { continue }
            guard let near = rays.nearest(to: p) else { continue }
            if let sight, !sight.sees(p), !sight.sees(near.point) { continue }
            let (u, a, b, c) = corners[near.triangle]
            let w = barycentric(near.point, u.points[Int(a)], u.points[Int(b)], u.points[Int(c)])
            let n = w.x * u.normals[Int(a)] + w.y * u.normals[Int(b)] + w.z * u.normals[Int(c)]
            let side: Double = simd_dot(p - near.point, n) < 0 ? -1 : 1
            values[i] = side * near.distance / scale
        }
        let order = values.indices.filter { values[$0].isFinite }.sorted { values[$0] < values[$1] }
        return Clearance(surface: surface.name, over: over.map(\.name), floor: floor, vertices: order.count,
                         least: order.first.map { values[$0] } ?? .infinity,
                         under: order.lazy.filter { values[$0] < floor }.count,
                         worst: spaced(order.lazy.map { (surface.memberPoint($0), $0, values[$0]) }, on: surface, rule: rule))
    }

    /// The edges between two of `surface`'s triangles whose faces turn past `angle` degrees, its triangles joined
    /// where their corners stand at one place so a seam is no edge, and the pairs of its triangles that share no
    /// corner and cross. With `seen`, a vertex's own sight, an edge is counted only where the corner it is given at is
    /// seen, and a crossing likewise.
    public static func folds(of surface: SurfaceReading.Surface, angle: Double, seen: [Bool]? = nil, rule: PlaceRule = .all) -> Folds {
        let seen = rule.kept(seen, of: surface)
        let welded = weld(surface.points)
        let tris = stride(from: 0, to: surface.indices.count - 2, by: 3).map { k in
            (Int(surface.indices[k]), Int(surface.indices[k + 1]), Int(surface.indices[k + 2]))
        }
        let faces = tris.map { t -> SIMD3<Double>? in
            let n = simd_cross(surface.points[t.1] - surface.points[t.0], surface.points[t.2] - surface.points[t.0])
            let l = simd_length(n)
            return l > 1e-12 ? n / l : nil
        }
        // Each welded edge's first triangle and the corner it starts from, then each second triangle that meets it.
        var first: [UInt64: (Int, Int)] = [:]
        var turns: [(Double, Int)] = []
        var sharpest = 0.0
        for (f, t) in tris.enumerated() {
            guard let nf = faces[f] else { continue }
            for (p, q) in [(t.0, t.1), (t.1, t.2), (t.2, t.0)] {
                let a = welded[p], b = welded[q]
                guard a != b else { continue }
                let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
                if let (g, corner) = first[key] {
                    guard let ng = faces[g] else { continue }
                    guard seen?[corner] ?? true else { continue }
                    let turn = acos(max(-1, min(1, simd_dot(nf, ng)))) * 180 / .pi
                    sharpest = max(sharpest, turn)
                    if turn > angle { turns.append((turn, corner)) }
                } else {
                    first[key] = (f, p)
                }
            }
        }
        turns.sort { $0.0 > $1.0 }
        let crossings = crossingPairs(surface, tris: tris, welded: welded).filter { seen?[$0.corner] ?? true }
        return Folds(surface: surface.name, angle: angle, edges: turns.count, sharpest: sharpest,
                     turns: spaced(turns.lazy.map { (surface.memberPoint($0.1), $0.1, $0.0) }, on: surface, rule: rule),
                     crossings: crossings.count,
                     crossed: spaced(crossings.lazy.map { (surface.memberPoint(at: $0.point), $0.corner, 0) }, on: surface, rule: rule))
    }

    /// The vertices of `surface`, a mesh of rings in space, that stand at a whole ring and a whole place round inside
    /// `block`, one a place, by ring and then round. A surface drawn finer than written holds its written places among
    /// its vertices, and those between them are left out.
    public static func grid(of surface: SurfaceReading.Surface, block: GridBlock) throws -> [GridPoint] {
        guard let rings = surface.rings else { throw LivenError("--grid reads a mesh of rings in space, and `\(surface.name)` is not one") }
        guard block.rings.upperBound < rings.rows, block.round.upperBound <= rings.around else {
            throw LivenError("--grid's block passes `\(surface.name)`'s grid, rings 0..\(rings.rows - 1) and round 0..\(rings.around)")
        }
        if block.every {
            var seen = Set<SIMD2<Double>>(), all: [GridPoint] = []
            for i in surface.points.indices {
                guard let at = surface.ring(of: i), at.ring >= Double(block.rings.lowerBound) - 1e-6, at.ring <= Double(block.rings.upperBound) + 1e-6,
                      at.round >= Double(block.round.lowerBound) - 1e-6, at.round <= Double(block.round.upperBound) + 1e-6 else { continue }
                func snapped(_ v: Double) -> Double { abs(v - v.rounded()) < 1e-6 ? v.rounded() : v }
                let address = SIMD2(snapped(at.ring), snapped(at.round))
                let key = SIMD2((address.x * 1e6).rounded(), (address.y * 1e6).rounded())
                guard seen.insert(key).inserted else { continue }
                all.append(GridPoint(ring: Int(address.x.rounded()), round: Int(address.y.rounded()), at: address, member: surface.memberPoint(i)))
            }
            return all.sorted { ($0.at.x, $0.at.y) < ($1.at.x, $1.at.y) }
        }
        var found: [SIMD2<Int>: SIMD3<Double>] = [:]
        for i in surface.points.indices {
            guard let at = surface.ring(of: i) else { continue }
            let r = at.ring.rounded(), c = at.round.rounded()
            guard abs(at.ring - r) < 1e-6, abs(at.round - c) < 1e-6, block.rings.contains(Int(r)), block.round.contains(Int(c)) else { continue }
            let key = SIMD2(Int(r), Int(c))
            if found[key] == nil { found[key] = surface.memberPoint(i) }
        }
        return found.map { GridPoint(ring: $0.key.x, round: $0.key.y, at: SIMD2(Double($0.key.x), Double($0.key.y)), member: $0.value) }
            .sorted { ($0.ring, $0.round) < ($1.ring, $1.round) }
    }

    /// The lines `liven measure --grid` prints: a line a vertex, its ring, its place round and its member point in px,
    /// and in mm beside it with `perMM`.
    public static func lines(grid: [GridPoint], of surface: String, perMM: Double?) -> [String] {
        func point(_ p: SIMD3<Double>, _ unit: String) -> String { String(format: "%.2f, %.2f, %.2f ", p.x, p.y, p.z) + unit }
        return ["grid of \(surface): \(grid.count) vertices"] + grid.map { g in
            (g.at == SIMD2(Double(g.ring), Double(g.round)) ? "  ring \(g.ring) round \(g.round): " : String(format: "  ring %.4f round %.4f: ", g.at.x, g.at.y)) + point(g.member, "px") + (perMM.map { " (" + point(g.member / $0, "mm") + ")" } ?? "")
        }
    }

    /// The first of `found` that `rule` lists, `places` unless it says, each its member point, the vertex whose
    /// address it is given and its value, leaving out any within `spacing` of one kept and any `rule` leaves out.
    static func spaced<S: Sequence>(_ found: S, on surface: SurfaceReading.Surface, rule: PlaceRule = .all) -> [SurfacePlace] where S.Element == (SIMD3<Double>, Int, Double) {
        var kept: [SurfacePlace] = []
        let most = rule.limit(places)
        guard most > 0 else { return [] }
        for (m, i, value) in found {
            if rule.leaves(m) { continue }
            if kept.contains(where: { simd_distance($0.member, m) < spacing }) { continue }
            let a = surface.addresses[i]
            kept.append(SurfacePlace(surface: surface.name, along: a.x, around: a.y, ring: surface.ring(of: i), member: m, value: value))
            if kept.count == most { break }
        }
        return kept
    }

    /// `p`'s weights over triangle `a`, `b`, `c`, a point of its plane.
    static func barycentric(_ p: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> SIMD3<Double> {
        let v0 = b - a, v1 = c - a, v2 = p - a
        let d00 = simd_dot(v0, v0), d01 = simd_dot(v0, v1), d11 = simd_dot(v1, v1)
        let d20 = simd_dot(v2, v0), d21 = simd_dot(v2, v1)
        let den = d00 * d11 - d01 * d01
        guard abs(den) > 1e-18 else { return SIMD3(1, 0, 0) }
        let v = (d11 * d20 - d01 * d21) / den, w = (d00 * d21 - d01 * d20) / den
        return SIMD3(1 - v - w, v, w)
    }

    /// Each point's number among the places the points stand at, points within a ten-thousandth of a px one place.
    static func weld(_ points: [SIMD3<Double>]) -> [Int] {
        var ids: [SIMD3<Int64>: Int] = [:]
        return points.map { p in
            let key = SIMD3<Int64>((p * 1e4).rounded(.toNearestOrEven))
            if let id = ids[key] { return id }
            let id = ids.count
            ids[key] = id
            return id
        }
    }

    /// The pairs of triangles, sharing no corner, one of whose edges passes through the other, each with the point
    /// it passes through and a corner of the first to give its address; found through a uniform grid of the
    /// triangles' boxes.
    static func crossingPairs(_ surface: SurfaceReading.Surface, tris: [(Int, Int, Int)], welded: [Int]) -> [(point: SIMD3<Double>, corner: Int)] {
        guard !tris.isEmpty else { return [] }
        let pts = surface.points
        var lo = SIMD3(repeating: Double.infinity), hi = -lo, mean = 0.0
        for t in tris {
            for i in [t.0, t.1, t.2] { lo = simd_min(lo, pts[i]); hi = simd_max(hi, pts[i]) }
            mean += simd_reduce_max(simd_max(simd_max(pts[t.0], pts[t.1]), pts[t.2]) - simd_min(simd_min(pts[t.0], pts[t.1]), pts[t.2]))
        }
        let cell = max(mean / Double(tris.count) * 2, 1e-6)
        func cellOf(_ p: SIMD3<Double>) -> SIMD3<Int> { SIMD3<Int>(((p - lo) / cell).rounded(.down)) }
        var grid: [SIMD3<Int>: [Int]] = [:]
        for (f, t) in tris.enumerated() {
            let a = cellOf(simd_min(simd_min(pts[t.0], pts[t.1]), pts[t.2])), b = cellOf(simd_max(simd_max(pts[t.0], pts[t.1]), pts[t.2]))
            for z in a.z ... b.z { for y in a.y ... b.y { for x in a.x ... b.x { grid[SIMD3(x, y, z), default: []].append(f) } } }
        }
        var seen = Set<UInt64>()
        var found: [(key: UInt64, point: SIMD3<Double>, corner: Int)] = []
        for members in grid.values where members.count > 1 {
            for (k, f) in members.enumerated() {
                for g in members[(k + 1)...] {
                    let key = UInt64(min(f, g)) << 32 | UInt64(max(f, g))
                    guard !seen.contains(key) else { continue }
                    seen.insert(key)
                    let s = tris[f], t = tris[g]
                    let ws = [welded[s.0], welded[s.1], welded[s.2]]
                    if ws.contains(welded[t.0]) || ws.contains(welded[t.1]) || ws.contains(welded[t.2]) { continue }
                    if let hit = cross(s, t, pts) ?? cross(t, s, pts) { found.append((key, hit, s.0)) }
                }
            }
        }
        // In the order of the triangles' pairs, so a run reports the same crossings whatever order the grid's cells
        // were walked in.
        return found.sorted { $0.key < $1.key }.map { (point: $0.point, corner: $0.corner) }
    }

    /// Where an edge of triangle `s` passes through triangle `t`, edges and corners included, since surfaces sampled alike may cross along edges.
    static func cross(_ s: (Int, Int, Int), _ t: (Int, Int, Int), _ pts: [SIMD3<Double>]) -> SIMD3<Double>? {
        let a = pts[t.0], b = pts[t.1], c = pts[t.2]
        let e1 = b - a, e2 = c - a
        let eps = -1e-9
        for (p, q) in [(s.0, s.1), (s.1, s.2), (s.2, s.0)] {
            let o = pts[p], d = pts[q] - o
            let h = simd_cross(d, e2), det = simd_dot(e1, h)
            guard abs(det) > 1e-14 else { continue }
            let f = 1 / det, sv = o - a
            let u = f * simd_dot(sv, h)
            guard u >= eps, u <= 1 - eps else { continue }
            let qv = simd_cross(sv, e1)
            let v = f * simd_dot(d, qv)
            guard v >= eps, u + v <= 1 - eps else { continue }
            let along = f * simd_dot(e2, qv)
            if along >= eps, along <= 1 - eps { return o + d * along }
        }
        return nil
    }
}

extension SurfaceMeasures {
    /// A length in member px as `liven measure` writes it, with mm beside it where `perMM`, px a mm, is given.
    static func length(_ px: Double, perMM: Double?) -> String {
        let text = String(format: "%.2f px", px)
        guard let perMM, perMM > 0 else { return text }
        return text + String(format: " (%.2f mm)", px / perMM)
    }

    /// One place as a line: its value, its address, its ring for a mesh of rings in space, and its point in the
    /// member's space.
    static func line(_ place: SurfacePlace, value: String, perMM: Double?) -> String {
        var text = "  \(value) at along \(String(format: "%.3f", place.along)), \(String(format: "%.1f", place.around))°"
        if let r = place.ring { text += String(format: " (ring %.1f, round %.1f)", r.ring, r.round) }
        let m = place.member
        text += String(format: ", member [%.1f, %.1f, %.1f]", m.x, m.y, m.z)
        if let perMM, perMM > 0 { text += String(format: " = [%.2f, %.2f, %.2f] mm", m.x / perMM, m.y / perMM, m.z / perMM) }
        return text
    }

    /// What `liven measure` prints of a clearance.
    public static func lines(_ c: Clearance, perMM: Double? = nil) -> [String] {
        var lines = ["clearance of \(c.surface) over \(c.over.joined(separator: ", ")): least \(c.least.isFinite ? length(c.least, perMM: perMM) : "none"), \(c.under) of \(c.vertices) vertices under \(length(c.floor, perMM: perMM))"]
        lines += c.worst.map { line($0, value: length($0.value, perMM: perMM), perMM: perMM) }
        return lines
    }

    /// What `liven measure` prints of a surface's folds.
    public static func lines(_ f: Folds, perMM: Double? = nil) -> [String] {
        var lines = ["folds of \(f.surface): \(f.edges) edges turn past \(String(format: "%.0f", f.angle))°, the sharpest \(String(format: "%.1f", f.sharpest))°; \(f.crossings) crossings"]
        lines += f.turns.map { line($0, value: String(format: "%.1f°", $0.value), perMM: perMM) }
        if !f.crossed.isEmpty { lines.append("  crossing itself:") }
        lines += f.crossed.map { line($0, value: "crosses", perMM: perMM) }
        return lines
    }
}

extension SurfaceReading.Surface {
    /// A world point in its member's own space.
    public func memberPoint(at p: SIMD3<Double>) -> SIMD3<Double> {
        toMember.map { $0.moved(Point3(p)).vector } ?? p
    }
}

extension SurfaceReading {
    /// The surface `name` names: the one of that name, else the one whose name ends `/<name>`, the shape's own `id`
    /// in its member; refused with the names there are where none or several answer.
    public func surface(called name: String) throws -> Surface {
        if let s = surface(named: name) { return s }
        let ending = surfaces.filter { $0.name.hasSuffix("/" + name) }
        if ending.count == 1 { return ending[0] }
        let names = surfaces.map { "`\($0.name)`" }.joined(separator: ", ")
        if ending.isEmpty { throw LivenError("no surface is named `\(name)`: the surfaces drawn are \(names.isEmpty ? "none" : names)") }
        throw LivenError("`\(name)` names \(ending.count) surfaces, \(ending.map { "`\($0.name)`" }.joined(separator: ", ")): give the whole name")
    }
}
