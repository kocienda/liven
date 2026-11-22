import AppKit

/// A graphic as a scene file declares it: shapes from the vocabulary, each with a resting pose and up to four
/// acts in order.
///
///     fly / appear   how it arrives: flown in to rest at `land`, or grown and faded in where it stands
///     move           one or more trips to another pose (a pile sorting itself, three pills closing into one)
///     tuck           the match cut: onto a cell of the real picture, fading onto it
///     exit           for a scene with no picture under it: off, or out
///
/// Times are seconds, or the name of a beat from `[beats]`, or a beat and an offset ("snap+0.3"). Every curve and
/// default duration comes from the style, so two scenes move alike without either saying so.
///
/// A `[group.<name>]` is a body: a pose and the same acts, with nothing drawn for it. A shape that says
/// `in = "<name>"` is placed in the group's space and goes where the group goes. A group is a transform on its
/// children's poses and never a layer, so a rigid group draws what the same shapes placed one by one draw.
///
/// A shape may carry an `id`, and a shape or a group that is in no group may then say `on = "<id>.<part>"`: its
/// origin is the centre of that part of the named shape as it stands at rest, and its `at` is an offset from
/// there. `fit` on such a group sets its scale from the part's width. An anchor is resolved once, when the scene
/// is read; what must follow a thing as it moves belongs in a group with it.
///
/// `blink` on a shape or a group is a gate over every other act: dark is not drawn at all. `type` on a `text` shape
/// brings its characters in one at a time, each where it stands in the whole line.
public final class Scene: Drawing {
    // Each travelling act's `ease` is its curve; nil is the curve it has always had (`fly` and `appear` out-cubic,
    // `move` and `tuck` in-out-cubic, `exit` in-cubic), called as it always was.
    struct Fly { var land: Double, flight: Double, fromX: Double, fromY: Double, spin: Double, scale: Double, fade: Double, ease: Curve? = nil, named: MoveUse? = nil }
    /// `spin` is the degrees it is turned from as it starts to grow, turning to its resting tilt.
    struct Appear { var at: Double, dur: Double, scale: Double, ease: Curve? = nil, spin: Double = 0, named: MoveUse? = nil }
    enum Enter { case still, fly(Fly), appear(Appear) }
    struct Move {
        var at: Double, stagger: Double, dur: Double
        var to: [Double]?, size: [Double]?, scale: Double?
        var tilt: Double, morph: Bool, fade: Double?, gone: Bool
        /// A thrown trip: steady across, and lifted this many px at its middle on a parabola (a ball's bounce).
        var arc: Double
        var ease: Curve? = nil
        /// Where the file writes it (`shape[3].move[1]`); nil for a move a prop file holds.
        var address: SceneFile.Address? = nil
    }
    struct Tuck { var at: Double, stagger: Double, dur: Double, cell: [Double], fit: String, light: Bool, ease: Curve? = nil }
    /// `scale` is its size at the end as a multiple of its size as it starts to leave; `spin` the degrees it turns.
    struct Exit { var at: Double, dur: Double, by: [Double], fade: Bool, ease: Curve? = nil, scale: Double = 1, spin: Double = 0, named: MoveUse? = nil }
    /// A flourish over the pose the other acts give it: an offset in place, size, tilt and dimming that is nothing at
    /// its start and its end and peaks between, on a `bump` (out and back, `count` times) or a `swing` (out to one
    /// side and the other, `count` times), dying away with `decay`. It moves nothing the other acts read.
    struct Accent {
        var at: Double, stagger: Double, dur: Double
        var scale: Double, by: [Double], tilt: Double, fade: Double
        var swing: Bool, count: Int, decay: Bool
        /// Where the file writes it (`shape[3].accent[1]`); nil for an accent a prop file holds.
        var address: SceneFile.Address? = nil
        /// The named move it is from, where it is from one; its `address` is then the use's.
        var named: MoveUse? = nil
    }
    /// Dark for `off`, lit for `on`, `count` times from `at`; then lit for good, or with `stay` false gone for good.
    struct Blink { var at: Double, on: Double, off: Double, count: Int, stay: Bool }
    /// A line of text arriving a character at a time from `at`, `cps` characters a second.
    struct TypeOn { var at: Double, cps: Double }
    struct Actor {
        var name: String
        /// Nil for a group, which draws nothing.
        var shape: Shape?
        /// For a group, `w` and `h` are both its scale, so `pose` carries a group's scale as a width.
        var x: Double, y: Double, w: Double, h: Double, tilt: Double
        var index: Double
        var shadow: Bool
        var enter: Enter
        var moves: [Move]
        var accents: [Accent] = []
        var tuck: Tuck?
        var exit: Exit?
        /// The group this one is in: an index into `groups`.
        var parent: Int?
        var blink: Blink?
        var type: TypeOn?
        /// For a group a prop's use made: the prop's name.
        var prop: String?
        /// The entry of the scene file it was built from: `shape[7]`, `group.cable`, or `shape[12]` for the group a
        /// prop's use made. Nil for a shape a prop file holds, which the scene file does not write. For a prop drawn
        /// alone it is the other way about: each shape has its address in the prop file, and the use has none.
        var address: SceneFile.Address? = nil
        /// A shape's kind, by name; empty for a group.
        var kind = ""
        /// `hide = true`: nothing of it is drawn, nor of anything in it; it keeps its place and its times.
        var hide = false
        /// `lock = true`: the app does not pick or drag it. It draws as if the key were not there.
        var lock = false
    }
    struct Pose { var x: Double, y: Double, w: Double, h: Double, tilt: Double, alpha = 1.0, morph = 0.0 }

    public let env: Env
    public let until: Double
    let actors: [Actor]
    /// The groups, in name order; each may itself be in another.
    let groups: [Actor]
    let beats: [String: Double]
    /// When the ground starts to clear; nil for a ground that stays.
    let clearAt: Double?
    /// The `[stills]`: moments of the scene kept by name. A still draws nothing and changes no frame.
    let stills: [String: Double]
    /// The names `liven check` notes as saying nothing: a shape the scene file writes that has an act but no `id`,
    /// and an `id` or group name of one or two characters. A note, never a refusal: the scene draws as it is.
    let namingNotes: [String]
    /// True for a scene in which nothing moves: no shape or group it draws, a prop's included, flies, appears,
    /// moves, tucks, exits, blinks or types, none is a shape that moves while it stands (`Shape.moves`), and the
    /// ground does not clear. `end` does not enter into it: a still with `end = 4` holds for four seconds as a
    /// movie, and one with no `end` is one frame.
    public let isStill: Bool
    /// When the last lit cell's shape is in, plus a breath: the cells' lights go out together from here.
    let allIn: Double?
    /// When every shape and group the scene file writes arrives, acts and leaves: made once, from these actors.
    public private(set) lazy var schedule: SceneSchedule = makeSchedule()

