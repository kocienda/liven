// obj2cage: write part of an OBJ mesh as a Liven cast member whose meshes are cages.
//
// Reads the OBJ's points, groups and faces, adds MakeHuman targets (lines of `index x y z`, an offset a point) at the
// weights given, keeps the faces of the groups named that stand wholly above a height, and writes one cage a
// `--mesh`, y up and z out of its front.
//
//   obj2cage <mesh.obj> --out <member.toml> [--above <y>] [--target <file>=<weight>]…
//       [--pair <less-file>:<more-file>=<weight>]… [--frame <scale>:<x>,<y>,<z>] [--flat]
//       [--mark <id>:<color>:<share>:<file>[,<file>…]]… --mesh <id>:<color>:<group>[,<group>…]…
//
// A `--target` is added before the cut `--above` is decided. A `--pair` is a slider with two ends, added after it, so
// a fitter moving a pair's weight never changes which faces are kept: a weight above 0 adds the second file at it
// and one below 0 the first at its size.
//
// With `--frame` a point is written as (point - [x, y, z]) * scale, the same at every setting. Without it the kept
// part is scaled to 240 tall about its own middle, and the frame that gave is printed.
//
// `--flat` paints every mesh in its one color with no light, so a fitter can read a mesh by its color. A `--mark` is
// a patch of the meshes' faces written as a mesh of its own in its own color: the faces every corner of which the
// named targets move by at least `share` of the most they move any point.

import Foundation

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("obj2cage: \(words)\n".utf8))
    exit(1)
}

/// A target file's offsets, by point.
func offsets(_ path: String) -> [(index: Int, by: [Double])] {
    guard let lines = try? String(contentsOfFile: path, encoding: .utf8) else { fail("cannot read \(path)") }
    var found: [(Int, [Double])] = []
    for line in lines.split(separator: "\n") where !line.hasPrefix("#") {
        let words = line.split(separator: " ")
        guard words.count == 4, let index = Int(words[0]) else { continue }
        found.append((index, words.dropFirst().map { Double($0) ?? 0 }))
    }
    return found
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: obj2cage <mesh.obj> --out <member.toml> [--above <y>] [--target <file>=<weight>]… [--pair <less>:<more>=<weight>]… [--frame <scale>:<x>,<y>,<z>] [--flat] [--mark <id>:<color>:<share>:<file>,…]… --mesh <id>:<color>:<group>[,<group>…]…") }
let objPath = arguments.removeFirst()
var out = ""
var above = -Double.infinity
var targets: [(path: String, weight: Double)] = []
var pairs: [(path: String, weight: Double)] = []
var meshes: [(id: String, color: String, groups: Set<String>)] = []
var marks: [(id: String, color: String, share: Double, files: [String])] = []
var frame: (scale: Double, middle: [Double])? = nil
var flat = false
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    if flag == "--flat" {
        flat = true
        continue
    }
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    switch flag {
    case "--out": out = value
    case "--above": above = Double(value) ?? above
    case "--target", "--pair":
        guard let cut = value.lastIndex(of: "="), let weight = Double(value[value.index(after: cut)...]) else {
            fail("\(flag) \(value): write file=weight")
        }
        let name = String(value[..<cut])
        if flag == "--target" {
            targets.append((name, weight))
        } else {
            let ends = name.split(separator: ":").map(String.init)
            guard ends.count == 2 else { fail("--pair \(value): write less-file:more-file=weight") }
            if weight != 0 { pairs.append((weight > 0 ? ends[1] : ends[0], abs(weight))) }
        }
    case "--frame":
        let parts = value.split(separator: ":").map(String.init)
        let middle = parts.count == 2 ? parts[1].split(separator: ",").compactMap { Double($0) } : []
        guard let scale = Double(parts[0]), middle.count == 3 else { fail("--frame \(value): write scale:x,y,z") }
        frame = (scale, middle)
    case "--mesh":
        let parts = value.split(separator: ":").map(String.init)
        guard parts.count == 3 else { fail("--mesh \(value): write id:color:group,group") }
        meshes.append((parts[0], parts[1], Set(parts[2].split(separator: ",").map(String.init))))
    case "--mark":
        let parts = value.split(separator: ":").map(String.init)
        guard parts.count == 4, let share = Double(parts[2]) else { fail("--mark \(value): write id:color:share:file,file") }
        marks.append((parts[0], parts[1], share, parts[3].split(separator: ",").map(String.init)))
    default: fail("unknown flag \(flag)")
    }
}
guard !out.isEmpty, !meshes.isEmpty else { fail("--out and at least one --mesh are required") }

