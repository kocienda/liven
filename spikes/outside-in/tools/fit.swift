// fit: recover a movie's params from pictures of it.
//
// The movie is a template whose `{{name}}` holes the fitter fills. Each trial is drawn by `liven still --no-ground`,
// cut into equal cells left to right, one a view, and read as numbers: in each cell the outline's reach along rays
// from the cell's center, and, where `--inside r,g,b` names a color, the box of that color's pixels (a feature seen
// inside the outline). The params are moved by Levenberg-Marquardt, the slopes taken by drawing each param a step
// away, until the numbers match the target picture's.
//
//   fit --template <file> --target <png> --cells <n> --param <name>=<start>[:<lo>..<hi>[:<step>]]… --work <dir> --liven <path>
//       [--cell-param <name>=<start>,<start>…[:<step>]]… [--inside <r>,<g>,<b>] [--rays <n>] [--scale <n>]
//       [--step <h>] [--rounds <n>]
//
// A `--cell-param` is one value a cell, a view's own pose, filling the holes `{{name0}}`, `{{name1}}`…. A cell's value
// moves only that cell's numbers, so all the cells' values of one name are stepped in one draw.

import CoreGraphics
import Foundation
import ImageIO

struct Param {
    var name: String
    var value: Double
    var low = -Double.infinity
    var high = Double.infinity
    /// How far it is stepped for a slope; nil for the fitter's own step.
    var step: Double? = nil
    /// The cell it belongs to, or nil for a param every cell shares.
    var cell: Int? = nil
    /// Which draw of a round steps it: params of one group are stepped together.
    var group = 0
}

struct Options {
    var template = ""
    var target = ""
    var cells = 1
    var params: [Param] = []
    var work = ""
    var liven = ""
    var inside: [Double]? = nil
    var rays = 90
    var rows = 0
    var scale = 1
    var step = 0.05
    var rounds = 20
}

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("fit: \(words)\n".utf8))
    exit(1)
}

func readOptions() -> Options {
    var options = Options()
    var arguments = Array(CommandLine.arguments.dropFirst())
    var cellNames: [String: String] = [:]
    func next(_ flag: String) -> String {
        guard !arguments.isEmpty else { fail("\(flag) needs a value") }
        return arguments.removeFirst()
    }
    while !arguments.isEmpty {
        let flag = arguments.removeFirst()
        switch flag {
        case "--template": options.template = next(flag)
        case "--target": options.target = next(flag)
        case "--cells": options.cells = Int(next(flag)) ?? 1
        case "--work": options.work = next(flag)
        case "--liven": options.liven = next(flag)
        case "--rays": options.rays = Int(next(flag)) ?? 90
        case "--rows": options.rows = Int(next(flag)) ?? 0
        case "--scale": options.scale = Int(next(flag)) ?? 1
        case "--step": options.step = Double(next(flag)) ?? 0.05
        case "--rounds": options.rounds = Int(next(flag)) ?? 20
        case "--inside": options.inside = next(flag).split(separator: ",").compactMap { Double($0) }
        case "--param":
            // name=start or name=start:lo..hi
            let text = next(flag)
            let halves = text.split(separator: "=", maxSplits: 1).map(String.init)
            guard halves.count == 2 else { fail("--param \(text): write name=start[:lo..hi]") }
            let parts = halves[1].split(separator: ":").map(String.init)
            guard let start = Double(parts[0]) else { fail("--param \(text): the start is no number") }
            var param = Param(name: halves[0], value: start)
            if parts.count >= 2 {
                let ends = parts[1].components(separatedBy: "..").compactMap { Double($0) }
                guard ends.count == 2 else { fail("--param \(text): write the bounds as lo..hi") }
                param.low = ends[0]
                param.high = ends[1]
            }
            if parts.count == 3 { param.step = Double(parts[2]) }
            options.params.append(param)
        case "--cell-param":
            // name=start,start,…[:step], a value for each cell
            let text = next(flag)
            let halves = text.split(separator: "=", maxSplits: 1).map(String.init)
            guard halves.count == 2 else { fail("--cell-param \(text): write name=start,start…[:step]") }
            let parts = halves[1].split(separator: ":").map(String.init)
            let starts = parts[0].split(separator: ",").compactMap { Double($0) }
            let step = parts.count == 2 ? Double(parts[1]) : nil
            for (cell, start) in starts.enumerated() {
                var param = Param(name: "\(halves[0])\(cell)", value: start)
                param.step = step
                param.cell = cell
                param.group = -1
                cellNames[param.name] = halves[0]
                options.params.append(param)
            }
        default: fail("unknown flag \(flag)")
        }
    }
    if options.template.isEmpty || options.target.isEmpty || options.work.isEmpty || options.liven.isEmpty
        || options.params.isEmpty
    {
        fail("--template, --target, --work, --liven and at least one --param are required")
    }
    // Number the draws of a round: one for each shared param, one for each name of cell params.
    var groups: [String: Int] = [:]
    for index in options.params.indices {
        let key = cellNames[options.params[index].name] ?? options.params[index].name
        if groups[key] == nil { groups[key] = groups.count }
        options.params[index].group = groups[key]!
    }
    return options
}

