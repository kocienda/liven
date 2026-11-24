import CoreGraphics

/// States: pictures of the scene by name, `[state.<name>]`, and the `[[go]]`s that take the scene to one. A state is
/// complete: every thing any state names stands at its written values unless the state says otherwise, and the
/// scene as written is the state `rest`. A `go` is worked out, when the scene is read, into one made move for each
/// thing whose picture differs, so the frames are drawn by the moves the scene already has.

extension SceneSchedule {
    /// The `go` a made move is from: its place among the gos, the state it goes to, and where the file writes it
    /// (`go[1]`, or `go` for one written alone).
    public struct GoUse: Equatable {
        public let go: Int
        public let state: String
        public let address: SceneFile.Address

        public init(go: Int, state: String, address: SceneFile.Address) {
            self.go = go
            self.state = state
            self.address = address
        }
    }

    /// A `go` on the ruler: its place among the gos, the state it goes to, and when.
    public struct Go: Equatable {
        public let index: Int
        public let state: String
        public let time: Double

        public init(index: Int, state: String, time: Double) {
            self.index = index
            self.state = state
            self.time = time
        }
    }
}

extension Scene {
    /// A paint as the file writes it, which is what two pictures compare.
    enum PaintSource: Equatable {
        case name(String)
        case gradient(Gradient)

        init?(_ t: Table, _ key: String) throws {
            guard let v = t.values[key] else { return nil }
            if let s = v as? String { self = .name(s); return }
            guard let g = try t.table(key) else { return nil }
            self = .gradient(try Gradient(g))
        }
    }

    /// What a thing stands at in one picture: numbers absolute, in the space its resting `at` is written in. A nil
    /// paint or `d` is as written.
    struct Picture: Equatable {
        var at: [Double], size: [Double]?, scale: [Double], tilt: Double, skew: [Double], opacity: Double
        var color: PaintSource? = nil, stroke: PaintSource? = nil, strokeWidth: Double? = nil, d: String? = nil
    }

    /// A picture with its paint resolved over what the shape is written with, and its outline.
    struct Shown {
        var picture: Picture
        var tint: Tint
        var outline: PathData?
    }

    /// A thing some state names.
    struct Thing {
        /// The name states call it by.
        var name: String
        var group: Bool
        /// Into `groups` or `actors`.
        var index: Int
        /// What a state's `at` is measured from: the frame or its group's origin, or for a thing placed `on` a
        /// part, that part's center.
        var origin: (x: Double, y: Double)
        var rest: Shown
        var states: [String: (shown: Shown, path: String)] = [:]
        /// The paint keys some state gives it, and whether one gives `d`: only those its made moves carry.
        var paint: Set<String> = []
        var morphs = false
    }

    /// What the state reader needs of `Scene.init`: its time and curve readers, and its paint reader.
    struct StateReading {
        var time: (Table, String) throws -> Double?
        var ease: (Table) throws -> Curve?
        var paint: (Table, Shape?, String) throws -> Tint?
        /// The style's default move, a `go`'s `dur` where it gives none.
        var dur: Double
    }

    /// The keys a state's entry may give a shape and a group: what a move can change, as an absolute target.
    static let stateShapeKeys = ["at", "size", "scale", "tilt", "skew", "opacity", "color", "stroke", "stroke_width", "d"]
    static let stateGroupKeys = ["at", "scale", "tilt", "skew", "opacity"]

