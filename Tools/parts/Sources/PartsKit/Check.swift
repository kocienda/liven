import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The contour check: is the maquette the shape that was traced?
///
/// Two things are checked, and either fails the check.
///
/// **Coverage.** Every curve of every contour file is read by `contours.spec` or set aside there with a reason,
/// and every list `contours.spec` writes is named somewhere in the member's formulas or its `cage.spec`. This is
/// the check that a traced contour was not simply left unused.
///
/// **Stray.** For each curve `views.spec` names as an edge, a line the model shows against the ground in that
/// view's still (an outline, or a hole seen through), the traced points are laid over the still and moved and
/// scaled a little to fit, and how far they then stand from the model's edge is read, in the contour's own unit.
/// The fit takes out the crop's placing, so what is left is shape.
///
/// `views.spec`:
///
///     ground <#rrggbb>                                the still's ground, which is not the model
///     view <view> <origin x> <origin y> <unit x> <unit y>   where the contour's origin and unit fall on the still, px
///     edge <view> <curve> [<curve> …]                 curves the model shows as an edge in that view
///     bound <mean> <most>                             the stray allowed, in units (0.04 and 0.10 unless said)
public struct ContourCheck {
    public struct Reading {
        public var view: String
        public var curve: String
        public var mean: Double
        public var most: Double
        public var ok: Bool
    }

    public var problems: [String] = []
    public var readings: [Reading] = []
    public var notes: [String] = []
    public var passed: Bool { problems.isEmpty && readings.allSatisfy(\.ok) }

    struct View {
        var origin: (x: Double, y: Double)
        var unit: (x: Double, y: Double)
        var edges: [String] = []
    }

    public init(part: String, files: PartFiles) throws {
        try coverage(files: files)
        guard let spec = try? String(contentsOfFile: files.viewsSpec, encoding: .utf8) else {
            problems.append("no \(files.viewsSpec): it says which curves the model shows as an edge in each view")
            return
        }
        var ground: (Double, Double, Double)?
        var views: [String: View] = [:]
        var order: [String] = []
        var bound = (mean: 0.04, most: 0.10)
        for (number, raw) in spec.components(separatedBy: "\n").enumerated() {
            let words = raw.split(separator: " ").map(String.init)
            let place = "\(files.viewsSpec):\(number + 1)"
            guard let head = words.first, !head.hasPrefix("#") else { continue }
            switch head {
            case "ground":
                guard words.count == 2, let color = Self.color(words[1]) else { throw PartsError("\(place): `ground <#rrggbb>`") }
                ground = color
            case "view":
                let numbers = words.dropFirst(2).compactMap(Double.init)
                guard words.count == 6, numbers.count == 4 else {
                    throw PartsError("\(place): `view <view> <origin x> <origin y> <unit x> <unit y>`")
                }
                views[words[1]] = View(origin: (numbers[0], numbers[1]), unit: (numbers[2], numbers[3]))
                order.append(words[1])
            case "edge":
                guard words.count >= 3, views[words[1]] != nil else { throw PartsError("\(place): `edge <view> <curve> …`, after its view") }
                views[words[1]]?.edges += words[2...]
            case "bound":
                let numbers = words.dropFirst().compactMap(Double.init)
                guard numbers.count == 2 else { throw PartsError("\(place): `bound <mean> <most>`") }
                bound = (numbers[0], numbers[1])
            default:
                throw PartsError("\(place): a line is `ground`, `view`, `edge` or `bound`")
            }
        }
        guard let ground else { throw PartsError("\(files.viewsSpec): wants a `ground` line") }
        for name in order {
            guard let view = views[name] else { continue }
            if view.edges.isEmpty {
                notes.append("\(name): no curve is an edge in this view, so its shape is not checked here")
                continue
            }
            let still = "\(files.stills)/\(name).png"
            guard let picture = Picture(path: still) else {
                problems.append("no still \(still): draw it with `sh \(files.folder)/draw.sh`")
                continue
            }
            let contourPath = "\(files.contours)/\(name).txt"
            guard let text = try? String(contentsOfFile: contourPath, encoding: .utf8) else {
                problems.append("no contour file \(contourPath)")
                continue
            }
            let file = try ContourFile(text: text, file: contourPath)
            let edge = picture.edge(ground: ground)
            guard edge.count > 20 else {
                problems.append("\(still): the model shows no edge against the ground")
                continue
            }
            var curves: [(String, [(x: Double, y: Double)])] = []
            for curve in view.edges { curves.append((curve, try file.curve(curve, file: contourPath).points)) }
            let fit = Self.fit(points: curves.flatMap(\.1), to: edge, view: view)
            notes.append(String(
                format: "%@: fitted at origin %.0f %.0f, unit %.0f %.0f", name, fit.origin.x, fit.origin.y, fit.unit.x,
                fit.unit.y))
            var marks: [(x: Double, y: Double)] = []
            for (curve, points) in curves {
                var sum = 0.0, most = 0.0
                for point in points {
                    let placed = (x: fit.origin.x + point.x * fit.unit.x, y: fit.origin.y + point.y * fit.unit.y)
                    marks.append(placed)
                    let near = Self.nearest(placed, in: edge)
                    let stray = hypot((near.x - placed.x) / fit.unit.x, (near.y - placed.y) / fit.unit.y)
                    sum += stray
                    most = max(most, stray)
                }
                let mean = sum / Double(max(points.count, 1))
                readings.append(Reading(
                    view: name, curve: curve, mean: mean, most: most, ok: mean <= bound.mean && most <= bound.most))
            }
            picture.write(marking: marks, to: "\(files.scratch)/check-\(name).png")
        }
        notes.append(String(format: "bound: mean %.3f, most %.3f, in each contour's unit", bound.mean, bound.most))
    }

