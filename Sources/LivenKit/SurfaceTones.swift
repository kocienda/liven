import Foundation
import simd
import LivenEngine

/// How a surface's tones lie under a light: each vertex's tone by the painter's own rule (`SurfaceTone`), the islands
/// of a tone smaller than an area, and how far each tone edge strays from a smooth curve.
public struct Tones {
    public var surface: String
    /// The unit way toward the light, in the world.
    public var light: SIMD3<Double>
    /// The area, member px², under which an island of one tone is counted.
    public var area: Double
    /// The length, member px, of edge a smooth curve is fitted over.
    public var window: Double
    /// How many vertices are in each tone, the shine first where there is one: `[tone: count]`, the shine as -1.
    public var counts: [Int: Int]
    /// How many islands of one tone are smaller than `area`.
    public var islands: Int
    /// The smallest islands, smallest first, each its area in member px² at the vertex nearest its middle.
    public var small: [SurfacePlace]
    /// How many runs of tone edge were read, and the most any strays from a smooth curve, member px.
    public var edges: Int
    public var roughest: Double
    /// Where the edges stray most, most first, each by how far.
    public var rough: [SurfacePlace]
    /// The runs of tone edge with a stray read and at least `window` of it seen, roughest on average first, as many
    /// as the places listed: each its length, its mean and its largest stray, and the place of the largest. A band
    /// with ten tongues reads rougher here than one with one tongue of the same size, which `roughest` cannot tell
    /// apart.
    public var runs: [ToneEdge] = []
    /// The mean stray over every run with a stray read, each run counting by its length, member px; 0 with none.
    public var meanStray: Double = 0
    /// The length of every run with a stray read, member px, counting only what is seen.
    public var edgeLength: Double = 0
}

/// One run of tone edge: how long it is, member px, counting only what is seen, and how far its points stray from a
/// smooth curve, on average and at most, with the place it strays most.
public struct ToneEdge {
    public var length: Double
    public var mean: Double
    public var worst: Double
    public var place: SurfacePlace
}

extension SurfaceMeasures {
    /// The tones of `surface` under `light`, the world's way toward it, or its own light where none is given. With
    /// `seen`, a vertex's own sight, only what is seen is counted: a vertex's tone, an island with a vertex seen, a
    /// tone edge with a corner seen and a stray where its corner is.
    public static func tones(of surface: SurfaceReading.Surface, light given: SIMD3<Double>? = nil, area: Double, window: Double,
                             seen: [Bool]? = nil, rule: PlaceRule = .all) -> Tones {
        let seen = rule.kept(seen, of: surface), placeRule = rule
        let light = given.map { simd_length($0) > 0 ? simd_normalize($0) : SIMD3(0, 0, 1) } ?? surface.light
        let rule = surface.tone
        let n = surface.points.count
        let sunk = surface.sunk
        let dots = (0 ..< n).map { simd_dot(surface.normals[$0], light) }
        let tone = (0 ..< n).map { rule.tone(dot: dots[$0], sunk: sunk?[$0] ?? 0) ?? -1 }
        var counts: [Int: Int] = [:]
        for (i, t) in tone.enumerated() where seen?[i] ?? true { counts[t, default: 0] += 1 }
        let welded = weld(surface.points)
        let tris = stride(from: 0, to: surface.indices.count - 2, by: 3).map {
            (Int(surface.indices[$0]), Int(surface.indices[$0 + 1]), Int(surface.indices[$0 + 2]))
        }
        let scale = surface.scale > 0 ? surface.scale : 1
        let (islands, small) = toneIslands(surface, tone: tone, welded: welded, tris: tris, area: area * scale * scale, seen: seen, rule: placeRule)
        let chains = toneFields(rule, dots: dots, sunk: sunk)
            .flatMap { toneEdges(surface, field: $0.field, levels: $0.levels, welded: welded, tris: tris) }
            .filter { chain in seen.map { s in chain.contains { s[$0.corner] } } ?? true }
        var strays: [(Double, SIMD3<Double>, Int)] = []
        var runs: [(edge: ToneEdge, sum: Double)] = []
        for chain in chains {
            let member = chain.map { (surface.memberPoint(at: $0.point), $0.corner) }
            let mine = chainStrays(member.map(\.0), window: window).map { ($0.1, member[$0.0].0, member[$0.0].1) }
                .filter { seen?[$0.2] ?? true }
            strays += mine
            guard let most = mine.max(by: { $0.0 < $1.0 }) else { continue }
            let length = zip(member, member.dropFirst()).reduce(0.0) { sum, pair in
                seen.map { $0[pair.0.1] && $0[pair.1.1] } ?? true ? sum + simd_distance(pair.0.0, pair.1.0) : sum
            }
            let mean = mine.reduce(0.0) { $0 + $1.0 } / Double(mine.count)
            let a = surface.addresses[most.2]
            let place = SurfacePlace(surface: surface.name, along: a.x, around: a.y, ring: surface.ring(of: most.2), member: most.1, value: most.0)
            runs.append((ToneEdge(length: length, mean: mean, worst: most.0, place: place), mean * length))
        }
        strays.sort { $0.0 > $1.0 }
        runs.sort { $0.edge.mean > $1.edge.mean }
        let total = runs.reduce(0.0) { $0 + $1.edge.length }
        // A run of which less than a window is seen is too short to say how it lies, and is not listed.
        let listed = runs.lazy.map(\.edge).filter { $0.length >= window && !placeRule.leaves($0.place.member) }.prefix(placeRule.limit(places))
        return Tones(surface: surface.name, light: light, area: area, window: window, counts: counts, islands: islands, small: small,
                     edges: chains.count, roughest: strays.first?.0 ?? 0,
                     rough: spaced(strays.lazy.map { ($0.1, $0.2, $0.0) }, on: surface, rule: placeRule),
                     runs: Array(listed), meanStray: total > 0 ? runs.reduce(0.0) { $0 + $1.sum } / total : 0, edgeLength: total)
    }

