// What the inspector shows for one shape: each kind's own keys with a label, a control and the default the engine
// gives the key when the file does not say it, as one table; what a field reads, from the shape or from its
// template; and what a field writes, always on the shape. The engine lists a kind's keys (`ShapeKinds.all`) and
// nothing more, so each default here is written a second time, after the shape's `init`; a test draws every optional
// key both ways to hold the two together.

import Foundation
import LivenKit

/// One key of a shape's kind, as the inspector shows it.
public struct ShapeField {
    public enum Control: Equatable {
        /// A role of the style's palette, or six hex digits.
        case color
        /// One of these words. With `none`, the pop-up also offers None, which removes the key.
        case choice([String], none: Bool)
        /// A word or a line of text, always written as a string.
        case word
        /// A number in a field with a stepper.
        case number(ClosedRange<Double>, step: Double, places: Int)
        /// A number on a slider beside its field.
        case slider(ClosedRange<Double>, step: Double, places: Int)
        /// A crop: a name in the bindings' crops, or four numbers.
        case crop
        /// Two seconds of the capture, from and to.
        case span
        /// A file, typed or chosen.
        case path
    }

    public let key: String
    public let label: String
    public let control: Control
    /// What the engine reads when the file does not say the key, as the field shows it; nil where it reads nothing.
    public let fallback: String?
    /// Whether a shape of the kind does not read without the key.
    public let required: Bool

    init(_ key: String, _ label: String, _ control: Control, fallback: String? = nil, required: Bool = false) {
        self.key = key
        self.label = label
        self.control = control
        self.fallback = fallback
        self.required = required
    }
}

public enum ShapeFields {
    static let radius = ShapeField.Control.number(0...10000, step: 1, places: 0)

    /// Every kind's fields, in the order the inspector shows them.
    public static let table: [String: [ShapeField]] = [
        "pill": [
            ShapeField("color", "Color", .color, fallback: "blue"),
            ShapeField("glyph", "Glyph", .choice(["session", "commit"], none: true)),
            ShapeField("word", "Word", .word),
        ],
        "page": [ShapeField("color", "Color", .color, fallback: "blue")],
        "mark": [
            ShapeField("state", "State", .choice(["working", "awaiting", "done", "background", "idle", "error"], none: false), required: true),
        ],
        "wave": [ShapeField("color", "Color", .color, fallback: "white")],
        "crop": [
            ShapeField("crop", "Crop", .crop, required: true),
            ShapeField("span", "Span", .span, required: true),
            ShapeField("radius", "Radius", radius, fallback: "16"),
            ShapeField("grow_up", "Grow Up", .number(0...10000, step: 1, places: 0), fallback: "0"),
        ],
        "window": [
            ShapeField("color", "Color", .color, fallback: "blue"),
            ShapeField("radius", "Radius", radius, fallback: "30"),
            ShapeField("numeral", "Numeral", .word),
            ShapeField("ink", "Ink", .color, fallback: "ink"),
        ],
        "laptop": [
            ShapeField("color", "Color", .color, fallback: "gray"),
            ShapeField("screen", "Screen", .color, fallback: "ink"),
            ShapeField("tip", "Tip", .slider(0...0.6, step: 0.01, places: 2), fallback: "0.24"),
        ],
        "rect": [
            ShapeField("color", "Color", .color, fallback: "blue"),
            ShapeField("radius", "Radius", radius, fallback: "24"),
        ],
        "disc": [ShapeField("color", "Color", .color, fallback: "blue")],
        "symbol": [
            ShapeField("name", "Name", .word, required: true),
            ShapeField("color", "Color", .color, fallback: "white"),
            ShapeField("weight", "Weight", .choice(["regular", "medium", "semibold", "bold", "heavy", "black"], none: false), fallback: "bold"),
        ],
        "text": [
            ShapeField("text", "Text", .word, required: true),
            ShapeField("color", "Color", .color, fallback: "white"),
        ],
        "picture": [ShapeField("path", "Path", .path, required: true)],
    ]

    /// The fields of a kind; none for a kind the table does not know.
    public static func of(_ kind: String) -> [ShapeField] { table[kind] ?? [] }
}

/// What a field reads and writes for the thing at an address.
public enum FieldValue {
    /// The value a key has for the thing: the file's, or for a shape that is `like` a template and does not say it,
    /// the template's. Nil where neither says it, and the engine's default holds.
    public static func written(_ key: String, of thing: SceneFile.Address, in file: SceneFile) -> Any? {
        Placing.current(thing + key, file)
    }