/// A picture as premultiplied RGBA bytes.
struct Picture {
    var width: Int
    var height: Int
    var bytes: [UInt8]

    init(path: String) {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { fail("cannot read the picture \(path)") }
        width = image.width
        height = image.height
        bytes = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// Coverage at a pixel, 0 to 1, and 0 outside the picture.
    func alpha(_ x: Int, _ y: Int) -> Double {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return Double(bytes[(y * width + x) * 4 + 3]) / 255
    }

    /// Coverage at any place, blended between the four pixels about it.
    func alpha(at x: Double, _ y: Double) -> Double {
        let fx = x - 0.5, fy = y - 0.5
        let x0 = Int(fx.rounded(.down)), y0 = Int(fy.rounded(.down))
        let tx = fx - Double(x0), ty = fy - Double(y0)
        let top = alpha(x0, y0) * (1 - tx) + alpha(x0 + 1, y0) * tx
        let bottom = alpha(x0, y0 + 1) * (1 - tx) + alpha(x0 + 1, y0 + 1) * tx
        return top * (1 - ty) + bottom * ty
    }

    /// Whether a pixel is opaque and within 40 of a color in each channel.
    func isColor(_ x: Int, _ y: Int, _ color: [Double]) -> Bool {
        let at = (y * width + x) * 4
        guard bytes[at + 3] > 200 else { return false }
        for channel in 0..<3 where abs(Double(bytes[at + channel]) - color[channel]) > 40 { return false }
        return true
    }
}

/// A picture read as numbers: for each cell, the outline's reach along each ray from the cell's center, then, where an
/// inside color is named, the left, right, top and bottom of that color's pixels about the center (zeros where none).
func features(of picture: Picture, _ options: Options) -> [Double] {
    var numbers: [Double] = []
    let cellWidth = Double(picture.width) / Double(options.cells)
    let most = (cellWidth * cellWidth / 4 + Double(picture.height * picture.height) / 4).squareRoot()
    for cell in 0..<options.cells {
        let centerX = (Double(cell) + 0.5) * cellWidth
        let centerY = Double(picture.height) / 2
        for ray in 0..<options.rays {
            let angle = 2 * Double.pi * Double(ray) / Double(options.rays)
            let dx = cos(angle), dy = sin(angle)
            // Walk in from outside in half-pixel steps to the first crossing of half coverage, and place it between
            // the two samples either side.
            var reach = 0.0
            var distance = most
            var before = 0.0
            while distance > 0 {
                let x = centerX + dx * distance, y = centerY + dy * distance
                let inCell = x >= Double(cell) * cellWidth && x < Double(cell + 1) * cellWidth
                let now = inCell ? picture.alpha(at: x, y) : 0
                if now >= 0.5 {
                    let share = now == before ? 0 : (now - 0.5) / (now - before)
                    reach = distance + 0.5 * share
                    break
                }
                before = now
                distance -= 0.5
            }
            numbers.append(reach)
        }
        // Rows: at each of `rows` heights evenly down the cell, where the outline's left and right edges stand about
        // the center, each placed between the two pixels either side of half coverage; zeros for an empty row.
        for row in 0..<options.rows {
            let y = (Double(row) + 0.5) * Double(picture.height) / Double(options.rows)
            let from = Double(cell) * cellWidth, to = Double(cell + 1) * cellWidth
            var left = 0.0, right = 0.0
            var x = from + 0.5
            var before = 0.0
            while x < to {
                let now = picture.alpha(at: x, y)
                if now >= 0.5 {
                    left = x - (now == before ? 0 : (now - 0.5) / (now - before)) - centerX
                    break
                }
                before = now
                x += 1
            }
            x = to - 0.5
            before = 0
            while x > from {
                let now = picture.alpha(at: x, y)
                if now >= 0.5 {
                    right = x + (now == before ? 0 : (now - 0.5) / (now - before)) - centerX
                    break
                }
                before = now
                x -= 1
            }
            numbers += [left, right]
        }
        if let color = options.inside {
            var left = Double.infinity, right = -Double.infinity, top = Double.infinity, bottom = -Double.infinity
            for y in 0..<picture.height {
                for x in Int(Double(cell) * cellWidth)..<Int(Double(cell + 1) * cellWidth)
                where picture.isColor(x, y, color) {
                    left = min(left, Double(x))
                    right = max(right, Double(x) + 1)
                    top = min(top, Double(y))
                    bottom = max(bottom, Double(y) + 1)
                }
            }
            if left.isFinite {
                numbers += [left - centerX, right - centerX, top - centerY, bottom - centerY]
            } else {
                numbers += [0, 0, 0, 0]
            }
        }
    }
    return numbers
}

let options = readOptions()
let templateText: String
do { templateText = try String(contentsOfFile: options.template, encoding: .utf8) } catch {
    fail("cannot read the template \(options.template)")
}
try? FileManager.default.createDirectory(atPath: options.work, withIntermediateDirectories: true)
var trials = 0

/// Draws the movie at each set of values, all at once, and reads each picture as numbers.
func evaluate(_ sets: [[Double]]) -> [[Double]] {
    var results = [[Double]](repeating: [], count: sets.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: sets.count) { index in
        var text = templateText
        for (param, value) in zip(options.params, sets[index]) {
            text = text.replacingOccurrences(of: "{{\(param.name)}}", with: String(format: "%.6f", value))
        }
        let movie = "\(options.work)/trial-\(index).liven"
        let picture = "\(options.work)/trial-\(index).png"
        try? text.write(toFile: movie, atomically: true, encoding: .utf8)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: options.liven)
        process.arguments = ["still", movie, "--out", picture, "--no-ground", "--scale", "\(options.scale)"]
        let errors = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        do { try process.run() } catch { fail("cannot run \(options.liven)") }
        let said = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            fail("liven refused a trial: \(String(decoding: said, as: UTF8.self))")
        }
        let numbers = features(of: Picture(path: picture), options)
        lock.lock()
        results[index] = numbers
        lock.unlock()
    }
    trials += sets.count
    return results
}

