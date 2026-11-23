import AppKit

/// What a shape is asked to draw at one moment. The space is already moved to the shape's centre and turned to its
/// tilt, so a shape draws itself about the origin, `w` wide and `h` tall.
public struct ShapeFrame {
    public var w: Double, h: Double
    public var alpha: Double
    /// 0 to 1: how far the shape is through a move that asked for `morph` (a page becoming a row).
    public var morph: Double
    /// Seconds since the shape came to rest; nil while it is still flying in.
    public var sinceLand: Double?
    public var t: Double
    public var land: Double
    /// When the shape leaves the frame for good; infinity for one that stays.
    public var gone: Double
    /// Its width at rest, for a shape whose details scale with it.
    public var restW: Double
    /// For a line of text that is typing on: how many of its characters to draw. Nil draws them all.
    public var typed: Int?
    /// How many times its size the frame is being drawn. The space is already scaled, which a shadow does not
    /// follow: a shape that casts its own multiplies the shadow's offset and blur by this.
    public var scale = 1.0
    /// For a shape with an outline: the share of its stroke's length a `draw` has revealed, from its start. 1 is the
    /// whole stroke, and 0 none of it.
    public var drawn = 1.0
    /// For a `path` a move is morphing: its outline now, in its box. Nil is the outline it was written with.
    public var outline: PathData? = nil
    /// For a `path` built by `op` from other shapes: the outline they make now, about the shape's origin. Nil for
    /// every other shape.
    public var path: CGPath? = nil
}

/// One kind of thing a scene can put on screen. The vocabulary is the list in `ShapeKinds`; a new mark is a new
/// type here, written once and then free to every scene.
public protocol Shape {
    /// True (the usual case) when the engine casts the style's shadow, applies the alpha and flattens the shape in
    /// one layer. A shape that returns false does all three itself.
    var composited: Bool { get }
    /// Height over width when the content fixes it (a crop, a picture); the scene then gives a width only.
    var aspect: Double? { get }
    /// For a tuck with `fit = "box"`: the shape's box as a share of the cell's larger side.
    var inkShare: Double { get }
    /// The named parts another shape or a group can be placed `on`, as rects about the shape's origin when it is
    /// `w` by `h`. Every shape also has `box`, its whole rect, which the scene adds.
    func parts(w: Double, h: Double) -> [String: CGRect]
    /// How many characters the shape's line of text has, for a shape that can `type`; nil for one that cannot.
    var characters: Int? { get }
    /// True for a shape that draws differently as time passes while it stands, with no act of its own: a live
    /// mark's pulse, a wave's loop, a crop playing its capture. A scene that holds one is not a still.
    var moves: Bool { get }
    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws
}

public extension Shape {
    var composited: Bool { true }
    var aspect: Double? { nil }
    var inkShare: Double { 1 }
    func parts(w: Double, h: Double) -> [String: CGRect] { [:] }
    var characters: Int? { nil }
    var moves: Bool { false }
}

public struct ShapeKind {
    public let name: String
    public let summary: String
    /// The keys of a `[[shape]]` table that belong to this kind (beside the ones every shape takes).
    public let keys: [String]
    /// True for a kind a preset brings: the engine draws it in every scene, and an app offers it only while a preset
    /// that names it is installed.
    public internal(set) var preset = false
    let make: (Table, Env) throws -> Shape
}