    /// The kind of the shape at an address, its own or its template's.
    public static func kind(of shape: SceneFile.Address, in file: SceneFile) -> String? {
        written("kind", of: shape, in: file) as? String
    }

    /// The template a shape is `like`, if it is.
    public static func template(of shape: SceneFile.Address, in file: SceneFile) -> String? {
        file.value(at: shape + "like") as? String
    }

    /// One field set, as one edit named by the field's label. A value is written on the thing itself, whether or not
    /// its template says the key; nil removes the key the thing has, and changes nothing where it has none.
    public static func set(_ key: String, named label: String, to value: Any?, of thing: SceneFile.Address) -> Edit {
        Edit(label, needs: [thing]) { file in
            let at = thing + key
            if let value {
                try file.set(value, at: at)
            } else if file.value(at: at) != nil {
                try file.remove(at: at)
            }
        }
    }

    /// What a word field writes: the text as a string, or nothing (the key removed) when it is empty.
    public static func word(_ text: String) -> Any? { text.isEmpty ? nil : text }

    /// A value as a word field shows it.
    public static func text(_ value: Any?) -> String {
        switch value {
        case let s as String: return s
        case let n as Int where type(of: value!) == Int.self: return String(n)
        case let x as Double: return number(x, places: 6)
        default: return ""
        }
    }

    /// A value as a number, whichever way the file writes it.
    public static func number(_ value: Any?) -> Double? {
        if let value, type(of: value) == Bool.self { return nil }
        if let i = value as? Int { return Double(i) }
        if let x = value as? Double { return x }
        return (value as? String).flatMap(Double.init)
    }

    /// A number to at most `places`, with no zeros trailing.
    public static func number(_ x: Double, places: Int) -> String {
        var s = String(format: "%.\(places)f", x)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s == "-0" ? "0" : s
    }

    /// A number held to a field's range and its places, as it is written.
    public static func held(_ x: Double, in range: ClosedRange<Double>, places: Int) -> Double {
        let scale = pow(10, Double(places))
        return (min(max(x, range.lowerBound), range.upperBound) * scale).rounded() / scale
    }

    /// A crop as its field shows it: its name, or its four numbers.
    public static func cropText(_ value: Any?) -> String {
        if let name = value as? String { return name }
        guard let a = value as? [Any] else { return "" }
        return a.map { text($0) }.joined(separator: ", ")
    }

    /// What a crop field writes: four numbers as a rect, anything else as a name, nothing when empty.
    public static func crop(_ text: String) -> Any? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        let parts = s.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
        if parts.count == 4, let r = parts as? [Double] { return r }
        return s
    }

    /// A span as two numbers, where the file says two.
    public static func span(_ value: Any?) -> [Double]? {
        guard let a = value as? [Any], a.count == 2, let from = number(a[0]), let to = number(a[1]) else { return nil }
        return [from, to]
    }

    /// A chosen file as a scene writes it: relative to the scene's folder where the file is under it, and whole
    /// otherwise.
    public static func path(to file: URL, fromSceneAt scene: URL) -> String {
        let folder = scene.deletingLastPathComponent().standardizedFileURL.path
        let path = file.standardizedFileURL.path
        let under = folder.hasSuffix("/") ? folder : folder + "/"
        return path.hasPrefix(under) ? String(path.dropFirst(under.count)) : path
    }
}

/// A colour as a scene writes it: a role of the style's palette, or `#rrggbb`.
public enum ColorText {
    /// The roles a colour field offers: the palette's names in order, without the `-dark` tones a page's fold uses.
    public static func roles(in style: Style) -> [String] {
        style.palette.keys.filter { !$0.hasSuffix("-dark") }.sorted()
    }

    /// Whether a colour is written as hex and not as a role.
    public static func isHex(_ color: String) -> Bool { color.hasPrefix("#") }

    /// `#rrggbb` for components from 0 to 1. A scene's colour has no alpha.
    public static func hex(red: Double, green: Double, blue: Double) -> String {
        let c = [red, green, blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", c[0], c[1], c[2])
    }

    /// A role as a pop-up names it: "Blue".
    public static func title(_ role: String) -> String {
        role.prefix(1).uppercased() + role.dropFirst()
    }
}
