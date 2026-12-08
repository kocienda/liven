import Foundation

/// The scene's `[physics]`: what every simulated thing shares. Plain values, read as written: `gravity`, a point in
/// px/s² (none by default, so a spring or a flock alone does not fall), `rate`, the steps a second the simulation
/// is worked out at, `walls`, the frame's edges a colliding flat thing stays inside, and `planes`, the shapes a
/// colliding thing simulated in depth bounces off.
struct PhysicsSettings: Equatable {
    enum Wall: String, CaseIterable { case top, bottom, left, right }

    /// A `planes` entry: the shape named by its `id`, and the material, bounce and friction the entry gives it.
    struct PlaneEntry: Equatable {
        var shape: String
        var material: String? = nil
        var bounce: Double? = nil, friction: Double? = nil
    }

    var gravity: (x: Double, y: Double) = (0, 0)
    var rate = 120
    var walls: Set<Wall> = []
    var planes: [PlaneEntry] = []

    static let keys = ["gravity", "rate", "walls", "planes"]

    static func == (a: PhysicsSettings, b: PhysicsSettings) -> Bool {
        a.gravity == b.gravity && a.rate == b.rate && a.walls == b.walls && a.planes == b.planes
    }

    /// The scene's `[physics]`, or the defaults where it writes none.
    static func read(_ t: Table?) throws -> PhysicsSettings {
        var out = PhysicsSettings()
        guard let t else { return out }
        try t.only(keys)
        if let g = try t.numbers("gravity", count: [2]) { out.gravity = (g[0], g[1]) }
        if let r = try t.number("rate") {
            guard r == r.rounded(), (10...1000).contains(r) else {
                throw LivenError("\(t.here("rate")) is the steps a second the simulation is worked out at: a whole number from 10 to 1,000")
            }
            out.rate = Int(r)
        }
        if let w = t.values["walls"] {
            if let b = w as? Bool {
                out.walls = b ? Set(Wall.allCases) : []
            } else if let list = w as? [Any] {
                for (i, v) in list.enumerated() {
                    guard let s = v as? String, let wall = Wall(rawValue: s) else {
                        throw LivenError("`\(t.path).walls[\(i)]` is \(BingoValues.shown(v)): a wall is one of top, bottom, left, right")
                    }
                    out.walls.insert(wall)
                }
            } else {
                throw LivenError("\(t.here("walls")) is true (all four edges), false (none), or a list of top, bottom, left, right")
            }
        }
        if let raw = t.values["planes"] {
            let shape = "a shape's `id`, or a table of its `shape` and any of `material`, `bounce` and `friction`"
            guard let list = raw as? [Any] else { throw LivenError("\(t.here("planes")) is a list, each \(shape)") }
            for (i, v) in list.enumerated() {
                let path = "\(t.path).planes[\(i)]"
                if let name = v as? String {
                    out.planes.append(PlaneEntry(shape: name))
                    continue
                }
                guard let values = v as? [String: Any] else { throw LivenError("`\(path)` is \(BingoValues.shown(v)): an entry is \(shape)") }
                let e = Table(values, path: path)
                try e.only(["shape", "material", "bounce", "friction"])
                var entry = PlaneEntry(shape: try e.require("shape", try e.string("shape")))
                entry.material = try e.string("material")
                entry.bounce = try e.number("bounce")
                entry.friction = try e.number("friction")
                for (k, x) in [("bounce", entry.bounce), ("friction", entry.friction)] {
                    if let x, x < 0 { throw LivenError("\(e.here(k)) is \(x): it is 0 or more") }
                }
                out.planes.append(entry)
            }
        }
        return out
    }
}

