// meshmod: simplify a quad mesh's own surface toward the Neomod manner, and write it as a Liven member in parts.
//
// Every operation here moves, cuts or paints the points and faces of the mesh `mesh remesh` wrote. None replaces the
// surface with another. The mesh is read in its standing frame: its length 1 along x and centered, its lowest point
// y 0, z centered; every place and distance below is in that frame.
//
//   meshmod simplify <quads.obj> --out <quads.obj> [--base <rounds>] [--detail <share>] [--core <distance>]
//       [--keep <file>] [--planes <rounds>:<reach>:<angle>] [--relax <rounds>]
//
// `--base` smooths the surface into its large forms (Taubin's two-step smoothing, which holds a limb's thickness),
// and what the smoothing took off is the detail, one offset a point. `--detail` adds that share of the detail back
// everywhere. `--core` adds it back whole only where it is large: a point whose detail, averaged over its
// neighbors, is under the distance gets none, one over twice the distance gets all of it, so an ear's edge and a
// nose stay and a ripple goes. `--keep` names boxes that are given a share of their detail whatever its size, a
// line each: `<share> <x0> <x1> <y0> <y1> <z0> <z1> [feather]`, `*` for no bound. `--planes` then filters the
// faces' normals, each toward those of the faces within `reach` that face nearly its way (within about `angle`
// degrees), and moves the points to fit, which flattens what is nearly flat and sharpens the bends between.
// `--relax` evens the points along the surface afterward without moving it.
//
//   meshmod member <quads.obj> --spec <file> --out <member.toml>
//
// writes the mesh as a member in parts, by a spec of lines (see `readSpec`).

import Foundation
import simd

typealias V = SIMD3<Double>

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("meshmod: \(words)\n".utf8))
    exit(1)
}

struct Mesh {
    var points: [V] = []
    var faces: [[Int]] = []
}

func load(_ path: String) -> Mesh {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("cannot read \(path)") }
    var mesh = Mesh()
    for line in text.split(separator: "\n") {
        let words = line.split(separator: " ")
        if words.first == "v", words.count >= 4 {
            mesh.points.append(V(Double(words[1]) ?? 0, Double(words[2]) ?? 0, Double(words[3]) ?? 0))
        } else if words.first == "f" {
            mesh.faces.append(words.dropFirst().map { (Int($0.split(separator: "/")[0]) ?? 1) - 1 })
        }
    }
    return mesh
}

func save(_ mesh: Mesh, _ path: String) {
    var text = "# written by spikes/outside-in/tools/meshmod.swift\ng body\n"
    for p in mesh.points { text += String(format: "v %.5f %.5f %.5f\n", p.x, p.y, p.z) }
    for f in mesh.faces { text += "f " + f.map { String($0 + 1) }.joined(separator: " ") + "\n" }
    do { try text.write(toFile: path, atomically: true, encoding: .utf8) } catch { fail("cannot write \(path)") }
}

/// The standing frame: where it starts and its unit, the mesh's length.
struct Frame {
    var origin: V
    var length: Double
    var middle: V
    var px: Double

    init(_ points: [V]) {
        var low = V(repeating: .infinity), high = V(repeating: -.infinity)
        for p in points {
            low = simd_min(low, p)
            high = simd_max(high, p)
        }
        length = high.x - low.x
        origin = V((low.x + high.x) / 2, low.y, (low.z + high.z) / 2)
        middle = (low + high) / 2
        px = 240 / (high.y - low.y)
    }

    func standing(_ p: V) -> V { (p - origin) / length }
    /// A standing place in the member's px, 240 tall about the mesh's middle, as `meshkind` writes.
    func member(_ s: V) -> V { (s * length + origin - middle) * px }
}

