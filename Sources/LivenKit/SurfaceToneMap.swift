import Foundation
import simd
import LivenEngine

/// What a measure file's `[map]` asks: the way the band is seen from and the box it is read over, both in the member's
/// own space, the step its numbers are read at, the size past which a turn of the edge is a tongue and how many
/// characters wide its picture is printed.
public struct ToneMapSpec {
    /// The way toward the viewer, x right, y up and z toward the viewer.
    public var from: SIMD3<Double>
    /// Two corners of the box, member px.
    public var box: (SIMD3<Double>, SIMD3<Double>)
    /// The distance between two rays the numbers are read from, member px across the view.
    public var step = ToneMapSpec.standardStep
    /// How far, member px, a stretch of edge must stray from a smooth curve to count as a tongue.
    public var tongue = ToneMapSpec.standardTongue
    /// How many characters wide the printed picture is.
    public var columns = 64

    /// The step the numbers are read at unless a file says, settled on the fixture band (`measure-tube.toml` with
    /// `rag`): its ragged band's tongue count held at 0.5, 1 and 2 px and fell at 4, and this is a step finer than the
    /// coarsest that held, for margin.
    public static let standardStep = 1.0
    /// The stray, member px, past which a stretch of tone edge is a tongue unless a file says, settled on the same
    /// band: at 1.5 its count held across those steps, where at 0.5 and 1 it moved with the step.
    public static let standardTongue = 1.5

    public init(from: SIMD3<Double>, box: (SIMD3<Double>, SIMD3<Double>)) {
        self.from = from
        self.box = box
    }
}

/// A band of shade read from one view over a box: a picture of its tones as text, and the numbers of its edges and
/// islands read from rays at a finer step, every length across the view in member px.
public struct ToneMap {
    public var spec: ToneMapSpec
    /// The surfaces whose tones are drawn as digits, the measured one first.
    public var surfaces: [String]
    /// The picture, a row a line from the top, each character the tone of the named surface seen there, `+` its
    /// shine, `#` any other surface and a blank none.
    public var rows: [String]
    /// How far across, member px, one character of the picture stands for.
    public var cell: Double
    /// Each run of tone edge at least a window long, roughest on average first, as many as the places listed.
    public var edges: [MapEdge]
    /// How many runs of tone edge were read, all told.
    public var runs: Int
    /// The length of every run with a stray read, and their mean stray, each counting by its length.
    public var edgeLength: Double
    public var meanStray: Double
    /// The most any edge strays.
    public var worst: Double
    /// How many tongues the edges hold.
    public var tongues: Int
    /// How many pieces of one tone of a named surface, not touching the box's border, are smaller than the area.
    public var islands: Int
    public var area: Double
}

/// One run of tone edge in a tone map: its surface, its length across the view, its mean and its largest stray from a
/// smooth curve, its tongues, and the member point seen where it strays most.
public struct MapEdge {
    public var surface: String
    public var length: Double
    public var mean: Double
    public var worst: Double
    public var tongues: Int
    public var member: SIMD3<Double>
}