/// A shape's or a group's `physics`: whether it is simulated, from when, and the forces that move it then. A thing
/// with `pushed = false` is not simulated: its acts move it, and it collides, pushing and never pushed.
struct Physics {
    /// What a spring pulls toward: a thing by its name, or a point written in the thing's own space.
    enum Anchor: Equatable {
        case name(String)
        case point(Double, Double)
    }
    struct Spring {
        var to: Anchor
        /// `to` resolved, once the scene's names are known; nil for a point.
        var target: Scene.Target? = nil
        var stiffness = 50.0, damping = 5.0, length = 0.0
        /// A written point's third number, how deep it stands in the frame's px, which only a thing simulated in depth
        /// may write; nil where two are written, a point at depth 0.
        var depth: Double? = nil
    }
    struct Collide: Equatable {
        var bounce = 0.5, friction = 0.2
        /// Whether the thing is made of a material: a pair of two such things meets by the materials' rule
        /// (`Scene.pairBounce`), and any other pair as a pair always has.
        var material = false
    }
    enum Body: Equatable {
        case radius(Double)
        case box(Double, Double)
    }
    struct Flock: Equatable {
        var radius = 120.0, separation = 1.0, alignment = 1.0, cohesion = 1.0
        var speed: Double? = nil
    }

    var from = 0.0
    /// When the simulation lets it go, handing it back to its acts; nil keeps it simulated to the scene's end.
    var until: Double? = nil
    var mass = 1.0
    /// Its own gravity, replacing the scene's; nil takes the scene's.
    var gravity: (x: Double, y: Double)? = nil
    var drag = 0.0
    var springs: [Spring] = []
    var collide: Collide? = nil
    var body: Body? = nil
    var flock: Flock? = nil
    /// False for a thing moved by its acts that collides: it pushes and is not pushed, and is not simulated.
    var pushed = true
    /// True for a thing simulated in depth: a sphere moving in `x`, `y` and `depth`, which meets only other deep
    /// things and the scene's `planes`, never the frame's edges or a flat thing.
    var depth = false
    /// Its own values the simulation carries from step to step, by name, at their starting values.
    var state: [String: Bingo.Value] = [:]
    /// Its step formulas, by the key each replaces: `place`, `velocity` or a `state` name.
    var step: [String: Bingo.Kept] = [:]
    /// The numbers it writes that a material would otherwise give, by key: `mass`, and `collide`'s `bounce` and
    /// `friction`. A written number wins over the thing's material's; one left out is the material's, or the default.
    var written: [String: Double] = [:]
    /// Whether its `mass` is its material's `weight`, it writing none: such a mass is weighed by its body's area
    /// where `Material.weighsByArea` says so.
    var weighed = false

    /// True for a thing the simulation moves from `from` on.
    var simulated: Bool { pushed }

    static let keys = ["from", "until", "mass", "gravity", "drag", "spring", "collide", "body", "flock", "pushed", "state", "step", "depth"]
    /// The names a step formula gives beside a thing's `state`, which no `state` name may take.
    static let stepNames: Set<String> = ["dt", "place", "velocity"]
    /// The readers of bodies, which a `state` name may not take either.
    static let bodyReaders: Set<String> = Bingo.bodyReaders