    static let glow = 0.3
    /// The keys every shape takes, beside its kind's own.
    public static let shapeKeys = ["kind", "like", "id", "at", "corner", "size", "tilt", "index", "shadow", "in", "on", "fly", "appear", "enter", "move", "accent", "tuck", "exit", "leave", "blink", "type", "hide", "lock"]
    /// The keys a group takes, and with `prop`, `id` and `with` a prop's use.
    public static let groupKeys = ["at", "tilt", "scale", "in", "on", "fit", "fly", "appear", "enter", "move", "accent", "exit", "leave", "blink", "hide", "lock"]

    public init(_ t: Table, _ env: Env) throws {
        self.env = env
        try t.only(["size", "fps", "style", "beats", "stills", "template", "group", "shape", "cells", "clear", "end", "choreography"])
        var beats: [String: Double] = [:]
        if let b = try t.table("beats") {
            for k in b.values.keys { beats[k] = try b.require(k, try b.number(k)) }
        }
        self.beats = beats
        func time(_ table: Table, _ key: String) throws -> Double? {
            guard let v = table.values[key] else { return nil }
            if let d = Table.double(v) { return d }
            guard let s = v as? String else { throw LivenError("\(table.here(key)) is a time: seconds, or a beat's name") }
            var name = s, offset = 0.0
            if let cut = s.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }) {
                name = String(s[..<cut]).trimmingCharacters(in: .whitespaces)
                guard let o = Double(s[cut...].replacingOccurrences(of: " ", with: "")) else { throw LivenError("\(table.here(key)): `\(s)` is not a beat and an offset") }
                offset = o
            }
            // Where no beat has the name, digits written out are seconds (a prop's time param leaves `"0+0.15"`).
            // Only digits: `Double` would also read `inf`, `nan` and `0x10`, which are misspelt beats, not times.
            let digits = name.hasPrefix("-") ? name.dropFirst() : Substring(name)
            let seconds = !digits.isEmpty && digits.allSatisfy({ $0 == "." || ($0.isASCII && $0.isNumber) }) ? Double(name) : nil
            var found = beats[name] ?? seconds
            if found == nil, env.alone != nil {
                // A prop drawn alone has only the beats it was handed: one it was not reads as 0, and is said.
                env.missingBeats.insert(name)
                found = 0
            }
            guard let at = found else {
                throw LivenError("\(table.here(key)) names the beat `\(name)`, which `[beats]` does not have (it has: \(beats.keys.sorted().joined(separator: ", ")))")
            }
            return offset == 0 ? at : at + offset
        }
        clearAt = try time(t, "clear") ?? beats["snap"]
        var stills: [String: Double] = [:]
        if let s = try t.table("stills") {
            for k in s.values.keys {
                guard !k.isEmpty, k.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else {
                    throw LivenError("\(s.here(k)): a still's name is letters, digits and `_`")
                }
                stills[k] = try s.require(k, try time(s, k))
            }
        }
        self.stills = stills

        let templates = try t.table("template")
        let motion = env.style.motion

        // The acts a shape and a group share, read by one piece of code each.
        func ease(_ t: Table) throws -> Curve? { try Curve.read(t.values["ease"], at: t.path.isEmpty ? "ease" : "\(t.path).ease") }
        /// A named move's use, worked out into a table holding the act it becomes; a folder's move file is then
        /// among the files the drawing was made from.
        func expand(_ use: Any, key: String, index: Int?, in s: Table, base: SceneFile.Address?) throws -> (table: Table, named: MoveUse) {
            let path = (s.path.isEmpty ? key : "\(s.path).\(key)") + (index.map { "[\($0)]" } ?? "")
            let address = base.map { SceneFile.Address($0.steps + [.key(key)] + (index.map { [.index($0)] } ?? [])) }
            let e = try env.catalog.expand(use, key: key, index: index, at: path, address: address, frame: (env.width, env.height), snap: beats["snap"], time: time)
            if let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String), let file = try env.catalog.move(named: name)?.source, !env.sources.contains(file) {
                env.sources.append(file)
            }
            return (e.table, e.named)
        }
        func readEnter(_ s: Table, x: Double, y: Double, base: SceneFile.Address?) throws -> Enter {
            var s = s
            var named: MoveUse?
            if let use = s.values["enter"] {
                for k in ["fly", "appear"] where s.has(k) { throw LivenError("\(s.here("enter")) and \(s.here(k)) are both here: a thing arrives one way") }
                (s, named) = try expand(use, key: "enter", index: nil, in: s, base: base)
            }
            if let f = try s.table("fly") {
                try f.only(["land", "from", "from_at", "flight", "spin", "scale", "fade", "ease"])
                var fx = x, fy = y
                if let abs = try f.numbers("from_at", count: [2]) { fx = abs[0]; fy = abs[1] }
                else if let off = try f.numbers("from", count: [2]) { fx = x + off[0]; fy = y + off[1] }
                else { throw LivenError("\(f.path) needs `from` (an offset from rest) or `from_at` (a place in the frame)") }
                return .fly(Fly(
                    land: try f.require("land", try time(f, "land")), flight: try f.number("flight", or: motion.flight), fromX: fx, fromY: fy,
                    spin: try f.number("spin", or: motion.spin), scale: try f.number("scale", or: 1), fade: try f.number("fade", or: 0), ease: try ease(f), named: named))
            } else if let a = try s.table("appear") {
                try a.only(["at", "dur", "scale", "ease", "spin"])
                return .appear(Appear(at: try a.require("at", try time(a, "at")), dur: try a.number("dur", or: motion.move), scale: try a.number("scale", or: 0.72), ease: try ease(a), spin: try a.number("spin", or: 0), named: named))
            }
            return .still
        }
        /// `aspect` is the shape's, for a `size` of one number; a group has no size, shape or place in a stagger.
        /// `base` is the address of what the moves are on; nil for a shape a prop file holds.
        func readMoves(_ s: Table, aspect: Double?, group: Bool, base: SceneFile.Address?) throws -> [Move] {
            var moves: [Move] = []
            for (k, m) in try s.tables("move").enumerated() {
                try m.only(group ? ["at", "dur", "to", "scale", "tilt", "fade", "gone", "arc", "ease"] : ["at", "stagger", "dur", "to", "size", "scale", "tilt", "morph", "fade", "gone", "arc", "ease"])
                var size = try m.numbers("size", count: [1, 2])
                if let one = size, one.count == 1 { size = [one[0], one[0] * (aspect ?? 1)] }
                moves.append(Move(
                    at: try m.require("at", try time(m, "at")), stagger: try m.number("stagger", or: 0), dur: try m.number("dur", or: motion.move),
                    to: try m.numbers("to", count: [2]), size: size, scale: try m.number("scale"),
                    tilt: try m.number("tilt", or: 0), morph: try m.bool("morph"), fade: try m.number("fade"), gone: try m.bool("gone"), arc: try m.number("arc", or: 0), ease: try ease(m),
                    address: base.map { SceneFile.Address($0.steps + [.key("move")] + (m.path.hasSuffix("]") ? [.index(k)] : [])) }))
            }
            return moves
        }
        /// One accent or a list of them, each written out or a named move's use; a group's take no `stagger`.
        func readAccents(_ s: Table, group: Bool, base: SceneFile.Address?) throws -> [Accent] {
            var accents: [Accent] = []
            // Each entry with its place in the file's list (nil for one written alone), and the move it is from.
            var entries: [(Table, SceneFile.Address?, MoveUse?)] = []
            let written: [(Any, Int?)]
            switch s.values["accent"] {
            case nil: written = []
            case let list as [Any]: written = list.enumerated().map { ($1, $0) }
            case let one?: written = [(one, nil)]
            }
            for (value, index) in written {
                let address = base.map { SceneFile.Address($0.steps + [.key("accent")] + (index.map { [.index($0)] } ?? [])) }
                if value is String || (value as? [String: Any])?["move"] != nil {
                    let (t, named) = try expand(value, key: "accent", index: index, in: s, base: base)
                    for c in try t.tables("accent") { entries.append((c, address, named)) }
                } else if let d = value as? [String: Any] {
                    entries.append((Table(d, path: (s.path.isEmpty ? "accent" : "\(s.path).accent") + (index.map { "[\($0)]" } ?? "")), address, nil))
                } else {
                    throw LivenError("\(s.here("accent")) must be a table, a move's name, or a list of them")
                }
            }
            for (c, address, named) in entries {
                try c.only((group ? ["at"] : ["at", "stagger"]) + ["dur", "scale", "by", "tilt", "fade", "wave", "count", "decay"])
                let wave = try c.string("wave") ?? "bump"
                guard ["bump", "swing"].contains(wave) else { throw LivenError("\(c.here("wave")) is bump or swing, not `\(wave)`") }
                let count = try c.number("count", or: 1)
                guard count == count.rounded(), (1...100).contains(count) else { throw LivenError("\(c.here("count")) is a whole number from 1 to 100") }
                let accent = Accent(
                    at: try c.require("at", try time(c, "at")), stagger: try c.number("stagger", or: 0), dur: try c.number("dur", or: motion.move),
                    scale: try c.number("scale", or: 1), by: try c.numbers("by", count: [2]) ?? [0, 0], tilt: try c.number("tilt", or: 0), fade: try c.number("fade", or: 0),
                    swing: wave == "swing", count: Int(count), decay: try c.bool("decay"),
                    address: address, named: named)
                guard accent.scale != 1 || accent.by != [0, 0] || accent.tilt != 0 || accent.fade != 0 else {
                    throw LivenError("\(c.path): an accent changes at least one of scale, by, tilt, fade")
                }
                accents.append(accent)
            }
            return accents
        }
        func readExit(_ s: Table, base: SceneFile.Address?) throws -> Exit? {
            var s = s
            var named: MoveUse?
            if let use = s.values["leave"] {
                if s.has("exit") { throw LivenError("\(s.here("leave")) and \(s.here("exit")) are both here: a thing leaves one way") }
                (s, named) = try expand(use, key: "leave", index: nil, in: s, base: base)
            }
            guard let e = try s.table("exit") else { return nil }
            try e.only(["at", "dur", "by", "fade", "ease", "scale", "spin"])
            return Exit(at: try e.require("at", try time(e, "at")), dur: try e.number("dur", or: motion.flight), by: try e.numbers("by", count: [2]) ?? [0, 0], fade: try e.bool("fade", or: true), ease: try ease(e), scale: try e.number("scale", or: 1), spin: try e.number("spin", or: 0), named: named)
        }
        func readBlink(_ s: Table) throws -> Blink? {
            guard let b = try s.table("blink") else { return nil }
            try b.only(["at", "on", "off", "count", "stay"])
            let on = try b.number("on", or: 0.5), off = try b.number("off", or: 0.4), count = try b.number("count", or: 3)
            guard on > 0 else { throw LivenError("\(b.here("on")) is more than 0: the seconds it is lit in each blink") }
            guard off > 0 else { throw LivenError("\(b.here("off")) is more than 0: the seconds it is dark in each blink") }
            guard count >= 1, count == count.rounded(), count <= 10_000 else { throw LivenError("\(b.here("count")) is a whole number, at least 1: how many times it goes dark") }
            return Blink(at: try b.require("at", try time(b, "at")), on: on, off: off, count: Int(count), stay: try b.bool("stay", or: true))
        }
        func readType(_ s: Table, characters: Int?) throws -> TypeOn? {
            guard let y = try s.table("type") else { return nil }
            guard let n = characters else { throw LivenError("\(s.here("type")): only a `text` shape can `type`") }
            try y.only(["at", "cps", "dur"])
            if y.has("cps"), y.has("dur") { throw LivenError("\(y.path) takes one of `cps`, `dur`, not both") }
            let at = try y.require("at", try time(y, "at"))
            if let dur = try y.number("dur") {
                guard dur > 0 else { throw LivenError("\(y.here("dur")) is more than 0: the seconds the whole line takes") }
                return TypeOn(at: at, cps: Double(n) / dur)
            }
            let cps = try y.number("cps", or: 20)
            guard cps > 0 else { throw LivenError("\(y.here("cps")) is more than 0: characters a second") }
            return TypeOn(at: at, cps: cps)
        }

        // Reading takes two passes, because an anchor may name a shape further down the file: first where each
        // group and shape stands at rest, then the anchors, and only then the acts, which start from settled places.
        struct On { var id: String, part: String, key: String }
        struct Rest {
            var table: Table
            /// How an error names it: `group.phone`, `shape[3]`.
            var label: String
            /// The shape's kind; empty for a group.
            var kind: String
            var shape: Shape?
            var x: Double, y: Double, w: Double, h: Double, tilt: Double
            var parent: Int?
            var on: On?
            var fit: Double?
            var address: SceneFile.Address?
        }
        /// `on = "<id>"` or `"<id>.<part>"`: an id has no dot, so the last dot starts the part, and no dot is the box.
        func readOn(_ s: Table) throws -> On? {
            guard let v = try s.string("on") else { return nil }
            if s.has("in") { throw LivenError("\(s.here("on")) beside `in`: `on` places what is in no group; inside a group, `at` is in the group's space") }
            if s.has("corner") { throw LivenError("\(s.here("on")) beside `corner`: with `on`, `at` is an offset from the part's centre") }
            guard let dot = v.lastIndex(of: ".") else { return On(id: v, part: "box", key: s.here("on")) }
            return On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: s.here("on"))
        }

        // A prop's use becomes a group and the prop's shapes, where the use stood.
        let expanded = try Props.expand(try t.tables("shape"), env: env)

        // The groups, in name order (those written under `[group]` and those the props' uses made), and then
        // which is in which.
        var groupRest: [Rest] = []
        var groupNames: [String] = []
        var groupProps: [String?] = []
        do {
            var tables = expanded.groups
            if let table = try t.table("group") {
                for name in table.values.keys {
                    let g = try table.require(name, try table.table(name))
                    if name.contains(".") { throw LivenError("`group.\"\(name)\"`: a group's name cannot have a dot, which `on` reads as the start of a part") }
                    try g.only(Scene.groupKeys)
                    if let use = tables[name] { throw LivenError("\(use.here("id")): `\(name)` is already a group's name or another shape's `id`") }
                    tables[name] = g
                }
            }
            for name in tables.keys.sorted() {
                let g = tables[name]!
                let on = try readOn(g)
                let fit = try g.number("fit")
                if let fit {
                    if on == nil { throw LivenError("\(g.here("fit")) needs `on`: it is the width the group's children were written for, of the part the group is placed on") }
                    if g.has("scale") { throw LivenError("\(g.here("fit")) beside `scale`: `fit` sets the group's scale") }
                    if fit <= 0 { throw LivenError("\(g.here("fit")) must be more than 0") }
                }
                let at = on == nil ? try g.require("at", try g.numbers("at", count: [2])) : try g.numbers("at", count: [2]) ?? [0, 0]
                let scale = try g.number("scale", or: 1)
                // A prop drawn alone is the file on show: the use that places it is written nowhere.
                let address = expanded.props[name] == nil ? SceneFile.Address([.key("group"), .key(name)]) : env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                groupRest.append(Rest(table: g, label: expanded.props[name] == nil ? "group.\(name)" : g.path, kind: "", shape: nil, x: at[0], y: at[1], w: scale, h: scale, tilt: try g.number("tilt", or: 0), parent: nil, on: on, fit: fit, address: address))
                groupNames.append(name)
                groupProps.append(expanded.props[name])
            }
        }
        func group(_ table: Table) throws -> Int? {
            guard let name = try table.string("in") else { return nil }
            guard let i = groupNames.firstIndex(of: name) else {
                throw LivenError("\(table.here("in")) names the group `\(name)`, which `[group]` does not have (it has: \(groupNames.joined(separator: ", ")))")
            }
            return i
        }
        for i in groupRest.indices { groupRest[i].parent = try group(groupRest[i].table) }
        for i in groupRest.indices {
            var chain = [i]
            while let up = groupRest[chain.last!].parent {
                chain.append(up)
                if up == i { throw LivenError("`group.\(groupNames[i])` is inside itself (\(chain.map { groupNames[$0] }.joined(separator: " → ")))") }
                if chain.count > groupRest.count { break }      // a circle further up, reported under its own name
            }
        }

        // The shapes at rest. A group's name and a shape's `id` are one set of names.
        var shapeRest: [Rest] = []
        var ids: [String: Int] = [:]
        var names = Set(groupNames)
        for (n, raw) in expanded.shapes.enumerated() {
            var s = raw
            if let like = try raw.string("like") {
                guard let base = try templates?.table(like) else { throw LivenError("\(raw.here("like")) names the template `\(like)`, which `[template]` does not have") }
                s = Table(deepMerge(base.values, raw.values), path: raw.path)
            }
            let kind = try ShapeKinds.kind(try s.require("kind", try s.string("kind")))
            if s.has("fit") { throw LivenError("\(s.here("fit")): only a group can `fit`; a shape has its `size`") }
            try s.only(Scene.shapeKeys + kind.keys)
            let shape = try kind.make(s, env)
            let on = try readOn(s)
            let parent = try group(s)
            if parent != nil, s.has("tuck") { throw LivenError("\(s.here("tuck")): a shape in a group cannot `tuck`: a tuck goes to a rect of the frame") }

            // The resting pose.
            var w: Double, h: Double
            if let one = Table.double(s.values["size"]) {
                w = one
                h = one * (shape.aspect ?? 1)
            } else {
                let wh = try s.require("size", try s.numbers("size", count: [2]))
                w = wh[0]; h = wh[1]
            }
            var x: Double, y: Double
            if let c = try s.numbers("corner", count: [2]) {
                x = c[0] + w / 2; y = c[1] + h / 2
            } else if on != nil {
                let c = try s.numbers("at", count: [2]) ?? [0, 0]
                x = c[0]; y = c[1]
            } else {
                let c = try s.require("at", try s.numbers("at", count: [2]))
                x = c[0]; y = c[1]
            }
            if let id = try s.string("id") {
                if id.contains(".") { throw LivenError("\(s.here("id")) cannot have a dot, which `on` reads as the start of a part") }
                if names.contains(id) { throw LivenError("\(s.here("id")): `\(id)` is already a group's name or another shape's `id`") }
                names.insert(id)
                ids[id] = n
            }
            // A prop's shapes are the children of its use's group: the scene file writes the use, not them. Drawn
            // alone, the prop file is the file, and each has its own entry's address there.
            let address: SceneFile.Address?
            if parent.flatMap({ groupProps[$0] }) == nil {
                address = try SceneFile.Address(parsing: raw.path)
            } else {
                address = env.alone == nil ? nil : expanded.indices[n].map { SceneFile.Address([.key("shape"), .index($0)]) }
            }
            shapeRest.append(Rest(table: s, label: "shape[\(n)]", kind: kind.name, shape: shape, x: x, y: y, w: w, h: h, tilt: try s.number("tilt", or: 0), parent: parent, on: on, fit: nil, address: address))
        }

        // The anchors: each resolved once, at rest, on first need, so a target may come later in the file and may
        // itself be placed on another. `busy` is what is being placed now, which is how a circle is seen.
        var settled: Set<String> = [], busy: Set<String> = []
        func turned(_ x: Double, _ y: Double, by tilt: Double) -> (Double, Double) {
            let r = tilt * .pi / 180
            return (x * cos(r) - y * sin(r), x * sin(r) + y * cos(r))
        }
        /// The centre of a part of a shape as the shape stands at rest, in the frame, and the part's width there.
        func anchor(_ on: On) throws -> (x: Double, y: Double, width: Double) {
            guard let n = ids[on.id] else {
                throw LivenError("\(on.key) names `\(on.id)`, which no shape's `id` is (there are: \(ids.keys.sorted().joined(separator: ", ")))")
            }
            try settleShape(n)
            let target = shapeRest[n]
            var parts = target.shape?.parts(w: target.w, h: target.h) ?? [:]
            parts["box"] = CGRect(x: -target.w / 2, y: -target.h / 2, width: target.w, height: target.h)
            guard let part = parts[on.part] else {
                throw LivenError("\(on.key): a `\(target.kind)` has no part `\(on.part)` (it has: \(parts.keys.sorted().joined(separator: ", ")))")
            }
            var x = Double(part.midX), y = Double(part.midY), width = Double(part.width)
            if target.tilt != 0 { (x, y) = turned(x, y, by: target.tilt) }
            x = target.x + x
            y = target.y + y
            // Up through the groups the target is in, as each stands at rest: the mapping a child's pose takes.
            var up = target.parent
            while let i = up {
                try settleGroup(i)
                let g = groupRest[i]
                if g.tilt == 0 && g.w == 1 {
                    x = g.x + x
                    y = g.y + y
                } else if g.tilt == 0 {
                    x = g.x + g.w * x
                    y = g.y + g.w * y
                } else {
                    (x, y) = turned(x, y, by: g.tilt)
                    x = g.x + g.w * x
                    y = g.y + g.w * y
                }
                width *= g.w
                up = g.parent
            }
            return (x, y, width)
        }
        func settleGroup(_ i: Int) throws {
            let key = "group \(i)"
            if settled.contains(key) { return }
            if let on = groupRest[i].on {
                if busy.contains(key) { throw LivenError("`\(groupRest[i].label)` is placed on `\(on.id)`, which is inside it") }
                busy.insert(key)
                let a = try anchor(on)
                groupRest[i].x = a.x + groupRest[i].x
                groupRest[i].y = a.y + groupRest[i].y
                if let fit = groupRest[i].fit {
                    groupRest[i].w = a.width / fit
                    groupRest[i].h = a.width / fit
                }
                busy.remove(key)
            }
            settled.insert(key)
        }
        func settleShape(_ n: Int) throws {
            let key = "shape \(n)"
            if settled.contains(key) { return }
            if let on = shapeRest[n].on {
                if busy.contains(key) { throw LivenError("\(on.key): `\(on.id)` is itself placed on this shape") }
                busy.insert(key)
                let a = try anchor(on)
                shapeRest[n].x = a.x + shapeRest[n].x
                shapeRest[n].y = a.y + shapeRest[n].y
                busy.remove(key)
            }
            settled.insert(key)
        }
        for i in groupRest.indices { try settleGroup(i) }
        for n in shapeRest.indices { try settleShape(n) }

        // The acts, from where each now stands.
        var groups: [Actor] = []
        var namingNotes: [String] = []
        /// A name of one or two characters, which nobody reading the timeline can follow.
        func short(_ name: String) -> Bool { name.count <= 2 }
        for (i, r) in groupRest.enumerated() {
            groups.append(Actor(
                name: groupNames[i], shape: nil, x: r.x, y: r.y, w: r.w, h: r.h, tilt: r.tilt, index: 0, shadow: false,
                enter: try readEnter(r.table, x: r.x, y: r.y, base: r.address), moves: try readMoves(r.table, aspect: nil, group: true, base: r.address), accents: try readAccents(r.table, group: true, base: r.address), tuck: nil, exit: try readExit(r.table, base: r.address), parent: r.parent, blink: try readBlink(r.table), prop: groupProps[i], address: r.address,
                hide: try r.table.bool("hide"), lock: try r.table.bool("lock")))
            // A prop's use with no `id` is named for its prop and its count, `phone#1`; drawn alone it is written nowhere.
            guard r.address != nil else { continue }
            let name = groupNames[i]
            if let prop = groupProps[i], name.hasPrefix(prop + "#"), name.dropFirst(prop.count + 1).allSatisfy(\.isNumber) {
                if Scene.acts(groups[i]) { namingNotes.append("\(r.label), a use of the prop `\(prop)` with acts, has no `id`") }
            } else if short(name) {
                namingNotes.append("`\(name)` (\(r.label)) is too short to say what it is")
            }
        }
        var actors: [Actor] = []
        for (n, r) in shapeRest.enumerated() {
            let s = r.table
            guard let shape = r.shape else { continue }
            let enter = try readEnter(s, x: r.x, y: r.y, base: r.address)
            let moves = try readMoves(s, aspect: shape.aspect, group: false, base: r.address)

            var tuck: Tuck?
            if let k = try s.table("tuck") {
                try k.only(["cell", "at", "stagger", "dur", "fit", "light", "ease"])
                let fit = try k.string("fit") ?? (shape.aspect == nil ? "rect" : "width")
                guard ["rect", "width", "box"].contains(fit) else { throw LivenError("\(k.here("fit")) is one of rect, width, box") }
                guard let at = try time(k, "at") ?? beats["snap"] else { throw LivenError("\(k.path) needs `at`, or a beat named `snap`") }
                tuck = Tuck(
                    at: at, stagger: try k.number("stagger", or: 0), dur: try k.number("dur", or: motion.tuck),
                    cell: try env.rect(k.values["cell"], in: \.cells, what: "\(k.path): `cell`"), fit: fit, light: try k.bool("light"), ease: try ease(k))
            }

            let exit = try readExit(s, base: r.address)

            actors.append(Actor(
                name: "\(r.kind) \(n + 1)", shape: shape, x: r.x, y: r.y, w: r.w, h: r.h, tilt: r.tilt,
                index: try s.number("index", or: Double(n)), shadow: try s.bool("shadow", or: true),
                enter: enter, moves: moves, accents: try readAccents(s, group: false, base: r.address), tuck: tuck, exit: exit, parent: r.parent, blink: try readBlink(s), type: try readType(s, characters: shape.characters), address: r.address, kind: r.kind,
                hide: try s.bool("hide"), lock: try s.bool("lock")))
            // A prop's shapes are the prop file's to name, and take no `id` in the scene.
            if r.address != nil, r.parent.flatMap({ groupProps[$0] }) == nil {
                if let id = try s.string("id") {
                    if short(id) { namingNotes.append("`\(id)` (\(r.label)) is too short to say what it is") }
                } else if Scene.acts(actors[actors.count - 1]) {
                    namingNotes.append("\(r.label), a \(r.kind) with acts, has no `id`")
                }
            }
        }
        // A scene with no shapes yet is its ground alone, which is where a new one in the app starts.
        self.actors = actors
        self.groups = groups
        self.namingNotes = namingNotes

        let lit = actors.compactMap { a in a.tuck.flatMap { $0.light ? $0.at + a.index * $0.stagger + $0.dur : nil } }
        allIn = lit.max().map { $0 + 0.02 }

        let still = clearAt == nil && !actors.contains(where: Scene.moves) && !groups.contains(where: Scene.moves)
        isStill = still
        if let end = try time(t, "end") {
            until = end
        } else if still {
            // Nothing moves, so nothing has to leave: the scene is the one frame it always is.
            until = 0
        } else {
            var last = 0.0
            for a in actors {
                let gone = Scene.gone(a, groups: groups)
                guard gone.isFinite else {
                    throw LivenError("\(a.name) never leaves (no tuck, no exit, no move with `gone`, no blink with `stay = false`), so the scene has no end: give `end` at the top of the file")
                }
                last = max(last, gone)
            }
            if let allIn { last = max(last, allIn + Scene.glow) }
            if let clearAt { last = max(last, clearAt + motion.clear) }
            until = last
        }
    }

    /// True for an actor with any act of its own, an arrival, a move, a tuck, an exit, a blink or a typing, and for
    /// one whose shape moves while it stands.
    private static func moves(_ a: Actor) -> Bool {
        acts(a) || a.shape?.moves == true
    }

    /// True for an actor with any act of its own: an arrival, a move, a tuck, an exit, a blink or a typing.
    private static func acts(_ a: Actor) -> Bool {
        if case .still = a.enter {} else { return true }
        return !a.moves.isEmpty || !a.accents.isEmpty || a.tuck != nil || a.exit != nil || a.blink != nil || a.type != nil
    }

    /// When an actor leaves the frame for good: the earliest leaving of its own and of every group it is in. It is
    /// static, and handed the groups, because `init` asks it for the scene's end before the scene is whole.
    static func gone(_ a: Actor, groups: [Actor]) -> Double {
        var g = leaves(a)
        var up = a.parent
        while let i = up {
            g = min(g, leaves(groups[i]))
            up = groups[i].parent
        }
        return g
    }

    /// When an actor's own acts take it out of the frame.
    private static func leaves(_ a: Actor) -> Double {
        var g = Double.infinity
        for m in a.moves where m.gone { g = min(g, m.at + a.index * m.stagger + m.dur) }
        if let k = a.tuck { g = min(g, k.at + a.index * k.stagger + k.dur) }
        if let e = a.exit { g = min(g, e.at + e.dur) }
        if let b = a.blink, !b.stay { g = min(g, b.at + Double(b.count - 1) * (b.on + b.off)) }
        return g
    }

    /// True while a blink of the actor's own, or of a group it is in, has it dark: not drawn at all.
    func dark(_ a: Actor, _ t: Double) -> Bool {
        if let b = a.blink, Scene.dark(b, t) { return true }
        var up = a.parent
        while let i = up {
            if let b = groups[i].blink, Scene.dark(b, t) { return true }
            up = groups[i].parent
        }
        return false
    }

    /// Cycle `i` is dark from `at + i·(on + off)` for `off` seconds; with `stay` false the last one never ends.
    static func dark(_ b: Blink, _ t: Double) -> Bool {
        for i in 0..<b.count {
            let start = b.at + Double(i) * (b.on + b.off)
            if t < start { return false }
            if t < start + b.off || (!b.stay && i == b.count - 1) { return true }
        }
        return false
    }

    /// How many of a typing line's characters are there at `t`: none before `at`, one at `at`, then `cps` a second
    /// up to them all. Nil for an actor that does not type.
    func typed(_ a: Actor, _ t: Double) -> Int? {
        guard let y = a.type, let n = a.shape?.characters else { return nil }
        if t < y.at { return 0 }
        return Int(min(Double(n), floor((t - y.at) * y.cps) + 1))
    }

    /// Where an actor is at `t`, and how long it has been at rest; nil while it is not in the frame.
    func pose(_ a: Actor, _ t: Double) -> (Pose, Double?)? {
        var p = Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt)
        var since: Double? = t
        switch a.enter {
        case .still:
            break
        case .fly(let e):
            let start = e.land - e.flight
            if t < start { return nil }
            if t < e.land {
                let u = e.ease?.value((t - start) / e.flight) ?? outCubic((t - start) / e.flight)
                p.x = lerp(e.fromX, a.x, u)
                p.y = lerp(e.fromY, a.y, u)
                p.tilt = lerp(a.tilt * e.spin, a.tilt, u)
                if e.scale != 1 {
                    p.w = lerp(a.w * e.scale, a.w, u)
                    p.h = lerp(a.h * e.scale, a.h, u)
                }
                if e.fade > 0 { p.alpha = clamp((t - start) / e.fade) }
                since = nil
            } else {
                since = t - e.land
            }
        case .appear(let e):
            // Up from a smaller self and out of nothing, over the back two thirds of the move it answers.
            if t < e.at + e.dur * 0.3 { return nil }
            p.alpha = clamp(((t - e.at) / e.dur - 0.3) / 0.6)
            let grow = e.ease?.value((t - e.at - e.dur * 0.3) / (e.dur * 0.9)) ?? outCubic((t - e.at - e.dur * 0.3) / (e.dur * 0.9))
            p.w = lerp(a.w * e.scale, a.w, grow)
            p.h = lerp(a.h * e.scale, a.h, grow)
            if e.spin != 0 { p.tilt = a.tilt + e.spin * (1 - grow) }
            since = t - e.at
        }

        // `rest` is where the actor stands once every move so far has run its course: the next act starts from it.
        var rest = Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt)
        for m in a.moves {
            let leave = m.at + a.index * m.stagger
            var after = rest
            if let to = m.to { after.x = to[0]; after.y = to[1] }
            if let size = m.size { after.w = size[0]; after.h = size[1] } else if let k = m.scale { after.w = rest.w * k; after.h = rest.h * k }
            after.tilt = m.tilt
            if m.morph { after.morph = 1 }
            if t > leave {
                if m.gone && t >= leave + m.dur { return nil }
                let raw = (t - leave) / m.dur
                // With an `ease`, it is the move's one curve: the throw's travel follows it too.
                let u = m.ease?.value(raw) ?? inOutCubic(raw)
                if m.arc != 0 {
                    let v = m.ease?.value(raw) ?? clamp(raw)
                    p.x = lerp(rest.x, after.x, v)
                    p.y = lerp(rest.y, after.y, v) - m.arc * 4 * v * (1 - v)
                } else {
                    p.x = lerp(rest.x, after.x, u)
                    p.y = lerp(rest.y, after.y, u)
                }
                if m.size != nil {
                    p.w = lerp(rest.w, after.w, u)
                    p.h = lerp(rest.h, after.h, u)
                } else if let k = m.scale {
                    let s = lerp(1, k, u)
                    p.w = rest.w * s
                    p.h = rest.h * s
                }
                p.tilt = lerp(rest.tilt, m.tilt, u)
                if m.morph { p.morph = u }
                if let f = m.fade { p.alpha = 1 - clamp((raw - f) / (1 - f)) }
            }
            rest = after
        }

        if let k = a.tuck {
            let leave = k.at + a.index * k.stagger
            if t >= leave + k.dur { return nil }
            if t > leave {
                let raw = (t - leave) / k.dur
                let u = k.ease?.value(raw) ?? inOutCubic(raw)
                let cell = k.cell
                p.x = lerp(rest.x, cell[0] + cell[2] / 2, u)
                p.y = lerp(rest.y, cell[1] + cell[3] / 2, u)
                switch k.fit {
                case "box":
                    p.w = lerp(rest.w, max(cell[2], cell[3]) * (a.shape?.inkShare ?? 1), u)
                    p.h = p.w
                case "width":
                    p.w = lerp(rest.w, cell[2], u)
                    p.h = p.w * (rest.h / rest.w)
                default:
                    p.w = lerp(rest.w, cell[2], u)
                    p.h = lerp(rest.h, cell[3], u)
                }
                p.tilt = lerp(rest.tilt, 0, u)
                p.morph = rest.morph
                // On the real thing for the last third of the trip, and fading onto it.
                p.alpha = 1 - clamp((raw - 0.7) / 0.3)
            }
        }

        if let e = a.exit {
            if t >= e.at + e.dur { return nil }
            if t > e.at {
                let raw = (t - e.at) / e.dur
                let u = e.ease?.value(raw) ?? inCubic(raw)
                p.x += e.by[0] * u
                p.y += e.by[1] * u
                if e.scale != 1 {
                    let k = lerp(1, e.scale, u)
                    p.w *= k
                    p.h *= k
                }
                if e.spin != 0 { p.tilt += e.spin * u }
                if e.fade { p.alpha *= 1 - clamp(raw) }
            }
        }

        // An accent is an offset from the pose every other act has given, and nothing outside its own time.
        for c in a.accents {
            let u = (t - c.at - a.index * c.stagger) / c.dur
            guard u > 0, u < 1 else { continue }
            let n = Double(c.count)
            var w = c.swing ? sin(2 * .pi * n * u) : abs(sin(.pi * n * u))
            if c.decay { w *= 1 - u }
            p.x += c.by[0] * w
            p.y += c.by[1] * w
            if c.scale != 1 {
                p.w *= 1 + (c.scale - 1) * w
                p.h *= 1 + (c.scale - 1) * w
            }
            p.tilt += c.tilt * w
            if c.fade != 0 { p.alpha *= clamp(1 - c.fade * w) }
        }
        return (p, since)
    }

    /// Where an actor is in the frame at `t`: its pose in its group's space, mapped through the group's pose in the
    /// frame, and so on up. Nil while it, or any group it is in, is not in the frame; and it has no time at rest
    /// while a group it is in is still in flight.
    ///
    /// An untilted group adds without rotating and an unscaled one without multiplying, which keeps the arithmetic
    /// of the same shapes placed one by one.
    func framePose(_ a: Actor, _ t: Double) -> (Pose, Double?)? {
        guard let (l, since) = pose(a, t) else { return nil }
        guard let i = a.parent else { return (l, since) }
        guard let (g, groupSince) = framePose(groups[i], t) else { return nil }
        var p = l
        let s = g.w
        if g.tilt == 0 && s == 1 {
            p.x = g.x + l.x
            p.y = g.y + l.y
        } else if g.tilt == 0 {
            p.x = g.x + s * l.x
            p.y = g.y + s * l.y
        } else {
            let r = g.tilt * .pi / 180
            p.x = g.x + s * (l.x * cos(r) - l.y * sin(r))
            p.y = g.y + s * (l.x * sin(r) + l.y * cos(r))
        }
        if s != 1 {
            p.w = l.w * s
            p.h = l.h * s
        }
        p.tilt = l.tilt + g.tilt
        p.alpha = l.alpha * g.alpha
        return (p, groupSince == nil ? nil : since)
    }

    /// The scale an actor's groups give it at rest.
    func restScale(_ a: Actor) -> Double {
        var s = 1.0
        var up = a.parent
        while let i = up {
            s *= groups[i].w
            up = groups[i].parent
        }
        return s
    }

    /// Whether an actor says `hide = true`, or a group it is in does at any depth.
    func hidden(_ a: Actor) -> Bool { a.hide || above(a).contains { groups[$0].hide } }

    /// Whether an actor says `lock = true`, or a group it is in does at any depth.
    func locked(_ a: Actor) -> Bool { a.lock || above(a).contains { groups[$0].lock } }

    /// The groups an actor is in, nearest first. A prop drawn alone is the file on show, so the use that places it,
    /// hidden or locked in the scene or not, is not among them.
    private func above(_ a: Actor) -> [Int] {
        var out: [Int] = [], up = a.parent
        while let i = up, out.count <= groups.count {
            if env.alone == nil || groups[i].prop == nil { out.append(i) }
            up = groups[i].parent
        }
        return out
    }

    func groundAlpha(_ t: Double) -> Double {
        guard let clearAt else { return 1 }
        return 1 - clamp((t - clearAt) / env.style.motion.clear)
    }

    /// The shapes as they stand at `t`, over whatever is already in `ctx`. `ground` is how much of the ground is
    /// still there (the shadows go with it); `shadowScale` is for a still that draws the scene smaller. `scale` is
    /// how many times its size the whole frame is drawn: `ctx` is already scaled by it, and since a shadow's
    /// offset and blur are not, every shadow is multiplied by it here.
    func paint(_ ctx: CGContext, _ t: Double, ground: Double, shadowScale: Double, scale: Double = 1) throws {
        let shadow = env.style.shadow
        for a in actors {
            // A hidden thing, or one in a hidden group, draws nothing: not its shape, not its cell's light.
            if hidden(a) { continue }
            if let k = a.tuck, k.light, let allIn {
                // The cell's light: up as its shape arrives, held, then down with every other cell's on one clock.
                // The frame it is drawn in is fixed, so the camera under it must be still until it is out.
                let arrive = k.at + a.index * k.stagger + k.dur
                let lit = clamp((t - (arrive - 0.12)) / 0.12) * (1 - clamp((t - allIn) / Scene.glow))
                if lit > 0 {
                    let r = CGRect(x: k.cell[0] - 6, y: k.cell[1] - 6, width: k.cell[2] + 12, height: k.cell[3] + 12)
                    ctx.saveGState()
                    ctx.setShadow(offset: .zero, blur: 18 * scale, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.9 * lit))
                    ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: lit))
                    ctx.setLineWidth(3)
                    ctx.addPath(CGPath(roundedRect: r, cornerWidth: 12, cornerHeight: 12, transform: nil))
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
            guard let shape = a.shape, let (p, since) = a.parent == nil ? pose(a, t) : framePose(a, t) else { continue }
            if a.blink != nil || a.parent != nil, dark(a, t) { continue }
            // A typing line: nothing of it before its first character, and once whole it is an untyped line.
            let shown = typed(a, t)
            if shown == 0 { continue }
            var land = 0.0
            if case .fly(let e) = a.enter { land = e.land } else if case .appear(let e) = a.enter { land = e.at }
            let frame = ShapeFrame(w: p.w, h: p.h, alpha: p.alpha, morph: p.morph, sinceLand: since, t: t, land: land, gone: Scene.gone(a, groups: groups), restW: a.parent == nil ? a.w : a.w * restScale(a), typed: shown.flatMap { $0 < (shape.characters ?? 0) ? $0 : nil }, scale: scale)
            ctx.saveGState()
            if shape.composited {
                if a.shadow {
                    ctx.setShadow(offset: CGSize(width: 0, height: shadow.dy * shadowScale * scale), blur: shadow.blur * shadowScale * scale, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: shadow.alpha * ground))
                }
                ctx.translateBy(x: p.x, y: p.y)
                if p.tilt != 0 { ctx.rotate(by: p.tilt * .pi / 180) }
                if p.alpha > 0 {
                    ctx.saveGState()
                    ctx.setAlpha(p.alpha)
                    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
                    try shape.draw(ctx, frame, env)
                    ctx.endTransparencyLayer()
                    ctx.restoreGState()
                }
            } else {
                ctx.translateBy(x: p.x, y: p.y)
                ctx.rotate(by: p.tilt * .pi / 180)
                try shape.draw(ctx, frame, env)
            }
            ctx.restoreGState()
        }
    }

    public func image(at t: Double, panels: [Panel]) throws -> CGImage {
        if panels.isEmpty { return try image(at: t, scale: 1, ground: true) }
        let ctx = try makeCanvas(env.width, env.height)
        drawGround(ctx, env, 1)
        for panel in panels {
            ctx.saveGState()
            ctx.translateBy(x: env.width / 2, y: panel.to)
            ctx.scaleBy(x: panel.scale, y: panel.scale)
            ctx.translateBy(x: -env.width / 2, y: -panel.from)
            try paint(ctx, panel.t, ground: 1, shadowScale: panel.scale)
            ctx.restoreGState()
        }
        guard let image = ctx.makeImage() else { throw LivenError("could not make the frame at t = \(t)") }
        return image
    }

    /// The frame at `t`, `scale` times its size. The ground a moment has is the ground as it stands then, partly
    /// clear if it is clearing; with `ground` false none is drawn, and the shapes keep the shadows they have.
    public func image(at t: Double, scale: Double, ground: Bool) throws -> CGImage {
        let ctx = try scale == 1 ? makeCanvas(env.width, env.height) : makeCanvas(env.width, env.height, pixels: pixels(scale: scale))
        let there = groundAlpha(t)
        if ground { drawGround(ctx, env, there) }
        try paint(ctx, t, ground: there, shadowScale: 1, scale: scale)
        guard let image = ctx.makeImage() else { throw LivenError("could not make the frame at t = \(t)") }
        return image
    }

    public var summary: [String] {
        func s(_ x: Double) -> String { String(format: "%.2f", x) }
        var out = ["style \(env.style.name), \(Int(env.width)) × \(Int(env.height)) at \(Int(env.fps)) fps, \(frames) frames, to \(s(until)) s"]
        if !beats.isEmpty { out.append("beats: " + beats.sorted { $0.value < $1.value }.map { "\($0.key) \(s($0.value))" }.joined(separator: ", ")) }
        func acts(_ a: Actor) -> String {
            var acts: [String] = []
            switch a.enter {
            case .still: acts.append("there from 0")
            case .fly(let e): acts.append("lands \(s(e.land))")
            case .appear(let e): acts.append("appears \(s(e.at))")
            }
            for m in a.moves { acts.append("moves \(s(m.at + a.index * m.stagger))" + (m.gone ? " and goes" : "")) }
            for c in a.accents { acts.append("accents \(s(c.at + a.index * c.stagger))") }
            if let k = a.tuck { acts.append("tucks \(s(k.at + a.index * k.stagger))") }
            if let e = a.exit { acts.append("exits \(s(e.at))") }
            if let b = a.blink { acts.append("blinks \(s(b.at))") }
            if let y = a.type { acts.append("types \(s(y.at))") }
            return acts.joined(separator: ", ")
        }
        for g in groups {
            let notes = [g.prop.map { "prop \($0)" }, g.parent.map { "in \(groups[$0].name)" }, g.hide ? "hide" : nil, g.lock ? "lock" : nil].compactMap { $0 }
            out.append("  group \(g.name)\(notes.isEmpty ? "" : " (\(notes.joined(separator: ", ")))"): \(acts(g))")
        }
        for a in actors {
            let notes = [a.parent.map { "in \(groups[$0].name)" }, a.hide ? "hide" : nil, a.lock ? "lock" : nil].compactMap { $0 }
            out.append("  \(a.name)\(notes.isEmpty ? "" : " (\(notes.joined(separator: ", ")))"): \(acts(a))")
        }
        if !namingNotes.isEmpty {
            out.append("note: names that say nothing; give each thing an `id` that says what it is, such as `ivory-die` (the scene draws as it is):")
            out += namingNotes.map { "  " + $0 }
        }
        return out
    }
}