    /// A smooth field over the surface whose whole numbers are its tone edges: an edge between tone `k` and `k + 1`
    /// where it is `k`, and the shine's edge where it is the shine's level. As `SurfaceTone.place` steps it. A mesh that
    /// is `shaded` is read as though the light reached all of it: where another surface shades it is said by the
    /// light's picture, which only the painter draws, so its cast step's edges are read from the picture and never here.
    static func toneField(_ rule: SurfaceTone, dot d: Double, sunk: Double) -> Double {
        guard rule.toned else { return 0 }
        let span = (rule.threshold + 1) / Double(max(rule.tones, 2) - 1)
        return (span > 0 ? (rule.threshold - d) / span : (d > rule.threshold ? -1 : 1)) + (rule.hollow != 0 ? max(sunk, 0) : 0)
    }

    /// The fields whose crossings of their levels are a surface's tone edges, each vertex's value with the levels. One
    /// field where the surface tones no hollow, or blends its tones and so adds how far it is sunk to its place on the
    /// ramp; for one stepped through its hollows, the light's field and how far it is sunk apart, since the painter adds
    /// the whole hollows to the light's step (`SurfaceTone.place`) and their sum crosses no level where a tone changes.
    static func toneFields(_ rule: SurfaceTone, dots: [Double], sunk: [Double]?) -> [(field: [Double], levels: [Double])] {
        let sunkAt = { (i: Int) in sunk?[i] ?? 0 }
        guard rule.toned, rule.hollow != 0, !rule.smooth else {
            return [(dots.indices.map { toneField(rule, dot: dots[$0], sunk: sunkAt($0)) }, toneLevels(rule))]
        }
        var light = rule
        light.hollow = 0
        let most = max(rule.hollow - 1, max(rule.tones, 2) - 1)
        return [(dots.indices.map { toneField(light, dot: dots[$0], sunk: 0) }, toneLevels(light)),
                (dots.indices.map { max(sunkAt($0), 0) }, (1 ... most).map(Double.init))]
    }

    /// The field's levels that are tone edges: each between two tones the ramp holds, and the shine's.
    static func toneLevels(_ rule: SurfaceTone) -> [Double] {
        guard rule.toned else { return [] }
        let last = max(rule.tones, 2) - 1, most = rule.hollow != 0 ? max(rule.hollow - 1, last) : last
        // A surface that starts `start` tones down its ramp is held at its last tone past the light's edge
        // `last - start`, so the light's edges past that one are no edges; a blended surface that tones its hollows
        // adds how far it is sunk past that hold, and keeps every level.
        let held = rule.hollow == 0 ? last - rule.start : most
        var levels = (0 ..< min(most, max(held, 0))).map(Double.init)
        if rule.shineEdge <= 1 { levels.append(toneField(rule, dot: rule.shineEdge, sunk: 0)) }
        return levels
    }

