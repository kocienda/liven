import Foundation

/// A prop file read for what a library needs to know of it without drawing it: that it is one, the params it
/// declares, the pictures it names, which are copied with it, and its note.
public struct PropFile {
    /// The prop's name: the file's, without `.toml`.
    public let name: String
    /// The params it declares, by name.
    public let params: [String]
    /// The files its `picture` shapes name, as written: relative to the prop's folder, or absolute. A path that
    /// uses a param is given with the param's default.
    public let pictures: [String]
    /// The prop's note, its top-level `about`: one line saying what it is. Nil where it has none.
    public let about: String?
    /// The keys a prop file holds at its top level.
    static let keys = ["about", "bingo", "params", "shape", "template"]

    /// Reads `url` as a prop, and throws where it is none: a file that does not parse, a name with a dot or a
    /// slash, or a key a prop file does not hold.
    public init(contentsOf url: URL) throws {
        let name = url.deletingPathExtension().lastPathComponent
        guard url.pathExtension == "toml", !name.isEmpty, !name.contains(".") else {
            throw LivenError("\(url.lastPathComponent) is not a prop: a prop is `<name>.toml`, its name with no dot")
        }
        let text: String
        do { text = try String(contentsOf: url, encoding: .utf8) } catch { throw LivenError("prop `\(name)` (\(url.path)): \(error)") }
        try self.init(name: name, text: text, at: url.path)
    }

    /// Reads `text` as the prop named `name`, before any file holds it, and throws where it is none.
    public init(name: String, text: String) throws {
        try self.init(name: name, text: text, at: "\(name).toml")
    }

    init(name: String, text: String, at path: String) throws {
        let values: [String: Any]
        do { values = try TOML.parse(text) } catch { throw LivenError("prop `\(name)` (\(path)): \(error)") }
        try PropFile.check(values, name: name)
        let file = Table(values, path: "prop \(name):")
        let params = try file.table("params")?.values ?? [:]
        let templates = try file.table("template")
        var pictures: [String] = []
        for raw in try file.tables("shape") {
            var shape = raw.values
            if let like = try raw.string("like"), let base = try templates?.table(like) { shape = deepMerge(base.values, shape) }
            guard shape["kind"] as? String == "picture", let written = shape["path"] as? String else { continue }
            let path = (try? Props.substitute(written, params) { LivenError("no param `\($0)`") }) as? String ?? written
            if !pictures.contains(path) { pictures.append(path) }
        }
        self.name = name
        self.params = params.keys.sorted()
        self.pictures = pictures
        self.about = values["about"] as? String
    }

    /// Refuses a prop file's top-level key that is none of `keys`, and an `about` that is not a string.
    static func check(_ values: [String: Any], name: String) throws {
        for k in values.keys.sorted() where !keys.contains(k) {
            throw LivenError("prop `\(name)`: `\(k)` is not a key here (known: \(keys.joined(separator: ", ")))")
        }
        if let about = values["about"], !(about is String) {
            throw LivenError("prop `\(name)`: `about` is one line of text, in quotes")
        }
    }
}

/// A prop is a saved group: a file `<name>.toml` holding `[params]` (names and their defaults), optional
/// `[template.*]` tables, and `[[shape]]` entries written in the prop's own space. A scene uses one with a
/// `[[shape]]` entry that says `prop = "<name>"`; before the scene is read, that entry is replaced, where it
/// stands, by a group and the prop's shapes as the group's children. So a prop keeps its place in the draw order,
/// and everything a group can do (`at`, `fly`, `on`, `blink`, …) the use can say.
///
/// `with = { name = value }` on the use overrides params. In the prop's templates and shapes a string that is
/// exactly `$name` becomes that param's value, with its type; `$name` among other text is replaced by the value
/// written out (`"$lit+0.15"`). A `$` not followed by a name is a `$`.
///
/// A `picture` in a prop names its file from the prop's folder, not the scene's, so a prop and its pictures are
/// copied together and draw the same in every scene.
enum Props {
    /// What a use may say: the prop, a name for its group, its params, and a group's keys.
    static let useKeys = ["prop", "id", "with"] + Scene.groupKeys
    /// What a prop's shape may not say: places belong to the scene that uses it.
    static let refused = ["in", "on", "prop", "tuck"]

