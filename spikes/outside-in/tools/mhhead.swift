// mhhead: write MakeHuman's head as a Liven cast member that moves, by bones and by muscles.
//
//   mhhead <makehuman/data> --out <member.toml> [--person <file>] [--above <y>] [--muscles <file>] [--points <file>]
//
// `--points` also writes the skin at rest as text for the tools that measure on it: a line `v <index> <x> <y> <z>`
// for each point, its index MakeHuman's own and its place in the member's space, a line `f <index>…` a face, and
// a line `s <x> <y> <z> <radius>` for each eye's ball, which fills the opening the skin leaves.
//
// The skin is the `body` group's faces above a height, one cage. Its bones are MakeHuman's own, read from
// `rigs/default.mhskel` and `rigs/default_weights.mhw` (both CC0): the parts `neck`, `head`, `jaw`, `eye-l` and
// `eye-r`, each standing at its bone's joint, and each skin point's `shares` the weights of the bones folded into
// those parts, so the skin stretches across a joint as the part turns. The teeth, the tongue and the eyes are
// MakeHuman's helper meshes, each a cage of its own in its bone's part.
//
// Its muscles are MakeHuman's expression units (`targets/expression/units/caucasian/`, CC0), each a number param
// that moves the skin's points by the unit's offsets, a straight blend, so Liven blends them on the GPU. There may
// be at most 16. The default set is in `muscles` below; `--muscles` names a file of `<param> <unit>` lines.
//
// A person is the base mesh with targets added before anything else is read. `--person` names a file of lines
// `<target path under targets/, no extension> <weight>`, or for a slider with two ends
// `<folder>/<name>@<less>@<more> <weight>`. With none it is a young man of average build.
//
// The member's params: `turn`, `nod` and `tilt`, degrees, shared between the neck and the head; `jaw`, 0 shut to 1
// open; `gaze_x` and `gaze_y`, degrees; and a param a muscle, 0 at rest to 1.

import Foundation

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("mhhead: \(words)\n".utf8))
    exit(1)
}

typealias P = [Double]
func sub(_ a: P, _ b: P) -> P { [a[0] - b[0], a[1] - b[1], a[2] - b[2]] }
func length(_ a: P) -> Double { (a[0] * a[0] + a[1] * a[1] + a[2] * a[2]).squareRoot() }

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: mhhead <makehuman/data> --out <member.toml> [--person <file>] [--above <y>] [--muscles <file>] [--points <file>]") }
let data = arguments.removeFirst()
var out = ""
var personFile: String? = nil
var musclesFile: String? = nil
var pointsFile: String? = nil
var above = 6.25
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    switch flag {
    case "--out": out = value
    case "--person": personFile = value
    case "--muscles": musclesFile = value
    case "--points": pointsFile = value
    case "--above": above = Double(value) ?? above
    default: fail("unknown flag \(flag)")
    }
}
guard !out.isEmpty else { fail("--out is required") }

// The muscles: a param, and the expression unit it pulls.
var muscles: [(param: String, unit: String)] = [
    ("blink_l", "eye-left-closure"), ("blink_r", "eye-right-closure"),
    ("brow_up_l", "eyebrows-left-up"), ("brow_up_r", "eyebrows-right-up"),
    ("brow_down_l", "eyebrows-left-down"), ("brow_down_r", "eyebrows-right-down"),
    ("brow_in_l", "eyebrows-left-inner-up"), ("brow_in_r", "eyebrows-right-inner-up"),
    ("smile", "mouth-corner-puller"), ("frown", "mouth-depression"),
    ("purse", "mouth-pursing"), ("wide", "mouth-retraction"),
    ("lips_part", "mouth-parling"), ("lip_up", "mouth-elevation"),
    ("sneer_l", "nose-left-elevation"), ("sneer_r", "nose-right-elevation"),
]
func lines(_ path: String) -> [[Substring]] {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("cannot read \(path)") }
    return text.split(separator: "\n").filter { !$0.hasPrefix("#") }.map { $0.split(separator: " ") }.filter { !$0.isEmpty }
}
if let musclesFile {
    muscles = lines(musclesFile).map { (String($0[0]), String($0[1])) }
    guard muscles.count <= 16 else { fail("at most 16 muscles, since Liven blends at most 16 amounts") }
}

// The mesh.
guard let text = try? String(contentsOfFile: data + "/3dobjs/base.obj", encoding: .utf8) else { fail("cannot read base.obj under \(data)") }
var points: [P] = []
var faces: [(group: String, corners: [Int])] = []
var group = ""
for line in text.split(separator: "\n") {
    let words = line.split(separator: " ")
    guard let first = words.first else { continue }
    switch first {
    case "v": points.append(words.dropFirst().prefix(3).map { Double($0) ?? 0 })
    case "g": group = words.count > 1 ? String(words[1]) : ""
    case "f": faces.append((group, words.dropFirst().map { (Int($0.split(separator: "/")[0]) ?? 1) - 1 }))
    default: break
    }
}

