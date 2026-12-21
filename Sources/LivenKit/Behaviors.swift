import Foundation

/// A named behavior: a file that says how a thing moves in every frame, by formulas and physics, which a scene puts
/// on a thing with `behave` and a few params. A use becomes the `frame` formulas, `physics` and `echo` the file
/// writes, its params put in for each `$name`; nothing after the reader sees a behavior, only the chains, the merged
/// physics and the echo it wrote, as a move becomes the act it writes.
public struct Behavior {
    /// What a param holds, which says how a use's value is checked and how it is written into a formula.
    public enum Kind: String, CaseIterable {
        /// A number, written into a formula as itself.
        case number
        /// Two numbers, written `[x, y]`.
        case point
        /// Seconds, or a beat's name with an optional offset: written into a formula as the seconds it is.
        case time
        /// A thing's name: written into a formula quoted, `'ball'`, so a reader reads it.
        case thing
        /// A point or a thing's name: written into a formula as `[x, y]` or `at('ball')`.
        case place
        /// One of the options `[choices.<param>]` names.
        case choice
    }

    /// One param: its kind and its default; nil where every use must give it. A number param with a `material`
    /// stands for that number of the thing's material (`bounce`, `friction` or `weight`): a use that does not give it
    /// leaves the thing's material's number in its physics, and the default only for a thing with no material.
    public struct Param {
        public let kind: Kind
        public let `default`: Any?
        public var material: String? = nil
    }

    /// The file's name without `.toml`; a built-in's own.
    public let name: String
    /// One line of what it does.
    public let summary: String
    public let params: [String: Param]
    /// For a choice param, each option's keys, which become params where it is chosen.
    public let choices: [String: [String: [String: Any]]]
    /// Its `frame` formulas by key, `$name` not yet filled.
    public let frame: [String: String]
    public let physics: [String: Any]?
    public let echo: [String: Any]?
    /// Its own `let` and `fn` lines, `$name` not yet filled.
    public let bingo: String?
    /// The heading `liven behaviors` lists it under, `carriage`, `life` or `relation`; nil for "Other".
    public let family: String?
    /// Its `during` window, two times, each a `time` param's `$name` or a number: where a use writes the params it
    /// names, each `frame` link of the use is worked out at its time held to the window.
    public let during: [Any]?
    /// Whether it moves a sprite's parts: used on a sprite, it is put on each part of the sprite's cast member.
    public let parts: Bool
    /// The file it was read from; nil for a built-in.
    public let source: URL?

    static let keys = ["summary", "params", "choices", "frame", "physics", "echo", "bingo", "family", "during", "parts"]
    /// The families a behavior is listed under, in the listing's order.
    public static let families = ["carriage", "life", "relation"]
    /// Where a `material` param's value lands in the physics, by the material's number it stands for.
    static let materialPlaces: [String: [String]] = ["bounce": ["collide", "bounce"], "friction": ["collide", "friction"], "weight": ["mass"]]
    /// The word a `time` param may default to: never, which `during` alone reads, as no end.
    static let never = "never"

