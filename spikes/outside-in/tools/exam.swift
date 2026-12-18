// exam: scores a part of a Liven cast member against a target surface, the exam a part's inside-out model is set
// against (the spike's README, "The yardstick", 4, and step 9h). Today the part is the nose.
//
//   exam score <member.toml | examinee.points> <target.points> [--liven <liven>] [--places <file>]
//              [--surface <name>]… [--with <name>=<value>]… [--size <px>] [--mark <mean>,<largest>]
//              [--yardstick <part.yardstick>] [--jolt <seed>]
//
// The target is a surface in the points format, `v <n> <x> <y> <z>` and `f <a> <b> <c>…`, with `region` lines
// naming the points that are the part (the rest is its margin), an `mm` line, mm to its unit, and beside it
// `<name>.places`, the named places on it, `place <name> [<n>] <x> <y> <z>`. Its frame is x across, y up and z out
// the front. Nothing else is asked of it: it may be MakeHuman's skin, a mesh made from a photograph, a dog's.
//
// The examinee is a cast member, read as Liven draws it: `liven measure <member> --points` prints its surfaces'
// vertices and triangles in its own space and each point its cages name, at its place on the drawn surface. Its
// file is never parsed here and nothing is assumed of how its surface is laid out. It names a place by naming a
// cage point as the target names the place. `--places <file>` gives the names a member does not carry yet:
// `place <name> <point's name>` or `place <name> <x> <y> <z>`, the second set down on the drawn surface's nearest
// point. An examinee may also be a target's own points file, with its places beside it.
//
// The score. The examinee is laid on the target by the places both name: one turn, one scale and one move, by
// least squares. Then, over the target's region: from every sample of the target's region to the examinee's
// surface, and from every sample of the examinee whose nearest point of the target is in the region to the
// target. The mean is the two means' mean, each weighted by area, and the largest is the larger of the two, in
// mm of the target. One scale is free, so the exam says nothing of size.
//
// The measures are the nose's twenty, each read on both from the named places in the target's frame after the
// laying, and printed wherever both name the places it needs. With `--yardstick` each is set against its mark.
//
// It exits 1 where the mean or the largest is over its mark, the marks being `--mark`'s or the `mark` lines of
// the `targets.tsv` beside the target, and 2 where it cannot read what it was given. `--jolt` turns, sizes and
// moves the examinee by chance first, which the laying must undo.

import Foundation
import simd

func fail(_ words: String, code: Int32 = 2) -> Never {
    FileHandle.standardError.write(Data("exam: \(words)\n".utf8))
    exit(code)
}

typealias V = SIMD3<Double>

// MARK: Surfaces

/// The point of a triangle nearest a point.
func nearest(_ p: V, _ a: V, _ b: V, _ c: V) -> V {
    let ab = b - a, ac = c - a, ap = p - a
    let d1 = simd_dot(ab, ap), d2 = simd_dot(ac, ap)
    if d1 <= 0, d2 <= 0 { return a }
    let bp = p - b
    let d3 = simd_dot(ab, bp), d4 = simd_dot(ac, bp)
    if d3 >= 0, d4 <= d3 { return b }
    let vc = d1 * d4 - d3 * d2
    if vc <= 0, d1 >= 0, d3 <= 0 { return a + ab * (d1 / (d1 - d3)) }
    let cp = p - c
    let d5 = simd_dot(ab, cp), d6 = simd_dot(ac, cp)
    if d6 >= 0, d5 <= d6 { return c }
    let vb = d5 * d2 - d1 * d6
    if vb <= 0, d2 >= 0, d6 <= 0 { return a + ac * (d2 / (d2 - d6)) }
    let va = d3 * d6 - d5 * d4
    if va <= 0, d4 - d3 >= 0, d5 - d6 >= 0 { return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6))) }
    let k = 1 / (va + vb + vc)
    return a + ab * (vb * k) + ac * (vc * k)
}

/// A surface as read from a file or from Liven: its points by number, its faces, the points that are the part,
/// and its named places.
struct Surface {
    var points: [Int: V] = [:]
    var faces: [[Int]] = []
    var region: Set<Int> = []
    var places: [String: V] = [:]
    /// Names for points of the surface, as `liven measure --points` prints a cage's.
    var named: [String: Int] = [:]
    var mm = 1.0