    /// A prop's own `id`, as the scene knows it: the use's name, a slash, and the id, so every use has its own.
    static func scoped(_ id: String, in group: String) -> String { "\(group)/\(id)" }

    /// A shape's `clip`, `trace`, `of`, moves' `along` and `physics.spring.to` that name one of the prop's own ids,
    /// named as the scene knows them; and its `frame` and `physics.step` formulas read the names of its own use's prop.
    static func scoping(_ shape: inout [String: Any], ids: Set<String>, group: String) {
        func scope(_ v: Any?) -> Any? {
            guard let s = v as? String, ids.contains(s) else { return v }
            return scoped(s, in: group)
        }
        if let id = shape["id"] as? String { shape["id"] = scoped(id, in: group) }
        if shape["clip"] != nil { shape["clip"] = scope(shape["clip"]) }
        if shape["trace"] != nil { shape["trace"] = scope(shape["trace"]) }
        if let of = shape["of"] as? [Any] { shape["of"] = of.map { scope($0) ?? $0 } }
        func along(_ m: Any) -> Any {
            guard var t = m as? [String: Any], t["along"] != nil else { return m }
            t["along"] = scope(t["along"])
            return t
        }
        if let m = shape["move"] as? [Any] { shape["move"] = m.map(along) } else if let m = shape["move"] { shape["move"] = along(m) }
        func namespaced(_ formulas: [String: Any]) -> [String: Any] {
            formulas.mapValues { v -> Any in
                // A chain under `frame`: every link reads the names of the use's prop.
                if let chain = v as? [Any] {
                    return chain.map { link -> Any in
                        guard var kept = link as? Bingo.Kept else { return link }
                        kept.namespace = group
                        return kept
                    }
                }
                guard var kept = v as? Bingo.Kept else { return v }
                kept.namespace = group
                return kept
            }
        }
        if var physics = shape["physics"] as? [String: Any] {
            if let spring = physics["spring"] { physics["spring"] = Physics.renamingSprings(spring) { scope($0) ?? $0 } }
            if let step = physics["step"] as? [String: Any] { physics["step"] = namespaced(step) }
            shape["physics"] = physics
        }
        // A formula under `frame` reads the names of its own use's prop.
        if let frame = shape["frame"] as? [String: Any] {
            shape["frame"] = namespaced(frame)
        }
    }

    struct Expanded {
        /// The scene's shapes, each use replaced by its prop's shapes.
        var shapes: [Table] = []
        /// One group per use, by name: the use's group keys.
        var groups: [String: Table] = [:]
        /// Which prop each of those groups came from.
        var props: [String: String] = [:]
        /// Beside each of `shapes`, its place among its prop file's `[[shape]]` entries; nil for the scene's own.
        var indices: [Int?] = []
        /// Beside each of `shapes`, which copy it is of its own `each`: a scene's shape's as the scene's pass gave
        /// it, a prop's shape's from the prop file's `each`.
        var copies: [SceneLayout.Copy?] = []
        /// For a group a use made, which copy the use is of its own `each`, by the group's name.
        var groupCopies: [String: SceneLayout.Copy] = [:]
    }

