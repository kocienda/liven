import Foundation

/// A named move: a file that says how a thing arrives, leaves, travels from one place to another or calls attention
/// to itself, in the scene's own acts. A scene uses one by name (`enter = "pop"`), and the move becomes the `fly`,
/// `appear`, `exit`, `move` or `accent` its `[acts]` write, with its params, the chosen option of each choice and the
/// use's own times put in for each `$name` and every `=` string worked out. Beside its role's one act a move may
/// write `accent` entries, and may name the carriage it brings, behaviors that work from the act's start until its
/// settle is over and no longer. Nothing after the reader sees a move: the schedule and the frames see the acts.
public struct Move {
    public enum Role: String, CaseIterable {
        case enter, leave, travel, accent

        /// The acts a move of this role writes in its `[acts]`: exactly one of them.
        var acts: [String] {
            switch self {
            case .enter: return ["fly", "appear", "draw"]
            case .leave: return ["exit", "draw"]
            case .travel: return ["move"]
            case .accent: return ["accent"]
            }
        }

        /// The names `$` answers from every use of a move of this role, which a param may not take: a trip's `to`,
        /// where the thing stands as it starts, `start`, and the distance between them beside the times and the frame.
        var builtIns: [String] { Move.builtIns + (self == .travel ? ["to", "start", "distance"] : []) }
    }

    /// How the kind of thing a move suits moves, which decides the parts the move has: whether it winds, arcs,
    /// strikes and settles. With its role it is a move's place on the grid the catalog is listed by.
    public enum Way: String, CaseIterable {
        case inPlace = "in-place", onATrack = "on-a-track", ownPower = "own-power", thrownOrDropped = "thrown-or-dropped", builtOrDrawn = "built-or-drawn"

        /// Its heading in a listing: `In place`.
        public var heading: String {
            let words = rawValue.replacingOccurrences(of: "-", with: " ")
            return words.prefix(1).uppercased() + words.dropFirst()
        }
    }

    /// A law of motion a move may say it serves: the nine of `docs/motion.md` the engine carries, by name, in the
    /// laws' own order.
    public enum Law: String, CaseIterable {
        case squashAndStretch = "squash-and-stretch", followThrough = "follow-through", anticipation, overlappingAction = "overlapping-action"
        case slowInAndSlowOut = "slow-in-and-slow-out", arcs, timing, secondaryAction = "secondary-action", exaggeration

        /// Its number among the laws, from 1.
        public var number: Int { Law.allCases.firstIndex(of: self)! + 1 }
    }

    /// The file's name without `.toml`; a built-in's own.
    public let name: String
    public let role: Role
    /// One line of what it is, what it is for and the kind of thing it suits.
    public let summary: String
    /// Its way, where the file says: a file with none is listed under no way.
    public let way: Way?
    /// The laws it serves, in the laws' order, each once; none where the file names none.
    public let laws: [Law]
    /// Its seconds, where a use gives none.
    public let dur: Double
    /// Its curve as written, where a use gives none; nil where the file gives none, which is its act's own curve.
    public let ease: Any?
    /// The names a use may set, with their defaults.
    public let params: [String: Any]
    /// For a param whose value names an option, each option's keys, which become params where it is chosen.
    public let choices: [String: [String: [String: Any]]]
    /// The one act it becomes, by its key, with `$name` and `=` strings not yet worked out.
    public let act: String
    public let acts: [String: Any]
    /// The carriage it brings: behaviors, each a name or a table with `use`, put on the thing it is used on and held
    /// to the stretch from its act's start to `Move.settle` past the end of the last act it writes.
    public let carriage: [Any]
    /// The file it was read from; nil for a built-in.
    public let source: URL?

    /// The names `$` answers from every use, which a param may not take.
    public static let builtIns = ["at", "dur", "end", "ease", "frame_w", "frame_h"]

    /// How long past a move's last act its carriage still works, seconds: the time a thing gives for after a
    /// strike, and two of the steps `carry` reads its speed at, past which nothing of the move is left in its sum
    /// and a soft body stands true.
    public static let settle = Squash.time + 2 * Carry.step

    /// Whether it writes `accent` entries beside the one act of its role.
    public var addsAccents: Bool { role != .accent && acts["accent"] != nil }

    /// A move's `=` string, its params already filled, worked out by Bingo: a number as a `Double`, a point as
    /// `[Double, Double]`; anything it cannot read is refused with the string and the move. `jaunt()` reads `jaunt`,
    /// the jaunt of the thing the move is used on, `material('give')` a number of `material`, what it is made of,
    /// and `trip_time` both.
    static func worked(_ text: String, move: String, jaunt: Double = 0, material: Material = .neutral) throws -> Any {
        do {
            var scope = Bingo.Scope()
            scope.jaunt = jaunt
            scope.material = material
            return try Bingo.evaluate(text, in: scope).tomlValue
        } catch let failure as Bingo.Failure {
            throw LivenError("the move `\(move)` writes `\(text)`: \(failure)")
        }
    }