    mutating func read(lines text: String, from: String) {
        for line in text.split(separator: "\n") {
            let words = line.split(separator: " ")
            switch words.first {
            case "v":
                guard words.count == 5, let n = Int(words[1]), let x = Double(words[2]), let y = Double(words[3]), let z = Double(words[4]) else { fail("\(from): cannot read `\(line)`") }
                points[n] = V(x, y, z)
            case "f": faces.append(words.dropFirst().compactMap { Int($0) })
            case "region": region.formUnion(words.dropFirst().compactMap { Int($0) })
            case "mm": mm = words.count == 2 ? Double(words[1]) ?? 1 : 1
            case "place":
                if words.count == 3, let n = Int(words[2]) { named[String(words[1])] = n }
            default: continue
            }
        }
    }

    /// The triangles, each face fanned from its first corner, moved by `move`.
    func patch(_ move: (V) -> V = { $0 }) -> Patch {
        var out = Patch()
        for face in faces where face.count >= 3 {
            guard face.allSatisfy({ points[$0] != nil }) else { continue }
            let at = face.map { move(points[$0]!) }, inside = !region.isEmpty && face.allSatisfy(region.contains)
            for corner in 1..<(face.count - 1) { out.add(at[0], at[corner], at[corner + 1], region: inside) }
        }
        return out
    }
}

/// Places from a places file: `place <name> [<n>] <x> <y> <z>` a point, `place <name> <point's name>` a named point.
func readPlaces(_ file: String) -> (at: [String: V], named: [String: String]) {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
    var at: [String: V] = [:], named: [String: String] = [:]
    for line in text.split(separator: "\n") {
        let body = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
        let words = body.split(separator: " ")
        guard words.first == "place" else { continue }
        let numbers = words.suffix(3).compactMap { Double($0) }
        if words.count >= 5, numbers.count == 3 {
            at[String(words[1])] = V(numbers[0], numbers[1], numbers[2])
        } else if words.count == 3 {
            named[String(words[1])] = String(words[2])
        } else {
            fail("\(file): cannot read `\(line)`")
        }
    }
    return (at, named)
}

struct Patch {
    var corners: [(V, V, V)] = []
    var inRegion: [Bool] = []
    var middles: [V] = []
    var reaches: [Double] = []

    mutating func add(_ a: V, _ b: V, _ c: V, region: Bool) {
        corners.append((a, b, c))
        inRegion.append(region)
        let middle = (a + b + c) / 3
        middles.append(middle)
        reaches.append(max(simd_distance(a, middle), simd_distance(b, middle), simd_distance(c, middle)))
    }

    /// The nearest point of the surface to a point: how far, on which triangle, and where.
    func nearest(to p: V) -> (distance: Double, triangle: Int, at: V) {
        var best = Double.infinity, found = -1, place = p
        for t in corners.indices where simd_distance(p, middles[t]) - reaches[t] < best {
            let q = examNearest(p, corners[t]), d = simd_distance(p, q)
            if d < best { (best, found, place) = (d, t, q) }
        }
        return (best, found, place)
    }

    /// Points spread evenly over the triangles, each with the area it stands for: a triangle is cut in four until
    /// no edge is longer than `edge`, and each piece gives its middle.
    func samples(edge: Double, regionOnly: Bool) -> [(at: V, area: Double)] {
        var out: [(V, Double)] = []
        func cut(_ a: V, _ b: V, _ c: V) {
            if max(simd_distance(a, b), simd_distance(b, c), simd_distance(c, a)) > edge {
                let ab = (a + b) / 2, bc = (b + c) / 2, ca = (c + a) / 2
                cut(a, ab, ca); cut(ab, b, bc); cut(ca, bc, c); cut(ab, bc, ca)
            } else {
                out.append(((a + b + c) / 3, simd_length(simd_cross(b - a, c - a)) / 2))
            }
        }
        for t in corners.indices where !regionOnly || inRegion[t] { cut(corners[t].0, corners[t].1, corners[t].2) }
        return out
    }

