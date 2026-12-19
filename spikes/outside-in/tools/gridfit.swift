// gridfit: sets a cage's control points on a target, so the surface Liven draws from the cage is the target's.
// The parts chain's `target-fit` method runs it (`just parts fit <part>`); it is how a part's aim takes its form
// from a mesh and not from tracings.
//
//   gridfit <seed.points> <faces.toml> <target.points> <cage.places> <out.points> [--liven <liven>] [--rounds <n>]
//           [--work <dir>]
//
// <seed.points>   each control point's name and a place to start from, `<name> <x> <y> <z>`, in the target's frame.
// <faces.toml>    a member whose cage block (`cage = { points = [` … `], faces = [` … `# END CAGE`) names the same
//                 points; its order of points and its faces are taken, its places are not.
// <target.points> a target of `atlas targets`, with its `<name>.places` beside it.
// <cage.places>   `place <name> <control point>`: the cage point that stands for each of the target's places.
// <out.points>    the fitted control points, written as the seed is.
//
// The grid is mirrored: a point named `r<row>c<column>` stands at x of 0 or more, its twin `r<row>m<column>` at
// the same place with x negated, and column 0 is the middle line. Only the right half is fitted.
//
// Each round the member is written with the points as they stand and read back as drawn through
// `liven measure --points`. Then
//   - a pinned point, one a place names, moves by what its drawn point lacks of the target's place, so the drawn
//     surface passes through every named place;
//   - every other point moves by the mean of the gaps (a target sample less its nearest point of the drawn
//     surface) of the samples nearest it.
// The samples are the target's region less its `open` points, with each face's middle and edge middles.
// It prints a line a round, and at the end how far each pinned point's drawn point stands from its place.
import Foundation
import simd

typealias V = SIMD3<Double>
func fail(_ s: String) -> Never { FileHandle.standardError.write(("gridfit: " + s + "\n").data(using: .utf8)!); exit(2) }
var args = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
    guard let k = args.firstIndex(of: name) else { return nil }
    guard k + 1 < args.count else { fail("\(name) needs a value") }
    let value = args[k + 1]
    args.removeSubrange(k...(k + 1))
    return value
}
let liven = option("--liven") ?? ".build/incremental/debug/liven"
let rounds = option("--rounds").map { Int($0) ?? 40 } ?? 40
let work = option("--work") ?? NSTemporaryDirectory() + "gridfit-\(getpid())"
guard args.count == 5 else {
    fail("gridfit <seed.points> <faces.toml> <target.points> <cage.places> <out.points> [--liven <liven>] [--rounds <n>] [--work <dir>]")
}
func text(_ f: String) -> String {
    guard let t = try? String(contentsOfFile: f, encoding: .utf8) else { fail("cannot read \(f)") }
    return t
}

var control: [String: V] = [:], order: [String] = []
for l in text(args[0]).split(separator: "\n") where !l.hasPrefix("#") {
    let w = l.split(separator: " ")
    guard w.count == 4, let x = Double(w[1]), let y = Double(w[2]), let z = Double(w[3]) else { fail("\(args[0]): cannot read `\(l)`") }
    control[String(w[0])] = V(x, y, z)
}
let toml = text(args[1])
guard let facesAt = toml.range(of: "], faces = ["), let end = toml.range(of: "# END CAGE") else { fail("no cage block in \(args[1])") }
let faces = String(toml[facesAt.lowerBound..<end.lowerBound])
for l in toml.split(separator: "\n") where l.hasPrefix("  { name = \"") { order.append(String(l.split(separator: "\"")[1])) }
for name in order where control[name] == nil { fail("\(args[0]) gives no place for the cage point \(name)") }

var tv: [Int: V] = [:], tf: [[Int]] = [], region: Set<Int> = [], open: Set<Int> = [], mm = 1.0
for l in text(args[2]).split(separator: "\n") {
    let w = l.split(separator: " ")
    switch w.first {
    case "v": tv[Int(w[1])!] = V(Double(w[2])!, Double(w[3])!, Double(w[4])!)
    case "f": tf.append(w.dropFirst().map { Int($0)! })
    case "region": region.formUnion(w.dropFirst().map { Int($0)! })
    case "open": open.formUnion(w.dropFirst().map { Int($0)! })
    case "mm": mm = Double(w[1])!
    default: break
    }
}
// the target's places, and the cage point each is pinned to
var placeAt: [String: V] = [:]
for l in text((args[2] as NSString).deletingPathExtension + ".places").split(separator: "\n") {
    let w = l.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].split(separator: " ")
    guard w.first == "place" else { continue }
    let n = w.suffix(3).compactMap { Double($0) }
    if n.count == 3 { placeAt[String(w[1])] = V(n[0], n[1], n[2]) }
}
var pin: [String: V] = [:], pinName: [String: String] = [:]
for l in text(args[3]).split(separator: "\n") {
    let w = l.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].split(separator: " ")
    guard w.first == "place", w.count == 3 else { continue }
    let (place, point) = (String(w[1]), String(w[2]))
    guard control[point] != nil else { fail("\(args[3]): `\(point)` is no point of the cage") }
    guard let at = placeAt[place] else { fail("\(args[3]): the target names no place `\(place)`") }
    pin[point] = at
    pinName[point] = place
}

