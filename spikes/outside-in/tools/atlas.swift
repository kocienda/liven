// atlas: a part's atlas on MakeHuman's mesh, the second piece of a part's yardstick (the spike's README,
// "The yardstick"). Today it knows one part, the nose.
//
//   atlas make <plain.points> <makehuman/data> --out <nose.atlas>
//   atlas draw <nose.atlas> <member.toml> <member.points> --liven <liven> --work <dir> --out <png>
//              [--turn <pitch>,<yaw>] [--scale <px a unit>] [--canvas <px>] [--center x,y,z] [--wire] [--numbers]
//   atlas measure <nose.atlas> <name>=<member.points>…
//   atlas population <nose.atlas> <plain.points> <makehuman/data> --out <heads.tsv> [--count n] [--seed n] [--spread s]
//   atlas yardstick <nose.atlas> <plain.points> <makehuman/data> --out <nose.yardstick> [--count n] [--seed n]
//              [--spread s] [--carry 0.8]
//   atlas targets <nose.atlas> <plain.points> <makehuman/data> --out <dir> [--people <name>=<points>,…]
//              [--members <dir>] [--ends 2] [--axes 4] [--count n] [--seed n] [--spread s]
//   atlas motions <nose.atlas> <plain.points> <makehuman/data> --out <dir> [--threshold <mm>] [--race <set>]
//              [--sheet <png> --liven <liven> --mhhead <mhhead> --work <dir> [--scale s] [--canvas n] [--yaw d]
//              [--arrows k]]
//
// An atlas is three things. The part's region, a set of MakeHuman's vertex indices. Its anatomical places by
// name, each one vertex index, so a place is exact on every person and from any view. And its measures, numbers
// worked out from the places.
//
// `make` reads the plain man's skin, as `mhhead --points` writes it, and the part's sliders under `targets/`,
// and chooses the region and each place by a rule written below, never by an index typed in: the region is what
// MakeHuman's own sliders that move the whole nose carry, and a place is an extreme of the mesh or of a slider's
// pull inside it. `draw` marks the places on a head Liven draws, turned whole, which is how each rule is checked.
// `measure` prints the measures for each person named.
//
// `yardstick` writes what a measure of one person's nose has to be good to. It samples heads as `population`
// does, sizes each by its eyes (a head from a picture has no true size, so the eyes' distance is the only ruler
// a photograph gives), and for each measure writes the plain man's value, the spread across the sampled heads and
// the mark, a third of that spread: a reading of an individual is of use only where its error is inside the mark.
// It also says which measures carry the nose's shape: measures are taken one at a time, each the one that
// accounts for most of what is left of the spread of the region's points, and those taken before `--carry` of
// the spread is accounted for are marked as needed. It exits 1 where a spread cannot be worked out or the plain
// man stands outside the sampled range.
//
// `targets` writes the noses a model is examined against (`exam.swift`): the plain man, both ends of each of
// the yardstick's main axes, `--ends` spreads out and made from the sliders alone, and each person `--people`
// names. A target is the region and a margin as a surface in the points format, with its places and its
// measures beside it, and `targets.tsv` lists them with each one's distance from the plain man and the mark,
// half the least distance between any two targets. With `--members` each is also written as a cast member and
// a sheet of them all. It exits 1 where an axis end falls more than a quarter short of its spreads.
//
// `motions` writes the part's motion fields, which a muscle is examined against (`exam motion`). It reads every
// expression unit under `targets/expression/units/<set>` and keeps each that moves a point of the region by
// more than `--threshold` mm (0.5 unless given) on the plain man, and a pair's two sides pulled together as a
// field of their own, and the pinch, which has no unit, as the flare reversed until each wing has gone in by a
// quarter of the nostril's width. A field is the targets' surface at the unit's full strength, `<name>.points`, with a
// `d <n> <x> <y> <z>` line for each point moved from rest, the places at full and their moves in
// `<name>.places`, and each measure at full, at rest and its change in `<name>.measures`. `motions.tsv` lists
// every unit read with what it moved, each field's reading (width, the wing feet's rise toward the eyes' line,
// the tip, the root) and its mark, half its distance to the nearest other field, rest counted as one. With
// `--sheet` it draws each field at rest and at full, from the front and at three-quarters, with the moves as
// arrows.
//
// The points file's space is the member's: x to the member's left, y up, z out the front, px of a head 240 tall,
// the same frame for every person, 78.8 px to MakeHuman's unit, a decimeter. So 1 px is 1.269 mm, and the
// measures are printed in mm.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import simd
import UniformTypeIdentifiers

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("atlas: \(words)\n".utf8))
    exit(1)
}

typealias P = [Double]
func sub(_ a: P, _ b: P) -> P { [a[0] - b[0], a[1] - b[1], a[2] - b[2]] }
func add(_ a: P, _ b: P) -> P { [a[0] + b[0], a[1] + b[1], a[2] + b[2]] }
func times(_ a: P, _ k: Double) -> P { [a[0] * k, a[1] * k, a[2] * k] }
func dot(_ a: P, _ b: P) -> Double { a[0] * b[0] + a[1] * b[1] + a[2] * b[2] }
func length(_ a: P) -> Double { dot(a, a).squareRoot() }
func distance(_ a: P, _ b: P) -> Double { length(sub(a, b)) }
/// The angle at `b` between the ways to `a` and to `c`, degrees.
func angle(_ a: P, _ b: P, _ c: P) -> Double {
    let u = sub(a, b), v = sub(c, b)
    return acos(max(-1, min(1, dot(u, v) / (length(u) * length(v))))) * 180 / .pi
}

let pxPerUnit = 78.8
let mm = 100 / pxPerUnit

extension String {
    func leftPadded(_ width: Int) -> String { String(repeating: " ", count: max(0, width - count)) + self }
}

// MARK: The skin

struct Skin {
    var places: [Int: P] = [:]
    var faces: [[Int]] = []
    /// Each point's neighbors along the faces' edges.
    var beside: [Int: Set<Int>] = [:]
    /// The points that share a face with each point, itself among them.
    var around: [Int: Set<Int>] = [:]
    /// Each point's way out of the surface.
    var normals: [Int: P] = [:]

    /// How a point stands against the points around it: above 0 in a hollow, below 0 on a swell, px.
    func bend(_ index: Int) -> Double {
        let others = around[index]!.subtracting([index]).map { places[$0]! }
        let mean = times(others.reduce([0, 0, 0], add), 1 / Double(others.count))
        return dot(sub(mean, places[index]!), normals[index]!)
    }

    init(_ file: String) {
        guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
        for line in text.split(separator: "\n") {
            let words = line.split(separator: " ")
            if words.first == "v", words.count == 5, let index = Int(words[1]) {
                places[index] = words[2...].compactMap { Double($0) }
            } else if words.first == "f" {
                faces.append(words.dropFirst().compactMap { Int($0) })
            }
        }
        guard !places.isEmpty, !faces.isEmpty else { fail("\(file) holds no skin") }
        for face in faces {
            for corner in face.indices {
                let a = face[corner], b = face[(corner + 1) % face.count]
                beside[a, default: []].insert(b)
                beside[b, default: []].insert(a)
            }
            for corner in face { around[corner, default: []].formUnion(face) }
            let u = sub(places[face[1]]!, places[face[0]]!), v = sub(places[face[face.count - 1]]!, places[face[0]]!)
            let square = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
            for corner in face { normals[corner] = add(normals[corner] ?? [0, 0, 0], square) }
        }
        normals = normals.mapValues { times($0, 1 / max(length($0), 1e-12)) }
    }

    /// The point across the head's middle from a point: the nearest to its mirror image.
    func mirror(_ index: Int) -> Int {
        let place = places[index]!
        let image = [-place[0], place[1], place[2]]
        return places.min { distance($0.value, image) < distance($1.value, image) }!.key
    }
}

// MARK: The atlas file

struct Atlas {
    var region: Set<Int> = []
    var fringe: Set<Int> = []
    var places: [(name: String, index: Int, why: String)] = []
    /// Runs of points in order: the midline down the nose's back, and each nostril's rim.
    var lines: [(name: String, points: [Int])] = []

    func line(_ name: String) -> [Int] {
        guard let found = lines.first(where: { $0.name == name }) else { fail("the atlas has no line \(name)") }
        return found.points
    }

    subscript(name: String) -> Int {
        guard let found = places.first(where: { $0.name == name }) else { fail("the atlas has no place \(name)") }
        return found.index
    }

    init() {}
    init(_ file: String) {
        guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
        for line in text.split(separator: "\n") {
            let body = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
            let words = body[0].split(separator: " ")
            guard let first = words.first else { continue }
            switch first {
            case "region": region.formUnion(words.dropFirst().compactMap { Int($0) })
            case "fringe": fringe.formUnion(words.dropFirst().compactMap { Int($0) })
            case "line":
                guard words.count > 2 else { fail("\(file): cannot read \(line)") }
                lines.append((String(words[1]), words.dropFirst(2).compactMap { Int($0) }))
            case "place":
                guard words.count == 3, let index = Int(words[2]) else { fail("\(file): cannot read \(line)") }
                places.append((String(words[1]), index, body.count > 1 ? body[1].trimmingCharacters(in: .whitespaces) : ""))
            default: fail("\(file): cannot read \(line)")
            }
        }
    }

    func text() -> String {
        var out = "# The nose's atlas on MakeHuman's mesh, written by `atlas make`. Indices are MakeHuman's own.\n"
        out += "# region: the points the six sliders that move the nose whole carry at nine tenths of their pull or more.\n"
        out += "# fringe: the points they carry by less, the blend into the cheeks, the brow and the lip.\n"
        out += "# place: a named point. line: named points in order. -r is the member's right, x below 0.\n"
        func rows(_ word: String, _ set: Set<Int>) {
            let sorted = set.sorted()
            for start in stride(from: 0, to: sorted.count, by: 20) {
                out += word + " " + sorted[start..<min(start + 20, sorted.count)].map(String.init).joined(separator: " ") + "\n"
            }
        }
        rows("region", region)
        rows("fringe", fringe)
        for place in places {
            out += "place " + place.name.padding(toLength: 16, withPad: " ", startingAt: 0) + " \(place.index)"
            out += place.why.isEmpty ? "\n" : "  # \(place.why)\n"
        }
        for line in lines { out += "line \(line.name) " + line.points.map(String.init).joined(separator: " ") + "\n" }
        return out
    }
}

// MARK: make

/// A slider's pull on each point of the skin, px.
func pulls(_ data: String, _ name: String, on skin: Skin) -> [Int: P] {
    let file = data + "/targets/" + name + ".target"
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
    var out: [Int: P] = [:]
    for line in text.split(separator: "\n") {
        let words = line.split(separator: " ")
        guard words.count == 4, let index = Int(words[0]), skin.places[index] != nil else { continue }
        out[index] = words[1...].map { (Double($0) ?? 0) * pxPerUnit }
    }
    return out
}

