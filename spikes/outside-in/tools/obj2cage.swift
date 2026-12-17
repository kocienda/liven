// obj2cage: write part of an OBJ mesh as a Liven cast member whose meshes are cages.
//
// Reads the OBJ's points, groups and faces, adds MakeHuman targets (lines of `index x y z`, an offset a point) at the
// weights given, keeps the faces of the groups named that stand wholly above a height, and writes one cage a
// `--mesh`, its points scaled so the kept part is 240 tall about its own middle, y up and z out of its front.
//
//   obj2cage <mesh.obj> --out <member.toml> [--above <y>] [--target <file>=<weight>]…
//       --mesh <id>:<color>:<group>[,<group>…]…

import Foundation

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("obj2cage: \(words)\n".utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: obj2cage <mesh.obj> --out <member.toml> [--above <y>] [--target <file>=<weight>]… --mesh <id>:<color>:<group>[,<group>…]…") }
let objPath = arguments.removeFirst()
var out = ""
var above = -Double.infinity
var targets: [(path: String, weight: Double)] = []
var meshes: [(id: String, color: String, groups: Set<String>)] = []
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    switch flag {
    case "--out": out = value
    case "--above": above = Double(value) ?? above
    case "--target":
        guard let cut = value.lastIndex(of: "="), let weight = Double(value[value.index(after: cut)...]) else {
            fail("--target \(value): write file=weight")
        }
        targets.append((String(value[..<cut]), weight))
    case "--mesh":
        let parts = value.split(separator: ":").map(String.init)
        guard parts.count == 3 else { fail("--mesh \(value): write id:color:group,group") }
        meshes.append((parts[0], parts[1], Set(parts[2].split(separator: ",").map(String.init))))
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

for target in targets {
    guard let lines = try? String(contentsOfFile: target.path, encoding: .utf8) else { fail("cannot read \(target.path)") }
    for line in lines.split(separator: "\n") where !line.hasPrefix("#") {
        let words = line.split(separator: " ")
        guard words.count == 4, let index = Int(words[0]), index < points.count else { continue }
        for axis in 0..<3 { points[index][axis] += target.weight * (Double(words[axis + 1]) ?? 0) }
    }
}

// The faces kept for each mesh, and the box of every point they use.
var kept: [[[Int]]] = []
var low = [Double.infinity, .infinity, .infinity], high = [-Double.infinity, -.infinity, -.infinity]
for mesh in meshes {
    let own = faces.filter { mesh.groups.contains($0.group) && $0.corners.allSatisfy { points[$0][1] >= above } }
        .map(\.corners)
    for corner in own.joined() {
        for axis in 0..<3 {
            low[axis] = min(low[axis], points[corner][axis])
            high[axis] = max(high[axis], points[corner][axis])
        }
    }
    kept.append(own)
}
let scale = 240 / (high[1] - low[1])
let middle = (0..<3).map { (low[$0] + high[$0]) / 2 }

var toml = """
about = "part of a mesh read from \(URL(fileURLWithPath: objPath).lastPathComponent), each group a cage"
category = "things"
height = 240

[group.body]
joint = [0, 0, 0]

"""
for (mesh, own) in zip(meshes, kept) {
    // Number the points this mesh uses in the order its faces first name them.
    var place: [Int: Int] = [:]
    var order: [Int] = []
    for corner in own.joined() where place[corner] == nil {
        place[corner] = order.count
        order.append(corner)
    }
    let written = order.map { index -> String in
        let at = (0..<3).map { String(format: "%.3f", (points[index][$0] - middle[$0]) * scale) }
        return "[\(at.joined(separator: ", "))]"
    }
    let rings = own.map { "[" + $0.map { String(place[$0]!) }.joined(separator: ", ") + "]" }
    toml += """

    [[shape]]
    in = "body"
    id = "\(mesh.id)"
    kind = "mesh"
    color = "\(mesh.color)"
    finish = "lit"
    cage = { points = [
    \(written.joined(separator: ",\n"))
    ], faces = [
    \(rings.joined(separator: ",\n"))
    ] }

    """
    print("\(mesh.id): \(order.count) points, \(own.count) faces")
}
do { try toml.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
