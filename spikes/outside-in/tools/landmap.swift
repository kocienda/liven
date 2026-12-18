// landmap: where each of Vision's face points falls on a head whose shape is known, by how the head is turned.
//
// Draws a member written by `mhhead` at each turn with Liven, reads each drawing with Vision, and casts every
// point Vision placed back onto the head's own surface, read from the `--points` file `mhhead` wrote. The 3D
// truth is known, so this says of each Vision point where on the head it sits at each angle, which points hold
// their place as the head turns and which slide, and by how much. It is the first piece of a part's yardstick
// (the spike's README, "The yardstick").
//
//   landmap <member.toml> <member.points> --liven <liven> --work <dir> --out <map.tsv>
//           [--turns -60,-30,0,30,60] [--pitches -20,0,20]
//
// The head is turned whole about its member's origin, about x by the pitch and then about y by the turn, so a
// point of the drawing is the member's point turned and scaled: x right, y up, z toward the viewer. A pitch
// above 0 nods the face down. The map is one line a point a view:
//
//   turn  pitch  region  index  px  py  hit  x  y  z  vertex
//
// `px`, `py` the point on the drawing from its top left, `hit` 1 where a ray through it met the head, `x y z`
// the place met in the member's space at rest, `vertex` MakeHuman's index of the skin's point nearest that place.
// An eye's ball, an `s` line of the points file, is cast with the skin, so a ray through an eye's opening meets
// the ball and its nearest skin point is on the lid's edge. Each view's line also says the pose Vision read.

import CoreGraphics
import Foundation
import ImageIO
import Vision

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("landmap: \(words)\n".utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 2 else {
    fail("usage: landmap <member.toml> <member.points> --liven <liven> --work <dir> --out <map.tsv> [--turns a,b,…]")
}
let memberFile = arguments.removeFirst()
let pointsFile = arguments.removeFirst()
var liven = ""
var work = ""
var out = ""
var turns: [Double] = [-60, -30, 0, 30, 60]
var pitches: [Double] = [0]
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    switch flag {
    case "--liven": liven = value
    case "--work": work = value
    case "--out": out = value
    case "--turns": turns = value.split(separator: ",").compactMap { Double($0) }
    case "--pitches": pitches = value.split(separator: ",").compactMap { Double($0) }
    default: fail("unknown flag \(flag)")
    }
}
guard !liven.isEmpty, !work.isEmpty, !out.isEmpty else { fail("--liven, --work and --out are required") }

// The head at rest.
guard let text = try? String(contentsOfFile: pointsFile, encoding: .utf8) else { fail("cannot read \(pointsFile)") }
var places: [Int: [Double]] = [:]
var faces: [[Int]] = []
var balls: [[Double]] = []
for line in text.split(separator: "\n") {
    let words = line.split(separator: " ")
    if words.first == "s", words.count == 5 { balls.append(words[1...].compactMap { Double($0) }) }
    if words.first == "v", words.count == 5, let index = Int(words[1]) {
        places[index] = words[2...].compactMap { Double($0) }
    } else if words.first == "f" {
        faces.append(words.dropFirst().compactMap { Int($0) })
    }
}
guard !places.isEmpty, !faces.isEmpty else { fail("\(pointsFile) holds no head") }
var triangles: [[Int]] = []
for face in faces where face.count >= 3 {
    for corner in 1..<(face.count - 1) { triangles.append([face[0], face[corner], face[corner + 1]]) }
}

// The drawing: the member 240 tall drawn `size` tall, its origin at `at`.
let side = 800
let size = 640.0
let scale = size / 240
let at = (x: 400.0, y: 350.0)
let name = URL(fileURLWithPath: memberFile).deletingPathExtension().lastPathComponent
let manager = FileManager.default
try? manager.createDirectory(atPath: work + "/props", withIntermediateDirectories: true)
try? manager.removeItem(atPath: work + "/props/\(name).toml")
do { try manager.copyItem(atPath: memberFile, toPath: work + "/props/\(name).toml") } catch {
    fail("cannot copy \(memberFile) into \(work)/props")
}

