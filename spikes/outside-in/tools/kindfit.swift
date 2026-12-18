// kindfit: set a kind's params from a mesh in three dimensions.
//
// The kind is a Liven cast member with named params; the mesh is a cast member too, as `obj2cage` writes one, in the
// same space. Both are cut by the same planes with `liven measure --section`, so the kind's surface is read from the
// engine and never built again here. The error is how far each cut of the mesh stands from the kind's cut in the
// same plane, and how far the kind's cut stands outside the mesh's, and a pattern search moves the params to lessen it.
//
//   kindfit --liven <liven> --kind <member.toml> --mesh <member.toml> --param <name>=<start>:<step>:<least>:<most>…
//       [--across <n>] [--along <z>,…] [--level <y>,…] [--box <x0>,<x1>] [--report <file>]
//
// `--box` is the mesh's reach along x; `--across` planes (24 unless given) cut it square to x, evenly. `--along`
// planes are square to z at those places and `--level` planes square to y. The setting found is printed as
// `name=value` lines; the error it prints is the solver's own and no result.

import Foundation

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("kindfit: \(words)\n".utf8))
    exit(1)
}

typealias P = SIMD2<Double>

struct Cut {
    var loops: [[P]] = []      // each run of the cut, closed or not, in the plane's own coordinates
    var points: [P] = []       // the runs sampled every few px
}

var arguments = Array(CommandLine.arguments.dropFirst())
var liven = "", kind = "", mesh = "", report: String? = nil
var params: [(name: String, value: Double, step: Double, least: Double, most: Double)] = []
var across = 24
var along: [Double] = [0], level: [Double] = []
var box: [Double] = [-220, 220]
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    func numbers() -> [Double] { value.split(separator: ",").compactMap { Double($0) } }
    switch flag {
    case "--liven": liven = value
    case "--kind": kind = value
    case "--mesh": mesh = value
    case "--report": report = value
    case "--across": across = Int(value) ?? across
    case "--along": along = numbers()
    case "--level": level = numbers()
    case "--box": box = numbers()
    case "--param":
        let sides = value.split(separator: "=").map(String.init)
        let n = sides.count == 2 ? sides[1].split(separator: ":").compactMap { Double($0) } : []
        guard n.count == 4 else { fail("--param \(value): write name=start:step:least:most") }
        params.append((sides[0], n[0], n[1], n[2], n[3]))
    default: fail("unknown flag \(flag)")
    }
}
guard !liven.isEmpty, !kind.isEmpty, !mesh.isEmpty, !params.isEmpty, box.count == 2 else {
    fail("--liven, --kind, --mesh, --box and at least one --param are required")
}

var planes: [String] = []
var planeNames: [String] = []
for i in 0..<across {
    let x = box[0] + (Double(i) + 0.5) / Double(across) * (box[1] - box[0])
    planes.append(String(format: "%.2f,0,0,1,0,0", x))
    planeNames.append(String(format: "x %.0f", x))
}
for z in along {
    planes.append(String(format: "0,0,%.2f,0,0,1", z))
    planeNames.append(String(format: "z %.0f", z))
}
for y in level {
    planes.append(String(format: "0,%.2f,0,0,1,0", y))
    planeNames.append(String(format: "y %.0f", y))
}

/// A member's cuts by every plane, at a setting.
func cuts(of member: String, with setting: [(String, Double)]) -> [Cut]? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: liven)
    var words = ["measure", member]
    for plane in planes { words += ["--section", plane] }
    for (name, value) in setting { words += ["--with", "\(name)=\(String(format: "%.4f", value))"] }
    process.arguments = words
    let pipe = Pipe(), errors = Pipe()
    process.standardOutput = pipe
    process.standardError = errors
    do { try process.run() } catch { fail("cannot run \(liven)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    let said = errors.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        FileHandle.standardError.write(said)
        return nil
    }
    var found: [Cut] = []
    for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
        if line.hasPrefix("section at") {
            found.append(Cut())
            continue
        }
        let fields = line.split(separator: "\t")
        guard fields.count >= 4, !found.isEmpty else { continue }
        var loop: [P] = []
        for pair in fields[3].split(separator: " ") {
            let xy = pair.split(separator: ",").compactMap { Double($0) }
            if xy.count == 2 { loop.append(P(xy[0], xy[1])) }
        }
        guard loop.count > 1 else { continue }
        if fields[2] == "closed" { loop.append(loop[0]) }
        found[found.count - 1].loops.append(loop)
        // Sample the run every 3 px.
        var carried = 0.0
        for i in 1..<loop.count {
            let a = loop[i - 1], b = loop[i]
            let length = ((b - a) * (b - a)).sum().squareRoot()
            var at = 3 - carried
            while at <= length {
                found[found.count - 1].points.append(a + (b - a) * (at / length))
                at += 3
            }
            carried = (carried + length).truncatingRemainder(dividingBy: 3)
        }
    }
    return found.count == planes.count ? found : nil
}