// the target's samples: the region's points less the open ones, and the middles of its region faces and their edges
var samples: [V] = []
for n in region.subtracting(open).sorted() { samples.append(tv[n]!) }
for f in tf where f.allSatisfy(region.contains) && !f.contains(where: open.contains) {
    samples.append(f.map { tv[$0]! }.reduce(V(), +) / Double(f.count))
    for i in f.indices { samples.append((tv[f[i]]! + tv[f[(i + 1) % f.count]]!) / 2) }
}
samples = samples.filter { $0.x >= -0.01 }
// the target whole, each face as triangles, with whether it is the region's: a drawn point whose nearest of these
// is the region's is read against it, as the exam reads the examinee against the target
var whole: [(V, V, V)] = [], wholeMid: [V] = [], wholeReach: [Double] = [], wholeIn: [Bool] = []
for f in tf where f.allSatisfy({ tv[$0] != nil }) {
    let inside = f.allSatisfy(region.contains) && !f.contains(where: open.contains)
    for k in 1..<(f.count - 1) {
        let (p, q, r) = (tv[f[0]]!, tv[f[k]]!, tv[f[k + 1]]!), m = (p + q + r) / 3
        whole.append((p, q, r)); wholeMid.append(m); wholeIn.append(inside)
        wholeReach.append(max(simd_distance(p, m), simd_distance(q, m), simd_distance(r, m)))
    }
}

func nearestOn(_ p: V, _ a: V, _ b: V, _ c: V) -> V {
    let ab = b - a, ac = c - a, ap = p - a
    let d1 = simd_dot(ab, ap), d2 = simd_dot(ac, ap)
    if d1 <= 0, d2 <= 0 { return a }
    let bp = p - b, d3 = simd_dot(ab, bp), d4 = simd_dot(ac, bp)
    if d3 >= 0, d4 <= d3 { return b }
    let vc = d1 * d4 - d3 * d2
    if vc <= 0, d1 >= 0, d3 <= 0 { return a + ab * (d1 / (d1 - d3)) }
    let cp = p - c, d5 = simd_dot(ab, cp), d6 = simd_dot(ac, cp)
    if d6 >= 0, d5 <= d6 { return c }
    let vb = d5 * d2 - d1 * d6
    if vb <= 0, d2 >= 0, d6 <= 0 { return a + ac * (d2 / (d2 - d6)) }
    let va = d3 * d6 - d5 * d4
    if va <= 0, d4 - d3 >= 0, d5 - d6 >= 0 { return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6))) }
    let k = 1 / (va + vb + vc)
    return a + ab * (vb * k) + ac * (vc * k)
}

