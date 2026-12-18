// mesh: read a dense triangle mesh, as an image-to-3D model writes one, and measure it, compare it and remake it.
//
//   mesh stats <a.obj>
//       Its counts, its box as it stands, and how many of its edges are not shared by exactly two faces.
//   mesh profile <a.obj> [--slabs <n>]
//       The standing mesh cut into slabs along its length: each slab's lowest and highest point and its width.
//   mesh compare <a.obj> <b.obj> [--parts <file>] [--turns] [--keep <share>]
//       Brings b onto a by a turn, a scale and a move (iterated closest points, the farthest pairs left out), then
//       prints how far each part of a stands from b and b from a, as percent of a's length. `--turns` tries all 24
//       square turns first, for two meshes the model stood differently. A parts file is lines of
//       `name x0 x1 y0 y1 z0 z1` in a's standing frame, its length 1 and centered, its lowest point y 0, `*` for
//       no bound; a point belongs to the first part that holds it.
//   mesh remesh <a.obj> --out <b.obj> [--cells <n>] [--thick <cells>] [--group <name>]
//       Remakes the mesh as quads on a grid of `cells` along its longest side (surface nets), closed and with every
//       edge on two faces, so Liven can read it as a cage. The surface is moved out by `thick` cells (0.5 unless
//       given), so a sheet with no inside, as a model makes an ear, is kept as a slab; only the largest piece is kept.
//
// Every mesh is stood up first by `--turn <x>,<y>,<z>`, degrees about x, then y, then z (-90,90,0 unless given, the
// turn that stands a TRELLIS.2 mesh on its feet, y up, its side to the viewer).

import Foundation
import simd

typealias V = SIMD3<Double>

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("mesh: \(words)\n".utf8))
    exit(1)
}

struct Mesh {
    var points: [V] = []
    var faces: [[Int]] = []

    var box: (low: V, high: V) {
        var low = V(repeating: .infinity), high = V(repeating: -.infinity)
        for p in points {
            low = simd_min(low, p)
            high = simd_max(high, p)
        }
        return (low, high)
    }
}

func turning(_ degrees: [Double]) -> simd_double3x3 {
    let r = degrees.map { $0 * .pi / 180 }
    let x = simd_double3x3(simd_quatd(angle: r[0], axis: V(1, 0, 0)))
    let y = simd_double3x3(simd_quatd(angle: r[1], axis: V(0, 1, 0)))
    let z = simd_double3x3(simd_quatd(angle: r[2], axis: V(0, 0, 1)))
    return z * y * x
}

/// Reads an OBJ's points and faces, turned to stand.
func load(_ path: String, turn: simd_double3x3) -> Mesh {
    guard let data = FileManager.default.contents(atPath: path) else { fail("cannot read \(path)") }
    var mesh = Mesh()
    data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
        let bytes = raw.bindMemory(to: UInt8.self)
        var at = 0
        let count = bytes.count
        func number() -> Double? {
            while at < count, bytes[at] == 32 || bytes[at] == 9 { at += 1 }
            guard at < count, bytes[at] != 10, bytes[at] != 13 else { return nil }
            var end: UnsafeMutablePointer<CChar>? = nil
            let start = UnsafeRawPointer(bytes.baseAddress! + at).assumingMemoryBound(to: CChar.self)
            let value = strtod(start, &end)
            let used = end! - UnsafeMutablePointer(mutating: start)
            guard used > 0 else { return nil }
            at += used
            // A face corner may be `v/vt/vn`: skip what follows the first number.
            while at < count, bytes[at] != 32, bytes[at] != 10, bytes[at] != 13, bytes[at] != 9 { at += 1 }
            return value
        }
        while at < count {
            if bytes[at] == 118, at + 1 < count, bytes[at + 1] == 32 {
                at += 2
                var p = V()
                for axis in 0..<3 { p[axis] = number() ?? 0 }
                mesh.points.append(turn * p)
            } else if bytes[at] == 102, at + 1 < count, bytes[at + 1] == 32 {
                at += 2
                var corners: [Int] = []
                while let n = number() { corners.append(Int(n) - 1) }
                mesh.faces.append(corners)
            }
            while at < count, bytes[at] != 10 { at += 1 }
            at += 1
        }
    }
    // The OBJ ends in no NUL; strtod stopped at a newline each time, the file ending in one.
    return mesh
}