    /// `beats` are the scene's, which a prop's formulas may name whether or not the scene itself uses Bingo.
    /// `copies` is beside `shapes` (or empty, for none): which copy each is of its own `each`, which the scene's
    /// pass has already copied out, so a use's copies arrive here as uses of their own.
    static func expand(_ shapes: [Table], copies: [SceneLayout.Copy?] = [], env: Env, beats: [String: Double] = [:]) throws -> Expanded {
        var out = Expanded()
        let copies = copies.isEmpty ? shapes.map { _ in nil } : copies
        guard shapes.contains(where: { $0.has("prop") }) else {
            out.shapes = shapes
            out.indices = shapes.map { _ in nil }
            out.copies = copies
            return out
        }
        let folder = env.props ?? env.folder.appendingPathComponent("props")
        var files: [String: [String: Any]] = [:]
        // For each prop file that uses Bingo, its own `bingo` block, read once: a prop's names are its own.
        var programs: [String: Bingo.Program] = [:]
        var uses: [String: Int] = [:]
        for (u, use) in shapes.enumerated() {
            guard let name = try use.string("prop") else {
                out.shapes.append(use)
                out.indices.append(nil)
                out.copies.append(copies[u])
                continue
            }
            try use.only(useKeys)
            if name.isEmpty || name.contains("/") || name.contains(".") {
                throw LivenError("\(use.here("prop")): a prop's name is its file's name without `.toml`, with no dot and no slash")
            }
            if files[name] == nil {
                let url = folder.appendingPathComponent("\(name).toml")
                let text: String
                if let alone = env.alone, alone.name == name {
                    text = alone.text
                } else {
                    guard let read = try? String(contentsOf: url, encoding: .utf8) else {
                        throw LivenError("\(use.here("prop")): no prop `\(name)` (looked for \(url.path))")
                    }
                    text = read
                    env.sources.append(url)
                }
                let values: [String: Any]
                do { values = try TOML.parse(text) } catch { throw LivenError("prop `\(name)` (\(url.path)): \(error)") }
                try PropFile.check(values, name: name)
                files[name] = values
                if BingoValues.uses(values) {
                    programs[name] = try BingoValues.program(values, reserved: Set(beats.keys), file: "prop `\(name)`")
                        .over(try env.sharedProgram(), leaving: Set(beats.keys))
                }
            }
            let file = Table(files[name]!, path: "prop \(name):")

            var params = try file.table("params")?.values ?? [:]
            let have = params.keys.sorted().joined(separator: ", ")
            let with = try use.table("with")
            if let with {
                for (k, v) in with.values {
                    guard params[k] != nil else {
                        throw LivenError("\(with.here(k)) is not a param of the prop `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }
                    params[k] = v
                }
            }
            // A list param, its default a sample list of rows, words or points, takes the scene's data by name or a
            // list written in place, of the sample's kind; the prop reads it by the param's name.
            var lists: [String: DataList] = [:]
            for (k, sample) in try file.table("params")?.values ?? [:] {
                guard let kind = listKind(sample) else { continue }
                let place = with?.values[k] != nil ? with!.here(k) : "`prop \(name): params.\(k)`"
                let path = with.map { $0.path.isEmpty ? k : "\($0.path).\(k)" } ?? "prop \(name): params.\(k)"
                let list: DataList
                var named = ""
                if let s = params[k] as? String {
                    guard let found = env.data.lists[s] else {
                        let has = env.data.lists.keys.sorted().joined(separator: ", ")
                        throw LivenError("\(place) is `\(s)`, which is no data of the scene (\(has.isEmpty ? "it has none" : "it has: \(has)"))")
                    }
                    list = found
                    named = " names `\(s)`,"
                } else {
                    list = try DataList(array: params[k] as Any, path: path)
                    named = " is"
                }
                if let got = list.kind, got != kind {
                    throw LivenError("\(place)\(named) \(said(got)): the prop's `\(k)` takes \(said(kind, plain: true))")
                }
                lists[k] = list
                params[k] = list.tomlValue
            }
            if let program = programs[name] {
                // A list param is read by its name, so no other name of the prop may take it.
                for k in lists.keys.sorted() {
                    let taken: String? = Bingo.reserved.contains(k) ? "a name Bingo keeps"
                        : program.lets[k] != nil ? "a `let` the prop reads"
                        : program.functions[k] != nil ? "a `fn` the prop reads"
                        : beats[k] != nil ? "a beat" : nil
                    if let taken { throw LivenError("prop `\(name)`: its param `\(k)` is a list, read by its name, and `\(k)` is \(taken)") }
                }
            }
            /// `any` with each `$name` filled from the params, and from `fields` over them, a row's winning.
            func filled(_ any: Any, at place: String, fields: [String: Any] = [:]) throws -> Any {
                if let d = any as? [String: Any] {
                    var o: [String: Any] = [:]
                    for (k, v) in d { o[k] = try filled(v, at: "\(place).\(k)", fields: fields) }
                    return o
                }
                if let a = any as? [Any] { return try a.enumerated().map { try filled($1, at: "\(place)[\($0)]", fields: fields) } }
                guard let s = any as? String, s.contains("$") else { return any }
                if fields.isEmpty {
                    return try substitute(s, params) { missing in
                        LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the prop `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }
                }
                let both = params.merging(fields) { _, row in row }
                return try substitute(s, both, missing: { missing in
                    LivenError("`\(place)` asks for `$\(missing)`, which is no field of the row and no param of the prop `\(name)` (it has: \(both.keys.sorted().joined(separator: ", ")))")
                }, write: BingoValues.writtenField)
            }

            let group: String
            if let id = try use.string("id") {
                group = id
            } else {
                uses[name, default: 0] += 1
                group = "\(name)#\(uses[name]!)"
            }
            if group.contains(".") { throw LivenError("\(use.here("id")) cannot have a dot, which `on` reads as the start of a part") }
            if out.groups[group] != nil { throw LivenError("\(use.here("id")): `\(group)` is already a group's name or another shape's `id`") }
            out.groups[group] = Table(use.values.filter { Scene.groupKeys.contains($0.key) }, path: use.path, written: use.written)
            out.props[group] = name
            if let copy = copies[u] { out.groupCopies[group] = copy }

            let templates = try file.table("template")
            // A prop's formulas see its own block, the scene's beats and the frame; drawn alone, a beat its host
            // did not supply reads as 0 and is noted, as a written beat is.
            let scope = programs[name].map { program in
                Bingo.Scope(program: program, beats: beats, frame: (env.width, env.height), missing: env.alone == nil ? nil : { beat in
                    env.miss(beat)
                    return 0
                }, lists: lists)
            }
            // The prop's shapes, each `each` copied out where it stands.
            var made: [(index: Int, place: String, values: [String: Any], written: [String: Any], copy: SceneLayout.Copy?)] = []
            for (i, raw) in try file.tables("shape").enumerated() {
                let place = "prop \(name): shape[\(i)]"
                var values = raw.values
                if let like = try raw.string("like") {
                    guard let base = try templates?.table(like) else {
                        throw LivenError("`\(place).like` names the template `\(like)`, which the prop's `[template]` does not have")
                    }
                    values = deepMerge(base.values, values)
                    values["like"] = nil
                }
                for k in refused where values[k] != nil {
                    throw LivenError("`\(place).\(k)` is not a key here: a prop's shape cannot have `in`, `on`, `prop` or `tuck`, which belong to the scene that uses it")
                }
                guard let scope else {
                    made.append((i, place, try filled(values, at: place) as? [String: Any] ?? [:], [:], nil))
                    continue
                }
                // The `each` alone first: over a list, each copy is filled with its row's fields as well as the
                // params, which a fill of the whole shape by the params alone would refuse.
                var rest = values
                let repeats = try rest.removeValue(forKey: "each").map {
                    // `$rows` naming a list param is that list, read by its name: its fields keep the order they
                    // were written in, which the list's value, a dictionary a row, does not.
                    if let s = $0 as? String, s.hasPrefix("$"), lists[String(s.dropFirst())] != nil {
                        return try BingoValues.repeats(String(s.dropFirst()), at: "\(place).each", in: scope)
                    }
                    return try BingoValues.repeats(try filled($0, at: "\(place).each"), at: "\(place).each", in: scope)
                }
                let whole = repeats?.list == nil ? try filled(rest, at: place) as? [String: Any] ?? [:] : [:]
                for k in 0..<(repeats?.n ?? 1) {
                    var d = whole
                    if let repeats, repeats.list != nil {
                        d = try filled(rest, at: place, fields: repeats.fields(k)) as? [String: Any] ?? [:]
                    }
                    var inner = scope
                    var copy: SceneLayout.Copy?
                    if let repeats {
                        inner.each = (k, repeats.n)
                        copy = SceneLayout.Copy(index: k, count: repeats.n, label: repeats.label(k))
                        if let id = d["id"] as? String { d["id"] = "\(id)-\(k + 1)" }
                    }
                    try BingoValues.keepBehaviors(&d, at: place, in: inner, env: env, beats: beats, group: false)
                    try BingoValues.keepFrame(&d, at: place, in: inner)
                    try BingoValues.keepClock(&d, at: place, in: inner)
                    try BingoValues.keepStep(&d, at: place, in: inner)
                    let (worked, w) = try BingoValues.evaluate(d, at: place, in: inner)
                    made.append((i, place, worked as! [String: Any], w as? [String: Any] ?? [:], copy))
                }
                if made.count > BingoValues.tablesCap { throw LivenError("prop `\(name)`: its `each` makes more than 10,000 shapes: a file makes at most 10,000") }
            }
            // The prop's own ids, copies' among them, which its shapes' `clip`, `of` and `along` may name.
            let ids = Set(made.compactMap { $0.values["id"] as? String })
            for m in made {
                var shape = m.values
                // A picture a prop names is beside the prop, wherever the scene that uses it is.
                if shape["kind"] as? String == "picture", let path = shape["path"] as? String, !path.hasPrefix("/") {
                    shape["path"] = folder.appendingPathComponent(path).path
                }
                shape["in"] = group
                Props.scoping(&shape, ids: ids, group: group)
                out.shapes.append(Table(shape, path: m.place, written: m.written))
                out.indices.append(m.index)
                out.copies.append(m.copy)
            }
        }
        return out
    }

    /// What list a param's default makes it the sample of: a non-empty list of rows, words or points. Nil for any
    /// other default, an array of numbers among them, which is a point or a size.
    static func listKind(_ sample: Any) -> DataList.Kind? {
        DataList.sample(sample)?.kind
    }

    /// A list's kind as a refusal says it: `rows`, or `a list of words`.
    static func said(_ kind: DataList.Kind, plain: Bool = false) -> String {
        kind == .rows || plain ? kind.rawValue : "a list of \(kind.rawValue)"
    }

    /// `$name` in `s` answered from `params`: the whole string being one `$name` gives the value itself, typed;
    /// otherwise each is replaced by its value as text. Where a run of name characters is no param but starts
    /// with one, the longest such param is taken (`$water2` with a param `water`). `write` says how a value reads
    /// inside other text.
    static func substitute(_ s: String, _ params: [String: Any], missing: (String) -> Error, write: (Any) -> String = Props.written) throws -> Any {
        func starts(_ c: Character) -> Bool { c == "_" || (c.isASCII && c.isLetter) }
        func runs(_ c: Character) -> Bool { starts(c) || (c.isASCII && c.isNumber) }
        var out = ""
        var i = s.startIndex
        while i < s.endIndex {
            let c = s[i]
            let next = s.index(after: i)
            guard c == "$", next < s.endIndex, starts(s[next]) else {
                out.append(c)
                i = next
                continue
            }
            var end = next
            while end < s.endIndex, runs(s[end]) { end = s.index(after: end) }
            let run = String(s[next..<end])
            guard let name = params.keys.filter({ run.hasPrefix($0) }).max(by: { $0.count < $1.count }) else { throw missing(run) }
            let value = params[name]!
            if i == s.startIndex, end == s.endIndex, name == run { return value }
            out += write(value)
            i = s.index(next, offsetBy: name.count)
        }
        return out
    }

    /// A param's value as it reads inside other text: a whole number without `.0`.
    static func written(_ value: Any) -> String {
        if let s = value as? String { return s }
        if let d = Table.double(value) { return d == d.rounded() && abs(d) < 1e15 ? String(Int(d)) : String(d) }
        if let b = value as? Bool { return b ? "true" : "false" }
        return "\(value)"
    }
}