func neighbors(_ mesh: Mesh) -> [[Int]] {
    var sets = [Set<Int>](repeating: [], count: mesh.points.count)
    for f in mesh.faces {
        for i in f.indices {
            let a = f[i], b = f[(i + 1) % f.count]
            sets[a].insert(b)
            sets[b].insert(a)
        }
    }
    return sets.map { Array($0) }
}

func laplacian(_ p: [V], _ near: [[Int]]) -> [V] {
    p.indices.map { i in
        guard !near[i].isEmpty else { return V() }
        var sum = V()
        for j in near[i] { sum += p[j] }
        return sum / Double(near[i].count) - p[i]
    }
}

func taubin(_ start: [V], _ near: [[Int]], rounds: Int, band: Double = 0.1) -> [V] {
    // The second step's weight sets the pass band: forms longer than about 2π / √band edges are left as they are.
    let back = 1 / (band - 2)
    var p = start
    for _ in 0..<rounds {
        var l = laplacian(p, near)
        for i in p.indices { p[i] += 0.5 * l[i] }
        l = laplacian(p, near)
        for i in p.indices { p[i] += back * l[i] }
    }
    return p
}

func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}

struct Box {
    var low = V(repeating: -.infinity), high = V(repeating: .infinity)
    var feather = 0.0

    init(_ words: [String]) {
        guard words.count >= 6 else { fail("a box is six numbers, x0 x1 y0 y1 z0 z1, `*` for no bound") }
        for axis in 0..<3 {
            if words[axis * 2] != "*" { low[axis] = Double(words[axis * 2]) ?? .nan }
            if words[axis * 2 + 1] != "*" { high[axis] = Double(words[axis * 2 + 1]) ?? .nan }
        }
        if words.count > 6 { feather = Double(words[6]) ?? 0 }
    }

    func weight(_ p: V) -> Double {
        var w = 1.0
        for axis in 0..<3 {
            if low[axis].isFinite { w *= feather > 0 ? smoothstep(0, 1, (p[axis] - low[axis]) / feather) : (p[axis] >= low[axis] ? 1 : 0) }
            if high[axis].isFinite { w *= feather > 0 ? smoothstep(0, 1, (high[axis] - p[axis]) / feather) : (p[axis] <= high[axis] ? 1 : 0) }
        }
        return w
    }
}

func lines(_ path: String) -> [[String]] {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("cannot read \(path)") }
    return text.split(separator: "\n").compactMap { raw in
        let line = raw.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let words = line.split(separator: " ").map(String.init)
        return words.isEmpty ? nil : words
    }
}

func faceNormal(_ f: [Int], _ p: [V]) -> V {
    var n = V()
    for i in f.indices {
        let a = p[f[i]], b = p[f[(i + 1) % f.count]]
        n += simd_cross(a, b)
    }
    let l = simd_length(n)
    return l > 0 ? n / l : V(0, 1, 0)
}

func faceArea(_ f: [Int], _ p: [V]) -> Double {
    var n = V()
    for i in f.indices { n += simd_cross(p[f[i]], p[f[(i + 1) % f.count]]) }
    return simd_length(n) / 2
}

func centroid(_ f: [Int], _ p: [V]) -> V { f.reduce(V()) { $0 + p[$1] } / Double(f.count) }