    /// A behavior file's text read, as `name`, from `source` (nil for a built-in), with every rule of its format
    /// checked: its keys, a summary, something to put on a thing, each param's kind, every `$name` a param or a
    /// choice's key, and every formula and its `bingo` block read with each param stood in by a value of its kind.
    public init(name: String, text: String, at source: URL?) throws {
        let t = Table(try TOML.parse(text), path: "behavior \(name)")
        try t.only(Behavior.keys)
        let summary = try t.require("summary", try t.string("summary"))
        guard t.has("frame") || t.has("physics") || t.has("echo") else {
            throw LivenError("`behavior \(name)` writes none of `frame`, `physics` and `echo`: a behavior puts at least one of them on a thing")
        }
        let family = try t.string("family")
        if let family, !Behavior.families.contains(family) {
            throw LivenError("\(t.here("family")) is one of \(Behavior.families.joined(separator: ", ")), not `\(family)`")
        }
        let parts = try t.bool("parts", or: false)
        if parts, let k = ["physics", "echo"].first(where: { t.has($0) }) {
            throw LivenError("\(t.here("parts")) beside `\(k)`: a sprite's parts are moved by `frame` formulas alone")
        }

        let choiceTable = try t.table("choices")
        var params: [String: Param] = [:]
        for (k, v) in try t.table("params")?.values ?? [:] {
            let here = "`behavior \(name).params.\(k)`"
            if k == "use" { throw LivenError("\(here): `use` names the behavior in every use, so a param cannot take it") }
            if let d = v as? [String: Any] {
                let p = Table(d, path: "behavior \(name).params.\(k)")
                try p.only(["kind", "default", "material"])
                let kindName = try p.require("kind", try p.string("kind"))
                guard let kind = Kind(rawValue: kindName), kind != .choice else {
                    throw LivenError("\(p.here("kind")) is one of number, point, time, thing and place, not `\(kindName)`")
                }
                if let given = d["default"], !(kind == .time && given as? String == Behavior.never) {
                    _ = try Behavior.checked(given, kind: kind, at: "\(here).default")
                }
                let material = try p.string("material")
                if let material {
                    guard Behavior.materialPlaces[material] != nil else {
                        throw LivenError("\(p.here("material")) is one of bounce, friction and weight, not `\(material)`")
                    }
                    guard kind == .number else { throw LivenError("\(p.here("material")) is on a number param, and this one is a \(kind.rawValue)") }
                    guard d["default"] != nil else { throw LivenError("\(p.here("material")) needs a `default`, which a thing with no material takes") }
                }
                params[k] = Param(kind: kind, default: d["default"], material: material)
            } else if let s = v as? String {
                guard choiceTable?.values[k] != nil else {
                    throw LivenError("\(here) is `\(s)`: a param's default is a number or a point, or a table with its `kind`, or one of the options `[choices.\(k)]` names")
                }
                params[k] = Param(kind: .choice, default: s)
            } else if Table.double(v) != nil {
                params[k] = Param(kind: .number, default: v)
            } else if let a = v as? [Any], a.count == 2, a.allSatisfy({ Table.double($0) != nil }) {
                params[k] = Param(kind: .point, default: v)
            } else {
                throw LivenError("\(here) is \(BingoValues.shown(v)): a param's default is a number or a point, or a table with its `kind`")
            }
        }
        var choices: [String: [String: [String: Any]]] = [:]
        if let c = choiceTable {
            for param in c.values.keys.sorted() {
                guard let p = params[param], p.kind == .choice else {
                    throw LivenError("`\(c.path).\(param)` is not a choice param of the behavior (its `[params]` name it with one of its options)")
                }
                let options = try c.require(param, try c.table(param))
                var each: [String: [String: Any]] = [:]
                for option in options.values.keys {
                    let keys = try options.require(option, try options.table(option)).values
                    for k in keys.keys.sorted() where params[k] != nil || k == "use" {
                        throw LivenError("`\(options.path).\(option).\(k)` is already a param's name")
                    }
                    each[option] = keys
                }
                choices[param] = each
                guard let s = p.default as? String, each[s] != nil else {
                    throw LivenError("`behavior \(name).params.\(param)` is not one of its options (\(each.keys.sorted().joined(separator: ", ")))")
                }
            }
        }

        var frame: [String: String] = [:]
        if let f = try t.table("frame") {
            try f.only(Scene.frameKeys)
            for (k, v) in f.values {
                guard let s = v as? String, BingoValues.isExpression(s) else {
                    throw LivenError("\(f.here(k)) is \(BingoValues.shown(v)): a value under `frame` is a formula, written `= …`, worked out in each frame")
                }
                frame[k] = s
            }
        }
        let physics = try t.table("physics")
        try physics?.only(Physics.keys)
        let echo = try t.table("echo")
        let bingo = try t.string("bingo")

        var during: [Any]?
        if let w = t.values["during"] {
            guard let a = w as? [Any], a.count == 2 else {
                throw LivenError("\(t.here("during")) is two times, as `[\"$from\", \"$until\"]`, not \(BingoValues.shown(w))")
            }
            for (i, v) in a.enumerated() {
                if Table.double(v) != nil { continue }
                guard let s = v as? String, s.hasPrefix("$"), let p = params[String(s.dropFirst())], p.kind == .time else {
                    throw LivenError("`behavior \(name).during[\(i)]` is \(BingoValues.shown(v)): a time is a number or a `time` param's `$name`")
                }
            }
            guard !frame.isEmpty else {
                throw LivenError("\(t.here("during")): a window holds the time of `frame` formulas, and the behavior writes none")
            }
            during = a
        }

        self.name = name
        self.summary = summary
        self.params = params
        self.choices = choices
        self.frame = frame
        self.physics = physics?.values
        self.echo = echo?.values
        self.bingo = bingo
        self.family = family
        self.during = during
        self.parts = parts
        self.source = source

        // A `material` param stands for its material's number: it is written whole at that number's place in the
        // physics and nowhere else.
        for (k, p) in params {
            guard let material = p.material, let place = Behavior.materialPlaces[material] else { continue }
            func refuse() -> LivenError {
                LivenError("`behavior \(name).params.\(k)` stands for its material's `\(material)`: write it whole as `physics.\(place.joined(separator: "."))` and nowhere else")
            }
            var holder: Any = self.physics ?? [:]
            for step in place { holder = (holder as? [String: Any])?[step] ?? "" }
            guard holder as? String == "$\(k)" else { throw refuse() }
            var rest = self.physics ?? [:]
            if place.count == 2, var inner = rest[place[0]] as? [String: Any] { inner[place[1]] = nil; rest[place[0]] = inner } else { rest[place[0]] = nil }
            let elsewhere: [Any] = [rest, frame, bingo ?? "", self.echo ?? [:]]
            if elsewhere.contains(where: { CastMembers.MadeKey.runs(in: $0).contains(k) }) { throw refuse() }
        }

        // Every `$name` names a param or a choice's key, and every formula reads with each param stood in.
        var stand: [String: String] = [:]
        for (k, p) in params {
            switch p.kind {
            case .number, .time: stand[k] = "0"
            case .point, .place: stand[k] = "[0, 0]"
            case .thing: stand[k] = "'x'"
            case .choice: stand[k] = "0"
            }
        }
        for options in choices.values {
            for keys in options.values { for (k, v) in keys { stand[k] = Behavior.formulaText(v) } }
        }
        let have = names.joined(separator: ", ")
        func fill(_ s: String, at place: String) throws -> String {
            guard s.contains("$") else { return s }
            return CastMembers.written(try CastMembers.substitute(s, stand) { missing in
                LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the behavior `\(name)` (it has: \(have.isEmpty ? "none" : have))")
            })
        }
        func scan(_ any: Any, at place: String) throws {
            if let d = any as? [String: Any] { for (k, v) in d { try scan(v, at: "\(place).\(k)") } }
            if let a = any as? [Any] { for (i, v) in a.enumerated() { try scan(v, at: "\(place)[\(i)]") } }
            guard let s = any as? String else { return }
            let filled = try fill(s, at: place)
            if BingoValues.isExpression(filled) {
                do { _ = try Bingo.expression(filled) } catch let f as Bingo.Failure { throw LivenError("`\(place)` is `\(s)`: \(f)") }
            }
        }
        let program = try Bingo.Program(parsing: try bingo.map { try fill($0, at: "behavior \(name).bingo") }, source: "behavior \(name)")
        for (k, s) in frame {
            let place = "behavior \(name).frame.\(k)"
            let filled = try fill(s, at: place)
            do { _ = try Bingo.Kept(text: filled, scope: Bingo.Scope(program: program), path: place) } catch let f as Bingo.Failure {
                throw LivenError("`\(place)` is `\(s)`: \(f)")
            }
        }
        if let physics = self.physics { try scan(physics, at: "behavior \(name).physics") }
        if let echo = self.echo { try scan(echo, at: "behavior \(name).echo") }
    }