public enum ShapeKinds {
    public static let all: [ShapeKind] = [
        ShapeKind(name: "pill", summary: "a capsule with an optional glyph (session, commit) and a word", keys: ["color", "glyph", "word"], preset: true) { try Pill($0, $1) },
        ShapeKind(name: "page", summary: "a page with a folded corner; with `morph` in a move it becomes a row", keys: ["color"]) { try Page($0, $1) },
        ShapeKind(name: "mark", summary: "a status dot in one state: working, awaiting, done, background, idle, error", keys: ["state"], preset: true) { try Mark($0, $1) },
        ShapeKind(name: "wave", summary: "a thinking wave: three bars rising and falling on a loop, the size its width", keys: ["color"], preset: true) { try Wave($0, $1) },
        ShapeKind(name: "crop", summary: "a live piece of the capture: `crop` (a rect or a name), `span`, `radius`, `grow_up`", keys: ["crop", "span", "radius", "grow_up"]) { try Crop($0, $1) },
        ShapeKind(name: "window", summary: "a window silhouette: a title bar and three dots, and a `numeral` if given (in `ink`)", keys: ["color", "radius", "numeral", "ink"]) { try Window($0, $1) },
        ShapeKind(name: "laptop", summary: "an open laptop seen from in front and a little above: `tip` is the share of its height the keyboard deck takes", keys: ["color", "screen", "tip"]) { try Laptop($0, $1) },
        ShapeKind(name: "rect", summary: "a round rect, filled in `color` and stroked in `stroke` if given", keys: ["radius"] + Paint.keys) { try Block($0, $1, disc: false) },
        ShapeKind(name: "disc", summary: "an ellipse, filled in `color` and stroked in `stroke` if given", keys: Paint.keys) { try Block($0, $1, disc: true) },
        ShapeKind(name: "path", summary: "any outline, as SVG path data in `d`, written in `box` (the size where none) and scaled to the size; filled with `color` by `rule` and stroked in `stroke`, or with neither a line in `ink`; or, with `op` and `of`, the union, subtraction, intersection or exclusion of other shapes' outlines", keys: ["d", "box", "rule", "op", "of"] + Paint.keys) { try PathShape($0, $1) },
        ShapeKind(name: "symbol", summary: "an SF Symbol by `name`, in one colour, fitted to the box", keys: ["color", "name", "weight"]) { try Symbol($0, $1) },
        ShapeKind(name: "text", summary: "a word or a numeral in the style's face, as tall as the box", keys: ["color", "text"]) { try Word($0, $1) },
        ShapeKind(name: "picture", summary: "an image file by `path`, relative to the scene file: any format ImageIO reads, such as PNG, JPEG or HEIC", keys: ["path"]) { try Picture($0, $1) },
    ]

    public static func kind(_ name: String) throws -> ShapeKind {
        guard let k = all.first(where: { $0.name == name }) else {
            throw LivenError("no shape kind `\(name)` (there are: \(all.map(\.name).joined(separator: ", ")))")
        }
        return k
    }

    /// Whether `name` is a kind a preset brings (`ShapeKind.preset`); false for a name that is no kind.
    public static func isPresets(_ name: String) -> Bool { all.first { $0.name == name }?.preset ?? false }

    /// What `liven shapes` prints: each kind with its summary and its keys, then the keys every shape and group
    /// takes.
    public static var listing: String {
        var lines: [String] = []
        for k in all {
            lines.append("\(k.name.padding(toLength: 8, withPad: " ", startingAt: 0)) \(k.summary)")
            lines.append("         keys: \(k.keys.joined(separator: ", "))")
        }
        lines.append("every shape also takes: \(Scene.shapeKeys.joined(separator: ", "))")
        lines.append("a group takes: \(Scene.groupKeys.joined(separator: ", ")); a prop's use takes them too, with prop, id and with")
        return lines.joined(separator: "\n")
    }

    /// Whether a shape of `kind` written with these keys moves while it stands (`Shape.moves`), for a caller that
    /// is about to write one and has no shape yet.
    public static func moves(_ kind: String, _ values: [String: Any]) -> Bool {
        switch kind {
        case "wave", "crop": return true
        case "mark": return (values["state"] as? String).flatMap(Mark.State.init(rawValue:)).map(Mark.live) ?? false
        default: return false
        }
    }
}

/// A line of text centred between `left` and `right` of a top-down space, the middle of its x-height on y = 0,
/// drawn upright.
func drawWord(_ ctx: CGContext, _ string: String, font: NSFont, color: NSColor, left: Double, right: Double, size: Double) {
    let word = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color])
    let line = CTLineCreateWithAttributedString(word)
    let tw = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
    ctx.saveGState()
    ctx.translateBy(x: (left + right - tw) / 2, y: Double(font.xHeight) / 2 + size * 0.02)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

/// The first `shown` characters of the line `drawWord` draws, each where it stands in the whole line: the line is
/// measured whole and its start drawn from the whole line's left end, so a line that is typing on does not slide as
/// it grows.
func drawWordStart(_ ctx: CGContext, _ string: String, shown: Int, font: NSFont, color: NSColor, left: Double, right: Double, size: Double) {
    let whole = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color]))
    let tw = Double(CTLineGetTypographicBounds(whole, nil, nil, nil))
    let start = CTLineCreateWithAttributedString(NSAttributedString(string: String(string.prefix(shown)), attributes: [.font: font, .foregroundColor: color]))
    ctx.saveGState()
    ctx.translateBy(x: (left + right - tw) / 2, y: Double(font.xHeight) / 2 + size * 0.02)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textPosition = .zero
    CTLineDraw(start, ctx)
    ctx.restoreGState()
}