/// Solves a small dense system by elimination with pivoting; nil where it is singular.
func solve(_ matrix: [[Double]], _ right: [Double]) -> [Double]? {
    var a = matrix, b = right
    let n = b.count
    for column in 0..<n {
        var pivot = column
        for row in column..<n where abs(a[row][column]) > abs(a[pivot][column]) { pivot = row }
        guard abs(a[pivot][column]) > 1e-12 else { return nil }
        a.swapAt(column, pivot)
        b.swapAt(column, pivot)
        for row in (column + 1)..<n {
            let factor = a[row][column] / a[column][column]
            for k in column..<n { a[row][k] -= factor * a[column][k] }
            b[row] -= factor * b[column]
        }
    }
    var x = [Double](repeating: 0, count: n)
    for row in stride(from: n - 1, through: 0, by: -1) {
        var sum = b[row]
        for k in (row + 1)..<n { sum -= a[row][k] * x[k] }
        x[row] = sum / a[row][row]
    }
    return x
}

func cost(_ numbers: [Double], _ target: [Double]) -> Double {
    zip(numbers, target).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }
}

func line(_ round: Int, _ values: [Double], _ numbers: [Double], _ target: [Double]) {
    let rms = (cost(numbers, target) / Double(target.count)).squareRoot()
    let worst = zip(numbers, target).map { abs($0 - $1) }.max() ?? 0
    let said = zip(options.params, values).map { "\($0.name)=\(String(format: "%.4f", $1))" }.joined(separator: " ")
    print("round \(round): \(said)  rms \(String(format: "%.3f", rms)) px  worst \(String(format: "%.2f", worst)) px")
}

