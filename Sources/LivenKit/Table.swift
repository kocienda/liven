import Foundation

/// A table read from a scene or a style, with getters that say where a wrong value is.
public struct Table {
    public let values: [String: Any]
    public let path: String

    public init(_ values: [String: Any], path: String) {
        self.values = values
        self.path = path
    }

    func here(_ key: String) -> String { path.isEmpty ? "`\(key)`" : "`\(path).\(key)`" }

    public func has(_ key: String) -> Bool { values[key] != nil }

    static func double(_ any: Any?) -> Double? {
        // A number read from JSON is an NSNumber, and 0 and 1 would pass for a Bool: ask what it really is.
        guard let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue
    }

    public func number(_ key: String) throws -> Double? {
        guard let v = values[key] else { return nil }
        guard let d = Table.double(v) else { throw LivenError("\(here(key)) must be a number") }
        return d
    }

    public func number(_ key: String, or fallback: Double) throws -> Double { try number(key) ?? fallback }

    public func string(_ key: String) throws -> String? {
        guard let v = values[key] else { return nil }
        guard let s = v as? String else { throw LivenError("\(here(key)) must be a string") }
        return s
    }

    public func bool(_ key: String, or fallback: Bool = false) throws -> Bool {
        guard let v = values[key] else { return fallback }
        guard let b = v as? Bool else { throw LivenError("\(here(key)) must be true or false") }
        return b
    }

    /// A list of numbers of one of the given lengths.
    public func numbers(_ key: String, count: Set<Int>) throws -> [Double]? {
        guard let v = values[key] else { return nil }
        guard let a = v as? [Any] else { throw LivenError("\(here(key)) must be a list of numbers") }
        let out = a.compactMap { Table.double($0) }
        guard out.count == a.count, count.contains(out.count) else {
            throw LivenError("\(here(key)) must be a list of \(count.sorted().map(String.init).joined(separator: " or ")) numbers")
        }
        return out
    }

    public func table(_ key: String) throws -> Table? {
        guard let v = values[key] else { return nil }
        guard let t = v as? [String: Any] else { throw LivenError("\(here(key)) must be a table") }
        return Table(t, path: path.isEmpty ? key : "\(path).\(key)")
    }

    /// One table, or a list of them.
    public func tables(_ key: String) throws -> [Table] {
        guard let v = values[key] else { return [] }
        let at = path.isEmpty ? key : "\(path).\(key)"
        if let t = v as? [String: Any] { return [Table(t, path: at)] }
        guard let a = v as? [Any] else { throw LivenError("\(here(key)) must be a table or a list of tables") }
        return try a.enumerated().map { i, item in
            guard let t = item as? [String: Any] else { throw LivenError("\(here(key)) must be a table or a list of tables") }
            return Table(t, path: "\(at)[\(i)]")
        }
    }

    public func require<T>(_ key: String, _ value: T?) throws -> T {
        guard let value else { throw LivenError("\(here(key)) is missing") }
        return value
    }

    /// Refuse a key the reader does not know: a misspelt key is otherwise a setting silently left out.
    public func only(_ known: [String]) throws {
        for k in values.keys.sorted() where !known.contains(k) {
            throw LivenError("\(here(k)) is not a key here (known: \(known.sorted().joined(separator: ", ")))")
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
