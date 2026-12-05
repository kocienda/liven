import Foundation

/// A table read from a scene or a style, with getters that say where a wrong value is.
public struct Table {
    public let values: [String: Any]
    public let path: String
    /// What was written where a value held a Bingo expression, under the same key: the written value itself (the
    /// string, or the array holding one), or for a table under the key, its own `written`. Empty where nothing in
    /// the table was worked out, as for every file that uses no Bingo.
    public let written: [String: Any]

    public init(_ values: [String: Any], path: String, written: [String: Any] = [:]) {
        self.values = values
        self.path = path
        self.written = written
    }

    func here(_ key: String) -> String { path.isEmpty ? "`\(key)`" : "`\(path).\(key)`" }

    /// What a refusal of `key` adds where its value was worked out: `: it is written <text>, which gives <kind>
    /// (<value>)`, the kind a word, a number or a point. Empty where the value was written as it stands.
    func note(_ key: String) -> String {
        guard let w = written[key], !(w is [String: Any]), !((w as? [Any])?.allSatisfy({ $0 is [String: Any] }) ?? false) else { return "" }
        return ": it is written \(BingoValues.shown(w)), which gives \(BingoValues.given(values[key] as Any))"
    }

    public func has(_ key: String) -> Bool { values[key] != nil }

    static func double(_ any: Any?) -> Double? {
        // A number read from JSON is an NSNumber, and 0 and 1 would pass for a Bool: ask what it really is.
        guard let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue
    }

    public func number(_ key: String) throws -> Double? {
        guard let v = values[key] else { return nil }
        guard let d = Table.double(v) else { throw LivenError("\(here(key)) must be a number" + note(key)) }
        return d
    }

    public func number(_ key: String, or fallback: Double) throws -> Double { try number(key) ?? fallback }

    public func string(_ key: String) throws -> String? {
        guard let v = values[key] else { return nil }
        guard let s = v as? String else { throw LivenError("\(here(key)) must be \(note(key).isEmpty ? "a string" : "a word")" + note(key)) }
        return s
    }

    public func bool(_ key: String, or fallback: Bool = false) throws -> Bool {
        guard let v = values[key] else { return fallback }
        guard let b = v as? Bool else { throw LivenError("\(here(key)) must be true or false" + note(key)) }
        return b
    }

    /// A list of numbers of one of the given lengths.
    public func numbers(_ key: String, count: Set<Int>) throws -> [Double]? {
        guard let v = values[key] else { return nil }
        guard let a = v as? [Any] else { throw LivenError("\(here(key)) must be a list of numbers" + note(key)) }
        let out = a.compactMap { Table.double($0) }
        guard out.count == a.count, count.contains(out.count) else {
            throw LivenError("\(here(key)) must be a list of \(count.sorted().map(String.init).joined(separator: " or ")) numbers" + note(key))
        }
        return out
    }

    public func table(_ key: String) throws -> Table? {
        guard let v = values[key] else { return nil }
        guard let t = v as? [String: Any] else { throw LivenError("\(here(key)) must be a table") }
        return Table(t, path: path.isEmpty ? key : "\(path).\(key)", written: written[key] as? [String: Any] ?? [:])
    }

    /// One table, or a list of them.
    public func tables(_ key: String) throws -> [Table] {
        guard let v = values[key] else { return [] }
        let at = path.isEmpty ? key : "\(path).\(key)"
        if let t = v as? [String: Any] { return [Table(t, path: at, written: written[key] as? [String: Any] ?? [:])] }
        guard let a = v as? [Any] else { throw LivenError("\(here(key)) must be a table or a list of tables") }
        let under = written[key] as? [Any]
        return try a.enumerated().map { i, item in
            guard let t = item as? [String: Any] else { throw LivenError("\(here(key)) must be a table or a list of tables") }
            let w = under.flatMap { i < $0.count ? $0[i] as? [String: Any] : nil } ?? [:]
            return Table(t, path: "\(at)[\(i)]", written: w)
        }
    }

    public func require<T>(_ key: String, _ value: T?) throws -> T {
        guard let value else { throw LivenError("\(here(key)) is missing") }
        return value
    }

    /// Refuse a key the reader does not know: a misspelled key is otherwise a setting silently left out.
    public func only(_ known: [String]) throws {
        for k in values.keys.sorted() where !known.contains(k) {
            throw LivenError("\(here(k)) is not a key here (known: \(known.sorted().joined(separator: ", ")))")
        }
    }

    /// `only`, for a list of keys read many times: the same refusal, the keys looked up in a set.
    func only(_ known: Set<String>) throws {
        for k in values.keys where !known.contains(k) { try only(Array(known)) }
    }
}

/// A file's `[template]` tables, which a shape takes with `like`, and a template may itself be `like` another.
enum Templates {
    /// The template `name` of `templates`, with each `like` up its chain laid under it, the nearer template winning
    /// key by key (`deepMerge`), and no `like` left in what it gives. `missing` is the refusal of a shape's `like`
    /// that names no template; a template's `like` that names none, and a chain that comes back to a template it has
    /// passed, are refused here, the chain named.
    static func resolve(_ name: String, in templates: Table?, missing: () -> LivenError) throws -> [String: Any] {
        var chain: [String] = []
        var layers: [[String: Any]] = []
        var next: String? = name
        while let current = next {
            if chain.contains(current) {
                let at = templates?.path ?? "template"
                throw LivenError("`\(at).\(chain[0])` is like itself (\((chain + [current]).joined(separator: " → ")))")
            }
            guard let table = try templates?.table(current) else {
                guard let last = chain.last else { throw missing() }
                throw LivenError("`\(templates!.path).\(last).like` names the template `\(current)`, which `[template]` does not have")
            }
            chain.append(current)
            layers.append(table.values)
            next = try table.string("like")
        }
        var out: [String: Any] = [:]
        for layer in layers.reversed() { out = deepMerge(out, layer) }
        out["like"] = nil
        return out
    }

    /// The `[[shape]]` entries with each casting merged in: an entry whose `like` resolves to a template holding
    /// `cast-member`, or that writes `cast-member` itself beside `like`, is a cast use, so the template is laid under it before
    /// cast members are expanded, the entry's own keys winning and its `with` merged table into table. Every other entry is
    /// left as it is, its template merged later as a shape's is. A `like` that names no template is refused.
    static func castings(_ entries: [Table], templates: Table?) throws -> [Table] {
        try entries.map { entry in
            guard let like = try entry.string("like") else { return entry }
            let base = try resolve(like, in: templates) { LivenError("\(entry.here("like")) names the template `\(like)`, which `[template]` does not have") }
            guard base["cast-member"] != nil || entry.has("cast-member") else { return entry }
            var merged = deepMerge(base, entry.values)
            merged["like"] = nil
            return Table(merged, path: entry.path, written: entry.written)
        }
    }
}

/// `over` laid on `base`, table by table: a key in `over` wins, and two tables under one key are merged the same way.
public func deepMerge(_ base: [String: Any], _ over: [String: Any]) -> [String: Any] {
    var out = base
    for (k, v) in over {
        if let a = out[k] as? [String: Any], let b = v as? [String: Any] { out[k] = deepMerge(a, b) } else { out[k] = v }
    }
    return out
}
