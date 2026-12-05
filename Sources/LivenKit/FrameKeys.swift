import CoreGraphics
import Foundation

/// The keys a `frame` formula may set, each with the kind of value its formula gives and the things that take it.
struct FrameKey {
    /// The kinds of value a key's formula may give.
    enum Value {
        case number, point, numberOrPoint, word, wordOrNumber

        func accepts(_ v: Bingo.Value) -> Bool {
            switch (self, v) {
            case (.number, .number), (.point, .point), (.numberOrPoint, .number), (.numberOrPoint, .point),
                 (.word, .word), (.wordOrNumber, .word), (.wordOrNumber, .number): return true
            default: return false
            }
        }

        /// What a refusal says was wanted.
        var wanted: String {
            switch self {
            case .number: return "a number"
            case .point: return "a point"
            case .numberOrPoint: return "a number or a point"
            case .word: return "a color word"
            case .wordOrNumber: return "a word or a number"
            }
        }
    }

    let name: String
    let value: Value
    /// Whether a group's `frame` takes it.
    let group: Bool
    /// Whether a shape of a kind takes it, from the kind's name and its own keys.
    let takes: (_ kind: String, _ keys: [String]) -> Bool
}

extension Scene {
    /// Every `frame` key, in the order they are worked out: the four a formula first set, then the nine beside
    /// them, appended so the index a `MomentMemo` keeps a key's values under stays put.
    static let frameKeyTable: [FrameKey] = [
        FrameKey(name: "at", value: .point, group: true) { _, _ in true },
        FrameKey(name: "size", value: .point, group: false) { _, _ in true },
        FrameKey(name: "tilt", value: .number, group: true) { _, _ in true },
        FrameKey(name: "opacity", value: .number, group: true) { _, _ in true },
        FrameKey(name: "scale", value: .numberOrPoint, group: true) { _, _ in true },
        FrameKey(name: "skew", value: .point, group: true) { _, _ in true },
        // A move changes a color where the kind has one, and a stroke where the kind has an outline.
        FrameKey(name: "color", value: .word, group: false) { _, keys in keys.contains("color") },
        FrameKey(name: "stroke", value: .word, group: false) { _, keys in keys.contains("stroke") },
        FrameKey(name: "stroke_width", value: .number, group: false) { _, keys in keys.contains("stroke_width") },
        FrameKey(name: "radius", value: .number, group: false) { kind, _ in ["rect", "polygon", "star", "path"].contains(kind) },
        // A share of an outline: every kind the paint keys paint gives one.
        FrameKey(name: "draw", value: .number, group: false) { _, keys in keys.contains("stroke") },
        FrameKey(name: "text", value: .wordOrNumber, group: false) { kind, _ in kind == "text" },
        // A thing's place among the things beside it in this frame, larger in front (`DrawOrder`).
        FrameKey(name: "z", value: .number, group: true) { _, _ in true },
    ]

    /// The keys of a `frame`, in the order they are worked out.
    public static let frameKeys = frameKeyTable.map(\.name)

    /// The keys whose values are a pose's place, size, tilt and opacity, which a run and the sweep held from the first.
    static let poseFrameKeys: Set<String> = ["at", "size", "tilt", "opacity"]

    /// The `frame` keys a group takes, or a shape of `kind`, in the order they are worked out. A kind the engine
    /// does not know takes the keys every shape takes.
    public static func frameKeys(group: Bool, kind: String?) -> [String] {
        let keys = kind.flatMap { k in ShapeKinds.all.first { $0.name == k }?.keys } ?? []
        return frameKeyTable.filter { group ? $0.group : $0.takes(kind ?? "", keys) }.map(\.name)
    }

    static func frameKey(_ name: String) -> FrameKey? { frameKeyTable.first { $0.name == name } }

    /// A color as a word a formula reads: `#rrggbb`, or with its opacity; a gradient's first color; and none, a clear one.
    static func colorWord(_ ink: Ink?) -> Bingo.Value {
        switch ink {
        case .color(let c)?: return .word(Bingo.hexWord(c))
        case .gradient(_, let colors, _, _)? where !colors.isEmpty: return .word(Bingo.hexWord(colors[0]))
        default: return .word("#00000000")
        }
    }