/// A member's point turned about x by the pitch and then about y by the turn, and the reverse.
func turned(_ p: [Double], turn: Double, pitch: Double) -> [Double] {
    let a = pitch * .pi / 180, b = turn * .pi / 180
    let y = p[1] * cos(a) - p[2] * sin(a), z = p[1] * sin(a) + p[2] * cos(a)
    return [p[0] * cos(b) + z * sin(b), y, -p[0] * sin(b) + z * cos(b)]
}
func unturned(_ p: [Double], turn: Double, pitch: Double) -> [Double] {
    let a = pitch * .pi / 180, b = turn * .pi / 180
    let x = p[0] * cos(b) - p[2] * sin(b), z = p[0] * sin(b) + p[2] * cos(b)
    return [x, p[1] * cos(a) + z * sin(a), -p[1] * sin(a) + z * cos(a)]
}

func drawn(turn: Double, pitch: Double) -> CGImage {
    let movie = """
        size = [\(side), \(side)]
        fps = 30
        end = 1
        [style]
        name = "neomod"
        [light]
        sky = "#cfd6dd"
        from = [-0.3, 0.3, 0.9]
        [camera]
        kind = "orthographic"
        at = [\(side / 2), \(side / 2), \(side * 20)]
        lens = 720
        [[shape]]
        cast-member = "\(name)"
        at = [\(at.x), \(at.y)]
        size = \(size)
        turn = [\(pitch), \(turn), 0]

        """
    let moviePath = work + "/landmap.liven"
    let picture = work + "/landmap-\(Int(turn))-\(Int(pitch)).png"
    do { try movie.write(toFile: moviePath, atomically: true, encoding: .utf8) } catch { fail("cannot write \(moviePath)") }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: liven)
    process.arguments = ["still", moviePath, "--at", "0", "--out", picture]
    process.standardOutput = FileHandle.nullDevice
    do { try process.run() } catch { fail("cannot run \(liven)") }
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { fail("liven could not draw the head at turn \(turn)") }
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: picture) as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { fail("cannot read \(picture)") }
    return image
}

/// The head as the drawing sees it at a turn: which triangle is nearest the viewer at each pixel.
struct Seen {
    var triangle: [Int32]
    var depth: [Double]
    var screen: [Int: (x: Double, y: Double, depth: Double)]
    var turn: Double
    var pitch: Double
}

func seen(turn: Double, pitch: Double) -> Seen {
    var screen: [Int: (x: Double, y: Double, depth: Double)] = [:]
    for (index, place) in places {
        let now = turned(place, turn: turn, pitch: pitch)
        screen[index] = (at.x + scale * now[0], at.y - scale * now[1], now[2])
    }
    var nearest = [Int32](repeating: -1, count: side * side)
    var depths = [Double](repeating: -.infinity, count: side * side)
    for (number, triangle) in triangles.enumerated() {
        guard let a = screen[triangle[0]], let b = screen[triangle[1]], let c = screen[triangle[2]] else { continue }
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
                if depth > depths[row * side + column] {
                    depths[row * side + column] = depth
                    nearest[row * side + column] = Int32(number)
                }
            }
        }
    }
    // Each eye's ball, where it stands nearer than the skin: marked by a number below -1.
    for (number, ball) in balls.enumerated() {
        let middle = turned(Array(ball[0..<3]), turn: turn, pitch: pitch)
        let x = at.x + scale * middle[0], y = at.y - scale * middle[1], reach = scale * ball[3]
        guard x - reach < Double(side), y - reach < Double(side), x + reach >= 0, y + reach >= 0 else { continue }
        for row in max(0, Int(y - reach))...min(side - 1, Int(y + reach)) {
            for column in max(0, Int(x - reach))...min(side - 1, Int(x + reach)) {
                let dx = (Double(column) + 0.5 - x) / scale, dy = (Double(row) + 0.5 - y) / scale
                let inside = ball[3] * ball[3] - dx * dx - dy * dy
                guard inside > 0 else { continue }
                let depth = middle[2] + inside.squareRoot()
                if depth > depths[row * side + column] {
                    depths[row * side + column] = depth
                    nearest[row * side + column] = Int32(-2 - number)
                }
            }
        }
    }
    return Seen(triangle: nearest, depth: depths, screen: screen, turn: turn, pitch: pitch)
}