    /// The thing's `physics`, or nil where it has none. `time` reads `from` and `until` as an act's time is read.
    static func read(_ owner: Table, time: (Table, String) throws -> Double?) throws -> Physics? {
        guard owner.has("physics") else { return nil }
        guard var t = try? owner.table("physics") else {
            throw LivenError("\(owner.here("physics")) is \(BingoValues.shown(owner.values["physics"]!)): it is a table, as `physics = { from = 1, gravity = [0, 260] }`")
        }
        // What a behavior's `material` param filled by its default stands for the thing's material: left out of
        // what was written, so the material's number replaces it.
        var fallback: [String] = []
        if let f = t.values[BingoValues.fallbackKey] {
            fallback = f as? [String] ?? []
            var rest = t.values
            rest[BingoValues.fallbackKey] = nil
            t = Table(rest, path: t.path, written: t.written)
        }
        try t.only(keys)
        var p = Physics()
        p.pushed = try t.bool("pushed", or: true)
        if !p.pushed {
            for k in keys where t.has(k) && !["pushed", "collide", "body", "depth"].contains(k) {
                throw LivenError("\(t.here(k)) beside `pushed = false`: a thing that is not pushed is moved by its acts, and takes only `collide`, `body` and `depth`")
            }
            guard t.has("collide") else {
                throw LivenError("\(t.here("pushed")) is false, which says the thing pushes what it meets and is not pushed: give it `collide`")
            }
        }
        p.depth = try t.bool("depth", or: false)
        if t.has("from") { p.from = try t.require("from", try time(t, "from")) }
        if t.has("until") {
            let u = try t.require("until", try time(t, "until"))
            guard u > p.from else {
                throw LivenError("\(t.here("until")) is \(CastMembers.written(u)) s, at or before `from` (\(CastMembers.written(p.from)) s): a thing is handed back to its acts after the simulation takes it")
            }
            p.until = u
        }
        if let m = try t.number("mass") {
            guard m > 0 else { throw LivenError("\(t.here("mass")) is more than 0") }
            p.mass = m
            p.written["mass"] = m
        }
        if let g = try t.numbers("gravity", count: [2]) { p.gravity = (g[0], g[1]) }
        if let d = try t.number("drag") {
            guard d >= 0 else { throw LivenError("\(t.here("drag")) is 0 or more: the share of its speed it loses a second") }
            p.drag = d
        }
        let springs = try t.tables("spring")
        guard springs.count <= 8 else { throw LivenError("\(t.here("spring")) has \(springs.count) springs: a thing has at most 8") }
        p.springs = try springs.map(readSpring)
        if !p.depth, let n = p.springs.firstIndex(where: { $0.depth != nil }) {
            throw LivenError("\(t.here("spring"))\(p.springs.count > 1 ? "[\(n)]" : "").to has three numbers, and the third is a depth: only a thing whose `physics` says `depth = true` is pulled in depth")
        }
        if let c = t.values["collide"] {
            if let b = c as? Bool {
                p.collide = b ? Collide() : nil
            } else if let c = try? t.table("collide") {
                try c.only(["bounce", "friction"])
                var out = Collide()
                for (k, path) in [("bounce", \Collide.bounce), ("friction", \Collide.friction)] {
                    guard let v = try c.number(k) else { continue }
                    guard (0...1).contains(v) else { throw LivenError("\(c.here(k)) is from 0 to 1") }
                    out[keyPath: path] = v
                    p.written[k] = v
                }
                p.collide = out
            } else {
                throw LivenError("\(t.here("collide")) is true, or a table of `bounce` and `friction`, each from 0 to 1")
            }
            if !p.pushed, p.collide == nil {
                throw LivenError("\(t.here("pushed")) is false, which says the thing pushes what it meets and is not pushed: give it `collide`")
            }
        }
        if let b = try t.table("body") {
            try b.only(["radius", "box"])
            if b.has("radius"), b.has("box") { throw LivenError("\(b.here("radius")) beside `box`: a body is a circle or a box") }
            if let r = try b.number("radius") {
                guard r > 0 else { throw LivenError("\(b.here("radius")) is more than 0") }
                p.body = .radius(r)
            } else if let wh = try b.numbers("box", count: [2]) {
                if p.depth {
                    throw LivenError("\(b.here("box")) beside `depth = true`: a thing simulated in depth is a sphere, `body = { radius = r }`")
                }
                guard wh[0] > 0, wh[1] > 0 else { throw LivenError("\(b.here("box")) is a width and a height, each more than 0") }
                p.body = .box(wh[0], wh[1])
            } else {
                throw LivenError("\(t.here("body")) is `{ radius = r }` or `{ box = [w, h] }`")
            }
        }
        if p.depth, t.has("flock") {
            throw LivenError("\(t.here("flock")) beside `depth = true`: a flock moves in the picture's plane alone")
        }
        if let f = t.values["flock"] {
            if let b = f as? Bool {
                p.flock = b ? Flock() : nil
            } else if let f = try? t.table("flock") {
                try f.only(["radius", "separation", "alignment", "cohesion", "speed"])
                var out = Flock()
                if let r = try f.number("radius") {
                    guard r > 0 else { throw LivenError("\(f.here("radius")) is more than 0") }
                    out.radius = r
                }
                for (k, path) in [("separation", \Flock.separation), ("alignment", \Flock.alignment), ("cohesion", \Flock.cohesion)] {
                    guard let v = try f.number(k) else { continue }
                    guard v >= 0 else { throw LivenError("\(f.here(k)) is 0 or more") }
                    out[keyPath: path] = v
                }
                if let s = try f.number("speed") {
                    guard s > 0 else { throw LivenError("\(f.here("speed")) is more than 0: the fastest a mate flies, in px/s") }
                    out.speed = s
                }
                p.flock = out
            } else {
                throw LivenError("\(t.here("flock")) is true, or a table of `radius`, `separation`, `alignment`, `cohesion` and `speed`")
            }
        }
        if let s = try t.table("state") {
            for k in s.values.keys.sorted() {
                if let why = refusedStateName(k) { throw LivenError("\(s.here(k)): \(why)") }
                let v = s.values[k]!
                if let d = Table.double(v) {
                    p.state[k] = .number(d)
                } else if let xy = try? s.numbers(k, count: [2, 3]) {
                    p.state[k] = xy.count == 2 ? .point(xy[0], xy[1]) : .point3(xy[0], xy[1], xy[2])
                } else {
                    throw LivenError("\(s.here(k)) is \(BingoValues.shown(v)): a state's starting value is a number, a point or three numbers" + s.note(k))
                }
            }
        }
        if let raw = t.values["step"] {
            guard let s = raw as? [String: Any] else {
                throw LivenError("\(t.here("step")) is \(BingoValues.shown(raw)): it is a table of formulas, as `step = { velocity = \"= pose * 0.9\" }`")
            }
            for k in s.keys.sorted() {
                guard k == "place" || k == "velocity" || p.state[k] != nil else {
                    let names = ["place", "velocity"] + p.state.keys.sorted()
                    throw LivenError("`\(t.path).step.\(k)` is not a value the simulation carries: a step formula replaces \(names.joined(separator: ", "))")
                }
                guard let kept = s[k] as? Bingo.Kept else {
                    throw LivenError("`\(t.path).step.\(k)` is \(BingoValues.shown(s[k]!)): a value under `step` is a formula, written `= …`, worked out at each step")
                }
                p.step[k] = kept
            }
        }
        for place in fallback { p.written[place.split(separator: ".").last.map(String.init) ?? place] = nil }
        return p
    }