    /// Every name a use may set: the params and the keys a choice's options give, sorted.
    var names: [String] { params.keys.sorted() }

    /// The keys a use may write: `use` and the params.
    var useKeys: [String] { ["use"] + names }

    /// A `thing` or `place` param's name, refused where it holds a quote mark: the behavior's formulas read it as a
    /// quoted name, `'…'`, which such a name would break.
    static func quotable(_ value: Any, at here: String) throws {
        guard let s = value as? String, s.contains("'") else { return }
        throw LivenError("\(here) is `\(s)`: a thing's name a behavior reads is quoted, `'\(s)'`, so it cannot hold a `'`: rename the thing")
    }

    /// `value` checked as a param of `kind`: the value as a scene writes it, a number as a `Double`, a point as two
    /// `Double`s, a name or a time as its text. `here` names it in a refusal.
    static func checked(_ value: Any, kind: Kind, at here: String) throws -> Any {
        func point() -> [Double]? {
            guard let a = value as? [Any], a.count == 2 else { return nil }
            let n = a.compactMap { Table.double($0) }
            return n.count == 2 ? n : nil
        }
        switch kind {
        case .number:
            guard let d = Table.double(value) else { throw LivenError("\(here) is a number, not \(BingoValues.shown(value))") }
            return d
        case .point:
            guard let p = point() else { throw LivenError("\(here) is a point, two numbers, not \(BingoValues.shown(value))") }
            return p
        case .time:
            if let d = Table.double(value) { return d }
            guard let s = value as? String, !s.isEmpty else { throw LivenError("\(here) is a time: seconds, or a beat's name, not \(BingoValues.shown(value))") }
            return s
        case .thing:
            guard let s = value as? String, !s.isEmpty else { throw LivenError("\(here) is a thing's name, not \(BingoValues.shown(value))") }
            return s
        case .place:
            if let p = point() { return p }
            guard let s = value as? String, !s.isEmpty else { throw LivenError("\(here) is a point or a thing's name, not \(BingoValues.shown(value))") }
            return s
        case .choice:
            guard let s = value as? String else { throw LivenError("\(here) names one of its options, not \(BingoValues.shown(value))") }
            return s
        }
    }