/// Filters the faces' normals toward those of nearby faces that face nearly the same way, and moves the points to
/// fit them: what is nearly flat goes flat, and the bend between two such stretches sharpens.
func planes(_ mesh: inout Mesh, rounds: Int, reach: Double, angle: Double) {
    let count = mesh.faces.count
    var facesOf = [[Int]](repeating: [], count: mesh.points.count)
    for (k, f) in mesh.faces.enumerated() { for v in f { facesOf[v].append(k) } }
    // Each face's neighbors within `reach`, found once by walking out across shared points.
    let centers = mesh.faces.map { centroid($0, mesh.points) }
    var near = [[Int32]](repeating: [], count: count)
    DispatchQueue.concurrentPerform(iterations: count) { k in
        var seen: Set<Int> = [k]
        var front = [k]
        var found: [Int32] = []
        while let at = front.popLast() {
            for v in mesh.faces[at] {
                for other in facesOf[v] where !seen.contains(other) {
                    seen.insert(other)
                    if simd_distance(centers[other], centers[k]) <= reach {
                        found.append(Int32(other))
                        front.append(other)
                    }
                }
            }
        }
        near[k] = found
    }
    let sigmaN = 2 * sin(angle * .pi / 360)
    var normals = mesh.faces.map { faceNormal($0, mesh.points) }
    for _ in 0..<rounds {
        let areas = mesh.faces.map { faceArea($0, mesh.points) }
        let was = normals
        var next = normals
        DispatchQueue.concurrentPerform(iterations: count) { k in
            var sum = was[k] * areas[k]
            for raw in near[k] {
                let j = Int(raw)
                let d = simd_distance(centers[j], centers[k]) / reach
                let dn = simd_distance(was[j], was[k]) / sigmaN
                let weight: Double = areas[j] * exp(-2.0 * d * d) * exp(-0.5 * dn * dn)
                sum += was[j] * weight
            }
            let l = simd_length(sum)
            next[k] = l > 0 ? sum / l : was[k]
        }
        normals = next
    }
    for _ in 0..<30 {
        var moved = mesh.points
        for v in mesh.points.indices where !facesOf[v].isEmpty {
            var by = V()
            for k in facesOf[v] {
                by += normals[k] * simd_dot(normals[k], centroid(mesh.faces[k], mesh.points) - mesh.points[v])
            }
            moved[v] += by / Double(facesOf[v].count)
        }
        mesh.points = moved
    }
}

/// Evens the points along the surface: each toward its neighbors' middle, less the part of that move along its normal.
func relax(_ mesh: inout Mesh, rounds: Int) {
    let near = neighbors(mesh)
    var facesOf = [[Int]](repeating: [], count: mesh.points.count)
    for (k, f) in mesh.faces.enumerated() { for v in f { facesOf[v].append(k) } }
    for _ in 0..<rounds {
        let normals = mesh.faces.map { faceNormal($0, mesh.points) }
        let l = laplacian(mesh.points, near)
        for v in mesh.points.indices {
            var n = V()
            for k in facesOf[v] { n += normals[k] }
            let length = simd_length(n)
            guard length > 0 else { continue }
            n /= length
            mesh.points[v] += 0.5 * (l[v] - n * simd_dot(n, l[v]))
        }
    }
}

// MARK: - The member

/// A part of the member: the faces it takes, its color and what carries it.
struct Part {
    var id: String
    var color: String
    var boxes: [Box] = []
    var thin: Double?
}

struct Eye {
    var at: V
    var radius: Double
    var lid: Double
}

struct Spec {
    var parts: [Part] = [Part(id: "body", color: "brass")]
    var eyes: [Eye] = []
    var tones = 2
    var lit = 0.5
    var finish = "toned"
    var shine = 0.0
    var skin = "brass"
    var eyeColor = "black"
}