guard let text = try? String(contentsOfFile: objPath, encoding: .utf8) else { fail("cannot read \(objPath)") }
var points: [[Double]] = []
var faces: [(group: String, corners: [Int])] = []
var group = ""
for line in text.split(separator: "\n") {
    let words = line.split(separator: " ")
    guard let first = words.first else { continue }
    switch first {
    case "v": points.append(words.dropFirst().prefix(3).map { Double($0) ?? 0 })
    case "g": group = words.count > 1 ? String(words[1]) : ""
    case "f":
        faces.append((group, words.dropFirst().map { (Int($0.split(separator: "/")[0]) ?? 1) - 1 }))
    default: break
    }
}

func add(_ path: String, _ weight: Double) {
    for (index, by) in offsets(path) where index < points.count {
        for axis in 0..<3 { points[index][axis] += weight * by[axis] }
    }
}
for target in targets { add(target.path, target.weight) }

// The faces kept for each mesh, decided before any pair moves a point.
var kept: [[[Int]]] = meshes.map { mesh in
    faces.filter { mesh.groups.contains($0.group) && $0.corners.allSatisfy { points[$0][1] >= above } }.map(\.corners)
}
for pair in pairs { add(pair.path, pair.weight) }

// Each mark takes its faces out of the meshes.
var marked: [[[Int]]] = []
for mark in marks {
    var moved = [Double](repeating: 0, count: points.count)
    for file in mark.files {
        for (index, by) in offsets(file) where index < points.count {
            moved[index] = max(moved[index], (by[0] * by[0] + by[1] * by[1] + by[2] * by[2]).squareRoot())
        }
    }
    let least = mark.share * (moved.max() ?? 0)
    var own: [[Int]] = []
    for index in kept.indices {
        own += kept[index].filter { $0.allSatisfy { moved[$0] >= least } }
        kept[index].removeAll { $0.allSatisfy { moved[$0] >= least } }
    }
    marked.append(own)
}

var low = [Double.infinity, .infinity, .infinity], high = [-Double.infinity, -.infinity, -.infinity]
for corner in (kept + marked).joined().joined() {
    for axis in 0..<3 {
        low[axis] = min(low[axis], points[corner][axis])
        high[axis] = max(high[axis], points[corner][axis])
    }
}
let scale = frame?.scale ?? 240 / (high[1] - low[1])
let middle = frame?.middle ?? (0..<3).map { (low[$0] + high[$0]) / 2 }

var toml = """
about = "part of a mesh read from \(URL(fileURLWithPath: objPath).lastPathComponent), each group a cage"
category = "things"
height = 240

[group.body]
joint = [0, 0, 0]

"""
let written = Array(zip(meshes.map { ($0.id, $0.color) }, kept)) + Array(zip(marks.map { ($0.id, $0.color) }, marked))
for ((id, color), own) in written where !own.isEmpty {
    // Number the points this mesh uses in the order its faces first name them.
    var place: [Int: Int] = [:]
    var order: [Int] = []
    for corner in own.joined() where place[corner] == nil {
        place[corner] = order.count
        order.append(corner)
    }
    let places = order.map { index -> String in
        let at = (0..<3).map { String(format: "%.3f", (points[index][$0] - middle[$0]) * scale) }
        return "[\(at.joined(separator: ", "))]"
    }
    let rings = own.map { "[" + $0.map { String(place[$0]!) }.joined(separator: ", ") + "]" }
    toml += """

    [[shape]]
    in = "body"
    id = "\(id)"
    kind = "mesh"
    color = "\(color)"
    \(flat ? "shade = \"\(color)\"" : "finish = \"lit\"")
    cage = { points = [
    \(places.joined(separator: ",\n"))
    ], faces = [
    \(rings.joined(separator: ",\n"))
    ] }

    """
    print("\(id): \(order.count) points, \(own.count) faces")
}
print("frame \(String(format: "%.4f", scale)):\(middle.map { String(format: "%.4f", $0) }.joined(separator: ","))")
do { try toml.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
