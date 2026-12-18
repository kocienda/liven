// facefit: a real person as a setting of MakeHuman's head, fitted to many photographs of them at once.
//
//   facefit table <name>=<member.points>,<map.tsv>… --out <vision.map>
//   facefit read <folder>… --out <photos.tsv>
//   facefit fit <photos.tsv> --table <vision.map> --plain <plain.points> --data <makehuman/data>
//               --out <name.person> --poses <poses.tsv> [--skip a,b,…] [--nose-only]
//   facefit profile <folder>… --start <name.person> --plain <plain.points> --data <makehuman/data>
//               --out <name.person> [--sheet <check.png>]
//   facefit mesh <model.obj>… [--expressions] [--rounds n] --plain <plain.points> --data <makehuman/data> --out <name.person> [--cloud <face.xyz>]
//   facefit cloud <member.points> --out <model.obj> [--count 300000] [--seed 1]
//   facefit check <model.obj>… --table <vision.map> --plain <plain.points> --data <makehuman/data> --atlas <nose.atlas>
//               [--yardstick <nose.yardstick>] [--truth <member.points>] [--gap <member.points>] [--starts 7] [--seed 1]
//               [--stages truth,held,starts,sliders] [--expressions] [--rounds 24] [--held-mark mm] [--mark-share 0.35] [--step-rounds 60]
//   facefit show <poses.tsv> --member <member.toml> --points <member.points> --atlas <nose.atlas>
//               --liven <liven> --work <dir> --out <sheet.png> [--pick 6]
//
// `table` joins the landmark maps of several drawn people (`landmap`) into one table: for each of Vision's face
// points at each turn and pitch, the skin point it sits on, chosen as the one most people's maps agree on, and how
// far the people's own readings scatter about it. That table is what makes Vision's 2D points say something of a
// 3D head.
//
// `read` runs Vision on every picture of the folders and keeps each one's largest face.
//
// `fit` finds one head and a camera a photograph. The head is the plain man moved by MakeHuman's sliders and by
// four amounts of its macro targets (female, old, Asian, African); a camera is a turn, a pitch, a roll, a scale
// and a place, with no perspective. Cameras and head are found in turn: each camera by search and then by least
// squares with the head held, then the head with the cameras held, which is a straight least-squares problem
// since every point of the head is a sum of the sliders' pulls. Every slider is held toward 0, so one the
// photographs say nothing of stays there. A photograph the head cannot be laid on is left out and named.
//
// `profile` betters the nose from side views, which say what face points cannot: how far it stands out. Each
// picture's subject is cut out by Vision and its front edge read row by row; the head's own front edge from the
// side is laid along it, forehead to chin, by a nod, a scale and a place; and the nose's sliders are then moved
// so the stretch from brow to lip lies on the picture's edge, each held toward where `fit` left it.
//
// `show` draws the check: photographs picked across the turns, each with the nose's atlas laid on it at the
// fitted camera, over the fitted head drawn by Liven at that same camera.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision
import simd

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("facefit: \(words)\n".utf8))
    exit(1)
}

typealias P = [Double]
func sub(_ a: P, _ b: P) -> P { [a[0] - b[0], a[1] - b[1], a[2] - b[2]] }
func add(_ a: P, _ b: P) -> P { [a[0] + b[0], a[1] + b[1], a[2] + b[2]] }
func times(_ a: P, _ k: Double) -> P { [a[0] * k, a[1] * k, a[2] * k] }
func distance(_ a: P, _ b: P) -> Double { let d = sub(a, b); return (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).squareRoot() }
let pxPerUnit = 78.8

func lines(_ file: String) -> [[Substring]] {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
    return text.split(separator: "\n").map { $0.split(separator: "\t", omittingEmptySubsequences: false) }
}

/// A points file's skin: each point's place by MakeHuman's index.
func skin(_ file: String) -> [Int: P] {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
    var places: [Int: P] = [:]
    for line in text.split(separator: "\n") {
        let words = line.split(separator: " ")
        if words.first == "v", words.count == 5, let index = Int(words[1]) { places[index] = words[2...].compactMap { Double($0) } }
    }
    guard !places.isEmpty else { fail("\(file) holds no skin") }
    return places
}

/// A picture read upright, its longer side held to 1600 px, so every tool sees the same pixels.
func picture(_ path: String) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 1600,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
}

