import CoreGraphics
import Foundation

/// A blend of colours across a shape's box: two colours, `from` and `to`, or several `stops`, each a place from 0
/// to 1 and a colour; linear at an `angle` in degrees (0 runs left to right, 90 top to bottom), or `radial` from the
/// centre out. Its colours are palette roles or `#rrggbb`, kept as written and found in the style when it is drawn,
/// so a gradient a style names follows the palette a scene's overrides give it.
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

    public init(_ t: Table) throws {
        try t.only(Gradient.keys)
        if let v = t.values["stops"] {
            if t.has("from") || t.has("to") { throw LivenError("\(t.here("stops")) beside `from` and `to`: a gradient gives one or the other") }
            let bad = LivenError("\(t.here("stops")) is a list of [place, colour] pairs, places from 0 to 1 in order, at least two")
            guard let list = v as? [Any], list.count >= 2 else { throw bad }
            stops = try list.map { item in
                guard let pair = item as? [Any], pair.count == 2, let at = Table.double(pair[0]), let color = pair[1] as? String, (0...1).contains(at) else { throw bad }
                return Stop(at: at, color: color)
            }
            guard zip(stops, stops.dropFirst()).allSatisfy({ $0.at <= $1.at }) else { throw bad }
        } else {
            let from = try t.require("from", try t.string("from"))
            let to = try t.require("to", try t.string("to"))
            stops = [Stop(at: 0, color: from), Stop(at: 1, color: to)]
        }
        radial = try t.bool("radial")
        if radial, t.has("angle") { throw LivenError("\(t.here("angle")) is for a linear gradient; a radial one runs from the centre out") }
        angle = try t.number("angle", or: 0)
    }

    /// The gradient as the keys of its table, as a style file writes them: `from` and `to` where it is two colours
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

    /// The gradient's colours, found in `style`.
    func cgGradient(_ style: Style) throws -> CGGradient {
        let colors = try stops.map { try style.color($0.color) }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        var locations = stops.map { CGFloat($0.at) }
        guard let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: &locations) else {
            throw LivenError("could not make a gradient of \(stops.map(\.color).joined(separator: ", "))")
        }
        return g
    }

    /// Fills the clip with the gradient spread across the box `w` by `h` about the origin.
    func draw(_ ctx: CGContext, _ g: CGGradient, w: Double, h: Double) {
        let ends: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        if radial {
            // From the centre to the box's edge, an ellipse the box's own shape: a disc's edge is its last colour.
            ctx.saveGState()
            ctx.scaleBy(x: max(w, 1e-9) / 2, y: max(h, 1e-9) / 2)
            ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: ends)
            ctx.restoreGState()
        } else {
            // Along the angle, from where the box's first corner meets the line to where its last does.
            let r = angle * .pi / 180
            let dx = cos(r), dy = sin(r)
            let half = (w * abs(dx) + h * abs(dy)) / 2
            ctx.drawLinearGradient(g, start: CGPoint(x: -dx * half, y: -dy * half), end: CGPoint(x: dx * half, y: dy * half), options: ends)
        }
    }
}

/// What `color` and `stroke` take: a colour, or a gradient spanning the shape's box.
enum Fill {
    case color(CGColor)
    case gradient(Gradient, CGGradient)

    /// A palette role or `#rrggbb`; else the name of a gradient the style defines; or an inline gradient table.
    static func read(_ t: Table, _ key: String, _ style: Style) throws -> Fill? {
        guard let v = t.values[key] else { return nil }
        if let name = v as? String { return try named(name, style, at: t.here(key)) }
        if v is [String: Any], let table = try t.table(key) {
            let g = try Gradient(table)
            return .gradient(g, try g.cgGradient(style))
        }
        throw LivenError("\(t.here(key)) is a colour, a gradient's name, or a gradient table")
    }

    static func named(_ name: String, _ style: Style, at here: String) throws -> Fill {
        if name.hasPrefix("#") || style.palette[name] != nil { return .color(try style.color(name)) }
        if let g = style.gradients[name] { return .gradient(g, try g.cgGradient(style)) }
        throw LivenError("\(here): no colour or gradient `\(name)` in style `\(style.name)` (colours: \(style.palette.keys.sorted().joined(separator: ", "))"
                         + (style.gradients.isEmpty ? "; it has no gradients)" : "; gradients: \(style.gradients.keys.sorted().joined(separator: ", ")))"))
    }

    /// Fills the path already added to `ctx`, which this uses up.
    func fillAdded(_ ctx: CGContext, rule: CGPathFillRule, w: Double, h: Double) {
        switch self {
        case .color(let c):
            ctx.setFillColor(c)
            ctx.fillPath(using: rule)
        case .gradient(let gradient, let g):
            ctx.saveGState()
            ctx.clip(using: rule)
            gradient.draw(ctx, g, w: w, h: h)
            ctx.restoreGState()
        }
    }
}