/// Points in a uniform grid, for the nearest one to a place.
struct Cloud {
    var points: [V]
    var low: V
    var cell: Double
    var dims: SIMD3<Int>
    var starts: [Int]
    var items: [Int]

    init(_ points: [V]) {
        self.points = points
        var low = V(repeating: .infinity), high = V(repeating: -.infinity)
        for p in points {
            low = simd_min(low, p)
            high = simd_max(high, p)
        }
        let size = high - low
        let volume = max(size.x * size.y * size.z, 1e-12)
        cell = max(pow(volume / Double(max(points.count, 1)) * 4, 1.0 / 3), 1e-6)
        self.low = low
        dims = SIMD3<Int>(Int(size.x / cell) + 1, Int(size.y / cell) + 1, Int(size.z / cell) + 1)
        var counts = [Int](repeating: 0, count: dims.x * dims.y * dims.z + 1)
        var keys = [Int](repeating: 0, count: points.count)
        for (i, p) in points.enumerated() {
            let c = (p - low) / cell
            keys[i] = (Int(c.z) * dims.y + Int(c.y)) * dims.x + Int(c.x)
            counts[keys[i] + 1] += 1
        }
        for i in 1..<counts.count { counts[i] += counts[i - 1] }
        starts = counts
        items = [Int](repeating: 0, count: points.count)
        var next = counts
        for (i, key) in keys.enumerated() {
            items[next[key]] = i
            next[key] += 1
        }
    }

    /// The distance from a place to the nearest point, and that point.
    func nearest(_ p: V, within: Double = .infinity) -> (distance: Double, index: Int) {
        let c = (p - low) / cell
        let home = SIMD3<Int>(Int(c.x.rounded(.down)), Int(c.y.rounded(.down)), Int(c.z.rounded(.down)))
        var best = Double.infinity, found = -1
        var ring = 0
        let most = max(dims.x, max(dims.y, dims.z)) + abs(home.x) + abs(home.y) + abs(home.z)
        while ring <= most {
            if found >= 0, Double(ring - 1) * cell > best { break }
            if Double(ring - 1) * cell > within { break }
            for z in (home.z - ring)...(home.z + ring) where z >= 0 && z < dims.z {
                for y in (home.y - ring)...(home.y + ring) where y >= 0 && y < dims.y {
                    let edge = abs(z - home.z) == ring || abs(y - home.y) == ring
                    var x = home.x - ring
                    while x <= home.x + ring {
                        if x >= 0, x < dims.x {
                            let key = (z * dims.y + y) * dims.x + x
                            for k in starts[key]..<starts[key + 1] {
                                let d = simd_distance(points[items[k]], p)
                                if d < best {
                                    best = d
                                    found = items[k]
                                }
                            }
                        }
                        x += edge ? 1 : max(2 * ring, 1)
                    }
                }
            }
            ring += 1
        }
        return (best, found)
    }
}

/// The turn, scale and move that best carry `from` onto `to`, pair by pair (Horn's closed form).
func carry(_ from: [V], _ to: [V]) -> (scale: Double, turn: simd_double3x3, move: V) {
    let n = Double(from.count)
    let cf = from.reduce(V(), +) / n, ct = to.reduce(V(), +) / n
    var s = simd_double3x3(0)
    var spread = 0.0
    for i in from.indices {
        let a = from[i] - cf, b = to[i] - ct
        s = s + simd_double3x3(columns: (a * b.x, a * b.y, a * b.z))
        spread += simd_length_squared(a)
    }
    // s[column b][row a] is the sum of from's a by to's b.
    let (xx, xy, xz) = (s[0][0], s[1][0], s[2][0])
    let (yx, yy, yz) = (s[0][1], s[1][1], s[2][1])
    let (zx, zy, zz) = (s[0][2], s[1][2], s[2][2])
    var m = simd_double4x4(rows: [
        SIMD4(xx + yy + zz, yz - zy, zx - xz, xy - yx),
        SIMD4(yz - zy, xx - yy - zz, xy + yx, zx + xz),
        SIMD4(zx - xz, xy + yx, -xx + yy - zz, yz + zy),
        SIMD4(xy - yx, zx + xz, yz + zy, -xx - yy + zz),
    ])
    let shift = abs(xx) + abs(yy) + abs(zz) + abs(xy) + abs(xz) + abs(yx) + abs(yz) + abs(zx) + abs(zy) + 1e-12
    m = m + simd_double4x4(diagonal: SIMD4(repeating: shift))
    var q = SIMD4<Double>(1, 0.01, 0.02, 0.03)
    for _ in 0..<400 { q = simd_normalize(m * q) }
    let turn = simd_double3x3(simd_quatd(ix: q[1], iy: q[2], iz: q[3], r: q[0]))
    var along = 0.0
    for i in from.indices { along += simd_dot(turn * (from[i] - cf), to[i] - ct) }
    let scale = spread > 0 ? along / spread : 1
    return (scale, turn, ct - scale * (turn * cf))
}