    /// A value with every `=` string in it worked out, as `worked` works one: a curve written with arithmetic, as
    /// `{ anticipate = "= 0.08 * jaunt()", then = "out-quart" }`.
    static func workedThrough(_ any: Any, move: String, jaunt: Double = 0, material: Material = .neutral) throws -> Any {
        if let d = any as? [String: Any] { return try d.mapValues { try workedThrough($0, move: move, jaunt: jaunt, material: material) } }
        if let a = any as? [Any] { return try a.map { try workedThrough($0, move: move, jaunt: jaunt, material: material) } }
        if let s = any as? String, s.hasPrefix("=") { return try worked(s, move: move, jaunt: jaunt, material: material) }
        return any
    }

    /// A move file's text read, as `name`, from `source` (nil for a built-in), with every rule of its format checked.
    public init(name: String, text: String, at source: URL?) throws {
        let t = Table(try TOML.parse(text), path: "move \(name)")
        try t.only(["role", "summary", "way", "laws", "dur", "ease", "params", "choices", "acts", "carriage"])
        let roleName = try t.require("role", try t.string("role"))
        guard let role = Role(rawValue: roleName) else { throw LivenError("\(t.here("role")) is enter, leave, travel or accent, not `\(roleName)`") }
        let summary = try t.require("summary", try t.string("summary"))
        var way: Way?
        if let written = try t.string("way") {
            guard let w = Way(rawValue: written) else {
                throw LivenError("\(t.here("way")) is one of \(Way.allCases.map(\.rawValue).joined(separator: ", ")), not `\(written)`")
            }
            way = w
        }
        var laws: [Law] = []
        if let written = t.values["laws"] {
            let known = Law.allCases.map(\.rawValue).joined(separator: ", ")
            guard let names = written as? [String] else { throw LivenError("\(t.here("laws")) is a list of the laws the move serves, each one of \(known)") }
            for n in names {
                guard let law = Law(rawValue: n) else { throw LivenError("\(t.here("laws")) names `\(n)`, which is not a law: each is one of \(known)") }
                if !laws.contains(law) { laws.append(law) }
            }
            laws.sort { $0.number < $1.number }
        }
        let dur = try t.require("dur", try t.number("dur"))
        guard dur > 0 else { throw LivenError("\(t.here("dur")) is more than 0: its seconds") }
        // Its curve may be written with arithmetic, which each use works out for its own thing: checked here as
        // a thing at `jaunt` 0 of no material would have it.
        if t.has("ease") { _ = try Curve.read(try Move.workedThrough(t.values["ease"]!, move: name), at: "move \(name).ease") }

        let params = try t.table("params")?.values ?? [:]
        for k in params.keys.sorted() where role.builtIns.contains(k) || k == "move" {
            throw LivenError("`move \(name).params.\(k)` is a name every use has: a param cannot take it")
        }
        var choices: [String: [String: [String: Any]]] = [:]
        if let c = try t.table("choices") {
            for param in c.values.keys.sorted() {
                guard let chosen = params[param] else {
                    throw LivenError("`\(c.path).\(param)` is not a param of the move (its `[params]` name the defaults)")
                }
                let options = try c.require(param, try c.table(param))
                guard chosen is String else { throw LivenError("`move \(name).params.\(param)` names one of its options, as a string") }
                var each: [String: [String: Any]] = [:]
                for option in options.values.keys {
                    let keys = try options.require(option, try options.table(option)).values
                    for k in keys.keys.sorted() where params[k] != nil || role.builtIns.contains(k) || k == "move" {
                        throw LivenError("`\(options.path).\(option).\(k)` is already a param's name")
                    }
                    each[option] = keys
                }
                choices[param] = each
                guard let s = chosen as? String, each[s] != nil else {
                    throw LivenError("`move \(name).params.\(param)` is `\(chosen)`, which is not one of its options (\(each.keys.sorted().joined(separator: ", ")))")
                }
            }
        }

        let acts = try t.require("acts", try t.table("acts"))
        try acts.only(role.acts + (role == .accent ? [] : ["accent"]))
        let own = acts.values.keys.filter { role.acts.contains($0) }
        guard own.count == 1, let act = own.first else {
            throw LivenError("`move \(name).acts` holds one of \(role.acts.joined(separator: ", ")) for a move whose role is \(role.rawValue)" + (role == .accent ? "" : ", and may hold `accent` beside it"))
        }
        if role != .accent { _ = try acts.require(act, try acts.table(act)) }
        _ = try acts.tables("accent")

        var carriage: [Any] = []
        if let c = t.values["carriage"] {
            guard let list = c as? [Any], list.allSatisfy({ $0 is String || ($0 as? [String: Any])?["use"] is String }) else {
                throw LivenError("\(t.here("carriage")) is a list of the behaviors the move brings, each a name or a table with `use`")
            }
            carriage = list
        }

        self.name = name
        self.role = role
        self.summary = summary
        self.way = way
        self.laws = laws
        self.dur = dur
        self.ease = t.values["ease"]
        self.params = params
        self.choices = choices
        self.act = act
        self.acts = acts.values
        self.carriage = carriage
        self.source = source
    }