/// The skin's point nearest a place.
func nearestPoint(_ place: [Double]) -> Int {
    var best = (index: -1, distance: Double.infinity)
    for (index, other) in places {
        let d = (0..<3).reduce(0.0) { $0 + (other[$1] - place[$1]) * (other[$1] - place[$1]) }
        if d < best.distance { best = (index, d) }
    }
    return best.index
}

/// The place on the head at rest that a point of the drawing shows, and the nearest corner of the face met.
func cast(_ seen: Seen, x: Double, y: Double) -> (place: [Double], vertex: Int)? {
    let column = Int(x), row = Int(y)
    guard column >= 0, column < side, row >= 0, row < side else { return nil }
    let number = seen.triangle[row * side + column]
    if number <= -2 {
        // On an eye's ball: the place is where the ray meets it.
        let place = unturned([(x - at.x) / scale, (at.y - y) / scale, seen.depth[row * side + column]], turn: seen.turn, pitch: seen.pitch)
        return (place, nearestPoint(place))
    }
    guard number >= 0 else { return nil }
    let triangle = triangles[Int(number)]
    let a = seen.screen[triangle[0]]!, b = seen.screen[triangle[1]]!, c = seen.screen[triangle[2]]!
    let area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
    let u = ((b.x - x) * (c.y - y) - (c.x - x) * (b.y - y)) / area
    let v = ((c.x - x) * (a.y - y) - (a.x - x) * (c.y - y)) / area
    let weights = [u, v, 1 - u - v]
    var place = [0.0, 0.0, 0.0]
    for corner in 0..<3 { for axis in 0..<3 { place[axis] += weights[corner] * places[triangle[corner]]![axis] } }
    return (place, nearestPoint(place))
}

