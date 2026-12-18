// atlas: a part's atlas on MakeHuman's mesh, the second piece of a part's yardstick (the spike's README,
// "The yardstick"). Today it knows one part, the nose.
//
//   atlas make <plain.points> <makehuman/data> --out <nose.atlas>
//   atlas draw <nose.atlas> <member.toml> <member.points> --liven <liven> --work <dir> --out <png>
//              [--turn <pitch>,<yaw>] [--scale <px a unit>] [--canvas <px>] [--center x,y,z] [--wire] [--numbers]
//   atlas measure <nose.atlas> <name>=<member.points>…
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
// The points file's space is the member's: x to the member's left, y up, z out the front, px of a head 240 tall,
// the same frame for every person, 78.8 px to MakeHuman's unit, a decimeter. So 1 px is 1.269 mm, and the
// measures are printed in mm.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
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

func liven(_ liven: String, work: String, member: String, view: View) -> CGImage {
    let name = URL(fileURLWithPath: member).deletingPathExtension().lastPathComponent
    let manager = FileManager.default
    try? manager.createDirectory(atPath: work + "/props", withIntermediateDirectories: true)
    try? manager.removeItem(atPath: work + "/props/\(name).toml")
    do { try manager.copyItem(atPath: member, toPath: work + "/props/\(name).toml") } catch {
        fail("cannot copy \(member) into \(work)/props")
    }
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
        turn = [\(view.pitch), \(view.yaw), 0]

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
default:
    fail("unknown command \(command)")
}