func make(_ skin: Skin, data: String) -> Atlas {
    var atlas = Atlas()
    func pull(_ name: String) -> [Int: P] { pulls(data, "nose/nose-" + name, on: skin) }
    func place(_ index: Int) -> P { skin.places[index]! }

    // The region. Six sliders move the nose whole, each carrying its points by one amount and fading into the
    // face around it. A point's share is the most any of them carries it by, against that slider's most.
    var share: [Int: Double] = [:]
    for name in ["trans-up", "trans-down", "trans-in", "trans-out", "trans-forward", "trans-backward"] {
        let moved = pull(name)
        let most = moved.values.map(length).max() ?? 1
        for (index, by) in moved { share[index] = max(share[index] ?? 0, length(by) / most) }
    }
    // Nine tenths and up is the nose and nothing of the cheek, by the drawing; a point that reaches it apart
    // from the piece that holds the nose's most forward point is left to the fringe.
    let carried = Set(share.filter { $0.value >= 0.9 }.keys)
    var reached: Set<Int> = [carried.max { skin.places[$0]![2] < skin.places[$1]![2] }!]
    var edge = reached
    while !edge.isEmpty {
        edge = Set(edge.flatMap { skin.beside[$0] ?? [] }).intersection(carried).subtracting(reached)
        reached.formUnion(edge)
    }
    atlas.region = reached
    atlas.fringe = Set(share.filter { $0.value > 0.02 }.keys).subtracting(reached)

    // Each place is found on the member's right half, x below 0, and its twin by the mirror.
    let all = atlas.region.union(atlas.fringe)
    let midline = skin.places.filter { abs($0.value[0]) < 0.05 }.map(\.key).sorted(by: >)
    func named(_ name: String, _ index: Int, _ why: String) { atlas.places.append((name, index, why)) }
    func pair(_ name: String, _ index: Int, _ why: String) {
        named(name + "-r", index, why)
        named(name + "-l", skin.mirror(index), "the mirror of \(name)-r")
    }
    /// The point of a set a slider pulls hardest, measured along an axis where one is given.
    func hardest(_ slider: String, in set: [Int], axis: Int? = nil, sign: Double = 1) -> Int {
        // Read in one order, so that where a slider pulls two points alike the same one is chosen every run.
        let moved = pull(slider)
        return set.sorted(by: >).filter { moved[$0] != nil }.max {
            let a = moved[$0]!, b = moved[$1]!
            return axis.map { sign * a[$0] < sign * b[$0] } ?? (length(a) < length(b))
        }!
    }

    // The midline, top to bottom.
    let middle = midline.filter { all.contains($0) }
    let tip = middle.max { place($0)[2] < place($1)[2] }!
    let dorsum = middle.filter { place($0)[1] > place(tip)[1] }
    let root = dorsum.filter { atlas.region.contains($0) }.min { place($0)[2] < place($1)[2] }!
    named("root", root, "the midline's deepest point above the tip, the nasion")
    let brow = midline.filter { place($0)[1] > place(root)[1] && place($0)[1] < place(root)[1] + 25 && place($0)[2] > 60 }
    named("glabella", brow.max { place($0)[2] < place($1)[2] }!, "the midline's most forward point in the 25 px above the root")
    named("rhinion", hardest("hump-incr", in: dorsum, axis: 2), "the midline point nose-hump pushes forward hardest")
    let lobule = pull("point-down")
    let most = lobule.values.map(length).max()!
    let supratip = dorsum.filter { length(lobule[$0] ?? [0, 0, 0]) >= 0.5 * most }.max { place($0)[1] < place($1)[1] }!
    named("supratip", supratip, "the highest midline point nose-point carries by half its pull or more, where the tip's lobe begins")
    named("tip", tip, "the midline's most forward point, the pronasale")
    // Under the tip the midline runs back along the columella to where it turns down onto the lip.
    let under = midline.filter { place($0)[1] < place(tip)[1] && place($0)[1] > place(tip)[1] - 30 && place($0)[2] > 78 }
        .sorted { place($0)[1] > place($1)[1] }
    let base = hardest("scale-vert-decr", in: under, axis: 1)
    named("base", base, "the midline point nose-scale-vert lifts hardest, the subnasale")
    let lip = under.filter { place($0)[1] < place(base)[1] }.max { place($0)[2] < place($1)[2] }!
    named("lip", lip, "the midline's most forward point in the lip below the base, the labrale superius")

    // The sides, on the right half.
    let right = all.filter { place($0)[0] < -0.05 }.sorted(by: >)
    // The region's widest point is in the crease past the wing, so the wing's is the widest that swells.
    let wing = right.filter { atlas.region.contains($0) && skin.bend($0) < 0 }.min { place($0)[0] < place($1)[0] }!
    pair("wing", wing, "the region's widest point that stands on a swell and not in a crease, the alare")
    pair("wing-foot", hardest("scale-horiz-decr", in: Array(right), axis: 0), "the point nose-scale-horiz narrows hardest, in the crease where the wing meets the cheek")
    pair("bridge-top", hardest("width1-incr", in: Array(right), axis: 0, sign: -1), "the point nose-width1 widens hardest")
    pair("bridge-mid", hardest("width2-incr", in: Array(right), axis: 0, sign: -1), "the point nose-width2 widens hardest")
    pair("tip-side", hardest("point-width-decr", in: Array(right), axis: 0), "the point nose-point-width narrows hardest")

    // The nostril. On this mesh it is a shallow pocket, a cap of points and then loops of about fourteen that
    // widen out to the surface. Its deepest point is found looking square at the line from the base to the tip,
    // from below; the rim is the fourth ring of points about it, a ring being the points that share a face with
    // the ring before. Which ring is the rim was read off the drawing from below: the fourth runs along the
    // edge of the hollow's shade, the third is inside it and the fifth is out on the wing and the columella.
    let along = sub(place(tip), place(base))
    let down = times([0, -along[2], along[1]], 1 / length(along))
    func depth(_ index: Int) -> Double { dot(place(index), down) }
    let around = skin.around
    let low = atlas.region.filter { place($0)[0] < -1 && place($0)[1] < place(tip)[1] + 2 && place($0)[1] > place(base)[1] }
    let pit = low.filter { index in around[index]!.allSatisfy { depth($0) >= depth(index) } }.min { depth($0) < depth($1) }!
    pair("nostril-pit", pit, "the deepest point of the pocket, seen from below square to the line from the base to the tip")
    var seen: Set<Int> = [pit], ring: Set<Int> = [pit]
    for _ in 0..<4 {
        ring = Set(ring.flatMap { around[$0]! }).subtracting(seen)
        seen.formUnion(ring)
    }
    // The rim in order, by the angle about its middle seen from below, and its ends along and across it.
    let rim = Array(ring)
    let center = times(rim.map(place).reduce([0, 0, 0], add), 1 / Double(rim.count))
    let across: P = [1, 0, 0]
    let forward: P = [0, down[2], -down[1]]
    func flat(_ index: Int) -> (Double, Double) { let d = sub(place(index), center); return (dot(d, across), dot(d, forward)) }
    var ordered = rim.sorted { atan2(flat($0).1, flat($0).0) < atan2(flat($1).1, flat($1).0) }
    // The ring is not one loop of edges, so by angle alone it doubles back; walked from point to nearest point
    // it runs round once.
    var walk = [ordered.removeFirst()]
    while !ordered.isEmpty {
        let next = ordered.indices.min { distance(place(ordered[$0]), place(walk.last!)) < distance(place(ordered[$1]), place(walk.last!)) }!
        walk.append(ordered.remove(at: next))
    }
    ordered = walk
    // The long axis: the two rim points farthest apart.
    var ends = (ordered[0], ordered[1])
    for a in ordered { for b in ordered where distance(place(a), place(b)) > distance(place(ends.0), place(ends.1)) { ends = (a, b) } }
    let front = place(ends.0)[2] > place(ends.1)[2] ? ends.0 : ends.1
    let back = front == ends.0 ? ends.1 : ends.0
    pair("nostril-front", front, "the end of the rim's longest span nearer the tip")
    pair("nostril-back", back, "the other end of that span, the sill")
    let axis = times(sub(place(front), place(back)), 1 / distance(place(front), place(back)))
    func off(_ index: Int) -> Double {
        let d = sub(place(index), place(back))
        let square = sub(d, times(axis, dot(d, axis)))
        return length(square) * (square[0] < 0 ? -1 : 1)
    }
    pair("nostril-outer", ordered.min { off($0) < off($1) }!, "the rim point farthest from that span on the wing's side")
    pair("nostril-inner", ordered.max { off($0) < off($1) }!, "the rim point farthest from that span on the columella's side")
    let fronts = [place(front), place(skin.mirror(front))]
    let columella = under.filter { place($0)[1] >= place(base)[1] }.min {
        abs(place($0)[1] - fronts[0][1]) + abs(place($0)[2] - fronts[0][2]) < abs(place($1)[1] - fronts[0][1]) + abs(place($1)[2] - fronts[0][2])
    }!
    named("columella", columella, "the midline point nearest the line between the two nostrils' fronts")

    atlas.lines.append(("dorsum", ([root] + dorsum.filter { place($0)[1] < place(root)[1] } + [tip]).sorted { place($0)[1] > place($1)[1] }))
    atlas.lines.append(("nostril-r", ordered))
    atlas.lines.append(("nostril-l", ordered.map(skin.mirror)))
    return atlas
}

// MARK: measure

/// The nose's measures on one person's skin: lengths in mm, angles in degrees, shares as numbers.
func measures(_ atlas: Atlas, on skin: Skin) -> [(name: String, value: Double, unit: String)] {
    func at(_ name: String) -> P {
        guard let place = skin.places[atlas[name]] else { fail("the skin lacks the point of \(name)") }
        return place
    }
    func span(_ a: String, _ b: String) -> Double { distance(at(a), at(b)) * mm }
    /// A measure taken on each side and averaged.
    func sides(_ measure: (String) -> Double) -> Double { (measure("-r") + measure("-l")) / 2 }
    func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
    let root = at("root"), tip = at("tip"), base = at("base"), supratip = at("supratip")
    let feet = times(add(at("wing-foot-r"), at("wing-foot-l")), 0.5)

    // The hump: how far the nose's back stands in front of the straight line from the root to the supratip,
    // at most, in the head's middle plane; below 0 where the back is scooped.
    let chord = sub(supratip, root)
    let out: P = [0, chord[2], -chord[1]]
    let forward = times(out, (out[2] >= 0 ? 1 : -1) / length(out))
    let stands = atlas.line("dorsum").compactMap { skin.places[$0] }
        .filter { $0[1] < root[1] && $0[1] > supratip[1] }.map { dot(sub($0, root), forward) }
    let hump = (stands.max() ?? 0) > -(stands.min() ?? 0) ? (stands.max() ?? 0) : (stands.min() ?? 0)

    var rows: [(String, Double, String)] = []
    rows.append(("length, root to base", span("root", "base"), "mm"))
    rows.append(("back, root to tip", span("root", "tip"), "mm"))
    rows.append(("protrusion, base to tip", span("base", "tip"), "mm"))
    // The tip is a point of the mesh, and on a hooked nose the foremost point is above it, so the depth is
    // taken to whichever point of the back stands farthest forward.
    let foremost = atlas.line("dorsum").compactMap { skin.places[$0]?[2] }.max() ?? tip[2]
    rows.append(("depth, wing feet to the foremost point", (foremost - feet[2]) * mm, "mm"))
    rows.append(("width, wing to wing", span("wing-r", "wing-l"), "mm"))
    rows.append(("width at the wing feet", span("wing-foot-r", "wing-foot-l"), "mm"))
    rows.append(("width of the bridge, top", span("bridge-top-r", "bridge-top-l"), "mm"))
    rows.append(("width of the bridge, middle", span("bridge-mid-r", "bridge-mid-l"), "mm"))
    rows.append(("width of the tip", span("tip-side-r", "tip-side-l"), "mm"))
    rows.append(("hump", hump * mm, "mm"))
    rows.append(("angle at the root, brow to tip", angle(at("glabella"), root, tip), "deg"))
    rows.append(("angle at the tip, root to base", angle(root, tip, base), "deg"))
    rows.append(("angle at the base, columella to lip", angle(at("columella"), base, at("lip")), "deg"))
    rows.append(("slope of the back from upright", degrees(atan2(tip[2] - root[2], root[1] - tip[1])), "deg"))
    rows.append(("tip above level, from the base", degrees(atan2(tip[1] - base[1], tip[2] - base[2])), "deg"))
    rows.append(("nostril length", sides { span("nostril-front" + $0, "nostril-back" + $0) }, "mm"))
    rows.append(("nostril width", sides { span("nostril-inner" + $0, "nostril-outer" + $0) }, "mm"))
    rows.append(("nostril axis from the midline, from below", sides {
        let run = sub(at("nostril-front" + $0), at("nostril-back" + $0))
        return degrees(atan2(abs(run[0]), run[2]))
    }, "deg"))
    rows.append(("columella's share of base to tip", span("base", "columella") / span("base", "tip"), ""))
    rows.append(("width over length", span("wing-r", "wing-l") / span("root", "base"), ""))
    return rows
}

// MARK: population

/// Numbers by chance from a seed, the same every run.
struct Dice {
    var state: UInt64
    mutating func unit() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }
    mutating func normal() -> Double { (-2 * log(max(unit(), 1e-12))).squareRoot() * cos(2 * .pi * unit()) }
}

/// The nose's sliders that keep the two sides alike, each with its two ends.
let noseSliders: [(name: String, less: String, more: String)] = [
    ("base", "down", "up"), ("compression", "compress", "uncompress"), ("curve", "concave", "convex"),
    ("flaring", "decr", "incr"), ("greek", "decr", "incr"), ("hump", "decr", "incr"),
    ("nostrils-angle", "down", "up"), ("nostrils-width", "decr", "incr"), ("point", "down", "up"),
    ("point-width", "decr", "incr"), ("scale-depth", "decr", "incr"), ("scale-horiz", "decr", "incr"),
    ("scale-vert", "decr", "incr"), ("septumangle", "decr", "incr"), ("trans", "backward", "forward"),
    ("trans", "down", "up"), ("volume", "decr", "incr"), ("width1", "decr", "incr"), ("width2", "decr", "incr"),
    ("width3", "decr", "incr"),
]
let races = ["african", "asian", "caucasian"], sexes = ["female", "male"], ages = ["young", "old"]

/// A head as a setting: how much of each race, of male, of old, and each nose slider from -1 to 1.
struct Setting {
    var race: [Double] = [0, 0, 1]
    var male = 1.0
    var old = 0.0
    var nose = [Double](repeating: 0, count: noseSliders.count)

    /// The weight of every target the setting uses.
    var weights: [String: Double] {
        var out: [String: Double] = [:]
        for (sex, s) in zip(sexes, [1 - male, male]) {
            for (age, a) in zip(ages, [1 - old, old]) where s * a > 0 {
                out["macrodetails/universal-\(sex)-\(age)-averagemuscle-averageweight"] = s * a
                for (race, r) in zip(races, race) where r > 0 { out["macrodetails/\(race)-\(sex)-\(age)"] = r * s * a }
            }
        }
        for (slider, amount) in zip(noseSliders, nose) where amount != 0 {
            out["nose/nose-\(slider.name)-\(amount > 0 ? slider.more : slider.less)"] = abs(amount)
        }
        return out
    }
}

/// Heads made from settings, on the plain man's skin: every point is a sum of the targets' pulls.
struct Heads {
    let plain: Skin
    let data: String
    var kept: [String: [Int: P]] = [:]
    var bare: [Int: P]

    init(plain: Skin, data: String) {
        self.plain = plain
        self.data = data
        bare = plain.places
        for (name, weight) in Setting().weights {
            for (index, by) in pulls(data, name, on: plain) { bare[index] = sub(bare[index]!, times(by, weight)) }
        }
    }

    mutating func skin(_ setting: Setting) -> Skin {
        var skin = plain
        skin.places = bare
        for (name, weight) in setting.weights {
            if kept[name] == nil { kept[name] = pulls(data, name, on: plain) }
            for (index, by) in kept[name]! { skin.places[index] = add(skin.places[index]!, times(by, weight)) }
        }
        return skin
    }
}

