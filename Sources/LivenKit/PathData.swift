import CoreGraphics
import Foundation

/// An outline written as SVG path data: every command of the notation, `M L H V C S Q T A Z`, absolute and relative,
/// read into subpaths of absolute segments. The reader keeps the segments rather than only a `CGPath`, since what
/// moves an outline, morphs one into another, follows one or shows its handles reads its anchors and controls. `H` and
/// `V` become lines, `S` and `T` the curves they stand for with the reflected control written out, and an arc the
/// cubics that draw it, at most a quarter turn each.
public struct PathData: Equatable {
    public enum Segment: Equatable {
        case line(CGPoint)
        /// A control and the end.
        case quad(CGPoint, CGPoint)
        /// Two controls and the end.
        case cubic(CGPoint, CGPoint, CGPoint)

        public var end: CGPoint {
            switch self {
            case .line(let p), .quad(_, let p), .cubic(_, _, let p): return p
            }
        }
    }

    /// One run of the pen from an `M`: where it starts, its segments, and whether a `Z` closed it.
    public struct Subpath: Equatable {
        public var start: CGPoint
        public var segments: [Segment]
        public var closed: Bool

        public init(start: CGPoint, segments: [Segment] = [], closed: Bool = false) {
            self.start = start
            self.segments = segments
            self.closed = closed
        }
    }

    public var subpaths: [Subpath]

    public init(subpaths: [Subpath]) { self.subpaths = subpaths }

    /// Where path data stops reading: the character offset, counted from 0, and what was expected there, as in "a
    /// number after `C`".
    public struct ParseError: Error, Equatable, CustomStringConvertible {
        public let offset: Int
        public let expected: String
        public var description: String { "\(expected) at offset \(offset)" }
    }

    /// The path as Core Graphics draws it, through `transform`.
    public func cgPath(_ transform: CGAffineTransform = .identity) -> CGPath {
        let path = CGMutablePath()
        for sub in subpaths {
            path.move(to: sub.start, transform: transform)
            for s in sub.segments {
                switch s {
                case .line(let p): path.addLine(to: p, transform: transform)
                case .quad(let c, let p): path.addQuadCurve(to: p, control: c, transform: transform)
                case .cubic(let c1, let c2, let p): path.addCurve(to: p, control1: c1, control2: c2, transform: transform)
                }
            }
            if sub.closed { path.closeSubpath() }
        }
        return path
    }

    /// Reads path data. Separators are spaces and commas, and may be left out wherever the notation allows: between a
    /// command and its number, before a sign, between `1.5.5`'s two numbers, and between an arc's flags.
    public init(parsing d: String) throws {
        var reader = Reader(Array(d.unicodeScalars))
        subpaths = try reader.read()
    }

    private struct Reader {
        let text: [Unicode.Scalar]
        var i = 0
        var subpaths: [Subpath] = []
        var current = CGPoint.zero
        var start = CGPoint.zero
        /// The last segment's second control, for `S`, or its control, for `T`; nil when the last command was neither
        /// kind of curve.
        var lastCubic: CGPoint?
        var lastQuad: CGPoint?

        init(_ text: [Unicode.Scalar]) { self.text = text }

        static let commands = Set("MmLlHhVvCcSsQqTtAaZz".unicodeScalars)

        mutating func skipSeparators() {
            while i < text.count, text[i] == " " || text[i] == "," || text[i] == "\t" || text[i] == "\n" || text[i] == "\r" { i += 1 }
        }

        func startsNumber() -> Bool {
            guard i < text.count else { return false }
            let c = text[i]
            return c == "-" || c == "+" || c == "." || ("0"..."9").contains(c)
        }

        mutating func number(after command: Unicode.Scalar) throws -> Double {
            skipSeparators()
            let begin = i
            func fail() -> ParseError { ParseError(offset: begin, expected: "a number after `\(command)`") }
            var j = i
            if j < text.count, text[j] == "-" || text[j] == "+" { j += 1 }
            var digits = 0
            while j < text.count, ("0"..."9").contains(text[j]) { j += 1; digits += 1 }
            if j < text.count, text[j] == "." {
                j += 1
                while j < text.count, ("0"..."9").contains(text[j]) { j += 1; digits += 1 }
            }
            guard digits > 0 else { throw fail() }
            if j < text.count, text[j] == "e" || text[j] == "E" {
                var k = j + 1
                if k < text.count, text[k] == "-" || text[k] == "+" { k += 1 }
                var exp = 0
                while k < text.count, ("0"..."9").contains(text[k]) { k += 1; exp += 1 }
                if exp > 0 { j = k }
            }
            guard let v = Double(String(String.UnicodeScalarView(text[begin..<j]))), v.isFinite else { throw fail() }
            i = j
            return v
        }

        mutating func flag(after command: Unicode.Scalar) throws -> Bool {
            skipSeparators()
            guard i < text.count, text[i] == "0" || text[i] == "1" else {
                throw ParseError(offset: i, expected: "a flag, 0 or 1, after `\(command)`")
            }
            defer { i += 1 }
            return text[i] == "1"
        }

        mutating func point(after command: Unicode.Scalar, relative: Bool) throws -> CGPoint {
            let x = try number(after: command), y = try number(after: command)
            return relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
        }

        mutating func add(_ s: Segment) {
            if subpaths.isEmpty || subpaths[subpaths.count - 1].closed {
                // A command after `Z` that is not `M` starts a new subpath where the closed one started.
                subpaths.append(Subpath(start: start))
            }
            subpaths[subpaths.count - 1].segments.append(s)
            current = s.end
        }