    /// Every traced curve is read or set aside, and every list written is used.
    mutating func coverage(files: PartFiles) throws {
        guard let spec = try? String(contentsOfFile: files.contoursSpec, encoding: .utf8) else {
            problems.append("no \(files.contoursSpec)")
            return
        }
        var read: Set<String> = []
        var lists: [String] = []
        for (number, raw) in spec.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let words = line.split(separator: " ").map(String.init)
            if words[0] == "unused" {
                guard words.count >= 4 else {
                    throw PartsError("\(files.contoursSpec):\(number + 1): `unused <view> <curve> <why>`")
                }
                read.insert("\(words[1])/\(words[2])")
                continue
            }
            let list = try ListSpec(line: line, place: "\(files.contoursSpec):\(number + 1)")
            lists.append(list.name)
            switch list.form {
            case .raw(let curve): read.insert("\(list.view)/\(curve)")
            case .by(_, _, _, _, let curves): curves.forEach { read.insert("\(list.view)/\($0)") }
            }
        }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: files.contours)) ?? []
        for name in names.sorted() where name.hasSuffix(".txt") {
            let path = "\(files.contours)/\(name)"
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            let view = String(name.dropLast(4))
            for curve in try ContourFile(text: text, file: path).curves where !read.contains("\(view)/\(curve.name)") {
                problems.append("\(path): the curve `\(curve.name)` is read by nothing; read it in \(files.contoursSpec), or set it aside there with `unused \(view) \(curve.name) <why>`")
            }
        }
        var uses = (try? String(contentsOfFile: files.cageSpec, encoding: .utf8)) ?? ""
        if let member = try? String(contentsOfFile: files.member, encoding: .utf8) {
            let lines = member.components(separatedBy: "\n")
            let first = lines.firstIndex(of: ContourLists.begin) ?? lines.count
            let last = lines.firstIndex(of: ContourLists.end) ?? lines.count
            uses += lines[..<first].joined(separator: "\n") + lines[min(last, lines.count)...].joined(separator: "\n")
        }
        for list in lists where !Self.names(list, in: uses) {
            problems.append("the list `\(list)` is written into \(files.member) and no formula reads it")
        }
    }

    static func names(_ name: String, in text: String) -> Bool {
        var from = text.startIndex
        let word = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        while let found = text.range(of: name, range: from..<text.endIndex) {
            let before = found.lowerBound > text.startIndex ? text[text.index(before: found.lowerBound)].unicodeScalars.first : nil
            let after = found.upperBound < text.endIndex ? text[found.upperBound].unicodeScalars.first : nil
            if !(before.map(word.contains) ?? false), !(after.map(word.contains) ?? false) { return true }
            from = found.upperBound
        }
        return false
    }

    static func color(_ hex: String) -> (Double, Double, Double)? {
        guard hex.hasPrefix("#"), hex.count == 7, let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        return (Double(value >> 16 & 255), Double(value >> 8 & 255), Double(value & 255))
    }

    static func nearest(_ point: (x: Double, y: Double), in edge: [(x: Double, y: Double)]) -> (x: Double, y: Double) {
        var best = edge[0], least = Double.infinity
        for candidate in edge {
            let d = (candidate.x - point.x) * (candidate.x - point.x) + (candidate.y - point.y) * (candidate.y - point.y)
            if d < least { least = d; best = candidate }
        }
        return best
    }

    /// The origin and unit that lay the points nearest the edge, started from the view's own and held within a
    /// fifth of its unit either way: each round pairs every point with its nearest edge pixel and solves each axis.
    static func fit(points: [(x: Double, y: Double)], to edge: [(x: Double, y: Double)], view: View) -> View {
        var now = view
        for _ in 0..<40 {
            let targets = points.map { nearest((now.origin.x + $0.x * now.unit.x, now.origin.y + $0.y * now.unit.y), in: edge) }
            func solve(_ source: [Double], _ target: [Double], unit: Double) -> (origin: Double, unit: Double) {
                let n = Double(source.count)
                let ms = source.reduce(0, +) / n, mt = target.reduce(0, +) / n
                let spread = source.reduce(0) { $0 + ($1 - ms) * ($1 - ms) }
                var scale = unit
                if spread > 1e-6 {
                    scale = zip(source, target).reduce(0) { $0 + ($1.0 - ms) * ($1.1 - mt) } / spread
                    scale = min(max(scale, unit * 0.8), unit * 1.2)
                }
                return (mt - scale * ms, scale)
            }
            let x = solve(points.map(\.x), targets.map(\.x), unit: view.unit.x)
            let y = solve(points.map(\.y), targets.map(\.y), unit: view.unit.y)
            now.origin = (x.origin, y.origin)
            now.unit = (x.unit, y.unit)
        }
        return now
    }

    public func report() -> [String] {
        var out = problems.map { "FAIL \($0)" }
        for reading in readings {
            out.append(String(
                format: "%@ %@ %@: mean %.3f, most %.3f", reading.ok ? "ok  " : "FAIL", reading.view, reading.curve,
                reading.mean, reading.most))
        }
        return out + notes.map { "     \($0)" }
    }
}

