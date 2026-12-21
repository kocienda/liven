import CoreGraphics
import LivenEngine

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
        /// The use whose pose it goes to, for a go that names one.
        public let use: String?
        /// What the go sets of its use's face: the expression's name, or `face` for a go that writes `face` or
        /// `head` alone; nil for a go that sets neither.
        public let face: String?

        public init(go: Int, state: String, address: SceneFile.Address, use: String? = nil, face: String? = nil) {
            self.go = go
            self.state = state
            self.address = address
            self.use = use
            self.face = face
        }
    }

    /// A `go` on the ruler: its place among the gos, the state it goes to (for a go that names a use, the pose the
    /// use is in once it has run), what it sets of the use's face, and when.
    public struct Go: Equatable {
        public let index: Int
        public let state: String
        public let time: Double
        public let use: String?
        /// The expression's name, or `face` for a go that writes `face` or `head` alone; nil for one that sets neither.
        public let face: String?
        /// The params of its use it eases, by name, sorted.
        public let params: [String]

        public init(index: Int, state: String, time: Double, use: String? = nil, face: String? = nil, params: [String] = []) {
            self.index = index
            self.state = state
            self.time = time
            self.use = use
            self.face = face
            self.params = params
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
        /// How deep it stands in the world.
        var depth = 0.0
        /// For a part or use of a member in depth, its turn (`SkeletonRig.swift`).
        var turn = Turn3.none
        /// For a use that rides a route, how far along it it stands (`RouteShape.swift`).
        var travel = 0.0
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
        /// The use whose member it is a part or shape of, where one of the use's poses names it.
        var use: String? = nil
        /// Its picture in each of its use's poses that names it, by pose.
        var poses: [String: (shown: Shown, path: String)] = [:]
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
        /// A material by name, which a go with `settle` reads each part's `give` and `ring` from.
        var material: (String) -> Material? = { _ in nil }
    }

    /// The keys a state's entry may give a shape and a group: what a move can change, as an absolute target.
    static let stateShapeKeys = ["at", "size", "scale", "tilt", "skew", "opacity", "color", "stroke", "stroke_width", "d", "depth"]
    static let stateGroupKeys = ["at", "scale", "tilt", "skew", "opacity", "depth", "turn", "travel"]

    /// Reads `[state.*]`, each use's poses and `[[go]]`, makes each go's moves and merges them into the things'
    /// moves by start time. A go that names a `use` takes that use's things to one of its poses or `rest`; a go that
    /// names none, the scene's things to one of its states. A go that names a use may set its face, by `expression`
    /// and `face`, and its head, by `head`, beside its pose or with none: the face's things move and nothing else
    /// does, and the head's setting is added to whatever its pose gives the part `head`. Returns the gos for the
    /// ruler, the notes of made moves that start while another move of the thing runs, and the notes of gos asked of
    /// a use drawn in a smaller form, which are dropped.
    static func readStates(_ t: Table, groups: inout [Actor], actors: inout [Actor], groupNames: [String], ids: [String: Int],
                           groupOrigins: [(x: Double, y: Double)], shapeOrigins: [(x: Double, y: Double)],
                           poses uses: [CastMembers.UsePoses] = [], faces: [CastMembers.UseFace] = [], heads: [CastMembers.UseHead] = [],
                           sprites: [String: String] = [:], expressions: [String: Table] = [:],
                           liveParams: [String: [String: CastMembers.LiveParam]] = [:],
                           _ r: StateReading) throws -> (goes: [SceneSchedule.Go], notes: [String], rigNotes: [String], paramGos: [String: [String: [ParamTrack.Go]]]) {
        // The things, by name, in the order a go moves them: groups as `groups` keeps them, then shapes in the file's order.
        var things: [Thing] = []
        var byName: [String: Int] = [:]
        let groupIndex = Dictionary(groupNames.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        func thing(_ key: String, at here: @autoclosure () -> String) throws -> Int {
            if let k = byName[key] { return k }
            var made: Thing
            if let i = groupIndex[key] {
                let g = groups[i], o = groupOrigins[i]
                made = Thing(name: key, group: true, index: i, origin: o,
                             rest: Shown(picture: Picture(at: [g.x - o.x, g.y - o.y], size: nil, scale: [g.w, g.h], tilt: g.tilt, skew: [g.skewX, g.skewY], opacity: g.opacity, depth: g.depth, turn: g.turn, travel: g.travel), tint: Tint(), outline: nil))
            } else if let n = ids[key] {
                let a = actors[n], o = shapeOrigins[n]
                made = Thing(name: key, group: false, index: n, origin: o,
                             rest: Shown(picture: Picture(at: [a.x - o.x, a.y - o.y], size: [a.w, a.h], scale: [1, 1], tilt: a.tilt, skew: [a.skewX, a.skewY], opacity: a.opacity, depth: a.depth),
                                         tint: (a.shape as? Tintable)?.written ?? Tint(), outline: (a.shape as? PathShape)?.data))
            } else {
                let there = (groupNames + ids.keys).sorted()
                throw LivenError("\(here()) names `\(key)`, which is no shape's `id` and no group's name" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
            }
            things.append(made)
            byName[key] = things.count - 1
            return things.count - 1
        }

        // The states.
        var stateNames: [String] = []
        if let table = try t.table("state") {
            for name in table.values.keys.sorted() {
                if name == "rest" { throw LivenError("`state.rest`: `rest` is the movie as written, which no state redefines") }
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

        // Each use's poses, a domain of its own: a thing one names is its use's, and a thing a scene state names
        // as well keeps one picture it was left at, so each go starts where the last left it. A pose's picture of
        // the part `head` is the pose's own, with nothing of the use's head setting in it.
        let headOf = Dictionary(heads.filter { $0.form == nil }.map { ($0.use, $0) }) { a, _ in a }
        func headName(_ use: String) -> String { CastMembers.scoped("head", in: use) }
        func turned(_ p: Picture, by h: HeadSetting, _ sign: Double = 1) -> Picture {
            var out = p
            out.tilt += sign * h.tilt
            out.at = [p.at[0] + sign * h.by[0], p.at[1] + sign * h.by[1]]
            return out
        }
        for u in uses where u.form == nil {
            for pose in u.poses.keys.sorted() {
                for (key, entry) in u.poses[pose]!.entries.sorted(by: { $0.key < $1.key }) {
                    let k = try thing(key, at: "`\(entry.path)`")
                    things[k].use = u.use
                    var shown = things[k].rest
                    if key == headName(u.use), let h = headOf[u.use]?.head, h != HeadSetting() { shown.picture = turned(shown.picture, by: h, -1) }
                    try read(entry, into: &shown, thing: &things[k], groups: groups, actors: actors, r)
                    things[k].poses[pose] = (shown, entry.path)
                }
            }
        }

        // The gos, earliest first, ties in the file's order.
        struct GoRead {
            var index: Int, state: String, at: Double, dur: Double, ease: Curve?, stagger: Double, address: SceneFile.Address, path: String, use: String?
            /// With `order = "rig"`, the part that leads, as the scene knows it; nil for a go in the file's order.
            var lead: String? = nil
            /// Whether each part it moves ends its trip as what it is made of.
            var settle = false
            /// The state or pose it names; nil for a go that sets a face or a head alone.
            var to: String?
            var expression: (name: String, here: String)? = nil, face: Table? = nil, head: HeadSetting? = nil
            /// The params of its use it eases, each to its value, by name.
            var params: [(name: String, value: Bingo.Value)] = []
            /// The params it eases of the uses its use holds, each by the held use's group, name and value.
            var held: [(use: String, name: String, value: Bingo.Value)] = []
            /// The params it names itself, as the ruler says them.
            var named: [String] = []
            /// What it sets of the face, as the ruler says it.
            var label: String? { expression?.name ?? (face != nil || head != nil ? "face" : nil) }
            /// What it does to a face's thing or, with no pose, to the head, as a note says it.
            var said: String { expression.map { "to `\($0.name)`" } ?? (face != nil ? "of its face" : "of its head") }
        }
        var gos: [GoRead] = []
        var rigNotes: [String] = []
        let posed = uses.filter { !$0.poses.isEmpty }
        for (k, g) in try t.tables("go").enumerated() {
            try g.only(["to", "at", "dur", "ease", "stagger", "use", "expression", "face", "head", "params", "view", "order", "lead", "settle"])
            // A go to a set's view moves the camera, and is read as a camera's move where the cameras are.
            if g.has("view") {
                if let key = ["to", "use", "stagger", "expression", "face", "head", "params", "order", "lead", "settle"].first(where: g.has) {
                    throw LivenError("\(g.here(key)) beside `view`: a go to a view moves the camera, so it takes `view`, `at`, `dur` and `ease` alone")
                }
                continue
            }
            let use = try g.string("use")
            let to = try g.string("to")
            let expression = try g.string("expression").map { (name: $0, here: g.here("expression")) }
            let faceTable = try g.table("face"), headTable = try g.table("head")
            let facial = expression != nil || faceTable != nil
            let paramTable = try g.table("params")
            if use == nil, paramTable != nil {
                throw LivenError("\(g.here("params")): a go eases a sprite's params with `use`, the sprite whose they are")
            }
            if use == nil, let key = ["expression", "face", "head"].first(where: g.has) {
                throw LivenError("\(g.here(key)): a go sets a face and a head with `use`, the sprite whose they are")
            }
            // Along the rig: `order = "rig"` starts each part by its joints from the part that leads, `lead` or the
            // rig's root, and `settle` ends each part's trip as what it is made of. Each is a use's, whose rig it is.
            if use == nil, let key = ["order", "lead", "settle"].first(where: g.has) {
                throw LivenError("\(g.here(key)): a go runs along a rig with `use`, the sprite whose rig it is; `\(key)` takes \(key == "order" ? "`\"rig\"`" : key == "lead" ? "the name of one of its parts" : "true or false")")
            }
            let rigOrder = try g.string("order")
            if let rigOrder, rigOrder != "rig" {
                throw LivenError("\(g.here("order")) is `\"rig\"`, which starts each part by its joints from the part that leads; not `\"\(rigOrder)\"`")
            }
            let leadName = try g.string("lead")
            if leadName != nil, rigOrder == nil {
                throw LivenError("\(g.here("lead")) names the part that leads a go with `order = \"rig\"`, and this go gives no `order`")
            }
            var settle = false
            if g.has("settle") {
                guard let b = g.values["settle"] as? Bool else { throw LivenError("\(g.here("settle")) is true or false: whether each part ends its trip as what it is made of") }
                settle = b
            }
            var lead: String?
            if let use, rigOrder != nil {
                let parts = uses.first { $0.use == use }?.parts ?? []
                let said = parts.map { String($0.name.dropFirst(use.count + 1)) }
                if let leadName {
                    guard let k = said.firstIndex(of: leadName) else {
                        let member = sprites[use].map { "the cast member `\($0)`" } ?? "`\(use)`"
                        throw LivenError("\(g.here("lead")) names `\(leadName)`, which is no part of \(member)" + (said.isEmpty ? ", which has no parts" : " (its parts: \(said.joined(separator: ", ")))"))
                    }
                    lead = parts[k].name
                } else {
                    guard let root = parts.first(where: { $0.parent == nil }) else {
                        let member = sprites[use].map { "the cast member `\($0)`" } ?? "`\(use)`"
                        throw LivenError("\(g.here("order")): \(member) has no parts, so it has no rig for a go to run along")
                    }
                    lead = root.name
                }
            }
            var owner: CastMembers.UsePoses?, faced: CastMembers.UseFace?, headed: CastMembers.UseHead?
            if let use {
                owner = posed.first { $0.use == use }
                faced = faces.first { $0.use == use }
                headed = heads.first { $0.use == use }
                // A go to a pose names a use with poses; one that sets a face or a head alone, any sprite that has
                // one; one that eases params alone, any sprite.
                if paramTable != nil, to == nil, sprites[use] == nil {
                    let there = sprites.keys.sorted()
                    throw LivenError("\(g.here("use")) names `\(use)`, which is no use of a cast member" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
                }
                if owner == nil, to != nil || !(facial || headTable != nil || paramTable != nil) && faced == nil && headed == nil {
                    let there = posed.map(\.use).sorted()
                    throw LivenError("\(g.here("use")) names `\(use)`, which is no use of a cast member with poses" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
                }
                if facial, faced == nil {
                    let key = expression != nil ? "expression" : "face"
                    if let member = sprites[use] { throw LivenError("\(g.here(key)): the cast member `\(member)` has no `[face]`") }
                    let there = faces.map(\.use).sorted()
                    throw LivenError("\(g.here("use")) names `\(use)`, which is no use of a cast member with a face" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
                }
                if headTable != nil, headed == nil {
                    if let member = sprites[use] { throw LivenError("\(g.here("head")): the cast member `\(member)` has no part `head`") }
                    let there = heads.map(\.use).sorted()
                    throw LivenError("\(g.here("use")) names `\(use)`, which is no use of a cast member with a part `head`" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
                }
            }
            let known = owner?.known ?? (stateNames + ["rest"]).joined(separator: ", ")
            if to == nil, !facial, headTable == nil, paramTable == nil {
                if use != nil, owner == nil { throw LivenError("`\(g.path)` needs `expression`, `face` or `head`: what it sets of `\(use!)`") }
                throw LivenError("`\(g.path)` needs `to`, the \(owner == nil ? "state" : "pose") it goes to (there are: \(known))")
            }
            if let to {
                if let owner {
                    guard to == "rest" || owner.poses[to] != nil else { throw LivenError("\(g.here("to")) names `\(to)`, which is no pose of `\(owner.use)`, a use of the cast member `\(owner.castMember)` (there are: \(known))") }
                } else {
                    guard to == "rest" || stateNames.contains(to) else { throw LivenError("\(g.here("to")) names `\(to)`, which is no state (there are: \(known))") }
                }
            }
            // What it asks of the face is checked here, over the face at rest, so a slip is refused wherever the go falls.
            if facial, let faced {
                _ = try faced.rest.applying(expression: expression, face: faceTable, of: faced.face, movie: expressions, castMember: faced.castMember)
            }
            let head = try headTable.map(HeadSetting.init)
            let dur = try g.number("dur", or: r.dur)
            guard dur > 0 else { throw LivenError("\(g.here("dur")) is more than 0: its seconds") }
            let stagger = try g.number("stagger", or: 0)
            guard stagger >= 0 else { throw LivenError("\(g.here("stagger")) is 0 or more: the seconds between one thing it moves and the next") }
            let at = try g.require("at", try r.time(g, "at"))
            var read = GoRead(index: k, state: to ?? "rest", at: at, dur: dur, ease: try r.ease(g), stagger: stagger,
                              address: try SceneFile.Address(parsing: g.path), path: g.path, use: use, to: to)
            read.expression = expression
            read.lead = lead
            read.settle = settle
            read.face = faceTable
            read.head = head
            // What it eases of a use's params: each a number or a point, as the member's param is. A table under a
            // key of its `params` names a use its use holds, and what it eases of that held use's params; a use drawn
            // in a smaller form holds none, and its go moves nothing.
            let smaller = owner?.form ?? faced?.form ?? headed?.form
            func checkedParam(_ k: String, of use: String, in table: Table) throws -> Bingo.Value {
                let place = table.here(k)
                guard let live = liveParams[use]?[k] else {
                    throw LivenError("\(place) is not a param `\(use)` can move in time")
                }
                let point: Bool
                switch live {
                case .formula(_, let p): point = p
                case .rest(let v): if case .point = v { point = true } else { point = false }
                }
                let raw = table.values[k]!
                guard let value = CastMembers.liveValue(raw), (value.kind == "a point") == point else {
                    let gives = CastMembers.liveValue(raw).map(\.kind) ?? (raw is String ? "a word" : raw is [Any] ? "a list" : raw is Bool ? "true or false" : "a table")
                    throw LivenError("\(place): the cast member's `\(k)` is \(point ? "a point" : "a number"), and this gives \(gives)")
                }
                return value
            }
            if let paramTable, let use {
                for k in paramTable.values.keys.sorted() {
                    if paramTable.values[k] is [String: Any], let inner = try paramTable.table(k) {
                        guard smaller == nil else { continue }
                        let heldUse = CastMembers.scoped(k, in: use)
                        for n in inner.values.keys.sorted() { read.held.append((heldUse, n, try checkedParam(n, of: heldUse, in: inner))) }
                        continue
                    }
                    read.params.append((k, try checkedParam(k, of: use, in: paramTable)))
                }
                read.named = read.params.map(\.name)
            }
            // A go to a pose eases the params the pose sets, its own laid over them; a go to `rest`, every param any
            // pose of the use sets, back to where the use rests it.
            if let use, let owner, let to {
                var eased: [String: Bingo.Value] = [:]
                if to == "rest" {
                    for pose in owner.poses.values {
                        for k in pose.params.keys {
                            if case .rest(let v)? = liveParams[use]?[k] { eased[k] = v }
                        }
                    }
                } else {
                    eased = owner.poses[to]?.params ?? [:]
                }
                if !eased.isEmpty {
                    for (k, v) in read.params { eased[k] = v }
                    read.params = eased.keys.sorted().map { ($0, eased[$0]!) }
                }
                // And the params the pose sets of each use the member holds, each checked as the held use moves it; a
                // go to `rest` takes every such param back to where its held use rests it. The go's own table wins.
                if smaller == nil {
                    var heldEased: [String: [String: Bingo.Value]] = [:]
                    let poses = to == "rest" ? owner.poses.keys.sorted() : [to]
                    for pose in poses {
                        for (heldUse, given) in owner.poses[pose]?.held ?? [:] {
                            for (k, v) in given {
                                if to == "rest" {
                                    if case .rest(let r)? = liveParams[heldUse]?[k] { heldEased[heldUse, default: [:]][k] = r }
                                    continue
                                }
                                // The held use's own reading has checked the value's kind against its param, and made it
                                // move, since this go goes to the pose.
                                guard liveParams[heldUse]?[k] != nil else {
                                    throw LivenError("\(g.here("to")): the pose `\(pose)` sets `\(k)` of `\(heldUse)`, which is not a param it can move in time")
                                }
                                heldEased[heldUse, default: [:]][k] = v
                            }
                        }
                    }
                    for (heldUse, k, v) in read.held { heldEased[heldUse, default: [:]][k] = v }
                    read.held = heldEased.keys.sorted().flatMap { u in heldEased[u]!.keys.sorted().map { (u, $0, heldEased[u]![$0]!) } }
                }
            }
            // A smaller form rests: the go moves nothing, and says so.
            if let use, let form = owner?.form ?? faced?.form ?? headed?.form {
                var what = to.map { ["to `\($0)`"] } ?? []
                if facial { what.append(expression.map { "to `\($0.name)`" } ?? "of its face") }
                if head != nil { what.append("of its head") }
                if !read.params.isEmpty { what.append("of its params") }
                rigNotes.append("`\(g.path)`: `\(use)` is drawn in its `\(form)` form, so its go \(what.joined(separator: " and ")) moves nothing")
                continue
            }
            gos.append(read)
        }
        gos.sort { ($0.at, $0.index) < ($1.at, $1.index) }

        // The params each go eases, by use and name, in the order the gos run: each in the use's own time. A go is on
        // the movie's time, so a use under a clock that repeats or runs backward has no go ease its params.
        var paramGos: [String: [String: [ParamTrack.Go]]] = [:]
        // A go eases its use's params and those of the uses its use holds, each on that use's own time.
        for go in gos where !go.params.isEmpty || !go.held.isEmpty {
            guard let own = go.use else { continue }
            var byUse: [(use: String, params: [(name: String, value: Bingo.Value)])] = go.params.isEmpty ? [] : [(own, go.params)]
            for h in go.held {
                if byUse.last?.use == h.use { byUse[byUse.count - 1].params.append((h.name, h.value)) } else { byUse.append((h.use, [(h.name, h.value)])) }
            }
            for (use, params) in byUse {
                guard let i = groupIndex[use] else { continue }
                guard let (at, rate) = Clock.local(go.at, above: i, groups: groups) else {
                    var up: Int? = i, clock = groups[i].name, steps = 0
                    while let j = up, steps <= groups.count {
                        if let c = groups[j].clock, c.unsimulable != nil { clock = c.path; break }
                        up = groups[j].parent
                        steps += 1
                    }
                    let names = params.map { "`\($0.name)`" }.joined(separator: ", ")
                    throw LivenError("`\(go.path)` eases `\(use)`'s \(names), which runs on `\(clock)`'s clock: a go is on the movie's time; give \(params.count == 1 ? "it" : "each") a formula of `t` instead")
                }
                for (name, value) in params {
                    paramGos[use, default: [:]][name, default: []].append(
                        ParamTrack.Go(start: at, dur: go.dur * rate, to: value, ease: go.ease, scene: go.at...(go.at + go.dur)))
                }
            }
        }

        // The face's things of each use a go sets the face of, in the order its set moves them, and each use's
        // part `head`: things as a pose's are, named by no pose.
        enum FacePart { case group, eye(FaceSet.Side), outline(FaceSet.Part) }
        let faceOf = Dictionary(faces.filter { $0.form == nil }.map { ($0.use, $0) }) { a, _ in a }
        var faceThings: [String: [(thing: Int, part: FacePart)]] = [:]
        var faceThing: Set<Int> = []
        for go in gos {
            guard let use = go.use else { continue }
            if go.expression != nil || go.face != nil, faceThings[use] == nil, let f = faceOf[use] {
                var found: [(thing: Int, part: FacePart)] = []
                for family in f.face.set.order {
                    let parts: [(String, FacePart)]
                    switch family {
                    case "brows": parts = [("brow-left", .outline(.browLeft)), ("brow-right", .outline(.browRight))]
                    case "lids": parts = [("lid-left", .outline(.lidLeft)), ("lid-right", .outline(.lidRight))]
                    case "eyes": parts = [("eyes", .group), ("eye-left", .eye(.left)), ("eye-right", .eye(.right))]
                    default: parts = [("mouth", .outline(.mouth))]
                    }
                    for (name, part) in parts {
                        let key = CastMembers.scoped(name, in: use)
                        guard groupNames.contains(key) || ids[key] != nil else { continue }
                        let k = try thing(key, at: "`\(go.path)`")
                        if case .outline = part { things[k].morphs = true }
                        found.append((k, part))
                        faceThing.insert(k)
                    }
                }
                faceThings[use] = found
            }
            if go.head != nil, headOf[use] != nil { _ = try thing(headName(use), at: "`\(go.path)`") }
        }
        let headThing = headOf.keys.reduce(into: [String: Int]()) { out, use in out[use] = byName[headName(use)] }

        // Each thing's made moves, go by go, and then into its moves by start.
        func start(_ m: Move, _ a: Actor) -> Double { m.at + a.index * m.stagger }
        var made: [[Move]] = Array(repeating: [], count: things.count)
        var left = things.map(\.rest.picture)
        var lastMade = Array(repeating: -Double.infinity, count: things.count)
        let order = things.indices.sorted { a, b in
            let x = things[a], y = things[b]
            return x.group != y.group ? x.group : x.index < y.index
        }
        // The pose each use's last go went to, whose `order` a go back to `rest` takes reversed.
        var lastPose: [String: String] = [:]
        // Each use's face and head as the last go left them, from what the sprite is written in, and the outline
        // each of a face's lids, brows and mouth was left in.
        var setting = faceOf.mapValues(\.rest)
        var headNow = headOf.mapValues(\.head)
        var outlineLeft: [Int: String] = [:]
        // The part each thing is or is in, the nearest at or above it, by use; nil for a thing in no part.
        let partsOf = Dictionary(uses.filter { $0.form == nil }.map { ($0.use, $0.parts) }) { a, _ in a }
        func part(of i: Int, in parts: [String: String?]) -> String? {
            let th = things[i]
            var up: Int? = th.group ? th.index : actors[th.index].parent
            var steps = 0
            while let g = up, steps <= groups.count {
                if parts[groupNames[g]] != nil { return groupNames[g] }
                up = groups[g].parent
                steps += 1
            }
            return nil
        }
        // How many joints stand between each part of a rig and `lead`: up from each to the part they share, a step
        // from one root to another counting as one joint. A thing in no part stands with the lead's root.
        func removes(from lead: String, in parts: [String: String?]) -> (String?) -> Int {
            func chain(_ p: String) -> [String] {
                var out = [p], up = parts[p] ?? nil
                while let u = up, out.count <= parts.count { out.append(u); up = parts[u] ?? nil }
                return out
            }
            let led = chain(lead)
            return { name in
                guard let name else { return led.count - 1 }
                let mine = chain(name)
                for (k, p) in mine.enumerated() {
                    if let j = led.firstIndex(of: p) { return k + j }
                }
                return mine.count + led.count - 1
            }
        }
        // One thing's made move to `shown` by `go`, `k` of the go's staggers after its start, its place among the
        // things the go moves or its remove along the rig, by `ease`, the go's own or the part's settle; none where
        // the thing already stands there, unless `changed` says its outline differs or a written move has run since.
        func make(_ i: Int, _ shown: Shown, _ go: GoRead, k: Int, ease: Curve?, path: String, changed: Bool = false) -> Bool {
            let th = things[i]
            let actor = th.group ? groups[th.index] : actors[th.index]
            // The go's moment in the thing's own time: the movie's, or under a forward `once`, a shot's clock among
            // them, that clock's. Under any other clock the movie's refusal follows (`Clock.resolve`).
            let (at, rate) = Clock.local(go.at, above: actor.parent, groups: groups) ?? (go.at, 1)
            let written = actor.moves.contains { start($0, actor) > lastMade[i] && start($0, actor) <= at }
            guard changed || shown.picture != left[i] || written else { return false }
            var m = Move(at: at + Double(k) * go.stagger * rate, stagger: 0, dur: go.dur * rate,
                         to: [shown.picture.at[0] + th.origin.x, shown.picture.at[1] + th.origin.y], size: shown.picture.size, scale: nil,
                         tilt: shown.picture.tilt, morph: false, fade: nil, gone: false, opacity: shown.picture.opacity, skew: shown.picture.skew, arc: 0, ease: ease)
            m.scaleTo = shown.picture.scale
            m.depth = shown.picture.depth
            if th.group { m.turn = shown.picture.turn }
            if th.group, actor.route != nil { m.travel = shown.picture.travel }
            m.state = SceneSchedule.GoUse(go: go.index, state: go.state, address: go.address, use: go.use, face: go.label)
            m.path = path
            if !th.paint.isEmpty {
                // A paint the target lacks (a stroke a state adds to a shape written without one) is that
                // paint with nothing of it showing.
                func any(_ key: KeyPath<Tint, Ink?>) -> Ink? { (Array(th.states.values) + Array(th.poses.values)).lazy.compactMap { $0.shown.tint[keyPath: key] }.first }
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
            lastMade[i] = at
            return true
        }
        for n in gos.indices {
            // A go that names no pose leaves its use in the pose it is in.
            if let use = gos[n].use, gos[n].to == nil { gos[n].state = lastPose[use] ?? "rest" }
            let go = gos[n]
            // The face: each of its things whose picture the go changes, in the set's order. A lid, a brow and the
            // mouth morph to their part's outline; an eye takes its scale and what its lid shows of it; and the
            // group of the eyes goes where they look. Each stays where the last go left it otherwise.
            if let use = go.use, go.expression != nil || go.face != nil, let f = faceOf[use], let now = setting[use] {
                let face = f.face
                let next = try now.applying(expression: go.expression, face: go.face, of: face, movie: expressions, castMember: f.castMember)
                setting[use] = next
                var k = 0
                for (i, part) in faceThings[use] ?? [] {
                    let rest = things[i].rest
                    var shown = Shown(picture: left[i], tint: rest.tint, outline: rest.outline)
                    var changed = false
                    switch part {
                    case .group:
                        let reach = face.set.reach * face.scale
                        let by = [Double(next.gaze.x - f.rest.gaze.x) * reach, Double(next.gaze.y - f.rest.gaze.y) * reach]
                        shown.picture.at = by == [0, 0] ? rest.picture.at : [rest.picture.at[0] + by[0], rest.picture.at[1] + by[1]]
                    case .eye(let side):
                        let from = face.eyeScale(f.rest), to = face.eyeScale(next)
                        if let size = rest.picture.size {
                            shown.picture.size = to == from ? size : [size[0] * Double(to.width / from.width), size[1] * Double(to.height / from.height)]
                        }
                        let showing = face.eyeShowing(next, side: side)
                        shown.picture.opacity = showing == face.eyeShowing(f.rest, side: side) ? rest.picture.opacity : face.eyeOpacity * showing
                    case .outline(let p):
                        let at = next.parts[p] ?? (face.set.neutral(of: p.family), 1)
                        guard let d = face.outline(p, state: at.state, amount: at.amount) else { continue }
                        let was = now.parts[p] ?? (face.set.neutral(of: p.family), 1)
                        let before = outlineLeft[i] ?? face.outline(p, state: was.state, amount: was.amount)?.text
                        shown.outline = d
                        changed = d.text != before
                        outlineLeft[i] = d.text
                    }
                    if make(i, shown, go, k: k, ease: go.ease, path: go.path, changed: changed) { k += 1 }
                }
            }
            if let use = go.use, let head = go.head { headNow[use] = head }
            let headed = go.use.flatMap { headThing[$0] }
            // A use's go moves the things its poses name, the pose's `order` first; a go to `rest`, the order of the
            // pose it leaves, reversed; a go that sets its head, the part `head`, and one that names no pose, that
            // alone. A scene's go moves the things its states name. No go to a pose moves a thing of a face.
            var moving: [Int]
            if go.use != nil, go.to == nil {
                moving = go.head != nil ? [headed].compactMap { $0 } : []
            } else if let use = go.use {
                let pose = uses.first { $0.use == use }!
                let first: [String] = go.state == "rest"
                    ? lastPose[use].flatMap { pose.poses[$0]?.order.reversed() } ?? []
                    : pose.poses[go.state]?.order ?? []
                let led = first.compactMap { byName[$0] }
                moving = led + order.filter { things[$0].use == use && !things[$0].poses.isEmpty && !led.contains($0) && !faceThing.contains($0) }
                if go.head != nil, let headed, !moving.contains(headed) { moving.append(headed) }
                lastPose[use] = go.state
            } else {
                moving = order.filter { !things[$0].states.isEmpty }
            }
            // Along the rig, each thing starts by its part's remove from the lead; and with `settle`, moves by a
            // curve of its own, the go's `ease` ended by a pass and return sized by what it is made of and its jaunt.
            var rig: [Int: Int]?
            if let use = go.use, let lead = go.lead, let parts = partsOf[use] {
                let table = Dictionary(parts.map { ($0.name, $0.parent) }) { a, _ in a }
                let remove = removes(from: lead, in: table)
                rig = [:]
                for i in moving { rig?[i] = remove(part(of: i, in: table)) }
            }
            func curve(_ i: Int) -> Curve? {
                guard go.settle else { return go.ease }
                let th = things[i]
                let a = th.group ? groups[th.index] : actors[th.index]
                guard let m = a.madeOf.flatMap(r.material) else { return go.ease }
                return Settle.curve(base: go.ease ?? .power(.cubic, .inOut), give: m.give, ring: m.ring, jaunt: a.jauntOf) ?? go.ease
            }
            var k = 0
            for i in moving {
                let th = things[i]
                let target = go.use == nil ? th.states[go.state] : th.poses[go.state]
                let posed = go.state == "rest" ? nil : target
                var shown = posed?.shown ?? th.rest
                // The head stands where its pose puts it, turned and moved by the use's head setting.
                if i == headed, let use = go.use, let written = headOf[use]?.head, let head = headNow[use] {
                    if posed != nil { shown.picture = turned(shown.picture, by: head) }
                    else if head != written { shown.picture = turned(turned(shown.picture, by: written, -1), by: head) }
                }
                if make(i, shown, go, k: rig?[i] ?? k, ease: curve(i), path: posed?.path ?? go.path) { k += 1 }
            }
        }
        for (i, th) in things.enumerated() {
            for m in made[i] {
                if th.group { merge(m, into: &groups[th.index]) } else { merge(m, into: &actors[th.index]) }
            }
        }

        // The overlaps, noted.
        var notes: [String] = []
        let goRead = Dictionary(gos.map { ($0.index, $0) }) { a, _ in a }
        for (i, th) in things.enumerated() {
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
                // A go is named by what it does to this thing: a face's thing, or a head with no pose named, by
                // what the go sets of the face.
                func named(_ u: SceneSchedule.GoUse) -> String {
                    guard let use = u.use else { return "`\(u.address)` (to `\(u.state)`)" }
                    if let go = goRead[u.go], faceThing.contains(i) || go.to == nil { return "`\(use)`'s go \(go.said)" }
                    return "`\(use)`'s go to `\(u.state)`"
                }
                let made = named(use)
                // The one of the two that starts while the other runs is the one that jumps: the made move, where the
                // other started at or before it; a written move that starts later, from the made move's side, since a
                // later made move is noted from its own.
                if let other = overlapping.first(where: { start($0, a) <= s }) {
                    let os = start(other, a)
                    let what = other.state.map(named) ?? "its move \(other.address.map { "`\($0)`" } ?? "`\(other.path)`")"
                    notes.append("`\(th.name)`: \(made) starts at \(at(s)) while \(what) runs from \(at(os)) to \(at(os + other.dur)), so it jumps to where that move leaves it")
                } else if let other = overlapping.first(where: { $0.state == nil }) {
                    let os = start(other, a)
                    let what = "its move \(other.address.map { "`\($0)`" } ?? "`\(other.path)`")"
                    notes.append("`\(th.name)`: \(what) starts at \(at(os)) while \(made) runs from \(at(s)) to \(at(s + m.dur)), so it jumps to where the go leaves it")
                }
            }
        }
        return (gos.map { SceneSchedule.Go(index: $0.index, state: $0.state, time: $0.at, use: $0.use, face: $0.label, params: $0.named) }, notes, rigNotes, paramGos)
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
        if let depth = try e.number("depth") { shown.picture.depth = depth }
        if e.has("turn") {
            guard actor.depthPart || actor.inDepthUse else {
                throw LivenError("\(e.here("turn")): only a part or a use of a member in depth turns in depth; `\(thing.name)` is flat, and turns by `tilt`")
            }
            if let turn = try Scene.readTurn(e) { shown.picture.turn = turn }
        }
        if e.has("travel") {
            guard actor.route != nil else {
                throw LivenError("\(e.here("travel")): only a use that rides a route travels along it; `\(thing.name)` gives no `route`")
            }
            if let travel = try e.number("travel") { shown.picture.travel = travel }
        }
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
        for n in actors.indices where actors[n].moves.contains(where: { $0.dTarget != nil }) {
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
    static func checkPaint(_ actors: [Actor], tables: (Int) -> String) throws {
        // Read through the array, so a thing whose moves change no paint is never copied whole and names no key.
        for n in actors.indices where actors[n].moves.contains(where: { $0.tint?.color != nil || $0.tint?.stroke != nil }) {
            let a = actors[n]
            let written = (a.shape as? Tintable)?.written
            let table = tables(n)
            func key(_ k: String) -> String { table.isEmpty ? "`\(k)`" : "`\(table).\(k)`" }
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