    /// The curve its act moves on with none written: `fly` and `appear` out-cubic, `exit` in-cubic, `move`
    /// in-out-cubic; an accent has none.
    var defaultEase: String { role == .enter ? "out-cubic" : role == .leave ? "in-cubic" : role == .travel ? "in-out-cubic" : "linear" }

    /// The keys a use may write: `move`, its times and curve, a trip's `to`, and the move's params.
    var useKeys: [String] { ["move", "at", "dur", "ease"] + (role == .travel ? ["to"] : []) + params.keys.sorted() }

    /// The curve its act moves on when the use names none, as written: `back`, `out-cubic`. A curve written with
    /// arithmetic is named as it is at `jaunt` 0, the curve it winds from.
    public var curveName: String {
        guard let ease else { return defaultEase }
        if let name = ease as? String { return name }
        guard let curve = try? Curve.read(try Move.workedThrough(ease, move: name), at: "move \(name).ease") else { return defaultEase }
        if case .anticipate(share: 0, let back) = curve { return back ? "back" : "out-cubic" }
        return CastMembers.written(curve.written)
    }

    /// How a use is written in full: `enter = { move = "pop", at = <time>, dur = <seconds>, ease = <curve>, from =
    /// <number> }`, a param with choices listing them.
    public var fullUse: String {
        let params = self.params.keys.sorted().map { name -> String in
            guard let options = choices[name] else { return "\(name) = <number>" }
            let sorted = options.keys.sorted()
            let listed = sorted.count > 1 ? sorted.dropLast().joined(separator: ", ") + " or " + sorted.last! : sorted.joined()
            return "\(name) = <\(listed)>"
        }
        let keys = ["move = \"\(name)\"", "at = <time>"] + (role == .travel ? ["to = [<x>, <y>]"] : []) + ["dur = <seconds>", "ease = <curve>"] + params
        return "\(role.rawValue) = { \(keys.joined(separator: ", ")) }"
    }

    /// The act a use with nothing but its name draws as, written as a scene would write it: every default and
    /// built-in filled in but the use's own time, which stays `<at>`, and arithmetic left as written where it needs
    /// that time (or the frame's size, when no `frame` is given).
    public func drawn(frame: (w: Double, h: Double)? = nil) -> String {
        var values = params
        for (param, options) in choices {
            if let chosen = params[param] as? String, let keys = options[chosen] { for (k, v) in keys { values[k] = v } }
        }
        values["dur"] = dur
        values["ease"] = ease is String ? ease! : curveName
        if let frame {
            values["frame_w"] = frame.w
            values["frame_h"] = frame.h
        }
        let open = ["at", "end"] + (role == .travel ? ["to", "start", "distance"] : []) + (frame == nil ? ["frame_w", "frame_h"] : [])
        let order = ["at", "land", "flight", "dur", "from", "to", "by", "scale", "spin", "hinge", "parts", "tilt", "fade", "wave", "count", "decay", "ease"]
        func quoted(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
        func shown(_ any: Any) -> String {
            if let d = any as? [String: Any] {
                let keys = d.keys.sorted { (order.firstIndex(of: $0) ?? order.count, $0) < (order.firstIndex(of: $1) ?? order.count, $1) }
                return "{ " + keys.map { "\($0) = \(shown(d[$0]!))" }.joined(separator: ", ") + " }"
            }
            if let a = any as? [Any] { return "[" + a.map(shown).joined(separator: ", ") + "]" }
            if let s = any as? String {
                if s == "$at" { return "<at>" }
                if s == "$end" { return "<at> + \(CastMembers.written(dur))" }
                guard s.contains("$") else { return quoted(s) }
                // A time worked out from the use's own: what it adds to `<at>`, where everything else it reads is known.
                if s.hasPrefix("="), s.contains("$at"), !open.contains(where: { $0 != "at" && s.contains("$" + $0) }) {
                    func worked(at: Double) -> Double? {
                        var filled = values
                        filled["at"] = at
                        guard let text = try? CastMembers.substitute(s, filled, missing: { LivenError($0) }) as? String else { return nil }
                        return (try? Move.worked(text, move: name)) as? Double
                    }
                    if let zero = worked(at: 0), let one = worked(at: 1), abs(one - zero - 1) < 1e-9 { return "<at> + \(CastMembers.written(zero))" }
                }
                if open.contains(where: { s.contains("$" + $0) }) { return quoted(s) }
                guard let value = try? CastMembers.substitute(s, values, missing: { LivenError($0) }) else { return quoted(s) }
                if let text = value as? String {
                    if text.hasPrefix("="), let v = try? Move.worked(text, move: name) { return shown(v) }
                    return quoted(text)
                }
                return shown(value)
            }
            if any is Bool { return CastMembers.written(any) }
            if Table.double(any) != nil { return CastMembers.written(any) }
            return CastMembers.written(any)
        }
        guard let body = acts[act] else { return "\(act) = {}" }
        return "\(act) = \(shown(body))"
    }
}

/// Where a named move is used: the key it is under, its entry in an `accent` list, the move's name and where the
/// scene file writes the use. Every act a move becomes carries it.
public struct MoveUse: Equatable {
    /// `enter`, `leave`, `travel` or `accent`.
    public let key: String
    /// Its place in the file's `accent` list; nil for a use written alone.
    public let index: Int?
    /// The move's name.
    public let name: String
    /// `shape[3].enter`, `shape[3].accent[1]`; nil for a use a cast member file writes.
    public let address: SceneFile.Address?