    /// What `a`'s acts give its `key` in the pose `p` at `t`: the value its chain starts from, which its first link
    /// reads as `pose`.
    func given(_ a: Actor, key: String, in p: Pose, at t: Double) -> Bingo.Value {
        let written = (a.shape as? Tintable)?.written
        switch key {
        case "at": return .point(p.x, p.y)
        case "size": return .point(p.w, p.h)
        case "tilt": return .number(p.tilt)
        case "opacity": return .number(p.alpha)
        // A group's scale is in its box; a shape's beside it.
        case "scale": return a.shape == nil ? .point(p.w, p.h) : .point(p.sx, p.sy)
        case "skew": return .point(p.skewX, p.skewY)
        case "color": return Scene.colorWord(p.tint?.color ?? written?.color)
        case "stroke": return Scene.colorWord(p.tint?.stroke ?? written?.stroke)
        case "stroke_width": return .number(p.tint?.strokeWidth ?? written?.strokeWidth ?? 0)
        case "radius": return .number(Scene.writtenRadius(a.shape))
        case "draw": return .number(drawn(a, t))
        case "text": return .word((a.shape as? Word)?.text ?? "")
        case "z": return .number(a.z ?? 0)
        default: return .number(0)
        }
    }

    /// `shape` with its corners rounded by `radius` in place of its own: what a `frame.radius` formula draws. A kind
    /// with no radius is itself.
    static func withRadius(_ shape: Shape, _ radius: Double) -> Shape {
        switch shape {
        case var s as Block: s.radius = radius; return s
        case var s as PathShape: s.radius = radius; return s
        case var s as PolygonShape: s.radius = radius; return s
        case var s as StarShape: s.radius = radius; return s
        default: return shape
        }
    }

    /// The shape `a` draws standing at `p`: its own, with what its `frame` formulas give it that the pose cannot carry.
    func framedShape(_ a: Actor, _ p: Pose) -> Shape? {
        guard let shape = a.shape else { return nil }
        if let r = p.radius { return Scene.withRadius(shape, r) }
        if let line = p.text, let word = shape as? Word { return word.setting(line) }
        return shape
    }

    /// A text whose `frame.text` sets its line again in each frame takes nothing that reveals the letters of one
    /// fixed line: no `type`, no `draw`, its own or a move's, and no `frame.draw`.
    static func checkFramedText(_ a: Actor, _ t: Table) throws {
        guard a.frame["text"] != nil else { return }
        let why = "which reveals the letters of one fixed line, and its `frame.text` sets the line again in each frame"
        if a.type != nil { throw LivenError("\(t.here("type")): a text with a `frame.text` takes no `type`, \(why)") }
        if !a.draws.isEmpty { throw LivenError("\(t.here("draw")): a text with a `frame.text` takes no `draw`, its own or a move's, \(why)") }
        if a.frame["draw"] != nil { throw LivenError("\(t.here("frame.draw")): a text with a `frame.text` takes no `frame.draw`, \(why)") }
    }

    /// Why a text whose `frame.text` sets its line in each frame is not converted, by Convert to Paths or Convert to
    /// Pen Path: there is no one line to write; nil for any other thing.
    static func framedTextRefusal(_ a: Actor, address: SceneFile.Address, doing: String) -> String? {
        guard a.frame["text"] != nil else { return nil }
        return "`\(address)` sets its line again in each frame by its `frame.text`: \(doing) writes the letters of one fixed line, and this text has none"
    }

    /// The `radius` a shape is written with; 0 for a kind that has none.
    static func writtenRadius(_ shape: Shape?) -> Double {
        switch shape {
        case let s as Block: return s.radius
        case let s as PathShape: return s.radius
        case let s as PolygonShape: return s.radius
        case let s as StarShape: return s.radius
        default: return 0
        }
    }

    /// A pose standing where `a` is written: what its acts give while it is not in the frame.
    static func writtenPose(_ a: Actor) -> Pose {
        var p = Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt, alpha: a.opacity)
        p.skewX = a.skewX
        p.skewY = a.skewY
        return p
    }
}