/// A target file's offsets, by point.
func offsets(_ name: String) -> [(index: Int, by: P)] {
    lines(data + "/targets/" + name + ".target").compactMap { words in
        guard words.count == 4, let index = Int(words[0]), index < points.count else { return nil }
        return (index, words.dropFirst().map { Double($0) ?? 0 })
    }
}
func add(_ name: String, _ weight: Double) {
    for (index, by) in offsets(name) { for axis in 0..<3 { points[index][axis] += weight * by[axis] } }
}

// The cut is decided on the same man whoever the person is, so every person has the same points and faces.
let base = points
add("macrodetails/universal-male-young-averagemuscle-averageweight", 1)
add("macrodetails/caucasian-male-young", 1)
let reference = points
points = base

// The person.
var person: [(String, Double)] = [
    ("macrodetails/universal-male-young-averagemuscle-averageweight", 1), ("macrodetails/caucasian-male-young", 1),
]
if let personFile { person = lines(personFile).map { (String($0[0]), Double($0[1]) ?? 0) } }
for (name, weight) in person {
    let parts = name.split(separator: "@").map(String.init)
    if parts.count == 3 {
        // A slider with two ends, and several moved as one where joined by `+`.
        for stem in parts[0].split(separator: "+") {
            if weight > 0 { add(stem + "-" + parts[2], weight) } else if weight < 0 { add(stem + "-" + parts[1], -weight) }
        }
    } else {
        add(name, weight)
    }
}

// The skeleton: each bone's joint, the middle of the points it names, and each bone's chain of parents.
func json(_ path: String) -> [String: Any] {
    guard let bytes = FileManager.default.contents(atPath: path),
          let read = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { fail("cannot read \(path)") }
    return read
}
let skeleton = json(data + "/rigs/default.mhskel")
guard let bones = skeleton["bones"] as? [String: [String: Any]], let joints = skeleton["joints"] as? [String: [Int]] else {
    fail("default.mhskel has no bones or joints")
}
// Every person's head stands at the same place: the person is moved so its head's joint is where the reference
// man's is, since a taller or a shorter body would carry the head up or down out of the frame.
do {
    guard let indices = joints["head____head"], !indices.isEmpty else { fail("no joint head____head") }
    var shift = [0.0, 0, 0]
    for index in indices { for axis in 0..<3 { shift[axis] += (reference[index][axis] - points[index][axis]) / Double(indices.count) } }
    for index in points.indices { for axis in 0..<3 { points[index][axis] += shift[axis] } }
}
func joint(_ name: String) -> P {
    guard let indices = joints[name], !indices.isEmpty else { fail("no joint \(name)") }
    var sum = [0.0, 0, 0]
    for index in indices { for axis in 0..<3 { sum[axis] += points[index][axis] } }
    return sum.map { $0 / Double(indices.count) }
}
/// The part a bone's weight goes to: the nearest of the parts' own bones at or above it, or nil for the body.
let partBones: [String: String] = ["jaw": "jaw", "head": "head", "neck03": "neck", "neck02": "neck", "eye.L": "eye-l", "eye.R": "eye-r"]
func part(of bone: String) -> String? {
    var at: String? = bone
    while let name = at {
        if let part = partBones[name] { return part }
        at = bones[name]?["parent"] as? String
    }
    return nil
}
guard let weights = json(data + "/rigs/default_weights.mhw")["weights"] as? [String: [[Any]]] else { fail("default_weights.mhw has no weights") }
var shares = [[String: Double]](repeating: [:], count: points.count)
for (bone, list) in weights {
    guard let part = part(of: bone) else { continue }
    for entry in list {
        guard entry.count == 2, let index = entry[0] as? Int, let weight = (entry[1] as? NSNumber)?.doubleValue, index < points.count else { continue }
        shares[index][part, default: 0] += weight
    }
}

// The frame: the same for every person, so a head keeps its size and place.
let scale = 78.8
let middle = [0, 7.78, 0.57]
func placed(_ point: P) -> P { (0..<3).map { (point[$0] - middle[$0]) * scale } }
func written(_ point: P) -> String { "[" + point.map { number($0) }.joined(separator: ", ") + "]" }
func number(_ value: Double) -> String {
    let text = String(format: "%.2f", value)
    return text == "-0.00" || text == "0.00" ? "0" : text
}

