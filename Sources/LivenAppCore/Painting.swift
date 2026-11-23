// A paint as the inspector shows and writes one: what `color` and `stroke` take on a `path`, a `rect` and a `disc`.
// A paint is a colour (a palette role or `#rrggbb`), the name of a gradient the style defines, or a gradient written in
// place as a table of its stops and its angle, or radial. The paint field is a pop-up of the three, and an inline
// gradient shows its stops, angle and radial under it; each change is one edit of the key.

import Foundation
import LivenKit

public enum Painting {
    /// What a paint key holds.
    public enum Value: Equatable {
        /// The file says nothing: no paint where the key has no default.
        case none
        /// A palette role or `#rrggbb`, or a word that is neither a colour nor a gradient of the style.
        case color(String)
        /// A gradient the style defines, by name.
        case gradient(String)
        /// A gradient written in place. Its stops are empty where the table does not read as one.
        case inline(Gradient)
    }

    /// The paint a key's value is, in `style`: a word is a gradient's name where the style has a gradient of that name
    /// and no colour, and a colour otherwise.
    public static func read(_ value: Any?, style: Style?) -> Value {
        switch value {
        case nil: return .none
        case let word as String:
            let style = style ?? Style()
            return style.palette[word] == nil && style.gradients[word] != nil ? .gradient(word) : .color(word)
        case let table as [String: Any]:
            return .inline((try? Gradient(Table(table, path: ""))) ?? Gradient(stops: []))
        default:
            return .color(FieldValue.text(value))
        }
    }

    /// What the key is written as for a paint: a word, an inline table of the gradient's keys, or nothing, which takes
    /// the key away.
    public static func written(_ paint: Value) -> Any? {
        switch paint {
        case .none: return nil
        case .color(let word), .gradient(let word): return word
        case .inline(let g): return g.pairs
        }
    }

    /// The edit that sets a paint key, named by the field's label.
    public static func set(_ key: String, named label: String, to paint: Value, of thing: SceneFile.Address) -> Edit {
        FieldValue.set(key, named: label, to: written(paint), of: thing)
    }

    /// The names of the style's gradients, in name order, for the pop-up.
    public static func gradients(in style: Style?) -> [String] {
        (style?.gradients.keys.map { $0 } ?? []).sorted()
    }

    /// The gradient written in place when Gradient is chosen: the style's gradient a key names, copied to be changed;
    /// from a colour the key holds, or the field's default, down to white; and else blue to white. It runs top to
    /// bottom.
    public static func starting(from paint: Value, fallback: String?, style: Style?) -> Gradient {
        switch paint {
        case .inline(let g) where !g.stops.isEmpty: return g
        case .gradient(let name): if let g = style?.gradients[name] { return g }
        case .color(let c): return Gradient(stops: [.init(at: 0, color: c), .init(at: 1, color: "white")], angle: 90)
        default: break
        }
        return Gradient(stops: [.init(at: 0, color: fallback ?? "blue"), .init(at: 1, color: "white")], angle: 90)
    }

    /// A gradient's stops as their field shows them: "0 blue, 0.5 white, 1 violet".
    public static func stopsText(_ g: Gradient) -> String {
        g.stops.map { "\(FieldValue.number($0.at, places: 3)) \($0.color)" }.joined(separator: ", ")
    }

    /// Typed stops: pairs of a place from 0 to 1 and a colour, apart by commas, at least two, the places in order; nil
    /// where the text reads as no such list. A colour alone in a pair is placed evenly.
    public static func stops(_ text: String) -> [Gradient.Stop]? {
        let parts = text.split(separator: ",").map { $0.split(separator: " ").map(String.init) }
        guard parts.count >= 2 else { return nil }
        var stops: [Gradient.Stop] = []
        for (i, words) in parts.enumerated() {
            switch words.count {
            case 1: stops.append(.init(at: Double(i) / Double(parts.count - 1), color: words[0]))
            case 2:
                guard let at = Double(words[0]), (0...1).contains(at) else { return nil }
                stops.append(.init(at: at, color: words[1]))
            default: return nil
            }
        }
        guard zip(stops, stops.dropFirst()).allSatisfy({ $0.at <= $1.at }) else { return nil }
        return stops
    }
}