    /// Only the triangles that reach inside a box, which is all a search from inside the box by less than its
    /// margin can find.
    func within(_ low: V, _ high: V) -> Patch {
        var out = Patch()
        for t in corners.indices {
            let m = middles[t], r = reaches[t]
            if m.x + r < low.x || m.y + r < low.y || m.z + r < low.z || m.x - r > high.x || m.y - r > high.y || m.z - r > high.z { continue }
            out.add(corners[t].0, corners[t].1, corners[t].2, region: inRegion[t])
        }
        return out
    }

    /// Where the plane x = `x` cuts the surface: the ends of each triangle's crossing.
    func cut(x: Double) -> [V] {
        var out: [V] = []
        for (a, b, c) in corners {
            for (p, q) in [(a, b), (b, c), (c, a)] where (p.x - x) * (q.x - x) <= 0 && p.x != q.x {
                out.append(p + (q - p) * ((x - p.x) / (q.x - p.x)))
            }
        }
        return out
    }
}
func examNearest(_ p: V, _ t: (V, V, V)) -> V { nearest(p, t.0, t.1, t.2) }

// MARK: The laying

/// The axes of a small symmetric table, by Jacobi's turns: its values and, column by column, their axes.
func axes(_ table: [[Double]]) -> (values: [Double], columns: [[Double]]) {
    let n = table.count
    var a = table
    var v = (0..<n).map { i in (0..<n).map { $0 == i ? 1.0 : 0.0 } }
    for _ in 0..<100 {
        var off = 0.0
        for i in 0..<n { for j in (i + 1)..<n { off += a[i][j] * a[i][j] } }
        if off < 1e-30 { break }
        for p in 0..<n { for q in (p + 1)..<n where abs(a[p][q]) > 1e-300 {
            let theta = (a[q][q] - a[p][p]) / (2 * a[p][q])
            let t = (theta >= 0 ? 1.0 : -1.0) / (abs(theta) + (theta * theta + 1).squareRoot())
            let c = 1 / (t * t + 1).squareRoot(), s = t * c
            for k in 0..<n { let x = a[k][p], y = a[k][q]; a[k][p] = c * x - s * y; a[k][q] = s * x + c * y }
            for k in 0..<n { let x = a[p][k], y = a[q][k]; a[p][k] = c * x - s * y; a[q][k] = s * x + c * y }
            for k in 0..<n { let x = v[k][p], y = v[k][q]; v[k][p] = c * x - s * y; v[k][q] = s * x + c * y }
        } }
    }
    return ((0..<n).map { a[$0][$0] }, (0..<n).map { column in (0..<n).map { v[$0][column] } })
}

struct Laying {
    var scale = 1.0
    var turn = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
    var from = V(), onto = V()
    func callAsFunction(_ p: V) -> V { onto + scale * turn.act(p - from) }

    /// The turn, one scale and move that bring points nearest their partners, by least squares.
    init(_ points: [V], onto partners: [V]) {
        let n = Double(points.count)
        from = points.reduce(V(), +) / n
        onto = partners.reduce(V(), +) / n
        var s = [[Double]](repeating: [0, 0, 0], count: 3)
        for (x, y) in zip(points, partners) {
            let u = x - from, w = y - onto
            for i in 0..<3 { for j in 0..<3 { s[i][j] += u[i] * w[j] } }
        }
        let table: [[Double]] = [
            [s[0][0] + s[1][1] + s[2][2], s[1][2] - s[2][1], s[2][0] - s[0][2], s[0][1] - s[1][0]],
            [s[1][2] - s[2][1], s[0][0] - s[1][1] - s[2][2], s[0][1] + s[1][0], s[2][0] + s[0][2]],
            [s[2][0] - s[0][2], s[0][1] + s[1][0], -s[0][0] + s[1][1] - s[2][2], s[1][2] + s[2][1]],
            [s[0][1] - s[1][0], s[2][0] + s[0][2], s[1][2] + s[2][1], -s[0][0] - s[1][1] + s[2][2]],
        ]
        let found = axes(table)
        let q = found.columns[found.values.indices.max { found.values[$0] < found.values[$1] }!]
        turn = simd_normalize(simd_quatd(ix: q[1], iy: q[2], iz: q[3], r: q[0]))
        var over = 0.0, under = 0.0
        for (x, y) in zip(points, partners) {
            over += simd_dot(y - onto, turn.act(x - from))
            under += simd_length_squared(x - from)
        }
        scale = over / under
    }
}