/// A mesh's faces, and its points numbered in the order its faces first name them.
func numbered(_ own: [[Int]]) -> (order: [Int], rings: String) {
    var place: [Int: Int] = [:]
    var order: [Int] = []
    for corner in own.joined() where place[corner] == nil {
        place[corner] = order.count
        order.append(corner)
    }
    return (order, own.map { "[" + $0.map { String(place[$0]!) }.joined(separator: ", ") + "]" }.joined(separator: ",\n"))
}
func kept(_ groups: Set<String>) -> [[Int]] {
    faces.filter { groups.contains($0.group) && $0.corners.allSatisfy { reference[$0][1] >= above } }.map(\.corners)
}

let neck = placed(joint("neck02____head")), head = placed(joint("head____head")), jaw = placed(joint("jaw____head"))
let eyeL = placed(joint("eye.L____head")), eyeR = placed(joint("eye.R____head"))

var toml = """
about = "MakeHuman's head as a member that moves: bones from its skeleton, muscles from its expression units"
category = "people"
height = 240

# Written by spikes/outside-in/tools/mhhead.swift from MakeHuman's CC0 assets. Do not edit by hand.
#
# SPACE. x to the member's left, y up, z out of its front, px at 240 tall.
# BONES. `neck` and `head` share `turn`, `nod` and `tilt`, degrees; `jaw` opens by `jaw`, 0 to 1; each eye turns by
# `gaze_x` and `gaze_y`, degrees. A skin point goes with each part by MakeHuman's weights.
# MUSCLES. Each of the other params pulls one of MakeHuman's expression units, 0 at rest to 1.

[params]
turn = 0
nod = 0
tilt = 0
jaw = 0
gaze_x = 0
gaze_y = 0
\(muscles.map { "\($0.param) = 0" }.joined(separator: "\n"))

[group.body]
joint = [0, 0, 0]

[group.neck]
in = "body"
joint = \(written(neck))
frame.turn = "= [0.4 * $nod, 0.4 * $turn, 0.4 * $tilt]"

[group.head]
in = "neck"
joint = \(written(head))
frame.turn = "= [0.6 * $nod, 0.6 * $turn, 0.6 * $tilt]"

[group.jaw]
in = "head"
joint = \(written(jaw))
frame.turn = "= [22 * $jaw, 0, 0]"

[group.eye-l]
in = "head"
joint = \(written(eyeL))
frame.turn = "= [-$gaze_y, $gaze_x, 0]"

[group.eye-r]
in = "head"
joint = \(written(eyeR))
frame.turn = "= [-$gaze_y, $gaze_x, 0]"

"""

// The skin.
// The cut leaves a ragged border, a quad high. Its points are brought down to one level, a hem.
do {
    var uses: [[Int]: Int] = [:]
    let body = kept(["body"])
    for face in body {
        for at in face.indices { uses[[face[at], face[(at + 1) % face.count]].sorted(), default: 0] += 1 }
    }
    let hem = Set(uses.filter { $0.value == 1 }.flatMap(\.key)).filter { reference[$0][1] < above + 1.2 }
    if let level = hem.map({ points[$0][1] }).min() { for index in hem { points[index][1] = level } }
    print("hem: \(hem.count) points")
}
let skin = numbered(kept(["body"]))
var place: [Int: Int] = [:]
for (at, index) in skin.order.enumerated() { place[index] = at }
let home = skin.order.map { placed(points[$0]) }
// The formula is written out point by point, each its place at rest plus each muscle's pull on it, since Bingo's
// `list` holds at most 1,000 and the skin has more points than that.
var pulls = [String](repeating: "", count: skin.order.count)
for (at, muscle) in muscles.enumerated() {
    for (index, by) in offsets("expression/units/caucasian/" + muscle.unit) {
        let pull = by.map { $0 * scale }
        if let own = place[index], length(pull) >= 0.02 { pulls[own] += " + $\(muscle.param) * \(written(pull))" }
    }
    _ = at
}
let formula = "[" + home.indices.map { written(home[$0]) + pulls[$0] }.joined(separator: ", ") + "]"
let skinPoints = skin.order.enumerated().map { at, index -> String in
    var own = shares[index].filter { $0.value >= 0.002 }
    let total = own.values.reduce(0, +)
    if total > 1 { for key in own.keys { own[key]! /= total } }
    let pairs = own.sorted { $0.key < $1.key }.map { "\"\($0.key)\" = \(String(format: "%.3f", min($0.value, 1) - 0.0005 < 0 ? 0.001 : min($0.value, 1) - 0.0005))" }
    return pairs.isEmpty ? written(home[at]) : "{ at = \(written(home[at])), shares = { \(pairs.joined(separator: ", ")) } }"
}
toml += """

[[shape]]
in = "body"
id = "skin"
kind = "mesh"
color = "#c99a7c"
finish = "lit"
cage = { points = [
\(skinPoints.joined(separator: ",\n"))
], faces = [
\(skin.rings)
] }
frame.points = "= \(formula)"

"""
print("skin: \(skin.order.count) points, \(muscles.count) muscles")
print("moved points: \(pulls.filter { !$0.isEmpty }.count)")