func thinned(_ points: [V], to count: Int) -> [V] {
    guard points.count > count else { return points }
    let step = Double(points.count) / Double(count)
    return (0..<count).map { points[Int(Double($0) * step)] }
}

/// Brings `b` onto `a`: the transform and the mean distance of the pairs kept.
func aligned(_ b: [V], onto a: Cloud, keep: Double, rounds: Int, start: (Double, simd_double3x3, V))
    -> (transform: (Double, simd_double3x3, V), error: Double) {
    var now = start
    var error = Double.infinity
    for _ in 0..<rounds {
        let moved = b.map { now.0 * (now.1 * $0) + now.2 }
        var pairs = moved.indices.map { i -> (Double, Int, Int) in
            let near = a.nearest(moved[i])
            return (near.distance, i, near.index)
        }
        pairs.sort { $0.0 < $1.0 }
        pairs = Array(pairs.prefix(Int(Double(pairs.count) * keep)))
        error = pairs.reduce(0) { $0 + $1.0 } / Double(pairs.count)
        let step = carry(pairs.map { moved[$0.1] }, pairs.map { a.points[$0.2] })
        now = (step.scale * now.0, step.turn * now.1, step.scale * (step.turn * now.2) + step.move)
    }
    return (now, error)
}

/// The 24 turns that carry the axes onto the axes.
func squareTurns() -> [simd_double3x3] {
    var found: [simd_double3x3] = []
    let axes = [V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)]
    for i in 0..<3 {
        for j in 0..<3 where j != i {
            for si in [1.0, -1.0] {
                for sj in [1.0, -1.0] {
                    let x = si * axes[i], y = sj * axes[j]
                    found.append(simd_double3x3(columns: (x, y, simd_cross(x, y))))
                }
            }
        }
    }
    return found
}

struct Part {
    var name: String
    var low: V
    var high: V
    func holds(_ p: V) -> Bool { p.x >= low.x && p.x <= high.x && p.y >= low.y && p.y <= high.y && p.z >= low.z && p.z <= high.z }
}

func parts(_ path: String) -> [Part] {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("cannot read \(path)") }
    var found: [Part] = []
    for line in text.split(separator: "\n") where !line.hasPrefix("#") {
        let words = line.split(separator: " ")
        guard words.count == 7 else { continue }
        func bound(_ i: Int, _ open: Double) -> Double { words[i] == "*" ? open : Double(words[i]) ?? open }
        found.append(Part(name: String(words[0]),
                          low: V(bound(1, -.infinity), bound(3, -.infinity), bound(5, -.infinity)),
                          high: V(bound(2, .infinity), bound(4, .infinity), bound(6, .infinity))))
    }
    return found
}

/// A mesh's points in its own standing frame: its length 1 along x and centered, its lowest point at y 0, z centered.
func framed(_ points: [V]) -> (points: [V], length: Double) {
    var low = V(repeating: .infinity), high = V(repeating: -.infinity)
    for p in points {
        low = simd_min(low, p)
        high = simd_max(high, p)
    }
    let length = high.x - low.x
    let origin = V((low.x + high.x) / 2, low.y, (low.z + high.z) / 2)
    return (points.map { ($0 - origin) / length }, length)
}

// MARK: - Surface nets

