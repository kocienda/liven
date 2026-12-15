import Foundation
import simd
import LivenEngine

/// A member's surfaces cut by a plane: each surface's triangles met by the plane, joined end to end into lines, in
/// the plane's own two axes. It is what `liven measure --section` prints, and how a depth is read where no formula
/// gives it: the skin's line over the bone's and the cartilage's in one cut.
public struct SurfaceSection {
    /// One run of a surface's cut.
    public struct Line {
        /// The surface's name, as `SurfaceReading.Surface.name`.
        public var surface: String
        /// The surface's kind, as `SurfaceReading.Surface.kind`.
        public var kind: String
        /// The run's points in the plane's axes, `u` across and `v` up, from the plane's `at`.
        public var points: [SIMD2<Double>]
        /// Whether the run ends where it began.
        public var closed: Bool
    }

    /// A point of the plane, in the member's own space.
    public var at: SIMD3<Double>
    /// The plane's unit normal, toward the viewer of the cut.
    public var normal: SIMD3<Double>
    /// The plane's axis across, to the viewer's right.
    public var u: SIMD3<Double>
    /// The plane's axis up.
    public var v: SIMD3<Double>
    public var lines: [Line] = []

    /// The plane through `at` whose normal is `normal`, seen from the side the normal points to. Its up is the
    /// member's up laid in the plane, or the member's z where the plane is level, and its across is up crossed with
    /// the normal, so `u`, `v` and the normal are a right hand.
    public init(at: SIMD3<Double>, normal: SIMD3<Double>) {
        let n = simd_normalize(normal)
        var up = SIMD3<Double>(0, 1, 0)
        if abs(simd_dot(up, n)) > 0.999 { up = SIMD3(0, 0, n.y > 0 ? -1 : 1) }
        let v = simd_normalize(up - simd_dot(up, n) * n)
        self.at = at
        self.normal = n
        self.v = v
        self.u = simd_cross(v, n)
    }

    /// The plane given as text, `<x>,<y>,<z>,<nx>,<ny>,<nz>`, a point and a normal in the member's own space.
    public init(_ text: String) throws {
        let p = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard p.count == 6, p.allSatisfy(\.isFinite), p[3] != 0 || p[4] != 0 || p[5] != 0 else {
            throw LivenError("a section is a plane in the member's space, <x>,<y>,<z>,<nx>,<ny>,<nz>, a point and a normal not all 0, not `\(text)`")
        }
        self.init(at: SIMD3(p[0], p[1], p[2]), normal: SIMD3(p[3], p[4], p[5]))
    }

    /// The plane's cut of every surface of `reading`, or of those `named` alone, each in its member's own space.
    public mutating func cut(_ reading: SurfaceReading, named: Set<String>? = nil) {
        lines = []
        for surface in reading.surfaces where named?.contains(surface.name) ?? true {
            lines += Self.runs(of: surface, at: at, normal: normal, u: u, v: v)
        }
    }

    /// One surface's cut. Each triangle the plane crosses gives a segment between two of its edges; segments that
    /// share an edge are one run, and runs whose ends stand together, as at a loft's seam, are joined after.
    static func runs(of s: SurfaceReading.Surface, at: SIMD3<Double>, normal: SIMD3<Double>, u: SIMD3<Double>, v: SIMD3<Double>) -> [Line] {
        // Each vertex's signed distance, none exactly 0 so no triangle is cut through a corner.
        var side = [Double](repeating: 0, count: s.points.count)
        var place = [SIMD3<Double>](repeating: .zero, count: s.points.count)
        for i in s.points.indices {
            place[i] = s.memberPoint(i)
            let d = simd_dot(place[i] - at, normal)
            side[i] = d == 0 ? 1e-12 : d
        }
        struct Edge: Hashable { var a: UInt32, b: UInt32 }
        func edge(_ i: UInt32, _ j: UInt32) -> Edge { i < j ? Edge(a: i, b: j) : Edge(a: j, b: i) }
        func point(_ e: Edge) -> SIMD2<Double> {
            let (a, b) = (Int(e.a), Int(e.b))
            let t = side[a] / (side[a] - side[b])
            let p = place[a] + t * (place[b] - place[a]) - at
            return SIMD2(simd_dot(p, u), simd_dot(p, v))
        }
        var segments: [(Edge, Edge)] = []
        var at2: [Edge: [Int]] = [:]
        var k = 0
        while k + 2 < s.indices.count {
            let t = [s.indices[k], s.indices[k + 1], s.indices[k + 2]]
            k += 3
            var crossed: [Edge] = []
            for e in 0..<3 where (side[Int(t[e])] > 0) != (side[Int(t[(e + 1) % 3])] > 0) { crossed.append(edge(t[e], t[(e + 1) % 3])) }
            guard crossed.count == 2, crossed[0] != crossed[1] else { continue }
            at2[crossed[0], default: []].append(segments.count)
            at2[crossed[1], default: []].append(segments.count)
            segments.append((crossed[0], crossed[1]))
        }
        var used = [Bool](repeating: false, count: segments.count)
        var runs: [[SIMD2<Double>]] = []
        for start in segments.indices where !used[start] {
            used[start] = true
            var chain = [segments[start].0, segments[start].1]
            for forward in [true, false] {
                while true {
                    let end = forward ? chain[chain.count - 1] : chain[0]
                    guard let next = at2[end]?.first(where: { !used[$0] }) else { break }
                    used[next] = true
                    let other = segments[next].0 == end ? segments[next].1 : segments[next].0
                    if forward { chain.append(other) } else { chain.insert(other, at: 0) }
                }
            }
            runs.append(chain.map(point))
        }
        // Runs whose ends stand together are one run.
        let near = 1e-6
        func together(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Bool { simd_distance(a, b) < near }
        var joined = true
        while joined {
            joined = false
            outer: for i in runs.indices {
                for j in runs.indices where j != i {
                    guard let ia = runs[i].first, let ib = runs[i].last, let ja = runs[j].first, let jb = runs[j].last else { continue }
                    if together(ib, ja) { runs[i] += runs[j].dropFirst() }
                    else if together(ib, jb) { runs[i] += runs[j].reversed().dropFirst() }
                    else if together(ia, jb) { runs[i] = runs[j] + runs[i].dropFirst() }
                    else if together(ia, ja) { runs[i] = runs[j].reversed() + runs[i].dropFirst() }
                    else { continue }
                    runs.remove(at: j)
                    joined = true
                    break outer
                }
            }
        }
        return runs.filter { $0.count > 1 }.map { run in
            let closed = run.count > 3 && together(run[0], run[run.count - 1])
            return Line(surface: s.name, kind: s.kind, points: closed ? Array(run.dropLast()) : run, closed: closed)
        }
    }

    /// The cut as text: a head line naming the plane, then a line a run, the surface's name, its kind, `closed` or
    /// `open` and its points as `u,v`, in the member's px or, with `mm`, in mm at that many px a mm.
    public func text(mm: Double? = nil) -> [String] {
        let scale = mm.map { 1 / $0 } ?? 1
        func f(_ x: Double) -> String { String(format: "%.3f", x * scale) }
        var out = ["section at \(f(at.x)),\(f(at.y)),\(f(at.z)) normal \(String(format: "%.4f,%.4f,%.4f", normal.x, normal.y, normal.z)) \(mm == nil ? "px" : "mm") \(lines.count) runs"]
        for line in lines {
            out.append("\(line.surface)\t\(line.kind)\t\(line.closed ? "closed" : "open")\t" + line.points.map { "\(f($0.x)),\(f($0.y))" }.joined(separator: " "))
        }
        return out
    }
}