/// A spec's lines:
///
///   part <id> <color> [thin <distance>] [box <x0> <x1> <y0> <y1> <z0> <z1>]…   faces whose middle is in a box
///   eye <x> <y> <z> <radius> [lid <share>]                                     an eye piece set at a place
///   tones <n> | lit <share> | finish <word> | shine <share> | skin <color>
///
/// The first part whose boxes hold a face's middle takes it; a part with no box takes the rest. `thin` keeps to a
/// part only the faces where the mesh is thinner than the distance, measured straight in from the face, which is
/// how an ear is told from the skull beside it.
func readSpec(_ path: String) -> Spec {
    var spec = Spec()
    spec.parts = []
    for var words in lines(path) {
        let head = words.removeFirst()
        switch head {
        case "part":
            guard words.count >= 2 else { fail("part needs an id and a color") }
            var part = Part(id: words[0], color: words[1])
            words.removeFirst(2)
            while !words.isEmpty {
                let word = words.removeFirst()
                if word == "box" {
                    part.boxes.append(Box(Array(words.prefix(6))))
                    words.removeFirst(min(6, words.count))
                } else if word == "thin" {
                    part.thin = Double(words.removeFirst())
                } else { fail("part \(part.id): `\(word)` is not box or thin") }
            }
            spec.parts.append(part)
        case "eye":
            guard words.count >= 4 else { fail("eye needs x y z radius") }
            let n = words.prefix(4).map { Double($0) ?? .nan }
            var eye = Eye(at: V(n[0], n[1], n[2]), radius: n[3], lid: 0.45)
            if words.count >= 6, words[4] == "lid" { eye.lid = Double(words[5]) ?? 0.45 }
            spec.eyes.append(eye)
        case "tones": spec.tones = Int(words[0]) ?? 2
        case "lit": spec.lit = Double(words[0]) ?? 0.5
        case "finish": spec.finish = words[0]
        case "shine": spec.shine = Double(words[0]) ?? 0
        case "skin": spec.skin = words[0]
        default: fail("\(path): `\(head)` is not a spec line")
        }
    }
    if spec.parts.isEmpty { spec.parts = [Part(id: "body", color: "brass")] }
    return spec
}

/// How thick the mesh is at each face, straight in from its middle: the distance to the first face met going
/// against its normal, found on a grid of the faces' middles.
func thickness(_ mesh: Mesh, most: Double) -> [Double] {
    let centers = mesh.faces.map { centroid($0, mesh.points) }
    let normals = mesh.faces.map { faceNormal($0, mesh.points) }
    let cell = most / 4
    var grid: [SIMD3<Int32>: [Int32]] = [:]
    func key(_ p: V) -> SIMD3<Int32> { SIMD3<Int32>(Int32(floor(p.x / cell)), Int32(floor(p.y / cell)), Int32(floor(p.z / cell))) }
    for (k, c) in centers.enumerated() { grid[key(c), default: []].append(Int32(k)) }
    var found = [Double](repeating: .infinity, count: centers.count)
    DispatchQueue.concurrentPerform(iterations: centers.count) { k in
        var step = cell / 2
        search: while step <= most {
            let at = centers[k] - normals[k] * step
            let base = key(at)
            var best = Double.infinity
            for dx in -1...1 { for dy in -1...1 { for dz in -1...1 {
                guard let held = grid[base &+ SIMD3<Int32>(Int32(dx), Int32(dy), Int32(dz))] else { continue }
                for raw in held {
                    let j = Int(raw)
                    guard j != k, simd_dot(normals[j], normals[k]) < -0.3 else { continue }
                    let d = simd_distance(centers[j], at)
                    if d < cell * 0.75 { best = min(best, step) }
                }
            } } }
            if best.isFinite {
                found[k] = best
                break search
            }
            step += cell / 2
        }
    }
    return found
}

func number(_ x: Double) -> String { String(format: "%.3f", x) }

/// A ball lofted along y, as rings at the cosine shares of a circle.
func ballRings(_ radius: Double, squash: Double = 1) -> String {
    var rows: [String] = []
    let steps = 12
    for i in 0...steps {
        let a = Double(i) / Double(steps) * .pi
        let at = (1 - cos(a)) / 2, r = 2 * radius * sin(a)
        rows.append(String(format: "  { at = %.5f, size = [%.3f, %.3f] }", at, r, r * squash))
    }
    return "[\n" + rows.joined(separator: ",\n") + "\n]"
}