extension SurfaceMeasures {
    /// The tone map of `named`, the measured surface first, from `spec.from` over `spec.box`: rays toward the viewer
    /// through `reading`'s surfaces, art aside, each meeting the nearest surface to the viewer, toned there by its
    /// painter's rule from its normal blended across the triangle met (`SurfaceTone`). A tone edge is read where the
    /// rays meet one named surface on both sides of it; where two surfaces meet, the line between them is no edge.
    public static func toneMap(_ reading: SurfaceReading, named: [SurfaceReading.Surface], spec: ToneMapSpec, light given: SIMD3<Double>?,
                               window: Double, area: Double, rule: PlaceRule = .all) -> ToneMap {
        let measured = named[0]
        let view = MapView(spec)
        let caster = MapCaster(reading, measured: measured, named: named, light: given, toward: view.w)
        // The picture: characters about twice as tall as wide.
        let cell = view.width / Double(max(spec.columns, 1))
        let across = max(Int((view.width / cell).rounded()), 1), down = max(Int((view.height / (2 * cell)).rounded()), 1)
        let pictureHits = Cores.each(down, workers: Cores.workers) { r in
            (0 ..< across).map { c in caster.hit(view.member(u: view.u0 + (Double(c) + 0.5) * cell, v: view.v1 - (Double(r) + 0.5) * 2 * cell)) }
        }
        let rows = pictureHits.map { row in String(row.map { caster.character($0) }) }
        // The numbers, at the finer step.
        let step = spec.step
        let nu = max(Int((view.width / step).rounded(.up)) + 1, 2), nv = max(Int((view.height / step).rounded(.up)) + 1, 2)
        let grid = Cores.each(nv, workers: Cores.workers) { j in
            (0 ..< nu).map { i in caster.hit(view.member(u: view.u0 + Double(i) * step, v: view.v0 + Double(j) * step)) }
        }.flatMap { $0 }
        let flat = { (i: Int) in SIMD3(view.u0 + Double(i % nu) * step, view.v0 + Double(i / nu) * step, 0) }
        var tris: [(Int, Int, Int)] = []
        for j in 0 ..< nv - 1 {
            for i in 0 ..< nu - 1 {
                let a = j * nu + i, b = a + 1, c = a + nu + 1, d = a + nu
                tris.append((a, b, c))
                tris.append((a, c, d))
            }
        }
        var edges: [MapEdge] = [], weighted = 0.0, total = 0.0, worst = 0.0, tongues = 0, count = 0
        for (k, surface) in named.enumerated() {
            let mine = grid.map { $0?.surface == k }
            let dots = grid.map { $0?.dot ?? 0 }, sunk = grid.map { $0?.sunk ?? 0 }
            let inside = tris.filter { mine[$0.0] && mine[$0.1] && mine[$0.2] }
            for field in toneFields(surface.tone, dots: dots, sunk: surface.sunk == nil ? nil : sunk) {
                for level in field.levels {
                    for run in levelRuns(inside, field: field.field, level: level, point: flat) {
                        count += 1
                        let points = run.map(\.point)
                        let strays = chainStrays(points, window: window)
                        guard let most = strays.max(by: { $0.1 < $1.1 }) else { continue }
                        let length = zip(points, points.dropFirst()).reduce(0.0) { $0 + simd_distance($1.0, $1.1) }
                        let mean = strays.reduce(0.0) { $0 + $1.1 } / Double(strays.count)
                        let turns = tongueCount(points, strays: strays, size: spec.tongue, window: window)
                        weighted += mean * length
                        total += length
                        worst = max(worst, most.1)
                        tongues += turns
                        let member = grid[run[most.0].corner]?.member ?? view.member(u: points[most.0].x, v: points[most.0].y)
                        guard length >= window, !rule.leaves(member) else { continue }
                        edges.append(MapEdge(surface: surface.name, length: length, mean: mean, worst: most.1, tongues: turns, member: member))
                    }
                }
            }
        }
        edges.sort { $0.mean > $1.mean }
        let islands = mapIslands(grid, nu: nu, nv: nv, area: area / (step * step))
        return ToneMap(spec: spec, surfaces: named.map(\.name), rows: rows, cell: cell, edges: Array(edges.prefix(rule.limit(places))), runs: count,
                       edgeLength: total, meanStray: total > 0 ? weighted / total : 0, worst: worst, tongues: tongues, islands: islands, area: area)
    }

    /// How many tongues a run holds: stretches of it that stray more than `size` from the smooth curve, `strays` each
    /// point's by its index, two stretches less than half a window apart along the run counting as one.
    static func tongueCount(_ run: [SIMD3<Double>], strays: [(Int, Double)], size: Double, window: Double) -> Int {
        guard run.count >= 2, size > 0 else { return 0 }
        var s = [0.0]
        for k in 1 ..< run.count { s.append(s[k - 1] + simd_distance(run[k], run[k - 1])) }
        var count = 0, firstOut = Double.infinity, lastOut = -Double.infinity
        for (i, stray) in strays.sorted(by: { $0.0 < $1.0 }) where stray > size {
            if s[i] - lastOut > window / 2 { count += 1 }
            firstOut = min(firstOut, s[i])
            lastOut = s[i]
        }
        // A closed run's stretch that crosses where the loop was begun is one tongue, not two.
        if count >= 2, run.first == run.last, firstOut + (s.last! - lastOut) <= window / 2 { count -= 1 }
        return count
    }