// MARK: The measures

/// The nose's measures from named places and the surface they are on, in the target's frame: x across, y up, z out
/// the front. Lengths in the frame's units, angles in degrees. A measure whose places are not all named is nil.
func measures(_ places: [String: V], on surface: Patch) -> [(name: String, value: Double?, unit: String)] {
    func at(_ name: String) -> V? { places[name] }
    func span(_ a: String, _ b: String) -> Double? { at(a).flatMap { p in at(b).map { simd_distance(p, $0) } } }
    func angle(_ a: V?, _ b: V?, _ c: V?) -> Double? {
        guard let a, let b, let c else { return nil }
        let u = a - b, w = c - b
        return acos(max(-1, min(1, simd_dot(u, w) / (simd_length(u) * simd_length(w))))) * 180 / .pi
    }
    /// A measure taken on each side and averaged.
    func sides(_ measure: (String) -> Double?) -> Double? {
        guard let r = measure("-r"), let l = measure("-l") else { return nil }
        return (r + l) / 2
    }
    func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
    let root = at("root"), tip = at("tip"), base = at("base"), supratip = at("supratip")

    // The nose's back is where the head's middle plane cuts the surface, between the root and the tip, within a
    // back's length of the line between them, so a member that is a whole head gives its nose's back alone.
    var back: [V] = []
    if let root, let tip {
        let middle = [root, tip, base].compactMap { $0?.x }.reduce(0, +) / Double([root, tip, base].compactMap { $0 }.count)
        let reach = simd_distance(root, tip)
        back = surface.cut(x: middle).filter { $0.y <= root.y && $0.y >= tip.y && simd_distance($0, (root + tip) / 2) < reach }
    }
    var hump: Double?
    if let root, let supratip, !back.isEmpty {
        // How far the back stands in front of the straight line from the root to the supratip, at most, in the
        // middle plane; below 0 where the back is scooped.
        let chord = supratip - root
        var out = V(0, chord.z, -chord.y)
        out *= (out.z >= 0 ? 1 : -1) / simd_length(out)
        let stands = back.filter { $0.y < root.y && $0.y > supratip.y }.map { simd_dot($0 - root, out) }
        if let most = stands.max(), let least = stands.min() { hump = most > -least ? most : least }
    }
    var depth: Double?
    if let r = at("wing-foot-r"), let l = at("wing-foot-l"), let tip {
        depth = max(back.map(\.z).max() ?? tip.z, tip.z) - (r.z + l.z) / 2
    }
    func ratio(_ a: Double?, _ b: Double?) -> Double? { a.flatMap { x in b.map { x / $0 } } }

    return [
        ("length, root to base", span("root", "base"), "mm"),
        ("back, root to tip", span("root", "tip"), "mm"),
        ("protrusion, base to tip", span("base", "tip"), "mm"),
        ("depth, wing feet to the foremost point", depth, "mm"),
        ("width, wing to wing", span("wing-r", "wing-l"), "mm"),
        ("width at the wing feet", span("wing-foot-r", "wing-foot-l"), "mm"),
        ("width of the bridge, top", span("bridge-top-r", "bridge-top-l"), "mm"),
        ("width of the bridge, middle", span("bridge-mid-r", "bridge-mid-l"), "mm"),
        ("width of the tip", span("tip-side-r", "tip-side-l"), "mm"),
        ("hump", hump, "mm"),
        ("angle at the root, brow to tip", angle(at("glabella"), root, tip), "deg"),
        ("angle at the tip, root to base", angle(root, tip, base), "deg"),
        ("angle at the base, columella to lip", angle(at("columella"), base, at("lip")), "deg"),
        ("slope of the back from upright", root.flatMap { r in tip.map { degrees(atan2($0.z - r.z, r.y - $0.y)) } }, "deg"),
        ("tip above level, from the base", base.flatMap { b in tip.map { degrees(atan2($0.y - b.y, $0.z - b.z)) } }, "deg"),
        ("nostril length", sides { span("nostril-front" + $0, "nostril-back" + $0) }, "mm"),
        ("nostril width", sides { span("nostril-inner" + $0, "nostril-outer" + $0) }, "mm"),
        ("nostril axis from the midline, from below", sides { side in
            guard let front = at("nostril-front" + side), let back = at("nostril-back" + side) else { return nil }
            return degrees(atan2(abs(front.x - back.x), front.z - back.z))
        }, "deg"),
        ("columella's share of base to tip", ratio(span("base", "columella"), span("base", "tip")), ""),
        ("width over length", ratio(span("wing-r", "wing-l"), span("root", "base")), ""),
    ]
}