func writeMember(_ mesh: Mesh, _ spec: Spec, _ out: String) {
    let frame = Frame(mesh.points)
    let standing = mesh.points.map(frame.standing)
    let stood = Mesh(points: standing, faces: mesh.faces)
    let thick = spec.parts.contains { $0.thin != nil } ? thickness(stood, most: spec.parts.compactMap(\.thin).max()! * 1.5) : []
    // Which part takes each face.
    var owner = [Int](repeating: spec.parts.count - 1, count: mesh.faces.count)
    for (k, f) in mesh.faces.enumerated() {
        let c = centroid(f, standing)
        for (index, part) in spec.parts.enumerated() {
            if part.boxes.isEmpty { owner[k] = index; break }
            guard part.boxes.contains(where: { $0.weight(c) > 0 }) else { continue }
            if let thin = part.thin, thick[k] > thin { continue }
            owner[k] = index
            break
        }
    }
    // A part's edge is cleaned: a face most of whose neighbors are another part's goes to it, a few times over.
    if spec.parts.count > 1 {
        var facesOf = [[Int]](repeating: [], count: mesh.points.count)
        for (k, f) in mesh.faces.enumerated() { for v in f { facesOf[v].append(k) } }
        for _ in 0..<6 {
            let was = owner
            for (k, f) in mesh.faces.enumerated() {
                var votes = [Int](repeating: 0, count: spec.parts.count)
                for v in f { for other in facesOf[v] where other != k { votes[was[other]] += 1 } }
                let best = votes.indices.max { votes[$0] < votes[$1] }!
                if votes[best] * 5 > votes.reduce(0, +) * 3 { owner[k] = best }
            }
        }
    }
    var toml = """
    about = "a mesh made from a photograph, simplified on its own surface toward Neomod and written in parts"
    category = "animals"
    height = 240

    # Written by spikes/outside-in/tools/meshmod.swift.

    [group.root]
    joint = [0, 0, 0]


    """
    for (index, part) in spec.parts.enumerated() {
        let faces = mesh.faces.indices.filter { owner[$0] == index }
        guard !faces.isEmpty else {
            FileHandle.standardError.write(Data("meshmod: part \(part.id) took no face\n".utf8))
            continue
        }
        var local: [Int: Int] = [:]
        var places: [String] = []
        var rows: [String] = []
        for k in faces {
            let row = mesh.faces[k].map { v -> Int in
                if let found = local[v] { return found }
                local[v] = places.count
                let p = frame.member(standing[v])
                places.append("[\(number(p.x)), \(number(p.y)), \(number(p.z))]")
                return places.count - 1
            }
            rows.append("[" + row.map(String.init).joined(separator: ", ") + "]")
        }
        toml += """
        [[shape]]
        in = "root"
        id = "\(part.id)"
        kind = "mesh"
        color = "\(part.color)"

        """
        if spec.finish == "lit" {
            toml += "finish = \"lit\"\n"
        } else {
            toml += "tones = \(spec.tones)\nlit = \(spec.lit)\n"
            if spec.shine > 0 { toml += "shine = \(spec.shine)\n" }
        }
        toml += "cage = { points = [\n\(places.joined(separator: ",\n"))\n], faces = [\n\(rows.joined(separator: ",\n"))\n] }\n\n"
        print("part \(part.id): \(faces.count) faces, \(places.count) points")
    }
    for (index, eye) in spec.eyes.enumerated() {
        let c = frame.member(eye.at), r = eye.radius * frame.length * frame.px
        toml += """
        [[shape]]
        in = "root"
        id = "eye-\(index)"
        kind = "mesh"
        color = "\(spec.eyeColor)"
        tones = 2
        lit = 0.3
        shine = 0.25
        axis = [[\(number(c.x)), \(number(c.y - r)), \(number(c.z))], [\(number(c.x)), \(number(c.y + r)), \(number(c.z))]]
        rings = \(ballRings(r))

        """
        if eye.lid > 0 {
            // The lid: a cap a little larger than the eye, the share of it from the top down.
            let lr = r * 1.12
            toml += """
            [[shape]]
            in = "root"
            id = "lid-\(index)"
            kind = "mesh"
            color = "\(spec.skin)"
            tones = 2
            lit = \(spec.lit)
            axis = [[\(number(c.x)), \(number(c.y - lr)), \(number(c.z))], [\(number(c.x)), \(number(c.y + lr)), \(number(c.z))]]
            rings = \(ballRings(lr))
            cut = [0, -1, 0]
            cut_at = [\(number(c.x)), \(number(c.y + lr * (1 - 2 * eye.lid))), \(number(c.z))]

            """
        }
    }
    do { try toml.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
}

// MARK: - Commands

var arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 2 else { fail("usage: meshmod simplify|member <quads.obj> … (see the head of meshmod.swift)") }
let command = arguments.removeFirst()
let input = arguments.removeFirst()
var options: [String: String] = [:]
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard flag.hasPrefix("--"), !arguments.isEmpty else { fail("\(flag) needs a value") }
    options[flag] = arguments.removeFirst()
}
guard let out = options["--out"] else { fail("--out is required") }
var mesh = load(input)