    /// A `spring` value (one table or a list of them) with each `to` that is a name passed through `rename`: how a
    /// copy and a cast member's use carry the names a spring reads, as they carry a `clip`.
    static func renamingSprings(_ spring: Any, _ rename: (Any) -> Any) -> Any {
        func one(_ s: Any) -> Any {
            guard var t = s as? [String: Any], let to = t["to"], to is String else { return s }
            t["to"] = rename(to)
            return t
        }
        if let list = spring as? [Any] { return list.map(one) }
        return one(spring)
    }

    /// Why `name` may not name a `state` value, or nil where it may: it would hide a name a step formula reads.
    static func refusedStateName(_ name: String) -> String? {
        if stepNames.contains(name) || Bingo.reserved.contains(name) || bodyReaders.contains(name) {
            return "`\(name)` is a name a step formula already reads, so a state value cannot take it"
        }
        guard let first = name.first, first == "_" || (first.isASCII && first.isLetter),
              name.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else {
            return "a state value's name is a letter or `_`, then letters, digits and `_`"
        }
        return nil
    }

    private static func readSpring(_ s: Table) throws -> Spring {
        try s.only(["to", "stiffness", "damping", "length"])
        let to: Anchor
        var depth: Double? = nil
        if let name = s.values["to"] as? String {
            to = .name(name)
        } else if let xy = try? s.numbers("to", count: [2, 3]) {
            to = .point(xy[0], xy[1])
            depth = xy.count == 3 ? xy[2] : nil
        } else if s.has("to") {
            throw LivenError("\(s.here("to")) is a thing's name or a point, two numbers or three with a depth")
        } else {
            throw LivenError("\(s.here("to")) is missing: a spring pulls toward a thing's name or a point")
        }
        var out = Spring(to: to)
        out.depth = depth
        for (k, path) in [("stiffness", \Spring.stiffness), ("damping", \Spring.damping), ("length", \Spring.length)] {
            guard let v = try s.number(k) else { continue }
            guard v >= 0 else { throw LivenError("\(s.here(k)) is 0 or more") }
            out[keyPath: path] = v
        }
        return out
    }
}