    /// Reads `[state.*]` and `[[go]]`, makes each go's moves and merges them into the things' moves by start time.
    /// Returns the gos for the ruler and the notes of made moves that start while another move of the thing runs.
    static func readStates(_ t: Table, groups: inout [Actor], actors: inout [Actor], groupNames: [String], ids: [String: Int],
                           groupOrigins: [(x: Double, y: Double)], shapeOrigins: [(x: Double, y: Double)],
                           _ r: StateReading) throws -> (goes: [SceneSchedule.Go], notes: [String]) {
        // The things, by name, in the order a go moves them: groups as `groups` keeps them, then shapes in the file's order.
        var things: [Thing] = []
        var byName: [String: Int] = [:]
        func thing(_ key: String, at here: String) throws -> Int {
            if let k = byName[key] { return k }
            var made: Thing
            if let i = groupNames.firstIndex(of: key) {
                let g = groups[i], o = groupOrigins[i]
                made = Thing(name: key, group: true, index: i, origin: o,
                             rest: Shown(picture: Picture(at: [g.x - o.x, g.y - o.y], size: nil, scale: [g.w, g.h], tilt: g.tilt, skew: [g.skewX, g.skewY], opacity: g.opacity), tint: Tint(), outline: nil))
            } else if let n = ids[key] {
                let a = actors[n], o = shapeOrigins[n]
                made = Thing(name: key, group: false, index: n, origin: o,
                             rest: Shown(picture: Picture(at: [a.x - o.x, a.y - o.y], size: [a.w, a.h], scale: [1, 1], tilt: a.tilt, skew: [a.skewX, a.skewY], opacity: a.opacity),
                                         tint: (a.shape as? Tintable)?.written ?? Tint(), outline: (a.shape as? PathShape)?.data))
            } else {
                let there = (groupNames + ids.keys).sorted()
                throw LivenError("\(here) names `\(key)`, which is no shape's `id` and no group's name" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
            }
            things.append(made)
            byName[key] = things.count - 1
            return things.count - 1
        }

        // The states.
        var stateNames: [String] = []
        if let table = try t.table("state") {
            for name in table.values.keys.sorted() {
                if name == "rest" { throw LivenError("`state.rest`: `rest` is the scene as written, which no state redefines") }
                guard !name.isEmpty, name.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else {
                    throw LivenError("`state.\(name)`: a state's name is letters, digits and `_`")
                }
                let state = try table.require(name, try table.table(name))
                stateNames.append(name)
                for key in state.values.keys.sorted() {
                    let k = try thing(key, at: state.here(key))
                    guard let entry = try state.table(key) else { throw LivenError("\(state.here(key)) must be a table") }
                    var shown = things[k].rest
                    try read(entry, into: &shown, thing: &things[k], groups: groups, actors: actors, r)
                    things[k].states[name] = (shown, entry.path)
                }
            }
        }

        // The gos, earliest first, ties in the file's order.
        struct GoRead { var index: Int, state: String, at: Double, dur: Double, ease: Curve?, stagger: Double, address: SceneFile.Address, path: String }
        var gos: [GoRead] = []
        for (k, g) in try t.tables("go").enumerated() {
            try g.only(["to", "at", "dur", "ease", "stagger"])
            let known = (stateNames + ["rest"]).joined(separator: ", ")
            guard let to = try g.string("to") else { throw LivenError("`\(g.path)` needs `to`, the state it goes to (there are: \(known))") }
            guard to == "rest" || stateNames.contains(to) else { throw LivenError("\(g.here("to")) names `\(to)`, which is no state (there are: \(known))") }
            let dur = try g.number("dur", or: r.dur)
            guard dur > 0 else { throw LivenError("\(g.here("dur")) is more than 0: its seconds") }
            let stagger = try g.number("stagger", or: 0)
            guard stagger >= 0 else { throw LivenError("\(g.here("stagger")) is 0 or more: the seconds between one thing it moves and the next") }
            gos.append(GoRead(index: k, state: to, at: try g.require("at", try r.time(g, "at")), dur: dur, ease: try r.ease(g), stagger: stagger,
                              address: try SceneFile.Address(parsing: g.path), path: g.path))
        }
        gos.sort { ($0.at, $0.index) < ($1.at, $1.index) }

        // Each thing's made moves, go by go, and then into its moves by start.
        func start(_ m: Move, _ a: Actor) -> Double { m.at + a.index * m.stagger }
        var made: [[Move]] = Array(repeating: [], count: things.count)
        var left = things.map(\.rest.picture)
        var lastMade = Array(repeating: -Double.infinity, count: things.count)
        let order = things.indices.sorted { a, b in
            let x = things[a], y = things[b]
            return x.group != y.group ? x.group : x.index < y.index
        }
        for go in gos {
            var k = 0
            for i in order {
                let th = things[i]
                let shown = go.state == "rest" ? th.rest : th.states[go.state]?.shown ?? th.rest
                let actor = th.group ? groups[th.index] : actors[th.index]
                let written = actor.moves.contains { start($0, actor) > lastMade[i] && start($0, actor) <= go.at }
                guard shown.picture != left[i] || written else { continue }
                var m = Move(at: go.at + Double(k) * go.stagger, stagger: 0, dur: go.dur,
                             to: [shown.picture.at[0] + th.origin.x, shown.picture.at[1] + th.origin.y], size: shown.picture.size, scale: nil,
                             tilt: shown.picture.tilt, morph: false, fade: nil, gone: false, opacity: shown.picture.opacity, skew: shown.picture.skew, arc: 0, ease: go.ease)
                m.scaleTo = shown.picture.scale
                m.state = SceneSchedule.GoUse(go: go.index, state: go.state, address: go.address)
                m.path = go.state == "rest" ? go.path : th.states[go.state]?.path ?? go.path
                if !th.paint.isEmpty {
                    // A paint the target lacks (a stroke a state adds to a shape written without one) is that
                    // paint with nothing of it showing.
                    func any(_ key: KeyPath<Tint, Ink?>) -> Ink? { th.states.values.lazy.compactMap { $0.shown.tint[keyPath: key] }.first }
                    var tint = Tint()
                    if th.paint.contains("color") {
                        tint.color = shown.tint.color ?? any(\.color)?.clear
                        tint.dark = shown.tint.dark
                    }
                    if th.paint.contains("stroke") { tint.stroke = shown.tint.stroke ?? any(\.stroke)?.clear }
                    if th.paint.contains("stroke_width") { tint.strokeWidth = shown.tint.strokeWidth ?? Paint.width }
                    m.tint = tint
                }
                if th.morphs { m.dTarget = shown.outline }
                made[i].append(m)
                left[i] = shown.picture
                lastMade[i] = go.at
                k += 1
            }
        }
        for (i, th) in things.enumerated() {
            for m in made[i] {
                if th.group { merge(m, into: &groups[th.index]) } else { merge(m, into: &actors[th.index]) }
            }
        }

        // The overlaps, noted.
        var notes: [String] = []
        for th in things {
            let a = th.group ? groups[th.index] : actors[th.index]
            for (j, m) in a.moves.enumerated() {
                guard let use = m.state else { continue }
                let s = start(m, a)
                let overlapping = a.moves.enumerated().filter { i, o in
                    guard i != j else { return false }
                    let os = start(o, a)
                    return os < s + m.dur && s < os + o.dur
                }.map(\.element)
                func at(_ x: Double) -> String { String(format: "%.2f", x) }
                let made = "`\(use.address)` (to `\(use.state)`)"
                // The one of the two that starts while the other runs is the one that jumps: the made move, where the
                // other started at or before it; a written move that starts later, from the made move's side, since a
                // later made move is noted from its own.
                if let other = overlapping.first(where: { start($0, a) <= s }) {
                    let os = start(other, a)
                    let what = other.state.map { "`\($0.address)` (to `\($0.state)`)" } ?? "its move \(other.address.map { "`\($0)`" } ?? "`\(other.path)`")"
                    notes.append("`\(th.name)`: \(made) starts at \(at(s)) while \(what) runs from \(at(os)) to \(at(os + other.dur)), so it jumps to where that move leaves it")
                } else if let other = overlapping.first(where: { $0.state == nil }) {
                    let os = start(other, a)
                    let what = "its move \(other.address.map { "`\($0)`" } ?? "`\(other.path)`")"
                    notes.append("`\(th.name)`: \(what) starts at \(at(os)) while \(made) runs from \(at(s)) to \(at(s + m.dur)), so it jumps to where the go leaves it")
                }
            }
        }
        return (gos.map { SceneSchedule.Go(index: $0.index, state: $0.state, time: $0.at) }, notes)
    }

    /// A state's entry for one thing, laid over its picture at rest.
    private static func read(_ e: Table, into shown: inout Shown, thing: inout Thing, groups: [Actor], actors: [Actor], _ r: StateReading) throws {
        let actor = thing.group ? groups[thing.index] : actors[thing.index]
        let known = thing.group ? stateGroupKeys : stateShapeKeys
        for key in e.values.keys.sorted() where !known.contains(key) {
            if thing.group, ["color", "stroke", "stroke_width"].contains(key) {
                throw LivenError("\(e.here(key)): a group draws nothing; give `\(key)` to the shapes in it")
            }
            throw LivenError("\(e.here(key)): a state changes what a move can (\(known.joined(separator: ", "))), and \(thing.group ? "a group" : "a `\(actor.kind)`") takes no `\(key)` from one")
        }
        if let path = actor.shape as? PathShape, path.op != nil {
            for key in ["at", "size", "scale", "tilt", "skew", "d"] where e.has(key) {
                throw LivenError("\(e.here(key)): a path built by `op` stands where its operands do, so it takes no `\(key)`; place and move them")
            }
        }
        if let at = try e.numbers("at", count: [2]) { shown.picture.at = at }
        if !thing.group, var size = try e.numbers("size", count: [1, 2]) {
            if size.count == 1 { size = [size[0], size[0] * (actor.shape?.aspect ?? 1)] }
            shown.picture.size = size
        }
        let scale = try Scene.scale(e, group: thing.group)
        if let one = scale.one { shown.picture.scale = [one, one] }
        if let two = scale.two { shown.picture.scale = two }
        if let tilt = try e.number("tilt") { shown.picture.tilt = tilt }
        if let skew = try Scene.skew(e) { shown.picture.skew = skew }
        if let o = try Scene.opacity(e) { shown.picture.opacity = o }
        guard !thing.group else { return }
        if let tint = try r.paint(e, actor.shape, actor.kind) {
            shown.tint = tint.over(shown.tint)
            shown.picture.color = try PaintSource(e, "color")
            shown.picture.stroke = try PaintSource(e, "stroke")
            shown.picture.strokeWidth = tint.strokeWidth
            for key in ["color", "stroke", "stroke_width"] where e.has(key) { thing.paint.insert(key) }
        }
        if let d = try e.string("d") {
            guard actor.shape is PathShape else { throw LivenError("\(e.here("d")): only a `path` has an outline to morph; this is a `\(actor.kind)`") }
            do { shown.outline = try PathData(parsing: d) } catch let err as PathData.ParseError { throw LivenError("\(e.here("d")): \(err)") }
            shown.picture.d = d
            thing.morphs = true
        }
    }

    /// A made move into a thing's moves: after the last whose start is at or before its own.
    private static func merge(_ m: Move, into a: inout Actor) {
        let s = m.at + a.index * m.stagger
        let at = a.moves.lastIndex { $0.at + a.index * $0.stagger <= s }.map { $0 + 1 } ?? 0
        a.moves.insert(m, at: at)
    }

    /// Each `d` paired with the outline before it, in the order the thing's moves now run: from the path's written
    /// outline, through every morph before it, made or written.
    static func pairOutlines(_ actors: inout [Actor]) throws {
        for n in actors.indices {
            guard var outline = (actors[n].shape as? PathShape)?.data else { continue }
            for k in actors[n].moves.indices {
                let m = actors[n].moves[k]
                guard let to = m.dTarget else { continue }
                do {
                    actors[n].moves[k].outline = try PathData.paired(outline, to)
                } catch PathData.Mismatch.subpaths(let a, let b) {
                    throw LivenError("\(m.here("d")) has \(b) subpath\(b == 1 ? "" : "s"), and the outline it morphs from has \(a): a morph pairs subpaths in order, so the two must have as many")
                } catch PathData.Mismatch.closed(let i, let closed) {
                    throw LivenError("\(m.here("d")): its subpath \(i) is \(closed ? "open" : "closed"), and the outline it morphs from has subpath \(i) \(closed ? "closed" : "open"): each pair must be open or closed alike")
                }
                outline = to
            }
        }
    }

    /// Each change of paint walked in the order the moves run, from what the shape is written with: two gradients
    /// blend only stop for stop. `tables` is each shape's table path, which names the paint it is written with.
    static func checkPaint(_ actors: [Actor], tables: [String]) throws {
        for (n, a) in actors.enumerated() {
            let written = (a.shape as? Tintable)?.written
            func key(_ k: String) -> String { tables[n].isEmpty ? "`\(k)`" : "`\(tables[n]).\(k)`" }
            var fillFrom = (written?.color, key("color")), strokeFrom = (written?.stroke, key("stroke"))
            for m in a.moves {
                for (target, k, from) in [(m.tint?.color, "color", fillFrom), (m.tint?.stroke, "stroke", strokeFrom)] {
                    guard let target else { continue }
                    if let differs = Ink.compatible(from.0, target) {
                        throw LivenError("\(m.here(k)) blends from \(from.1), and they are \(differs): two gradients blend when both are linear or both radial, with as many stops")
                    }
                    if k == "color" { fillFrom = (target, m.here(k)) } else { strokeFrom = (target, m.here(k)) }
                }
            }
        }
    }
}