    /// The pieces of the surface each in one tone, welded across seams, and those smaller than `area` world px²:
    /// their count and the smallest, each at the vertex nearest its middle with its area in member px².
    static func toneIslands(_ surface: SurfaceReading.Surface, tone: [Int], welded: [Int], tris: [(Int, Int, Int)], area: Double,
                            seen: [Bool]? = nil, rule: PlaceRule = .all) -> (Int, [SurfacePlace]) {
        let places = (welded.max() ?? -1) + 1
        var parent = Array(0 ..< places)
        func root(_ i: Int) -> Int {
            var i = i
            while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }
            return i
        }
        // A welded place takes the tone of its first vertex; vertices at one place are one point of the surface.
        var placeTone = Array(repeating: Int.min, count: places), placeVertex = Array(repeating: 0, count: places)
        for i in tone.indices where placeTone[welded[i]] == Int.min { placeTone[welded[i]] = tone[i]; placeVertex[welded[i]] = i }
        for t in tris {
            for (p, q) in [(t.0, t.1), (t.1, t.2), (t.2, t.0)] {
                let a = welded[p], b = welded[q]
                if placeTone[a] == placeTone[b] { let ra = root(a), rb = root(b); if ra != rb { parent[ra] = rb } }
            }
        }
        var size: [Int: Double] = [:], sum: [Int: SIMD3<Double>] = [:], weight: [Int: Double] = [:]
        for t in tris {
            let pa = surface.points[t.0], pb = surface.points[t.1], pc = surface.points[t.2]
            let third = simd_length(simd_cross(pb - pa, pc - pa)) / 6
            for i in [t.0, t.1, t.2] {
                let r = root(welded[i])
                size[r, default: 0] += third
                sum[r, default: .zero] += surface.points[i] * third
                weight[r, default: 0] += third
            }
        }
        let scale = surface.scale > 0 ? surface.scale : 1
        var shown: Set<Int>?
        if let seen { shown = Set(welded.indices.lazy.filter { seen[$0] }.map { root(welded[$0]) }) }
        let smallOnes = size.filter { $0.value < area && shown?.contains($0.key) ?? true }.sorted { $0.value < $1.value }
        var found: [(SIMD3<Double>, Int, Double)] = []
        for (r, a) in smallOnes.prefix(64) {
            let middle = (sum[r] ?? .zero) / max(weight[r] ?? 1, 1e-12)
            var best = placeVertex[r], bestDistance = Double.infinity
            for i in welded.indices where root(welded[i]) == r {
                let d = simd_distance(surface.points[i], middle)
                if d < bestDistance { bestDistance = d; best = i }
            }
            found.append((surface.memberPoint(best), best, a / (scale * scale)))
        }
        return (smallOnes.count, spaced(found, on: surface, rule: rule))
    }

    /// Each tone edge as runs of points, by marching the field's levels through the surface's triangles: each
    /// crossing on a welded edge one point, joined across triangles into runs, each point with a corner of its edge.
    static func toneEdges(_ surface: SurfaceReading.Surface, field: [Double], levels: [Double], welded: [Int], tris: [(Int, Int, Int)]) -> [[(point: SIMD3<Double>, corner: Int)]] {
        var runs: [[(point: SIMD3<Double>, corner: Int)]] = []
        for level in levels {
            // Each crossed edge's point, and the pairs of crossed edges each triangle joins.
            var points: [UInt64: (SIMD3<Double>, Int)] = [:]
            var links: [UInt64: [UInt64]] = [:]
            for t in tris {
                var crossed: [UInt64] = []
                for (p, q) in [(t.0, t.1), (t.1, t.2), (t.2, t.0)] {
                    let fp = field[p] - level, fq = field[q] - level
                    guard (fp < 0) != (fq < 0) else { continue }
                    let a = welded[p], b = welded[q]
                    guard a != b else { continue }
                    let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
                    if points[key] == nil {
                        let s = fp / (fp - fq)
                        points[key] = (surface.points[p] + (surface.points[q] - surface.points[p]) * s, p)
                    }
                    crossed.append(key)
                }
                if crossed.count == 2 {
                    links[crossed[0], default: []].append(crossed[1])
                    links[crossed[1], default: []].append(crossed[0])
                }
            }
            var seen = Set<UInt64>()
            // Open runs from their ends first, then the closed loops that are left, each in the order of its keys so
            // a run starts at the same place every time it is read.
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
                // A loop ends where it began: its first point again closes it.
                if run.count >= 3, links[at]?.contains(start) == true { run.append(start) }
                if run.count >= 2 { runs.append(run.compactMap { points[$0].map { (point: $0.0, corner: $0.1) } }) }
            }
        }
        return runs
    }

    /// How far each point of a run strays from a smooth curve: about each point whose run reaches `window / 2` either
    /// side of it, a least-squares quadratic in length along the run through the points within `window / 2`, and the
    /// distance of the point from it. A closed run, its last point its first again, wraps round, so every point of
    /// it is read wherever the run began. Each point's index with its stray.
    static func chainStrays(_ run: [SIMD3<Double>], window: Double) -> [(Int, Double)] {
        guard run.count >= 5 else { return [] }
        if run.first == run.last {
            // Three turns of the loop laid end to end, each point of the middle one read.
            let ring = Array(run.dropLast()), m = ring.count
            return chainStrays(open: ring + ring + ring, window: window, reading: m ..< 2 * m).map { ($0.0 - m, $0.1) }
        }
        return chainStrays(open: run, window: window, reading: run.indices)
    }

    /// `chainStrays` over an open run, reading the points `reading` holds.
    static func chainStrays(open run: [SIMD3<Double>], window: Double, reading: Range<Int>) -> [(Int, Double)] {
        var s = [0.0]
        for k in 1 ..< run.count { s.append(s[k - 1] + simd_distance(run[k], run[k - 1])) }
        let half = window / 2
        var out: [(Int, Double)] = []
        var lo = 0, hi = 0
        for k in reading where s[k] >= half && s.last! - s[k] >= half {
            while s[lo] < s[k] - half { lo += 1 }
            while hi + 1 < run.count && s[hi + 1] <= s[k] + half { hi += 1 }
            guard hi - lo >= 4 else { continue }
            guard let fit = quadraticAt(zero: s[k], s: Array(s[lo ... hi]), p: Array(run[lo ... hi])) else { continue }
            out.append((k, simd_distance(run[k], fit)))
        }
        return out
    }

    /// The least-squares quadratic through `p` by `s`, each coordinate alone, worked out at `zero`.
    static func quadraticAt(zero: Double, s: [Double], p: [SIMD3<Double>]) -> SIMD3<Double>? {
        var m = simd_double3x3(0), b = [SIMD3<Double>](repeating: .zero, count: 3)
        for (x0, v) in zip(s, p) {
            let x = x0 - zero, row = SIMD3(1, x, x * x)
            m += simd_double3x3(rows: [row * 1, row * x, row * x * x])
            b[0] += v
            b[1] += v * x
            b[2] += v * x * x
        }
        guard abs(m.determinant) > 1e-12 else { return nil }
        let inv = m.inverse
        // The constant term of each coordinate's fit: the first row of the inverse against the sums.
        let r = SIMD3(inv[0, 0], inv[1, 0], inv[2, 0])
        return b[0] * r.x + b[1] * r.y + b[2] * r.z
    }

    /// What `liven measure` prints of a surface's tones.
    public static func lines(_ t: Tones, perMM: Double? = nil) -> [String] {
        let counts = t.counts.keys.sorted().map { "\($0 < 0 ? "shine" : "tone \($0)") \(t.counts[$0]!)" }.joined(separator: ", ")
        let area = perMM.map { String(format: "%.0f px² (%.1f mm²)", t.area, t.area / ($0 * $0)) } ?? String(format: "%.0f px²", t.area)
        var lines = ["tones of \(t.surface) under [\(String(format: "%.2f, %.2f, %.2f", t.light.x, t.light.y, t.light.z))]: \(counts); \(t.islands) islands under \(area)"]
        lines += t.small.map { line($0, value: String(format: "%.0f px²", $0.value), perMM: perMM) }
        lines.append("tone edges of \(t.surface): \(t.edges) runs, the roughest straying \(length(t.roughest, perMM: perMM)) from a smooth curve over \(length(t.window, perMM: perMM))")
        lines += t.rough.map { line($0, value: length($0.value, perMM: perMM), perMM: perMM) }
        lines.append("tone edge runs of \(t.surface): \(length(t.edgeLength, perMM: perMM)) of edge straying \(length(t.meanStray, perMM: perMM)) on average, the roughest on average first")
        lines += t.runs.map { run in
            line(run.place, value: "mean \(length(run.mean, perMM: perMM)), worst \(length(run.worst, perMM: perMM)) over \(length(run.length, perMM: perMM))", perMM: perMM)
        }
        return lines
    }
}