        mutating func read() throws -> [Subpath] {
            skipSeparators()
            guard i < text.count else { throw ParseError(offset: 0, expected: "a path, starting with `M`,") }
            guard text[i] == "M" || text[i] == "m" else { throw ParseError(offset: i, expected: "`M` to start the path") }
            var command: Unicode.Scalar = "M"
            var first = true
            while true {
                skipSeparators()
                guard i < text.count else { break }
                if Reader.commands.contains(text[i]) {
                    command = text[i]
                    i += 1
                    first = true
                } else if !startsNumber() {
                    throw ParseError(offset: i, expected: "a path command (one of M L H V C S Q T A Z)")
                } else if command == "Z" || command == "z" {
                    throw ParseError(offset: i, expected: "a command after `\(command)`")
                } else if !first, command == "M" || command == "m" {
                    // The numbers after a move's first point are lines.
                    command = command == "M" ? "L" : "l"
                }
                try one(command, first: first)
                first = false
            }
            return subpaths
        }

        mutating func one(_ command: Unicode.Scalar, first: Bool) throws {
            let relative = ("a"..."z").contains(command)
            var cubic: CGPoint?, quad: CGPoint?
            switch command {
            case "M", "m":
                let p = try point(after: command, relative: relative)
                subpaths.append(Subpath(start: p))
                current = p
                start = p
            case "L", "l":
                add(.line(try point(after: command, relative: relative)))
            case "H", "h":
                let x = try number(after: command)
                add(.line(CGPoint(x: relative ? current.x + x : x, y: current.y)))
            case "V", "v":
                let y = try number(after: command)
                add(.line(CGPoint(x: current.x, y: relative ? current.y + y : y)))
            case "C", "c":
                let c1 = try point(after: command, relative: relative)
                let c2 = try point(after: command, relative: relative)
                let p = try point(after: command, relative: relative)
                add(.cubic(c1, c2, p))
                cubic = c2
            case "S", "s":
                let c1 = lastCubic.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let c2 = try point(after: command, relative: relative)
                let p = try point(after: command, relative: relative)
                add(.cubic(c1, c2, p))
                cubic = c2
            case "Q", "q":
                let c = try point(after: command, relative: relative)
                let p = try point(after: command, relative: relative)
                add(.quad(c, p))
                quad = c
            case "T", "t":
                let c = lastQuad.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let p = try point(after: command, relative: relative)
                add(.quad(c, p))
                quad = c
            case "A", "a":
                let rx = try number(after: command), ry = try number(after: command)
                let rotation = try number(after: command)
                let large = try flag(after: command), sweep = try flag(after: command)
                let p = try point(after: command, relative: relative)
                for s in PathData.arc(from: current, to: p, rx: rx, ry: ry, rotation: rotation, large: large, sweep: sweep) { add(s) }
                current = p
            default:
                // `Z`: the pen goes back to where the subpath started.
                if let last = subpaths.indices.last, !subpaths[last].closed {
                    subpaths[last].closed = true
                }
                current = start
            }
            lastCubic = cubic
            lastQuad = quad
        }
    }

    /// An elliptical arc as SVG draws it, as cubics of at most a quarter turn each (the conversion of SVG 1.1's
    /// appendix F.6). A radius of 0 is a line, and an arc to the point it starts at draws nothing.
    static func arc(from p0: CGPoint, to p1: CGPoint, rx: Double, ry: Double, rotation: Double, large: Bool, sweep: Bool) -> [Segment] {
        if p0 == p1 { return [] }
        var rx = abs(rx), ry = abs(ry)
        if rx == 0 || ry == 0 { return [.line(p1)] }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy, y1 = -sinPhi * dx + cosPhi * dy
        // Radii too small to reach are scaled up until they just do.
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 { rx *= lambda.squareRoot(); ry *= lambda.squareRoot() }
        let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var k = (max(0, num) / den).squareRoot()
        if large == sweep { k = -k }
        let cx1 = k * rx * y1 / ry, cy1 = -k * ry * x1 / rx
        let cx = cosPhi * cx1 - sinPhi * cy1 + (p0.x + p1.x) / 2
        let cy = sinPhi * cx1 + cosPhi * cy1 + (p0.y + p1.y) / 2
        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let theta1 = angle(1, 0, (x1 - cx1) / rx, (y1 - cy1) / ry)
        var delta = angle((x1 - cx1) / rx, (y1 - cy1) / ry, (-x1 - cx1) / rx, (-y1 - cy1) / ry)
        if !sweep, delta > 0 { delta -= 2 * .pi }
        if sweep, delta < 0 { delta += 2 * .pi }
        let pieces = max(1, Int((abs(delta) / (.pi / 2) - 1e-9).rounded(.up)))
        let step = delta / Double(pieces)
        let t = 4.0 / 3.0 * tan(step / 4)
        func onEllipse(_ a: Double) -> CGPoint {
            CGPoint(x: cx + rx * cos(a) * cosPhi - ry * sin(a) * sinPhi, y: cy + rx * cos(a) * sinPhi + ry * sin(a) * cosPhi)
        }
        func derivative(_ a: Double) -> CGPoint {
            CGPoint(x: -rx * sin(a) * cosPhi - ry * cos(a) * sinPhi, y: -rx * sin(a) * sinPhi + ry * cos(a) * cosPhi)
        }
        var out: [Segment] = []
        var a = theta1
        for n in 0..<pieces {
            let b = a + step
            let from = onEllipse(a), d0 = derivative(a), d1 = derivative(b)
            let to = n == pieces - 1 ? p1 : onEllipse(b)
            let e = onEllipse(b)
            out.append(.cubic(CGPoint(x: from.x + t * d0.x, y: from.y + t * d0.y), CGPoint(x: e.x - t * d1.x, y: e.y - t * d1.y), to))
            a = b
        }
        return out
    }
}
