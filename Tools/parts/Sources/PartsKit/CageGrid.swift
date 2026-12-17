import Foundation

/// A maquette's cage written as a grid: rows of points from the middle line outward, mirrored across x, with the
/// faces that are left out for holes. `cage.spec`:
///
///     row <x> ; <y> ; <z> | <x> ; <y> ; <z> | …     one line a row, the first point on the middle line
///     hole <row> <column>                           the face whose corner nearest the grid's start is that point
///
/// Each coordinate is a formula the member's `bingo` block can work out, written through as it stands, so a point
/// reads the contour lists and the params and is not a typed number. Rows and columns count from 0. Every row has
/// the same count of points. The grid is mirrored: a point off the middle line has a twin with its x negated.
public struct CageGrid {
    public static let begin = "# CAGE: written by `just parts cage`, never typed"
    public static let end = "# END CAGE"

    var rows: [[[String]]] = []
    var holes: Set<[Int]> = []
    public private(set) var pointCount = 0
    public private(set) var faceCount = 0
    private var text: [String] = []

    public init(spec: String, specPath: String) throws {
        for (number, raw) in spec.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let place = "\(specPath):\(number + 1)"
            if line.isEmpty || line.hasPrefix("#") { continue }
            if line.hasPrefix("row ") {
                let points = line.dropFirst(4).split(separator: "|").map { point in
                    point.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
                }
                guard points.allSatisfy({ $0.count == 3 && !$0.contains("") }) else {
                    throw PartsError("\(place): each point is `<x> ; <y> ; <z>`")
                }
                if let first = rows.first, first.count != points.count {
                    throw PartsError("\(place): \(points.count) points, where the first row has \(first.count)")
                }
                rows.append(points)
            } else if line.hasPrefix("hole ") {
                let numbers = line.dropFirst(5).split(separator: " ").compactMap { Int($0) }
                guard numbers.count == 2 else { throw PartsError("\(place): `hole <row> <column>`") }
                holes.insert(numbers)
            } else {
                throw PartsError("\(place): a line is `row …` or `hole …`")
            }
        }
        guard rows.count >= 2, rows[0].count >= 2 else {
            throw PartsError("\(specPath): a grid wants two rows of two points or more")
        }
        for hole in holes where hole[0] < 0 || hole[0] >= rows.count - 1 || hole[1] < 0 || hole[1] >= rows[0].count - 1 {
            throw PartsError("\(specPath): hole \(hole[0]) \(hole[1]) names no face of the grid")
        }
        build()
    }

    func name(_ row: Int, _ column: Int, mirrored: Bool) -> String {
        column == 0 ? "r\(row)c0" : "r\(row)\(mirrored ? "m" : "c")\(column)"
    }

    private mutating func build() {
        let columns = rows[0].count
        var used: Set<String> = []
        var faces: [String] = []
        for row in 0..<(rows.count - 1) {
            for column in 0..<(columns - 1) where !holes.contains([row, column]) {
                for mirrored in [false, true] {
                    var corners = [
                        name(row, column, mirrored: mirrored), name(row + 1, column, mirrored: mirrored),
                        name(row + 1, column + 1, mirrored: mirrored), name(row, column + 1, mirrored: mirrored),
                    ]
                    if mirrored { corners.reverse() }
                    corners.forEach { used.insert($0) }
                    faces.append("[" + corners.map { "\"\($0)\"" }.joined(separator: ", ") + "]")
                }
            }
        }
        var points: [String] = []
        for (row, line) in rows.enumerated() {
            for (column, point) in line.enumerated() {
                for mirrored in column == 0 ? [false] : [false, true] {
                    let id = name(row, column, mirrored: mirrored)
                    guard used.contains(id) else { continue }
                    let x = mirrored ? "= -(\(point[0]))" : "= \(point[0])"
                    points.append("  { name = \"\(id)\", at = [\"\(x)\", \"= \(point[1])\", \"= \(point[2])\"] },")
                }
            }
        }
        pointCount = points.count
        faceCount = faces.count
        text = ["cage = { points = ["] + points + ["], faces = ["] + faces.map { "  \($0)," } + ["] }"]
    }

    public func lines() -> [String] { text }
}
