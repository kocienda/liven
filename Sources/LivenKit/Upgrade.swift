import Foundation

/// The one step that turns a file written in names Liven no longer writes into the same file in today's names. Its
/// table, `renames`, is the only place an old key is spelled: every reader past the step knows the new name alone.
///
/// The step is scoped by address. A key is renamed only in the tables its row names, so a param, a data row's field
/// or a `with` value that happens to be spelled as an old key is left as it is. A table that writes an old key and
/// its new name together is refused, with both named, since choosing one would hide a mistake.
///
/// It has two forms that find the same keys through one finder. `values(_:)` renames in parsed values, TOML's or
/// JSON's, and is what every read of the engine passes its values through; nothing is written. `apply(_:)` renames
/// in a `SceneFile`, losslessly, for the callers that may save: the app and `liven upgrade`.
public enum Upgrade {
    /// One step of a table's address: a key, any key, or any element of a list.
    enum Step: Equatable {
        case key(String)
        case anyKey
        case anyIndex
    }

    /// The address of the tables a rename applies in, as steps from the file's top.
    typealias Pattern = [Step]

    /// One rename the step makes: the key, its new name, and the tables it applies in.
    struct Rename {
        let old: String
        let new: String
        let tables: [Pattern]
    }

    /// Every rename, for every kind of file: a scene, a cast member, a template and a referred file alike.
    static let renames: [Rename] = [
        Rename(old: "prop", new: "cast-member", tables: [
            [.key("shape"), .anyIndex],
            [.key("shot"), .anyKey, .key("shape"), .anyIndex],
            [.key("template"), .anyKey],
            [.key("form"), .anyKey, .key("shape"), .anyIndex],
        ]),
    ]

    /// What the step renamed in one file.
    public struct Report: Equatable {
        /// One key renamed: the table it was in, as `shape[3]` or `template.maya`, its old name and its new.
        public struct Renamed: Equatable {
            public let address: String
            public let old: String
            public let new: String

            public init(address: String, old: String, new: String) {
                self.address = address
                self.old = old
                self.new = new
            }
        }

        public let renamed: [Renamed]
        public var isEmpty: Bool { renamed.isEmpty }

        public init(renamed: [Renamed] = []) { self.renamed = renamed }
    }

    /// An old key found: the table that holds it and the row of `renames` it is in.
    struct Found {
        let table: [SceneFile.Address.Step]
        let rename: Rename
    }

    /// Every old key in `values`, in the order of `renames`, then of each row's tables, then of the file's keys
    /// sorted and its lists as written. Throws where a table writes an old key and its new name together.
    static func find(in values: [String: Any]) throws -> [Found] {
        var found: [Found] = []
        for rename in renames {
            for pattern in rename.tables {
                try walk(values, pattern[...], at: []) { table, address in
                    guard table[rename.old] != nil else { return }
                    if table[rename.new] != nil {
                        throw LivenError("`\(SceneFile.Address(address))` writes both `\(rename.old)`, the old name, and `\(rename.new)`; keep `\(rename.new)`")
                    }
                    found.append(Found(table: address, rename: rename))
                }
            }
        }
        return found
    }

    /// Calls `visit` with each table of `value` that `pattern` reaches, and its address.
    private static func walk(_ value: Any, _ pattern: ArraySlice<Step>, at address: [SceneFile.Address.Step], _ visit: ([String: Any], [SceneFile.Address.Step]) throws -> Void) throws {
        guard let step = pattern.first else {
            if let table = value as? [String: Any] { try visit(table, address) }
            return
        }
        let rest = pattern.dropFirst()
        switch step {
        case .key(let k):
            guard let table = value as? [String: Any], let next = table[k] else { return }
            try walk(next, rest, at: address + [.key(k)], visit)
        case .anyKey:
            guard let table = value as? [String: Any] else { return }
            for k in table.keys.sorted() { try walk(table[k]!, rest, at: address + [.key(k)], visit) }
        case .anyIndex:
            guard let list = value as? [Any] else { return }
            for (i, element) in list.enumerated() { try walk(element, rest, at: address + [.index(i)], visit) }
        }
    }

    private static func report(_ found: [Found]) -> Report {
        Report(renamed: found.map { Report.Renamed(address: SceneFile.Address($0.table).description, old: $0.rename.old, new: $0.rename.new) })
    }

    /// What `values(_:)` would rename, and nothing changed. Throws on a table that mixes an old key and its new name.
    public static func report(_ values: [String: Any]) throws -> Report {
        report(try find(in: values))
    }

    /// Parsed values upgraded, TOML's or JSON's. Values with no old key are returned as they were given. Throws on
    /// a table that mixes an old key and its new name.
    public static func values(_ values: [String: Any]) throws -> [String: Any] {
        let found = try find(in: values)
        var out: Any = values
        for f in found { out = renamed(out, f.table[...], f.rename) }
        return out as? [String: Any] ?? values
    }

    /// `value` with the old key of the table at `address` under its new name.
    private static func renamed(_ value: Any, _ address: ArraySlice<SceneFile.Address.Step>, _ rename: Rename) -> Any {
        guard let step = address.first else {
            guard var table = value as? [String: Any] else { return value }
            table[rename.new] = table.removeValue(forKey: rename.old)
            return table
        }
        switch step {
        case .key(let k):
            guard var table = value as? [String: Any], let next = table[k] else { return value }
            table[k] = renamed(next, address.dropFirst(), rename)
            return table
        case .index(let i):
            guard var list = value as? [Any], list.indices.contains(i) else { return value }
            list[i] = renamed(list[i], address.dropFirst(), rename)
            return list
        }
    }

    /// The values of `file` as upgraded, `file` itself left as it is.
    public static func values(of file: SceneFile) throws -> [String: Any] {
        try values(file.values)
    }

    /// Renames every old key of `file` in place, only the keys' characters changing, and says what it renamed. A
    /// file with no old key is untouched. Throws on a table that mixes an old key and its new name, and where the
    /// file writes an old key in a way a rename cannot reach; `file` is then left as it was.
    public static func apply(_ file: inout SceneFile) throws -> Report {
        let found = try find(in: file.values)
        if found.isEmpty { return Report() }
        let before = file
        do {
            for f in found {
                let address = SceneFile.Address(f.table + [.key(f.rename.old)])
                // A path of keys alone may be written as a header or a dotted key, which a rename everywhere
                // reaches; one through an element is a key line or an inline table's entry.
                let keysAlone = f.table.allSatisfy { if case .key = $0 { return true } else { return false } }
                if keysAlone {
                    try file.renameEverywhere(at: address, to: f.rename.new)
                } else {
                    try file.rename(at: address, to: f.rename.new)
                }
            }
        } catch {
            file = before
            throw error
        }
        return report(found)
    }
}

extension SceneFile {
    /// The file at `url` read and upgraded, with what was renamed. Its `save()` writes over the bytes read.
    public static func upgraded(contentsOf url: URL) throws -> (file: SceneFile, report: Upgrade.Report) {
        var file = try SceneFile(contentsOf: url)
        let report = try Upgrade.apply(&file)
        return (file, report)
    }
}