/// Remakes a closed triangle mesh as quads on a grid, every edge on two faces.
func remeshed(_ mesh: Mesh, cells: Int, thick: Double) -> Mesh {
    let (low, high) = mesh.box
    let size = high - low
    let h = max(size.x, max(size.y, size.z)) / Double(cells)
    // The grid's corners, set off the mesh's own places so no line runs through a point or along an edge.
    let origin = low - V(repeating: 2 * h) - V(0.3183, 0.2718, 0.1416) * h
    let n = SIMD3<Int>(Int(size.x / h) + 6, Int(size.y / h) + 6, Int(size.z / h) + 6)
    func corner(_ i: Int, _ j: Int, _ k: Int) -> Int { (k * n.y + j) * n.x + i }

    // Where each grid line along each axis crosses the mesh.
    var crossings: [[Int: [Double]]] = [[:], [:], [:]]
    for face in mesh.faces where face.count >= 3 {
        for fan in 1..<(face.count - 1) {
            let t = [mesh.points[face[0]], mesh.points[face[fan]], mesh.points[face[fan + 1]]].map { ($0 - origin) / h }
            for axis in 0..<3 {
                let u = (axis + 1) % 3, v = (axis + 2) % 3
                let a = SIMD2(t[0][u], t[0][v]), b = SIMD2(t[1][u], t[1][v]), c = SIMD2(t[2][u], t[2][v])
                let area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
                guard abs(area) > 1e-14 else { continue }
                let u0 = Int(min(a.x, min(b.x, c.x)).rounded(.up)), u1 = Int(max(a.x, max(b.x, c.x)).rounded(.down))
                let v0 = Int(min(a.y, min(b.y, c.y)).rounded(.up)), v1 = Int(max(a.y, max(b.y, c.y)).rounded(.down))
                guard u0 <= u1, v0 <= v1 else { continue }
                for gu in u0...u1 {
                    for gv in v0...v1 {
                        let p = SIMD2(Double(gu), Double(gv))
                        let wb = ((p.x - a.x) * (c.y - a.y) - (p.y - a.y) * (c.x - a.x)) / area
                        let wc = ((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)) / area
                        guard wb >= 0, wc >= 0, wb + wc <= 1 else { continue }
                        let along = t[0][axis] + wb * (t[1][axis] - t[0][axis]) + wc * (t[2][axis] - t[0][axis])
                        crossings[axis][gu * 100_000 + gv, default: []].append(along)
                    }
                }
            }
        }
    }
    for axis in 0..<3 { for key in crossings[axis].keys { crossings[axis][key]!.sort() } }

    // A corner is inside where more of the three lines through it say so than not: a line says inside where it has
    // crossed the mesh an odd count of times, and says nothing where its whole count is odd, as through an open sheet.
    var inside = [Bool](repeating: false, count: n.x * n.y * n.z)
    for k in 0..<n.z {
        for j in 0..<n.y {
            for i in 0..<n.x {
                let at = [i, j, k]
                var votes = 0, against = 0
                for axis in 0..<3 {
                    let u = (axis + 1) % 3, v = (axis + 2) % 3
                    guard let line = crossings[axis][at[u] * 100_000 + at[v]] else {
                        against += 1
                        continue
                    }
                    guard line.count % 2 == 0 else { continue }
                    let below = line.prefix { $0 < Double(at[axis]) }.count
                    if below % 2 == 1 { votes += 1 } else { against += 1 }
                }
                inside[corner(i, j, k)] = votes > against
            }
        }
    }

    // Each corner's distance from the surface, signed by the count above and less `thick`: the surface remade is
    // the mesh's moved out by that much, so a sheet with no inside, an ear, becomes a slab twice as thick.
    let cloud = Cloud(mesh.points)
    let reach = 2.5 * h
    var field = [Double](repeating: 0, count: inside.count)
    for k in 0..<n.z {
        for j in 0..<n.y {
            for i in 0..<n.x {
                let p = origin + V(Double(i), Double(j), Double(k)) * h
                let d = min(cloud.nearest(p, within: reach).distance, reach)
                let index = corner(i, j, k)
                field[index] = (inside[index] ? -d : d) - thick * h
                inside[index] = field[index] < 0
            }
        }
    }

    // Only the largest piece is kept: a count gone wrong leaves specks.
    var piece = [Int](repeating: -1, count: inside.count)
    var sizes: [Int] = []
    for start in inside.indices where inside[start] && piece[start] < 0 {
        var stack = [start], size = 0
        piece[start] = sizes.count
        while let at = stack.popLast() {
            size += 1
            let i = at % n.x, j = (at / n.x) % n.y, k = at / (n.x * n.y)
            for (di, dj, dk) in [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)] {
                let (a, b, c) = (i + di, j + dj, k + dk)
                guard a >= 0, a < n.x, b >= 0, b < n.y, c >= 0, c < n.z else { continue }
                let next = corner(a, b, c)
                if inside[next], piece[next] < 0 {
                    piece[next] = sizes.count
                    stack.append(next)
                }
            }
        }
        sizes.append(size)
    }
    if let largest = sizes.indices.max(by: { sizes[$0] < sizes[$1] }) {
        for index in inside.indices where inside[index] && piece[index] != largest {
            inside[index] = false
            field[index] = 0.25 * h
        }
    }

    // What is outside is what can be reached from the grid's border through corners clearly off the surface, and
    // the corners beside those. A hollow inside the mesh, and the pinhole that leads to it, is filled.
    var reached = [Bool](repeating: false, count: inside.count)
    var front: [Int] = []
    for k in 0..<n.z {
        for j in 0..<n.y {
            for i in 0..<n.x where i == 0 || j == 0 || k == 0 || i == n.x - 1 || j == n.y - 1 || k == n.z - 1 {
                reached[corner(i, j, k)] = true
                front.append(corner(i, j, k))
            }
        }
    }
    func beside(_ at: Int, _ body: (Int) -> Void) {
        let i = at % n.x, j = (at / n.x) % n.y, k = at / (n.x * n.y)
        if i > 0 { body(at - 1) }
        if i < n.x - 1 { body(at + 1) }
        if j > 0 { body(at - n.x) }
        if j < n.y - 1 { body(at + n.x) }
        if k > 0 { body(at - n.x * n.y) }
        if k < n.z - 1 { body(at + n.x * n.y) }
    }
    while let at = front.popLast() {
        beside(at) { next in
            if !reached[next], field[next] > 0.6 * h {
                reached[next] = true
                front.append(next)
            }
        }
    }
    var hollow = 0
    for index in inside.indices where !inside[index] && !reached[index] {
        var near = false
        beside(index) { if reached[$0] { near = true } }
        if !near {
            inside[index] = true
            field[index] = -0.25 * h
            hollow += 1
        }
    }
    if hollow > 0 { FileHandle.standardError.write(Data("mesh: filled \(hollow) grid corners of hollows inside the mesh\n".utf8)) }

    // Fill until no grid face is a checkerboard and no cube holds two sheets, so every edge is on two quads and
    // every point has one fan.
    let cubeEdges = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)]
    func joined(_ set: [Bool]) -> Bool {
        guard let first = set.firstIndex(of: true) else { return true }
        var seen = [Bool](repeating: false, count: 8)
        var stack = [first]
        seen[first] = true
        while let at = stack.popLast() {
            for (a, b) in cubeEdges {
                let other = a == at ? b : (b == at ? a : -1)
                if other >= 0, set[other], !seen[other] {
                    seen[other] = true
                    stack.append(other)
                }
            }
        }
        return (0..<8).allSatisfy { !set[$0] || seen[$0] }
    }
    func cubeCorners(_ i: Int, _ j: Int, _ k: Int) -> [Int] {
        (0..<8).map { corner(i + ($0 & 1), j + (($0 >> 1) & 1), k + (($0 >> 2) & 1)) }
    }
    var filled = 0
    while true {
        var changed = false
        for k in 0..<(n.z - 1) {
            for j in 0..<(n.y - 1) {
                for i in 0..<(n.x - 1) {
                    let c = cubeCorners(i, j, k)
                    let set = c.map { inside[$0] }
                    guard set.contains(true), set.contains(false) else { continue }
                    var bad = !joined(set) || !joined(set.map { !$0 })
                    if !bad {
                        for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]] {
                            if set[f[0]] == set[f[2]], set[f[1]] == set[f[3]], set[f[0]] != set[f[1]] { bad = true }
                        }
                    }
                    if bad {
                        for index in c where !inside[index] {
                            inside[index] = true
                            field[index] = -0.25 * h
                            filled += 1
                        }
                        changed = true
                    }
                }
            }
        }
        if !changed { break }
    }
    if filled > 0 { FileHandle.standardError.write(Data("mesh: filled \(filled) grid corners to keep every edge on two faces\n".utf8)) }

    // Where the surface crosses the grid edge from a corner one step along an axis, by the field at its two ends.
    func crossing(_ at: [Int], _ axis: Int) -> V {
        var next = at
        next[axis] += 1
        let a = field[corner(at[0], at[1], at[2])], b = field[corner(next[0], next[1], next[2])]
        let share = a == b ? 0.5 : min(1, max(0, a / (a - b)))
        var p = V(Double(at[0]), Double(at[1]), Double(at[2]))
        p[axis] += share
        return origin + p * h
    }

    var out = Mesh()
    var pointOf: [Int: Int] = [:]
    func point(_ i: Int, _ j: Int, _ k: Int) -> Int {
        let key = corner(i, j, k)
        if let found = pointOf[key] { return found }
        var sum = V(), count = 0.0
        for (a, b) in cubeEdges {
            let pa = [i + (a & 1), j + ((a >> 1) & 1), k + ((a >> 2) & 1)]
            let ia = corner(pa[0], pa[1], pa[2]), ib = corner(i + (b & 1), j + ((b >> 1) & 1), k + ((b >> 2) & 1))
            guard inside[ia] != inside[ib] else { continue }
            let axis = (b - a) == 1 ? 0 : ((b - a) == 2 ? 1 : 2)
            sum += crossing(pa, axis)
            count += 1
        }
        out.points.append(sum / count)
        pointOf[key] = out.points.count - 1
        return out.points.count - 1
    }
    for k in 1..<(n.z - 1) {
        for j in 1..<(n.y - 1) {
            for i in 1..<(n.x - 1) {
                let at = [i, j, k]
                for axis in 0..<3 {
                    var next = at
                    next[axis] += 1
                    let a = inside[corner(i, j, k)], b = inside[corner(next[0], next[1], next[2])]
                    guard a != b else { continue }
                    // The four cubes round this grid edge, counter-clockwise seen from the axis's tip.
                    let u = (axis + 1) % 3, v = (axis + 2) % 3
                    var quad: [Int] = []
                    for (du, dv) in [(-1, -1), (0, -1), (0, 0), (-1, 0)] {
                        var c = at
                        c[u] += du
                        c[v] += dv
                        quad.append(point(c[0], c[1], c[2]))
                    }
                    out.faces.append(a ? quad : quad.reversed())
                }
            }
        }
    }
    return out
}