    /// Where `field` crosses `level` through `tris`, as runs of points: each crossed edge's point by `point` of its
    /// lesser end moved toward the greater, joined across triangles; each point with the corner of its edge its field
    /// is read from. A loop's first point is its last again.
    static func levelRuns(_ tris: [(Int, Int, Int)], field: [Double], level: Double, point: (Int) -> SIMD3<Double>) -> [[(point: SIMD3<Double>, corner: Int)]] {
        var points: [UInt64: (SIMD3<Double>, Int)] = [:]
        var links: [UInt64: [UInt64]] = [:]
        for t in tris {
            var crossed: [UInt64] = []
            for (p, q) in [(t.0, t.1), (t.1, t.2), (t.2, t.0)] {
                let fp = field[p] - level, fq = field[q] - level
                guard (fp < 0) != (fq < 0) else { continue }
                let key = UInt64(min(p, q)) << 32 | UInt64(max(p, q))
                if points[key] == nil {
                    let s = fp / (fp - fq)
                    points[key] = (point(p) + (point(q) - point(p)) * s, abs(fp) <= abs(fq) ? p : q)
                }
                crossed.append(key)
            }
            if crossed.count == 2 {
                links[crossed[0], default: []].append(crossed[1])
                links[crossed[1], default: []].append(crossed[0])
            }
        }
        var seen = Set<UInt64>(), runs: [[(point: SIMD3<Double>, corner: Int)]] = []
        let starts = links.keys.filter { links[$0]?.count == 1 }.sorted() + links.keys.filter { links[$0]?.count != 1 }.sorted()
        for start in starts where !seen.contains(start) {
            var run: [UInt64] = [start]
            seen.insert(start)
            var at = start
            while let next = links[at]?.first(where: { !seen.contains($0) }) {
                seen.insert(next)
                run.append(next)
                at = next
            }
            if run.count >= 3, links[at]?.contains(start) == true { run.append(start) }
            if run.count >= 2 { runs.append(run.compactMap { points[$0].map { (point: $0.0, corner: $0.1) } }) }
        }
        return runs
    }

    /// How many pieces of one tone of one named surface are smaller than `area` cells and touch no border of the grid.
    static func mapIslands(_ grid: [MapHit?], nu: Int, nv: Int, area: Double) -> Int {
        func label(_ i: Int) -> SIMD2<Int>? { grid[i].map { SIMD2($0.surface, $0.tone) } }
        var done = [Bool](repeating: false, count: grid.count), count = 0
        for start in grid.indices where !done[start] {
            guard let mine = label(start) else { done[start] = true; continue }
            var stack = [start], size = 0, border = false
            done[start] = true
            while let p = stack.popLast() {
                size += 1
                let i = p % nu, j = p / nu
                if i == 0 || j == 0 || i == nu - 1 || j == nv - 1 { border = true }
                for (di, dj) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let a = i + di, b = j + dj
                    guard a >= 0, b >= 0, a < nu, b < nv else { continue }
                    let q = b * nu + a
                    if !done[q], label(q) == mine { done[q] = true; stack.append(q) }
                }
            }
            if !border, Double(size) < area { count += 1 }
        }
        return count
    }

    /// What `liven measure` prints of a tone map.
    public static func lines(_ m: ToneMap, perMM: Double? = nil) -> [String] {
        func p(_ v: SIMD3<Double>) -> String { String(format: "[%g, %g, %g]", v.x, v.y, v.z) }
        var lines = ["tone map of \(m.surfaces.joined(separator: " and ")) from \(p(m.spec.from)) over \(p(m.spec.box.0))..\(p(m.spec.box.1)), "
                     + String(format: "a character %.2f px across", m.cell) + ": digits the tones, + the shine, # another surface, blank none"]
        lines += m.rows.map { "|\($0)|" }
        lines.append("band in the map at \(length(m.spec.step, perMM: perMM)): \(m.runs) runs of tone edge, \(length(m.edgeLength, perMM: perMM)) of edge straying "
                     + "\(length(m.meanStray, perMM: perMM)) on average and \(length(m.worst, perMM: perMM)) at most; \(m.tongues) tongues past "
                     + "\(length(m.spec.tongue, perMM: perMM)); \(m.islands) islands under " + String(format: "%.0f px²", m.area))
        lines += m.edges.map { e in
            "  \(e.surface): mean \(length(e.mean, perMM: perMM)), worst \(length(e.worst, perMM: perMM)) over \(length(e.length, perMM: perMM)), "
                + "\(e.tongues) tongues, at member " + String(format: "[%.1f, %.1f, %.1f]", e.member.x, e.member.y, e.member.z)
        }
        return lines
    }
}

/// What a ray of a tone map meets: which named surface, by its place in the list, or -1 for another; its tone, -1 for
/// the shine; its normal's dot with the light and how far it is sunk; and the point met in the member's space.
struct MapHit {
    var surface: Int
    var tone: Int
    var dot: Double
    var sunk: Double
    var member: SIMD3<Double>
}

/// A tone map's view: its axes in the member's space, `u` across to the right and `v` up as the viewer sees them,
/// `w` toward the viewer, and the box's extent on each.
struct MapView {
    let u: SIMD3<Double>, v: SIMD3<Double>, w: SIMD3<Double>
    let u0: Double, u1: Double, v0: Double, v1: Double, w0: Double