/// The largest axes of a table's spread, rows being samples: each axis's share of the whole spread and, for each
/// row, how far along it the row stands. Worked on the rows' own products, so a table may be far wider than tall.
func axes(_ rows: [[Double]], count: Int) -> (shares: [Double], scores: [[Double]], directions: [[Double]]) {
    let n = rows.count, width = rows[0].count
    let mean = (0..<width).map { column in rows.reduce(0) { $0 + $1[column] } / Double(n) }
    let centered = rows.map { row in zip(row, mean).map(-) }
    var gram = [[Double]](repeating: [Double](repeating: 0, count: n), count: n)
    for a in 0..<n { for b in a..<n {
        let value = zip(centered[a], centered[b]).reduce(0) { $0 + $1.0 * $1.1 }
        gram[a][b] = value
        gram[b][a] = value
    } }
    let whole = (0..<n).reduce(0) { $0 + gram[$1][$1] }
    var shares: [Double] = [], scores: [[Double]] = [], directions: [[Double]] = []
    var dice = Dice(state: 7)
    for _ in 0..<min(count, n - 1) {
        var vector = (0..<n).map { _ in dice.normal() }
        var value = 0.0
        for _ in 0..<300 {
            var next = gram.map { row in zip(row, vector).reduce(0) { $0 + $1.0 * $1.1 } }
            value = next.reduce(0) { $0 + $1 * $1 }.squareRoot()
            guard value > 1e-12 else { break }
            next = next.map { $0 / value }
            let moved = zip(next, vector).reduce(0) { $0 + abs($1.0 - $1.1) }
            vector = next
            if moved < 1e-10 { break }
        }
        guard value > 1e-9 * whole else { break }
        shares.append(value / whole)
        scores.append(vector.map { $0 * value.squareRoot() })
        var direction = [Double](repeating: 0, count: width)
        for row in 0..<n { for column in 0..<width { direction[column] += vector[row] * centered[row][column] } }
        directions.append(direction.map { $0 / value.squareRoot() })
        for a in 0..<n { for b in 0..<n { gram[a][b] -= value * vector[a] * vector[b] } }
    }
    return (shares, scores, directions)
}

/// The eyes' corners on the plain man: the skin points nearest and farthest from the midline about each eye's
/// ball. An eye's middle is halfway between its two corners.
func eyeCorners(_ plainFile: String, _ plain: Skin) -> [Int] {
    var corners: [Int] = []
    for line in (try? String(contentsOfFile: plainFile, encoding: .utf8))?.split(separator: "\n") ?? [] where line.hasPrefix("s ") {
        let n = line.split(separator: " ").dropFirst().compactMap { Double($0) }
        let near = plain.places.keys.sorted().filter { distance(plain.places[$0]!, Array(n[0..<3])) < 1.25 * n[3] }
        guard let inner = near.min(by: { abs(plain.places[$0]![0]) < abs(plain.places[$1]![0]) }),
            let outer = near.max(by: { abs(plain.places[$0]![0]) < abs(plain.places[$1]![0]) })
        else { fail("no skin about an eye of \(plainFile)") }
        corners += [inner, outer]
    }
    guard corners.count == 4 else { fail("\(plainFile) does not hold two eyes") }
    return corners
}
func eyeSpan(_ skin: Skin, _ corners: [Int]) -> Double {
    func middle(_ a: Int, _ b: Int) -> P { [0, 1, 2].map { (skin.places[a]![$0] + skin.places[b]![$0]) / 2 } }
    return distance(middle(corners[0], corners[1]), middle(corners[2], corners[3]))
}

/// The yardstick: each measure's spread across heads sized by their eyes, its mark, and which measures carry
/// the shape.
func yardstick(_ atlas: Atlas, plainFile: String, data: String, count: Int, seed: UInt64, spread: Double, carry: Double, out: String) {
    let plain = Skin(plainFile)
    let corners = eyeCorners(plainFile, plain)
    let plainSpan = eyeSpan(plain, corners)
    var heads = Heads(plain: plain, data: data)
    var dice = Dice(state: seed)
    let region = atlas.region.sorted()
    let plainRows = measures(atlas, on: plain)
    let names = plainRows.map(\.name), units = plainRows.map(\.unit)
    var table: [[Double]] = [], shapes: [[Double]] = []
    for _ in 0..<count {
        // The same heads `population` samples from the same seed.
        var setting = Setting()
        var race = (0..<3).map { _ in pow(dice.unit(), 3) }
        race[Int(dice.unit() * 3)] += 1
        setting.race = race.map { $0 / race.reduce(0, +) }
        setting.male = min(1, max(0, (dice.unit() < 0.5 ? 0.1 : 0.9) + 0.1 * dice.normal()))
        setting.old = dice.unit()
        setting.nose = setting.nose.map { _ in min(1, max(-1, spread * dice.normal())) }
        let skin = heads.skin(setting)
        let scale = plainSpan / eyeSpan(skin, corners)
        table.append(measures(atlas, on: skin).map { $0.unit == "mm" ? $0.value * scale : $0.value })
        let held = region.map { skin.places[$0]! }
        let center = times(held.reduce([0, 0, 0], add), 1 / Double(held.count))
        shapes.append(held.flatMap { times(sub($0, center), scale) })
    }

    var failures: [String] = []
    var means: [Double] = [], spreads: [Double] = [], sorted: [[Double]] = []
    for column in names.indices {
        let values = table.map { $0[column] }
        let mean = values.reduce(0, +) / Double(count)
        let deviation = (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(count - 1)).squareRoot()
        means.append(mean)
        spreads.append(deviation)
        sorted.append(values.sorted())
        if !deviation.isFinite || deviation <= 0 { failures.append("\(names[column]): no spread across the sampled heads") }
        if plainRows[column].value < values.min()! || plainRows[column].value > values.max()! {
            failures.append("\(names[column]): the plain man's \(plainRows[column].value) stands outside the sampled heads' \(values.min()!) to \(values.max()!)")
        }
    }

    // Which measures carry the shape. The shape is the region's points about their own middle, as their main
    // axes; a measure accounts for the part of that spread that goes up and down with it. Measures are taken one
    // at a time, each the one that accounts for most of what the ones before it left.
    let shaped = axes(shapes, count: 30)
    var left = shaped.scores
    let held = shaped.shares.reduce(0, +)
    var candidates: [[Double]] = names.indices.map { column in table.map { ($0[column] - means[column]) / max(spreads[column], 1e-12) } }
    let whole = left.reduce(0) { $0 + $1.reduce(0) { $0 + $1 * $1 } } / held
    var rank = [Int](repeating: 0, count: names.count), carried = [Double](repeating: 0, count: names.count), alone = carried
    func product(_ a: [Double], _ b: [Double]) -> Double { zip(a, b).reduce(0) { $0 + $1.0 * $1.1 } }
    for column in names.indices {
        alone[column] = left.reduce(0) { $0 + pow(product(candidates[column], $1), 2) } / product(candidates[column], candidates[column]) / whole
    }
    var sum = 0.0, taken: Set<Int> = []
    for step in 1...names.count {
        var best = -1, most = -1.0
        for column in names.indices where !taken.contains(column) {
            let size = product(candidates[column], candidates[column])
            // A measure the ones before it already say, to a hundredth of its own spread, has nothing to add.
            guard size > 0.01 * Double(count) else { continue }
            let gain = left.reduce(0) { $0 + pow(product(candidates[column], $1), 2) } / size
            if gain > most { (best, most) = (column, gain) }
        }
        guard best >= 0 else { break }
        let x = candidates[best], size = product(x, x)
        for axis in left.indices { let k = product(x, left[axis]) / size; for row in x.indices { left[axis][row] -= k * x[row] } }
        for column in names.indices where column != best { let k = product(x, candidates[column]) / size; for row in x.indices { candidates[column][row] -= k * x[row] } }
        taken.insert(best)
        sum += most / whole
        rank[best] = step
        carried[best] = sum
    }
    // Needed: the measures taken before `carry` of the spread was accounted for, the one that crosses it included.
    var need = [Bool](repeating: false, count: names.count)
    for column in names.indices where rank[column] > 0 {
        let before = names.indices.filter { rank[$0] > 0 && rank[$0] < rank[column] }.map { carried[$0] }.max() ?? 0
        need[column] = before < carry
    }

    print("\(count) heads, seed \(seed), each nose slider by chance about 0 with spread \(spread); every length sized by the eyes, to the plain man's \(String(format: "%.1f", plainSpan * mm)) mm between their middles\n")
    print("measure".padding(toLength: 44, withPad: " ", startingAt: 0) + "    plain     mean   spread       5%      95%     mark  alone  taken  to here  needed")
    var text = "# The nose's yardstick, written by `atlas yardstick`: what a reading of one person's nose is held to.\n"
    text += "# \(count) heads sampled from MakeHuman's sliders (seed \(seed), spread \(spread)), every length sized by the eyes:\n"
    text += "# scaled so the middles of the eyes stand as far apart as the plain man's, \(String(format: "%.1f", plainSpan * mm)) mm. The spread is the standard\n"
    text += "# deviation across those heads, the sliders' and not real people's. The mark is a third of it.\n"
    text += "# alone: the share of the spread of the region's points that goes with this measure by itself.\n"
    text += "# taken, to here: the order measures are taken in, each the one that accounts for most of what is left, and\n"
    text += "# the share accounted for once it is taken. needed: taken before \(carry) of the spread was accounted for.\n"
    text += "# Tab-separated. A `measure` line: name, unit, plain man, mean, spread, 5%, 95%, least, most, mark, alone, taken, to here, needed.\n"
    text += "# An `axis` line: a main axis of the measures, its share of their spread, and the measures that weigh most on it.\n"
    for column in names.indices {
        let s = sorted[column]
        let low = s[Int(0.05 * Double(count - 1))], high = s[Int(0.95 * Double(count - 1))]
        let form = units[column].isEmpty ? "%.3f" : "%.2f"
        let cells = [plainRows[column].value, means[column], spreads[column], low, high, s.first!, s.last!, spreads[column] / 3].map { String(format: form, $0) }
        text += (["measure", names[column], units[column].isEmpty ? "-" : units[column]] + cells
            + [String(format: "%.3f", alone[column]), String(rank[column]), String(format: "%.3f", carried[column]), need[column] ? "yes" : "no"]).joined(separator: "\t") + "\n"
        print(names[column].padding(toLength: 44, withPad: " ", startingAt: 0)
            + [0, 1, 2, 3, 4, 7].map { cells[$0].leftPadded(9) }.joined()
            + String(format: "%7.2f%7d%9.2f", alone[column], rank[column], carried[column]) + "  " + (need[column] ? "yes" : "   ") + "   " + units[column])
    }
    let order = names.indices.filter { rank[$0] > 0 }.sorted { rank[$0] < rank[$1] }
    print("\nin the order taken: " + order.map { String(format: "%@ (%.0f%%)", names[$0].split(separator: ",")[0] as CVarArg, carried[$0] * 100) }.joined(separator: ", "))
    print("needed, taken before \(Int(carry * 100))% of the shape's spread was accounted for: " + order.filter { need[$0] }.map { String(names[$0].split(separator: ",")[0]) }.joined(separator: ", "))

    let scaled = table.map { row in row.indices.map { (row[$0] - means[$0]) / max(spreads[$0], 1e-12) } }
    let measured = axes(scaled, count: 8)
    print("\nmain axes of the measures (share of their spread; the measures that weigh most on each):")
    var total = 0.0
    for (number, share) in measured.shares.enumerated() {
        total += share
        let direction = measured.directions[number]
        let size = direction.reduce(0) { $0 + $1 * $1 }.squareRoot()
        let heavy = direction.indices.sorted { abs(direction[$0]) > abs(direction[$1]) }.prefix(4)
            .map { String(format: "%+.2f %@", direction[$0] / size, names[$0].split(separator: ",")[0] as CVarArg) }
        print(String(format: "  %d  %4.1f%%  (to here %5.1f%%)  ", number + 1, share * 100, total * 100) + heavy.joined(separator: "; "))
        text += ["axis", String(number + 1), String(format: "%.3f", share), heavy.joined(separator: "; ")].joined(separator: "\t") + "\n"
    }
    do { try text.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print("\nwrote \(out)")
    if !failures.isEmpty {
        print("\nFAILED:")
        for failure in failures { print("  " + failure) }
        exit(1)
    }
}

func population(_ atlas: Atlas, plain: Skin, data: String, count: Int, seed: UInt64, spread: Double, out: String) {
    var heads = Heads(plain: plain, data: data)
    var dice = Dice(state: seed)
    var settings: [Setting] = [], table: [[Double]] = [], shapes: [[Double]] = []
    var names: [String] = [], units: [String] = []
    let region = atlas.region.sorted()
    for _ in 0..<count {
        var setting = Setting()
        // One race leads and the others are mixed in a little; a sex with a little of the other; any age.
        var race = (0..<3).map { _ in pow(dice.unit(), 3) }
        race[Int(dice.unit() * 3)] += 1
        setting.race = race.map { $0 / race.reduce(0, +) }
        setting.male = min(1, max(0, (dice.unit() < 0.5 ? 0.1 : 0.9) + 0.1 * dice.normal()))
        setting.old = dice.unit()
        setting.nose = setting.nose.map { _ in min(1, max(-1, spread * dice.normal())) }
        let skin = heads.skin(setting)
        let rows = measures(atlas, on: skin)
        if names.isEmpty { (names, units) = (rows.map(\.name), rows.map(\.unit)) }
        settings.append(setting)
        table.append(rows.map(\.value))
        // The shape apart from where the head stands: a body's height carries the whole head, so each nose is
        // read about its own middle.
        let held = region.map { skin.places[$0]! }
        let center = times(held.reduce([0, 0, 0], add), 1 / Double(held.count))
        shapes.append(held.flatMap { sub($0, center) })
    }

    var text = (races + ["male", "old"] + noseSliders.map { "\($0.name)@\($0.less)@\($0.more)" } + names).joined(separator: "\t") + "\n"
    for (setting, row) in zip(settings, table) {
        text += (setting.race + [setting.male, setting.old] + setting.nose + row).map { String(format: "%.3f", $0) }.joined(separator: "\t") + "\n"
    }
    do { try text.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }

    print("\(count) heads, seed \(seed), each nose slider by chance about 0 with spread \(spread), held to -1…1\n")
    print("measure".padding(toLength: 44, withPad: " ", startingAt: 0) + "     mean   spread    least     most")
    var means: [Double] = [], spreads: [Double] = []
    for column in names.indices {
        let values = table.map { $0[column] }
        let mean = values.reduce(0, +) / Double(count)
        let deviation = (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(count - 1)).squareRoot()
        means.append(mean)
        spreads.append(deviation)
        let form = units[column].isEmpty ? "%9.2f%9.2f%9.2f%9.2f" : "%9.1f%9.1f%9.1f%9.1f"
        print(names[column].padding(toLength: 44, withPad: " ", startingAt: 0) + String(format: form, mean, deviation, values.min()!, values.max()!) + "   " + units[column])
    }

    // Which measures say the same thing: pairs that move together.
    let scaled = table.map { row in row.indices.map { (row[$0] - means[$0]) / max(spreads[$0], 1e-12) } }
    print("\nmeasures that move together, by 0.8 or more:")
    for a in names.indices { for b in names.indices where b > a {
        let together = scaled.reduce(0) { $0 + $1[a] * $1[b] } / Double(count - 1)
        if abs(together) >= 0.8 { print(String(format: "  %+.2f  %@  /  %@", together, names[a], names[b])) }
    } }

    // The main axes of the measures, each measure in units of its own spread.
    let measured = axes(scaled, count: 8)
    print("\nmain axes of the measures (share of the spread; the measures that weigh most on each):")
    var sum = 0.0
    for (number, share) in measured.shares.enumerated() {
        sum += share
        let direction = measured.directions[number]
        let size = direction.reduce(0) { $0 + $1 * $1 }.squareRoot()
        let heavy = direction.indices.sorted { abs(direction[$0]) > abs(direction[$1]) }.prefix(4)
            .map { String(format: "%+.2f %@", direction[$0] / size, names[$0].split(separator: ",")[0] as CVarArg) }
        print(String(format: "  %d  %4.1f%%  (to here %5.1f%%)  ", number + 1, share * 100, sum * 100) + heavy.joined(separator: "; "))
    }

    // The main axes of the shape itself: the region's points, px.
    let shaped = axes(shapes, count: 30)
    print("\nmain axes of the region's shape, \(region.count) points (share of the spread, and the px a point moves at one spread, at most):")
    sum = 0
    var line = ""
    for (number, share) in shaped.shares.enumerated() {
        sum += share
        if number < 12 {
            let direction = shaped.directions[number]
            let deviation = (shaped.scores[number].reduce(0) { $0 + $1 * $1 } / Double(count - 1)).squareRoot()
            let most = stride(from: 0, to: direction.count, by: 3).map { length(Array(direction[$0..<($0 + 3)])) }.max()! * deviation
            print(String(format: "  %2d  %4.1f%%  (to here %5.1f%%)  %4.1f px", number + 1, share * 100, sum * 100, most))
        }
        for mark in [0.9, 0.95, 0.99] where sum >= mark && sum - share < mark { line += String(format: "  %.0f%% by %d axes;", mark * 100, number + 1) }
    }
    print("  " + line)
    print("\nwrote \(out)")
}

// MARK: draw

struct View {
    var pitch = 0.0, yaw = 0.0
    var scale = 16.0
    var canvas = 1200
    var center: P = [0, 0, 0]

    /// A member's point as the drawing shows it: px from the top left, and how near the viewer.
    func seen(_ p: P) -> (x: Double, y: Double, depth: Double) {
        let turned = self.turned(p), middle = self.turned(center)
        let half = Double(canvas) / 2
        return (half + scale * (turned[0] - middle[0]), half - scale * (turned[1] - middle[1]), turned[2])
    }
    /// Turned about x and then about y, as a use's `turn = [pitch, yaw, 0]` turns its member.
    func turned(_ p: P) -> P {
        let a = pitch * .pi / 180, b = yaw * .pi / 180
        let y = p[1] * cos(a) - p[2] * sin(a), z = p[1] * sin(a) + p[2] * cos(a)
        return [p[0] * cos(b) + z * sin(b), y, -p[0] * sin(b) + z * cos(b)]
    }
    /// Where the member's origin lands, a use's `at`.
    // The camera in `liven` below stands 20 canvases back with a lens 20 times the default's, which sees the
    // same picture: a head drawn this large and turned would otherwise reach behind the default camera.
    var origin: (x: Double, y: Double) { let o = seen([0, 0, 0]); return (o.x, o.y) }
}

/// How near the viewer the skin stands at each pixel.
func depths(_ skin: Skin, _ view: View) -> [Double] {
    let side = view.canvas
    var depths = [Double](repeating: -.infinity, count: side * side)
    let screen = skin.places.mapValues { view.seen($0) }
    for face in skin.faces where face.count >= 3 {
        for corner in 1..<(face.count - 1) {
            let a = screen[face[0]]!, b = screen[face[corner]]!, c = screen[face[corner + 1]]!
            let area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
            guard abs(area) > 1e-9 else { continue }
            let left = max(0, Int(min(a.x, b.x, c.x).rounded(.down))), right = min(side - 1, Int(max(a.x, b.x, c.x).rounded(.up)))
            let top = max(0, Int(min(a.y, b.y, c.y).rounded(.down))), bottom = min(side - 1, Int(max(a.y, b.y, c.y).rounded(.up)))
            guard left <= right, top <= bottom else { continue }
            for row in top...bottom {
                for column in left...right {
                    let x = Double(column) + 0.5, y = Double(row) + 0.5
                    let u = ((b.x - x) * (c.y - y) - (c.x - x) * (b.y - y)) / area
                    let v = ((c.x - x) * (a.y - y) - (a.x - x) * (c.y - y)) / area
                    let w = 1 - u - v
                    guard u >= -1e-6, v >= -1e-6, w >= -1e-6 else { continue }
                    let depth = u * a.depth + v * b.depth + w * c.depth
                    if depth > depths[row * side + column] { depths[row * side + column] = depth }
                }
            }
        }
    }
    return depths
}

func liven(_ liven: String, work: String, member: String, view: View, with: String = "") -> CGImage {
    let name = URL(fileURLWithPath: member).deletingPathExtension().lastPathComponent
    let manager = FileManager.default
    try? manager.createDirectory(atPath: work + "/props", withIntermediateDirectories: true)
    try? manager.removeItem(atPath: work + "/props/\(name).toml")
    do { try manager.copyItem(atPath: member, toPath: work + "/props/\(name).toml") } catch {
        fail("cannot copy \(member) into \(work)/props")
    }
    let setting = with.isEmpty ? "" : "\nwith = { " + with + " }"
    let movie = """
        size = [\(view.canvas), \(view.canvas)]
        fps = 30
        end = 1
        [style]
        name = "neomod"
        [light]
        sky = "#cfd6dd"
        from = [-0.3, 0.3, 0.9]
        [camera]
        kind = "orthographic"
        at = [\(view.canvas / 2), \(view.canvas / 2), \(view.canvas * 20)]
        lens = 720
        [[shape]]
        cast-member = "\(name)"
        at = [\(view.origin.x), \(view.origin.y)]
        size = \(240 * view.scale)
        turn = [\(view.pitch), \(view.yaw), 0]\(setting)

        """
    let moviePath = work + "/atlas.liven", picture = work + "/atlas.png"
    do { try movie.write(toFile: moviePath, atomically: true, encoding: .utf8) } catch { fail("cannot write \(moviePath)") }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: liven)
    process.arguments = ["still", moviePath, "--at", "0", "--out", picture]
    process.standardOutput = FileHandle.nullDevice
    do { try process.run() } catch { fail("cannot run \(liven)") }
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { fail("liven could not draw the head") }
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: picture) as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { fail("cannot read \(picture)") }
    return image
}