extension Scene {
    /// A shape's or group's `physics`, with what it refuses beside the thing's own keys: a simulated thing's place
    /// is the simulation's, so it takes no `frame.at` and no `tuck`; and a flock is the copies of one `each`.
    static func readPhysics(_ t: Table, copy: SceneLayout.Copy?, time: (Table, String) throws -> Double?) throws -> Physics? {
        guard let p = try Physics.read(t, time: time) else { return nil }
        if p.simulated {
            if (t.values["frame"] as? [String: Any])?["at"] != nil {
                throw LivenError("\(t.here("frame.at")) beside `physics`: a simulated thing's place is the simulation's from `from` on; `frame` may still give its size, tilt and opacity")
            }
            if p.depth, (t.values["frame"] as? [String: Any])?["depth"] != nil {
                throw LivenError("\(t.here("frame.depth")) beside `physics.depth = true`: a thing simulated in depth has its depth from the simulation from `from` on")
            }
            if t.has("tuck") {
                throw LivenError("\(t.here("tuck")) beside `physics`: a simulated thing's place is the simulation's from `from` on, so it does not tuck")
            }
        }
        if p.flock != nil, (copy?.count ?? 1) < 2 {
            throw LivenError("\(t.here("physics.flock")): a flock is the copies one `each` makes, and this thing is \(copy == nil ? "written once" : "made once")")
        }
        return p
    }

    /// What physics reads of other things, once every thing is read: a simulated thing is in no simulated group at
    /// any depth (its handover would read the group's place at the step the simulation is still working out), and
    /// each spring's `to` names a thing, not the one it pulls. Each name is resolved here.
    static func checkPhysics(groups: inout [Actor], actors: inout [Actor], groupLabels: [String], shapeLabels: [String], ids: [String: Int], groupNames: [String]) throws {
        let above = groups.map { (parent: $0.parent, simulated: $0.physics?.simulated == true) }
        func simulatedGroup(above parent: Int?) -> Int? {
            var up = parent, seen = 0
            while let i = up, seen <= above.count {
                if above[i].simulated { return i }
                up = above[i].parent
                seen += 1
            }
            return nil
        }
        func check(_ a: inout Actor, label: String, own: Target) throws {
            guard var p = a.physics else { return }
            if p.simulated, let g = simulatedGroup(above: a.parent) {
                throw LivenError("`\(label).physics`: it is inside `\(groupLabels[g])`, which is simulated too: a simulated thing is in no simulated group, so simulate the group or the things in it")
            }
            for i in p.springs.indices {
                guard case .name(let name) = p.springs[i].to else { continue }
                let target: Target
                if let n = ids[name] {
                    target = .shape(n)
                } else if let g = groupNames.firstIndex(of: name) {
                    target = .group(g)
                } else {
                    let there = (Array(ids.keys) + groupNames).sorted()
                    let shown = there.prefix(30).joined(separator: ", ") + (there.count > 30 ? ", …" : "")
                    throw LivenError("`\(label).physics.spring\(p.springs.count > 1 ? "[\(i)]" : "").to` names `\(name)`, which is no thing's `id` or group's name (there are: \(shown.isEmpty ? "none" : shown))")
                }
                if target == own {
                    throw LivenError("`\(label).physics.spring\(p.springs.count > 1 ? "[\(i)]" : "").to` names this thing itself: a spring pulls toward another thing or a point")
                }
                p.springs[i].target = target
            }
            a.physics = p
        }
        for i in groups.indices { try check(&groups[i], label: groupLabels[i], own: .group(i)) }
        for n in actors.indices { try check(&actors[n], label: shapeLabels[n], own: .shape(n)) }
    }
}