    public init(key: String, index: Int?, name: String, address: SceneFile.Address?) {
        self.key = key
        self.index = index
        self.name = name
        self.address = address
    }

    /// The use among its thing's, as a move's carriage is tied to it: `enter`, `travel[1]`.
    var tag: String { MoveUse.tag(key: key, index: index) }

    static func tag(key: String, index: Int?) -> String { key + (index.map { "[\($0)]" } ?? "") }
}

extension MotionCatalog {
    /// The carriage the named moves a thing uses bring it: for each use under `enter`, `leave`, `travel` and
    /// `accent` whose move names any, each behavior's use with the move's params, the use's own over its defaults,
    /// put in for each `$name`, and the use's tag, which ties the behavior's window to that use's acts. A use
    /// that names no move, or one of another role, brings none: the act readers refuse it where it is written.
    ///
    /// What a use carries is resolved from three places, the nearest winning. A thing that writes `carriage`, even
    /// as `[]`, carries that list alone over each of its uses, nothing of its move's or of `standing`, its style's.
    /// A thing that writes none carries its move's own and `standing` together, and where both name one behavior
    /// the style's use stands where the move's stood.
    func carriage(of thing: [String: Any], at path: String, group: Bool, standing: [Any] = []) throws -> [(use: Any, tag: String)] {
        let own = thing["carriage"] as? [Any]
        var out: [(use: Any, tag: String)] = []
        for role in Move.Role.allCases {
            let key = role.rawValue
            let uses: [(Any, Int?)]
            switch thing[key] {
            case nil: uses = []
            case let list as [Any] where role == .travel || role == .accent: uses = list.enumerated().map { ($1, $0) }
            case let one?: uses = [(one, nil)]
            }
            for (use, index) in uses {
                guard let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String),
                      let move = try move(named: name), move.role == role else { continue }
                let tag = MoveUse.tag(key: key, index: index)
                if let own {
                    for c in own { out.append((c, tag)) }
                    continue
                }
                guard !move.carriage.isEmpty || !standing.isEmpty else { continue }
                var params = move.params
                if let written = use as? [String: Any] { for k in move.params.keys where written[k] != nil { params[k] = written[k] } }
                for (param, options) in move.choices {
                    if let chosen = params[param] as? String, let keys = options[chosen] { for (k, v) in keys { params[k] = v } }
                }
                let here = "\(path).\(MoveUse.tag(key: key, index: index)) (\(name)).carriage"
                func filled(_ any: Any) throws -> Any {
                    if let d = any as? [String: Any] { return try d.mapValues(filled) }
                    if let a = any as? [Any] { return try a.map(filled) }
                    guard let s = any as? String, s.contains("$") else { return any }
                    return try CastMembers.substitute(s, params) { LivenError("`\(here)` asks for `$\($0)`, which is not a param of the move `\(name)`") }
                }
                var carried = try move.carriage.map(filled)
                for s in standing {
                    if let k = carried.firstIndex(where: { Move.carriageName($0) == Move.carriageName(s) }) { carried[k] = s } else { carried.append(s) }
                }
                for c in carried { out.append((c, tag)) }
            }
        }
        return out
    }
}

extension Move {
    /// A written `carriage`, a style's or a thing's, checked as a list of behavior uses, each a name or a table with
    /// `use`. Whether each names a carriage behavior is the behavior catalog's to say (`BehaviorCatalog.checkCarriage`).
    static func carriageList(_ any: Any, at here: String) throws -> [Any] {
        guard let list = any as? [Any], list.allSatisfy({ carriageName($0) != nil }) else {
            throw LivenError("\(here) is a list of the carriage behaviors a thing takes while a named move moves it, each a name or a table with `use`, as `carriage = [\"settle\"]`")
        }
        return list
    }

    /// The behavior a carriage entry names.
    static func carriageName(_ use: Any) -> String? { (use as? String) ?? ((use as? [String: Any])?["use"] as? String) }