    init(_ spec: ToneMapSpec) {
        let toward = simd_normalize(spec.from)
        let up = abs(toward.y) > 0.99 ? SIMD3<Double>(0, 0, -1) : SIMD3<Double>(0, 1, 0)
        let across = simd_normalize(simd_cross(up, toward)), upward = simd_cross(toward, across)
        (u, v, w) = (across, upward, toward)
        let (a, b) = spec.box
        let corners = (0 ..< 8).map { k in SIMD3(k & 1 == 0 ? a.x : b.x, k & 2 == 0 ? a.y : b.y, k & 4 == 0 ? a.z : b.z) }
        let us = corners.map { simd_dot($0, across) }, vs = corners.map { simd_dot($0, upward) }, ws = corners.map { simd_dot($0, toward) }
        u0 = us.min()!; u1 = us.max()!; v0 = vs.min()!; v1 = vs.max()!; w0 = ws.min()!
    }

    var width: Double { max(u1 - u0, 1e-6) }
    var height: Double { max(v1 - v0, 1e-6) }

    /// The member point at `u`, `v` on the box's back plane, where each ray starts.
    func member(u a: Double, v b: Double) -> SIMD3<Double> { u * a + v * b + w * w0 }
}

/// The rays of a tone map: every surface but art, each triangle remembered with its surface and corners.
struct MapCaster {
    let rays: MeshRays
    let owners: [(surface: Int, a: Int, b: Int, c: Int)]
    let surfaces: [SurfaceReading.Surface]
    /// Each surface's place among the named, or -1.
    let names: [Int]
    let lights: [SIMD3<Double>]
    let toWorld: Transform3?
    let toMember: Transform3?
    let way: SIMD3<Double>

    init(_ reading: SurfaceReading, measured: SurfaceReading.Surface, named: [SurfaceReading.Surface], light given: SIMD3<Double>?, toward w: SIMD3<Double>) {
        surfaces = reading.surfaces.filter { $0.kind != "art" }
        names = surfaces.map { s in named.firstIndex { $0.name == s.name } ?? -1 }
        lights = surfaces.map { s in given.map { simd_length($0) > 0 ? simd_normalize($0) : SIMD3(0, 0, 1) } ?? s.light }
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = [], owners: [(surface: Int, a: Int, b: Int, c: Int)] = []
        for (k, s) in surfaces.enumerated() {
            for t in stride(from: 0, to: s.indices.count - 2, by: 3) {
                let a = Int(s.indices[t]), b = Int(s.indices[t + 1]), c = Int(s.indices[t + 2])
                triangles.append((s.points[a], s.points[b], s.points[c]))
                owners.append((k, a, b, c))
            }
        }
        rays = MeshRays(triangles: triangles)
        self.owners = owners
        toMember = measured.toMember
        toWorld = measured.toMember?.inverse
        way = w
    }

    /// What the ray from `start`, a member point behind the box, toward the viewer meets nearest the viewer.
    func hit(_ start: SIMD3<Double>) -> MapHit? {
        let o = toWorld.map { $0.moved(Point3(start)).vector } ?? start
        let d = toWorld.map { $0.applied(to: Direction3(way)).vector } ?? way
        guard let ray = Ray(from: Point3(o), along: Direction3(d)), let met = rays.farthestHit(ray) else { return nil }
        let p = ray.point(at: met.distance).vector
        let owner = owners[met.triangle], s = surfaces[owner.surface]
        let pa = s.points[owner.a], pb = s.points[owner.b], pc = s.points[owner.c]
        let n = simd_cross(pb - pa, pc - pa), area = simd_length_squared(n)
        var weights = SIMD3<Double>(1, 1, 1) / 3
        if area > 0 {
            let wa = simd_dot(simd_cross(pc - pb, p - pb), n) / area, wb = simd_dot(simd_cross(pa - pc, p - pc), n) / area
            weights = SIMD3(wa, wb, 1 - wa - wb)
        }
        let normal = s.normals[owner.a] * weights.x + s.normals[owner.b] * weights.y + s.normals[owner.c] * weights.z
        let unit = simd_length(normal) > 0 ? simd_normalize(normal) : s.normals[owner.a]
        let sunk = s.sunk.map { $0[owner.a] * weights.x + $0[owner.b] * weights.y + $0[owner.c] * weights.z } ?? 0
        let dot = simd_dot(unit, lights[owner.surface])
        let member = toMember.map { $0.moved(Point3(p)).vector } ?? p
        return MapHit(surface: names[owner.surface], tone: s.tone.tone(dot: dot, sunk: sunk) ?? -1, dot: dot, sunk: sunk, member: member)
    }

    /// The character the picture draws for a ray.
    func character(_ hit: MapHit?) -> Character {
        guard let hit else { return " " }
        guard hit.surface >= 0 else { return "#" }
        return hit.tone < 0 ? "+" : Character(String(min(hit.tone, 9)))
    }
}
