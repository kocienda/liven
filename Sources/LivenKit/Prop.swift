import Foundation

/// A prop is a saved group: a file `<name>.toml` holding `[params]` (names and their defaults), optional
/// `[template.*]` tables, and `[[shape]]` entries written in the prop's own space. A scene uses one with a
/// `[[shape]]` entry that says `prop = "<name>"`; before the scene is read, that entry is replaced, where it
/// stands, by a group and the prop's shapes as the group's children. So a prop keeps its place in the draw order,
/// and everything a group can do (`at`, `fly`, `on`, `blink`, …) the use can say.
///
/// `with = { name = value }` on the use overrides params. In the prop's templates and shapes a string that is
/// exactly `$name` becomes that param's value, with its type; `$name` among other text is replaced by the value
/// written out (`"$lit+0.15"`). A `$` not followed by a name is a `$`.
enum Props {
    /// What a use may say: the prop, a name for its group, its params, and a group's keys.
    static let useKeys = ["prop", "id", "with"] + Scene.groupKeys
    /// What a prop's shape may not say: names and places belong to the scene that uses it.
    static let refused = ["id", "in", "on", "prop", "tuck"]

    struct Expanded {
        /// The scene's shapes, each use replaced by its prop's shapes.
        var shapes: [Table] = []
        /// One group per use, by name: the use's group keys.
        var groups: [String: Table] = [:]
        /// Which prop each of those groups came from.
        var props: [String: String] = [:]
    }

    static func expand(_ shapes: [Table], env: Env) throws -> Expanded {
        var out = Expanded()
        guard shapes.contains(where: { $0.has("prop") }) else {
            out.shapes = shapes
            return out
        }
        let folder = env.props ?? env.folder.appendingPathComponent("props")
        var files: [String: [String: Any]] = [:]
        var uses: [String: Int] = [:]
        for use in shapes {
            guard let name = try use.string("prop") else {
                out.shapes.append(use)
                continue
            }
            try use.only(useKeys)
            if name.isEmpty || name.contains("/") || name.contains(".") {
                throw LivenError("\(use.here("prop")): a prop's name is its file's name without `.toml`, with no dot and no slash")
            }
            if files[name] == nil {
                let url = folder.appendingPathComponent("\(name).toml")
                guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                    throw LivenError("\(use.here("prop")): no prop `\(name)` (looked for \(url.path))")
                }
                env.sources.append(url)
                let values: [String: Any]
                do { values = try TOML.parse(text) } catch { throw LivenError("prop `\(name)` (\(url.path)): \(error)") }
                for k in values.keys.sorted() where !["params", "template", "shape"].contains(k) {
                    throw LivenError("prop `\(name)`: `\(k)` is not a key here (known: params, shape, template)")
                }
                files[name] = values
            }
            let file = Table(files[name]!, path: "prop \(name):")

            var params = try file.table("params")?.values ?? [:]
            let have = params.keys.sorted().joined(separator: ", ")
            if let with = try use.table("with") {
                for (k, v) in with.values {
                    guard params[k] != nil else {
                        throw LivenError("\(with.here(k)) is not a param of the prop `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }
                    params[k] = v
                }
            }
            func filled(_ any: Any, at place: String) throws -> Any {
                if let d = any as? [String: Any] {
                    var o: [String: Any] = [:]
                    for (k, v) in d { o[k] = try filled(v, at: "\(place).\(k)") }
                    return o
                }
                if let a = any as? [Any] { return try a.enumerated().map { try filled($1, at: "\(place)[\($0)]") } }
                guard let s = any as? String, s.contains("$") else { return any }
                return try substitute(s, params) { missing in
                    LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the prop `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                }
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
            out.groups[group] = Table(use.values.filter { Scene.groupKeys.contains($0.key) }, path: use.path)
            out.props[group] = name

            let templates = try file.table("template")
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
                    throw LivenError("`\(place).\(k)` is not a key here: a prop's shape cannot have `id`, `in`, `on`, `prop` or `tuck`, which belong to the scene that uses it")
                }
                guard var shape = try filled(values, at: place) as? [String: Any] else { continue }
                shape["in"] = group
                out.shapes.append(Table(shape, path: place))
            }
        }
        return out
    }

    /// `$name` in `s` answered from `params`: the whole string being one `$name` gives the value itself, typed;
    /// otherwise each is replaced by its value as text. Where a run of name characters is no param but starts
    /// with one, the longest such param is taken (`$water2` with a param `water`).
    static func substitute(_ s: String, _ params: [String: Any], missing: (String) -> Error) throws -> Any {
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
            out += written(value)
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