    /// A carriage list as TOML writes it, a table's `use` first and its other keys in order.
    static func written(carriage: [Any]) -> String {
        func value(_ any: Any) -> String {
            if let s = any as? String { return "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
            if let a = any as? [Any] { return "[" + a.map(value).joined(separator: ", ") + "]" }
            if let d = any as? [String: Any] {
                let keys = d.keys.sorted { ($0 == "use" ? 0 : 1, $0) < ($1 == "use" ? 0 : 1, $1) }
                return "{ " + keys.map { "\($0) = \(value(d[$0]!))" }.joined(separator: ", ") + " }"
            }
            return CastMembers.written(any)
        }
        return value(carriage)
    }
}

extension BehaviorCatalog {
    /// Refuses a `carriage` entry that names no carriage behavior. `path` is the table the key is written on.
    func checkCarriage(_ list: [Any], at path: String) throws {
        for use in list {
            guard let name = Move.carriageName(use) else { continue }
            if let b = try behavior(named: name), b.family == "carriage" { continue }
            let there = BehaviorCatalog.builtIn.filter { $0.family == "carriage" }.map(\.name).joined(separator: ", ")
            throw LivenError("`\(path.isEmpty ? "" : path + ".")carriage` names `\(name)`, which is no carriage behavior (there are: \(there))")
        }
    }
}

extension Scene {
    /// The carriage a movie's style gives every thing a named move moves: the style's `[motion] carriage`, checked,
    /// or nothing where the movie's jaunt, its own top-level `jaunt` or else its style's, is 0 and the movie file
    /// writes no `jaunt` on anything in it. A carriage multiplies by `jaunt`, so there it would show nothing and
    /// only lengthen what stirs. Only the movie file is looked at, never a cast member's.
    static func standingCarriage(_ file: [String: Any], _ env: Env) throws -> [Any] {
        let list = env.style.motion.carriage
        guard !list.isEmpty else { return [] }
        try env.behaviorCatalog.checkCarriage(list, at: "[motion]")
        func writes(_ any: Any) -> Bool {
            if let d = any as? [String: Any] { return d["jaunt"] != nil || d.values.contains(where: writes) }
            if let a = any as? [Any] { return a.contains(where: writes) }
            return false
        }
        let movie = Table.double(file["jaunt"]) ?? env.style.motion.jaunt
        if movie == 0, !file.contains(where: { $0.key != "style" && $0.key != "jaunt" && writes($0.value) }) { return [] }
        return list
    }
}

/// The curves and moves a scene may name: the moves beside the scene, then a library's, then the built-ins, an
/// earlier folder's move winning over a later one's and over a built-in of the same name. A folder's file is read
/// the first time it is asked for, so one that does not read fails only the scenes that use it.
public final class MotionCatalog {
    /// The folders looked in, in order: the first that has a move by a name gives it.
    public let folders: [URL]
    private var read: [URL: Result<Move, LivenError>] = [:]
    private let lock = NSLock()

    public init(folders: [URL]) {
        self.folders = folders
    }

    /// The moves Liven carries, from `BuiltInMoves`.
    public static let builtIn: [Move] = BuiltInMoves.texts.map { try! Move(name: $0.name, text: $0.text, at: nil) }

    /// The built-ins a movie may still name that are offered nowhere: left out of `moves`, and so of `liven moves`,
    /// Add Act, the completion and an error's list, unless a folder has a move of the name.
    public static let withheld: Set<String> = ["spin-in"]

    /// Every curve's name, in `Curve.names`' order, with one line of its character.
    public static let curves: [(name: String, summary: String)] = Curve.names.map { ($0, curveSummaries[$0] ?? "") }

    static let curveSummaries = [
        "linear": "Steady from start to end: mechanical, for a throw or a constant drift.",
        "in-quad": "Starts gently and speeds up: a soft departure.",
        "out-quad": "Quick at first and slowing gently: a soft arrival.",
        "in-out-quad": "Eases in and out gently: an unhurried trip.",
        "in-cubic": "Starts slowly and accelerates away: the default exit.",
        "out-cubic": "Fast off the mark and easing to rest: the default arrival.",
        "in-out-cubic": "Eases in and out: the default for a move and a tuck.",
        "in-quart": "Holds back, then leaves quickly: a decided exit.",
        "out-quart": "Very quick, then a long settle: a smooth, calm arrival.",
        "in-out-quart": "A slow start and a slow end with a quick middle: a deliberate trip.",
        "in-expo": "Barely moves, then rushes off: dramatic.",
        "out-expo": "Rushes in and stops softly: snappy and modern.",
        "in-out-expo": "Still at both ends with a rush between: a cut-like trip.",
        "back": "Passes its mark a little and comes back: a cheerful arrival.",
        "bounce": "Lands and bounces to rest: playful, with weight.",
        "elastic": "Rings past rest like a plucked string: springy and loud.",
        "spring": "Overshoots a little and settles, inside the act's time: lively, physical.",
        "spring-soft": "Barely overshoots before it settles: physical but calm.",
        "spring-snappy": "Overshoots more and settles quickly: bright and energetic.",
        "anticipate": "Winds back a little before it goes, then out and easing to rest: a thing gathering itself.",
        "anticipate-back": "Winds back, goes, and passes its mark a little before it comes back: anticipation with a cheerful arrival.",
    ]