// MARK: Reading the examinee

/// A cast member's surfaces as Liven draws them, through `liven measure --points`.
func drawn(_ member: String, liven: String, surfaces: [String], with: [String], size: String?) -> Surface {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: liven)
    var arguments = ["measure", member, "--points"]
    for name in surfaces { arguments += ["--surface", name] }
    for setting in with { arguments += ["--with", setting] }
    if let size { arguments += ["--size", size] }
    process.arguments = arguments
    let pipe = Pipe(), errors = Pipe()
    process.standardOutput = pipe
    process.standardError = errors
    do { try process.run() } catch { fail("cannot run \(liven)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    let said = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { fail("liven could not read \(member): \(said.trimmingCharacters(in: .whitespacesAndNewlines))") }
    var surface = Surface()
    surface.read(lines: String(decoding: data, as: UTF8.self), from: member)
    guard !surface.faces.isEmpty else { fail("\(member) draws no surface" + (surfaces.isEmpty ? "" : " named \(surfaces.joined(separator: ", "))")) }
    for (name, n) in surface.named { surface.places[name] = surface.points[n] }
    return surface
}

struct Dice {
    var state: UInt64
    mutating func unit() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }
}

// MARK: The command

var arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.first == "score" else { fail("usage: exam score <member.toml | examinee.points> <target.points> [--liven <liven>] [--places <file>] [--surface <name>]… [--with <name>=<value>]… [--size <px>] [--mark <mean>,<largest>] [--yardstick <file>] [--jolt <seed>]") }
arguments.removeFirst()
var free: [String] = []
var flags: [String: [String]] = [:]
while !arguments.isEmpty {
    let word = arguments.removeFirst()
    if word.hasPrefix("--") {
        guard !arguments.isEmpty else { fail("\(word) needs a value") }
        flags[word, default: []].append(arguments.removeFirst())
    } else {
        free.append(word)
    }
}
guard free.count == 2 else { fail("score takes the examinee and the target") }
func stem(_ file: String) -> String { URL(fileURLWithPath: file).deletingPathExtension().path }
func text(_ file: String) -> String {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
    return text
}

// The target.
var target = Surface()
target.read(lines: text(free[1]), from: free[1])
guard !target.faces.isEmpty else { fail("\(free[1]) holds no surface") }
guard !target.region.isEmpty else { fail("\(free[1]) names no region") }
target.places = readPlaces(stem(free[1]) + ".places").at
let mm = target.mm
let targetPatch = target.patch()
guard targetPatch.inRegion.contains(true) else { fail("no face of \(free[1]) lies in its region") }

// The examinee.
var examinee = Surface()
let isMember = !free[0].hasSuffix(".points")
if isMember {
    let liven = flags["--liven"]?.last ?? ".build/incremental/debug/liven"
    examinee = drawn(free[0], liven: liven, surfaces: flags["--surface"] ?? [], with: flags["--with"] ?? [], size: flags["--size"]?.last)
} else {
    examinee.read(lines: text(free[0]), from: free[0])
    guard !examinee.faces.isEmpty else { fail("\(free[0]) holds no surface") }
    if flags["--places"] == nil { examinee.places = readPlaces(stem(free[0]) + ".places").at }
}
if let dice = flags["--jolt"]?.last.flatMap({ UInt64($0) }) {
    var dice = Dice(state: dice)
    let axis = simd_normalize(V(dice.unit() - 0.5, dice.unit() - 0.5, dice.unit() - 0.5))
    let turn = simd_quatd(angle: 2 * .pi * dice.unit(), axis: axis), scale = 0.3 + 3 * dice.unit()
    let move = V(dice.unit(), dice.unit(), dice.unit()) * 500
    func jolt(_ p: V) -> V { move + scale * turn.act(p) }
    examinee.points = examinee.points.mapValues(jolt)
    examinee.places = examinee.places.mapValues(jolt)
}
var given = 0
if let file = flags["--places"]?.last {
    let read = readPlaces(file)
    let bare = examinee.patch()
    for (name, at) in read.at { examinee.places[name] = bare.nearest(to: at).at; given += 1 }
    for (name, point) in read.named {
        guard let n = examinee.named[point], let at = examinee.points[n] else { fail("\(file): \(free[0]) names no point `\(point)`, wanted for the place \(name)") }
        examinee.places[name] = at
        given += 1
    }
}