func draw(_ atlas: Atlas, skin: Skin, view: View, under: CGImage?, wire: Bool, numbers: Bool, out: String) {
    let side = view.canvas
    let context = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(red: 0.2, green: 0.22, blue: 0.25, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: side, height: side))
    if let under { context.draw(under, in: CGRect(x: 0, y: 0, width: side, height: side)) }
    let depth = depths(skin, view)
    let screen = skin.places.mapValues { view.seen($0) }
    func inside(_ p: (x: Double, y: Double, depth: Double)) -> Bool { p.x >= 0 && p.y >= 0 && p.x < Double(side) && p.y < Double(side) }
    func shown(_ index: Int) -> Bool {
        let p = screen[index]!
        guard inside(p) else { return false }
        return p.depth >= depth[Int(p.y) * side + Int(p.x)] - 0.6
    }
    func point(_ index: Int) -> CGPoint { CGPoint(x: screen[index]!.x, y: Double(side) - screen[index]!.y) }
    func label(_ words: String, at: CGPoint, size: CGFloat, color: CGColor) {
        let font = CTFontCreateWithName("Menlo-Bold" as CFString, size, nil)
        let text = NSAttributedString(string: words, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ])
        context.textPosition = at
        CTLineDraw(CTLineCreateWithAttributedString(text), context)
    }

    let all = atlas.region.union(atlas.fringe)
    if wire {
        context.setLineWidth(1)
        for face in skin.faces where face.contains(where: all.contains) {
            for corner in face.indices {
                let a = face[corner], b = face[(corner + 1) % face.count]

                let both = shown(a) && shown(b)
                let whole = atlas.region.contains(a) && atlas.region.contains(b)
                context.setStrokeColor(CGColor(red: whole ? 0.1 : 0.9, green: whole ? 0.9 : 0.6, blue: 0.3, alpha: both ? 0.8 : 0.15))
                context.move(to: point(a))
                context.addLine(to: point(b))
                context.strokePath()
            }
        }
    }
    if numbers {
        for index in all.sorted() where shown(index) {
            let p = point(index)
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fillEllipse(in: CGRect(x: p.x - 1.5, y: p.y - 1.5, width: 3, height: 3))
            label(String(index), at: CGPoint(x: p.x + 2, y: p.y + 2), size: 9, color: CGColor(red: 1, green: 1, blue: 0.6, alpha: 1))
        }
    }
    for place in atlas.places {
        let p = point(place.index), seen = shown(place.index)
        let color = CGColor(red: 1, green: 0.15, blue: 0.45, alpha: 1)
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineWidth(2)
        let disc = CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10)
        if seen { context.fillEllipse(in: disc) } else { context.strokeEllipse(in: disc) }
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.65))
        let width = CGFloat(place.name.count) * 8.5 + 6
        context.fill(CGRect(x: p.x + 8, y: p.y - 6, width: width, height: 16))
        label(place.name, at: CGPoint(x: p.x + 11, y: p.y - 2), size: 13, color: CGColor(red: 1, green: 1, blue: 1, alpha: seen ? 1 : 0.6))
    }
    for line in atlas.lines {
        context.setStrokeColor(CGColor(red: 0.2, green: 0.8, blue: 1, alpha: 0.9))
        context.setLineWidth(2)
        let closed = line.name.hasPrefix("nostril")
        for (number, index) in line.points.enumerated() where closed || number + 1 < line.points.count {
            let next = line.points[(number + 1) % line.points.count]
            guard shown(index) || shown(next) else { continue }
            context.move(to: point(index))
            context.addLine(to: point(next))
            context.strokePath()
        }
    }
    guard let image = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("cannot write \(out)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fail("cannot write \(out)") }
}

// MARK: targets

typealias V = SIMD3<Double>
func v(_ p: P) -> V { V(p[0], p[1], p[2]) }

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

/// A surface as triangles, each face fanned from its first corner, with which of them lie in the region.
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

    /// The triangle nearest a point and how far it is, every triangle tried that could be nearer.
    func nearest(to p: V) -> (distance: Double, triangle: Int) {
        var best = Double.infinity, found = -1
        for t in corners.indices where simd_distance(p, middles[t]) - reaches[t] < best {
            let d = simd_distance(p, atlasNearest(p, corners[t]))
            if d < best { (best, found) = (d, t) }
        }
        return (best, found)
    }

    /// Points spread evenly over the triangles, each with the area it stands for: a triangle is cut in four until
    /// no edge is longer than `edge`, and each piece gives its middle. Only the region's triangles where asked.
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
}
func atlasNearest(_ p: V, _ t: (V, V, V)) -> V { nearest(p, t.0, t.1, t.2) }