    /// A value as Bingo text inside a formula: a number written out, a point `[x, y]`, anything else as written.
    static func formulaText(_ value: Any) -> String {
        if let a = value as? [Any], a.count == 2, let x = Table.double(a[0]), let y = Table.double(a[1]) {
            return "[\(CastMembers.written(x)), \(CastMembers.written(y))]"
        }
        if let d = Table.double(value) { return CastMembers.written(d) }
        return CastMembers.written(value)
    }

    /// How a param is listed: `radius (120)`, `around (place, required)`, `from (time, 0)`, `pen (hand: hand, line)`.
    public func listed(_ param: String) -> String {
        let p = params[param]!
        if p.kind == .choice {
            let options = choices[param]?.keys.sorted() ?? []
            return "\(param) (\(CastMembers.written(p.default ?? "")): \(options.joined(separator: ", ")))"
        }
        guard let d = p.default else { return "\(param) (\(p.kind.rawValue), required)" }
        let shown = Behavior.formulaText(d)
        if p.material != nil { return "\(param) (its material's, else \(shown))" }
        switch p.kind {
        case .number, .point: return "\(param) (\(shown))"
        default: return "\(param) (\(p.kind.rawValue), \(shown))"
        }
    }
}

/// The behaviors a scene may name: those beside the scene, then a library's, then the built-ins, an earlier folder's
/// winning over a later one's and over a built-in of the same name. A folder's file is read the first time it is
/// asked for, so one that does not read fails only the scenes that use it.
public final class BehaviorCatalog {
    /// The folders looked in, in order: the first that has a behavior by a name gives it.
    public let folders: [URL]
    private var read: [URL: Result<Behavior, LivenError>] = [:]
    private let lock = NSLock()

    public init(folders: [URL]) {
        self.folders = folders
    }

    /// The behaviors Liven carries, from `BuiltInBehaviors`.
    public static let builtIn: [Behavior] = BuiltInBehaviors.texts.map { try! Behavior(name: $0.name, text: $0.text, at: nil) }

