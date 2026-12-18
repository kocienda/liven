// meshkind: write a mesh as a Liven cast member whose params deform it.
//
// The member is the mesh itself, a cage of the quads `mesh remesh` wrote, so it keeps every form the mesh has. A
// param moves the cage's own points: each is a line of a spec file saying which points move and how, and a point's
// place is written as its place in the mesh plus each param times how far that param moves it. At every param 0 the
// member is the mesh.
//
//   meshkind <quads.obj> --spec <file> --out <member.toml> [--color <color>] [--id <id>]
//
// A spec line is
//
//   <param> about <x> <y> <z> along <x> <y> <z> clamp <x0> <x1> <y0> <y1> <z0> <z1> mask <x0> <x1> <y0> <y1> <z0> <z1> feather <f>
//
// in the mesh's standing frame: its length 1 along x and centered, its lowest point y 0, z centered, `*` for no
// bound. A point p moves by param × weight × along ∘ (clamp(p) − about): it is scaled away from `about` on the
// axes `along` marks with 1, as though it stood at the nearest place inside the `clamp` box, so what is past the
// box goes with the box's face, whole. `mask` is the box whose points move at all, fading over `feather` inside its
// faces. Several lines of one param add. `#` starts a comment.

import Foundation
import simd

typealias V = SIMD3<Double>

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("meshkind: \(words)\n".utf8))
    exit(1)
}

struct Move {
    var param: String
    var about: V
    var along: V
    var clampLow: V, clampHigh: V
    var maskLow: V, maskHigh: V
    var feather: Double

    func delta(_ p: V) -> V {
        var weight = 1.0
        for axis in 0..<3 {
            if maskLow[axis].isFinite { weight *= smooth((p[axis] - maskLow[axis]) / feather) }
            if maskHigh[axis].isFinite { weight *= smooth((maskHigh[axis] - p[axis]) / feather) }
        }
        guard weight > 0 else { return V() }
        let held = simd_min(simd_max(p, clampLow), clampHigh)
        var from = held - about
        for axis in 0..<3 where !about[axis].isFinite { from[axis] = 0 }
        return weight * along * from
    }

    func smooth(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: meshkind <quads.obj> --spec <file> --out <member.toml> [--color <color>] [--id <id>]") }
let objPath = arguments.removeFirst()
var specPath = "", out = "", color = "#b8956a", id = "body"
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    switch flag {
    case "--spec": specPath = value
    case "--out": out = value
    case "--color": color = value
    case "--id": id = value
    default: fail("unknown flag \(flag)")
    }
}
guard !specPath.isEmpty, !out.isEmpty else { fail("--spec and --out are required") }

guard let specText = try? String(contentsOfFile: specPath, encoding: .utf8) else { fail("cannot read \(specPath)") }
var moves: [Move] = []
var names: [String] = []
for (number, raw) in specText.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
    let line = raw.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
    var words = line.split(separator: " ").map(String.init)
    guard !words.isEmpty else { continue }
    let param = words.removeFirst()
    var move = Move(param: param, about: V(repeating: .nan), along: V(), clampLow: V(repeating: -.infinity),
                    clampHigh: V(repeating: .infinity), maskLow: V(repeating: -.infinity),
                    maskHigh: V(repeating: .infinity), feather: 0.02)
    func take(_ count: Int, _ open: [Double]) -> [Double] {
        guard words.count >= count else { fail("\(specPath):\(number + 1): too few numbers") }
        let found = (0..<count).map { words[$0] == "*" ? open[$0 % open.count] : (Double(words[$0]) ?? .nan) }
        words.removeFirst(count)
        return found
    }
    while !words.isEmpty {
        switch words.removeFirst() {
        case "about":
            let n = take(3, [.nan])
            move.about = V(n[0], n[1], n[2])
        case "along":
            let n = take(3, [0])
            move.along = V(n[0], n[1], n[2])
        case "clamp":
            let n = take(6, [-.infinity, .infinity])
            move.clampLow = V(n[0], n[2], n[4])
            move.clampHigh = V(n[1], n[3], n[5])
        case "mask":
            let n = take(6, [-.infinity, .infinity])
            move.maskLow = V(n[0], n[2], n[4])
            move.maskHigh = V(n[1], n[3], n[5])
        case "feather": move.feather = take(1, [0.02])[0]
        case let word: fail("\(specPath):\(number + 1): `\(word)` is not about, along, clamp, mask or feather")
        }
    }
    moves.append(move)
    if !names.contains(param) { names.append(param) }
}
guard !moves.isEmpty else { fail("\(specPath) has no param") }

guard let text = try? String(contentsOfFile: objPath, encoding: .utf8) else { fail("cannot read \(objPath)") }
var points: [V] = []
var faces: [[Int]] = []
for line in text.split(separator: "\n") {
    let words = line.split(separator: " ")
    if words.first == "v", words.count >= 4 {
        points.append(V(Double(words[1]) ?? 0, Double(words[2]) ?? 0, Double(words[3]) ?? 0))
    } else if words.first == "f" {
        faces.append(words.dropFirst().map { (Int($0.split(separator: "/")[0]) ?? 1) - 1 })
    }
}
var low = V(repeating: .infinity), high = V(repeating: -.infinity)
for p in points {
    low = simd_min(low, p)
    high = simd_max(high, p)
}
// The standing frame the spec is written in, and the member's px: 240 tall about its middle, as `obj2cage` writes.
let length = high.x - low.x
let origin = V((low.x + high.x) / 2, low.y, (low.z + high.z) / 2)
let px = 240 / (high.y - low.y)
let middle = (low + high) / 2

func number(_ x: Double) -> String { String(format: "%.3f", x) }
var moved = 0
var places: [String] = []
places.reserveCapacity(points.count)
for p in points {
    let framed = (p - origin) / length
    var by = [V](repeating: V(), count: names.count)
    for move in moves { by[names.firstIndex(of: move.param)!] += move.delta(framed) * length * px }
    let rest = (p - middle) * px
    var any = false
    let parts = (0..<3).map { axis -> String in
        var formula = ""
        for (k, name) in names.enumerated() where abs(by[k][axis]) >= 0.02 {
            formula += String(format: " %@ %.2f * $%@", by[k][axis] < 0 ? "-" : "+", abs(by[k][axis]), name)
        }
        guard !formula.isEmpty else { return number(rest[axis]) }
        any = true
        return "\"= \(number(rest[axis]))\(formula)\""
    }
    if any { moved += 1 }
    places.append("[\(parts.joined(separator: ", "))]")
}

var toml = """
about = "a mesh made from a photograph, as a kind: the mesh's own surface, moved by \(names.count) named params"
category = "animals"
height = 240

# Written by spikes/outside-in/tools/meshkind.swift from \(URL(fileURLWithPath: objPath).lastPathComponent) and \(URL(fileURLWithPath: specPath).lastPathComponent).
# Every param is 0 at the mesh as made; a param of 0.2 is that form a fifth larger.

[params]
\(names.map { "\($0) = 0" }.joined(separator: "\n"))

[group.body]
joint = [0, 0, 0]

[[shape]]
in = "body"
id = "\(id)"
kind = "mesh"
color = "\(color)"
finish = "lit"
cage = { points = [
\(places.joined(separator: ",\n"))
], faces = [
\(faces.map { "[" + $0.map(String.init).joined(separator: ", ") + "]" }.joined(separator: ",\n"))
] }

"""
toml += ""
do { try toml.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
print("\(points.count) points, \(faces.count) faces, \(moved) points moved by a param; params: \(names.joined(separator: ", "))")