    /// A move by name, from the first folder with a file of that name, else the built-ins; nil where none has it.
    /// A folder file that does not read is refused with its path and its error. A built-in that took a new name
    /// is asked for by it, since a movie's old name is read as the new one, so a folder's own file under the old
    /// name still answers where the folder has none under the new.
    public func move(named name: String) throws -> Move? {
        let former = Upgrade.moveNames.filter { $0.new == name }.map(\.old)
        for folder in folders {
            for written in [name] + former {
                let file = folder.appendingPathComponent("\(written).toml")
                guard FileManager.default.fileExists(atPath: file.path) else { continue }
                return try parsed(file, name: name).get()
            }
        }
        return MotionCatalog.builtIn.first { $0.name == name }
    }

    private func parsed(_ file: URL, name: String) -> Result<Move, LivenError> {
        lock.lock()
        defer { lock.unlock() }
        if let r = read[file] { return r }
        let r: Result<Move, LivenError>
        do {
            r = .success(try Move(name: name, text: String(contentsOf: file, encoding: .utf8), at: file))
        } catch {
            r = .failure(LivenError("\(file.path): \(error)"))
        }
        read[file] = r
        return r
    }

    /// One move as the catalog lists it: its name and where it is from, and the move, or why its file does not read.
    public struct Entry {
        public let name: String
        public let source: URL?
        public let move: Move?
        public let error: String?
    }

    /// Every move a scene is offered, each once: the built-ins in their order but those withheld, each replaced by
    /// a folder's move of the same name, then the folders' other moves by name, an earlier folder's winning.
    public var moves: [Entry] {
        var found: [String: URL] = [:]
        var order: [String] = []
        for folder in folders {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for file in names.sorted() where file.hasSuffix(".toml") {
                let name = String(file.dropLast(5))
                guard found[name] == nil else { continue }
                found[name] = folder.appendingPathComponent(file)
                order.append(name)
            }
        }
        func entry(_ name: String, _ file: URL) -> Entry {
            switch parsed(file, name: name) {
            case .success(let m): return Entry(name: name, source: file, move: m, error: nil)
            case .failure(let e): return Entry(name: name, source: file, move: nil, error: e.description)
            }
        }
        var out = MotionCatalog.builtIn.compactMap { m -> Entry? in
            if let file = found[m.name] { return entry(m.name, file) }
            return MotionCatalog.withheld.contains(m.name) ? nil : Entry(name: m.name, source: nil, move: m, error: nil)
        }
        let builtIns = Set(MotionCatalog.builtIn.map(\.name))
        out += order.filter { !builtIns.contains($0) }.map { entry($0, found[$0]!) }
        return out
    }

    /// `liven curves`' lines: each curve with one line of its character, then the two custom forms and where `ease`
    /// goes. The API connection sends the very same text.
    public static func text(curves: [(name: String, summary: String)] = MotionCatalog.curves) -> [String] {
        curves.map { "\($0.name.count < 14 ? $0.name.padding(toLength: 14, withPad: " ", startingAt: 0) : $0.name) \($0.summary)" } + [
            "custom: ease = [x1, y1, x2, y2] (a cubic bezier), ease = { spring = { bounce = 0.3 } } or ease = { anticipate = 0.12 } (the share of the trip it winds back by, anticipate-back alike; in a move, = 0.08 * jaunt() follows the dial), or ease = { anticipate = 0.1, then = \"in-cubic\" } (the same wind before any other curve)",
            "ease goes on fly, appear, move, draw, tuck, exit and accent; with none each moves as it always has: fly and appear out-cubic, move, draw and tuck in-out-cubic, exit in-cubic, and an accent's wave runs steadily",
        ]
    }

