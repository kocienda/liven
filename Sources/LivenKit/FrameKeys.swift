import CoreGraphics
import Foundation

/// The keys a `frame` formula may set, each with the kind of value its formula gives and the things that take it.
struct FrameKey {
    /// The kinds of value a key's formula may give.
    enum Value {
        case number, point, numberOrPoint, word, wordOrNumber, points, point3, points3
        /// A turn in depth: three numbers of degrees, `[x, y, z]`, or a turn Bingo made.
        case turn

        func accepts(_ v: Bingo.Value) -> Bool {
            switch (self, v) {
            case (.points, .list(let parts)):
                return parts.allSatisfy { if case .point = $0 { return true } else { return false } }
            case (.points3, .list(let parts)):
                return parts.allSatisfy { if case .point3 = $0 { return true } else { return false } }
            case (.number, .number), (.point, .point), (.numberOrPoint, .number), (.numberOrPoint, .point),
                 (.word, .word), (.wordOrNumber, .word), (.wordOrNumber, .number), (.point3, .point3),
                 (.turn, .point3), (.turn, .turn): return true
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
            case .points: return "a list of points"
            case .point3: return "a point in depth, `[x, y, z]`"
            case .points3: return "a list of points in depth, `[[x, y, z], …]`"
            case .turn: return "a turn, `[x, y, z]` degrees or `turning(…)`"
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

/// Each `frame` key's place in `Scene.frameKeyTable`, by which a pose's `FrameValues` is written and read with no key
/// looked up by name. `FrameKeysTests` holds each equal to the table.
enum FrameSlot {
    static let at = 0, size = 1, tilt = 2, opacity = 3, scale = 4, skew = 5, color = 6, stroke = 7, strokeWidth = 8
    static let radius = 9, draw = 10, text = 11, z = 12, from = 13, to = 14, width = 15, swell = 16, through = 17
    static let depth = 18, turn = 19, travel = 20, glow = 21, press = 22, rise = 23, points = 24
}

/// What the `frame` formulas gave a pose's keys beyond place, size, tilt and opacity, by the key's place in
/// `Scene.frameKeyTable`: a mask of the keys set and their values in the order they were first set. Empty, it holds no
/// storage, as an empty dictionary held none; its first value makes one array, as a dictionary's first value made
/// one table. A pose sets a handful of keys, so a read walks a few entries and hashes nothing.
struct FrameValues: Sequence {
    private var mask: UInt64 = 0
    private var slots: ContiguousArray<(slot: Int, value: Bingo.Value)> = []

    var isEmpty: Bool { mask == 0 }
    var count: Int { slots.count }

    /// Room for `n` values before the first is set, so a pose that sets several keys makes its one array once.
    mutating func reserve(_ n: Int) {
        if slots.isEmpty, n > 0 { slots.reserveCapacity(n) }
    }

    /// The value at a key's place, nil where no formula set it.
    subscript(slot slot: Int) -> Bingo.Value? {
        get {
            guard mask & (1 << UInt64(slot)) != 0 else { return nil }
            for e in slots where e.slot == slot { return e.value }
            return nil
        }
        set {
            let bit: UInt64 = 1 << UInt64(slot)
            if mask & bit != 0, let i = slots.firstIndex(where: { $0.slot == slot }) {
                if let v = newValue { slots[i].value = v } else { slots.remove(at: i); mask &= ~bit }
            } else if let v = newValue {
                slots.append((slot, v))
                mask |= bit
            }
        }
    }

    /// The value of a key by its name, for a reader that has the name in hand and not the place.
    subscript(key: String) -> Bingo.Value? {
        Scene.frameKeys.firstIndex(of: key).flatMap { self[slot: $0] }
    }

    /// The names of the keys set, in the order they were first set.
    var keys: [String] { slots.map { Scene.frameKeys[$0.slot] } }

    func makeIterator() -> AnyIterator<(key: String, value: Bingo.Value)> {
        var i = slots.makeIterator()
        return AnyIterator { i.next().map { (key: Scene.frameKeys[$0.slot], value: $0.value) } }
    }
}

extension Scene {
    /// Every `frame` key, in the order they are worked out: the four a formula first set, then the others beside
    /// them, each appended so the index a `MomentMemo` keeps a key's values under stays put.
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
        FrameKey(name: "radius", value: .number, group: false) { kind, _ in ["rect", "polygon", "star", "path", "ball", "block"].contains(kind) },
        // A share of an outline: every kind the paint keys paint gives one.
        FrameKey(name: "draw", value: .number, group: false) { _, keys in keys.contains("stroke") },
        FrameKey(name: "text", value: .wordOrNumber, group: false) { kind, _ in kind == "text" },
        // A thing's place among the things beside it in this frame, larger in front (`DrawOrder`).
        FrameKey(name: "z", value: .number, group: true) { _, _ in true },
        // A two-ended shape's ends, which place it as its written ends do (`TwoEnds`).
        FrameKey(name: "from", value: .point, group: false) { kind, _ in TwoEndedKinds.names.contains(kind) },
        FrameKey(name: "to", value: .point, group: false) { kind, _ in TwoEndedKinds.names.contains(kind) },
        // A limb's widths at its two ends, and the swell of each side, in the units they are written in.
        FrameKey(name: "width", value: .point, group: false) { kind, _ in kind == "limb" },
        FrameKey(name: "swell", value: .numberOrPoint, group: false) { kind, _ in kind == "limb" },
        // A path's points, for a path written through points: its outline, built again from them in each frame.
        FrameKey(name: "through", value: .points, group: false) { kind, _ in kind == "path" },
        // How deep a thing stands in the world, in the units its `at` is written in (`World.swift`).
        FrameKey(name: "depth", value: .number, group: true) { _, _ in true },
        // A part's or a use's turn in depth, `[x, y, z]` degrees (`SkeletonRig.swift`): a group of a member in depth alone.
        FrameKey(name: "turn", value: .turn, group: true) { _, _ in false },
        // How far along its route a use stands, px (`RouteShape.swift`): a use of a member in depth alone.
        FrameKey(name: "travel", value: .number, group: true) { _, _ in false },
        // How much of a shape's `glow` shows, from 0 to 1, in place of its written `amount`.
        FrameKey(name: "glow", value: .number, group: false) { _, _ in true },
        // How far a mesh gives where it rests on its use's floor, px, in place of its written `press`.
        FrameKey(name: "press", value: .number, group: false) { kind, _ in kind == "mesh" },
        // How far a relief stands out from its host, px, or in where it is less than 0, in place of its written `rise`.
        FrameKey(name: "rise", value: .number, group: false) { kind, _ in kind == "relief" },
        // A cage's control points in its part's space, one for each it writes: its surface, smoothed again from them in
        // each frame by the map kept for its level (`CageSurfaces.swift`).
        FrameKey(name: "points", value: .points3, group: false) { kind, _ in kind == "mesh" },
    ]

    /// The keys of a `frame`, in the order they are worked out.
    public static let frameKeys = frameKeyTable.map(\.name)

    /// Each key's place in `frameKeys`, looked up once a key rather than searched for.
    static let frameKeyPlaces = Dictionary(frameKeys.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })

    /// `frame`'s chains in the order `frameKeys` works them out, each with its key's place in `frameKeyTable`: what a
    /// frame reads its formulas by, so a thing posed in every frame on every worker looks no key up by name.
    static func frameOrder(_ frame: [String: [Bingo.Kept]]) -> [(key: Int, chain: [Bingo.Kept])] {
        frame.compactMap { key, chain in frameKeyPlaces[key].map { (key: $0, chain: chain) } }
            .filter { !$0.chain.isEmpty }
            .sorted { $0.key < $1.key }
    }

    /// The keys whose values are a pose's place, size, tilt and opacity, which a run and the sweep held from the first.
    static let poseFrameKeys: Set<String> = ["at", "size", "tilt", "opacity"]

    /// The `frame` keys a group takes, or a shape of `kind`, in the order they are worked out. A kind the engine
    /// does not know takes the keys every shape takes. `turn` and `travel` are a group's in `depth` alone: a part or a use of a
    /// member in depth.
    public static func frameKeys(group: Bool, kind: String?, depth: Bool = false) -> [String] {
        if let known = knownFrameKeys[FrameKeysAsked(group: group, kind: kind, depth: depth)] { return known }
        return workedFrameKeys(group: group, kind: kind, depth: depth)
    }

    /// What `frameKeys` asks after: a group or a shape of a kind, flat or in depth.
    private struct FrameKeysAsked: Hashable {
        let group: Bool, kind: String?, depth: Bool
    }

    /// `frameKeys` for a group, a shape of no kind and a shape of each kind the engine knows, flat and in depth,
    /// worked out once: the load asks it of every thing with a `frame`.
    private static let knownFrameKeys: [FrameKeysAsked: [String]] = {
        var table: [FrameKeysAsked: [String]] = [:]
        for group in [false, true] {
            for kind in [nil] + ShapeKinds.all.map(\.name) {
                for depth in [false, true] {
                    table[FrameKeysAsked(group: group, kind: kind, depth: depth)] = workedFrameKeys(group: group, kind: kind, depth: depth)
                }
            }
        }
        return table
    }()

    private static func workedFrameKeys(group: Bool, kind: String?, depth: Bool) -> [String] {
        let keys = kind.flatMap { k in ShapeKinds.all.first { $0.name == k }?.keys } ?? []
        let names = frameKeyTable.filter { (group ? $0.group : $0.takes(kind ?? "", keys)) && (($0.name != "turn" && $0.name != "travel") || depth) }.map(\.name)
        // A relief is its host's surface: a formula stands it out or in, and no more.
        if !group, kind == "relief" { return names.filter { $0 == "rise" } }
        // A mesh is lofted once when the movie is read: a formula paints it and orders it, and no more.
        return !group && kind == "mesh" ? names.filter { meshFrameKeys.contains($0) } : names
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
        guard let slot = Scene.frameKeys.firstIndex(of: key) else { return .number(0) }
        return given(a, slot: slot, in: p, at: t)
    }

    /// `given` for the key at `slot` in `frameKeyTable`.
    func given(_ a: Actor, slot: Int, in p: Pose, at t: Double) -> Bingo.Value {
        let written = (a.shape as? Tintable)?.written
        switch slot {
        case FrameSlot.at: return .point(p.x, p.y)
        case FrameSlot.size: return .point(p.w, p.h)
        case FrameSlot.tilt: return .number(p.tilt)
        case FrameSlot.opacity: return .number(p.alpha)
        // A group's scale is in its box; a shape's beside it.
        case FrameSlot.scale: return a.shape == nil ? .point(p.w, p.h) : .point(p.sx, p.sy)
        case FrameSlot.skew: return .point(p.skewX, p.skewY)
        case FrameSlot.color: return Scene.colorWord(p.tint?.color ?? written?.color)
        case FrameSlot.stroke: return Scene.colorWord(p.tint?.stroke ?? written?.stroke)
        case FrameSlot.strokeWidth: return .number(p.tint?.strokeWidth ?? written?.strokeWidth ?? 0)
        case FrameSlot.radius: return .number(Scene.writtenRadius(a.shape))
        case FrameSlot.draw: return .number(drawn(a, t))
        case FrameSlot.text: return .word((a.shape as? Word)?.text ?? "")
        case FrameSlot.z: return .number(a.z ?? 0)
        case FrameSlot.depth: return .number(p.depth)
        case FrameSlot.travel: return .number(p.travel)
        case FrameSlot.glow: return .number(a.glow?.amount ?? 0)
        case FrameSlot.press: return .number((a.shape as? MeshShape)?.press ?? 0)
        case FrameSlot.rise: return .number((a.shape as? ReliefShape)?.rise ?? 0)
        case FrameSlot.turn:
            let d = Scene.degrees(of: p.turn)
            return .point3(d[0], d[1], d[2])
        // Where the acts have its ends: the pose's middle, length and tilt taken back to two points.
        case FrameSlot.from, FrameSlot.to:
            let ends = TwoEnds.ends(x: p.x, y: p.y, w: p.w, tilt: p.tilt)
            let end = slot == FrameSlot.from ? ends.from : ends.to
            return .point(end.0, end.1)
        case FrameSlot.width:
            let w = (a.shape as? LimbShape)?.width ?? [0, 0]
            return .point(w[0], w[1])
        case FrameSlot.swell:
            let s = (a.shape as? LimbShape)?.swell ?? [0, 0]
            return .point(s[0], s[1])
        case FrameSlot.through:
            let points = (a.shape as? PathShape)?.through?.points ?? []
            return .list(points.map { .point(Double($0.x), Double($0.y)) })
        case FrameSlot.points:
            let points = (a.shape as? MeshShape)?.cage?.cage.points ?? []
            return .list(points.map { .point3($0.x, $0.y, $0.z) })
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
        guard var shape = a.shape else { return nil }
        if let r = p.radius { shape = Scene.withRadius(shape, r) }
        if let line = p.text, let word = shape as? Word { shape = word.setting(line) }
        if let limb = shape as? LimbShape, let framed = Scene.framedLimb(limb, p.framed) { shape = framed }
        return shape
    }

    /// `limb` with the widths and swell a frame's `frame.width` and `frame.swell` give it; nil where it has neither.
    static func framedLimb(_ limb: LimbShape, _ framed: FrameValues) -> LimbShape? {
        var out = limb
        var changed = false
        if case .point(let w0, let w1)? = framed[slot: FrameSlot.width] { out.width = [w0, w1]; changed = true }
        if case .point(let s0, let s1)? = framed[slot: FrameSlot.swell] { out.swell = [s0, s1]; changed = true }
        return changed ? out : nil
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

    /// A `frame.glow` sets the amount of a glow the shape gives: one with no `glow` has no color or blur to show.
    static func checkFramedGlow(_ a: Actor, _ t: Table) throws {
        guard a.frame["glow"] != nil, a.glow == nil else { return }
        throw LivenError("\(t.here("frame.glow")): `frame.glow` sets how much of the shape's `glow` shows, and the shape gives none; write its `glow = { color = …, blur = … }`")
    }

    /// A line or a limb whose `frame.from` or `frame.to` places it is placed by its ends alone: no `frame.at`,
    /// `frame.size` or `frame.tilt` beside them, which would give its place a second time, and no `pivot`, which
    /// would stand it off its ends' middle. Read from the built `frame`, so a behavior's links are refused alike.
    static func checkFramedEnds(_ a: Actor, _ t: Table) throws {
        guard a.shape is any TwoEnded, a.frame["from"] != nil || a.frame["to"] != nil else { return }
        let why = "is placed by its ends, which its `frame.from` and `frame.to` give in each frame"
        for key in ["at", "size", "tilt"] where a.frame[key] != nil {
            throw LivenError("\(t.here("frame.\(key)")): a \(a.kind) whose `frame` sets its ends takes no `frame.\(key)`: it \(why)")
        }
        if a.pivot != nil {
            throw LivenError("\(t.here("pivot")): a \(a.kind) whose `frame` sets its ends takes no `pivot`: it \(why), and stands at their middle")
        }
    }

    /// A `frame.through` sets the points of a path written `through`, whose outline is built from them: a path
    /// written with `d` or built by `op` has none. Read from the built `frame`, so a behavior's links are refused alike.
    static func checkFramedThrough(_ a: Actor, _ t: Table) throws {
        guard a.frame["through"] != nil, (a.shape as? PathShape)?.through == nil else { return }
        throw LivenError("\(t.here("frame.through")): a `frame.through` sets the points of a path written `through`, and this path has no `through`")
    }

    /// A path whose `frame.through` builds its outline in each frame takes no move with `d`, which would morph an
    /// outline the formula builds again. Made over the moves once the `[[go]]`s are worked into them.
    static func checkThroughMoves(_ actors: [Actor]) throws {
        for a in actors where a.frame["through"] != nil {
            guard let m = a.moves.first(where: { $0.dTarget != nil }) else { continue }
            throw LivenError("\(m.here("d")): a path whose `frame.through` builds its outline in each frame takes no move with `d`, its own or a go's: the formula sets its points")
        }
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
