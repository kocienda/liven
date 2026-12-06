import CoreGraphics
import Foundation
import LivenEngine

// `Gradient` and `Fill` are the engine's (`Sources/LivenEngine/Gradient.swift`). Here is how a movie writes them:
// a gradient's colors are palette roles or `#rrggbb`, kept as written and found in the style when it is drawn, so
// a gradient a style names follows the palette a scene's overrides give it.

extension Gradient {
    public init(_ t: Table) throws {
        try t.only(Gradient.keys)
        let stops: [Stop]
        if let v = t.values["stops"] {
            if t.has("from") || t.has("to") { throw LivenError("\(t.here("stops")) beside `from` and `to`: a gradient gives one or the other") }
            let bad = LivenError("\(t.here("stops")) is a list of [place, color] pairs, places from 0 to 1 in order, at least two")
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
        let radial = try t.bool("radial")
        if radial, t.has("angle") { throw LivenError("\(t.here("angle")) is for a linear gradient; a radial one runs from the center out") }
        self.init(stops: stops, angle: try t.number("angle", or: 0), radial: radial)
    }

    /// The gradient's colors, found in `style`.
    func cgGradient(_ style: Style) throws -> CGGradient {
        let colors = try stops.map { try style.color($0.color) }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        var locations = stops.map { CGFloat($0.at) }
        guard let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: &locations) else {
            throw LivenError("could not make a gradient of \(stops.map(\.color).joined(separator: ", "))")
        }
        return g
    }
}

/// What `color` and `stroke` take: a color, or a gradient spanning the shape's box.
extension Fill {
    /// A palette role or `#rrggbb`; else the name of a gradient the style defines; or an inline gradient table.
    static func read(_ t: Table, _ key: String, _ style: Style) throws -> Fill? {
        guard let v = t.values[key] else { return nil }
        if let name = v as? String { return try named(name, style, at: t.here(key)) }
        if v is [String: Any], let table = try t.table(key) {
            let g = try Gradient(table)
            return .gradient(g, try g.cgGradient(style))
        }
        throw LivenError("\(t.here(key)) is a color, a gradient's name, or a gradient table" + t.note(key))
    }

    static func named(_ name: String, _ style: Style, at here: String) throws -> Fill {
        if name.hasPrefix("#") || style.has(name) { return .color(try style.color(name)) }
        if let g = style.gradients[name] { return .gradient(g, try g.cgGradient(style)) }
        throw LivenError("\(here): no color or gradient `\(name)` in style `\(style.name)` (colors: \(style.palette.keys.sorted().joined(separator: ", "))"
                         + (style.gradients.isEmpty ? "; it has no gradients)" : "; gradients: \(style.gradients.keys.sorted().joined(separator: ", ")))"))
    }
}