/// The turn, one scale and move that bring points nearest their partners, by least squares (Horn's way: the turn
/// is the largest axis of a four-by-four table of the points' products).
func lay(_ from: [V], onto: [V]) -> (V) -> V {
    let n = Double(from.count)
    let a = from.reduce(V(), +) / n, b = onto.reduce(V(), +) / n
    var s = simd_double3x3()
    for (x, y) in zip(from, onto) {
        let u = x - a, w = y - b
        s += simd_double3x3(columns: (u * w.x, u * w.y, u * w.z))
    }
    // s[column][row]: column the partner's axis, row the point's.
    func S(_ i: Int, _ j: Int) -> Double { s[j][i] }
    var table: [[Double]] = [
        [S(0, 0) + S(1, 1) + S(2, 2), S(1, 2) - S(2, 1), S(2, 0) - S(0, 2), S(0, 1) - S(1, 0)],
        [0, S(0, 0) - S(1, 1) - S(2, 2), S(0, 1) + S(1, 0), S(2, 0) + S(0, 2)],
        [0, 0, -S(0, 0) + S(1, 1) - S(2, 2), S(1, 2) + S(2, 1)],
        [0, 0, 0, -S(0, 0) - S(1, 1) + S(2, 2)],
    ]
    for i in 0..<4 { for j in 0..<i { table[i][j] = table[j][i] } }
    let shift = table.reduce(0) { $0 + $1.reduce(0) { $0 + abs($1) } }
    var q = [1.0, 0, 0, 0]
    for _ in 0..<5000 {
        var next = (0..<4).map { i in (0..<4).reduce(shift * q[i]) { $0 + table[i][$1] * q[$1] } }
        let size = next.reduce(0) { $0 + $1 * $1 }.squareRoot()
        next = next.map { $0 / size }
        let moved = zip(next, q).reduce(0) { $0 + abs($1.0 - $1.1) }
        q = next
        if moved < 1e-15 { break }
    }
    let turn = simd_quatd(ix: q[1], iy: q[2], iz: q[3], r: q[0])
    var over = 0.0, under = 0.0
    for (x, y) in zip(from, onto) {
        over += simd_dot(y - b, turn.act(x - a))
        under += simd_length_squared(x - a)
    }
    let scale = over / under
    return { b + scale * turn.act($0 - a) }
}

/// How far two surfaces stand apart over the region, px: the examinee is laid on the target by the places both
/// name; then from every sample of the target's region to the examinee's surface, and from every sample of the
/// examinee whose nearest point of the target is in the region to the target. The mean is the two means' mean,
/// each weighted by area; the largest is the larger of the two.
func apart(_ target: Patch, _ examinee: Patch, edge: Double) -> (mean: Double, largest: Double) {
    var sums = [0.0, 0.0], areas = [0.0, 0.0], largest = 0.0
    for sample in target.samples(edge: edge, regionOnly: true) {
        let d = examinee.nearest(to: sample.at).distance
        sums[0] += d * sample.area; areas[0] += sample.area; largest = max(largest, d)
    }
    for sample in examinee.samples(edge: edge, regionOnly: false) {
        let found = target.nearest(to: sample.at)
        guard target.inRegion[found.triangle] else { continue }
        sums[1] += found.distance * sample.area; areas[1] += sample.area; largest = max(largest, found.distance)
    }
    return ((sums[0] / areas[0] + sums[1] / max(areas[1], 1e-12)) / 2, largest)
}

/// Solves a small square set of equations by elimination.
func solve(_ a: [[Double]], _ b: [Double]) -> [Double] {
    var a = a, b = b
    let n = b.count
    for column in 0..<n {
        let pivot = (column..<n).max { abs(a[$0][column]) < abs(a[$1][column]) }!
        a.swapAt(column, pivot); b.swapAt(column, pivot)
        guard abs(a[column][column]) > 1e-14 else { continue }
        for row in (column + 1)..<n {
            let k = a[row][column] / a[column][column]
            guard k != 0 else { continue }
            for j in column..<n { a[row][j] -= k * a[column][j] }
            b[row] -= k * b[column]
        }
    }
    var x = [Double](repeating: 0, count: n)
    for row in stride(from: n - 1, through: 0, by: -1) {
        let rest = ((row + 1)..<n).reduce(0) { $0 + a[row][$1] * x[$1] }
        x[row] = abs(a[row][row]) > 1e-14 ? (b[row] - rest) / a[row][row] : 0
    }
    return x
}

/// What is kept of a skin for a target or a motion field: the region, its fringe, the places, and a ring of faces
/// more; then every face all of whose corners are kept. A point whose kept faces do not join edge to edge into one
/// fan loses the lesser fans, so the surface is one sheet a cage can hold.
func keptSheet(_ atlas: Atlas, _ plain: Skin) -> (used: [Int], faces: [[Int]]) {
    var kept = atlas.region.union(atlas.fringe).union(atlas.places.map(\.index)).union(atlas.lines.flatMap(\.points))
    kept.formUnion(kept.flatMap { plain.around[$0] ?? [] })
    var faces = plain.faces.filter { $0.allSatisfy(kept.contains) }
    while true {
        var drop: Set<Int> = []
        var of: [Int: [Int]] = [:]
        for (f, face) in faces.enumerated() { for corner in face { of[corner, default: []].append(f) } }
        for (_, mine) in of where mine.count > 1 {
            var fans: [[Int]] = []
            var left = Set(mine)
            while let first = left.first {
                var fan = [first], edge = [first]
                left.remove(first)
                while !edge.isEmpty {
                    let near = left.filter { f in edge.contains { Set(faces[$0]).intersection(faces[f]).count >= 2 } }
                    left.subtract(near); fan += near; edge = Array(near)
                }
                fans.append(fan)
            }
            if fans.count > 1 { for fan in fans.sorted(by: { $0.count > $1.count }).dropFirst() { drop.formUnion(fan) } }
        }
        if drop.isEmpty { break }
        faces = faces.enumerated().filter { !drop.contains($0.offset) }.map(\.element)
    }
    let used = Set(faces.flatMap { $0 }).sorted()
    for place in atlas.places where !used.contains(place.index) { fail("the place \(place.name) is not on the kept surface") }
    guard atlas.region.isSubset(of: used) else { fail("the kept surface does not hold the whole region") }
    return (used, faces)
}

/// The points inside each opening's rim: for every line of the atlas named for a place `<line's stem>-pit-<side>`
/// (the nose's `nostril-r` and `nostril-l`), the points reached from that pit along the faces' edges without
/// crossing the line. A target's surface there is not read by the exam: MakeHuman's nostril is a shallow dish, a
/// real one is a tube and a maquette's a hole, so inside the rim the target says nothing true of a nose. With a
/// hole cut along the rim, the plain man against himself read 4.99 mm at most, the pit standing 4.44 mm from
/// the rim; no nose with an open nostril could have passed. The rim itself is read.
func openings(_ atlas: Atlas, _ skin: Skin) -> Set<Int> {
    var open: Set<Int> = []
    for line in atlas.lines {
        let parts = line.name.split(separator: "-")
        guard parts.count == 2, let pit = atlas.places.first(where: { $0.name == "\(parts[0])-pit-\(parts[1])" })?.index else { continue }
        let rim = Set(line.points)
        guard !rim.contains(pit) else { continue }
        var inside: Set<Int> = [pit], edge = [pit]
        while let at = edge.popLast() {
            for next in skin.beside[at] ?? [] where !rim.contains(next) && !inside.contains(next) { inside.insert(next); edge.append(next) }
        }
        guard inside.count < atlas.region.count / 4 else { fail("the line \(line.name) does not close round its pit: \(inside.count) points reached") }
        open.formUnion(inside)
    }
    return open
}