// MARK: - Commands

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: mesh stats|profile|compare|remesh <a.obj> … (see the head of mesh.swift)") }
let command = arguments.removeFirst()
var files: [String] = []
var options: [String: String] = [:]
var flags: Set<String> = []
while !arguments.isEmpty {
    let word = arguments.removeFirst()
    if word == "--turns" {
        flags.insert(word)
    } else if word.hasPrefix("--") {
        guard !arguments.isEmpty else { fail("\(word) needs a value") }
        options[word] = arguments.removeFirst()
    } else {
        files.append(word)
    }
}
let turnBy = (options["--turn"] ?? "-90,90,0").split(separator: ",").compactMap { Double($0) }
guard turnBy.count == 3 else { fail("--turn is three numbers, x,y,z") }
let stand = turning(turnBy)
func percent(_ x: Double) -> String { String(format: "%5.2f", x * 100) }

switch command {
case "stats":
    guard files.count == 1 else { fail("stats takes one mesh") }
    let mesh = load(files[0], turn: stand)
    var edges: [Int: Int] = [:]
    for face in mesh.faces {
        for i in face.indices {
            let a = face[i], b = face[(i + 1) % face.count]
            edges[min(a, b) * 4_000_000 + max(a, b), default: 0] += 1
        }
    }
    let (low, high) = mesh.box
    print("\(mesh.points.count) points, \(mesh.faces.count) faces")
    print(String(format: "box x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f", low.x, high.x, low.y, high.y, low.z, high.z))
    print("edges on one face: \(edges.values.filter { $0 == 1 }.count); on three or more: \(edges.values.filter { $0 > 2 }.count); of \(edges.count)")

case "profile":
    guard files.count == 1 else { fail("profile takes one mesh") }
    let (points, length) = framed(load(files[0], turn: stand).points)
    let slabs = Int(options["--slabs"] ?? "20") ?? 20
    var low = [Double](repeating: .infinity, count: slabs), high = [Double](repeating: -.infinity, count: slabs)
    var near = [Double](repeating: .infinity, count: slabs), far = [Double](repeating: -.infinity, count: slabs)
    for p in points {
        let s = min(slabs - 1, max(0, Int((p.x + 0.5) * Double(slabs))))
        low[s] = min(low[s], p.y)
        high[s] = max(high[s], p.y)
        near[s] = min(near[s], p.z)
        far[s] = max(far[s], p.z)
    }
    print(String(format: "length %.4f in the mesh's own units; all below as shares of it", length))
    print(" slab     x     low    high   width")
    for s in 0..<slabs {
        print(String(format: "%5d %6.3f %6.3f %6.3f %6.3f", s, (Double(s) + 0.5) / Double(slabs) - 0.5, low[s], high[s], far[s] - near[s]))
    }

case "compare":
    guard files.count == 2 else { fail("compare takes two meshes") }
    let a = framed(load(files[0], turn: stand).points).points
    let b = framed(load(files[1], turn: stand).points).points
    let keep = Double(options["--keep"] ?? "0.8") ?? 0.8
    let coarse = Cloud(thinned(a, to: 20_000))
    let few = thinned(b, to: 3_000)
    var best: (transform: (Double, simd_double3x3, V), error: Double) = ((1, matrix_identity_double3x3, V()), .infinity)
    for turn in flags.contains("--turns") ? squareTurns() : [matrix_identity_double3x3] {
        // Each start is set middle on middle, since a turn moves the box.
        let turned = few.map { turn * $0 }
        let mid = turned.reduce(V(), +) / Double(turned.count), goal = coarse.points.reduce(V(), +) / Double(coarse.points.count)
        let trial = aligned(few, onto: coarse, keep: keep, rounds: 12, start: (1, turn, goal - mid))
        if trial.error < best.error { best = trial }
    }
    let fine = aligned(thinned(b, to: 20_000), onto: coarse, keep: keep, rounds: 25, start: best.transform)
    let t = fine.transform
    let moved = b.map { t.0 * (t.1 * $0) + t.2 }
    let angle = simd_quatd(t.1).angle * 180 / .pi
    print(String(format: "b brought onto a: scale %.3f, turned %.1f degrees, moved (%.3f, %.3f, %.3f)", t.0, angle, t.2.x, t.2.y, t.2.z))
    let named = options["--parts"].map(parts) ?? []
    var names: [String] = []
    for name in named.map(\.name) + ["other"] where !names.contains(name) { names.append(name) }
    func part(_ p: V) -> Int { names.firstIndex(of: named.first { $0.holds(p) }?.name ?? "other")! }
    var rows = [[Double]](repeating: [], count: names.count)
    let cloudA = Cloud(a), cloudB = Cloud(moved)
    for p in thinned(a, to: 60_000) { rows[part(p)].append(cloudB.nearest(p).distance) }
    for p in thinned(moved, to: 60_000) { rows[part(p)].append(cloudA.nearest(p).distance) }
    print("distances between the two surfaces, both ways, as percent of a's length")
    print("part           points   mean  median   95th   worst")
    var all: [Double] = []
    for (name, row) in zip(names, rows) where !row.isEmpty {
        let sorted = row.sorted()
        all += sorted
        print(name.padding(toLength: 14, withPad: " ", startingAt: 0)
            + String(format: "%7d", sorted.count) + "  " + percent(sorted.reduce(0, +) / Double(sorted.count))
            + "   " + percent(sorted[sorted.count / 2]) + "  " + percent(sorted[Int(Double(sorted.count) * 0.95)])
            + "   " + percent(sorted.last!))
    }
    all.sort()
    print("whole         " + String(format: "%7d", all.count) + "  " + percent(all.reduce(0, +) / Double(all.count))
        + "   " + percent(all[all.count / 2]) + "  " + percent(all[Int(Double(all.count) * 0.95)]) + "   " + percent(all.last!))

case "remesh":
    guard files.count == 1, let out = options["--out"] else { fail("remesh takes one mesh and --out") }
    let made = remeshed(load(files[0], turn: stand), cells: Int(options["--cells"] ?? "96") ?? 96,
                        thick: Double(options["--thick"] ?? "0.5") ?? 0.5)
    var text = "# remade on a grid by spikes/outside-in/tools/mesh.swift\ng \(options["--group"] ?? "body")\n"
    for p in made.points { text += String(format: "v %.5f %.5f %.5f\n", p.x, p.y, p.z) }
    for f in made.faces { text += "f " + f.map { String($0 + 1) }.joined(separator: " ") + "\n" }
    do { try text.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print("\(made.points.count) points, \(made.faces.count) quads")

default:
    fail("unknown command \(command)")
}