try? FileManager.default.createDirectory(atPath: work + "/props", withIntermediateDirectories: true)
let member = work + "/props/fitted.toml"
func write() {
    var t = "about = \"a cage being fitted to a target\"\ncategory = \"things\"\nheight = 240\n\n"
    t += "[group.body]\njoint = [0, 0, 0]\n\n[[shape]]\nin = \"body\"\nid = \"skin\"\nkind = \"mesh\"\ncolor = \"#d8a98c\"\nshade = \"#a87459\"\ncage = { points = [\n"
    for name in order { let p = control[name]!; t += String(format: "  { name = \"%@\", at = [%.4f, %.4f, %.4f] },\n", name as NSString, p.x, p.y, p.z) }
    t += faces + "\n"
    try! t.write(toFile: member, atomically: true, encoding: .utf8)
}
func read() -> (v: [Int: V], f: [[Int]], named: [String: Int]) {
    let p = Process(); p.executableURL = URL(fileURLWithPath: liven); p.arguments = ["measure", member, "--points"]
    let pipe = Pipe(), err = Pipe(); p.standardOutput = pipe; p.standardError = err
    do { try p.run() } catch { fail("cannot run \(liven): \(error.localizedDescription)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    guard p.terminationStatus == 0 else { fail(String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)) }
    var v: [Int: V] = [:], f: [[Int]] = [], named: [String: Int] = [:]
    for l in String(decoding: data, as: UTF8.self).split(separator: "\n") {
        let w = l.split(separator: " ")
        if w.first == "v" { v[Int(w[1])!] = V(Double(w[2])!, Double(w[3])!, Double(w[4])!) }
        else if w.first == "f" { f.append(w.dropFirst().map { Int($0)! }) }
        else if w.first == "place", w.count == 3 { named[String(w[1])] = Int(w[2])! }
    }
    return (v, f, named)
}
func twin(_ name: String) -> String {
    guard let c = name.lastIndex(of: "c") else { return name }
    return name.replacingCharacters(in: c...c, with: "m")
}

let right = order.filter { !$0.contains("m") }
// each right-half point's neighbors along the faces' edges, a mirrored neighbor read as its twin on the right
var beside: [String: Set<String>] = [:]
let index = Dictionary(uniqueKeysWithValues: right.enumerated().map { ($1, $0) })
for line in faces.split(separator: "\n") {
    let names = line.split(separator: "\"").enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) }
    guard names.count >= 3, names.allSatisfy({ !$0.contains("m") }) else { continue }
    for k in names.indices {
        let (a, b) = (names[k], names[(k + 1) % names.count])
        beside[a, default: []].insert(b); beside[b, default: []].insert(a)
    }
}
var drawnLast: [String: V] = [:]
// the round kept: of the rounds whose pinned places stand within a tenth of a mm, the one whose largest gap,
// either way, is least
var kept: (round: Int, most: Double, control: [String: V], drawn: [String: V])?
for round in 0...rounds {
    write()
    let s = read()
    var tri: [(V, V, V)] = [], mid: [V] = [], reach: [Double] = []
    for f in s.f {
        let (p, q, r) = (s.v[f[0]]!, s.v[f[1]]!, s.v[f[2]]!), m = (p + q + r) / 3
        guard m.x > -3 else { continue }
        tri.append((p, q, r)); mid.append(m); reach.append(max(simd_distance(p, m), simd_distance(q, m), simd_distance(r, m)))
    }
    var gaps = [V](repeating: V(), count: samples.count)
    gaps.withUnsafeMutableBufferPointer { buf in
        let cells = UnsafeMutablePointer(buf.baseAddress!)
        DispatchQueue.concurrentPerform(iterations: samples.count) { i in
            let p = samples[i]
            var best = Double.infinity, at = p
            for t in tri.indices where simd_distance(p, mid[t]) - reach[t] < best {
                let q = nearestOn(p, tri[t].0, tri[t].1, tri[t].2), d = simd_distance(p, q)
                if d < best { best = d; at = q }
            }
            cells[i] = p - at
        }
    }
    // the other way: each drawn point of the right half against the target, where the region is what is nearest
    let points = s.v.keys.sorted().map { s.v[$0]! }.filter { $0.x >= -0.01 }
    var back = [V?](repeating: nil, count: points.count)
    back.withUnsafeMutableBufferPointer { buf in
        let cells = UnsafeMutablePointer(buf.baseAddress!)
        DispatchQueue.concurrentPerform(iterations: points.count) { i in
            let p = points[i]
            var best = Double.infinity, at = p, found = -1
            for t in whole.indices where simd_distance(p, wholeMid[t]) - wholeReach[t] < best {
                let q = nearestOn(p, whole[t].0, whole[t].1, whole[t].2), d = simd_distance(p, q)
                if d < best { best = d; at = q; found = t }
            }
            cells[i] = found >= 0 && wholeIn[found] ? at - p : nil
        }
    }
    let backSizes = back.compactMap { $0.map { simd_length($0) * mm } }
    let sizes = gaps.map { simd_length($0) * mm }
    if round == rounds {
        let worst = points.indices.filter { back[$0] != nil }.sorted { simd_length(back[$0]!) > simd_length(back[$1]!) }.prefix(6)
        for i in worst {
            let p = points[i], names = right.sorted { simd_distance(s.v[s.named[$0]!]!, p) < simd_distance(s.v[s.named[$1]!]!, p) }.prefix(3)
            print(String(format: "  back %.3f mm at %.2f %.2f %.2f, gap %.2f %.2f %.2f, by ", simd_length(back[i]!) * mm, p.x, p.y, p.z, back[i]!.x, back[i]!.y, back[i]!.z) + names.joined(separator: " "))
        }
        let far = samples.indices.sorted { sizes[$0] > sizes[$1] }.prefix(6)
        for i in far {
            let p = samples[i], names = right.sorted { simd_distance(s.v[s.named[$0]!]!, p) < simd_distance(s.v[s.named[$1]!]!, p) }.prefix(3)
            print(String(format: "  to   %.3f mm at %.2f %.2f %.2f, gap %.2f %.2f %.2f, by ", sizes[i], p.x, p.y, p.z, gaps[i].x, gaps[i].y, gaps[i].z) + names.joined(separator: " "))
        }
    }
    for name in right where s.named[name] == nil { fail("the cage point \(name) is on no face of \(args[1]), so nothing is drawn from it") }
    let drawn = right.map { s.v[s.named[$0]!]! }
    for (k, name) in right.enumerated() { drawnLast[name] = drawn[k] }
    let pinGaps = right.compactMap { name in pin[name].map { simd_distance($0, drawnLast[name]!) * mm } }
    print(String(
        format: "round %2d: %d samples of the right half, mean %.3f mm, most %.3f mm; %d pinned places, most %.3f mm off",
        round, samples.count, sizes.reduce(0, +) / Double(sizes.count), sizes.max()!, pinGaps.count, pinGaps.max() ?? 0)
        + String(format: "; back mean %.3f, most %.3f", backSizes.reduce(0, +) / Double(max(backSizes.count, 1)), backSizes.max() ?? 0))
    let most = max(sizes.max() ?? 0, backSizes.max() ?? 0)
    if (pinGaps.max() ?? 0) <= 0.1, most < (kept?.most ?? .infinity) { kept = (round, most, control, drawnLast) }
    if round == rounds { break }
    // each sample's gap goes to the control points whose drawn points are nearest it, by closeness
    var sum = [V](repeating: V(), count: right.count), weight = [Double](repeating: 0, count: right.count)
    for (i, p) in samples.enumerated() {
        let d = drawn.map { simd_distance($0, p) }
        let near = d.indices.sorted { d[$0] < d[$1] }.prefix(4)
        for k in near { let w = 1 / (d[k] * d[k] + 0.05); sum[k] += gaps[i] * w; weight[k] += w }
    }
    for (i, p) in points.enumerated() {
        guard let gap = back[i] else { continue }
        let d = drawn.map { simd_distance($0, p) }
        let near = d.indices.sorted { d[$0] < d[$1] }.prefix(4)
        for k in near { let w = 1 / (d[k] * d[k] + 0.05); sum[k] += gap * w; weight[k] += w }
    }
    var moves = right.indices.map { k -> V in
        if let at = pin[right[k]] { return at - drawn[k] }
        return weight[k] > 0 ? sum[k] / weight[k] : V()
    }
    // a free point's move is evened with its neighbors', twice, by a half in the first eight rounds and a tenth after, so the net follows its pinned points whole and
    // does not fold; a pinned point's move stands
    for _ in 0..<2 {
        var evened = moves
        for (k, name) in right.enumerated() where pin[name] == nil {
            let around = (beside[name] ?? []).compactMap { index[$0] }
            guard !around.isEmpty else { continue }
            let share = round < 8 ? 0.5 : 0.1
            evened[k] = moves[k] * (1 - share) + around.map { moves[$0] }.reduce(V(), +) / Double(around.count) * share
        }
        moves = evened
    }
    for (k, name) in right.enumerated() {
        var move = moves[k]
        if name.hasSuffix("c0") { move.x = 0 }
        control[name]! += move
        if !name.hasSuffix("c0") { let p = control[name]!; control[twin(name)] = V(-p.x, p.y, p.z) }
    }
}
if let kept {
    control = kept.control
    drawnLast = kept.drawn
    print(String(format: "kept round %d: largest gap %.3f mm", kept.round, kept.most))
} else {
    print("kept the last round: no round set every pinned place within a tenth of a mm")
}
var out = "# Fitted by gridfit to \(args[2]): each cage point's name and place, in the target's frame.\n"
for name in order { let p = control[name]!; out += String(format: "%@ %.4f %.4f %.4f\n", name as NSString, p.x, p.y, p.z) }
do { try out.write(toFile: args[4], atomically: true, encoding: .utf8) } catch { fail("cannot write \(args[4])") }
for name in right.sorted() where pin[name] != nil {
    print(String(format: "  pinned %@ (%@): %.3f mm from its place", name as NSString, pinName[name]! as NSString, simd_distance(pin[name]!, drawnLast[name]!) * mm))
}
