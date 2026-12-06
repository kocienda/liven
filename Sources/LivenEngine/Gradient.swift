import CoreGraphics
import Foundation

/// A blend of colors across a shape's box: two colors, `from` and `to`, or several `stops`, each a place from 0
/// to 1 and a color; linear at an `angle` in degrees (0 runs left to right, 90 top to bottom), or `radial` from the
/// center out. Its colors are kept as written, names or `#rrggbb`, and found by whoever makes the paint.
public struct Gradient: Equatable {
    public struct Stop: Equatable {
        public var at: Double
        public var color: String
        public init(at: Double, color: String) { self.at = at; self.color = color }
    }

    public var stops: [Stop]
    public var angle: Double
    public var radial: Bool

    public init(stops: [Stop], angle: Double = 0, radial: Bool = false) {
        self.stops = stops
        self.angle = angle
        self.radial = radial
    }

    public static let keys = ["from", "to", "stops", "angle", "radial"]

    /// The gradient as the keys of its table, as a style file writes them: `from` and `to` where it is two colors
    /// at the ends, `stops` otherwise, then `angle` or `radial`.
    public var pairs: [(String, Any)] {
        var out: [(String, Any)]
        if stops.count == 2, stops[0].at == 0, stops[1].at == 1 {
            out = [("from", stops[0].color), ("to", stops[1].color)]
        } else {
            out = [("stops", stops.map { [$0.at, $0.color] as [Any] })]
        }
        out.append(radial ? ("radial", true) : ("angle", angle))
        return out
    }

    /// A linear gradient's two ends across the box `w` by `h` about the origin: along the angle, from where the
    /// box's first corner meets the line to where its last does.
    package func ends(w: Double, h: Double) -> (start: CGPoint, end: CGPoint) {
        let r = angle * .pi / 180
        let dx = cos(r), dy = sin(r)
        let half = (w * abs(dx) + h * abs(dy)) / 2
        return (CGPoint(x: -dx * half, y: -dy * half), CGPoint(x: dx * half, y: dy * half))
    }
}

/// What a mark is painted in: a color, or a gradient spanning the mark's box, with its colors made.
public enum Fill {
    case color(CGColor)
    case gradient(Gradient, CGGradient)
}