switch command {
case "simplify":
    let frame = Frame(mesh.points)
    let near = neighbors(mesh)
    if let rounds = options["--base"].flatMap({ Int($0) }) {
        let base = taubin(mesh.points, near, rounds: rounds, band: Double(options["--band"] ?? "0.1") ?? 0.1)
        var gain = [Double](repeating: Double(options["--detail"] ?? "0") ?? 0, count: base.count)
        let detail = mesh.points.indices.map { mesh.points[$0] - base[$0] }
        let sizes = detail.map { simd_length($0) / frame.length }.sorted()
        print("detail's size, as shares of the length: " + [0.5, 0.8, 0.9, 0.95, 0.99, 1].map { String(format: "%.0f%% %.4f", $0 * 100, sizes[min(sizes.count - 1, Int($0 * Double(sizes.count)))]) }.joined(separator: ", "))
        if let core = options["--core"].flatMap({ Double($0) }) {
            // The size of the detail, averaged over the neighbors a few times so the choice is made by stretches.
            var size = detail.map { simd_length($0) / frame.length }
            for _ in 0..<6 {
                size = size.indices.map { i in (size[i] + near[i].reduce(0) { $0 + size[$1] }) / Double(near[i].count + 1) }
            }
            for i in gain.indices { gain[i] = max(gain[i], smoothstep(core, 2 * core, size[i])) }
        }
        if let keep = options["--keep"] {
            for words in lines(keep) {
                guard let share = Double(words[0]) else { fail("\(keep): a line starts with its share") }
                let box = Box(Array(words.dropFirst()))
                for i in gain.indices {
                    let w = box.weight(frame.standing(mesh.points[i]))
                    gain[i] += (share - gain[i]) * w
                }
            }
        }
        // The gain is evened too, so no point keeps its detail alone.
        for _ in 0..<4 {
            gain = gain.indices.map { i in (gain[i] + near[i].reduce(0) { $0 + gain[$1] }) / Double(near[i].count + 1) }
        }
        for i in mesh.points.indices { mesh.points[i] = base[i] + gain[i] * detail[i] }
        let kept = gain.reduce(0, +) / Double(gain.count)
        print(String(format: "base of %d rounds; detail kept on average %.2f", rounds, kept))
    }
    if let spec = options["--planes"] {
        let n = spec.split(separator: ":").compactMap { Double($0) }
        guard n.count == 3 else { fail("--planes is rounds:reach:angle") }
        planes(&mesh, rounds: Int(n[0]), reach: n[1] * frame.length, angle: n[2])
    }
    if let rounds = options["--relax"].flatMap({ Int($0) }) { relax(&mesh, rounds: rounds) }
    save(mesh, out)

case "member":
    let spec = options["--spec"].map(readSpec) ?? Spec()
    writeMember(mesh, spec, out)

default:
    fail("unknown command \(command)")
}