func write(_ image: CGImage, to path: String) {
    guard let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("cannot write \(path)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fail("cannot write \(path)") }
}

// MARK: A camera

/// A camera with no perspective: the head turned about x by the pitch, about y by the turn and about z by the
/// roll, degrees, then scaled and set down on the picture, whose y runs down.
struct Camera {
    var turn = 0.0, pitch = 0.0, roll = 0.0, scale = 1.0, x = 0.0, y = 0.0

    func turned(_ p: P) -> P {
        let a = pitch * .pi / 180, b = turn * .pi / 180, c = roll * .pi / 180
        let y1 = p[1] * cos(a) - p[2] * sin(a), z1 = p[1] * sin(a) + p[2] * cos(a)
        let x2 = p[0] * cos(b) + z1 * sin(b), z2 = -p[0] * sin(b) + z1 * cos(b)
        return [x2 * cos(c) - y1 * sin(c), x2 * sin(c) + y1 * cos(c), z2]
    }
    func seen(_ p: P) -> (x: Double, y: Double) {
        let now = turned(p)
        return (x + scale * now[0], y - scale * now[1])
    }
    var numbers: [Double] {
        get { [turn, pitch, roll, log(scale), x, y] }
        set { (turn, pitch, roll, scale, x, y) = (newValue[0], newValue[1], newValue[2], exp(newValue[3]), newValue[4], newValue[5]) }
    }
}

/// The answer of a small set of straight equations, by elimination.
func solved(_ matrix: [[Double]], _ right: [Double]) -> [Double] {
    var a = matrix, b = right
    let n = b.count
    for column in 0..<n {
        let pivot = (column..<n).max { abs(a[$0][column]) < abs(a[$1][column]) }!
        a.swapAt(column, pivot)
        b.swapAt(column, pivot)
        guard abs(a[column][column]) > 1e-14 else { continue }
        for row in (column + 1)..<n {
            let factor = a[row][column] / a[column][column]
            guard factor != 0 else { continue }
            for k in column..<n { a[row][k] -= factor * a[column][k] }
            b[row] -= factor * b[column]
        }
    }
    var x = [Double](repeating: 0, count: n)
    for row in stride(from: n - 1, through: 0, by: -1) {
        var sum = b[row]
        for k in (row + 1)..<n { sum -= a[row][k] * x[k] }
        x[row] = abs(a[row][row]) > 1e-14 ? sum / a[row][row] : 0
    }
    return x
}

// MARK: The table

struct Table {
    /// By point (`region#index`) and view (`turn/pitch`): the skin point and the scatter about it, px.
    var entries: [String: [String: (vertex: Int, scatter: Double)]] = [:]

    init() {}
    init(_ file: String) {
        for words in lines(file).dropFirst() where words.count >= 6 {
            guard let vertex = Int(words[4]), let scatter = Double(words[5]) else { continue }
            entries["\(words[2])#\(words[3])", default: [:]]["\(words[0])/\(words[1])"] = (vertex, scatter)
        }
        guard !entries.isEmpty else { fail("\(file) holds no table") }
    }

    func at(_ point: String, turn: Double, pitch: Double) -> (vertex: Int, scatter: Double)? {
        let t = Int(max(-60, min(60, (turn / 15).rounded() * 15))), p = Int(max(-20, min(20, (pitch / 20).rounded() * 20)))
        return entries[point]?["\(t)/\(p)"]
    }
}

func makeTable(_ people: [(points: String, map: String)], out: String) {
    var hits: [String: [(person: Int, vertex: Int, place: P)]] = [:]
    var skins: [[Int: P]] = []
    for (number, person) in people.enumerated() {
        skins.append(skin(person.points))
        for words in lines(person.map).dropFirst() where words.count >= 11 && words[6] == "1" {
            guard let vertex = Int(words[10]) else { continue }
            let place = words[7...9].compactMap { Double($0) }
            hits["\(words[0])\t\(words[1])\t\(words[2])\t\(words[3])", default: []].append((number, vertex, place))
        }
    }
    var text = "turn\tpitch\tregion\tindex\tvertex\tscatter\tpeople\n"
    var byRegion: [String: [Double]] = [:]
    func order(_ key: String) -> (Double, Double, String, Int) {
        let w = key.split(separator: "\t")
        return (Double(w[1])!, Double(w[0])!, String(w[2]), Int(w[3])!)
    }
    for key in hits.keys.sorted(by: { order($0) < order($1) }) {
        let found = hits[key]!
        guard found.count * 2 >= people.count else { continue }
        var votes: [Int: Int] = [:]
        for hit in found { votes[hit.vertex, default: 0] += 1 }
        // The point most people's maps name; where they differ, the one that stands nearest all their readings.
        let chosen = votes.keys.min { a, b in
            func spread(_ v: Int) -> Double { found.reduce(0) { $0 + distance($1.place, skins[$1.person][v]!) } }
            return (-(votes[a]!), spread(a)) < (-(votes[b]!), spread(b))
        }!
        let scatter = (found.reduce(0) { $0 + pow(distance($1.place, skins[$1.person][chosen]!), 2) } / Double(found.count)).squareRoot()
        text += key + "\t\(chosen)\t" + String(format: "%.2f", scatter) + "\t\(found.count)\n"
        let words = key.split(separator: "\t")
        byRegion["\(words[2]) at \(abs(Int(words[0])!))", default: []].append(scatter)
    }
    do { try text.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print("scatter of \(people.count) people's readings about the chosen skin point, px at 240 tall, mean over a region's points:")
    let regions = Set(byRegion.keys.map { String($0.split(separator: " ")[0]) }).sorted()
    print("region".padding(toLength: 13, withPad: " ", startingAt: 0) + [0, 15, 30, 45, 60].map { String(format: "%7d", $0) }.joined())
    for region in regions {
        var line = region.padding(toLength: 13, withPad: " ", startingAt: 0)
        for turn in [0, 15, 30, 45, 60] {
            let values = byRegion["\(region) at \(turn)"] ?? []
            line += values.isEmpty ? "      -" : String(format: "%7.1f", values.reduce(0, +) / Double(values.count))
        }
        print(line)
    }
    print("wrote \(out)")
}

// MARK: Photographs

struct Photo {
    var path: String
    var width: Double, height: Double
    var box: [Double]
    /// Vision's points by `region#index`, px from the top left.
    var points: [String: (x: Double, y: Double)]
}

func readPhotos(_ folders: [String], out: String) {
    var text = "path\twidth\theight\tbox\tpoints\n"
    var kept = 0, seen = 0
    for folder in folders {
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).sorted()
        for name in names where ["jpg", "jpeg", "png", "webp", "gif", "tif", "tiff"].contains((name as NSString).pathExtension.lowercased()) {
            guard name != "contact.png", let image = picture(folder + "/" + name) else { continue }
            seen += 1
            let request = VNDetectFaceLandmarksRequest()
            request.revision = VNDetectFaceLandmarksRequestRevision3
            guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil,
                let face = (request.results ?? []).max(by: { $0.boundingBox.height < $1.boundingBox.height }),
                let marks = face.landmarks
            else { continue }
            let w = Double(image.width), h = Double(image.height)
            let box = face.boundingBox
            guard Double(box.height) * h >= 140 else { continue }
            let regions: [(String, VNFaceLandmarkRegion2D?)] = [
                ("contour", marks.faceContour), ("left-eye", marks.leftEye), ("right-eye", marks.rightEye),
                ("left-brow", marks.leftEyebrow), ("right-brow", marks.rightEyebrow), ("nose", marks.nose),
                ("nose-crest", marks.noseCrest), ("median", marks.medianLine), ("outer-lips", marks.outerLips),
                ("inner-lips", marks.innerLips), ("left-pupil", marks.leftPupil), ("right-pupil", marks.rightPupil),
            ]
            var points: [String] = []
            for (region, found) in regions {
                guard let found else { continue }
                for (index, point) in found.pointsInImage(imageSize: CGSize(width: w, height: h)).enumerated() {
                    points.append(String(format: "%@#%d,%.1f,%.1f", region, index, Double(point.x), h - Double(point.y)))
                }
            }
            let frame = [Double(box.minX) * w, (1 - Double(box.maxY)) * h, Double(box.width) * w, Double(box.height) * h]
            text += "\(folder)/\(name)\t\(Int(w))\t\(Int(h))\t" + frame.map { String(format: "%.0f", $0) }.joined(separator: ",") + "\t" + points.joined(separator: ";") + "\n"
            kept += 1
        }
    }
    do { try text.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print("\(seen) pictures, a face of 140 px or more in \(kept); wrote \(out)")
}

func photos(_ file: String) -> [Photo] {
    lines(file).dropFirst().compactMap { words in
        guard words.count >= 5, let w = Double(words[1]), let h = Double(words[2]) else { return nil }
        var points: [String: (x: Double, y: Double)] = [:]
        for entry in words[4].split(separator: ";") {
            let parts = entry.split(separator: ",")
            if parts.count == 3, let x = Double(parts[1]), let y = Double(parts[2]) { points[String(parts[0])] = (x, y) }
        }
        return Photo(path: String(words[0]), width: w, height: h, box: words[3].split(separator: ",").compactMap { Double($0) }, points: points)
    }
}

// MARK: The head

/// The head as a sum: the plain man less his own macro targets, plus the macro targets by four amounts, plus each
/// slider by its amount, the slider's `more` end above 0 and its `less` end below.
struct Head {
    var order: [Int]
    var bare: [Double]
    var pulls: [String: [Double]] = [:]
    var sliders: [(name: String, less: [String], more: [String])] = []
    let data: String
    let at: [Int: Int]

    static let ends: [(String, String)] = [
        ("decr", "incr"), ("down", "up"), ("in", "out"), ("backward", "forward"), ("concave", "convex"), ("compress", "uncompress"),
    ]

    init(plain: [Int: P], data: String, folders: [String]) {
        self.data = data
        order = plain.keys.sorted()
        at = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        bare = order.flatMap { plain[$0]! }
        for (name, weight) in Head.macro([0, 0, 0, 0]) { let pull = self.pull(name); for k in bare.indices { bare[k] -= weight * pull[k] } }
        for folder in folders {
            let names = Set(((try? FileManager.default.contentsOfDirectory(atPath: data + "/targets/" + folder)) ?? [])
                .filter { $0.hasSuffix(".target") }.map { String($0.dropLast(7)) })
            for name in names.sorted() {
                guard let dash = name.lastIndex(of: "-"), let pair = Head.ends.first(where: { $0.0 == name[name.index(after: dash)...] })
                else { continue }
                let stem = String(name[..<dash])
                guard names.contains(stem + "-" + pair.1), !stem.hasPrefix("r-") else { continue }
                let sided = stem.hasPrefix("l-")
                // A slider that moves a thing on the midline sideways makes the two sides differ; left out.
                if !sided && pair.0 == "in" && stem.hasSuffix("trans") { continue }
                // The head moved whole is the camera's to say.
                if stem == "head-trans" { continue }
                let stems = sided ? [stem, "r-" + stem.dropFirst(2)] : [stem]
                guard stems.allSatisfy({ names.contains($0 + "-" + pair.0) && names.contains($0 + "-" + pair.1) }) else { continue }
                sliders.append((
                    stems.map { folder + "/" + $0 }.joined(separator: "+") + "@\(pair.0)@\(pair.1)",
                    stems.map { "\(folder)/\($0)-\(pair.0)" }, stems.map { "\(folder)/\($0)-\(pair.1)" }))
            }
        }
    }

    /// The macro targets' weights at amounts of female, old, Asian and African.
    static func macro(_ m: [Double]) -> [String: Double] {
        var out: [String: Double] = [:]
        let race = [("african", m[3]), ("asian", m[2]), ("caucasian", 1 - m[2] - m[3])]
        for (sex, s) in [("female", m[0]), ("male", 1 - m[0])] {
            for (age, a) in [("old", m[1]), ("young", 1 - m[1])] where s * a != 0 {
                out["macrodetails/universal-\(sex)-\(age)-averagemuscle-averageweight"] = s * a
                for (name, r) in race where r != 0 { out["macrodetails/\(name)-\(sex)-\(age)"] = r * s * a }
            }
        }
        return out
    }

    mutating func pull(_ name: String) -> [Double] {
        if let kept = pulls[name] { return kept }
        var out = [Double](repeating: 0, count: order.count * 3)
        guard let text = try? String(contentsOfFile: data + "/targets/" + name + ".target", encoding: .utf8) else { fail("cannot read target \(name)") }
        for line in text.split(separator: "\n") {
            let words = line.split(separator: " ")
            guard words.count == 4, let index = Int(words[0]), let place = at[index] else { continue }
            for axis in 0..<3 { out[place * 3 + axis] = (Double(words[axis + 1]) ?? 0) * pxPerUnit }
        }
        pulls[name] = out
        return out
    }

    /// One slider's pull at the end its amount is on.
    mutating func pull(slider: Int, amount: Double) -> [Double] {
        var out = [Double](repeating: 0, count: order.count * 3)
        for name in amount < 0 ? sliders[slider].less : sliders[slider].more {
            let one = pull(name)
            for k in out.indices { out[k] += one[k] }
        }
        return amount < 0 ? out.map { -$0 } : out
    }

    mutating func shape(macro: [Double], amounts: [Double]) -> [Double] {
        var out = bare
        for (name, weight) in Head.macro(macro) { let one = pull(name); for k in out.indices { out[k] += weight * one[k] } }
        for (number, amount) in amounts.enumerated() where amount != 0 {
            let one = pull(slider: number, amount: amount)
            for k in out.indices { out[k] += amount * one[k] }
        }
        return out
    }

    func person(macro: [Double], amounts: [Double]) -> String {
        var text = ""
        for (name, weight) in Head.macro(macro).sorted(by: { $0.key < $1.key }) where abs(weight) > 0.001 { text += "\(name) \(String(format: "%.3f", weight))\n" }
        for (slider, amount) in zip(sliders, amounts) where abs(amount) > 0.005 { text += "\(slider.name) \(String(format: "%.3f", amount))\n" }
        return text
    }
}

// MARK: fit

let regionWeights: [String: Double] = [
    "left-eye": 1, "right-eye": 1, "left-brow": 0.7, "right-brow": 0.7, "nose": 1, "nose-crest": 1, "median": 0.5, "outer-lips": 0.3,
]

struct Match { var vertex: Int; var x: Double; var y: Double; var weight: Double }

func matches(_ photo: Photo, table: Table, head: Head, turn: Double, pitch: Double) -> [Match] {
    photo.points.compactMap { key, point in
        guard let weight = regionWeights[String(key.split(separator: "#")[0])], let entry = table.at(key, turn: turn, pitch: pitch),
            let place = head.at[entry.vertex]
        else { return nil }
        return Match(vertex: place, x: point.x, y: point.y, weight: weight / (1 + entry.scatter * entry.scatter / 4))
    }
}

func place(_ shape: [Double], _ vertex: Int) -> P { Array(shape[(vertex * 3)..<(vertex * 3 + 3)]) }

/// How far the head's points fall from the photograph's, in px of the head, each match twice (across, down).
func gaps(_ camera: Camera, _ found: [Match], _ shape: [Double]) -> [Double] {
    found.flatMap { match -> [Double] in
        let seen = camera.seen(place(shape, match.vertex))
        return [(seen.x - match.x) / camera.scale, (seen.y - match.y) / camera.scale]
    }
}
func weighed(_ gaps: [Double], _ found: [Match]) -> (sum: Double, weights: [Double]) {
    var weights: [Double] = [], sum = 0.0
    for (number, match) in found.enumerated() {
        let size = (gaps[2 * number] * gaps[2 * number] + gaps[2 * number + 1] * gaps[2 * number + 1]).squareRoot()
        // Past 2.5 px a point counts by its distance and not its square, so one bad point does not steer the rest.
        let weight = match.weight * (size > 2.5 ? 2.5 / size : 1)
        weights.append(weight)
        sum += weight * size * size
    }
    return (sum, weights)
}
func rms(_ gaps: [Double], _ found: [Match]) -> Double {
    let whole = found.reduce(0) { $0 + $1.weight }
    var sum = 0.0
    for (number, match) in found.enumerated() { sum += match.weight * (gaps[2 * number] * gaps[2 * number] + gaps[2 * number + 1] * gaps[2 * number + 1]) }
    return (sum / max(whole, 1e-9)).squareRoot()
}

/// The roll, scale and place that best lay the head's points on the photograph's at a turn and pitch.
func laid(_ found: [Match], _ shape: [Double], turn: Double, pitch: Double) -> Camera {
    var camera = Camera(turn: turn, pitch: pitch)
    let model = found.map { match -> (Double, Double) in let p = camera.turned(place(shape, match.vertex)); return (p[0], p[1]) }
    let seen = found.map { ($0.x, -$0.y) }
    let whole = found.reduce(0) { $0 + $1.weight }
    func mean(_ points: [(Double, Double)]) -> (Double, Double) {
        var sum = (0.0, 0.0)
        for (point, match) in zip(points, found) { sum.0 += match.weight * point.0; sum.1 += match.weight * point.1 }
        return (sum.0 / whole, sum.1 / whole)
    }
    let a = mean(model), b = mean(seen)
    var dot = 0.0, cross = 0.0, size = 0.0
    for ((m, s), match) in zip(zip(model, seen), found) {
        let u = (m.0 - a.0, m.1 - a.1), v = (s.0 - b.0, s.1 - b.1)
        dot += match.weight * (u.0 * v.0 + u.1 * v.1)
        cross += match.weight * (u.0 * v.1 - u.1 * v.0)
        size += match.weight * (u.0 * u.0 + u.1 * u.1)
    }
    let angle = atan2(cross, dot)
    camera.roll = angle * 180 / .pi
    camera.scale = max((dot * dot + cross * cross).squareRoot() / max(size, 1e-9), 1e-6)
    camera.x = b.0 - camera.scale * (a.0 * cos(angle) - a.1 * sin(angle))
    camera.y = -(b.1 - camera.scale * (a.0 * sin(angle) + a.1 * cos(angle)))
    return camera
}

/// A camera bettered by least squares with the head held.
func bettered(_ start: Camera, _ found: [Match], _ shape: [Double]) -> Camera {
    var camera = start
    var damping = 1e-3
    var cost = weighed(gaps(camera, found, shape), found).sum
    for _ in 0..<25 {
        let base = gaps(camera, found, shape)
        let weights = weighed(base, found).weights
        var columns: [[Double]] = []
        let steps = [0.5, 0.5, 0.5, 0.005, 0.5, 0.5]
        for k in 0..<6 {
            var moved = camera
            var numbers = moved.numbers
            numbers[k] += steps[k]
            moved.numbers = numbers
            let now = gaps(moved, found, shape)
            columns.append(zip(now, base).map { ($0 - $1) / steps[k] })
        }
        var normal = [[Double]](repeating: [Double](repeating: 0, count: 6), count: 6), right = [Double](repeating: 0, count: 6)
        for row in base.indices {
            let w = weights[row / 2]
            for a in 0..<6 {
                right[a] -= w * columns[a][row] * base[row]
                for b in 0..<6 { normal[a][b] += w * columns[a][row] * columns[b][row] }
            }
        }
        for a in 0..<6 { normal[a][a] *= 1 + damping }
        let step = solved(normal, right)
        var tried = camera
        tried.numbers = zip(camera.numbers, step).map(+)
        let next = weighed(gaps(tried, found, shape), found).sum
        if next < cost {
            let gain = cost - next
            (camera, cost, damping) = (tried, next, damping / 3)
            if gain < 1e-7 { break }
        } else {
            damping *= 5
            if damping > 1e6 { break }
        }
    }
    return camera
}

func fit(_ all: [Photo], table: Table, plain: [Int: P], data: String, out: String, posesOut: String, noseOnly: Bool) {
    var head = Head(plain: plain, data: data, folders: noseOnly ? ["nose"] : ["head", "forehead", "eyebrows", "eyes", "cheek", "chin", "mouth", "nose"])
    var macro = [0.0, 0, 0, 0], amounts = [Double](repeating: 0, count: head.sliders.count)
    var shape = head.shape(macro: macro, amounts: amounts)
    print("\(all.count) photographs, \(head.sliders.count) sliders and 4 macro amounts")

    // Each photograph's camera, first by trying every turn and pitch of the table.
    var cameras: [Camera] = []
    var found: [[Match]] = []
    for photo in all {
        var best: (camera: Camera, matches: [Match], cost: Double)?
        for turn in stride(from: -60.0, through: 60, by: 15) {
            for pitch in [-20.0, 0, 20] {
                let these = matches(photo, table: table, head: head, turn: turn, pitch: pitch)
                guard these.count >= 20 else { continue }
                let camera = laid(these, shape, turn: turn, pitch: pitch)
                let cost = rms(gaps(camera, these, shape), these)
                if best == nil || cost < best!.cost { best = (camera, these, cost) }
            }
        }
        cameras.append(best?.camera ?? Camera())
        found.append(best?.matches ?? [])
    }
    var used = found.map { !$0.isEmpty }

    for round in 0..<10 {
        // Cameras, the head held. The matches are taken again at each camera's own turn.
        var costs: [Double] = []
        for number in all.indices where used[number] {
            for _ in 0..<2 {
                found[number] = matches(all[number], table: table, head: head, turn: cameras[number].turn, pitch: cameras[number].pitch)
                guard found[number].count >= 20 else { used[number] = false; break }
                cameras[number] = bettered(cameras[number], found[number], shape)
            }
            if used[number] { costs.append(rms(gaps(cameras[number], found[number], shape), found[number])) }
        }
        // A photograph that stands far from the rest is not this head, or Vision misread it.
        if round == 1 || round == 4 {
            let sorted = costs.sorted()
            let limit = max(2 * sorted[sorted.count / 2], 3.0)
            for number in all.indices where used[number] {
                let cost = rms(gaps(cameras[number], found[number], shape), found[number])
                if cost > limit || abs(cameras[number].turn) > 66 || abs(cameras[number].pitch) > 32 { used[number] = false }
            }
        }
        let live = all.indices.filter { used[$0] }
        let mean = live.map { rms(gaps(cameras[$0], found[$0], shape), found[$0]) }.reduce(0, +) / Double(max(live.count, 1))
        print(String(format: "round %d  %d photographs  mean gap %.2f px", round, live.count, mean))
        guard round < 9 else { break }

        // The head, the cameras held: every point is a sum of pulls, so its gaps are straight in the amounts.
        let count = 4 + amounts.count
        var columns: [[Double]] = []
        for k in 0..<4 {
            var moved = macro
            moved[k] += 0.05
            let now = head.shape(macro: moved, amounts: amounts)
            columns.append(zip(now, shape).map { ($0 - $1) / 0.05 })
        }
        for k in amounts.indices { columns.append(head.pull(slider: k, amount: amounts[k] == 0 ? 1 : amounts[k])) }
        var normal = [[Double]](repeating: [Double](repeating: 0, count: count), count: count), right = [Double](repeating: 0, count: count)
        for number in live {
            let camera = cameras[number]
            let base = gaps(camera, found[number], shape)
            let weights = weighed(base, found[number]).weights
            for (at, match) in found[number].enumerated() {
                // How each amount moves this point on the picture, px of the head.
                var across = [Double](repeating: 0, count: count), down = [Double](repeating: 0, count: count)
                for k in 0..<count {
                    let pull = camera.turned(place(columns[k], match.vertex))
                    across[k] = pull[0]
                    down[k] = -pull[1]
                }
                let w = weights[at] / (1.5 * 1.5)
                for a in 0..<count where across[a] != 0 || down[a] != 0 {
                    right[a] -= w * (across[a] * base[2 * at] + down[a] * base[2 * at + 1])
                    for b in 0..<count { normal[a][b] += w * (across[a] * across[b] + down[a] * down[b]) }
                }
            }
        }
        // Each slider held toward 0 with a spread of 0.5; the macro amounts nearly free.
        let now = macro + amounts
        for k in 0..<count {
            let hold = k < 4 ? 1 / 9.0 : 1 / 0.25
            normal[k][k] += hold
            right[k] -= hold * now[k]
        }
        let step = solved(normal, right)
        for k in 0..<4 { macro[k] = max(0, min(1, macro[k] + step[k])) }
        if macro[2] + macro[3] > 1 { let sum = macro[2] + macro[3]; macro[2] /= sum; macro[3] /= sum }
        for k in amounts.indices { amounts[k] = max(-1, min(1, amounts[k] + step[4 + k])) }
        shape = head.shape(macro: macro, amounts: amounts)
    }

    do { try head.person(macro: macro, amounts: amounts).write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    var text = "path\tturn\tpitch\troll\tscale\tx\ty\tgap\tused\n"
    for (number, photo) in all.enumerated() {
        let camera = cameras[number]
        let gap = found[number].isEmpty ? Double.nan : rms(gaps(camera, found[number], shape), found[number])
        text += photo.path + "\t" + [camera.turn, camera.pitch, camera.roll, camera.scale, camera.x, camera.y, gap].map { String(format: "%.3f", $0) }.joined(separator: "\t") + "\t\(used[number] ? 1 : 0)\n"
    }
    do { try text.write(toFile: posesOut, atomically: true, encoding: .utf8) } catch { fail("cannot write \(posesOut)") }
    print(String(format: "female %.2f  old %.2f  Asian %.2f  African %.2f", macro[0], macro[1], macro[2], macro[3]))
    let large = zip(head.sliders, amounts).sorted { abs($0.1) > abs($1.1) }.prefix(16)
    print("the sliders moved most: " + large.map { String(format: "%@ %+.2f", $0.0.name.split(separator: "/").last! as CVarArg, $0.1) }.joined(separator: ", "))
    let turns = all.indices.filter { used[$0] }.map { cameras[$0].turn }
    print("turns of the photographs used: " + stride(from: -60, through: 60, by: 30).map { low in "\(low)…: \(turns.filter { $0 >= Double(low) - 15 && $0 < Double(low) + 15 }.count)" }.joined(separator: "  "))
    print("wrote \(out) and \(posesOut)")
}

// MARK: profile

/// The amounts a person file holds, read back for this head's sliders and the four macro amounts.
func amounts(of file: String, for head: Head) -> (macro: [Double], amounts: [Double]) {
    guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { fail("cannot read \(file)") }
    var macro = [0.0, 0, 0, 0], amounts = [Double](repeating: 0, count: head.sliders.count)
    for line in text.split(separator: "\n") {
        let words = line.split(separator: " ")
        guard words.count == 2, let weight = Double(words[1]) else { continue }
        let name = String(words[0])
        if let at = head.sliders.firstIndex(where: { $0.name == name }) { amounts[at] = weight; continue }
        if name.hasPrefix("macrodetails/universal-female") { macro[0] += weight }
        if name.hasPrefix("macrodetails/universal-"), name.contains("-old-") { macro[1] += weight }
        if name.hasPrefix("macrodetails/asian-") { macro[2] += weight }
        if name.hasPrefix("macrodetails/african-") { macro[3] += weight }
    }
    return (macro, amounts)
}

/// A photograph's subject as Vision cuts it out, and the front edge of it row by row, as though facing right.
struct Cutout {
    var path: String
    var width: Int, height: Int
    var box: CGRect
    var left: [Double], right: [Double]

    init?(_ path: String) {
        guard let image = picture(path) else { return nil }
        let handler = VNImageRequestHandler(cgImage: image)
        let mask = VNGenerateForegroundInstanceMaskRequest(), faces = VNDetectFaceRectanglesRequest()
        guard (try? handler.perform([mask, faces])) != nil, let found = mask.results?.first,
            let face = (faces.results ?? []).max(by: { $0.boundingBox.height < $1.boundingBox.height }),
            let buffer = try? found.generateScaledMaskForImage(forInstances: found.allInstances, from: handler)
        else { return nil }
        self.path = path
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        width = CVPixelBufferGetWidth(buffer)
        height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        let base = CVPixelBufferGetBaseAddress(buffer)!
        left = [Double](repeating: .nan, count: height)
        right = left
        for y in 0..<height {
            let row = (base + y * rowBytes).assumingMemoryBound(to: Float32.self)
            var first = -1, last = -1
            for x in 0..<width where row[x] > 0.5 { if first < 0 { first = x }; last = x }
            if first >= 0 { left[y] = Double(first); right[y] = Double(last) }
        }
        let b = face.boundingBox
        box = CGRect(x: b.minX * Double(width), y: (1 - b.maxY) * Double(height), width: b.width * Double(width), height: b.height * Double(height))
    }

    /// The front edge at a row, px from the left of a picture turned to face right.
    func front(_ row: Int, facingLeft: Bool) -> Double {
        guard row >= 0, row < height else { return .nan }
        return facingLeft ? Double(width - 1) - left[row] : right[row]
    }
}

/// A place on the head's own front edge seen from the side: a share of the way between two skin points.
struct Sample { var a: Int, b: Int; var t: Double; var u: Double, v: Double; var y: Double }

/// The head's front edge from the side, nodded by an angle: for each px of height, the foremost place on any
/// edge of the skin. `u` runs out the front and `v` up.
func outline(_ shape: [Double], _ edges: [(Int, Int)], angle: Double, low: Double, high: Double) -> [Sample] {
    let c = cos(angle * .pi / 180), s = sin(angle * .pi / 180)
    var best = [Sample?](repeating: nil, count: Int(high - low) + 1)
    for (a, b) in edges {
        let pa = place(shape, a), pb = place(shape, b)
        guard max(pa[1], pb[1]) > low - 40, min(pa[1], pb[1]) < high + 40, max(pa[2], pb[2]) > 0 else { continue }
        for step in 0...4 {
            let t = Double(step) / 4
            let y = pa[1] + (pb[1] - pa[1]) * t, z = pa[2] + (pb[2] - pa[2]) * t
            let u = z * c - y * s, v = z * s + y * c
            let bin = Int((v - low).rounded(.down))
            guard bin >= 0, bin < best.count else { continue }
            if best[bin] == nil || u > best[bin]!.u { best[bin] = Sample(a: a, b: b, t: t, u: u, v: v, y: y) }
        }
    }
    return best.compactMap { $0 }
}

/// A side view's camera: the nod, the scale and the place, and which way the face looks.
struct Side { var angle = 0.0, scale = 1.0, x = 0.0, y = 0.0; var facingLeft = false }

func sideGaps(_ side: Side, _ cutout: Cutout, _ samples: [Sample]) -> [Double] {
    samples.map { sample in
        let front = cutout.front(Int((side.y - side.scale * sample.v).rounded()), facingLeft: side.facingLeft)
        return front.isNaN ? .nan : (side.x + side.scale * sample.u - front) / side.scale
    }
}
func sideCost(_ gaps: [Double]) -> Double {
    var sum = 0.0, count = 0.0
    for gap in gaps where !gap.isNaN { sum += min(gap * gap, 36); count += 1 }
    return count < 40 ? .infinity : sum / count
}

/// A side camera for a cutout: tried from several starts and bettered by search, the head held.
func sided(_ cutout: Cutout, _ shape: [Double], _ edges: [(Int, Int)], low: Double, high: Double, from start: Side?) -> (side: Side, cost: Double) {
    var best: (side: Side, cost: Double) = (Side(), .infinity)
    func cost(_ side: Side) -> Double { sideCost(sideGaps(side, cutout, outline(shape, edges, angle: side.angle, low: low, high: high))) }
    func settle(_ start: Side) -> (Side, Double) {
        var side = start
        // The place across is whatever puts the middle gap at 0.
        func centered(_ s: Side) -> Side {
            let gaps = sideGaps(s, cutout, outline(shape, edges, angle: s.angle, low: low, high: high)).filter { !$0.isNaN }.sorted()
            guard !gaps.isEmpty else { return s }
            var out = s
            out.x -= gaps[gaps.count / 2] * s.scale
            return out
        }
        side = centered(side)
        var now = cost(side)
        var steps = [4.0, 0.06, 6.0]
        for _ in 0..<40 {
            var moved = false
            for k in 0..<3 {
                for sign in [-1.0, 1.0] {
                    var tried = side
                    if k == 0 { tried.angle += sign * steps[0] }
                    if k == 1 { tried.scale *= exp(sign * steps[1]) }
                    if k == 2 { tried.y += sign * steps[2] * side.scale }
                    tried = centered(tried)
                    let next = cost(tried)
                    if next < now { (side, now, moved) = (tried, next, true) }
                }
            }
            if !moved { steps = steps.map { $0 / 2 }; if steps[0] < 0.1 { break } }
        }
        return (side, now)
    }
    if let start {
        let (side, now) = settle(start)
        return (side, now)
    }
    let scale = Double(cutout.box.height) / 95
    for facingLeft in [false, true] {
        for angle in [-15.0, 0, 15] {
            for lift in [-20.0, 0, 20] {
                // The face box's middle stands near the bridge of the nose.
                let start = Side(angle: angle, scale: scale, x: 0, y: Double(cutout.box.midY) + scale * (30 + lift), facingLeft: facingLeft)
                let (side, now) = settle(start)
                if now < best.cost { best = (side, now) }
            }
        }
    }
    return best
}

func profile(_ folders: [String], start: String, plainFile: String, data: String, out: String, sheet: String?) {
    let plain = skin(plainFile)
    var head = Head(plain: plain, data: data, folders: ["head", "forehead", "eyebrows", "eyes", "cheek", "chin", "mouth", "nose"])
    var (macro, amounts) = amounts(of: start, for: head)
    let began = amounts
    var shape = head.shape(macro: macro, amounts: amounts)
    var edges: Set<[Int]> = []
    for line in (try? String(contentsOfFile: plainFile, encoding: .utf8))?.split(separator: "\n") ?? [] where line.hasPrefix("f ") {
        let face = line.split(separator: " ").dropFirst().compactMap { Int($0) }.compactMap { head.at[$0] }
        for k in face.indices { edges.insert([face[k], face[(k + 1) % face.count]].sorted()) }
    }
    let pairs = edges.map { ($0[0], $0[1]) }
    // The stretch a camera is found on runs from the forehead to the chin; the nose's own, brow to lip.
    func heights() -> (low: Double, high: Double, noseLow: Double, noseHigh: Double) {
        let brow = place(shape, head.at[227]!)[1], lip = place(shape, head.at[455]!)[1]
        return (lip - 40, brow + 28, lip - 3, brow + 4)
    }
    var cutouts: [Cutout] = []
    for folder in folders {
        for name in ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).sorted()
        where name != "contact.png" && ["jpg", "jpeg", "png", "webp"].contains((name as NSString).pathExtension.lowercased()) {
            if let cutout = Cutout(folder + "/" + name), cutout.box.height >= 120 { cutouts.append(cutout) }
        }
    }
    print("\(cutouts.count) pictures with a subject and a face")
    var sides: [Side] = [], costs: [Double] = []
    for cutout in cutouts {
        let h = heights()
        let found = sided(cutout, shape, pairs, low: h.low, high: h.high, from: nil)
        sides.append(found.side)
        costs.append(found.cost)
    }
    // A side view is one whose front edge the head's can be laid along.
    var used = costs.map { $0.squareRoot() < 3.2 }
    print("side views: \(used.filter { $0 }.count); the rest stand off by " + zip(cutouts, costs).filter { $0.1.squareRoot() >= 3.2 }.map { String(format: "%.1f", $0.1.squareRoot()) }.joined(separator: " "))
    let free = head.sliders.indices.filter { head.sliders[$0].name.hasPrefix("nose/") }
    for round in 0..<8 {
        let h = heights()
        var normal = [[Double]](repeating: [Double](repeating: 0, count: free.count), count: free.count), right = [Double](repeating: 0, count: free.count)
        var sum = 0.0, count = 0.0
        let pulls = free.map { head.pull(slider: $0, amount: amounts[$0] == 0 ? 1 : amounts[$0]) }
        for number in cutouts.indices where used[number] {
            let side = sides[number]
            let samples = outline(shape, pairs, angle: side.angle, low: h.low, high: h.high)
            let gaps = sideGaps(side, cutouts[number], samples)
            let c = cos(side.angle * .pi / 180), s = sin(side.angle * .pi / 180)
            for k in samples.indices where k > 0 && k + 1 < samples.count && !gaps[k].isNaN {
                let sample = samples[k]
                guard sample.y >= h.noseLow, sample.y <= h.noseHigh else { continue }
                // The edge's own way out at this place, so a gap is counted square to the edge.
                let du = samples[k + 1].u - samples[k - 1].u, dv = samples[k + 1].v - samples[k - 1].v
                let length = (du * du + dv * dv).squareRoot()
                guard length > 0 else { continue }
                let nu = dv / length, nv = -du / length
                let gap = gaps[k] * nu
                let weight = abs(gap) > 2.5 ? 2.5 / abs(gap) : 1
                sum += gap * gap
                count += 1
                var row = [Double](repeating: 0, count: free.count)
                for (j, pull) in pulls.enumerated() {
                    let y = pull[sample.a * 3 + 1] * (1 - sample.t) + pull[sample.b * 3 + 1] * sample.t
                    let z = pull[sample.a * 3 + 2] * (1 - sample.t) + pull[sample.b * 3 + 2] * sample.t
                    row[j] = nu * (z * c - y * s) + nv * (z * s + y * c)
                }
                for a in free.indices where row[a] != 0 {
                    right[a] -= weight * row[a] * gap
                    for b in free.indices { normal[a][b] += weight * row[a] * row[b] }
                }
            }
        }
        print(String(format: "round %d  nose stretch stands off %.2f px over %d places", round, (sum / max(count, 1)).squareRoot(), Int(count)))
        guard round < 7 else { break }
        // Each amount held toward where the photographs' face points left it.
        for (a, slider) in free.enumerated() {
            normal[a][a] += 4
            right[a] -= 4 * (amounts[slider] - began[slider])
        }
        let step = solved(normal, right)
        for (a, slider) in free.enumerated() { amounts[slider] = max(-1, min(1, amounts[slider] + 0.7 * step[a])) }
        shape = head.shape(macro: macro, amounts: amounts)
        let again = heights()
        for number in cutouts.indices where used[number] {
            let found = sided(cutouts[number], shape, pairs, low: again.low, high: again.high, from: sides[number])
            sides[number] = found.side
            if found.cost.squareRoot() > 4 { used[number] = false }
        }
    }
    macro = macro.map { max(0, min(1, $0)) }
    do { try head.person(macro: macro, amounts: amounts).write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print("nose sliders, from → to: " + free.filter { abs(amounts[$0] - began[$0]) > 0.08 }.map { String(format: "%@ %+.2f→%+.2f", String(head.sliders[$0].name.dropFirst(5)), began[$0], amounts[$0]) }.joined(separator: ", "))
    print("wrote \(out)")

    guard let sheet else { return }
    let live = cutouts.indices.filter { used[$0] }.prefix(8)
    guard !live.isEmpty else { return }
    let cell = 420, h = heights()
    let context = CGContext(
        data: nil, width: cell * live.count, height: cell, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for (column, number) in live.enumerated() {
        let cutout = cutouts[number], side = sides[number]
        guard let image = picture(cutout.path) else { continue }
        let samples = outline(shape, pairs, angle: side.angle, low: h.low, high: h.high)
        func across(_ x: Double) -> Double { side.facingLeft ? Double(cutout.width - 1) - x : x }
        let tip = samples.max { $0.u < $1.u }!
        let span = 130 * side.scale, zoom = Double(cell) / span
        let left = across(side.x + side.scale * tip.u) - span / 2, top = side.y - side.scale * tip.v - span / 2
        func spot(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: Double(column * cell) + (x - left) * zoom, y: Double(cell) - (y - top) * zoom) }
        context.saveGState()
        context.clip(to: CGRect(x: column * cell, y: 0, width: cell, height: cell))
        context.draw(image, in: CGRect(x: Double(column * cell) - left * zoom, y: Double(cell) - (Double(cutout.height) - top) * zoom, width: Double(cutout.width) * zoom, height: Double(cutout.height) * zoom))
        context.setFillColor(CGColor(red: 0, green: 0.9, blue: 1, alpha: 0.9))
        for row in stride(from: max(0, Int(top)), to: min(cutout.height, Int(top + span)), by: 2) {
            let front = side.facingLeft ? cutout.left[row] : cutout.right[row]
            guard !front.isNaN else { continue }
            let p = spot(front, Double(row))
            context.fill(CGRect(x: p.x - 1, y: p.y - 1, width: 2, height: 2))
        }
        context.setStrokeColor(CGColor(red: 1, green: 0.9, blue: 0.1, alpha: 1))
        context.setLineWidth(1.5)
        for (k, sample) in samples.enumerated() {
            let p = spot(across(side.x + side.scale * sample.u), side.y - side.scale * sample.v)
            if k == 0 { context.move(to: p) } else { context.addLine(to: p) }
        }
        context.strokePath()
        context.restoreGState()
    }
    guard let image = context.makeImage() else { fail("cannot draw the sheet") }
    write(image, to: sheet)
    print("wrote \(sheet)")
}

// MARK: mesh

/// A dense mesh's points in a grid of cells, for the nearest one to a place.
struct Cloud {
    var points: [SIMD3<Double>]
    var cell: Double
    var cells: [SIMD3<Int32>: [Int32]] = [:]

    init(_ points: [SIMD3<Double>], cell: Double) {
        self.points = points
        self.cell = cell
        for (number, point) in points.enumerated() { cells[key(point), default: []].append(Int32(number)) }
    }
    func key(_ p: SIMD3<Double>) -> SIMD3<Int32> { SIMD3(Int32((p.x / cell).rounded(.down)), Int32((p.y / cell).rounded(.down)), Int32((p.z / cell).rounded(.down))) }

    func nearest(_ p: SIMD3<Double>, within reach: Double) -> SIMD3<Double>? {
        let home = key(p)
        var best = reach * reach, found: SIMD3<Double>?
        let rings = Int32((reach / cell).rounded(.up))
        for ring in 0...rings {
            if found != nil, Double(ring - 1) * cell > best.squareRoot() { break }
            for dx in -ring...ring {
                for dy in -ring...ring {
                    for dz in -ring...ring where max(abs(dx), abs(dy), abs(dz)) == ring {
                        for number in cells[home &+ SIMD3(dx, dy, dz)] ?? [] {
                            let d = simd_length_squared(points[Int(number)] - p)
                            if d < best { best = d; found = points[Int(number)] }
                        }
                    }
                }
            }
        }
        return found
    }
}

/// A turn, a scale and a move: a place of the head's to a place of the mesh's.
struct Laying {
    var turn = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1), scale = 1.0, move = SIMD3<Double>(0, 0, 0)
    func out(_ p: SIMD3<Double>) -> SIMD3<Double> { scale * turn.act(p) + move }
    func back(_ q: SIMD3<Double>) -> SIMD3<Double> { turn.inverse.act(q - move) / scale }
}

/// The laying that best carries points onto others, each pair weighed: Horn's answer by quaternion.
func laying(_ from: [SIMD3<Double>], _ to: [SIMD3<Double>], _ weights: [Double]) -> Laying {
    let whole = weights.reduce(0, +)
    var a = SIMD3<Double>(0, 0, 0), b = a
    for k in from.indices { a += weights[k] * from[k]; b += weights[k] * to[k] }
    a /= whole
    b /= whole
    var s = simd_double3x3(0), sizeA = 0.0, sizeB = 0.0
    for k in from.indices {
        let u = from[k] - a, v = to[k] - b
        s += weights[k] * simd_double3x3(columns: (u * v.x, u * v.y, u * v.z))
        sizeA += weights[k] * simd_length_squared(u)
        sizeB += weights[k] * simd_length_squared(v)
    }
    // s[c][r] holds sum of u[r] * v[c].
    let xx = s[0][0], xy = s[1][0], xz = s[2][0], yx = s[0][1], yy = s[1][1], yz = s[2][1], zx = s[0][2], zy = s[1][2], zz = s[2][2]
    let n = simd_double4x4(rows: [
        SIMD4(xx + yy + zz, yz - zy, zx - xz, xy - yx), SIMD4(yz - zy, xx - yy - zz, xy + yx, zx + xz),
        SIMD4(zx - xz, xy + yx, -xx + yy - zz, yz + zy), SIMD4(xy - yx, zx + xz, yz + zy, -xx - yy + zz),
    ])
    let shift = abs(xx) + abs(yy) + abs(zz) + abs(xy) + abs(xz) + abs(yx) + abs(yz) + abs(zx) + abs(zy) + 1e-12
    let lifted = n + simd_double4x4(diagonal: SIMD4(repeating: 2 * shift))
    var q = SIMD4<Double>(1, 0.01, 0.02, 0.03)
    for _ in 0..<400 { q = simd_normalize(lifted * q) }
    var out = Laying()
    out.turn = simd_quatd(ix: q.y, iy: q.z, iz: q.w, r: q.x)
    out.scale = (sizeB / max(sizeA, 1e-18)).squareRoot()
    out.move = b - out.scale * out.turn.act(a)
    return out
}

/// A run of numbers from a seed, the same every time: SplitMix64.
struct Seeded {
    var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 &+ 0x1234_5678 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func normal() -> Double { (-2 * log(max(unit(), 1e-12))).squareRoot() * cos(2 * .pi * unit()) }
    mutating func way() -> SIMD3<Double> { simd_normalize(SIMD3(normal(), normal(), normal() + 1e-9)) }
}

/// A point of the skin pinned to a place of a mesh.
typealias Anchor = (v: Int, to: SIMD3<Double>, weight: Double)

/// One head fitted to several meshes of one person at once, each mesh laid by its own turn, scale and move.
/// The meshes are read and laid once; a fit is then run on any of them, from any start, as often as asked.
final class MeshFit {
    var head: Head
    let plainFile: String
    let shapeSliders: Int
    let table: Table?
    var faces: [[Int]] = []
    var beside: [[Int]] = []
    var face: [Int] = [], nose: Set<Int> = [], few: [Int] = []
    var middle = SIMD3<Double>(0, 0, 0), brow = SIMD3<Double>(0, 0, 0), lip = SIMD3<Double>(0, 0, 0), tip = SIMD3<Double>(0, 0, 0)
    var turns: [simd_quatd] = []
    /// The meshes, where the plain man lies in each, and the face's marks on each.
    var names: [String] = [], clouds: [Cloud] = [], found: [Laying] = [], spans: [Double] = [], marked: [[Anchor]] = []
    /// The meshes a fit reads, and the fit's state.
    var use: [Int] = []
    var macro = [0.0, 0, 0, 0], amounts: [Double] = [], shape: [Double] = [], lays: [Laying] = []
    var quiet = false
    /// What the face's marks count for beside the face's own points, in the laying and in the fit: 0.35 is a
    /// quarter of the whole, 0 reads the marks and gives them no weight.
    var markShare = 0.35
    /// The most rounds a laying is given to settle. Twelve, the first number, stops far short: Carl's own head
    /// on a cloud of his own skin lay 3 mm off after 12 rounds and 0.25 mm off after 300.
    var layRounds = 300
    /// The rounds a laying is given after each trial step of the sliders. A step moves and sizes the head whole as well
    /// as shaping it, and a laying that has not caught up with that reads a good step as a worse fit.
    var stepRounds = 4
    /// The atlas's places and the eyes' corners, by position, for the nose's measures.
    var places: [String: Int] = [:], dorsum: [Int] = [], corners: [Int] = [], plainEyes = 0.0
    /// The skin points Vision's eye points sit on, by the table, an eye a list; how far apart their two middles
    /// stand on the plain man; and on each mesh how far apart Vision's own eye points stand, in the mesh's units.
    var eyePoints: [[Int]] = [], plainSeen = 0.0, seen: [Double?] = [], lastSeen: Double?

    init(plainFile: String, data: String, expressions: Bool, table: Table?) {
        self.plainFile = plainFile
        self.table = table
        let plain = skin(plainFile)
        head = Head(plain: plain, data: data, folders: ["head", "forehead", "eyebrows", "eyes", "cheek", "chin", "mouth", "nose"])
        shapeSliders = head.sliders.count
        if expressions {
            // A face in a photograph is seldom at rest: MakeHuman's expression units take up a smile or a raised
            // brow, so it is not read as bone. They are fitted and not written to the person.
            let folder = "expression/units/caucasian"
            for name in ((try? FileManager.default.contentsOfDirectory(atPath: data + "/targets/" + folder)) ?? []).sorted() where name.hasSuffix(".target") {
                head.sliders.append(("expression:" + name.dropLast(7), [], [folder + "/" + name.dropLast(7)]))
            }
        }
        amounts = [Double](repeating: 0, count: head.sliders.count)
        shape = head.shape(macro: macro, amounts: amounts)
        let text = (try? String(contentsOfFile: plainFile, encoding: .utf8)) ?? ""
        for line in text.split(separator: "\n") where line.hasPrefix("f ") {
            faces.append(line.split(separator: " ").dropFirst().compactMap { Int($0) }.compactMap { head.at[$0] })
        }
        beside = [[Int]](repeating: [], count: head.order.count)
        for f in faces { for k in f.indices { beside[f[k]].append(f[(k + 1) % f.count]); beside[f[(k + 1) % f.count]].append(f[k]) } }
        // The face: the skin in front, from under the chin to over the brows. The ears, the crown and the neck are
        // what a picture shows least, and the mesh is least to be believed there.
        brow = at(head.at[227]!)
        lip = at(head.at[455]!)
        tip = at(head.at[297]!)
        face = head.order.indices.filter { v in let p = at(v); return p.z > tip.z - 62 && p.y > lip.y - 42 && p.y < brow.y + 34 }
        nose = Set(face.filter { simd_length(at($0) - tip) < 30 })
        few = stride(from: 0, to: face.count, by: 6).map { face[$0] }
        for v in face { middle += at(v) }
        middle /= Double(face.count)
        let axes: [SIMD3<Double>] = [SIMD3(1, 0, 0), SIMD3(-1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, -1, 0), SIMD3(0, 0, 1), SIMD3(0, 0, -1)]
        for x in axes { for y in axes where simd_dot(x, y) == 0 { turns.append(simd_quatd(simd_double3x3(columns: (x, y, simd_cross(x, y))))) } }
        // The eyes' corners: the skin points nearest and farthest from the midline about each eye's ball.
        for line in text.split(separator: "\n") where line.hasPrefix("s ") {
            let n = line.split(separator: " ").dropFirst().compactMap { Double($0) }
            guard n.count >= 4 else { continue }
            let center = SIMD3(n[0], n[1], n[2])
            let near = head.order.indices.filter { simd_length(at($0) - center) < 1.25 * n[3] }
            if let inner = near.min(by: { abs(at($0).x) < abs(at($1).x) }), let outer = near.max(by: { abs(at($0).x) < abs(at($1).x) }) { corners += [inner, outer] }
        }
        if corners.count == 4 { plainEyes = eyeSpan(shape) }
        if let table {
            for region in ["left-eye", "right-eye"] {
                eyePoints.append((0..<32).compactMap { table.at("\(region)#\($0)", turn: 0, pitch: 0).flatMap { head.at[$0.vertex] } })
            }
            if eyePoints.allSatisfy({ $0.count >= 4 }) { plainSeen = eyesByTable(shape) } else { eyePoints = [] }
        }
    }

    func at(_ v: Int) -> SIMD3<Double> { SIMD3(shape[v * 3], shape[v * 3 + 1], shape[v * 3 + 2]) }
    static func point(_ shape: [Double], _ v: Int) -> SIMD3<Double> { SIMD3(shape[v * 3], shape[v * 3 + 1], shape[v * 3 + 2]) }

    func normals() -> [SIMD3<Double>] {
        var sums = [SIMD3<Double>](repeating: SIMD3(0, 0, 0), count: head.order.count)
        for face in faces where face.count >= 3 {
            for k in 1..<(face.count - 1) {
                let n = simd_cross(at(face[k]) - at(face[0]), at(face[k + 1]) - at(face[0]))
                for v in [face[0], face[k], face[k + 1]] { sums[v] += n }
            }
        }
        return sums.map { simd_length($0) > 0 ? simd_normalize($0) : SIMD3(0, 0, 1) }
    }

    // MARK: the nose's measures

    /// The atlas's named places and the line of the nose's back.
    func read(atlas file: String) {
        for line in ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(separator: "\n").map({ $0.split(separator: " ") }) {
            if line.first == "place", line.count >= 3, let index = Int(line[2]), let v = head.at[index] { places[String(line[1])] = v }
            if line.first == "line", line.count >= 3, line[1] == "dorsum" { dorsum = line.dropFirst(2).compactMap { Int($0) }.compactMap { head.at[$0] } }
        }
        let sided = ["wing", "wing-foot", "bridge-top", "bridge-mid", "tip-side", "nostril-front", "nostril-back", "nostril-inner", "nostril-outer"]
        for name in ["root", "glabella", "supratip", "tip", "base", "lip", "columella"] + sided.flatMap({ [$0 + "-r", $0 + "-l"] }) where places[name] == nil {
            fail("\(file) lacks the place \(name)")
        }
        guard !dorsum.isEmpty, corners.count == 4 else { fail("\(file) lacks the dorsum, or \(plainFile) two eyes") }
    }

    func eyeSpan(_ shape: [Double]) -> Double {
        let p = corners.map { MeshFit.point(shape, $0) }
        return simd_length((p[0] + p[1]) / 2 - (p[2] + p[3]) / 2)
    }
    /// The mm of a px of this head once its eyes are set as far apart as the plain man's.
    func mmPerPx(_ shape: [Double]) -> Double { plainEyes / eyeSpan(shape) * 100 / pxPerUnit }

    /// How far apart the middles of the two eyes stand on a head, each middle the mean of the skin points the
    /// table says Vision's eye points sit on.
    func eyesByTable(_ shape: [Double]) -> Double {
        let middles = eyePoints.map { own in own.reduce(SIMD3<Double>(0, 0, 0)) { $0 + MeshFit.point(shape, $1) } / Double(own.count) }
        return simd_length(middles[0] - middles[1])
    }
    /// How far apart Vision's own eye points stand on the meshes, in the px of the head as it is now laid in
    /// them: a ruler the fit and the wrap do not touch. Nil where Vision read no face on any of them.
    func eyesSeen(_ use: [Int]) -> Double? {
        let spans = use.compactMap { m in seen[m].map { $0 / lays[m].scale } }
        return spans.isEmpty ? nil : spans.reduce(0, +) / Double(spans.count)
    }

    /// The atlas's twenty measures, named as `atlas measure` and the nose's yardstick name them.
    static let measureNames = [
        "length, root to base", "back, root to tip", "protrusion, base to tip", "depth, wing feet to the foremost point", "width, wing to wing",
        "width at the wing feet", "width of the bridge, top", "width of the bridge, middle", "width of the tip", "hump",
        "angle at the root, brow to tip", "angle at the tip, root to base", "angle at the base, columella to lip", "slope of the back from upright",
        "tip above level, from the base", "nostril length", "nostril width", "nostril axis from the midline, from below",
        "columella's share of base to tip", "width over length",
    ]
    static let shortNames = [
        "length", "back", "protrusion", "depth", "width", "foot width", "bridge top", "bridge mid", "tip width", "hump", "root angle", "tip angle",
        "base angle", "slope", "tip level", "nostril len", "nostril wid", "nostril axis", "columella", "width/length",
    ]
    static let measureUnits = ["mm", "mm", "mm", "mm", "mm", "mm", "mm", "mm", "mm", "mm", "deg", "deg", "deg", "deg", "deg", "mm", "mm", "deg", "", ""]
    /// The twenty measures as `atlas measure --by-eyes` reads them: `mm` is the mm of a px, and where none is
    /// given the head's own eyes' corners size it.
    func measures(_ shape: [Double], mm given: Double? = nil) -> [Double] {
        func p(_ name: String) -> SIMD3<Double> { MeshFit.point(shape, places[name]!) }
        func span(_ a: String, _ b: String) -> Double { simd_length(p(a) - p(b)) }
        func sides(_ measure: (String) -> Double) -> Double { (measure("-r") + measure("-l")) / 2 }
        func angle(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> Double {
            acos(max(-1, min(1, simd_dot(simd_normalize(a - b), simd_normalize(c - b))))) * 180 / .pi
        }
        let mm = given ?? mmPerPx(shape), degrees = 180 / Double.pi
        let root = p("root"), tip = p("tip"), base = p("base"), supratip = p("supratip")
        let feet = (p("wing-foot-r").z + p("wing-foot-l").z) / 2
        let back = dorsum.map { MeshFit.point(shape, $0) }
        let foremost = back.map(\.z).max()!
        // The hump: how far the back stands in front of the line from the root to the supratip, at most.
        let chord = supratip - root
        var forward = simd_normalize(SIMD3<Double>(0, chord.z, -chord.y))
        if forward.z < 0 { forward = -forward }
        let stands = back.filter { $0.y < root.y && $0.y > supratip.y }.map { simd_dot($0 - root, forward) }
        let hump = (stands.max() ?? 0) > -(stands.min() ?? 0) ? (stands.max() ?? 0) : (stands.min() ?? 0)
        return [
            span("root", "base") * mm, span("root", "tip") * mm, span("base", "tip") * mm, (foremost - feet) * mm, span("wing-r", "wing-l") * mm,
            span("wing-foot-r", "wing-foot-l") * mm, span("bridge-top-r", "bridge-top-l") * mm, span("bridge-mid-r", "bridge-mid-l") * mm,
            span("tip-side-r", "tip-side-l") * mm, hump * mm,
            angle(p("glabella"), root, tip), angle(root, tip, base), angle(p("columella"), base, p("lip")),
            atan2(tip.z - root.z, root.y - tip.y) * degrees, atan2(tip.y - base.y, tip.z - base.z) * degrees,
            sides { span("nostril-front" + $0, "nostril-back" + $0) } * mm, sides { span("nostril-inner" + $0, "nostril-outer" + $0) } * mm,
            sides { let run = p("nostril-front" + $0) - p("nostril-back" + $0); return atan2(abs(run.x), run.z) * degrees },
            span("base", "columella") / span("base", "tip"), span("wing-r", "wing-l") / span("root", "base"),
        ]
    }

    /// The head the sliders say, with no expression on it.
    func rested() -> [Double] {
        var bare = amounts
        for k in bare.indices where k >= shapeSliders { bare[k] = 0 }
        return head.shape(macro: macro, amounts: bare)
    }

    // MARK: laying

    func settle(_ start: Laying, _ cloud: Cloud, _ points: [Int], reach: Double, rounds: Int, anchors: [Anchor] = []) -> (Laying, Double) {
        var lay = start, cost = Double.infinity, still = 0
        for _ in 0..<rounds {
            var from: [SIMD3<Double>] = [], to: [SIMD3<Double>] = [], gaps: [Double] = []
            for v in points {
                let p = at(v)
                guard let q = cloud.nearest(lay.out(p), within: reach) else { continue }
                from.append(p)
                to.append(q)
                gaps.append(simd_length(lay.back(q) - p))
            }
            guard from.count * 2 > points.count else { return (lay, .infinity) }
            let limit = gaps.sorted()[gaps.count * 8 / 10]
            let now = gaps.filter { $0 <= limit }.reduce(0, +) / Double(gaps.count * 8 / 10) + 30 * Double(points.count - from.count) / Double(points.count)
            // Settled: three rounds running that change the distance by less than a ten-thousandth of a px.
            still = abs(now - cost) < 1e-4 ? still + 1 : 0
            cost = now
            if still >= 3 { break }
            var weights = gaps.map { $0 <= limit ? 1.0 : 0 }
            // The face's own marks, where the mesh shows them, count for a quarter of the whole.
            let share = anchors.isEmpty ? 0 : markShare * Double(from.count) / anchors.reduce(0) { $0 + $1.weight }
            for anchor in anchors { from.append(at(anchor.v)); to.append(anchor.to); weights.append(anchor.weight * share) }
            lay = laying(from, to, weights)
        }
        return (lay, cost)
    }

    /// The face's marks on a mesh: the mesh drawn from the front as the head is laid in it, Vision's face points
    /// read on that drawing, and each carried back to the mesh's surface under it. The table says which point
    /// of the skin each of Vision's points sits on when a head is seen from the front.
    func marks(_ cloud: Cloud, _ lay: Laying, save: String?) -> [Anchor] {
        lastSeen = nil
        guard let table else { return [] }
        let side = 720, half = 120.0, per = 3.0, midY = (brow.y + lip.y) / 2
        var depth = [Double](repeating: -.infinity, count: side * side)
        for p in cloud.points {
            let q = lay.back(p)
            guard q.z > tip.z - 140 else { continue }
            let u = Int((q.x + half) * per), v = Int((midY + half - q.y) * per)
            guard u >= 0, v >= 0, u + 1 < side, v + 1 < side else { continue }
            for (du, dv) in [(0, 0), (1, 0), (0, 1), (1, 1)] where q.z > depth[(v + dv) * side + u + du] { depth[(v + dv) * side + u + du] = q.z }
        }
        for _ in 0..<2 {
            var filled = depth
            for v in 1..<(side - 1) {
                for u in 1..<(side - 1) where depth[v * side + u] == -.infinity {
                    for dv in -1...1 { for du in -1...1 { filled[v * side + u] = max(filled[v * side + u], depth[(v + dv) * side + u + du]) } }
                }
            }
            depth = filled
        }
        var gray = [UInt8](repeating: 235, count: side * side)
        let light = simd_normalize(SIMD3<Double>(-0.3, 0.4, 0.85))
        for v in 2..<(side - 2) {
            for u in 2..<(side - 2) where depth[v * side + u] > -.infinity {
                let l = depth[v * side + u - 2], r = depth[v * side + u + 2], t = depth[(v - 2) * side + u], b = depth[(v + 2) * side + u]
                guard l > -.infinity, r > -.infinity, t > -.infinity, b > -.infinity else { gray[v * side + u] = 120; continue }
                let n = simd_normalize(SIMD3<Double>(-(r - l) * per / 4, -(t - b) * per / 4, 1))
                gray[v * side + u] = UInt8(max(0, min(255, 255 * (0.2 + 0.75 * max(0, simd_dot(n, light))))))
            }
        }
        guard let provider = CGDataProvider(data: Data(gray) as CFData),
            let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGBitmapInfo(rawValue: 0), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return [] }
        if let save { write(image, to: save) }
        let request = VNDetectFaceLandmarksRequest()
        request.revision = VNDetectFaceLandmarksRequestRevision3
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil,
            let seen = (request.results ?? []).max(by: { $0.boundingBox.height < $1.boundingBox.height }), let all = seen.landmarks
        else { return [] }
        let regions: [(String, VNFaceLandmarkRegion2D?)] = [
            ("left-eye", all.leftEye), ("right-eye", all.rightEye), ("left-brow", all.leftEyebrow), ("right-brow", all.rightEyebrow),
            ("nose", all.nose), ("nose-crest", all.noseCrest), ("median", all.medianLine), ("outer-lips", all.outerLips),
        ]
        var anchors: [Anchor] = []
        var middles: [SIMD3<Double>] = []
        for eye in [all.leftEye, all.rightEye] {
            var sum = SIMD3<Double>(0, 0, 0), count = 0.0
            for point in eye?.pointsInImage(imageSize: CGSize(width: side, height: side)) ?? [] {
                let u = Int(point.x), v = side - 1 - Int(point.y)
                guard u >= 0, v >= 0, u < side, v < side, depth[v * side + u] > -.infinity else { continue }
                sum += lay.out(SIMD3(Double(point.x) / per - half, midY + half - Double(v) / per, depth[v * side + u]))
                count += 1
            }
            if count >= 4 { middles.append(sum / count) }
        }
        if middles.count == 2 { lastSeen = simd_length(middles[0] - middles[1]) }
        for (region, points) in regions {
            guard let points, let weight = regionWeights[region] else { continue }
            for (index, point) in points.pointsInImage(imageSize: CGSize(width: side, height: side)).enumerated() {
                let u = Int(point.x), v = side - 1 - Int(point.y)
                guard u >= 0, v >= 0, u < side, v < side, depth[v * side + u] > -.infinity,
                    let entry = table.at("\(region)#\(index)", turn: 0, pitch: 0), let vertex = head.at[entry.vertex]
                else { continue }
                let q = SIMD3(Double(point.x) / per - half, midY + half - Double(v) / per, depth[v * side + u])
                anchors.append((vertex, lay.out(q), weight / (1 + entry.scatter * entry.scatter / 4)))
            }
        }
        return anchors
    }

    /// A mesh read, and where the head lies in it: every square turn, three sizes and three depths tried, each
    /// settled on a thinned mesh. The head must be the plain man while meshes are read.
    func load(_ obj: String, marksOut: String?) {
        guard let text = try? String(contentsOfFile: obj, encoding: .utf8) else { fail("cannot read \(obj)") }
        var all: [SIMD3<Double>] = []
        for line in text.split(separator: "\n") where line.hasPrefix("v ") {
            let n = line.split(separator: " ").dropFirst().compactMap { Double($0) }
            if n.count >= 3 { all.append(SIMD3(n[0], n[1], n[2])) }
        }
        guard all.count > 1000 else { fail("\(obj) holds no mesh") }
        var least = all[0], most = all[0]
        for p in all { least = simd_min(least, p); most = simd_max(most, p) }
        let span = simd_reduce_max(most - least), center = (least + most) / 2
        let coarse = Cloud(stride(from: 0, to: all.count, by: 16).map { all[$0] }, cell: span / 40)
        var best: (laying: Laying, cost: Double) = (Laying(), .infinity)
        for turn in turns {
            for size in [0.55, 0.75, 1.0] {
                for depth in [0.0, 0.15, 0.3] {
                    var start = Laying()
                    start.turn = turn
                    start.scale = span * size / 240
                    start.move = center + turn.act(SIMD3(0, 0, depth * span)) - start.scale * turn.act(middle)
                    let (lay, cost) = settle(start, coarse, few, reach: span / 5, rounds: 25)
                    if cost < best.cost { best = (lay, cost) }
                }
            }
        }
        let cloud = Cloud(all, cell: span / 150)
        var lay = settle(best.laying, cloud, face, reach: span / 20, rounds: layRounds)
        // The marks are read twice, the second time on the mesh as the first marks laid it.
        var anchors: [Anchor] = []
        for turn in 0..<2 {
            anchors = marks(cloud, lay.0, save: turn == 1 ? marksOut : nil)
            if anchors.isEmpty { break }
            lay = settle(lay.0, cloud, face, reach: span / 20, rounds: layRounds, anchors: anchors)
        }
        print(String(format: "%@: %d points, %d marks, laid %.2f px off", obj, all.count, anchors.count, lay.1))
        names.append(obj)
        marked.append(anchors)
        seen.append(anchors.isEmpty ? nil : lastSeen)
        clouds.append(cloud)
        found.append(lay.0)
        spans.append(span)
    }

    /// A laying turned by some degrees about the face's middle and moved by some px, by a seed's numbers.
    func nudged(_ lay: Laying, _ random: inout Seeded, degrees: Double, px: Double) -> Laying {
        let turn = simd_quatd(angle: degrees * .pi / 180 * (0.5 + 0.5 * random.unit()), axis: random.way())
        let shift = px * (0.5 + 0.5 * random.unit()) * random.way()
        var out = lay
        out.turn = lay.turn * turn
        out.move = lay.move + lay.scale * lay.turn.act(middle - turn.act(middle) + shift)
        return out
    }

    /// A fit's start: which meshes it reads, the sliders it starts at, and each laying as found or as given.
    func begin(_ use: [Int], macro: [Double] = [0, 0, 0, 0], amounts: [Double]? = nil, lays: [Laying]? = nil) {
        self.use = use
        self.macro = macro
        self.amounts = amounts ?? [Double](repeating: 0, count: head.sliders.count)
        shape = head.shape(macro: self.macro, amounts: self.amounts)
        self.lays = lays ?? found
        if amounts != nil || lays != nil {
            for m in use { self.lays[m] = settle(self.lays[m], clouds[m], face, reach: spans[m] / 20, rounds: layRounds, anchors: marked[m]).0 }
        }
    }

    /// Where the head as it now is lies in a mesh, by turn, scale and move alone, from where the plain man lay.
    func frozenLay(_ m: Int, marks: Bool = true) -> Laying {
        settle(found[m], clouds[m], face, reach: spans[m] / 20, rounds: layRounds, anchors: marks ? marked[m] : []).0
    }

    /// How far the face's marks on a mesh stand from the skin points the table gives them, under a laying, px:
    /// the mean, and the mean over the nose's marks alone.
    func marksOff(_ m: Int, _ lay: Laying) -> (all: Double, nose: Double)? {
        guard !marked[m].isEmpty else { return nil }
        var sum = 0.0, noseSum = 0.0, noseCount = 0.0
        for anchor in marked[m] {
            let gap = simd_length(lay.back(anchor.to) - at(anchor.v))
            sum += gap
            if nose.contains(anchor.v) { noseSum += gap; noseCount += 1 }
        }
        return (sum / Double(marked[m].count), noseSum / max(noseCount, 1))
    }

    /// The head as it now is laid in a mesh and then stretched along each of its own three axes by its own
    /// amount, to say whether a mesh is the head pulled out of shape whole: the stretch across and front to
    /// back against the stretch up and down, and how far the nose then stands from the mesh, px.
    func stretched(_ m: Int, _ lay: Laying) -> (stretch: SIMD3<Double>, mean: Double, most: Double) {
        var a = SIMD3<Double>(1, 1, 1), b = SIMD3<Double>(0, 0, 0)
        let reach = spans[m] / 18
        for _ in 0..<10 {
            var pairs: [(p: SIMD3<Double>, q: SIMD3<Double>, gap: Double)] = []
            for v in face {
                let p = at(v), moved = a * p + b
                guard let q = clouds[m].nearest(lay.out(moved), within: reach) else { continue }
                pairs.append((p, lay.back(q), simd_length(lay.back(q) - moved)))
            }
            guard pairs.count > 100 else { break }
            let limit = pairs.map(\.gap).sorted()[pairs.count * 8 / 10]
            let kept = pairs.filter { $0.gap <= limit }
            let n = Double(kept.count)
            for axis in 0..<3 {
                let mp = kept.reduce(0) { $0 + $1.p[axis] } / n, mq = kept.reduce(0) { $0 + $1.q[axis] } / n
                var spp = 0.0, spq = 0.0
                for pair in kept { spp += (pair.p[axis] - mp) * (pair.p[axis] - mp); spq += (pair.p[axis] - mp) * (pair.q[axis] - mq) }
                a[axis] = spq / max(spp, 1e-12)
                b[axis] = mq - a[axis] * mp
            }
        }
        var sum = 0.0, most = 0.0
        for v in nose {
            let moved = a * at(v) + b
            let gap = clouds[m].nearest(lay.out(moved), within: reach).map { simd_length(lay.back($0) - moved) } ?? reach / lay.scale
            sum += gap
            most = max(most, gap)
        }
        return (a / a.y, sum / Double(nose.count), most)
    }

    /// How far the nose stands from a mesh under a laying, in the head's px: the mean and the largest.
    func noseOff(_ m: Int, _ lay: Laying) -> (mean: Double, most: Double) {
        var sum = 0.0, most = 0.0
        let reach = spans[m] / 18
        for v in nose {
            let p = at(v)
            let gap = clouds[m].nearest(lay.out(p), within: reach).map { simd_length(lay.back($0) - p) } ?? reach / lay.scale
            sum += gap
            most = max(most, gap)
        }
        return (sum / Double(nose.count), most)
    }

    // MARK: fitting

    /// How far the face stands off the meshes, each gap held to 6 px, the nose counted twice.
    func off() -> Double {
        var sum = 0.0, n = 0.0
        for m in use {
            for v in face {
                let p = at(v)
                n += 1
                guard let q = clouds[m].nearest(lays[m].out(p), within: spans[m] / 18) else { sum += 36; continue }
                sum += min(simd_length_squared(lays[m].back(q) - p), 36) * (nose.contains(v) ? 2 : 1)
            }
            let share = marked[m].isEmpty ? 0 : markShare * Double(face.count) / marked[m].reduce(0) { $0 + $1.weight }
            for anchor in marked[m] { sum += share * anchor.weight * min(simd_length_squared(lays[m].back(anchor.to) - at(anchor.v)), 144) }
        }
        return sum / n
    }

    /// The sliders, which move the face's places together as a face's do: each round the face's gaps to the
    /// meshes along its normals are lessened by least squares, and the step kept only at a length that brings
    /// the face nearer once the head is laid again. Returns the rounds that bettered it: 0 is a fit that did not move.
    /// It runs until a round betters the distance by less than a thousandth of it, or `rounds` are spent.
    @discardableResult func fitSliders(rounds: Int = 12) -> Int {
        var bettered = 0
        for round in 0..<rounds {
            let ways = normals()
            var rows: [(v: Int, gap: Double, way: SIMD3<Double>)] = []
            for m in use {
                for v in face {
                    let p = at(v)
                    guard let q = clouds[m].nearest(lays[m].out(p), within: spans[m] / 18) else { continue }
                    rows.append((v, simd_dot(ways[v], lays[m].back(q) - p), ways[v]))
                }
            }
            let count = 4 + amounts.count
            var columns: [[Double]] = []
            for k in 0..<4 {
                var moved = macro
                moved[k] += moved[k] > 0.9 ? -0.05 : 0.05
                let now = head.shape(macro: moved, amounts: amounts)
                columns.append(zip(now, shape).map { ($0 - $1) / (moved[k] - macro[k]) })
            }
            for k in amounts.indices { columns.append(head.pull(slider: k, amount: amounts[k] == 0 ? 1 : amounts[k])) }
            var normal = [[Double]](repeating: [Double](repeating: 0, count: count), count: count), right = [Double](repeating: 0, count: count)
            for row in rows {
                var across = [Double](repeating: 0, count: count)
                for k in 0..<count {
                    across[k] = row.way.x * columns[k][row.v * 3] + row.way.y * columns[k][row.v * 3 + 1] + row.way.z * columns[k][row.v * 3 + 2]
                }
                let weight = (abs(row.gap) > 3 ? 3 / abs(row.gap) : 1) * (nose.contains(row.v) ? 2 : 1)
                for a in 0..<count where across[a] != 0 {
                    right[a] += weight * across[a] * row.gap
                    for b in 0..<count { normal[a][b] += weight * across[a] * across[b] }
                }
            }
            // Each mark pins a point of the skin to its place on the mesh, in all three directions, so the eyes stay
            // on the eyes and the nose's foot on the nose's foot while the rest is fitted by distance.
            for m in use {
                let share = marked[m].isEmpty ? 0 : markShare * Double(face.count) / marked[m].reduce(0) { $0 + $1.weight }
                for anchor in marked[m] {
                    let gap = lays[m].back(anchor.to) - at(anchor.v)
                    for axis in 0..<3 {
                        let place = anchor.v * 3 + axis
                        for a in 0..<count where columns[a][place] != 0 {
                            right[a] += share * anchor.weight * columns[a][place] * gap[axis]
                            for b in 0..<count { normal[a][b] += share * anchor.weight * columns[a][place] * columns[b][place] }
                        }
                    }
                }
            }
            let now = macro + amounts
            for k in 0..<count {
                let held = Double(rows.count) * (k < 4 ? 0.01 : 0.05)
                normal[k][k] += held
                right[k] -= held * now[k]
            }
            let step = solved(normal, right)
            let before = (macro, amounts, shape, lays, off())
            var kept = false, gained = 0.0
            for length in [1.0, 0.5, 0.25, 0.1] {
                for k in 0..<4 { macro[k] = max(0, min(1, before.0[k] + length * step[k])) }
                if macro[2] + macro[3] > 1 { let sum = macro[2] + macro[3]; macro[2] /= sum; macro[3] /= sum }
                for k in amounts.indices { amounts[k] = max(k < shapeSliders ? -1 : 0, min(1, before.1[k] + length * step[4 + k])) }
                shape = head.shape(macro: macro, amounts: amounts)
                for m in use { lays[m] = settle(before.3[m], clouds[m], face, reach: spans[m] / 20, rounds: stepRounds, anchors: marked[m]).0 }
                gained = before.4 - off()
                if gained > 0 { kept = true; break }
            }
            if !kept {
                (macro, amounts, shape, lays) = (before.0, before.1, before.2, before.3)
                if !quiet { print("sliders: no step betters it after \(round) rounds") }
                break
            }
            bettered += 1
            if gained < before.4 / 1000 { break }
        }
        return bettered
    }

    /// The face's and the nose's distance to the meshes the fit reads, root mean square, px.
    func gaps() -> (face: Double, nose: Double) {
        var sumFace = 0.0, countFace = 0.0, sumNose = 0.0, countNose = 0.0
        for m in use {
            for v in face {
                let p = at(v)
                guard let q = clouds[m].nearest(lays[m].out(p), within: spans[m] / 18) else { continue }
                let gap = simd_length_squared(lays[m].back(q) - p)
                sumFace += gap
                countFace += 1
                if nose.contains(v) { sumNose += gap; countNose += 1 }
            }
        }
        return ((sumFace / max(countFace, 1)).squareRoot(), (sumNose / max(countNose, 1)).squareRoot())
    }

    /// The skin itself wrapped onto the meshes, point by point: each point of the face is moved along its own
    /// normal toward the nearest point of each mesh, and the moves are smoothed over the skin, stiffly at first
    /// and then less, so the large forms settle before the small. A point moves only along its normal, so it
    /// stays the place it was and does not slide along the surface.
    func wrap(passes: Int) {
        for pass in 0..<passes {
            let ways = normals()
            var moves = [SIMD3<Double>](repeating: SIMD3(0, 0, 0), count: head.order.count)
            for v in face {
                let p = at(v)
                var along: [Double] = []
                for m in use {
                    guard let q = clouds[m].nearest(lays[m].out(p), within: spans[m] / 18) else { continue }
                    along.append(simd_dot(ways[v], lays[m].back(q) - p))
                }
                guard !along.isEmpty else { continue }
                along.sort()
                moves[v] = ways[v] * along[along.count / 2]
            }
            let stiff = max(1, (passes - pass) * 16 / passes)
            for _ in 0..<stiff {
                var next = moves
                for v in moves.indices where !beside[v].isEmpty {
                    var sum = SIMD3<Double>(0, 0, 0)
                    for other in beside[v] { sum += moves[other] }
                    next[v] = 0.5 * moves[v] + 0.5 * sum / Double(beside[v].count)
                }
                moves = next
            }
            for v in moves.indices { for axis in 0..<3 { shape[v * 3 + axis] += 0.6 * moves[v][axis] } }
            if pass % 4 == 3 { for m in use { lays[m] = settle(lays[m], clouds[m], face, reach: spans[m] / 20, rounds: 2).0 } }
        }
    }
}

func fitMesh(_ objs: [String], plainFile: String, data: String, out: String, cloudOut: String?, wrappedOut: String?, expressions: Bool, rounds: Int, table: Table?, marksOut: String?) {
    let fit = MeshFit(plainFile: plainFile, data: data, expressions: expressions, table: table)
    for (number, obj) in objs.enumerated() { fit.load(obj, marksOut: marksOut.map { $0 + "-\(number).png" }) }
    fit.begin(Array(objs.indices))
    fit.fitSliders()
    var gap = fit.gaps()
    print(String(format: "sliders fitted    face %.2f px  nose %.2f px", gap.face, gap.nose))
    fit.wrap(passes: max(rounds, 1))
    gap = fit.gaps()
    print(String(format: "skin wrapped      face %.2f px  nose %.2f px", gap.face, gap.nose))
    let wrapped = fit.shape
    if let wrappedOut {
        var text = ""
        for (number, index) in fit.head.order.enumerated() { text += String(format: "v %d %.3f %.3f %.3f\n", index, wrapped[number * 3], wrapped[number * 3 + 1], wrapped[number * 3 + 2]) }
        for line in (try? String(contentsOfFile: plainFile, encoding: .utf8))?.split(separator: "\n") ?? [] where !line.hasPrefix("v ") { text += line + "\n" }
        do { try text.write(toFile: wrappedOut, atomically: true, encoding: .utf8) } catch { fail("cannot write \(wrappedOut)") }
        print("wrote \(wrappedOut)")
    }
    fit.shape = fit.head.shape(macro: fit.macro, amounts: fit.amounts)
    var left = 0.0, leftNose = 0.0, noseCount = 0.0
    for v in fit.face {
        let gap = simd_length_squared(fit.at(v) - MeshFit.point(wrapped, v))
        left += gap
        if fit.nose.contains(v) { leftNose += gap; noseCount += 1 }
    }
    print(String(format: "what the sliders leave of the wrapped skin: face %.2f px, nose %.2f px", (left / Double(fit.face.count)).squareRoot(), (leftNose / max(noseCount, 1)).squareRoot()))
    let whole = fit.head.sliders
    var writer = fit.head
    writer.sliders = Array(whole[..<fit.shapeSliders])
    do { try writer.person(macro: fit.macro, amounts: Array(fit.amounts[..<fit.shapeSliders])).write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print(String(format: "female %.2f  old %.2f  Asian %.2f  African %.2f", fit.macro[0], fit.macro[1], fit.macro[2], fit.macro[3]))
    let large = zip(whole, fit.amounts).sorted { abs($0.1) > abs($1.1) }.prefix(14)
    print("moved most: " + large.map { String(format: "%@ %+.2f", $0.0.name.split(separator: "/").last! as CVarArg, $0.1) }.joined(separator: ", "))
    print("wrote \(out)")
    // The first mesh's own points about the face, in the head's space, for measuring what the sliders left over.
    if let cloudOut {
        var text = ""
        for p in fit.clouds[0].points {
            let q = fit.lays[0].back(p)
            if q.z > fit.tip.z - 70, q.y > fit.lip.y - 50, q.y < fit.brow.y + 40, abs(q.x) < 75 { text += String(format: "%.2f %.2f %.2f\n", q.x, q.y, q.z) }
        }
        do { try text.write(toFile: cloudOut, atomically: true, encoding: .utf8) } catch { fail("cannot write \(cloudOut)") }
        print("wrote \(cloudOut)")
    }
}


// MARK: cloud

/// A drawn person's own skin as a dense cloud, the mesh a perfect tool would make of them: points by chance,
/// evenly over the skin's faces and over what shows of each eye's ball, then turned, scaled and moved as a mesh
/// from a picture might come, and written as an OBJ of `v` lines.
func writeCloud(_ pointsFile: String, out: String, count: Int, seed: UInt64) {
    let places = skin(pointsFile)
    guard let text = try? String(contentsOfFile: pointsFile, encoding: .utf8) else { fail("cannot read \(pointsFile)") }
    var random = Seeded(seed)
    var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = [], sums: [Double] = [], balls: [(SIMD3<Double>, Double)] = []
    var whole = 0.0
    for line in text.split(separator: "\n") {
        let words = line.split(separator: " ")
        if words.first == "f" {
            let corners = words.dropFirst().compactMap { Int($0) }.compactMap { places[$0] }.map { SIMD3($0[0], $0[1], $0[2]) }
            guard corners.count >= 3, corners.count == words.count - 1 else { continue }
            for k in 1..<(corners.count - 1) {
                whole += 0.5 * simd_length(simd_cross(corners[k] - corners[0], corners[k + 1] - corners[0]))
                triangles.append((corners[0], corners[k], corners[k + 1]))
                sums.append(whole)
            }
        } else if words.first == "s" {
            let n = words.dropFirst().compactMap { Double($0) }
            if n.count >= 4 { balls.append((SIMD3(n[0], n[1], n[2]), n[3])) }
        }
    }
    guard !triangles.isEmpty else { fail("\(pointsFile) holds no faces") }
    var points: [SIMD3<Double>] = []
    for _ in 0..<count {
        let pick = random.unit() * whole
        var low = 0, high = sums.count - 1
        while low < high { let mid = (low + high) / 2; if sums[mid] < pick { low = mid + 1 } else { high = mid } }
        let (a, b, c) = triangles[low]
        let s = random.unit().squareRoot(), t = random.unit()
        points.append((1 - s) * a + s * (1 - t) * b + s * t * c)
    }
    // What shows of each eye's ball: its points in front that no skin stands before.
    var front: [SIMD2<Int32>: Double] = [:]
    for p in points { let key = SIMD2(Int32(p.x.rounded(.down)), Int32(p.y.rounded(.down))); front[key] = max(front[key] ?? -.infinity, p.z) }
    var shown = 0
    for (center, radius) in balls {
        for _ in 0..<Int(Double(count) / whole * 4 * .pi * radius * radius) {
            let way = random.way()
            guard way.z > 0.2 else { continue }
            let p = center + radius * way
            let home = SIMD2(Int32(p.x.rounded(.down)), Int32(p.y.rounded(.down)))
            var hidden = false
            for dx in Int32(-1)...1 { for dy in Int32(-1)...1 where (front[home &+ SIMD2(dx, dy)] ?? -.infinity) > p.z + 0.3 { hidden = true } }
            if !hidden { points.append(p); shown += 1 }
        }
    }
    // Set down as a mesh from a picture comes: on its side or its back, turned a little more, at no true size.
    let square = simd_quatd(angle: Double(Int(random.unit() * 4)) * .pi / 2, axis: SIMD3(1, 0, 0)) * simd_quatd(angle: Double(Int(random.unit() * 4)) * .pi / 2, axis: SIMD3(0, 1, 0))
    let degrees = 4 + 8 * random.unit()
    let turn = simd_quatd(angle: degrees * .pi / 180, axis: random.way()) * square
    let scale = (0.6 + 0.8 * random.unit()) / 300
    let move = SIMD3(random.unit() - 0.5, random.unit() - 0.5, random.unit() - 0.5) * 0.2
    var lines = ""
    lines.reserveCapacity(points.count * 34)
    for p in points { let q = scale * turn.act(p) + move; lines += String(format: "v %.6f %.6f %.6f\n", q.x, q.y, q.z) }
    do { try lines.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }
    print(String(format: "wrote %@: %d points on the skin, %d on the eyes, %.1f a square px; turned a square turn and %.1f degrees more, scaled by %.5f", out, count, shown, Double(count) / whole, degrees, scale))
}

// MARK: check

/// The marks a reading is held to, a measure each, and which measures a likeness needs, from the nose's
/// yardstick as `atlas yardstick` writes it.
func yardstickMarks(_ file: String) -> (mark: [Double], needed: [Bool]) {
    var mark = [Double](repeating: .nan, count: MeshFit.measureNames.count), needed = [Bool](repeating: false, count: MeshFit.measureNames.count)
    for line in ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(separator: "\n") {
        let cells = line.split(separator: "\t", omittingEmptySubsequences: false)
        guard cells.count >= 15, cells[0] == "measure", let k = MeshFit.measureNames.firstIndex(of: String(cells[1])), let value = Double(cells[10]) else { continue }
        mark[k] = value
        needed[k] = cells[14] == "yes"
    }
    if let k = mark.firstIndex(where: \.isNaN) { fail("\(file) holds no mark for \(MeshFit.measureNames[k])") }
    return (mark, needed)
}

/// The checks of a reading of one person's nose from meshes. Each prints its numbers; the command exits 1 where
/// one fails.
///
/// The nose is read by three routes: the sliders fitted to the meshes; the skin wrapped onto the meshes from the
/// fitted sliders; and the skin wrapped from the plain man with no sliders fitted at all. The sliders' head is
/// sized by its own eyes' corners. A wrapped skin's corners move with the wrap, so it is sized by the eyes Vision
/// reads on the meshes themselves, which neither the fit nor the wrap touches.
///
/// 0. `truth`: the true head laid on each mesh, and how far its nose stands off it: what the meshes themselves
///    are good to. It needs `--truth`.
/// 1. `held`, a held-out view: each mesh in turn is left out, the nose read from the rest, and each route's head
///    laid on the left-out mesh by turn, scale and move alone.
/// 2. `starts`, several starts: the whole reading run from the plain man, from nudged layings and from random
///    sliders, each from a recorded seed. A measure is the median across the starts. It repeats where the
///    starts, and the held-out readings, each spread by no more than its mark; with a truth it reads where it
///    repeats and its median stands within the mark of the truth.
/// 3. `sliders`, which sliders the meshes settle: each slider moved alone across its range at the fitted answer.
func check(_ objs: [String], plainFile: String, data: String, table: Table?, atlasFile: String, truthFile: String?, gapFile: String?, yardstickFile: String?,
    starts: Int, seed: UInt64, stages: Set<String>, expressions: Bool, rounds: Int, heldMark: Double?, markShare: Double, stepRounds: Int) {
    let fit = MeshFit(plainFile: plainFile, data: data, expressions: expressions, table: table)
    fit.read(atlas: atlasFile)
    fit.quiet = true
    fit.markShare = markShare
    fit.stepRounds = stepRounds
    for obj in objs { fit.load(obj, marksOut: nil) }
    print("the face's marks count for \(markShare) beside the face's own points")
    let everything = Array(objs.indices)
    let names = MeshFit.shortNames, units = MeshFit.measureUnits
    func whole(_ file: String) -> [Double] {
        let places = skin(file)
        return fit.head.order.flatMap { index -> P in
            guard let p = places[index] else { fail("\(file) lacks the point \(index)") }
            return p
        }
    }
    let plain = fit.shape
    let truth = truthFile.map(whole)
    let plainMeasures = fit.measures(plain)
    var mark: [Double], needed: [Bool], markWords: String
    if let yardstickFile {
        (mark, needed) = yardstickMarks(yardstickFile)
        markWords = "mark: a third of the measure's spread across the sampled heads, from \(yardstickFile)"
    } else {
        guard let scale = truth ?? gapFile.map(whole) else { fail("check needs --yardstick <file>, or --truth <points> or --gap <points>, a person whose distance from the plain man sets the marks") }
        mark = zip(fit.measures(scale), plainMeasures).map { abs($0 - $1) / 4 }
        needed = names.map { ["length", "back", "slope", "width", "depth", "tip angle"].contains($0) }
        markWords = "mark: a quarter of the distance between the plain man and \(truthFile ?? gapFile!)"
    }
    /// The mm of a px by the eyes Vision reads on the meshes, where it read any.
    func bySeen(_ use: [Int]) -> Double? { fit.plainSeen > 0 ? fit.eyesSeen(use).map { fit.plainSeen / $0 * 100 / pxPerUnit } : nil }
    let sizedBySeen = fit.plainSeen > 0 && everything.contains { fit.seen[$0] != nil }
    let truthSliders = truth.map { fit.measures($0) }
    let truthSeen = truth.map { fit.measures($0, mm: sizedBySeen ? fit.plainSeen / fit.eyesByTable($0) * 100 / pxPerUnit : nil) }
    print(sizedBySeen
        ? "a wrapped skin is sized by the eyes Vision reads on the meshes; the sliders' head by its own eyes' corners"
        : "Vision read no eyes on these meshes: a wrapped skin is sized by its own eyes' corners, which the wrap moves")
    var failures: [String] = []
    func short(_ obj: String) -> String { obj.split(separator: "/").dropLast().last.map(String.init) ?? obj }
    func row(_ cells: [String], _ widths: [Int]) -> String {
        zip(cells, widths).map { $0.count >= $1 ? $0 + " " : $0.padding(toLength: $1, withPad: " ", startingAt: 0) }.joined()
    }

    // 0. The true head on each mesh.
    if stages.contains("truth") {
        guard let truth else { fail("the truth stage needs --truth <points>") }
        print("\n== 0. the true head on each mesh ==")
        let limit = heldMark ?? 1.5
        print(String(format: "the true head laid on each mesh by turn, scale and move alone; its nose's distance from the mesh, mm by its eyes; the mark is %.2f mm", limit))
        print("laid twice, with the face's marks at their weight of \(fit.markShare) and with no marks; then, under the laying with no marks, how far")
        print("Vision's marks stand from the skin points the table gives them (px, all and the nose's), and Vision's eyes against the true ones")
        let widths = [22, 16, 16, 20, 16, 16, 10]
        print(row(["mesh", "nose mean/max", "no marks", "stretch x/y, z/y", "marks off", "eyes seen/true", "verdict"], widths))
        fit.shape = truth
        let mm = fit.mmPerPx(truth)
        for m in everything {
            let lay = fit.frozenLay(m), bare = fit.frozenLay(m, marks: false)
            let off = fit.noseOff(m, lay), free = fit.noseOff(m, bare), pulled = fit.stretched(m, bare)
            let eyes = fit.plainSeen > 0 ? fit.seen[m].map { $0 / bare.scale / fit.eyesByTable(truth) } : nil
            let marks = fit.marksOff(m, bare)
            let passed = off.mean * mm <= limit
            if !passed { failures.append(String(format: "truth: the true head's nose stands %.2f mm off %@, over the mark of %.2f mm", off.mean * mm, short(objs[m]), limit)) }
            print(row([
                short(objs[m]), String(format: "%.2f / %.2f", off.mean * mm, off.most * mm), String(format: "%.2f / %.2f", free.mean * mm, free.most * mm),
                String(format: "%.3f, %.3f", pulled.stretch.x, pulled.stretch.z), marks.map { String(format: "%.2f, %.2f", $0.all, $0.nose) } ?? "none",
                eyes.map { String(format: "%.3f", $0) } ?? "none", passed ? "passes" : "FAILS",
            ], widths))
        }
        fit.shape = plain
    }

    /// One reading of the nose from some of the meshes, by the three routes.
    struct Reading {
        var bettered = 0, from = 0.0, off = 0.0
        var macro: [Double] = [], amounts: [Double] = [], lays: [Laying] = []
        /// The head and the twenty measures by each route: the sliders, the skin wrapped from them, the skin wrapped bare.
        var shapes: [[Double]] = [], measures: [[Double]] = []
        var seed: UInt64 = 0, kind = ""
        /// A start that did not move: no round bettered it, or all of them took off less than a tenth of its distance.
        var stuck: Bool { bettered == 0 || off > 0.9 * from }
    }
    let routes = ["sliders", "wrapped", "bare wrap"]
    func reading(_ use: [Int], macro: [Double] = [0, 0, 0, 0], amounts: [Double]? = nil, lays: [Laying]? = nil) -> Reading {
        var out = Reading()
        fit.begin(use, lays: lays)
        fit.wrap(passes: max(rounds, 1))
        let bare = fit.shape, bareMeasures = fit.measures(bare, mm: bySeen(use))
        fit.begin(use, macro: macro, amounts: amounts, lays: lays)
        out.from = fit.off()
        out.bettered = fit.fitSliders(rounds: 60)
        out.off = fit.off()
        let rested = fit.rested(), sliders = fit.shape
        (out.macro, out.amounts, out.lays) = (fit.macro, fit.amounts, fit.lays)
        fit.wrap(passes: max(rounds, 1))
        out.shapes = [sliders, fit.shape, bare]
        out.measures = [fit.measures(rested), fit.measures(fit.shape, mm: bySeen(use) ?? fit.mmPerPx(rested)), bareMeasures]
        return out
    }

    // 1. The held-out view.
    var heldReadings: [[[Double]]] = []
    if stages.contains("held") {
        print("\n== 1. a held-out view ==")
        guard objs.count >= 2 else { fail("the held-out check needs two meshes or more") }
        print("each route's head laid on the mesh it was not shown, by turn, scale and move alone; the nose's distance, mm by the eyes")
        let widths = [22, 13, 16, 16, 16, 16, 26]
        print(row(["left out", "given, mean", "sliders mean/max", "wrapped mean/max", "bare mean/max", truth == nil ? "" : "truth mean/max", "verdict"], widths))
        for left in everything {
            let rest = everything.filter { $0 != left }
            let read = reading(rest)
            heldReadings.append(read.measures)
            let mm = fit.mmPerPx(fit.rested())
            fit.shape = read.shapes[0]
            fit.lays = read.lays
            let given = rest.map { fit.noseOff($0, read.lays[$0]).mean }.reduce(0, +) / Double(rest.count) * mm
            var offs: [(mean: Double, most: Double)] = []
            for shape in read.shapes { fit.shape = shape; offs.append(fit.noseOff(left, fit.frozenLay(left))) }
            var byTruth: (mean: Double, most: Double)?, truthMm = 0.0
            if let truth {
                fit.shape = truth
                truthMm = fit.mmPerPx(truth)
                byTruth = fit.noseOff(left, fit.frozenLay(left))
            }
            // The mark: within 1 mm in the mean, or no worse than the true head is on that mesh; with no truth,
            // within 1 mm or within the mark handed in, the mesh's own error as a known head showed it.
            let limit = max(1, byTruth.map { $0.mean * truthMm } ?? heldMark ?? 1)
            var verdicts: [String] = []
            for (route, off) in offs.enumerated() {
                let passed = off.mean * mm <= limit
                verdicts.append(routes[route] + (passed ? " passes" : " FAILS"))
                if !passed {
                    failures.append(String(format: "held-out, %@: with %@ left out the nose stands %.2f mm off it, over the mark of %.2f mm", routes[route], short(objs[left]), off.mean * mm, limit))
                }
            }
            print(row([short(objs[left]), String(format: "%.2f", given)] + offs.map { String(format: "%.2f / %.2f", $0.mean * mm, $0.most * mm) }
                + [byTruth.map { String(format: "%.2f / %.2f", $0.mean * truthMm, $0.most * truthMm) } ?? "", verdicts.joined(separator: ", ")], widths))
        }
    }

    // 2. Several starts.
    var runs: [Reading] = []
    var noise = 0.0
    var agreed = [String](repeating: "", count: names.count), medians = [Double](repeating: .nan, count: names.count), spreads = medians
    if stages.contains("starts") || stages.contains("sliders") {
        print("\n== 2. several starts ==")
        for number in 0..<starts {
            let own = seed &+ UInt64(number)
            var random = Seeded(own)
            var read: Reading
            if number == 0 {
                read = reading(everything)
                read.kind = "plain man, laid as found"
            } else {
                var lays = fit.found
                for m in everything { lays[m] = fit.nudged(lays[m], &random, degrees: 4, px: 3) }
                var macro = [0.0, 0, 0, 0], amounts = [Double](repeating: 0, count: fit.head.sliders.count)
                var kind = "plain man, laying nudged"
                if number > (starts - 1) / 2 {
                    macro = [random.unit() * 0.5, random.unit() * 0.5, random.unit() * 0.4, random.unit() * 0.4]
                    for k in 0..<fit.shapeSliders { amounts[k] = max(-1, min(1, 0.3 * random.normal())) }
                    kind = "random sliders, laying nudged"
                }
                read = reading(everything, macro: macro, amounts: amounts, lays: lays)
                read.kind = kind
            }
            read.seed = own
            runs.append(read)
            print(String(format: "start %d  seed %llu  %@: distance %.3f to %.3f in %d rounds%@", number, own, read.kind, read.from, read.off, read.bettered, read.stuck ? "  DID NOT MOVE" : ""))
        }
        let stalled = runs.filter(\.stuck), moved = runs.filter { !$0.stuck }
        print("\(moved.count) of \(runs.count) starts moved" + (stalled.isEmpty ? "" : "; did not move: " + stalled.map { "seed \($0.seed) (\($0.kind))" }.joined(separator: ", ")))
        if moved.count < 3 || stalled.count * 2 > runs.count {
            failures.append("starts: \(stalled.count) of \(runs.count) starts did not move (seeds \(stalled.map { String($0.seed) }.joined(separator: ", ")))")
        }
        if moved.count >= 2 {
            func middle(_ values: [Double]) -> Double { let s = values.sorted(); return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2 }
            noise = moved.map(\.off).max()! - moved.map(\.off).min()!
            print(String(format: "the sliders' distance across the starts that moved: %.3f to %.3f, a noise of %.3f", moved.map(\.off).min()!, moved.map(\.off).max()!, noise))
            print(markWords)
            print("a measure repeats where the starts" + (heldReadings.count >= 2 ? " and the held-out readings each" : "") + " spread by no more than its mark"
                + (truth == nil ? "" : "; it reads where it repeats and its median stands within the mark of the truth") + "; * marks a measure a likeness needs")
            var summary: [String] = []
            var passing = 0
            for (route, name) in routes.enumerated() {
                // The bare wrap fits no sliders, so every start of it counts, each from its own nudged laying.
                let pool = route == 2 ? runs : moved
                let truths = route == 0 ? truthSliders : truthSeen
                print("\n-- \(name) --")
                let widths = [14, 5, 8, 9, 9, 9, 9, 9, 9, 18]
                print(row(["measure", "", "mark", "plain", truth == nil ? "" : "true", "median", truth == nil ? "" : "error", "starts", heldReadings.count >= 2 ? "held-out" : "", "verdict"], widths))
                var good: [Int] = [], bad: [Int] = []
                for k in names.indices {
                    let values = pool.map { $0.measures[route][k] }
                    let median = middle(values), spread = values.max()! - values.min()!
                    let held = heldReadings.count >= 2 ? heldReadings.map { $0[route][k] } : []
                    let heldSpread = held.isEmpty ? 0 : held.max()! - held.min()!
                    let error = truths.map { median - $0[k] }
                    var verdict = spread > mark[k] ? "starts differ" : heldSpread > mark[k] ? "views differ" : "repeats"
                    if verdict == "repeats", let error { verdict = abs(error) <= mark[k] ? "reads" : "repeats, wrong" }
                    if verdict == "reads" || (verdict == "repeats" && truth == nil) { good.append(k) } else if needed[k] { bad.append(k) }
                    if route == 0 {
                        medians[k] = median
                        spreads[k] = spread
                        agreed[k] = spread <= mark[k] ? "agree" : spread <= 3 * mark[k] ? "loose" : "NOT FOUND"
                    }
                    let form = units[k].isEmpty ? "%.3f" : "%.2f"
                    print(row([
                        (needed[k] ? "*" : " ") + names[k], units[k], String(format: form, mark[k]), String(format: form, plainMeasures[k]), truths.map { String(format: form, $0[k]) } ?? "",
                        String(format: form, median), error.map { String(format: units[k].isEmpty ? "%+.3f" : "%+.2f", $0) } ?? "", String(format: form, spread),
                        held.isEmpty ? "" : String(format: form, heldSpread), verdict,
                    ], widths))
                }
                let word = truth == nil ? "repeats on" : "reads"
                let neededCount = needed.filter { $0 }.count
                summary.append("\(name): \(word) \(good.count) of \(names.count) measures, \(neededCount - bad.count) of the \(neededCount) a likeness needs"
                    + (good.isEmpty ? "" : " (" + good.map { names[$0] }.joined(separator: ", ") + ")")
                    + (bad.isEmpty ? "" : "; needed and not there: " + bad.map { names[$0] }.joined(separator: ", ")))
                if bad.isEmpty { passing += 1 }
            }
            print("")
            for line in summary { print(line) }
            if passing == 0 { failures.append("no route " + (truth == nil ? "repeats on" : "reads") + " every measure a likeness needs") }
        }
    }

    // 3. Which sliders the meshes settle.
    if stages.contains("sliders") {
        print("\n== 3. which sliders the meshes settle ==")
        guard let best = runs.filter({ !$0.stuck }).min(by: { $0.off < $1.off }) else {
            failures.append("sliders: no start moved, so there is no fitted answer to test")
            finish(failures)
        }
        print(String(format: "at the answer of seed %llu (distance %.3f); a slider is settled where its curve rises on both sides by more than the starts' noise, %.3f", best.seed, best.off, noise))
        var classes: [(name: String, kind: String, at: Double, low: Double, rise: (Double, Double), drives: [Bool], moves: [Double])] = []
        let count = 4 + fit.shapeSliders
        fit.begin(everything)
        for k in 0..<count {
            let isMacro = k < 4
            let fitted = isMacro ? best.macro[k] : best.amounts[k - 4]
            var grid = isMacro ? stride(from: 0.0, through: 1.0, by: 0.125).map { $0 } : stride(from: -1.0, through: 1.0, by: 0.25).map { $0 }
            if !grid.contains(where: { abs($0 - fitted) < 0.02 }) { grid.append(fitted); grid.sort() }
            var curve: [Double] = [], read: [[Double]] = []
            for value in grid {
                var macro = best.macro, amounts = best.amounts
                if isMacro {
                    macro[k] = value
                    // The two races share one whole: one raised past what the other leaves takes from the other.
                    if k == 2 { macro[3] = min(macro[3], 1 - value) }
                    if k == 3 { macro[2] = min(macro[2], 1 - value) }
                } else {
                    amounts[k - 4] = value
                }
                fit.macro = macro
                fit.amounts = amounts
                fit.shape = fit.head.shape(macro: macro, amounts: amounts)
                for m in everything { fit.lays[m] = fit.settle(best.lays[m], fit.clouds[m], fit.face, reach: fit.spans[m] / 20, rounds: 3, anchors: fit.marked[m]).0 }
                curve.append(fit.off())
                read.append(fit.measures(fit.rested()))
            }
            let low = curve.min()!, lowAt = curve.firstIndex(of: low)!
            let rise = (curve.first! - low, curve.last! - low)
            let kind: String
            if lowAt == 0 || lowAt == curve.count - 1 {
                kind = max(rise.0, rise.1) > noise ? "at its limit" : "flat"
            } else {
                kind = rise.0 > noise && rise.1 > noise ? "settled" : "flat"
            }
            // How far the slider moves each measure across its whole range, and across the part of it the meshes
            // cannot tell from the lowest point: where the distance stands within the noise of it.
            let moves = names.indices.map { j in read.map { $0[j] }.max()! - read.map { $0[j] }.min()! }
            let open = curve.indices.filter { curve[$0] <= low + noise }
            let loose = names.indices.map { j in open.map { read[$0][j] }.max()! - open.map { read[$0][j] }.min()! }
            let written = isMacro ? [] : fit.head.sliders[k - 4].name.split(separator: "@")
            let name = isMacro ? ["female", "old", "Asian", "African"][k] : written[0].split(separator: "+")[0].split(separator: "/").last! + " " + written[1] + "/" + written[2]
            classes.append((String(name), kind, fitted, grid[lowAt], rise, names.indices.map { moves[$0] > mark[$0] }, loose))
        }
        let widths = [34, 14, 9, 9, 11, 11]
        print(row(["slider", "", "fitted", "lowest", "rise below", "rise above"], widths))
        for one in classes {
            print(row([one.name, one.kind, String(format: "%+.2f", one.at), String(format: "%+.2f", one.low), String(format: "%.3f", one.rise.0), String(format: "%.3f", one.rise.1)], widths)
                + (one.drives.contains(true) ? " drives " + names.indices.filter { one.drives[$0] }.map { names[$0] }.joined(separator: ", ") : ""))
        }
        for kind in ["settled", "flat", "at its limit"] { print("\(classes.filter { $0.kind == kind }.count) \(kind)") }

        print("\n== the sliders' measures ==")
        print("a slider drives a measure where moving it across its range moves the measure by more than the mark")
        var trustedCount = 0
        for k in names.indices {
            let drivers = classes.filter { $0.drives[k] }
            let unsettled = drivers.filter { $0.kind != "settled" }
            let trusted = agreed[k] == "agree" && unsettled.isEmpty && !drivers.isEmpty
            if trusted { trustedCount += 1 }
            print("\(names[k]): \(trusted ? "trusted" : "NOT TRUSTED"); the starts \(agreed[k]); \(drivers.count) sliders drive it, \(drivers.count - unsettled.count) settled"
                + (unsettled.isEmpty ? "" : "; not settled: " + unsettled.map { "\($0.name) (\($0.kind), leaves it open by \(String(format: "%.1f", $0.moves[k])) \(units[k]))" }.joined(separator: ", ")))
        }
        if trustedCount == 0 { failures.append("sliders: no measure is trusted") }
    }
    finish(failures)
}

func finish(_ failures: [String]) -> Never {
    if failures.isEmpty {
        print("\nevery check passes")
        exit(0)
    }
    print("\nFAILED:")
    for failure in failures { print("  " + failure) }
    exit(1)
}

// MARK: show

func show(_ posesFile: String, member: String, pointsFile: String, atlasFile: String, liven: String, work: String, out: String, pick: Int) {
    let places = skin(pointsFile)
    var named: [(String, Int)] = [], runs: [(String, [Int])] = []
    for line in (try? String(contentsOfFile: atlasFile, encoding: .utf8))?.split(separator: "\n") ?? [] {
        let words = line.split(separator: "#")[0].split(separator: " ")
        if words.first == "place", words.count == 3, let index = Int(words[2]) { named.append((String(words[1]), index)) }
        if words.first == "line" { runs.append((String(words[1]), words.dropFirst(2).compactMap { Int($0) })) }
    }
    var rows: [(path: String, camera: Camera, gap: Double)] = []
    for words in lines(posesFile).dropFirst() where words.count >= 9 && words[8] == "1" {
        let n = words[1...7].compactMap { Double($0) }
        rows.append((String(words[0]), Camera(turn: n[0], pitch: n[1], roll: n[2], scale: n[3], x: n[4], y: n[5]), n[6]))
    }
    guard !rows.isEmpty else { fail("\(posesFile) holds no photograph that was used") }
    rows.sort { $0.camera.turn < $1.camera.turn }
    let chosen = (0..<min(pick, rows.count)).map { rows[$0 * (rows.count - 1) / max(min(pick, rows.count) - 1, 1)] }

    let cell = 440
    let name = URL(fileURLWithPath: member).deletingPathExtension().lastPathComponent
    let manager = FileManager.default
    try? manager.createDirectory(atPath: work + "/props", withIntermediateDirectories: true)
    try? manager.removeItem(atPath: work + "/props/\(name).toml")
    do { try manager.copyItem(atPath: member, toPath: work + "/props/\(name).toml") } catch { fail("cannot copy \(member)") }
    let context = CGContext(
        data: nil, width: cell * chosen.count, height: cell * 2, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for (column, row) in chosen.enumerated() {
        guard let image = picture(row.path) else { continue }
        // The crop: a square about the nose, 150 px of the head across, so the nose and both eyes are in it.
        let middle = row.camera.seen([0, 12, 60])
        let side = 150 * row.camera.scale, zoom = Double(cell) / side
        let left = middle.x - side / 2, top = middle.y - side / 2
        func spot(_ p: P) -> CGPoint {
            let seen = row.camera.seen(p)
            return CGPoint(x: Double(column * cell) + (seen.x - left) * zoom, y: Double(cell) + Double(cell) - (seen.y - top) * zoom)
        }
        context.saveGState()
        context.clip(to: CGRect(x: column * cell, y: cell, width: cell, height: cell))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(
            x: Double(column * cell) - left * zoom, y: Double(cell) + Double(cell) - (Double(image.height) - top) * zoom,
            width: Double(image.width) * zoom, height: Double(image.height) * zoom))
        context.setStrokeColor(CGColor(red: 1, green: 0.9, blue: 0.1, alpha: 0.95))
        context.setLineWidth(1.5)
        for (lineName, run) in runs {
            let closed = lineName.hasPrefix("nostril")
            for k in run.indices where closed || k + 1 < run.count {
                context.move(to: spot(places[run[k]]!))
                context.addLine(to: spot(places[run[(k + 1) % run.count]]!))
            }
            context.strokePath()
        }
        for (_, index) in named {
            let p = spot(places[index]!)
            context.setFillColor(CGColor(red: 1, green: 0.1, blue: 0.4, alpha: 1))
            context.fillEllipse(in: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
        }
        context.restoreGState()
        let font = CTFontCreateWithName("Menlo-Bold" as CFString, 13, nil)
        let words = String(format: "turn %.0f pitch %.0f roll %.0f  gap %.1f px", row.camera.turn, row.camera.pitch, row.camera.roll, row.gap)
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.6))
        context.fill(CGRect(x: column * cell, y: cell, width: cell, height: 20))
        context.textPosition = CGPoint(x: column * cell + 6, y: cell + 5)
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: words, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 1, green: 1, blue: 1, alpha: 1),
        ])), context)

        // The fitted head at the same camera and crop.
        let origin = row.camera.seen([0, 0, 0])
        let movie = """
            size = [\(cell), \(cell)]
            fps = 30
            end = 1
            [style]
            name = "neomod"
            [light]
            sky = "#cfd6dd"
            from = [-0.3, 0.3, 0.9]
            [camera]
            kind = "orthographic"
            at = [\(cell / 2), \(cell / 2), \(cell * 20)]
            lens = 720
            [[shape]]
            cast-member = "\(name)"
            at = [\((origin.x - left) * zoom), \((origin.y - top) * zoom)]
            size = \(240 * row.camera.scale * zoom)
            turn = [\(row.camera.pitch), \(row.camera.turn), \(row.camera.roll)]

            """
        let moviePath = work + "/show.liven", still = work + "/show-\(column).png"
        do { try movie.write(toFile: moviePath, atomically: true, encoding: .utf8) } catch { fail("cannot write \(moviePath)") }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: liven)
        process.arguments = ["still", moviePath, "--at", "0", "--out", still]
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { fail("cannot run \(liven)") }
        process.waitUntilExit()
        if process.terminationStatus == 0, let drawn = picture(still) {
            context.draw(drawn, in: CGRect(x: column * cell, y: 0, width: cell, height: cell))
        }
    }
    guard let image = context.makeImage() else { fail("cannot draw the sheet") }
    write(image, to: out)
    print("wrote \(out): \(chosen.count) of \(rows.count) photographs used, by turn")
}