    /// `liven moves`' lines, by the grid: the moves under `enter`, `leave`, `travel` and `accent`, and under each
    /// role by way in `Move.Way`'s order, a move whose file says no way under `Other` last, each with its time, its
    /// summary, its params and the laws it serves, a folder's with the folder; a file that does not read is one line
    /// with its error.
    public static func text(moves: [Entry]) -> [String] {
        var lines: [String] = []
        for role in Move.Role.allCases {
            // A role none of the moves has is given no heading.
            guard moves.contains(where: { $0.move?.role == role }) else { continue }
            lines.append(role.rawValue)
            for way in Move.Way.allCases.map(Optional.some) + [nil] {
                let under = moves.filter { $0.move?.role == role && $0.move?.way == way }
                guard !under.isEmpty else { continue }
                lines.append(" " + (way?.heading ?? "Other"))
                for entry in under {
                    let move = entry.move!
                    var first = "  \(move.name.padding(toLength: 12, withPad: " ", startingAt: 0)) \(CastMembers.written(move.dur)) s  \(move.summary)"
                    if let source = entry.source { first += "  (\(source.deletingLastPathComponent().path))" }
                    lines.append(first)
                    if !move.params.isEmpty {
                        let params = move.params.keys.sorted().map { name -> String in
                            let value = CastMembers.written(move.params[name]!)
                            guard let options = move.choices[name] else { return "\(name) (\(value))" }
                            return "\(name) (\(value): \(options.keys.sorted().joined(separator: ", ")))"
                        }
                        lines.append("               params: " + params.joined(separator: ", "))
                    }
                    if !move.laws.isEmpty { lines.append("               laws: " + move.laws.map(\.rawValue).joined(separator: ", ")) }
                }
            }
        }
        for entry in moves where entry.move == nil {
            lines.append("  \(entry.name.padding(toLength: 12, withPad: " ", startingAt: 0)) does not read: \(entry.error ?? "")")
        }
        lines.append("a way is how that kind of thing moves, and so which parts of a move it has: in place winds and settles by its size, on a track eases and stops true, under its own power winds, arcs and lands softly, thrown or dropped has no wind, arcs and strikes hard, built or drawn goes part by part; laws names the laws of motion a move serves, each scaled by the thing's jaunt and material")
        lines.append("use: enter = \"pop\", or enter = { move = \"pop\", at = 1.2, dur = 0.5, ease = \"spring\", from = 0.6 }; leave and accent alike, and travel = { move = \"glide\", at = 2, to = [960, 540] }")
        return lines
    }

    /// The moves of a role a scene may name, for an error that lists them.
    func names(of role: Move.Role) -> [String] { moves.compactMap { $0.move?.role == role ? $0.name : nil } }