// The laying, by the places both name.
let shared = target.places.keys.filter { examinee.places[$0] != nil }.sorted()
guard shared.count >= 4 else {
    fail("the examinee names \(shared.count) of the target's \(target.places.count) places" + (shared.isEmpty ? "" : " (\(shared.joined(separator: ", ")))")
        + ": four or more are needed to lay it on the target. A member names a place by naming a cage point as the target names it, or `--places` gives them")
}
let lay = Laying(shared.map { examinee.places[$0]! }, onto: shared.map { target.places[$0]! })
let laidPlaces = examinee.places.mapValues { lay($0) }
let residues = shared.map { simd_distance(laidPlaces[$0]!, target.places[$0]!) * mm }
let whole = examinee.patch { lay($0) }

// The distances. Only the examinee's triangles near the target can be the nearest to it.
var low = V(repeating: .infinity), high = V(repeating: -.infinity)
for t in targetPatch.corners { for p in [t.0, t.1, t.2] { low = simd_min(low, p); high = simd_max(high, p) } }
let room = V(repeating: simd_length(high - low))
let near = whole.within(low - room, high + room)
guard !near.corners.isEmpty else { fail("laid on the target, the examinee has no surface near it") }
let edge = 1 / mm
func each<T>(_ count: Int, _ work: @escaping (Int) -> T) -> [T] {
    var out = [T?](repeating: nil, count: count)
    out.withUnsafeMutableBufferPointer { buffer in
        let cells = UnsafeMutablePointer(buffer.baseAddress!)
        DispatchQueue.concurrentPerform(iterations: count) { cells[$0] = work($0) }
    }
    return out.map { $0! }
}
let targetSamples = targetPatch.samples(edge: edge, regionOnly: true)
let toExaminee = each(targetSamples.count) { near.nearest(to: targetSamples[$0].at).distance }
let examineeSamples = near.samples(edge: edge, regionOnly: false)
let toTarget = each(examineeSamples.count) { i -> Double? in
    let found = targetPatch.nearest(to: examineeSamples[i].at)
    return targetPatch.inRegion[found.triangle] ? found.distance : nil
}
var sums = [0.0, 0.0], areas = [0.0, 0.0], largests = [0.0, 0.0]
var worst = V()
for (sample, d) in zip(targetSamples, toExaminee) {
    sums[0] += d * sample.area; areas[0] += sample.area
    if d > largests[0] { largests[0] = d; if d >= largests[1] { worst = sample.at } }
}
for (sample, d) in zip(examineeSamples, toTarget) {
    guard let d else { continue }
    sums[1] += d * sample.area; areas[1] += sample.area
    if d > largests[1] { largests[1] = d; if d > largests[0] { worst = sample.at } }
}
guard areas[1] > 0 else { fail("laid on the target, none of the examinee's surface lies over the region") }
let means = [sums[0] / areas[0] * mm, sums[1] / areas[1] * mm]
let mean = (means[0] + means[1]) / 2, largest = max(largests[0], largests[1]) * mm

// The marks.
var marks: (mean: Double, largest: Double)?
var marksFrom = ""
if let word = flags["--mark"]?.last {
    let numbers = word.split(separator: ",").compactMap { Double($0) }
    guard numbers.count == 2 else { fail("--mark takes <mean>,<largest> in mm") }
    marks = (numbers[0], numbers[1])
    marksFrom = "--mark"
} else {
    let file = URL(fileURLWithPath: free[1]).deletingLastPathComponent().appendingPathComponent("targets.tsv").path
    if let index = try? String(contentsOfFile: file, encoding: .utf8) {
        var found: [String: Double] = [:]
        for line in index.split(separator: "\n") {
            let cells = line.split(separator: "\t")
            if cells.count >= 3, cells[0] == "mark", let value = Double(cells[2]) { found[String(cells[1])] = value }
        }
        if let a = found["mean"], let b = found["largest"] { marks = (a, b); marksFrom = file }
    }
}
guard let marks else { fail("no marks: give --mark <mean>,<largest>, or a targets.tsv with `mark` lines beside the target") }