/// A still read as pixels.
struct Picture {
    var width: Int
    var height: Int
    var bytes: [UInt8]

    init?(path: String) {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        width = image.width
        height = image.height
        bytes = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }

    func isModel(_ x: Int, _ y: Int, ground: (Double, Double, Double)) -> Bool {
        let at = (y * width + x) * 4
        let far = abs(Double(bytes[at]) - ground.0) + abs(Double(bytes[at + 1]) - ground.1) + abs(Double(bytes[at + 2]) - ground.2)
        return far > 36
    }

    /// The model's pixels that touch the ground: its outline and the rims of its holes.
    func edge(ground: (Double, Double, Double)) -> [(x: Double, y: Double)] {
        var out: [(x: Double, y: Double)] = []
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) where isModel(x, y, ground: ground) {
                if !isModel(x - 1, y, ground: ground) || !isModel(x + 1, y, ground: ground)
                    || !isModel(x, y - 1, ground: ground) || !isModel(x, y + 1, ground: ground) {
                    out.append((Double(x), Double(y)))
                }
            }
        }
        return out
    }

    /// The still again with the fitted points marked, for the eye.
    func write(marking points: [(x: Double, y: Double)], to path: String) {
        var copy = bytes
        for point in points {
            for dy in -3...3 {
                for dx in -3...3 where abs(dx) + abs(dy) <= 4 {
                    let x = Int(point.x) + dx, y = Int(point.y) + dy
                    guard x >= 0, y >= 0, x < width, y < height else { continue }
                    let at = (y * width + x) * 4
                    (copy[at], copy[at + 1], copy[at + 2], copy[at + 3]) = (255, 235, 0, 255)
                }
            }
        }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: &copy, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let image = context.makeImage(),
            let destination = CGImageDestinationCreateWithURL(
                URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
    }
}
