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
///     inside <#rrggbb>                                the color a hole shows of the model's inside, not the model either
///     view <view> <origin x> <origin y> <unit x> <unit y>   where the contour's origin and unit fall on the still, px
///     edge <view> <curve> [<curve> …]                 curves the model shows as an edge in that view
///     bound <mean> <most>                             the stray allowed, in units (0.04 and 0.10 unless said; 0.08 and 0.20 at most)
///
/// A still may show only part of a curve: points that fall off the picture are left out, and a curve with fewer
/// than half its points on the picture fails. The fit may move the origin a quarter of a unit and change the unit
/// by a fifth, no more, and changes it by one factor both ways, so a model whose proportions differ from the trace,
/// wider and no taller, fails and is not fitted away. A curve marked `closed` is a hole: it is read both ways, the
/// trace to the model's rim and the rim back to the trace, so a hole that is too large fails as one that is misplaced
/// does. `CheckMutantsTests` holds the check to this: the traced shape passes and each copy of it bent past the bound
/// is refused.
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

    public init(method files: CageGridMethod) throws {
        try coverage(files: files)
        guard let spec = try? String(contentsOfFile: files.viewsSpec, encoding: .utf8) else {
            problems.append("no \(files.viewsSpec): it says which curves the model shows as an edge in each view")
            return
        }
        var ground: (Double, Double, Double)?
        var inside: (Double, Double, Double)?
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
            case "inside":
                guard words.count == 2, let color = Self.color(words[1]) else { throw PartsError("\(place): `inside <#rrggbb>`") }
                inside = color
            case "view":
                let numbers = words.dropFirst(2).compactMap(Double.init)
                guard words.count == 6, numbers.count == 4 else {
                    throw PartsError("\(place): `view <view> <origin x> <origin y> <unit x> <unit y>`")
                }
                guard files.subject.views.contains(words[1]) else {
                    throw PartsError("\(place): `\(words[1])` is no view \(files.subject.spec) declares")
                }
                views[words[1]] = View(origin: (numbers[0], numbers[1]), unit: (numbers[2], numbers[3]))
                order.append(words[1])
            case "edge":
                guard words.count >= 3, views[words[1]] != nil else { throw PartsError("\(place): `edge <view> <curve> …`, after its view") }
                views[words[1]]?.edges += words[2...]
            case "bound":
                let numbers = words.dropFirst().compactMap(Double.init)
                guard numbers.count == 2 else { throw PartsError("\(place): `bound <mean> <most>`") }
                guard numbers[0] <= 0.08, numbers[1] <= 0.20 else {
                    throw PartsError("\(place): a bound looser than mean 0.08, most 0.20 is no check; mend the maquette")
                }
                bound = (numbers[0], numbers[1])
            default:
                throw PartsError("\(place): a line is `ground`, `inside`, `view`, `edge` or `bound`")
            }
        }
        guard let ground else { throw PartsError("\(files.viewsSpec): wants a `ground` line") }
        for view in files.subject.views where views[view] == nil {
            problems.append("\(files.viewsSpec): the declared view `\(view)` has no `view` line")
        }
        let stale = files.staleStills()
        for view in stale {
            problems.append("\(files.still(view)) is missing or older than \(files.member) or \(files.movie(view)): draw it again with `just parts sheet \(files.subject.name)`")
        }
        // A still older than what it should show is not read at all: a fit to it would check the model as it was.
        if !stale.isEmpty { return }
        for name in order {
            guard let view = views[name] else { continue }
            if view.edges.isEmpty {
                notes.append("\(name): no curve is an edge in this view, so its shape is not checked here")
                continue
            }
            let still = files.still(name)
            guard let picture = Picture(path: still) else {
                problems.append("no still \(still): draw it with `just parts sheet \(files.subject.name)`")
                continue
            }
            let contourPath = "\(files.contours)/\(name).txt"
            guard let text = try? String(contentsOfFile: contourPath, encoding: .utf8) else {
                problems.append("no contour file \(contourPath)")
                continue
            }
            let file = try ContourFile(text: text, file: contourPath)
            let edge = picture.edge(not: [ground] + (inside.map { [$0] } ?? []))
            guard edge.count > 20 else {
                problems.append("\(still): the model shows no edge against the ground")
                continue
            }
            var curves: [(String, [(x: Double, y: Double)])] = []
            var closed: Set<String> = []
            for curve in view.edges {
                let read = try file.curve(curve, file: contourPath)
                curves.append((curve, read.points))
                if read.marks.contains("closed") { closed.insert(curve) }
            }
            let size = (Double(picture.width), Double(picture.height))
            let fit = Self.fit(points: curves.flatMap(\.1), to: edge, view: view, size: size)
            notes.append(String(
                format: "%@: fitted at origin %.0f %.0f, unit %.0f %.0f", name, fit.origin.x, fit.origin.y, fit.unit.x,
                fit.unit.y))
            var marks: [(x: Double, y: Double)] = []
            for (curve, points) in curves {
                var sum = 0.0, most = 0.0, count = 0
                for point in points {
                    let placed = (x: fit.origin.x + point.x * fit.unit.x, y: fit.origin.y + point.y * fit.unit.y)
                    guard Self.shows(placed, size: size) else { continue }
                    count += 1
                    marks.append(placed)
                    let near = Self.nearest(placed, in: edge)
                    let stray = hypot((near.x - placed.x) / fit.unit.x, (near.y - placed.y) / fit.unit.y)
                    sum += stray
                    most = max(most, stray)
                }
                if count * 2 < points.count {
                    problems.append("\(name) \(curve): only \(count) of its \(points.count) points fall on \(still)")
                    continue
                }
                let mean = sum / Double(max(count, 1))
                if closed.contains(curve) {
                    let placed = points.map { (x: fit.origin.x + $0.x * fit.unit.x, y: fit.origin.y + $0.y * fit.unit.y) }
                    guard let rim = picture.rim(around: placed, not: [ground] + (inside.map { [$0] } ?? [])) else {
                        problems.append("\(name) \(curve): the model shows no closed hole where the trace has one")
                        continue
                    }
                    for pixel in rim {
                        let stray = Self.distance(pixel, to: placed) / abs(fit.unit.x)
                        most = max(most, stray)
                    }
                }
                readings.append(Reading(
                    view: name, curve: curve, mean: mean, most: most, ok: mean <= bound.mean && most <= bound.most))
            }
            picture.write(marking: marks, to: "\(files.scratch)/check-\(name).png")
        }
        notes.append(String(format: "bound: mean %.3f, most %.3f, in each contour's unit", bound.mean, bound.most))
    }

    /// Every traced curve is read or set aside, and every list written is used.
    mutating func coverage(files: CageGridMethod) throws {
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

    /// How far a point stands from a closed line through the given points.
    static func distance(_ p: (x: Double, y: Double), to line: [(x: Double, y: Double)]) -> Double {
        var least = Double.infinity
        for k in line.indices {
            let a = line[k], b = line[(k + 1) % line.count]
            let dx = b.x - a.x, dy = b.y - a.y
            let length = dx * dx + dy * dy
            let s = length > 0 ? min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / length, 0), 1) : 0
            least = min(least, hypot(p.x - (a.x + s * dx), p.y - (a.y + s * dy)))
        }
        return least
    }

    static func shows(_ point: (x: Double, y: Double), size: (Double, Double)) -> Bool {
        point.x >= 8 && point.y >= 8 && point.x <= size.0 - 8 && point.y <= size.1 - 8
    }

    /// The origin and unit that lay the points nearest the edge, started from the view's own: each round pairs every
    /// point with its nearest edge pixel and solves for where the origin falls and one factor on the view's unit,
    /// the same across and down, held within a fifth either way, until a round moves nothing. One factor and not
    /// one an axis: a crop is larger or smaller, never wider and no taller, and a factor an axis fits a model of the
    /// wrong proportions onto its trace.
    static func fit(
        points all: [(x: Double, y: Double)], to edge: [(x: Double, y: Double)], view: View, size: (Double, Double)
    ) -> View {
        var now = view
        for _ in 0..<200 {
            let points = all.filter { shows((now.origin.x + $0.x * now.unit.x, now.origin.y + $0.y * now.unit.y), size: size) }
            guard points.count >= 3 else { break }
            let targets = points.map { nearest((now.origin.x + $0.x * now.unit.x, now.origin.y + $0.y * now.unit.y), in: edge) }
            let n = Double(points.count)
            // The points as the view's own unit lays them, about their middle, against the pixels they met.
            let sx = points.map { $0.x * view.unit.x }, sy = points.map { $0.y * view.unit.y }
            let msx = sx.reduce(0, +) / n, msy = sy.reduce(0, +) / n
            let mtx = targets.map(\.x).reduce(0, +) / n, mty = targets.map(\.y).reduce(0, +) / n
            var spread = 0.0, along = 0.0
            for k in points.indices {
                spread += (sx[k] - msx) * (sx[k] - msx) + (sy[k] - msy) * (sy[k] - msy)
                along += (sx[k] - msx) * (targets[k].x - mtx) + (sy[k] - msy) * (targets[k].y - mty)
            }
            let factor = spread > 1e-6 ? min(max(along / spread, 0.8), 1.2) : 1
            let next = View(
                origin: (
                    min(max(mtx - factor * msx, view.origin.x - abs(view.unit.x) / 4), view.origin.x + abs(view.unit.x) / 4),
                    min(max(mty - factor * msy, view.origin.y - abs(view.unit.y) / 4), view.origin.y + abs(view.unit.y) / 4)),
                unit: (factor * view.unit.x, factor * view.unit.y))
            let moved = abs(next.origin.x - now.origin.x) + abs(next.origin.y - now.origin.y)
                + abs(next.unit.x - now.unit.x) + abs(next.unit.y - now.unit.y)
            now.origin = next.origin
            now.unit = next.unit
            if moved < 0.01 { break }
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

    func isModel(_ x: Int, _ y: Int, not grounds: [(Double, Double, Double)]) -> Bool {
        let at = (y * width + x) * 4
        return grounds.allSatisfy { ground in
            abs(Double(bytes[at]) - ground.0) + abs(Double(bytes[at + 1]) - ground.1) + abs(Double(bytes[at + 2]) - ground.2) > 36
        }
    }

    /// The model's pixels that touch the ground: its outline and the rims of its holes.
    func edge(not ground: [(Double, Double, Double)]) -> [(x: Double, y: Double)] {
        var out: [(x: Double, y: Double)] = []
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) where isModel(x, y, not: ground) {
                if !isModel(x - 1, y, not: ground) || !isModel(x + 1, y, not: ground)
                    || !isModel(x, y - 1, not: ground) || !isModel(x, y + 1, not: ground) {
                    out.append((Double(x), Double(y)))
                }
            }
        }
        return out
    }

    /// The rim of the hole a closed line lies over: the ground reached from the line's middle, where it touches the
    /// model. Nil where the middle is on the model, or the ground there runs out to the picture's edge and so is
    /// no hole.
    func rim(around line: [(x: Double, y: Double)], not ground: [(Double, Double, Double)]) -> [(x: Double, y: Double)]? {
        let cx = Int(line.map(\.x).reduce(0, +) / Double(line.count)), cy = Int(line.map(\.y).reduce(0, +) / Double(line.count))
        guard cx > 0, cy > 0, cx < width - 1, cy < height - 1, !isModel(cx, cy, not: ground) else { return nil }
        var seen = [Bool](repeating: false, count: width * height)
        var stack = [(cx, cy)]
        seen[cy * width + cx] = true
        var out: [(x: Double, y: Double)] = []
        while let (x, y) = stack.popLast() {
            if x == 0 || y == 0 || x == width - 1 || y == height - 1 { return nil }
            var touches = false
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
                if isModel(nx, ny, not: ground) { touches = true; continue }
                if !seen[ny * width + nx] { seen[ny * width + nx] = true; stack.append((nx, ny)) }
            }
            if touches { out.append((Double(x), Double(y))) }
        }
        return out
    }

    /// The still again with the fitted points marked, for the eye.
    func write(marking points: [(x: Double, y: Double)], to path: String) {
        write(marking: [(points, (255, 235, 0))], to: path)
    }

    /// The still again with each group of points marked in its color.
    func write(marking groups: [([(x: Double, y: Double)], (UInt8, UInt8, UInt8))], to path: String) {
        var copy = bytes
        for (points, color) in groups {
            for point in points {
                for dy in -3...3 {
                    for dx in -3...3 where abs(dx) + abs(dy) <= 4 {
                        let x = Int(point.x) + dx, y = Int(point.y) + dy
                        guard x >= 0, y >= 0, x < width, y < height else { continue }
                        let at = (y * width + x) * 4
                        (copy[at], copy[at + 1], copy[at + 2], copy[at + 3]) = (color.0, color.1, color.2, 255)
                    }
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
