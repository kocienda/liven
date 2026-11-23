import Foundation

/// A named move: a file that says how a thing arrives, leaves or calls attention to itself, in the scene's own acts.
/// A scene uses one by name (`enter = "pop"`), and the move becomes the `fly`, `appear`, `exit` or `accent` its
/// `[acts]` write, with its params, the chosen option of each choice and the use's own times put in for each `$name`
/// and every `=` string worked out. Nothing after the reader sees a move: the schedule and the frames see the acts.
public struct Move {
    public enum Role: String, CaseIterable {
        case enter, leave, accent

        /// The acts a move of this role writes in its `[acts]`: exactly one of them.
        var acts: [String] {
            switch self {
            case .enter: return ["fly", "appear", "draw"]
            case .leave: return ["exit", "draw"]
            case .accent: return ["accent"]
            }
        }
    }

    /// The file's name without `.toml`; a built-in's own.
    public let name: String
    public let role: Role
    /// One line of what it is and what it is for.
    public let summary: String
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
    /// The file it was read from; nil for a built-in.
    public let source: URL?

    /// The names `$` answers from every use, which a param may not take.
    public static let builtIns = ["at", "dur", "end", "ease", "frame_w", "frame_h"]

    /// A move file's text read, as `name`, from `source` (nil for a built-in), with every rule of its format checked.
    public init(name: String, text: String, at source: URL?) throws {
        let t = Table(try TOML.parse(text), path: "move \(name)")
        try t.only(["role", "summary", "dur", "ease", "params", "choices", "acts"])
        let roleName = try t.require("role", try t.string("role"))
        guard let role = Role(rawValue: roleName) else { throw LivenError("\(t.here("role")) is enter, leave or accent, not `\(roleName)`") }
        let summary = try t.require("summary", try t.string("summary"))
        let dur = try t.require("dur", try t.number("dur"))
        guard dur > 0 else { throw LivenError("\(t.here("dur")) is more than 0: its seconds") }
        if t.has("ease") { _ = try Curve.read(t.values["ease"], at: "move \(name).ease") }

        let params = try t.table("params")?.values ?? [:]
        for k in params.keys.sorted() where Move.builtIns.contains(k) || k == "move" {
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
                    for k in keys.keys.sorted() where params[k] != nil || Move.builtIns.contains(k) || k == "move" {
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
        try acts.only(role.acts)
        guard acts.values.count == 1, let act = acts.values.keys.first else {
            throw LivenError("`move \(name).acts` holds one of \(role.acts.joined(separator: ", ")) for a move whose role is \(role.rawValue)")
        }
        if role == .accent { _ = try acts.tables("accent") } else { _ = try acts.require(act, try acts.table(act)) }

        self.name = name
        self.role = role
        self.summary = summary
        self.dur = dur
        self.ease = t.values["ease"]
        self.params = params
        self.choices = choices
        self.act = act
        self.acts = acts.values
        self.source = source
    }

    /// The curve its act moves on with none written: `fly` and `appear` out-cubic, `exit` in-cubic; an accent has none.
    var defaultEase: String { role == .enter ? "out-cubic" : role == .leave ? "in-cubic" : "linear" }

    /// The keys a use may write: `move`, its times and curve, and the move's params.
    var useKeys: [String] { ["move", "at", "dur", "ease"] + params.keys.sorted() }

    /// The curve its act moves on when the use names none, as written: `back`, `out-cubic`.
    public var curveName: String { ease.map { Props.written($0) } ?? defaultEase }

    /// How a use is written in full: `enter = { move = "pop", at = <time>, dur = <seconds>, ease = <curve>, from =
    /// <number> }`, a param with choices listing them.
    public var fullUse: String {
        let params = self.params.keys.sorted().map { name -> String in
            guard let options = choices[name] else { return "\(name) = <number>" }
            let sorted = options.keys.sorted()
            let listed = sorted.count > 1 ? sorted.dropLast().joined(separator: ", ") + " or " + sorted.last! : sorted.joined()
            return "\(name) = <\(listed)>"
        }
        let keys = ["move = \"\(name)\"", "at = <time>", "dur = <seconds>", "ease = <curve>"] + params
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
        values["ease"] = ease ?? defaultEase
        if let frame {
            values["frame_w"] = frame.w
            values["frame_h"] = frame.h
        }
        let open = ["at", "end"] + (frame == nil ? ["frame_w", "frame_h"] : [])
        let order = ["at", "land", "flight", "dur", "from", "to", "by", "scale", "spin", "tilt", "fade", "wave", "count", "decay", "ease"]
        func quoted(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
        func shown(_ any: Any) -> String {
            if let d = any as? [String: Any] {
                let keys = d.keys.sorted { (order.firstIndex(of: $0) ?? order.count, $0) < (order.firstIndex(of: $1) ?? order.count, $1) }
                return "{ " + keys.map { "\($0) = \(shown(d[$0]!))" }.joined(separator: ", ") + " }"
            }
            if let a = any as? [Any] { return "[" + a.map(shown).joined(separator: ", ") + "]" }
            if let s = any as? String {
                if s == "$at" { return "<at>" }
                if s == "$end" { return "<at> + \(Props.written(dur))" }
                guard s.contains("$") else { return quoted(s) }
                if open.contains(where: { s.contains("$" + $0) }) { return quoted(s) }
                guard let value = try? Props.substitute(s, values, missing: { LivenError($0) }) else { return quoted(s) }
                if let text = value as? String {
                    if text.hasPrefix("="), let n = try? MoveExpression.evaluate(text, move: name) { return Props.written(n) }
                    return quoted(text)
                }
                return shown(value)
            }
            if any is Bool { return Props.written(any) }
            if Table.double(any) != nil { return Props.written(any) }
            return Props.written(any)
        }
        guard let body = acts[act] else { return "\(act) = {}" }
        return "\(act) = \(shown(body))"
    }
}

/// Where a named move is used: the key it is under, its entry in an `accent` list, the move's name and where the
/// scene file writes the use. Every act a move becomes carries it.
public struct MoveUse: Equatable {
    /// `enter`, `leave` or `accent`.
    public let key: String
    /// Its place in the file's `accent` list; nil for a use written alone.
    public let index: Int?
    /// The move's name.
    public let name: String
    /// `shape[3].enter`, `shape[3].accent[1]`; nil for a use a prop file writes.
    public let address: SceneFile.Address?

    public init(key: String, index: Int?, name: String, address: SceneFile.Address?) {
        self.key = key
        self.index = index
        self.name = name
        self.address = address
    }
}

/// The arithmetic a move's `=` string is worked out by: numbers, `+ - * /`, unary minus, parentheses and spaces.
enum MoveExpression {
    /// `text` (with its `=`) worked out to a number; anything it cannot read is refused with the string and the move.
    static func evaluate(_ text: String, move: String) throws -> Double {
        var chars = Array(text.drop { $0 == " " }.dropFirst())
        chars.removeAll { $0 == " " || $0 == "\t" }
        var i = 0
        func refuse() -> LivenError {
            LivenError("the move `\(move)` writes `\(text)`, which is not arithmetic: numbers, + - * /, and parentheses")
        }
        func number() throws -> Double {
            if i < chars.count, chars[i] == "-" { i += 1; return -(try number()) }
            if i < chars.count, chars[i] == "+" { i += 1; return try number() }
            if i < chars.count, chars[i] == "(" {
                i += 1
                let v = try sum()
                guard i < chars.count, chars[i] == ")" else { throw refuse() }
                i += 1
                return v
            }
            let start = i
            while i < chars.count, chars[i].isASCII, chars[i].isNumber || chars[i] == "." { i += 1 }
            // An exponent, as a param's value is written in text (`1e-05`).
            if i > start, i < chars.count, chars[i] == "e" || chars[i] == "E" {
                var j = i + 1
                if j < chars.count, chars[j] == "-" || chars[j] == "+" { j += 1 }
                if j < chars.count, chars[j].isNumber {
                    i = j
                    while i < chars.count, chars[i].isASCII, chars[i].isNumber { i += 1 }
                }
            }
            guard i > start, let v = Double(String(chars[start..<i])) else { throw refuse() }
            return v
        }
        func product() throws -> Double {
            var v = try number()
            while i < chars.count, chars[i] == "*" || chars[i] == "/" {
                let op = chars[i]
                i += 1
                let r = try number()
                v = op == "*" ? v * r : v / r
            }
            return v
        }
        func sum() throws -> Double {
            var v = try product()
            while i < chars.count, chars[i] == "+" || chars[i] == "-" {
                let op = chars[i]
                i += 1
                let r = try product()
                v = op == "+" ? v + r : v - r
            }
            return v
        }
        let v = try sum()
        guard i == chars.count, v.isFinite else { throw refuse() }
        return v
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

    /// The seventeen moves Liven carries, from `BuiltInMoves`.
    public static let builtIn: [Move] = BuiltInMoves.texts.map { try! Move(name: $0.name, text: $0.text, at: nil) }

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
    ]

    /// A move by name, from the first folder with a file of that name, else the built-ins; nil where none has it.
    /// A folder file that does not read is refused with its path and its error.
    public func move(named name: String) throws -> Move? {
        for folder in folders {
            let file = folder.appendingPathComponent("\(name).toml")
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            return try parsed(file, name: name).get()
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

    /// Every move a scene may name, each once: the built-ins in their order, each replaced by a folder's move of
    /// the same name, then the folders' other moves by name, an earlier folder's winning.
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
        var out = MotionCatalog.builtIn.map { m in found[m.name].map { entry(m.name, $0) } ?? Entry(name: m.name, source: nil, move: m, error: nil) }
        let builtIns = Set(MotionCatalog.builtIn.map(\.name))
        out += order.filter { !builtIns.contains($0) }.map { entry($0, found[$0]!) }
        return out
    }

    /// `liven curves`' lines: each curve with one line of its character, then the two custom forms and where `ease`
    /// goes. The API connection sends the very same text.
    public static func text(curves: [(name: String, summary: String)] = MotionCatalog.curves) -> [String] {
        curves.map { "\($0.name.padding(toLength: 14, withPad: " ", startingAt: 0)) \($0.summary)" } + [
            "custom: ease = [x1, y1, x2, y2] (a cubic bezier) or ease = { spring = { bounce = 0.3 } }",
            "ease goes on fly, appear, move, draw, tuck and exit; with none each moves as it always has: fly and appear out-cubic, move, draw and tuck in-out-cubic, exit in-cubic",
        ]
    }

    /// `liven moves`' lines: the moves under `enter`, `leave` and `accent`, each with its time, its character and
    /// its params, a folder's with the folder; a file that does not read is one line with its error.
    public static func text(moves: [Entry]) -> [String] {
        var lines: [String] = []
        for role in Move.Role.allCases {
            lines.append(role.rawValue)
            for entry in moves {
                guard let move = entry.move, move.role == role else { continue }
                var first = "  \(move.name.padding(toLength: 12, withPad: " ", startingAt: 0)) \(Props.written(move.dur)) s  \(move.summary)"
                if let source = entry.source { first += "  (\(source.deletingLastPathComponent().path))" }
                lines.append(first)
                guard !move.params.isEmpty else { continue }
                let params = move.params.keys.sorted().map { name -> String in
                    let value = Props.written(move.params[name]!)
                    guard let options = move.choices[name] else { return "\(name) (\(value))" }
                    return "\(name) (\(value): \(options.keys.sorted().joined(separator: ", ")))"
                }
                lines.append("               params: " + params.joined(separator: ", "))
            }
        }
        for entry in moves where entry.move == nil {
            lines.append("  \(entry.name.padding(toLength: 12, withPad: " ", startingAt: 0)) does not read: \(entry.error ?? "")")
        }
        lines.append("use: enter = \"pop\", or enter = { move = \"pop\", at = 1.2, dur = 0.5, ease = \"spring\", from = 0.6 }; leave and accent alike")
        return lines
    }

    /// The moves of a role a scene may name, for an error that lists them.
    func names(of role: Move.Role) -> [String] { moves.compactMap { $0.move?.role == role ? $0.name : nil } }

    /// A use of a named move (`"pop"`, or a table with `move`) under `key` worked out into the act it becomes: the
    /// act's key, and a table holding that act, its path `<path> (<name>)` so that an error inside it says both
    /// where the use is and which move it is. `time` reads the use's `at` through the scene's beats; a `leave`
    /// with no `at` is at `snap`, and refused where there is none.
    func expand(_ use: Any, key: String, index: Int?, at path: String, address: SceneFile.Address?, frame: (w: Double, h: Double), snap: Double?,
                time: (Table, String) throws -> Double?) throws -> (act: String, table: Table, named: MoveUse) {
        let u: Table
        let name: String
        if let s = use as? String {
            u = Table([:], path: path)
            name = s
        } else if let d = use as? [String: Any], let s = d["move"] as? String {
            u = Table(d, path: path)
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
        if u.has("ease") { _ = try Curve.read(u.values["ease"], at: "\(path).ease") }
        let ease = u.values["ease"] ?? move.ease ?? move.defaultEase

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
                value = try Props.substitute(s, params) { missing in
                    LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the move `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                }
            }
            if let text = value as? String, text.hasPrefix("=") { return try MoveExpression.evaluate(text, move: name) }
            return value
        }
        guard let acts = try filled(move.acts, at: here) as? [String: Any] else { throw LivenError("`\(here)` has no acts") }
        return (move.act, Table(acts, path: here), MoveUse(key: key, index: index, name: name, address: address))
    }
}