/// The part's targets: about a dozen noses as surfaces, the exam the inside-out model is set against. The plain
/// man; both ends of each of the first `axes` main axes of the measures, `ends` spreads from the plain man, each
/// made from the nose's sliders alone; and the people named, each sized by the eyes. A target is the region and a
/// margin, the fringe and a ring of faces more, written as `<name>.points`, `<name>.places` and `<name>.measures`.
func targets(_ atlas: Atlas, plainFile: String, data: String, count: Int, seed: UInt64, spread: Double, ends: Double, axisCount: Int,
             people: [(name: String, file: String)], out: String, members: String?) {
    let plain = Skin(plainFile)
    let corners = eyeCorners(plainFile, plain)
    let plainSpan = eyeSpan(plain, corners)
    var heads = Heads(plain: plain, data: data)
    var dice = Dice(state: seed)
    let plainRows = measures(atlas, on: plain)
    let names = plainRows.map(\.name), units = plainRows.map(\.unit)
    func sized(_ skin: Skin) -> [Double] {
        let scale = plainSpan / eyeSpan(skin, corners)
        return measures(atlas, on: skin).map { $0.unit == "mm" ? $0.value * scale : $0.value }
    }

    // The same heads the yardstick samples from the same seed, for the same axes.
    var table: [[Double]] = []
    for _ in 0..<count {
        var setting = Setting()
        var race = (0..<3).map { _ in pow(dice.unit(), 3) }
        race[Int(dice.unit() * 3)] += 1
        setting.race = race.map { $0 / race.reduce(0, +) }
        setting.male = min(1, max(0, (dice.unit() < 0.5 ? 0.1 : 0.9) + 0.1 * dice.normal()))
        setting.old = dice.unit()
        setting.nose = setting.nose.map { _ in min(1, max(-1, spread * dice.normal())) }
        table.append(sized(heads.skin(setting)))
    }
    let means = names.indices.map { c in table.reduce(0) { $0 + $1[c] } / Double(count) }
    let spreads = names.indices.map { c in (table.reduce(0) { $0 + ($1[c] - means[c]) * ($1[c] - means[c]) } / Double(count - 1)).squareRoot() }
    func standard(_ row: [Double]) -> [Double] { row.indices.map { (row[$0] - means[$0]) / max(spreads[$0], 1e-12) } }
    let main = axes(table.map(standard), count: max(axisCount, 8))
    let along = main.directions.map { d -> [Double] in let size = d.reduce(0) { $0 + $1 * $1 }.squareRoot(); return d.map { $0 / size } }
    let reach = main.scores.map { ($0.reduce(0) { $0 + $1 * $1 } / Double(count - 1)).squareRoot() }
    let plainStandard = standard(plainRows.map(\.value))
    /// How far a nose stands from the plain man along each main axis, in that axis's spreads.
    func scores(_ row: [Double]) -> [Double] {
        let z = standard(row)
        return along.indices.map { k in zip(z, plainStandard).enumerated().reduce(0) { $0 + ($1.element.0 - $1.element.1) * along[k][$1.offset] } / reach[k] }
    }

    /// The sliders, each held to -1…1, whose nose stands nearest the place asked for along the main axes, in each
    /// axis's spreads, with a little weight on leaving a slider alone. Eight axes are held, which carry nine tenths
    /// of the measures' spread; held to all twenty measures at once the sliders run out before two spreads.
    func sliders(for wanted: [Double]) -> [Double] {
        let ridge = 0.02, n = noseSliders.count
        func miss(_ s: [Double]) -> [Double] {
            var setting = Setting()
            setting.nose = s
            return zip(scores(sized(heads.skin(setting))), wanted).map { $0 - $1 }
        }
        func cost(_ s: [Double], _ r: [Double]) -> Double { r.reduce(0) { $0 + $1 * $1 } + ridge * s.reduce(0) { $0 + $1 * $1 } }
        var s = [Double](repeating: 0, count: n)
        var r = miss(s), damp = 0.1
        for _ in 0..<40 {
            var columns: [[Double]] = []
            for j in 0..<n {
                var up = s, down = s
                up[j] = min(1, s[j] + 0.05); down[j] = max(-1, s[j] - 0.05)
                let a = miss(up), b = miss(down)
                columns.append(zip(a, b).map { ($0 - $1) / (up[j] - down[j]) })
            }
            var stepped = false
            for _ in 0..<8 {
                var a = [[Double]](repeating: [Double](repeating: 0, count: n), count: n), b = [Double](repeating: 0, count: n)
                for i in 0..<n {
                    for j in 0..<n { a[i][j] = zip(columns[i], columns[j]).reduce(0) { $0 + $1.0 * $1.1 } }
                    a[i][i] += ridge + damp
                    b[i] = -(zip(columns[i], r).reduce(0) { $0 + $1.0 * $1.1 } + ridge * s[i])
                }
                let trial = zip(s, solve(a, b)).map { min(1, max(-1, $0 + $1)) }
                let trialMiss = miss(trial)
                if cost(trial, trialMiss) < cost(s, r) - 1e-9 {
                    (s, r, damp, stepped) = (trial, trialMiss, damp / 3, true)
                    break
                }
                damp *= 4
            }
            if !stepped { break }
        }
        return s
    }

    // The targets, each a name, what it is, and its skin in the plain man's frame.
    var made: [(name: String, what: String, skin: Skin, sliders: [Double]?)] = [("plain", "the plain man", plain, nil)]
    func slug(_ name: String) -> String { String(name.split(separator: ",")[0]).replacingOccurrences(of: " ", with: "-") }
    for k in 0..<axisCount {
        let heavy = along[k].indices.max { abs(along[k][$0]) < abs(along[k][$1]) }!
        for side in [-1.0, 1.0] {
            // `more` is the end where the axis's heaviest measure is larger.
            let sign = side * (along[k][heavy] >= 0 ? 1 : -1)
            let wanted = along.indices.map { $0 == k ? sign * ends : 0 }
            let found = sliders(for: wanted)
            var setting = Setting()
            setting.nose = found
            made.append(("axis\(k + 1)-\(side < 0 ? "less" : "more")-\(slug(names[heavy]))",
                         "axis \(k + 1), \(ends) spreads toward \(side < 0 ? "less" : "more") \(names[heavy].split(separator: ",")[0])", heads.skin(setting), found))
        }
    }
    for person in people {
        var skin = Skin(person.file)
        let scale = plainSpan / eyeSpan(skin, corners)
        skin.places = skin.places.mapValues { times($0, scale) }
        made.append((person.name, String(format: "a drawn person, sized by the eyes (times %.3f)", scale), skin, nil))
    }


    let (used, faces) = keptSheet(atlas, plain)
    let open = openings(atlas, plain)

    func patch(_ skin: Skin, _ move: (V) -> V = { $0 }) -> Patch {
        var out = Patch()
        for face in faces {
            let at = face.map { move(v(skin.places[$0]!)) }, region = face.allSatisfy(atlas.region.contains) && !face.contains(where: open.contains)
            for corner in 1..<(face.count - 1) { out.add(at[0], at[corner], at[corner + 1], region: region) }
        }
        return out
    }

    let manager = FileManager.default
    try? manager.createDirectory(atPath: out, withIntermediateDirectories: true)
    if let members { try? manager.createDirectory(atPath: members + "/props", withIntermediateDirectories: true) }
    func write(_ text: String, _ file: String) { do { try text.write(toFile: file, atomically: true, encoding: .utf8) } catch { fail("cannot write \(file)") } }
    let plainPatch = patch(plain)
    let plainPlaces = atlas.places.map { v(plain.places[$0.index]!) }
    var index = "# The nose's targets, written by `atlas targets`: \(count) heads, seed \(seed), spread \(spread); axis ends \(ends) spreads from the plain man.\n"
    index += "# Tab-separated. A `target` line: name, what it is, its mean and largest distance from the plain man in mm as the exam\n"
    index += "# reads them (laid on by the 28 places; over the region less the inside of each nostril's rim, both ways), how far it stands from the plain man along each of\n"
    index += "# the first \(axisCount) main axes in that axis's spreads, and its nose sliders in the order `sliders` gives, - where it has none.\n"
    index += "sliders\t" + noseSliders.map { "\($0.name):\($0.less)/\($0.more)" }.joined(separator: " ") + "\n"
    print("target".padding(toLength: 36, withPad: " ", startingAt: 0) + "   mean  largest   along the axes, spreads" + String(repeating: " ", count: max(0, 8 * axisCount - 22)) + "  most slider")
    var fromPlain: [(name: String, mean: Double, largest: Double)] = []
    for target in made {
        // The surface.
        var text = "# \(target.name): \(target.what). A target of the nose, written by `atlas targets`.\n"
        text += "# The atlas's region and a margin, on MakeHuman's own indices: x to the member's left, y up, z out the front,\n"
        text += "# px of a head 240 tall. `mm`: mm to the px. `region`: the points that are the nose; the rest is the margin.\n"
        text += "# `open`: the points inside each nostril's rim, where the surface is a dish no nose has and the exam reads nothing.\n"
        text += String(format: "mm %.5f\n", mm)
        let region = atlas.region.sorted()
        for start in stride(from: 0, to: region.count, by: 20) { text += "region " + region[start..<min(start + 20, region.count)].map(String.init).joined(separator: " ") + "\n" }
        let opened = open.sorted()
        for start in stride(from: 0, to: opened.count, by: 20) { text += "open " + opened[start..<min(start + 20, opened.count)].map(String.init).joined(separator: " ") + "\n" }
        for point in used { let p = target.skin.places[point]!; text += String(format: "v %d %.3f %.3f %.3f\n", point, p[0], p[1], p[2]) }
        for face in faces { text += "f " + face.map(String.init).joined(separator: " ") + "\n" }
        write(text, "\(out)/\(target.name).points")
        // The places.
        text = "# \(target.name): the atlas's places on it, px in the frame of \(target.name).points. name, MakeHuman's index, x, y, z.\n"
        for place in atlas.places { let p = target.skin.places[place.index]!; text += String(format: "place %@ %d %.3f %.3f %.3f\n", place.name, place.index, p[0], p[1], p[2]) }
        write(text, "\(out)/\(target.name).places")
        // The measures.
        let rows = measures(atlas, on: target.skin)
        text = "# \(target.name): the nose's measures on it. Tab-separated: name, unit, value.\n"
        for row in rows { text += ["measure", row.name, row.unit.isEmpty ? "-" : row.unit, String(format: row.unit.isEmpty ? "%.3f" : "%.2f", row.value)].joined(separator: "\t") + "\n" }
        write(text, "\(out)/\(target.name).measures")

        // How far it stands from the plain man, as the exam reads it.
        let onto = lay(atlas.places.map { v(target.skin.places[$0.index]!) }, onto: plainPlaces)
        let gap = apart(plainPatch, patch(target.skin, onto), edge: 1 / mm)
        fromPlain.append((target.name, gap.mean * mm, gap.largest * mm))
        let stands = scores(rows.map(\.value))
        let most = target.sliders.map { $0.map(abs).max()! }
        index += (["target", target.name, target.what, String(format: "%.3f", gap.mean * mm), String(format: "%.3f", gap.largest * mm)]
            + stands.prefix(axisCount).map { String(format: "%+.2f", $0) } + [target.sliders.map { $0.map { String(format: "%+.3f", $0) }.joined(separator: " ") } ?? "-"]).joined(separator: "\t") + "\n"
        print(target.name.padding(toLength: 36, withPad: " ", startingAt: 0) + String(format: "%7.2f%9.2f   ", gap.mean * mm, gap.largest * mm)
            + stands.prefix(axisCount).map { String(format: "%+8.2f", $0) }.joined() + (most.map { String(format: "%13.2f", $0) } ?? ""))

        // The same surface as a cast member Liven draws, about the region's middle, each place a named point.
        if let members {
            let held = region.map { v(target.skin.places[$0]!) }
            let middle = held.reduce(V(), +) / Double(held.count)
            var named: [Int: String] = [:]
            for place in atlas.places { named[place.index] = place.name }
            var toml = "about = \"a target of the nose: \(target.what)\"\ncategory = \"things\"\nheight = 240\n\n"
            toml += "# Written by spikes/outside-in/tools/atlas.swift (`atlas targets`) from MakeHuman's CC0 assets. Do not edit by hand.\n"
            toml += "# SPACE. x to the member's left, y up, z out of its front, px of a head 240 tall, about the region's middle.\n\n"
            toml += "[group.body]\njoint = [0, 0, 0]\n\n[[shape]]\nin = \"body\"\nid = \"skin\"\nkind = \"mesh\"\ncolor = \"#c99a7c\"\nfinish = \"lit\"\ncage = { points = [\n"
            for point in used {
                let p = v(target.skin.places[point]!) - middle
                let at = String(format: "[%.3f, %.3f, %.3f]", p.x, p.y, p.z)
                toml += named[point].map { "  { name = \"\($0)\", at = \(at) },\n" } ?? "  \(at),\n"
            }
            let place = Dictionary(uniqueKeysWithValues: used.enumerated().map { ($0.element, $0.offset) })
            toml += "], faces = [\n" + faces.map { "  [" + $0.map { String(place[$0]!) }.joined(separator: ", ") + "],\n" }.joined() + "] }\n"
            write(toml, "\(members)/props/nose-\(target.name).toml")
        }
    }

    // The mark, from the targets themselves: half the least distance between any two of them, for the mean and
    // for the largest alike. A nose that stands nearer a target than half its distance to the nearest other
    // target cannot pass as two targets at once, and a looser mark would let one setting pass as both.
    var pairs: [(a: Int, b: Int)] = []
    for a in made.indices { for b in made.indices where b > a { pairs.append((a, b)) } }
    var gaps = [(mean: Double, largest: Double)](repeating: (0, 0), count: pairs.count)
    let patches = made.map { patch($0.skin) }
    let spots = made.map { target in atlas.places.map { v(target.skin.places[$0.index]!) } }
    gaps.withUnsafeMutableBufferPointer { buffer in
        let cells = UnsafeMutablePointer(buffer.baseAddress!)
        DispatchQueue.concurrentPerform(iterations: pairs.count) { n in
            let (a, b) = pairs[n]
            let onto = lay(spots[b], onto: spots[a])
            let gap = apart(patches[a], patch(made[b].skin, onto), edge: 1 / mm)
            cells[n] = (gap.mean * mm, gap.largest * mm)
        }
    }
    let nearMean = gaps.indices.min { gaps[$0].mean < gaps[$1].mean }!, nearLargest = gaps.indices.min { gaps[$0].largest < gaps[$1].largest }!
    let markMean = gaps[nearMean].mean / 2, markLargest = gaps[nearLargest].largest / 2
    func pair(_ n: Int) -> String { "\(made[pairs[n].a].name) and \(made[pairs[n].b].name)" }
    index += String(format: "mark\tmean\t%.3f\thalf the least mean distance between two targets, %.3f mm, between %@\n", markMean, gaps[nearMean].mean, pair(nearMean))
    index += String(format: "mark\tlargest\t%.3f\thalf the least largest distance between two targets, %.3f mm, between %@\n", markLargest, gaps[nearLargest].largest, pair(nearLargest))
    write(index, "\(out)/targets.tsv")
    print(String(format: "\nmark: mean %.3f mm, half the %.3f between %@; largest %.3f mm, half the %.3f between %@", markMean, gaps[nearMean].mean, pair(nearMean), markLargest, gaps[nearLargest].largest, pair(nearLargest)))

    // The sheet: every target from the front, in profile and from below, three targets a row.
    if let members {
        let cell = 300.0, across = 3, block = 3 * cell + 40, tall = cell + 50
        let width = Double(across) * block + 40, height = Double((made.count + across - 1) / across) * tall + 30
        var movie = "# The nose's targets, each from the front, in profile and from 60 degrees below. Written by `atlas targets`.\n"
        movie += "size = [\(Int(width)), \(Int(height))]\nfps = 30\nend = 1\n\n[style]\nname = \"neomod\"\n\n[light]\nsky = \"#cfd6dd\"\nfrom = [-0.3, 0.3, 0.9]\n\n"
        movie += "[camera]\nkind = \"orthographic\"\nat = [\(Int(width / 2)), \(Int(height / 2)), \(Int(max(width, height) * 20))]\nlens = 720\n"
        for (number, target) in made.enumerated() {
            let left = 40 + Double(number % across) * block, top = 20 + Double(number / across) * tall
            for (view, turn) in ["[0, 0, 0]", "[0, 90, 0]", "[-60, 0, 0]"].enumerated() {
                movie += "\n[[shape]]\ncast-member = \"nose-\(target.name)\"\nat = [\(left + (Double(view) + 0.5) * cell), \(top + cell / 2)]\nsize = 600\nturn = \(turn)\n"
            }
            movie += "\n[[shape]]\nkind = \"text\"\ntext = \"\(target.name)\"\ncolor = \"#ffffff\"\nshadow = false\nat = [\(left + 1.5 * cell), \(top + cell + 18)]\nsize = [\(3 * cell), 26]\n"
        }
        write(movie, "\(members)/sheet.liven")
    }
    print("kept \(used.count) points and \(faces.count) faces a target: the region's \(atlas.region.count) and a margin")
    print("wrote \(made.count) targets and targets.tsv into \(out)")

    // A target that is not a nose's worth away from the plain man, or an axis end that did not get where it was
    // sent, is a failure.
    var failures: [String] = []
    for (number, target) in made.enumerated() where target.name.hasPrefix("axis") {
        let k = (number - 1) / 2
        let stood = scores(measures(atlas, on: target.skin).map(\.value))[k]
        if abs(abs(stood) - ends) > 0.25 * ends { failures.append(String(format: "%@ stands %+.2f spreads along its axis, not %g", target.name, stood, ends)) }
    }
    if !failures.isEmpty {
        print("\nFAILED:")
        for failure in failures { print("  " + failure) }
        exit(1)
    }
}

// MARK: motions

/// A motion field: where one expression unit, or a left and right pair of them together, takes each point of the
/// skin at full strength, as a pull a point, px.
struct MotionField {
    var name: String
    var what: String
    var units: [String]
    var pulls: [Int: P]
    /// How hard its units are pulled to draw it: 1 for a unit as written.
    var strength = 1.0
}

/// What the sheet of the fields is drawn with.
struct MotionSheet {
    var png: String, liven: String, mhhead: String, work: String
    var scale = 4.2, canvas = 400, yaw = 40.0, arrows = 5.0
}

/// A point's share of a sheet's area: a third of each triangle about it, each face fanned from its first corner.
func areaShares(_ faces: [[Int]], _ places: [Int: P]) -> [Int: Double] {
    var out: [Int: Double] = [:]
    for face in faces where face.count >= 3 {
        for corner in 1..<(face.count - 1) {
            let a = v(places[face[0]]!), b = v(places[face[corner]]!), c = v(places[face[corner + 1]]!)
            let third = simd_length(simd_cross(b - a, c - a)) / 6
            for n in [face[0], face[corner], face[corner + 1]] { out[n, default: 0] += third }
        }
    }
    return out
}