let target = features(of: Picture(path: options.target), options)
var values = options.params.map(\.value)
var current = evaluate([values])[0]
guard current.count == target.count else { fail("the target and a trial are not the same size") }
line(0, values, current, target)
var damping = 1.0
let count = values.count
let rowsPerCell = target.count / options.cells

for round in 1...options.rounds {
    // Slopes: each param a step away, toward whichever bound leaves room, the params of one group in one draw.
    let groupCount = (options.params.map(\.group).max() ?? 0) + 1
    var stepped = [[Double]](repeating: values, count: groupCount)
    var steps: [Double] = []
    for index in 0..<count {
        let size = options.params[index].step ?? options.step
        let step = values[index] + size <= options.params[index].high ? size : -size
        stepped[options.params[index].group][index] += step
        steps.append(step)
    }
    let moved = evaluate(stepped)
    let residual = zip(current, target).map { $0 - $1 }
    var normal = [[Double]](repeating: [Double](repeating: 0, count: count), count: count)
    var gradient = [Double](repeating: 0, count: count)
    for row in 0..<target.count {
        let rowCell = row / rowsPerCell
        let slopes = (0..<count).map { index -> Double in
            if let cell = options.params[index].cell, cell != rowCell { return 0 }
            return (moved[options.params[index].group][row] - current[row]) / steps[index]
        }
        for i in 0..<count {
            gradient[i] += slopes[i] * residual[row]
            for j in 0..<count { normal[i][j] += slopes[i] * slopes[j] }
        }
    }
    var improved = false
    var change = 0.0
    for _ in 0..<6 {
        var damped = normal
        for i in 0..<count { damped[i][i] += damping * max(normal[i][i], 1e-9) }
        guard let delta = solve(damped, gradient.map { -$0 }) else {
            damping *= 10
            continue
        }
        var trial = values
        for i in 0..<count {
            trial[i] = min(max(values[i] + delta[i], options.params[i].low), options.params[i].high)
        }
        let numbers = evaluate([trial])[0]
        if cost(numbers, target) < cost(current, target) {
            change = zip(trial, values).map { abs($0 - $1) }.max() ?? 0
            values = trial
            current = numbers
            damping = max(damping / 10, 1e-9)
            improved = true
            break
        }
        damping *= 10
    }
    line(round, values, current, target)
    if !improved || change < 1e-4 { break }
}
print("drawn \(trials) times")
// Leave the fitted movie and its picture in the work folder as `fit.liven` and `fit.png`.
_ = evaluate([values])
for kind in ["liven", "png"] {
    try? FileManager.default.removeItem(atPath: "\(options.work)/fit.\(kind)")
    try? FileManager.default.copyItem(atPath: "\(options.work)/trial-0.\(kind)", toPath: "\(options.work)/fit.\(kind)")
}