    /// A behavior by name, from the first folder with a file of that name, else the built-ins; nil where none has
    /// it. A folder file that does not read is refused with its path and its error.
    public func behavior(named name: String) throws -> Behavior? {
        for folder in folders {
            let file = folder.appendingPathComponent("\(name).toml")
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            return try parsed(file, name: name).get()
        }
        return BehaviorCatalog.builtIn.first { $0.name == name }
    }

    private func parsed(_ file: URL, name: String) -> Result<Behavior, LivenError> {
        lock.lock()
        defer { lock.unlock() }
        if let r = read[file] { return r }
        let r: Result<Behavior, LivenError>
        do {
            r = .success(try Behavior(name: name, text: String(contentsOf: file, encoding: .utf8), at: file))
        } catch {
            r = .failure(LivenError("\(file.path): \(error)"))
        }
        read[file] = r
        return r
    }

    /// One behavior as the catalog lists it: its name and where it is from, and the behavior, or why its file does
    /// not read.
    public struct Entry {
        public let name: String
        public let source: URL?
        public let behavior: Behavior?
        public let error: String?
    }

    /// Every behavior a scene may name, each once: the built-ins in their order, each replaced by a folder's of the
    /// same name, then the folders' others by name, an earlier folder's winning.
    public var entries: [Entry] {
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
            case .success(let b): return Entry(name: name, source: file, behavior: b, error: nil)
            case .failure(let e): return Entry(name: name, source: file, behavior: nil, error: e.description)
            }
        }
        var out = BehaviorCatalog.builtIn.map { b in found[b.name].map { entry(b.name, $0) } ?? Entry(name: b.name, source: nil, behavior: b, error: nil) }
        let builtIns = Set(BehaviorCatalog.builtIn.map(\.name))
        out += order.filter { !builtIns.contains($0) }.map { entry($0, found[$0]!) }
        return out
    }

    /// The names a scene may use, for a refusal that lists them.
    var names: [String] { entries.compactMap { $0.behavior == nil ? nil : $0.name } }

    /// The headings `liven behaviors` lists behaviors under, by their `family`, in order; a file with none is listed
    /// under "Other" last.
    public static let families: [(family: String?, heading: String)] = [
        ("carriage", "Carriage: how a thing answers its own motion"),
        ("life", "Life: what a thing does standing"),
        ("relation", "Relation and force"),
        (nil, "Other"),
    ]

    /// `liven behaviors`' lines: under a heading for each family that has one, each behavior with its summary and its
    /// params, a folder's with the folder; a file that does not read is one line with its error; then how a use is
    /// written.
    public static func text(behaviors: [Entry]) -> [String] {
        var lines: [String] = []
        let known = Set(families.compactMap(\.family))
        for (family, heading) in families {
            let under = behaviors.filter { entry in
                guard let b = entry.behavior else { return false }
                if let family { return b.family == family }
                return b.family.map { !known.contains($0) } ?? true
            }
            guard !under.isEmpty else { continue }
            lines.append(heading)
            for entry in under {
                let b = entry.behavior!
                var first = "\(b.name.padding(toLength: 13, withPad: " ", startingAt: 0)) \(b.summary)"
                if let source = entry.source { first += "  (\(source.deletingLastPathComponent().path))" }
                lines.append(first)
                if !b.params.isEmpty {
                    lines.append(String(repeating: " ", count: 14) + "params: " + b.names.map(b.listed).joined(separator: ", "))
                }
            }
        }
        for entry in behaviors where entry.behavior == nil {
            lines.append("\(entry.name.padding(toLength: 13, withPad: " ", startingAt: 0)) does not read: \(entry.error ?? "")")
        }
        lines.append("use: behave = \"jitter\", or behave = { use = \"orbit\", around = \"sun\", radius = 80 }, or a list of them, applied in order")
        return lines
    }

    /// What one use puts on a thing: its `frame` formulas, kept, its `physics` and `echo`, worked out, and the file it
    /// came from; its `during` window, where the use wrote a param the window names; the places in its physics a
    /// `material` param's default filled, which the thing's material's number replaces (`collide.bounce`,
    /// `collide.friction`, `mass`); and whether it moves a sprite's parts.
    struct Expanded {
        var frame: [String: Bingo.Kept] = [:]
        var physics: [String: Any]?
        var echo: [String: Any]?
        var source: URL?
        var window: ClosedRange<Double>?
        var fallbacks: Set<String> = []
        var parts = false
    }

    /// One use of a behavior (a name, or a table with `use`) at `path`, worked out for the thing whose scope is
    /// `scope`: the use's values worked out there and checked against the params' kinds, put in for each `$name`
    /// (Bingo text inside a formula, the value itself elsewhere), and the behavior's formulas kept in a scope of
    /// their own: its `bingo` block over the shared names, the thing's `i` and `n`, and the frame. `renames` are the
    /// names the thing's copy renames, which its formulas' reads follow. A group takes no `frame.size`.
    func expand(_ use: Any, at path: String, thing scope: Bingo.Scope, shared: Bingo.Program, beats: [String: Double], env: Env,
                group: Bool, renames: [String: String]) throws -> Expanded {
        let written: [String: Any]
        let name: String
        if let s = use as? String {
            written = [:]
            name = s
        } else if let d = use as? [String: Any], let s = d["use"] as? String {
            written = d
            name = s
        } else {
            throw LivenError("`\(path)` is a behavior's name, or a table with `use`")
        }
        guard let behavior = try behavior(named: name) else {
            let there = names
            throw LivenError("`\(path)`: no behavior `\(name)` (there are: \(there.isEmpty ? "none" : there.joined(separator: ", ")))")
        }
        let here = "`\(path)` (\(name))"
        let have = behavior.names.joined(separator: ", ")
        for k in written.keys.sorted() where !behavior.useKeys.contains(k) {
            throw LivenError("\(here): `\(k)` is not a param of the behavior (it has: \(have.isEmpty ? "none" : have))")
        }
        var given = written
        given["use"] = nil
        let worked = try BingoValues.evaluate(given, at: path, in: scope).value as? [String: Any] ?? [:]

        // Each param's value: typed, for a value outside a formula, and as Bingo text, for one inside.
        var plain: [String: Any] = [:], text: [String: String] = [:]
        // The time params that are `never`, which only `during` reads.
        var never: Set<String> = []
        for (k, p) in behavior.params {
            guard let raw = worked[k] ?? p.default else { throw LivenError("\(here) needs `\(k)`") }
            if p.kind == .time, raw as? String == Behavior.never {
                plain[k] = Double.infinity
                never.insert(k)
                continue
            }
            let v = try Behavior.checked(raw, kind: p.kind, at: "\(here): `\(k)`")
            switch p.kind {
            case .number, .point:
                plain[k] = v
                text[k] = Behavior.formulaText(v)
            case .time:
                // Outside a formula a time stays as written, for `physics.from` and `until`, which read beats themselves.
                plain[k] = raw
                if let s = v as? String {
                    text[k] = CastMembers.written(try Scene.seconds(s, beats: beats, env: env, at: "\(here): `\(k)`"))
                } else {
                    text[k] = Behavior.formulaText(v)
                }
            case .thing:
                try Behavior.quotable(v, at: "\(here): `\(k)`")
                plain[k] = v
                text[k] = "'\(v as! String)'"
            case .place:
                try Behavior.quotable(v, at: "\(here): `\(k)`")
                plain[k] = v
                if let s = v as? String { text[k] = "at('\(s)')" } else { text[k] = Behavior.formulaText(v) }
            case .choice:
                let s = v as! String
                guard let keys = behavior.choices[k]?[s] else {
                    throw LivenError("\(here): `\(k)` is one of \((behavior.choices[k]?.keys.sorted() ?? []).joined(separator: ", ")), not `\(s)`")
                }
                plain[k] = s
                text[k] = s
                for (ck, cv) in keys {
                    plain[ck] = cv
                    text[ck] = Behavior.formulaText(cv)
                }
            }
        }
        func filled(_ s: String, formula: Bool) throws -> Any {
            guard s.contains("$") else { return s }
            if formula, let k = CastMembers.MadeKey.runs(in: s).intersection(never).sorted().first {
                throw LivenError("\(here): `$\(k)` is `never`, a time only `during` reads, not a formula")
            }
            let missing: (String) -> Error = { LivenError("\(here) asks for `$\($0)`, which is not a param of the behavior") }
            // Each param once, for the one filler: typed and as text outside a formula, as Bingo text inside one.
            let values = plain.reduce(into: [String: Filler.Value]()) { out, p in
                out[p.key] = Filler.Value(plain: p.value, text: CastMembers.written(p.value), formula: text[p.key] ?? CastMembers.written(p.value))
            }
            let out = try Filler.fill(s, values, formula: formula, missing: missing, bare: { k, _ in missing(k) })
            return formula ? CastMembers.written(out) : out
        }
        func filledTree(_ any: Any) throws -> Any {
            if let d = any as? [String: Any] { return try d.mapValues(filledTree) }
            if let a = any as? [Any] { return try a.map(filledTree) }
            guard let s = any as? String else { return any }
            return try filled(s, formula: BingoValues.isExpression(s))
        }

        // The behavior's own scope: its block over the shared names, the thing's copy and the frame.
        let block = try behavior.bingo.map { try filled($0, formula: true) as! String }
        let own: Bingo.Program
        do {
            own = try Bingo.Program(parsing: block, source: "behavior \(name)").over(shared)
        } catch let e as LivenError {
            throw LivenError("\(here): \(e.description)")
        }
        var inner = Bingo.Scope(program: own, each: scope.each, beats: [:], frame: scope.frame, missing: scope.missing, style: scope.style)
        inner.shots = scope.shots
        // Its `let`s that cannot change are kept, and the scope carries the token its formulas' flat routines are
        // made from (`Bingo.Compiled.link`), as a use's own scope does.
        inner = inner.keepingLets()

        var out = Expanded(source: behavior.source)
        out.parts = behavior.parts
        for (k, p) in behavior.params where p.material != nil && worked[k] == nil {
            out.fallbacks.insert(Behavior.materialPlaces[p.material!]!.joined(separator: "."))
        }
        // The window, where the use wrote a param it names: at the defaults a link is worked out as with none.
        if let during = behavior.during, during.contains(where: { ($0 as? String).map { worked[String($0.dropFirst())] != nil } ?? false }) {
            let ends = try during.map { v -> Double in
                if let d = Table.double(v) { return d }
                let k = String((v as! String).dropFirst())
                if let d = Table.double(plain[k]) { return d }
                return try Scene.seconds(plain[k] as! String, beats: beats, env: env, at: "\(here): `\(k)`")
            }
            guard ends[0] <= ends[1] else {
                throw LivenError("\(here): its window runs from \(CastMembers.written(ends[0])) s to \(CastMembers.written(ends[1])) s, which ends before it starts")
            }
            out.window = ends[0]...ends[1]
        }
        if group, behavior.frame["size"] != nil {
            throw LivenError("\(here): a group is sized by `scale`, so its behaviors take no `frame.size`")
        }
        for (k, s) in behavior.frame {
            let f = try filled(s, formula: true) as! String
            let place = "\(path) (\(name)).frame.\(k)"
            do {
                out.frame[k] = try Bingo.Kept(text: f, scope: inner, path: place, renames: renames)
            } catch let failure as Bingo.Failure {
                throw LivenError("`\(place)` is `\(f)`: \(failure)")
            }
        }
        if let physics = behavior.physics {
            var p = try filledTree(physics) as! [String: Any]
            let step = p["step"]
            p["step"] = nil
            var worked = try BingoValues.evaluate(p, at: "\(path) (\(name)).physics", in: inner).value as! [String: Any]
            if let step { worked["step"] = step }
            var holder: [String: Any] = ["physics": worked]
            try BingoValues.keepStep(&holder, at: "\(path) (\(name))", in: inner, renames: renames)
            out.physics = holder["physics"] as? [String: Any]
        }
        if let echo = behavior.echo {
            out.echo = try BingoValues.evaluate(try filledTree(echo), at: "\(path) (\(name)).echo", in: inner).value as? [String: Any]
        }
        return out
    }
}