func bitmap(_ width: Int, _ height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func savePNG(_ context: CGContext, _ out: String) {
    guard let image = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("cannot write \(out)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fail("cannot write \(out)") }
}

/// The part's motion fields, the fifth piece of its yardstick. Every expression unit of one of MakeHuman's three
/// sets is read; a unit that moves a point of the atlas's region by `threshold` mm or more is kept, and a left
/// and a right unit both kept are also written together. A field is the kept sheet at the unit's full strength, in
/// the targets' space and format, with each moved point's pull beside it, the places' moves and the measures'
/// changes. `motions.tsv` lists every unit read, each field, what each does to the part as the photographs were
/// ruled, and each field's mark, half its distance from the nearest other field, rest among them.
func motions(_ atlas: Atlas, plainFile: String, data: String, race: String, threshold: Double, out: String, sheet: MotionSheet?) {
    let plain = Skin(plainFile)
    let (used, faces) = keptSheet(atlas, plain)
    let region = atlas.region.sorted()
    let shares = areaShares(faces, plain.places)
    let regionArea = region.reduce(0) { $0 + (shares[$1] ?? 0) }
    let zero: P = [0, 0, 0]
    /// How far two fields stand apart over the region, mm: the mean by area, the largest and where.
    func apart(_ a: [Int: P], _ b: [Int: P] = [:]) -> (mean: Double, largest: Double, at: Int) {
        var sum = 0.0, largest = 0.0, at = region[0]
        for n in region {
            let d = length(sub(a[n] ?? zero, b[n] ?? zero)) * mm
            sum += d * (shares[n] ?? 0)
            if d > largest { (largest, at) = (d, n) }
        }
        return (sum / regionArea, largest, at)
    }
    func nearestPlace(_ index: Int) -> String {
        atlas.places.min { distance(plain.places[$0.index]!, plain.places[index]!) < distance(plain.places[$1.index]!, plain.places[index]!) }!.name
    }

    // The survey: every unit of the set, kept or not.
    let folder = data + "/targets/expression/units/" + race
    guard let files = try? FileManager.default.contentsOfDirectory(atPath: folder) else { fail("cannot list \(folder)") }
    let units = files.filter { $0.hasSuffix(".target") }.map { String($0.dropLast(7)) }.sorted()
    guard !units.isEmpty else { fail("\(folder) holds no unit") }
    let others = races.filter { $0 != race && FileManager.default.fileExists(atPath: data + "/targets/expression/units/" + $0) }
    var index = "# The nose's motion fields, written by `atlas motions`: MakeHuman's expression units, the set `\(race)`, on the plain man.\n"
    index += "# Tab-separated. A `unit` line, one for every unit read: name, kept or below, the largest move of a point of the atlas's\n"
    index += "# region in mm, the mean over the region by area, how many of its \(region.count) points move by the threshold or more, the place\n"
    index += "# nearest the largest move, the largest move anywhere on the head's skin, and how far the other sets' unit stands from this one\n"
    index += "# over the region at most.\n"
    index += String(format: "threshold\t%.2f\tmm: a unit is kept where a point of the region moves by this or more at full strength\n", threshold)
    print("unit".padding(toLength: 32, withPad: " ", startingAt: 0) + "       largest   mean  points  near             on the skin  other sets")
    var kept: [(name: String, pulls: [Int: P])] = []
    for unit in units {
        let by = pulls(data, "expression/units/\(race)/\(unit)", on: plain)
        let size = apart(by)
        let moved = region.filter { length(by[$0] ?? zero) * mm >= threshold }.count
        let whole = (by.values.map { length($0) }.max() ?? 0) * mm
        let strays = others.map { apart(by, pulls(data, "expression/units/\($0)/\(unit)", on: plain)).largest }.max() ?? 0
        let keep = size.largest >= threshold
        if keep { kept.append((unit, by)) }
        index += ["unit", unit, keep ? "kept" : "below", String(format: "%.3f", size.largest), String(format: "%.3f", size.mean), String(moved),
                  size.largest > 0 ? nearestPlace(size.at) : "-", String(format: "%.3f", whole), String(format: "%.3f", strays)].joined(separator: "\t") + "\n"
        print(unit.padding(toLength: 32, withPad: " ", startingAt: 0) + (keep ? "kept " : "     ")
            + String(format: "%9.2f%7.2f%8d  ", size.largest, size.mean, moved) + (size.largest > 0 ? nearestPlace(size.at) : "-").padding(toLength: 16, withPad: " ", startingAt: 0)
            + String(format: "%12.2f%12.2f", whole, strays))
    }
    guard !kept.isEmpty else { fail("no unit moves the region by \(threshold) mm") }

    // The fields: each kept unit, and each left and right pair together.
    var fields = kept.map { MotionField(name: $0.name, what: "the unit \($0.name) at full strength", units: [$0.name], pulls: $0.pulls) }
    for left in kept where left.name.contains("-left-") {
        let rightName = left.name.replacingOccurrences(of: "-left-", with: "-right-")
        guard let right = kept.first(where: { $0.name == rightName }) else { continue }
        var both = left.pulls
        for (n, by) in right.pulls { both[n] = add(both[n] ?? zero, by) }
        fields.append(MotionField(name: left.name.replacingOccurrences(of: "-left-", with: "-both-"),
                                  what: "the units \(left.name) and \(rightName) together at full strength", units: [left.name, rightName], pulls: both))
    }

    let manager = FileManager.default
    try? manager.createDirectory(atPath: out, withIntermediateDirectories: true)
    func write(_ text: String, _ file: String) { do { try text.write(toFile: file, atomically: true, encoding: .utf8) } catch { fail("cannot write \(file)") } }
    let corners = eyeCorners(plainFile, plain)
    let eyeLine = corners.reduce(0) { $0 + plain.places[$1]![1] } / Double(corners.count)
    let rest = measures(atlas, on: plain)
    // The pinch has no unit. A first field for it is the flare reversed, pulled until each wing has gone in by a
    // quarter of the nostril's width, which is what the nose's Design asks of the muscle. It is inferred, and its
    // file says so.
    if let flare = fields.first(where: { $0.name == "nose-both-dilatation" }) {
        let nostril = rest.first { $0.name == "nostril width" }!.value
        let out = ["wing-r", "wing-l"].map { abs((flare.pulls[atlas[$0]] ?? zero)[0]) * mm }.reduce(0, +) / 2
        if out > 0 {
            let k = -(nostril / 4) / out
            fields.append(MotionField(name: "nose-both-pinch",
                                      what: String(format: "no unit of MakeHuman's: the flare, nose-both-dilatation, reversed and pulled %.2f times, so each wing goes in by a quarter of the nostril's width. Inferred from the flare, not measured", -k),
                                      units: flare.units, pulls: flare.pulls.mapValues { times($0, k) }, strength: k))
        }
    }
    index += "# A `field` line: name, the units it is, its largest and mean move over the region in mm, the points of its kept sheet it moves.\n"
    index += "# A `reading` line, the field read as the nose's motions were ruled on photographs: the width across the wings at full over\n"
    index += "# at rest; the change in the width at the wing feet, mm; each wing foot's rise as a share of its way up to the eyes' line,\n"
    index += "# right then left; each wing's move out from the midline, mm, right then left; the tip's move up and forward, mm; the\n"
    index += "# root's and the glabella's move, mm; the change in the nostril's width, mm.\n"
    var readings = "\n" + "field".padding(toLength: 30, withPad: " ", startingAt: 0) + "  width x  feet mm   foot rise r, l    wing out r, l    tip up  fwd    root  glab  nostril w\n"
    for field in fields {
        var skin = plain
        for (n, by) in field.pulls { skin.places[n] = add(skin.places[n]!, by) }
        let movedPoints = used.filter { length(field.pulls[$0] ?? zero) > 0 }
        // The surface at full strength, each moved point's pull beside it.
        var text = "# \(field.name): \(field.what), on the plain man. A motion field of the nose, written by `atlas motions`.\n"
        text += "# The atlas's region and a margin, on MakeHuman's own indices, in the targets' space: x to the member's left, y up, z out\n"
        text += "# the front, px of a head 240 tall. `mm`: mm to the px. `region`: the points that are the nose. `v`: a point at full\n"
        text += "# strength. `d`: how far the unit moved it from rest, so the point at rest is its `v` less its `d`; a point with no `d` is still.\n"
        text += String(format: "mm %.5f\n", mm)
        for start in stride(from: 0, to: region.count, by: 20) { text += "region " + region[start..<min(start + 20, region.count)].map(String.init).joined(separator: " ") + "\n" }
        for point in used { let p = skin.places[point]!; text += String(format: "v %d %.3f %.3f %.3f\n", point, p[0], p[1], p[2]) }
        for point in movedPoints { let d = field.pulls[point]!; text += String(format: "d %d %.4f %.4f %.4f\n", point, d[0], d[1], d[2]) }
        for face in faces { text += "f " + face.map(String.init).joined(separator: " ") + "\n" }
        write(text, "\(out)/\(field.name).points")
        // The places at full strength, and each one's move.
        text = "# \(field.name): the atlas's places at full strength, px in the frame of \(field.name).points, and each one's move from rest.\n"
        text += "# place: name, MakeHuman's index, x, y, z. move: name, index, the move's x, y, z in px, and its length in mm.\n"
        text += "# level: a named height in the same frame, here the line through the eyes' corners, which a rise is measured toward.\n"
        text += String(format: "level eyes %.3f\n", eyeLine)
        for place in atlas.places { let p = skin.places[place.index]!; text += String(format: "place %@ %d %.3f %.3f %.3f\n", place.name, place.index, p[0], p[1], p[2]) }
        for place in atlas.places {
            let d = field.pulls[place.index] ?? zero
            text += String(format: "move %@ %d %.4f %.4f %.4f %.3f\n", place.name, place.index, d[0], d[1], d[2], length(d) * mm)
        }
        write(text, "\(out)/\(field.name).places")
        // The measures at full strength, at rest, and the change.
        let full = measures(atlas, on: skin)
        text = "# \(field.name): the nose's measures at full strength. Tab-separated: name, unit, value at full, value at rest, change.\n"
        for (a, b) in zip(full, rest) {
            let form = a.unit.isEmpty ? "%.3f" : "%.2f"
            text += ["measure", a.name, a.unit.isEmpty ? "-" : a.unit, String(format: form, a.value), String(format: form, b.value),
                     String(format: a.unit.isEmpty ? "%+.3f" : "%+.2f", a.value - b.value)].joined(separator: "\t") + "\n"
        }
        write(text, "\(out)/\(field.name).measures")

        let size = apart(field.pulls)
        index += ["field", field.name, field.units.joined(separator: " "), String(format: "%.3f", size.largest), String(format: "%.3f", size.mean), String(movedPoints.count)].joined(separator: "\t") + "\n"
        // The field as the photographs were ruled.
        func move(_ name: String) -> P { times(field.pulls[atlas[name]] ?? zero, mm) }
        func value(_ rows: [(name: String, value: Double, unit: String)], _ name: String) -> Double { rows.first { $0.name == name }!.value }
        func rise(_ name: String) -> Double { move(name)[1] / mm / (eyeLine - plain.places[atlas[name]]![1]) }
        func outward(_ name: String) -> Double { move(name)[0] * (plain.places[atlas[name]]![0] < 0 ? -1 : 1) }
        let numbers: [Double] = [
            value(full, "width, wing to wing") / value(rest, "width, wing to wing"),
            value(full, "width at the wing feet") - value(rest, "width at the wing feet"),
            rise("wing-foot-r"), rise("wing-foot-l"), outward("wing-r"), outward("wing-l"),
            move("tip")[1], move("tip")[2], length(move("root")), length(move("glabella")),
            value(full, "nostril width") - value(rest, "nostril width"),
        ]
        index += (["reading", field.name] + numbers.map { String(format: "%.3f", $0) }).joined(separator: "\t") + "\n"
        readings += field.name.padding(toLength: 30, withPad: " ", startingAt: 0)
            + String(format: "%9.3f%+9.2f   %+7.3f %+7.3f   %+7.2f %+7.2f   %+6.2f %+5.2f  %6.2f %5.2f  %+9.2f\n",
                     numbers[0], numbers[1], numbers[2], numbers[3], numbers[4], numbers[5], numbers[6], numbers[7], numbers[8], numbers[9], numbers[10])
    }
    print(readings)

    // The marks: for each field, half its distance from the nearest other field, rest among them, for the mean
    // and for the largest alike. A muscle whose motion stands nearer its field than that cannot pass as another
    // field's motion, nor as no motion at all.
    index += "# A `mark` line: the field, the mean and the largest miss in mm a muscle may stand from it, each half the field's distance\n"
    index += "# from the nearest other field, rest among them, and which those are.\n"
    print("field".padding(toLength: 30, withPad: " ", startingAt: 0) + "  mark: mean  largest   half the way to")
    for field in fields {
        var gaps: [(name: String, mean: Double, largest: Double)] = [("rest", apart(field.pulls).mean, apart(field.pulls).largest)]
        for other in fields where other.name != field.name { let gap = apart(field.pulls, other.pulls); gaps.append((other.name, gap.mean, gap.largest)) }
        let byMean = gaps.min { $0.mean < $1.mean }!, byLargest = gaps.min { $0.largest < $1.largest }!
        index += ["mark", field.name, String(format: "%.3f", byMean.mean / 2), String(format: "%.3f", byLargest.largest / 2), byMean.name, byLargest.name].joined(separator: "\t") + "\n"
        print(field.name.padding(toLength: 30, withPad: " ", startingAt: 0) + String(format: "%12.3f%9.3f   ", byMean.mean / 2, byLargest.largest / 2)
            + byMean.name + (byLargest.name == byMean.name ? "" : " and \(byLargest.name)"))
    }
    write(index, "\(out)/motions.tsv")
    print("\nkept \(kept.count) of \(units.count) units at \(threshold) mm; wrote \(fields.count) fields and motions.tsv into \(out)")

    if let sheet { motionSheet(fields, kept: kept.map(\.name), atlas: atlas, plain: plain, used: used, data: data, race: race, sheet: sheet) }
}

/// The sheet of the fields: a row a field on the plain man's head, at rest and at full from the front and at
/// three-quarters, and the field itself as lines from each point at rest to where it goes, drawn longer than life.
func motionSheet(_ fields: [MotionField], kept: [String], atlas: Atlas, plain: Skin, used: [Int], data: String, race: String, sheet: MotionSheet) {
    guard race == "caucasian" else { fail("the sheet is drawn by mhhead, which pulls the set `caucasian`") }
    let manager = FileManager.default
    try? manager.createDirectory(atPath: sheet.work, withIntermediateDirectories: true)
    func param(_ unit: String) -> String { unit.replacingOccurrences(of: "-", with: "_") }
    // The head with the kept units as its muscles, sixteen a member, which is as many as Liven blends.
    var memberOf: [String: String] = [:]
    for (number, start) in stride(from: 0, to: kept.count, by: 16).enumerated() {
        let units = kept[start..<min(start + 16, kept.count)]
        let muscles = sheet.work + "/motions-\(number).muscles", member = sheet.work + "/motions-\(number).toml"
        do { try units.map { param($0) + " " + $0 + "\n" }.joined().write(toFile: muscles, atomically: true, encoding: .utf8) } catch { fail("cannot write \(muscles)") }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: sheet.mhhead)
        process.arguments = [data, "--out", member, "--muscles", muscles]
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { fail("cannot run \(sheet.mhhead)") }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { fail("mhhead could not write \(member)") }
        for unit in units { memberOf[unit] = member }
    }

    var view = View()
    view.scale = sheet.scale
    view.canvas = sheet.canvas
    let held = atlas.region.compactMap { plain.places[$0] }
    view.center = add(times(held.reduce([0, 0, 0], add), 1 / Double(held.count)), [0, -8, 0])
    let side = sheet.canvas
    func still(_ member: String, with: String, yaw: Double) -> CGImage {
        var turned = view
        turned.yaw = yaw
        let image = liven(sheet.liven, work: sheet.work, member: member, view: turned, with: with)
        let context = bitmap(side, side)
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return context.makeImage()!
    }
    let titles = ["at rest", "at full", "at rest, three-quarters", "at full, three-quarters", String(format: "the field, lines %g times life", sheet.arrows)]
    let gap = 8, head = 34, band = 26
    let width = titles.count * (side + gap) + gap, height = head + fields.count * (side + band + gap)
    let page = bitmap(width, height)
    page.setFillColor(CGColor(red: 0.13, green: 0.14, blue: 0.16, alpha: 1))
    page.fill(CGRect(x: 0, y: 0, width: width, height: height))
    func label(_ words: String, x: Int, top: Int, size: CGFloat, in context: CGContext, tall: Int) {
        let font = CTFontCreateWithName("Menlo-Bold" as CFString, size, nil)
        let text = NSAttributedString(string: words, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 1, green: 1, blue: 1, alpha: 1),
        ])
        context.textPosition = CGPoint(x: x, y: tall - top - Int(size))
        CTLineDraw(CTLineCreateWithAttributedString(text), context)
    }
    for (column, title) in titles.enumerated() { label(title, x: gap + column * (side + gap), top: 10, size: 14, in: page, tall: height) }

    let depth = depths(plain, view)
    var rests: [Double: CGImage] = [:]
    for (row, field) in fields.enumerated() {
        let members = Set(field.units.map { memberOf[$0]! })
        guard members.count == 1, let member = members.first else { fail("the units of \(field.name) fell into two members") }
        // The side the field moves most is the side turned toward the viewer.
        let lean = field.pulls.reduce(0.0) { $0 + length($1.value) * (plain.places[$1.key]![0] < 0 ? -1 : 1) }
        let yaw = lean > 0 ? -sheet.yaw : sheet.yaw
        let with = field.units.map { param($0) + String(format: " = %.4f", field.strength) }.joined(separator: ", ")
        for turn in [0, yaw] where rests[turn] == nil { rests[turn] = still(member, with: "", yaw: turn) }
        // The field: on the head at rest from the front, each moved point of the kept sheet that the viewer sees.
        let cell = bitmap(side, side)
        cell.draw(rests[0]!, in: CGRect(x: 0, y: 0, width: side, height: side))
        cell.setLineWidth(1.2)
        for point in used {
            guard let by = field.pulls[point], length(by) * mm >= 0.1 else { continue }
            let from = view.seen(plain.places[point]!), to = view.seen(add(plain.places[point]!, times(by, sheet.arrows)))
            guard from.x >= 0, from.y >= 0, from.x < Double(side), from.y < Double(side), from.depth >= depth[Int(from.y) * side + Int(from.x)] - 0.6 else { continue }
            let inside = atlas.region.contains(point)
            cell.setStrokeColor(CGColor(red: 1, green: inside ? 0.85 : 0.45, blue: inside ? 0.1 : 0.9, alpha: 1))
            cell.setFillColor(CGColor(red: 1, green: inside ? 0.85 : 0.45, blue: inside ? 0.1 : 0.9, alpha: 1))
            cell.move(to: CGPoint(x: from.x, y: Double(side) - from.y))
            cell.addLine(to: CGPoint(x: to.x, y: Double(side) - to.y))
            cell.strokePath()
            cell.fillEllipse(in: CGRect(x: to.x - 1.6, y: Double(side) - to.y - 1.6, width: 3.2, height: 3.2))
        }
        let cells = [rests[0]!, still(member, with: with, yaw: 0), rests[yaw]!, still(member, with: with, yaw: yaw), cell.makeImage()!]
        let top = head + row * (side + band + gap)
        label(field.name, x: gap, top: top + 4, size: 15, in: page, tall: height)
        for (column, image) in cells.enumerated() {
            page.draw(image, in: CGRect(x: gap + column * (side + gap), y: height - (top + band + side), width: side, height: side))
        }
        print("drew \(field.name)")
    }
    savePNG(page, sheet.png)
    print("wrote \(sheet.png)")
}

