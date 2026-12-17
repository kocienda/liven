import Foundation

/// A view's traced contours, as Measure writes them: `scratch/<part>/contours/<view>.txt`. Lines starting `#` are
/// notes; a curve is a name on a line of its own (words after it, `closed` or `soft`, are marks) and then one point
/// a line, two numbers, until a blank line.
public struct ContourFile {
    public struct Curve {
        public var name: String
        public var marks: [String]
        public var points: [(x: Double, y: Double)]
    }

    public var curves: [Curve] = []

    public init(text: String, file: String) throws {
        var current: Curve?
        for (number, raw) in text.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#") { continue }
            if line.isEmpty {
                if let curve = current { curves.append(curve) }
                current = nil
                continue
            }
            let words = line.split(separator: " ").map(String.init)
            if words.count == 2, let x = Double(words[0]), let y = Double(words[1]) {
                guard current != nil else {
                    throw PartsError("\(file):\(number + 1): a point before any curve's name")
                }
                current?.points.append((x, y))
            } else {
                if let curve = current { curves.append(curve) }
                current = Curve(name: words[0], marks: Array(words.dropFirst()), points: [])
            }
        }
        if let curve = current { curves.append(curve) }
    }

    public func curve(_ name: String, file: String) throws -> Curve {
        guard let found = curves.first(where: { $0.name == name }) else {
            let names = curves.map(\.name).joined(separator: ", ")
            throw PartsError("\(file): no curve `\(name)`; it has \(names)")
        }
        return found
    }
}

public struct PartsError: Error, CustomStringConvertible {
    public var description: String
    public init(_ description: String) { self.description = description }
}

/// One list a maquette reads, as a line of its `contours.spec` asks for it.
///
///     <list> <view> by <x|y> <from> <to> <step> <curve> [<curve>]
///     <list> <view> raw <curve>
///
/// `by y` reads the curve's x at even steps of y, between its points in a straight line, and writes `[k, value]`;
/// two curves are the two sides of one form and give the mean of their distances from 0. `raw` writes the curve's
/// points as traced, `[x, y]`.
public struct ListSpec {
    public enum Form {
        case by(axis: Character, from: Double, to: Double, step: Double, curves: [String])
        case raw(curve: String)
    }

    public var name: String
    public var view: String
    public var form: Form

    public init(line: String, place: String) throws {
        let words = line.split(separator: " ").map(String.init)
        guard words.count >= 4 else { throw PartsError("\(place): too few words: \(line)") }
        name = words[0]
        view = words[1]
        switch words[2] {
        case "raw":
            guard words.count == 4 else { throw PartsError("\(place): `raw` takes one curve") }
            form = .raw(curve: words[3])
        case "by":
            guard words.count == 8 || words.count == 9, words[3] == "x" || words[3] == "y",
                  let from = Double(words[4]), let to = Double(words[5]), let step = Double(words[6]),
                  step > 0, to > from
            else { throw PartsError("\(place): `by` wants <x|y> <from> <to> <step> <curve> [<curve>]") }
            form = .by(axis: Character(words[3]), from: from, to: to, step: step, curves: Array(words[7...]))
        default:
            throw PartsError("\(place): `\(words[2])` is neither `by` nor `raw`")
        }
    }

    /// The list's value as TOML, and a note of what it is for the comment above it.
    public func value(contours: (String) throws -> (ContourFile, String)) throws -> (toml: String, note: String) {
        let (file, path) = try contours(view)
        switch form {
        case .raw(let curve):
            let points = try file.curve(curve, file: path).points
            let items = points.map { "[\(number($0.x)), \(number($0.y))]" }
            return ("[" + items.joined(separator: ", ") + "]",
                    "\(path), `\(curve)`, its \(points.count) points as traced, [x, y]")
        case .by(let axis, let from, let to, let step, let names):
            let curves = try names.map { try file.curve($0, file: path).points }
            let count = Int(((to - from) / step).rounded()) + 1
            var items: [String] = []
            for k in 0..<count {
                let key = from + Double(k) * step
                var sum = 0.0
                for (index, points) in curves.enumerated() {
                    guard let value = Self.read(points, axis: axis, at: key) else {
                        throw PartsError("\(path): `\(names[index])` does not reach \(axis) = \(number(key))")
                    }
                    sum += curves.count > 1 ? abs(value) : value
                }
                items.append("[\(k), \(number(sum / Double(curves.count)))]")
            }
            let other: Character = axis == "y" ? "x" : "y"
            let what = names.count > 1
                ? "the mean distance from 0 of `\(names.joined(separator: "` and `"))`" : "`\(names[0])`"
            return ("[" + items.joined(separator: ", ") + "]",
                    "\(path), \(what): its \(other) at \(axis) = \(number(from)) + \(number(step)) k, k to \(count - 1)")
        }
    }

    /// The curve's other coordinate where it first crosses `key` on `axis`, read between two points.
    static func read(_ points: [(x: Double, y: Double)], axis: Character, at key: Double) -> Double? {
        func k(_ p: (x: Double, y: Double)) -> Double { axis == "y" ? p.y : p.x }
        func v(_ p: (x: Double, y: Double)) -> Double { axis == "y" ? p.x : p.y }
        let slack = 1e-9
        for (a, b) in zip(points, points.dropFirst()) {
            let (ka, kb) = (k(a), k(b))
            if (key >= min(ka, kb) - slack) && (key <= max(ka, kb) + slack) {
                if abs(kb - ka) < 1e-12 { return v(a) }
                let share = min(1, max(0, (key - ka) / (kb - ka)))
                return v(a) + (v(b) - v(a)) * share
            }
        }
        return nil
    }

    func number(_ value: Double) -> String {
        let text = String(format: "%.3f", value)
        return text == "-0.000" ? "0.000" : text
    }
}

/// Writes a maquette's contour lists into its member file, between the two marker lines, from its `contours.spec`.
/// Everything between the markers is replaced; nothing else in the file is touched.
public enum ContourLists {
    public static let begin = "# CONTOURS: written by `just parts lists`, never typed"
    public static let end = "# END CONTOURS"

    public static func lines(spec: String, specPath: String, contoursFolder: String) throws -> [String] {
        var files: [String: (ContourFile, String)] = [:]
        func contours(_ view: String) throws -> (ContourFile, String) {
            if let known = files[view] { return known }
            let path = contoursFolder + "/" + view + ".txt"
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
                throw PartsError("\(specPath): no contour file \(path)")
            }
            let read = (try ContourFile(text: text, file: path), path)
            files[view] = read
            return read
        }
        var out: [String] = []
        for (number, raw) in spec.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("unused ") { continue }
            let list = try ListSpec(line: line, place: "\(specPath):\(number + 1)")
            let (toml, note) = try list.value(contours: contours)
            out.append("# \(note)")
            out.append("\(list.name) = \(toml)")
        }
        guard !out.isEmpty else { throw PartsError("\(specPath): asks for no list") }
        return out
    }

    public static func written(
        member: String, memberPath: String, lists: [String], begin: String = ContourLists.begin,
        end: String = ContourLists.end
    ) throws -> String {
        var lines = member.components(separatedBy: "\n")
        guard let first = lines.firstIndex(of: begin), let last = lines.firstIndex(of: end), first < last else {
            throw PartsError("\(memberPath): wants the two lines `\(begin)` and `\(end)`")
        }
        lines.replaceSubrange((first + 1)..<last, with: lists)
        return lines.joined(separator: "\n")
    }
}
