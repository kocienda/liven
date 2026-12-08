import Foundation

/// The one step that turns a file written in names Liven no longer writes into the same file in today's names. Its
/// tables, `renames` of keys and `values` of the words a key takes, are the only place an old name is spelled: every
/// reader past the step knows the new name alone.
///
/// The step is scoped by address. A key or a value is renamed only in the tables its row names, so a param, a data
/// row's field or a `with` value that happens to be spelled as an old name is left as it is. A value has one spelling
/// in one place, since the reader refuses a key written twice, so only a key can be met in both its names: a table
/// that writes an old key and its new name together is refused, with both named, since choosing one would hide a
/// mistake.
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

    /// Every rename, for every kind of file: a scene, a cast member, a template and a referred file alike. The table
    /// of a movie's shots was `[breakdown]` and is `[shots]`, written as a header or as dotted keys.
    static let renames: [Rename] = [
        Rename(old: "prop", new: "cast-member", tables: [
            [.key("shape"), .anyIndex],
            [.key("shot"), .anyKey, .key("shape"), .anyIndex],
            [.key("template"), .anyKey],
            [.key("form"), .anyKey, .key("shape"), .anyIndex],
        ]),
        Rename(old: "breakdown", new: "shots", tables: [[]]),
    ]

    /// One word a key once took and the word it takes today, in the tables the row names.
    struct ValueRename {
        let key: String
        let old: String
        let new: String
        let tables: [Pattern]
        /// Whether the word is also renamed where it is an element of a list held at the key, as `behave` holds one.
        var inLists = false

        /// How a report names the value as it was and as it is: `kind = "scene"`.
        func written(_ word: String) -> String { "\(key) = \"\(word)\"" }
    }

    /// Every value renamed: the whole-frame shot was a `scene`, then `full`, and is `graphic`, each old word going to
    /// today's in one step; and the default choreography was `scene` and is `movie`, the word a scene's file now goes
    /// by. The built-in behavior `wiggle` is `jitter`, wherever a thing puts it on itself: by name or in a list at
    /// `behave`, or as the `use` of a table there; the accent move `wiggle` keeps its name. And six built-in moves
    /// took new names (`moveNames`), each renamed where a thing uses it under its own role.
    static let values: [ValueRename] = [
        ValueRename(key: "kind", old: "scene", new: "graphic", tables: [[.key("shot"), .anyKey]]),
        ValueRename(key: "kind", old: "full", new: "graphic", tables: [[.key("shot"), .anyKey]]),
        ValueRename(key: "choreography", old: "scene", new: "movie", tables: [[]]),
        ValueRename(key: "behave", old: "wiggle", new: "jitter", tables: thingTables, inLists: true),
        ValueRename(key: "use", old: "wiggle", new: "jitter",
                    tables: thingTables.map { $0 + [.key("behave")] } + thingTables.map { $0 + [.key("behave"), .anyIndex] }),
    ] + moveNames.flatMap { m in
        [
            // The use written as the move's name alone, one or, for an accent, in a list.
            ValueRename(key: m.role, old: m.old, new: m.new, tables: thingTables, inLists: m.role == "accent"),
            // The use written as a table with `move`, alone or as an entry of an accent's list.
            ValueRename(key: "move", old: m.old, new: m.new,
                        tables: thingTables.map { $0 + [.key(m.role)] } + (m.role == "accent" ? thingTables.map { $0 + [.key(m.role), .anyIndex] } : [])),
        ]
    }

    /// The built-in moves once known by another name, each with the key a thing uses it under. A name is renamed
    /// under that key alone, so the curve and the behavior `bounce` are untouched, and so is a use the movie's own
    /// `moves/` or its library's has a file for, which `Upgrade` cannot see: `MotionCatalog` reads such a file
    /// where it has none under the new (`MotionCatalog.move(named:)`).
    static let moveNames: [(role: String, old: String, new: String)] = [
        ("enter", "move-in", "slide-in"),
        ("enter", "scale-up", "grow"),
        ("leave", "move-out", "slide-out"),
        ("leave", "scale-down", "shrink"),
        ("leave", "pop-out", "burst"),
        ("accent", "bounce", "jump"),
    ]

    /// Every table a thing is written in: a shape, a group, a shot's shape or group, a template and a form's shape.
    static let thingTables: [Pattern] = [
        [.key("shape"), .anyIndex],
        [.key("group"), .anyKey],
        [.key("shot"), .anyKey, .key("shape"), .anyIndex],
        [.key("shot"), .anyKey, .key("group"), .anyKey],
        [.key("template"), .anyKey],
        [.key("form"), .anyKey, .key("shape"), .anyIndex],
    ]

    /// What the step renamed in one file.
    public struct Report: Equatable {
        /// One name renamed: the table it was in, as `shape[3]` or `template.maya`, its old name and its new, a key
        /// as `prop` and a value as `kind = "scene"`.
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

    /// An old name found: the table that holds it, the row of `renames` or `values` it is in and, for a value in a
    /// list at the row's key, the element's place in the list.
    struct Found {
        let table: [SceneFile.Address.Step]
        let change: Change
        var element: Int? = nil

        enum Change {
            case key(Rename)
            case value(ValueRename)

            /// The key the change is made at: a renamed key's old name, or the key whose word is renamed.
            var key: String {
                switch self {
                case .key(let r): return r.old
                case .value(let v): return v.key
                }
            }
        }

        /// The name as it was and as it is, as a report says them.
        var old: String {
            switch change {
            case .key(let r): return r.old
            case .value(let v): return v.written(v.old)
            }
        }
        var new: String {
            switch change {
            case .key(let r): return r.new
            case .value(let v): return v.written(v.new)
            }
        }
    }

    /// Every old name in `values`, keys in the order of `renames` and then values in the order of `values`, then of
    /// each row's tables, then of the file's keys sorted and its lists as written. Throws where a table writes an old
    /// key and its new name together.
    static func find(in values: [String: Any]) throws -> [Found] {
        var found: [Found] = []
        for rename in renames {
            for pattern in rename.tables {
                try walk(values, pattern[...], at: []) { table, address in
                    guard table[rename.old] != nil else { return }
                    if table[rename.new] != nil {
                        let place = address.isEmpty ? "the file" : "`\(SceneFile.Address(address))`"
                        throw LivenError("\(place) writes both `\(rename.old)`, the old name, and `\(rename.new)`; keep `\(rename.new)`")
                    }
                    found.append(Found(table: address, change: .key(rename)))
                }
            }
        }
        for value in Self.values {
            for pattern in value.tables {
                try walk(values, pattern[...], at: []) { table, address in
                    if table[value.key] as? String == value.old {
                        found.append(Found(table: address, change: .value(value)))
                    } else if value.inLists, let list = table[value.key] as? [Any] {
                        for (i, element) in list.enumerated() where element as? String == value.old {
                            found.append(Found(table: address, change: .value(value), element: i))
                        }
                    }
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
        Report(renamed: found.map { f in
            let at = f.element.map { f.table + [.key(f.change.key), .index($0)] } ?? f.table
            return Report.Renamed(address: SceneFile.Address(at).description, old: f.old, new: f.new)
        })
    }

    /// What `values(_:)` would rename, and nothing changed. Throws on a table that mixes an old key and its new name.
    public static func report(_ values: [String: Any]) throws -> Report {
        let found = try find(in: values)
        var out: Any = values
        for f in found { out = renamed(out, f.table[...], f.change, element: f.element) }
        let faces = (out as? [String: Any]).flatMap(Faces.plan).map(Faces.rows) ?? []
        return Report(renamed: report(found).renamed + faces)
    }

    /// Parsed values upgraded, TOML's or JSON's. Values with no old key are returned as they were given. Throws on
    /// a table that mixes an old key and its new name.
    public static func values(_ values: [String: Any]) throws -> [String: Any] {
        let found = try find(in: values)
        var out: Any = values
        for f in found { out = renamed(out, f.table[...], f.change, element: f.element) }
        guard let named = out as? [String: Any] else { return values }
        // The face rule reads today's names, so it follows the renames.
        if let plan = Faces.plan(named) { return Faces.applied(plan, to: named) }
        return named
    }

    /// `value` with the old name in the table at `address` changed to its new one, or the list element `element`
    /// at the row's key.
    private static func renamed(_ value: Any, _ address: ArraySlice<SceneFile.Address.Step>, _ change: Found.Change, element: Int? = nil) -> Any {
        guard let step = address.first else {
            guard var table = value as? [String: Any] else { return value }
            switch change {
            case .key(let rename): table[rename.new] = table.removeValue(forKey: rename.old)
            case .value(let v):
                if let i = element {
                    guard var list = table[v.key] as? [Any], list.indices.contains(i) else { return value }
                    list[i] = v.new
                    table[v.key] = list
                } else {
                    table[v.key] = v.new
                }
            }
            return table
        }
        switch step {
        case .key(let k):
            guard var table = value as? [String: Any], let next = table[k] else { return value }
            table[k] = renamed(next, address.dropFirst(), change, element: element)
            return table
        case .index(let i):
            guard var list = value as? [Any], list.indices.contains(i) else { return value }
            list[i] = renamed(list[i], address.dropFirst(), change, element: element)
            return list
        }
    }

    /// The values of `file` as upgraded, `file` itself left as it is.
    public static func values(of file: SceneFile) throws -> [String: Any] {
        try values(file.values)
    }

    /// Renames every old key and value of `file` in place, only their characters changing, and says what it
    /// renamed. A file with no old name is untouched. Throws on a table that mixes an old key and its new name, and
    /// where the file writes an old key in a way a rename cannot reach; `file` is then left as it was.
    public static func apply(_ file: inout SceneFile) throws -> Report {
        let found = try find(in: file.values)
        let before = file
        var faces: [Report.Renamed] = []
        do {
            for f in found {
                let rename: Rename
                switch f.change {
                case .key(let r): rename = r
                case .value(let v):
                    try file.set(v.new, at: SceneFile.Address(f.table + [.key(v.key)] + (f.element.map { [.index($0)] } ?? [])))
                    continue
                }
                let address = SceneFile.Address(f.table + [.key(rename.old)])
                // A path of keys alone may be written as a header or a dotted key, which a rename everywhere
                // reaches; one through an element is a key line or an inline table's entry.
                let keysAlone = f.table.allSatisfy { if case .key = $0 { return true } else { return false } }
                if keysAlone {
                    try file.renameEverywhere(at: address, to: rename.new)
                } else {
                    try file.rename(at: address, to: rename.new)
                }
            }
            if let plan = Faces.plan(file.values) {
                try Faces.apply(plan, to: &file)
                faces = Faces.rows(plan)
            }
        } catch {
            file = before
            throw error
        }
        return Report(renamed: report(found).renamed + faces)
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