// MARK: The command

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: atlas make | draw | measure …") }
let command = arguments.removeFirst()
var free: [String] = []
var flags: [String: String] = [:]
var switches: Set<String> = []
while !arguments.isEmpty {
    let word = arguments.removeFirst()
    if word == "--wire" || word == "--numbers" {
        switches.insert(word)
    } else if word.hasPrefix("--") {
        guard !arguments.isEmpty else { fail("\(word) needs a value") }
        flags[word] = arguments.removeFirst()
    } else {
        free.append(word)
    }
}
func numbers(_ flag: String, _ count: Int) -> [Double]? {
    guard let value = flags[flag] else { return nil }
    let found = value.split(separator: ",").compactMap { Double($0) }
    guard found.count == count else { fail("\(flag) takes \(count) numbers") }
    return found
}

switch command {
case "make":
    guard free.count == 2, let out = flags["--out"] else { fail("usage: atlas make <plain.points> <makehuman/data> --out <nose.atlas>") }
    let atlas = make(Skin(free[0]), data: free[1])
    do { try atlas.text().write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print("wrote \(out): \(atlas.region.count) points in the region, \(atlas.fringe.count) in its fringe, \(atlas.places.count) places")
    let skin = Skin(free[0])
    for place in atlas.places {
        let p = skin.places[place.index]!
        print(String(format: "  %-14@ %6d  (%6.1f, %6.1f, %6.1f)  %@", place.name as NSString, place.index, p[0], p[1], p[2], place.why))
    }
case "draw":
    guard free.count == 3, let out = flags["--out"] else {
        fail("usage: atlas draw <nose.atlas> <member.toml> <member.points> --liven <liven> --work <dir> --out <png> [--turn p,y] [--scale s] [--canvas n] [--center x,y,z] [--wire] [--numbers]")
    }
    let atlas = Atlas(free[0]), skin = Skin(free[2])
    var view = View()
    if let turn = numbers("--turn", 2) { (view.pitch, view.yaw) = (turn[0], turn[1]) }
    if let scale = numbers("--scale", 1) { view.scale = scale[0] }
    if let canvas = numbers("--canvas", 1) { view.canvas = Int(canvas[0]) }
    let held = atlas.region.compactMap { skin.places[$0] }
    view.center = numbers("--center", 3) ?? times(held.reduce([0, 0, 0], add), 1 / Double(max(held.count, 1)))
    var under: CGImage?
    if let command = flags["--liven"] {
        guard let work = flags["--work"] else { fail("--liven needs --work") }
        under = liven(command, work: work, member: free[1], view: view)
    }
    draw(atlas, skin: skin, view: view, under: under, wire: switches.contains("--wire"), numbers: switches.contains("--numbers"), out: out)
    print("wrote \(out)")
case "measure":
    guard free.count >= 2 else { fail("usage: atlas measure <nose.atlas> <name>=<member.points>…") }
    let atlas = Atlas(free[0])
    var columns: [(name: String, rows: [(name: String, value: Double, unit: String)])] = []
    // `--by-eyes <plain.points>`: a head made from a picture has no true size, so each person's lengths are
    // scaled to put the middles of their eyes as far apart as the plain man's. An eye's middle is halfway
    // between its two corners, the skin points nearest and farthest from the midline about its ball.
    var corners: [Int] = []
    var plainSpan = 0.0
    func eyeSpan(_ skin: Skin) -> Double {
        func middle(_ a: Int, _ b: Int) -> P { [0, 1, 2].map { (skin.places[a]![$0] + skin.places[b]![$0]) / 2 } }
        return distance(middle(corners[0], corners[1]), middle(corners[2], corners[3]))
    }
    if let plainFile = flags["--by-eyes"] {
        let plain = Skin(plainFile)
        for line in (try? String(contentsOfFile: plainFile, encoding: .utf8))?.split(separator: "\n") ?? [] where line.hasPrefix("s ") {
            let n = line.split(separator: " ").dropFirst().compactMap { Double($0) }
            let near = plain.places.keys.sorted().filter { distance(plain.places[$0]!, Array(n[0..<3])) < 1.25 * n[3] }
            guard let inner = near.min(by: { abs(plain.places[$0]![0]) < abs(plain.places[$1]![0]) }),
                let outer = near.max(by: { abs(plain.places[$0]![0]) < abs(plain.places[$1]![0]) })
            else { fail("no skin about an eye of \(plainFile)") }
            corners += [inner, outer]
        }
        guard corners.count == 4 else { fail("\(plainFile) does not hold two eyes") }
        plainSpan = eyeSpan(plain)
    }
    for word in free.dropFirst() {
        let parts = word.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { fail("\(word) is not <name>=<member.points>") }
        let skin = Skin(parts[1])
        var rows = measures(atlas, on: skin)
        if !corners.isEmpty {
            let scale = plainSpan / eyeSpan(skin)
            for k in rows.indices where rows[k].unit == "mm" { rows[k].value *= scale }
            rows.append(("scaled by, to the plain man's eyes", scale, ""))
        }
        columns.append((parts[0], rows))
    }
    print("measure".padding(toLength: 44, withPad: " ", startingAt: 0) + columns.map { $0.name.leftPadded(9) }.joined() + "   unit")
    for row in columns[0].rows.indices {
        let first = columns[0].rows[row]
        var line = first.name.padding(toLength: 44, withPad: " ", startingAt: 0)
        for column in columns { line += String(format: first.unit.isEmpty ? "%9.2f" : "%9.1f", column.rows[row].value) }
        print(line + "   " + first.unit)
    }
case "population":
    guard free.count == 3, let out = flags["--out"] else {
        fail("usage: atlas population <nose.atlas> <plain.points> <makehuman/data> --out <heads.tsv> [--count n] [--seed n] [--spread s]")
    }
    population(
        Atlas(free[0]), plain: Skin(free[1]), data: free[2], count: Int(numbers("--count", 1)?[0] ?? 400),
        seed: UInt64(numbers("--seed", 1)?[0] ?? 1), spread: numbers("--spread", 1)?[0] ?? 0.4, out: out)
case "yardstick":
    guard free.count == 3, let out = flags["--out"] else {
        fail("usage: atlas yardstick <nose.atlas> <plain.points> <makehuman/data> --out <nose.yardstick> [--count n] [--seed n] [--spread s] [--carry 0.8]")
    }
    yardstick(
        Atlas(free[0]), plainFile: free[1], data: free[2], count: Int(numbers("--count", 1)?[0] ?? 400),
        seed: UInt64(numbers("--seed", 1)?[0] ?? 1), spread: numbers("--spread", 1)?[0] ?? 0.4, carry: numbers("--carry", 1)?[0] ?? 0.8, out: out)
case "targets":
    guard free.count == 3, let out = flags["--out"] else {
        fail("usage: atlas targets <nose.atlas> <plain.points> <makehuman/data> --out <dir> [--people <name>=<points>,…] [--members <dir>] [--ends 2] [--axes 4] [--count n] [--seed n] [--spread s]")
    }
    let people = (flags["--people"] ?? "").split(separator: ",").map { word -> (name: String, file: String) in
        let parts = word.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { fail("\(word) is not <name>=<member.points>") }
        return (parts[0], parts[1])
    }
    targets(
        Atlas(free[0]), plainFile: free[1], data: free[2], count: Int(numbers("--count", 1)?[0] ?? 400),
        seed: UInt64(numbers("--seed", 1)?[0] ?? 1), spread: numbers("--spread", 1)?[0] ?? 0.4, ends: numbers("--ends", 1)?[0] ?? 2,
        axisCount: Int(numbers("--axes", 1)?[0] ?? 4), people: people, out: out, members: flags["--members"])
case "motions":
    guard free.count == 3, let out = flags["--out"] else {
        fail("usage: atlas motions <nose.atlas> <plain.points> <makehuman/data> --out <dir> [--threshold <mm>] [--race <set>] [--sheet <png> --liven <liven> --mhhead <mhhead> --work <dir> [--scale s] [--canvas n] [--yaw d] [--arrows k]]")
    }
    var sheet: MotionSheet?
    if let png = flags["--sheet"] {
        guard let liven = flags["--liven"], let mhhead = flags["--mhhead"], let work = flags["--work"] else { fail("--sheet needs --liven, --mhhead and --work") }
        sheet = MotionSheet(png: png, liven: liven, mhhead: mhhead, work: work)
        if let scale = numbers("--scale", 1) { sheet!.scale = scale[0] }
        if let canvas = numbers("--canvas", 1) { sheet!.canvas = Int(canvas[0]) }
        if let yaw = numbers("--yaw", 1) { sheet!.yaw = yaw[0] }
        if let arrows = numbers("--arrows", 1) { sheet!.arrows = arrows[0] }
    }
    motions(Atlas(free[0]), plainFile: free[1], data: free[2], race: flags["--race"] ?? "caucasian",
            threshold: numbers("--threshold", 1)?[0] ?? 0.5, out: out, sheet: sheet)
default:
    fail("unknown command \(command)")
}