let name = URL(fileURLWithPath: free[0]).deletingPathExtension().lastPathComponent
let targetName = URL(fileURLWithPath: free[1]).deletingPathExtension().lastPathComponent
print("\(name) against \(targetName)" + (isMember ? ", read as Liven draws it" : ""))
print("  surface: \(examinee.points.count) points, \(whole.corners.count) triangles, \(near.corners.count) of them near the target; the target's region \(targetPatch.inRegion.filter { $0 }.count) triangles of \(targetPatch.corners.count)")
let missing = target.places.keys.filter { examinee.places[$0] == nil }.sorted()
print("  laid by \(shared.count) of the target's \(target.places.count) places" + (given > 0 ? ", \(given) of them given by --places" : "")
    + String(format: ": scale %.4f, the places then %.2f mm from the target's at the mean and %.2f at most (%@)", lay.scale,
             residues.reduce(0, +) / Double(residues.count), residues.max()!, shared[residues.indices.max { residues[$0] < residues[$1] }!]))
if !missing.isEmpty { print("  not named: " + missing.joined(separator: ", ")) }
let nearestPlace = target.places.min { simd_distance($0.value, worst) < simd_distance($1.value, worst) }!.key
print("")
print(String(format: "  from the target's region to the examinee   mean %6.3f mm   largest %6.3f mm", means[0], largests[0] * mm))
print(String(format: "  from the examinee to the target's region   mean %6.3f mm   largest %6.3f mm", means[1], largests[1] * mm))
print(String(format: "  distance                                   mean %6.3f mm   largest %6.3f mm, near %@", mean, largest, nearestPlace))
print(String(format: "  mark                                       mean %6.3f mm   largest %6.3f mm   (%@)", marks.mean, marks.largest, marksFrom))

// The measures, on both, in the target's frame.
var yard: [String: Double] = [:]
if let file = flags["--yardstick"]?.last {
    for line in text(file).split(separator: "\n") {
        let cells = line.split(separator: "\t")
        if cells.count >= 11, cells[0] == "measure", let mark = Double(cells[10]) { yard[String(cells[1])] = mark }
    }
}
let onTarget = measures(target.places, on: targetPatch), onExaminee = measures(laidPlaces, on: near)
print("")
print("  measure".padding(toLength: 46, withPad: " ", startingAt: 0) + "   target  examinee      off" + (yard.isEmpty ? "" : "     mark"))
var read = 0, outside = 0
for (a, b) in zip(onTarget, onExaminee) {
    let k = a.unit == "mm" ? mm : 1.0
    let form = a.unit.isEmpty ? "%9.3f" : "%9.2f"
    var line = ("  " + a.name).padding(toLength: 46, withPad: " ", startingAt: 0)
    line += a.value.map { String(format: form, $0 * k) } ?? "        -"
    line += b.value.map { String(format: " " + form, $0 * k) } ?? "         -"
    var flag = ""
    if let x = a.value, let y = b.value {
        read += 1
        line += String(format: a.unit.isEmpty ? "%+9.3f" : "%+9.2f", (y - x) * k)
        if let mark = yard[a.name] {
            line += String(format: form, mark)
            if abs(y - x) * k > mark { flag = "  over"; outside += 1 }
        }
    }
    print(line + "   " + a.unit.padding(toLength: 3, withPad: " ", startingAt: 0) + flag)
}
print("  \(read) of \(onTarget.count) measures read on both" + (yard.isEmpty ? "" : ", \(outside) of them over the yardstick's mark") + "; lengths are the examinee's after the laying's one scale")

let over = mean > marks.mean || largest > marks.largest
print("")
print(over ? String(format: "FAILED: %@%@", mean > marks.mean ? String(format: "mean %.3f mm over %.3f. ", mean, marks.mean) : "",
                    largest > marks.largest ? String(format: "largest %.3f mm over %.3f.", largest, marks.largest) : "")
    : String(format: "passed: mean %.3f mm, largest %.3f mm", mean, largest))
exit(over ? 1 : 0)