/// Each part's joint: a mesh in a part is written in the part's space, its joint at the origin.
let origins: [String: P] = ["head": head, "jaw": jaw, "eye-l": eyeL, "eye-r": eyeR]

/// A helper mesh, rigid in a part.
/// `nudge` moves it whole, in px: MakeHuman seats the teeth above the lip line and the tongue over the lower
/// row, so an open mouth shows neither row unless they are set where a mouth shows them.
func rigid(_ id: String, in part: String, color: String, nudge: P = [0, 0, 0], _ own: [[Int]]) {
    guard !own.isEmpty else { return }
    let mesh = numbered(own)
    toml += """

    [[shape]]
    in = "\(part)"
    id = "\(id)"
    kind = "mesh"
    color = "\(color)"
    finish = "lit"
    cage = { points = [
    \(mesh.order.map { written(sub(placed(points[$0]), sub(origins[part]!, nudge))) }.joined(separator: ",\n"))
    ], faces = [
    \(mesh.rings)
    ] }

    """
    print("\(id): \(mesh.order.count) points in \(part)")
}
rigid("teeth-upper", in: "head", color: "#efe9dc", nudge: [0, -4.5, 1.5], kept(["helper-upper-teeth"]))
rigid("teeth-lower", in: "jaw", color: "#efe9dc", nudge: [0, 3.5, 1.5], kept(["helper-lower-teeth"]))
rigid("tongue", in: "jaw", color: "#b5545a", nudge: [0, -8.5, -7], kept(["helper-tongue"]))

/// A cap of a ball about a center, facing front, out to an angle from its front: an iris or a pupil.
func cap(_ id: String, in part: String, color: String, center: P, radius: Double, angle: Double) {
    let whole = angle * .pi / 180
    let rings = [1.0, 0.8, 0.55, 0.3, 0].map { share -> String in
        let a = whole * share
        let at = (cos(a) - cos(whole)) / (1 - cos(whole))
        return "  { at = \(String(format: "%.4f", at)), size = [\(number(2 * radius * sin(a))), \(number(2 * radius * sin(a)))] }"
    }
    let center = sub(center, origins[part]!)
    let from = [center[0], center[1], center[2] + radius * cos(whole)], to = [center[0], center[1], center[2] + radius]
    toml += """

    [[shape]]
    in = "\(part)"
    id = "\(id)"
    kind = "mesh"
    color = "\(color)"
    finish = "lit"
    axis = [\(written(from)), \(written(to))]
    rings = [
    \(rings.joined(separator: ",\n"))
    ]

    """
}

// Each eye: its white, MakeHuman's ball, and an iris and a pupil laid just over its front.
var balls: [(center: P, radius: Double)] = []
for (side, groupName) in [("l", "helper-l-eye"), ("r", "helper-r-eye")] {
    let own = kept([groupName])
    let used = Set(own.joined()).map { placed(points[$0]) }
    guard !used.isEmpty else { continue }
    let center = (0..<3).map { axis in used.map { $0[axis] }.reduce(0, +) / Double(used.count) }
    let radius = (used.map { $0[2] }.max() ?? 0) - center[2]
    rigid("white-\(side)", in: "eye-\(side)", color: "#f2efe9", own)
    cap("iris-\(side)", in: "eye-\(side)", color: "#5b4632", center: center, radius: radius * 1.03, angle: 26)
    cap("pupil-\(side)", in: "eye-\(side)", color: "#14110f", center: center, radius: radius * 1.05, angle: 11)
    balls.append((center, radius))
    print("eye-\(side): center \(written(center)) radius \(number(radius)), joint \(written(side == "l" ? eyeL : eyeR))")
}

if let pointsFile {
    var text = skin.order.enumerated().map { at, index in
        "v \(index) " + home[at].map { String(format: "%.3f", $0) }.joined(separator: " ")
    }.joined(separator: "\n") + "\n"
    text += kept(["body"]).map { "f " + $0.map(String.init).joined(separator: " ") }.joined(separator: "\n") + "\n"
    for ball in balls { text += "s " + (ball.center + [ball.radius]).map { String(format: "%.3f", $0) }.joined(separator: " ") + "\n" }
    do { try text.write(toFile: pointsFile, atomically: true, encoding: .utf8) } catch { fail("cannot write \(pointsFile)") }
}
do { try toml.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