    /// A use of a named move (`"pop"`, or a table with `move`) under `key` worked out into the act it becomes: the
    /// act's key, and a table holding that act, its path `<path> (<name>)` so that an error inside it says both
    /// where the use is and which move it is. `time` reads the use's `at` through the scene's beats; a `leave`
    /// with no `at` is at `snap`, and refused where there is none.
    func expand(_ use: Any, key: String, index: Int?, at path: String, address: SceneFile.Address?, frame: (w: Double, h: Double), snap: Double?,
                time: (Table, String) throws -> Double?, jaunt: Double = 0, material: Material = .neutral, written: [String: Any] = [:],
                trip: (to: [Double], start: [Double])? = nil) throws -> (act: String, table: Table, named: MoveUse) {
        let u: Table
        let name: String
        if let s = use as? String {
            u = Table([:], path: path)
            name = s
        } else if let d = use as? [String: Any], let s = d["move"] as? String {
            u = Table(d, path: path, written: written)
            name = s
        } else {
            throw LivenError("`\(path)` is a move's name, or a table with `move`")
        }
        let role = Move.Role(rawValue: key)!
        guard let move = try move(named: name) else {
            throw LivenError("`\(path)`: no move `\(name)` (there are: \(names(of: role).joined(separator: ", ")))")
        }
        guard move.role == role else {
            throw LivenError("`\(path)`: `\(name)` is a move to \(move.role.rawValue), not to \(key)")
        }
        try u.only(move.useKeys)

        let at: Double
        if let a = try time(u, "at") {
            at = a
        } else if role == .leave {
            guard let snap else { throw LivenError("`\(path)` needs `at`, or a beat named `snap`") }
            at = snap
        } else {
            at = 0
        }
        let dur = try u.number("dur", or: move.dur)
        guard dur > 0 else { throw LivenError("\(u.here("dur")) is more than 0: its seconds") }
        if u.has("ease") {
            do {
                _ = try Curve.read(u.values["ease"], at: "\(path).ease")
            } catch let e as LivenError where !u.note("ease").isEmpty {
                // A formula that gave no curve says what it gave.
                throw LivenError(e.description + u.note("ease"))
            }
        }
        let ease = try u.values["ease"] ?? move.ease.map { try Move.workedThrough($0, move: name, jaunt: jaunt, material: material) } ?? move.defaultEase

        var params = move.params
        for k in move.params.keys where u.has(k) { params[k] = u.values[k] }
        for (param, options) in move.choices {
            guard let chosen = params[param] as? String, let keys = options[chosen] else {
                throw LivenError("\(u.here(param)) is one of \(options.keys.sorted().joined(separator: ", "))")
            }
            for (k, v) in keys { params[k] = v }
        }
        params["at"] = at
        params["dur"] = dur
        params["end"] = at + dur
        params["ease"] = ease
        params["frame_w"] = frame.w
        params["frame_h"] = frame.h
        if let trip {
            params["to"] = trip.to
            params["start"] = trip.start
            params["distance"] = hypot(trip.to[0] - trip.start[0], trip.to[1] - trip.start[1])
        }

        let here = "\(path) (\(name))"
        let have = move.params.keys.sorted().joined(separator: ", ")
        func filled(_ any: Any, at place: String) throws -> Any {
            if let d = any as? [String: Any] {
                var o: [String: Any] = [:]
                for (k, v) in d { o[k] = try filled(v, at: "\(place).\(k)") }
                return o
            }
            if let a = any as? [Any] { return try a.enumerated().map { try filled($1, at: "\(place)[\($0)]") } }
            guard let s = any as? String else { return any }
            var value: Any = s
            if s.contains("$") {
                value = try CastMembers.substitute(s, params) { missing in
                    LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the move `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                }
            }
            if let text = value as? String, text.hasPrefix("=") { return try Move.worked(text, move: name, jaunt: jaunt, material: material) }
            return value
        }
        guard let acts = try filled(move.acts, at: here) as? [String: Any] else { throw LivenError("`\(here)` has no acts") }
        return (move.act, Table(acts, path: here), MoveUse(key: key, index: index, name: name, address: address))
    }
}

extension Scene {
    /// Holds each behavior a named move carried to that move's own stretch: from the start of the first act the
    /// use became to `Move.settle` past the end of its last, in the thing's own time, so the carriage works on that
    /// move and on nothing the thing does apart from it. A part a sprite handed its carriage reads the stretch
    /// off the sprite, whose use it was. Done once the acts are read, since a move that times itself by
    /// `trip_time` does not know its length before.
    ///
    /// A behavior held to a stretch reads, before it, as at its start and, after it, as at its end, and carriage
    /// reads how its thing moves, whatever moves it. So a stretch begins and ends with the thing at rest: one
    /// that another act of the thing runs into, or ends less than `Move.settle` before, takes that act in, and so
    /// on, until the thing has stood still that long at both ends. Moves that come so close share one stretch,
    /// and a behavior more than one of them brings works once across it, as the first of them gave it.
    static func holdCarriage(groups: inout [Actor], actors: inout [Actor]) {
        let settle = LivenKit.Move.settle
        /// When each act that moves `a` runs, in its own time.
        func runs(_ a: Actor) -> [(from: Double, to: Double)] {
            var out: [(from: Double, to: Double)] = []
            switch a.enter {
            case .still: break
            case .fly(let e): out.append((e.land - e.flight, e.land))
            case .appear(let e): out.append((e.at, e.at + e.dur * 1.2))
            }
            for m in a.moves { out.append((m.at + a.index * m.stagger, m.at + a.index * m.stagger + m.dur)) }
            for c in a.accents { out.append((c.at + a.index * c.stagger, c.at + a.index * c.stagger + c.dur)) }
            if let k = a.tuck { out.append((k.at + a.index * k.stagger, k.at + a.index * k.stagger + k.dur)) }
            if let e = a.exit { out.append((e.at, e.at + e.dur)) }
            return out
        }
        func stretch(of tag: String, on a: Actor) -> (from: Double, to: Double)? {
            var from = Double.infinity, to = -Double.infinity
            func take(_ use: MoveUse?, _ start: Double, _ end: Double) {
                guard use?.tag == tag else { return }
                from = min(from, start)
                to = max(to, end)
            }
            switch a.enter {
            case .still: break
            case .fly(let e): take(e.named, e.land - e.flight, e.land)
            case .appear(let e): take(e.named, e.at, e.at + e.dur * 1.2)
            }
            for m in a.moves { take(m.named, m.at + a.index * m.stagger, m.at + a.index * m.stagger + m.dur) }
            for c in a.accents { take(c.named, c.at + a.index * c.stagger, c.at + a.index * c.stagger + c.dur) }
            for d in a.draws { take(d.named, d.at + a.index * d.stagger, d.at + a.index * d.stagger + d.dur) }
            if let e = a.exit { take(e.named, e.at, e.at + e.dur) }
            return from <= to ? (from, to) : nil
        }
        let above = groups
        func hold(_ a: inout Actor) {
            for (key, chain) in a.frame where chain.contains(where: { $0.carrier != nil }) {
                var held: [Bingo.Kept] = []
                for var kept in chain {
                    guard let tag = kept.carrier else { held.append(kept); continue }
                    // The use's own stretch, on the thing or on the sprite that handed it the carriage, with what
                    // else moves either.
                    var found = stretch(of: tag, on: a)
                    var others = runs(a)
                    var parent = a.parent
                    while found == nil, let p = parent {
                        found = stretch(of: tag, on: above[p])
                        others += runs(above[p])
                        parent = above[p].parent
                    }
                    guard let own = found else { held.append(kept); continue }
                    var from = own.from, to = own.to
                    var grew = true
                    while grew {
                        grew = false
                        for run in others where run.from < to + settle && run.to > from - settle && (run.from < from || run.to > to) {
                            from = min(from, run.from)
                            to = max(to, run.to)
                            grew = true
                        }
                    }
                    kept.window = from...(to + settle)
                    // The same behavior over the same stretch works once.
                    if held.contains(where: { $0.carrier != nil && $0.carriage == kept.carriage && $0.window == kept.window }) { continue }
                    held.append(kept)
                }
                a.frame[key] = held
            }
        }
        for i in groups.indices { hold(&groups[i]) }
        for i in actors.indices { hold(&actors[i]) }
    }
}