// MARK: The command

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: facefit table | read | fit | show …") }
let command = arguments.removeFirst()
var free: [String] = []
var flags: [String: String] = [:]
var switches: Set<String> = []
while !arguments.isEmpty {
    let word = arguments.removeFirst()
    if word == "--nose-only" || word == "--expressions" {
        switches.insert(word)
    } else if word.hasPrefix("--") {
        guard !arguments.isEmpty else { fail("\(word) needs a value") }
        flags[word] = arguments.removeFirst()
    } else {
        free.append(word)
    }
}
func need(_ flag: String) -> String {
    guard let value = flags[flag] else { fail("\(command) needs \(flag)") }
    return value
}

switch command {
case "table":
    let people = free.map { word -> (points: String, map: String) in
        let files = word.split(separator: "=").last!.split(separator: ",").map(String.init)
        guard files.count == 2 else { fail("\(word) is not <name>=<member.points>,<map.tsv>") }
        return (files[0], files[1])
    }
    guard !people.isEmpty else { fail("table needs people") }
    makeTable(people, out: need("--out"))
case "read":
    guard !free.isEmpty else { fail("read needs folders") }
    readPhotos(free, out: need("--out"))
case "fit":
    guard free.count == 1 else { fail("fit takes one photos file") }
    let skip = (flags["--skip"] ?? "").split(separator: ",").map(String.init)
    let all = photos(free[0]).filter { photo in !skip.contains { photo.path.contains($0) } }
    fit(all, table: Table(need("--table")), plain: skin(need("--plain")), data: need("--data"), out: need("--out"), posesOut: need("--poses"), noseOnly: switches.contains("--nose-only"))
case "show":
    guard free.count == 1 else { fail("show takes one poses file") }
    show(free[0], member: need("--member"), pointsFile: need("--points"), atlasFile: need("--atlas"), liven: need("--liven"), work: need("--work"), out: need("--out"), pick: Int(flags["--pick"] ?? "6") ?? 6)
case "profile":
    guard !free.isEmpty else { fail("profile needs folders") }
    profile(free, start: need("--start"), plainFile: need("--plain"), data: need("--data"), out: need("--out"), sheet: flags["--sheet"])
case "mesh":
    guard !free.isEmpty else { fail("mesh takes OBJ files") }
    fitMesh(free, plainFile: need("--plain"), data: need("--data"), out: need("--out"), cloudOut: flags["--cloud"], wrappedOut: flags["--wrapped"], expressions: switches.contains("--expressions"), rounds: Int(flags["--rounds"] ?? "24") ?? 24, table: flags["--table"].map { Table($0) }, marksOut: flags["--marks"])
case "cloud":
    guard free.count == 1 else { fail("cloud takes one points file") }
    writeCloud(free[0], out: need("--out"), count: Int(flags["--count"] ?? "300000") ?? 300_000, seed: UInt64(flags["--seed"] ?? "1") ?? 1)
case "check":
    guard !free.isEmpty else { fail("check takes OBJ files") }
    check(free, plainFile: need("--plain"), data: need("--data"), table: flags["--table"].map { Table($0) }, atlasFile: need("--atlas"),
        truthFile: flags["--truth"], gapFile: flags["--gap"], yardstickFile: flags["--yardstick"], starts: Int(flags["--starts"] ?? "7") ?? 7, seed: UInt64(flags["--seed"] ?? "1") ?? 1,
        stages: Set((flags["--stages"] ?? "held,starts").split(separator: ",").map(String.init)), expressions: switches.contains("--expressions"),
        rounds: Int(flags["--rounds"] ?? "24") ?? 24, heldMark: flags["--held-mark"].flatMap { Double($0) }, markShare: Double(flags["--mark-share"] ?? "0.35") ?? 0.35, stepRounds: Int(flags["--step-rounds"] ?? "60") ?? 60)
default:
    fail("unknown command \(command)")
}