func nearest(_ p: P, _ points: [P]) -> Double {
    var best = Double.infinity
    for q in points {
        let d = (q - p) * (q - p)
        best = min(best, d.sum())
    }
    return best.squareRoot()
}

/// Whether a place is inside a cut's runs, by the even-odd rule.
func inside(_ p: P, _ loops: [[P]]) -> Bool {
    var odd = false
    for loop in loops {
        for i in 1..<loop.count {
            let a = loop[i - 1], b = loop[i]
            if (a.y > p.y) != (b.y > p.y), p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) { odd.toggle() }
        }
    }
    return odd
}

let cap = 60.0
guard let target = cuts(of: mesh, with: []) else { fail("cannot cut \(mesh)") }

/// The error of a setting, whole and plane by plane, in px rms.
func error(_ setting: [Double]) -> (whole: Double, each: [Double]) {
    guard let made = cuts(of: kind, with: Array(zip(params.map(\.name), setting))) else { return (.infinity, []) }
    var sum = 0.0, count = 0.0
    var each: [Double] = []
    for (t, k) in zip(target, made) {
        var own = 0.0, n = 0.0
        for p in t.points {
            let d = k.points.isEmpty ? cap : min(cap, nearest(p, k.points))
            own += d * d
            n += 1
        }
        for p in k.points where t.points.isEmpty || !inside(p, t.loops) {
            let d = t.points.isEmpty ? cap : min(cap, nearest(p, t.points))
            own += d * d
            n += 1
        }
        each.append(n > 0 ? (own / n).squareRoot() : 0)
        sum += own
        count += n
    }
    return ((sum / max(count, 1)).squareRoot(), each)
}

var now = params.map(\.value)
var steps = params.map(\.step)
var best = error(now)
var draws = 1
print(String(format: "start %.2f px", best.whole))
while steps.max()! >= 0.75 {
    // Every param a step each way, all at once.
    var trials: [(index: Int, value: Double)] = []
    for i in params.indices {
        for side in [-1.0, 1.0] {
            let value = min(params[i].most, max(params[i].least, now[i] + side * steps[i]))
            if value != now[i] { trials.append((i, value)) }
        }
    }
    var errors = [Double](repeating: .infinity, count: trials.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: trials.count) { t in
        var setting = now
        setting[trials[t].index] = trials[t].value
        let e = error(setting).whole
        lock.lock()
        errors[t] = e
        lock.unlock()
    }
    draws += trials.count
    // The better way for each param that has one, taken together if together they are better still.
    var together = now
    var single: (error: Double, index: Int, value: Double)? = nil
    for i in params.indices {
        let own = trials.indices.filter { trials[$0].index == i && errors[$0] < best.whole }.min { errors[$0] < errors[$1] }
        if let own {
            together[i] = trials[own].value
            if single == nil || errors[own] < single!.error { single = (errors[own], i, trials[own].value) }
        } else {
            steps[i] /= 2
        }
    }
    guard let single else { continue }
    let all = error(together)
    draws += 1
    if all.whole < single.error {
        now = together
        best = all
    } else {
        now[single.index] = single.value
        best = error(now)
        draws += 1
    }
    print(String(format: "%.2f px after %d cuts", best.whole, draws))
}

print(String(format: "solver's error %.2f px rms over %d planes, %d cuts", best.whole, planes.count, draws))
for (param, value) in zip(params, now) { print("\(param.name)=\(String(format: "%.1f", value))") }
if let report {
    var text = "plane\trms px\n"
    for (name, e) in zip(planeNames, best.each) { text += "\(name)\t\(String(format: "%.2f", e))\n" }
    try? text.write(toFile: report, atomically: true, encoding: .utf8)
}