/// How much of the drawing's head the cast head covers, and the reverse: the check that the two agree.
func agreement(_ image: CGImage, _ seen: Seen) -> (drawn: Int, both: Int, cast: Int) {
    var bytes = [UInt8](repeating: 0, count: side * side * 4)
    let context = CGContext(
        data: &bytes, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    let ground = Array(bytes[0..<3])
    var counts = (drawn: 0, both: 0, cast: 0)
    for pixel in 0..<(side * side) {
        let differs = (0..<3).contains { abs(Int(bytes[pixel * 4 + $0]) - Int(ground[$0])) > 24 }
        let covered = seen.triangle[pixel] >= 0
        if differs { counts.drawn += 1 }
        if covered { counts.cast += 1 }
        if differs && covered { counts.both += 1 }
    }
    return counts
}

struct Row {
    var turn: Double, pitch: Double, region: String, index: Int, x: Double, y: Double
    var place: [Double]?
    var vertex: Int?
}
var rows: [Row] = []

for pitch in pitches { for turn in turns {
    let image = drawn(turn: turn, pitch: pitch)
    let head = seen(turn: turn, pitch: pitch)
    let counts = agreement(image, head)
    let union = counts.drawn + counts.cast - counts.both
    let request = VNDetectFaceLandmarksRequest()
    request.revision = VNDetectFaceLandmarksRequestRevision3
    do { try VNImageRequestHandler(cgImage: image).perform([request]) } catch {
        fail("Vision refused the drawing at turn \(turn): \(error.localizedDescription)")
    }
    guard let face = request.results?.first, let marks = face.landmarks else {
        print(String(format: "turn %4.0f  no face read; drawing and cast head agree over %.3f", turn, Double(counts.both) / Double(max(union, 1))))
        continue
    }
    let regions: [(String, VNFaceLandmarkRegion2D?)] = [
        ("contour", marks.faceContour), ("left-eye", marks.leftEye), ("right-eye", marks.rightEye),
        ("left-brow", marks.leftEyebrow), ("right-brow", marks.rightEyebrow), ("nose", marks.nose),
        ("nose-crest", marks.noseCrest), ("median", marks.medianLine), ("outer-lips", marks.outerLips),
        ("inner-lips", marks.innerLips), ("left-pupil", marks.leftPupil), ("right-pupil", marks.rightPupil),
    ]
    var met = 0, all = 0
    for (region, found) in regions {
        guard let found else { continue }
        for (index, point) in found.pointsInImage(imageSize: CGSize(width: side, height: side)).enumerated() {
            let x = Double(point.x), y = Double(side) - Double(point.y)
            let hit = cast(head, x: x, y: y)
            all += 1
            if hit != nil { met += 1 }
            rows.append(Row(turn: turn, pitch: pitch, region: region, index: index, x: x, y: y, place: hit?.place, vertex: hit?.vertex))
        }
    }
    func degrees(_ value: NSNumber?) -> Double { (value?.doubleValue ?? .nan) * 180 / .pi }
    print(String(
        format: "turn %4.0f pitch %4.0f  confidence %.2f  %d of %d points on the head; agree %.3f; Vision's yaw %6.1f pitch %6.1f roll %6.1f",
        turn, pitch, face.confidence, met, all, Double(counts.both) / Double(max(union, 1)),
        degrees(face.yaw), degrees(face.pitch), degrees(face.roll)))
} }

var table = "turn\tpitch\tregion\tindex\tpx\tpy\thit\tx\ty\tz\tvertex\n"
for row in rows {
    let place = row.place.map { $0.map { String(format: "%.2f", $0) }.joined(separator: "\t") } ?? "\t\t"
    table += String(format: "%.0f\t%.0f\t%@\t%d\t%.1f\t%.1f\t%d\t", row.turn, row.pitch, row.region, row.index, row.x, row.y, row.place == nil ? 0 : 1)
    table += place + "\t" + (row.vertex.map(String.init) ?? "") + "\n"
}
do { try table.write(toFile: out, atomically: true, encoding: .utf8) } catch { fail("cannot write \(out)") }

// How far each region's points move over the head as it turns, against where they sit with the head face on.
// Distances are px of the member at 240 tall. A point that holds its place is a fixed place on the head; one
// that moves slides, and the map is what says where it is at each angle.
let level = rows.filter { $0.turn == 0 && $0.pitch == 0 }
if !level.isEmpty {
    print("\nslide from the head face on, px at 240 tall (mean / worst over a region's points):")
    let names = Array(Set(rows.map(\.region))).sorted()
    let others = turns.filter { $0 != 0 }
    print("region".padding(toLength: 13, withPad: " ", startingAt: 0) + others.map { String(format: "%14.0f", $0) }.joined())
    for name in names {
        var line = name.padding(toLength: 13, withPad: " ", startingAt: 0)
        for turn in others {
            var slides: [Double] = []
            for row in rows where row.turn == turn && row.pitch == 0 && row.region == name {
                guard let here = row.place,
                    let there = level.first(where: { $0.region == name && $0.index == row.index })?.place
                else { continue }
                slides.append(sqrt((0..<3).map { (here[$0] - there[$0]) * (here[$0] - there[$0]) }.reduce(0, +)))
            }
            line += slides.isEmpty
                ? "             -"
                : String(format: "%7.1f /%5.1f", slides.reduce(0, +) / Double(slides.count), slides.max()!)
        }
        print(line)
    }
}
print("\nwrote \(out), \(rows.count) rows")
