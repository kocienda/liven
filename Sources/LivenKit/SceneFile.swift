import CoreGraphics
import Foundation

/// A scene, style or cast member file as it is written. It reads the file without losing anything — every comment, blank
/// line, key order, spacing and spelling stays in `text` — answers what the file says, as values or at an address,
/// and changes it one value at a time. An edit rewrites only the characters of what it touches; everything it does
/// not name keeps its bytes. An untouched file's `text` is the file read, byte for byte.
///
/// Values going in are `Int`, `Double` (or `CGFloat`), `String`, `Bool`, arrays of them (`[Any]`), and tables:
/// `[(String, Any)]` for a table whose keys are written in the order given, or `[String: Any]`, written in key order.
/// A whole number is written as an integer (`862`), any other in the shortest form that reads back to the same
/// `Double`, a string as a basic string, an array as `[a, b]` and a table as `{ k = v, k = v }`.
public struct SceneFile {
    var document: TOML.Document
    /// The file it was read from or last saved to.
    public private(set) var url: URL?
    /// The bytes that file held when it was read or last saved: a save writes only over these.
    var known: Data?

    /// The file read from `text`. A file that does not parse is refused with the line and the reason `liven check`
    /// gives (`TOML, line N: …`).
    public init(text: String) throws {
        document = try TOML.read(text)
    }

    /// The file at `url`, read as UTF-8; a `save()` writes back to it.
    public init(contentsOf url: URL) throws {
        let data = try Data(contentsOf: url)
        guard let text = String(data: data, encoding: .utf8) else { throw LivenError("\(url.path) is not UTF-8 text") }
        try self.init(text: text)
        self.url = url
        known = data
    }

    /// The file's text, with every edit made so far.
    public var text: String { document.text }

    /// Everything the file sets, as the engine reads it: tables are `[String: Any]`, arrays of tables and arrays are
    /// `[Any]`, and the leaves are `String`, `Int`, `Double` and `Bool`.
    public var values: [String: Any] { document.values }

    /// The value at `address`, in the shapes `values` gives, or nil when the file has nothing there.
    public func value(at address: Address) -> Any? {
        find(address)?.place.plain
    }
}

// MARK: - Finding

extension SceneFile {
    /// What the file holds at an address: a table, an array of tables, or a value as written.
    enum Place {
        case table(TOML.Table)
        case tables(TOML.TableArray)
        case value(TOML.Value)

        var plain: Any {
            switch self {
            case .table(let t): return t.plain
            case .tables(let a): return a.items.map { $0.plain as Any }
            case .value(let v): return v.plain
            }
        }
    }

    /// What holds it.
    enum Owner {
        case root
        /// A key of a table.
        case slot(TOML.Table, String)
        /// A key and its value on a line of the document: the statement.
        case statement(Int)
        /// An entry of an array of tables.
        case entry(TOML.TableArray, Int)
        /// An element of an array value.
        case element(TOML.Value, Int)
        /// An entry of an inline table.
        case field(TOML.Value, Int)
    }

    struct Found {
        var place: Place
        var owner: Owner
        /// The tables walked through, root first, each with the number of the address's steps that reach it.
        var tables: [(table: TOML.Table, depth: Int)]
        /// Inside a dotted key of an inline table (`{ from.x = 3 }`), where only a value can be set.
        var dotted = false
        /// The place is a dotted key's table made up for reading (`from` of `{ from.x = 3 }`): it has no text of its own.
        var synthetic = false
    }

    /// The keys of the table or inline table at `address`, in the order they are written; nil where there is none.
    public func keys(at address: Address) -> [String]? {
        guard let found = find(address) else { return nil }
        switch found.place {
        case .table(let t): return t.order
        case .value(let v):
            guard case .table(let entries) = v.kind else { return nil }
            var out: [String] = []
            for e in entries where !out.contains(e.keys[0]) { out.append(e.keys[0]) }
            return out
        case .tables: return nil
        }
    }

    func find(_ address: Address) -> Found? {
        var here = Found(place: .table(document.root), owner: .root, tables: [(document.root, 0)])
        for (n, step) in address.steps.enumerated() {
            here.synthetic = false
            switch (here.place, step) {
            case (.table(let t), .key(let k)):
                switch t.slots[k] {
                case .table(let s)?: here.place = .table(s); here.owner = .slot(t, k); here.tables.append((s, n + 1))
                case .tables(let a)?: here.place = .tables(a); here.owner = .slot(t, k)
                case .value(let v, let i)?: here.place = .value(v); here.owner = .statement(i)
                case nil: return nil
                }
            case (.tables(let a), .index(let i)):
                guard a.items.indices.contains(i) else { return nil }
                here.place = .table(a.items[i]); here.owner = .entry(a, i); here.tables.append((a.items[i], n + 1))
            case (.value(let v), .index(let i)):
                guard case .array(let items) = v.kind, items.indices.contains(i) else { return nil }
                here.place = .value(items[i]); here.owner = .element(v, i)
            case (.value(let v), .key(let k)):
                guard case .table(let entries) = v.kind, let j = entries.lastIndex(where: { $0.keys.first == k }) else { return nil }
                if entries[j].keys.count == 1 {
                    here.place = .value(entries[j].value); here.owner = .field(v, j)
                } else {
                    // A dotted key in an inline table: the rest of its keys make a table of their own.
                    let rest = entries.filter { $0.keys.first == k && $0.keys.count > 1 }
                    let inner = rest.map { TOML.Entry(keys: Array($0.keys.dropFirst()), keySpan: $0.keySpan, value: $0.value) }
                    var plain: [String: Any] = [:]
                    for e in inner { Self.place(e.value.plain, e.keys[...], in: &plain) }
                    let span = rest[0].keySpan.lowerBound..<rest[rest.count - 1].value.span.upperBound
                    here.place = .value(TOML.Value(kind: .table(inner), span: span, line: rest[0].value.line, plain: plain))
                    here.owner = .field(v, j)
                    here.dotted = true
                    here.synthetic = true
                }
            default:
                return nil
            }
        }
        return here
    }

    private static func place(_ v: Any, _ keys: ArraySlice<String>, in d: inout [String: Any]) {
        let k = keys[keys.startIndex]
        if keys.count == 1 { d[k] = v; return }
        var inner = d[k] as? [String: Any] ?? [:]
        place(v, keys.dropFirst(), in: &inner)
        d[k] = inner
    }
}

// MARK: - The text

extension SceneFile {
    var chars: [Character] { document.chars }

    static func isLineEnd(_ c: Character) -> Bool { c == "\n" || c == "\r\n" }
    static func isSpace(_ c: Character) -> Bool { c == " " || c == "\t" }

    /// The first character of the line `i` is on.
    func lineStart(_ i: Int) -> Int {
        var j = min(i, chars.count)
        while j > 0, !Self.isLineEnd(chars[j - 1]) { j -= 1 }
        return j
    }

    /// Past the line end of the line `i` is on, or the end of the file.
    func lineEnd(_ i: Int) -> Int {
        var j = i
        while j < chars.count, !Self.isLineEnd(chars[j]) { j += 1 }
        return min(j + 1, chars.count)
    }

    func column(_ i: Int) -> Int { i - lineStart(i) }

    /// Whether the line starting at `i` holds nothing but space.
    func isBlankLine(_ i: Int) -> Bool {
        guard i < chars.count else { return false }
        var j = i
        while j < chars.count, !Self.isLineEnd(chars[j]) {
            if !Self.isSpace(chars[j]) && chars[j] != "\r" { return false }
            j += 1
        }
        return true
    }

    /// Whether the line starting at `i` is a comment and nothing else.
    func isCommentLine(_ i: Int) -> Bool {
        var j = i
        while j < chars.count, Self.isSpace(chars[j]) { j += 1 }
        return j < chars.count && chars[j] == "#"
    }

    /// Whether a value stands on a line of its own (in an array written one element to a line): nothing but space
    /// before it, and after it only a comma, a comment and the line end.
    func standsAlone(_ v: TOML.Value) -> Bool {
        let start = lineStart(v.span.lowerBound)
        guard chars[start..<v.span.lowerBound].allSatisfy(Self.isSpace) else { return false }
        var j = v.span.upperBound
        while j < chars.count, Self.isSpace(chars[j]) { j += 1 }
        if j < chars.count, chars[j] == "," { j += 1 }
        while j < chars.count, Self.isSpace(chars[j]) { j += 1 }
        return j == chars.count || chars[j] == "#" || Self.isLineEnd(chars[j]) || chars[j] == "\r"
    }

    /// A line to put at `at`, the first character of a line or the end of the file; at the end of a file that does
    /// not end its last line, the line goes on a line of its own and the file still does not end it.
    func lineInsertion(_ line: String, at: Int) -> (Range<Int>, String) {
        if at == chars.count, at > 0, !Self.isLineEnd(chars[at - 1]) {
            return (at..<at, "\n" + line.dropLast())
        }
        return (at..<at, line)
    }

    /// The edits made, and the file read again; an edit that would not read back is refused and changes nothing.
    mutating func apply(_ edits: [(Range<Int>, String)], _ address: Address) throws {
        var out = document.chars
        for (r, s) in edits.sorted(by: { $0.0.lowerBound > $1.0.lowerBound }) { out.replaceSubrange(r, with: Array(s)) }
        do { document = try TOML.read(String(out)) }
        catch { throw LivenError("`\(address)`: the edit would leave a file that does not read (\(error))") }
    }

    /// A value's text replaced, keeping the column of a trailing comment on its line while the line still fits
    /// before it with a space to spare, and otherwise putting the comment one space after the value.
    func replacing(_ r: Range<Int>, with s: String) -> (Range<Int>, String) {
        guard !s.contains(where: Self.isLineEnd) else { return (r, s) }
        let end = lineEnd(r.upperBound)
        guard let c = document.statements.lazy.compactMap(\.comment).first(where: { $0.lowerBound >= r.upperBound && $0.lowerBound < end })
        else { return (r, s) }
        var gap = c.lowerBound
        while gap > r.upperBound, Self.isSpace(chars[gap - 1]) { gap -= 1 }
        let between = String(chars[r.upperBound..<gap])
        let codeEnd = column(r.lowerBound) + s.count + between.count
        let pad = max(column(c.lowerBound) - codeEnd, 1)
        return (r.lowerBound..<c.lowerBound, s + between + String(repeating: " ", count: pad))
    }
}

// MARK: - Writing values

extension SceneFile {
    static func write(_ v: Any) throws -> String {
        switch v {
        case let b as Bool where type(of: v) == Bool.self: return b ? "true" : "false"
        case let n as Int where type(of: v) == Int.self: return String(n)
        case let x as Double: return try write(number: x)
        case let x as CGFloat: return try write(number: Double(x))
        case let x as Float: return try write(number: Double(x))
        case let s as String: return writeString(s)
        // An empty array of any element type casts to `[(String, Any)]`, so only a value of that very type is a table.
        case let t as [(String, Any)] where !t.isEmpty || type(of: v) == [(String, Any)].self: return try writeTable(t)
        case let t as KeyValuePairs<String, Any>: return try writeTable(t.map { ($0.key, $0.value) })
        case let t as [String: Any]: return try writeTable(t.keys.sorted().map { ($0, t[$0]!) })
        case let a as [Any]: return "[" + (try a.map(write)).joined(separator: ", ") + "]"
        default: throw LivenError("a \(type(of: v)) cannot be written in a movie file")
        }
    }

    static func write(number x: Double) throws -> String {
        guard x.isFinite else { throw LivenError("\(x) cannot be written in a movie file") }
        if x == x.rounded(), abs(x) < 1e15 { return String(Int(x)) }
        return "\(x)"
    }

    /// A string as a multi-line basic string, `"""` and a line end, then its lines: only a `\` and a run of three
    /// quotes are escaped, so its text reads as it was written.
    static func writeLines(_ s: String) -> String {
        "\"\"\"\n" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"\"\"", with: "\"\"\\\"") + "\"\"\""
    }

    static func writeString(_ s: String) -> String {
        var out = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case _ where u.value < 0x20 || u.value == 0x7f: out += String(format: "\\u%04X", u.value)
            default: out.unicodeScalars.append(u)
            }
        }
        return out + "\""
    }

    static func writeKey(_ k: String) -> String {
        let bare = !k.isEmpty && k.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        return bare ? k : writeString(k)
    }

    static func writeTable(_ pairs: [(String, Any)]) throws -> String {
        if pairs.isEmpty { return "{}" }
        return "{ " + (try pairs.map { "\(writeKey($0.0)) = \(try write($0.1))" }).joined(separator: ", ") + " }"
    }

    /// Equal values of equal kinds: an `Int` is not a `Double` that happens to be whole.
    static func same(_ a: Any, _ b: Any) -> Bool {
        switch (a, b) {
        case let (x as [String: Any], y as [String: Any]):
            return x.keys.sorted() == y.keys.sorted() && x.allSatisfy { same($0.value, y[$0.key]!) }
        case let (x as [Any], y as [Any]):
            return x.count == y.count && zip(x, y).allSatisfy { same($0, $1) }
        case let (x as Bool, y as Bool) where type(of: a) == Bool.self && type(of: b) == Bool.self: return x == y
        case let (x as Int, y as Int) where type(of: a) == Int.self && type(of: b) == Int.self: return x == y
        case let (x as Double, y as Double) where type(of: a) == Double.self && type(of: b) == Double.self: return x == y
        case let (x as String, y as String): return x == y
        default: return false
        }
    }

    /// What `text`, written as a value, reads back as.
    static func readBack(_ text: String) throws -> Any {
        try TOML.read("x = " + text).values["x"]!
    }

    /// A value going in, in the shapes `values` gives: so a `1.0` set where the file says `1.0` is the value it already
    /// is, though it would be written `1`.
    static func plain(_ v: Any) -> Any {
        switch v {
        case let b as Bool where type(of: v) == Bool.self: return b
        case let n as Int where type(of: v) == Int.self: return n
        case let x as Double: return x
        case let x as CGFloat: return Double(x)
        case let x as Float: return Double(x)
        case let s as String: return s
        case let t as [(String, Any)] where !t.isEmpty || type(of: v) == [(String, Any)].self:
            return Dictionary(t.map { ($0.0, plain($0.1)) }, uniquingKeysWith: { $1 })
        case let t as KeyValuePairs<String, Any>: return Dictionary(t.map { ($0.key, plain($0.value)) }, uniquingKeysWith: { $1 })
        case let t as [String: Any]: return t.mapValues(plain)
        case let a as [Any]: return a.map(plain)
        default: return v
        }
    }
}

// MARK: - Edits

extension SceneFile {
    func refuse(_ address: Address, _ why: String) -> LivenError { LivenError("`\(address)`: \(why)") }

    /// Sets the value at `address`. Only that value's characters change; inside an inline table or an array its
    /// neighbors keep theirs, and a value set to what it already is changes nothing. A key the table does not have
    /// is added: to a table as a new line after its last key line (before the blank lines and comments that end it),
    /// to an inline table as `, key = value` before the `}`. A key of a top-level table the file does not have
    /// (`beats.plug` in a file with no `[beats]`) starts that table, under a header of its own above the file's first
    /// table and its note, with a blank line after it; or at the end, for a file that has no table.
    public mutating func set(_ value: Any, at address: Address) throws {
        var written = try Self.write(value)
        if let found = find(address) {
            guard case .value(let v) = found.place, !found.synthetic else { throw refuse(address, "is a table; set its keys one by one") }
            // A string written over lines between `"""` keeps that form, a `bingo` block's lines staying lines.
            if let s = value as? String {
                if chars[v.span].starts(with: "\"\"\"") { written = Self.writeLines(s) }
                if chars[v.span].starts(with: "'''"), !s.contains("'''") { written = "'''\n" + s + "'''" }
            }
            if Self.same(try Self.readBack(written), v.plain) || Self.same(Self.plain(value), v.plain) { return }
            try apply([replacing(v.span, with: written)], address)
            return
        }
        guard case .key(let key)? = address.steps.last else { throw refuse(address, "there is no element there (insert one)") }
        let parentAddress = Address(Array(address.steps.dropLast()))
        guard let parent = find(parentAddress) else {
            guard parentAddress.steps.count == 1, case .key(let table) = parentAddress.steps[0] else {
                throw refuse(address, "the file has no `\(parentAddress)` to set it in")
            }
            try apply([newTable("[\(Self.writeKey(table))]\n\(Self.writeKey(key)) = \(written)\n")], address)
            return
        }
        switch parent.place {
        case .value(let v):
            guard case .table(let entries) = v.kind, !parent.dotted else { throw refuse(address, "`\(parentAddress)` is not a table") }
            let pair = "\(Self.writeKey(key)) = \(written)"
            if let last = entries.last {
                let end = last.value.span.upperBound
                try apply([(end..<end, ", " + pair)], address)
            } else {
                try apply([(v.span, "{ \(pair) }")], address)
            }
        case .tables:
            throw refuse(address, "`\(parentAddress)` is an array of tables: name an entry, `\(parentAddress)[0]`")
        case .table:
            // The key goes in the nearest table with a header of its own (or the root), dotted from there if need be.
            guard let (home, depth) = parent.tables.last(where: { $0.table.header != nil || $0.depth == 0 }) else { throw refuse(address, "no table") }
            let between = parentAddress.steps[depth...].map { step -> String in
                if case .key(let k) = step { return Self.writeKey(k) }
                return ""
            }
            let keys = (between + [Self.writeKey(key)]).joined(separator: ".")
            try apply([addLine("\(keys) = \(written)", to: home)], address)
        }
    }

    /// The statements of the table a header opens, or of the root: up to the next header.
    func body(of table: TOML.Table) -> (header: Int?, statements: Range<Int>) {
        let s = document.statements
        let from = table.header.map { $0 + 1 } ?? 0
        var to = from
        while to < s.count, case .pair = s[to].kind { to += 1 }
        return (table.header, from..<to)
    }

    /// A key line put after the table's last key line, at that line's indent.
    func addLine(_ line: String, to table: TOML.Table) -> (Range<Int>, String) {
        let (header, statements) = body(of: table)
        let s = document.statements
        if let last = statements.last {
            let indent = String(chars[s[last].lineStart..<s[last].span.lowerBound])
            return lineInsertion(indent + line + "\n", at: s[last].lineEnd)
        }
        if let h = header { return lineInsertion(line + "\n", at: s[h].lineEnd) }
        // A root with no keys: they go above the first table and its note, with a blank line after them.
        guard let first = s.first else { return lineInsertion(line + "\n", at: chars.count) }
        let at = noteStart(first.lineStart)
        return (at..<at, line + "\n\n")
    }

    /// A new table's lines, header and keys: above the file's first table and its note, with a blank line after
    /// them; or, in a file with no table, at its end after a blank line.
    func newTable(_ lines: String) -> (Range<Int>, String) {
        let s = document.statements
        if let first = s.first(where: { if case .header = $0.kind { return true } else { return false } }) {
            let at = noteStart(first.lineStart)
            return (at..<at, lines + "\n")
        }
        let at = chars.count
        if at == 0 { return (at..<at, lines) }
        if !Self.isLineEnd(chars[at - 1]) { return (at..<at, "\n\n" + lines.dropLast()) }
        return (at..<at, (isBlankLine(lineStart(at - 1)) ? "" : "\n") + lines)
    }

    /// Renames the key at `address` in place: only the key's characters change, so its line keeps its place in the
    /// table, its value and its trailing comment. The key of a key line or of an inline table's entry is renamed; a
    /// dotted key, a table under a header and an element are refused, as is a name the table already has.
    public mutating func rename(at address: Address, to name: String) throws {
        guard let found = find(address) else { throw refuse(address, "the file has nothing there") }
        guard case .key(let old)? = address.steps.last else { throw refuse(address, "is an element; it has no key to rename") }
        if name == old { return }
        let sibling = Address(Array(address.steps.dropLast()) + [.key(name)])
        if find(sibling) != nil { throw refuse(address, "there is a `\(sibling)` already") }
        let span: Range<Int>
        switch found.owner {
        case .statement(let i):
            guard case .pair(let keys, let keySpan, _) = document.statements[i].kind, keys.count == 1, !found.dotted else {
                throw refuse(address, "is written as part of a dotted key; rename it in the text")
            }
            span = keySpan
        case .field(let table, let j):
            guard !found.dotted, case .table(let entries) = table.kind, entries[j].keys.count == 1 else {
                throw refuse(address, "is written as part of a dotted key; rename it in the text")
            }
            span = entries[j].keySpan
        default:
            throw refuse(address, "is a table; rename it in the text")
        }
        // A key's span runs on over the space before its `=`.
        var end = span.upperBound
        while end > span.lowerBound, Self.isSpace(chars[end - 1]) { end -= 1 }
        try apply([(span.lowerBound..<end, Self.writeKey(name))], address)
    }

    /// Renames the key at `address` wherever the file writes it: its own key line or inline table entry, as
    /// `rename(at:to:)` does, or else every table header and dotted key whose path runs through it, so a table
    /// written as `[group.cable]`, `[group.cable.move]` and `group.cable.at = …` is renamed in all three. Only the
    /// keys' characters change. Refused for an address with an element in it, for a name the table already has,
    /// and for a key written inside an inline table in a way none of these reach.
    public mutating func renameEverywhere(at address: Address, to name: String) throws {
        var path: [String] = []
        for step in address.steps {
            guard case .key(let k) = step else { throw refuse(address, "runs through an element; rename it in the text") }
            path.append(k)
        }
        guard let old = path.last, value(at: address) != nil else { throw refuse(address, "the file has nothing there") }
        if name == old { return }
        let sibling = Address(Array(address.steps.dropLast()) + [.key(name)])
        if value(at: sibling) != nil { throw refuse(address, "there is a `\(sibling)` already") }
        if (try? rename(at: address, to: name)) != nil { return }

        let depth = path.count
        var edits: [(Range<Int>, String)] = []
        var table: [String] = []
        for s in document.statements {
            switch s.kind {
            case .header(let array, let keys):
                table = keys
                guard keys.count >= depth, Array(keys.prefix(depth)) == path else { continue }
                var renamed = keys
                renamed[depth - 1] = name
                let written = renamed.map(Self.writeKey).joined(separator: ".")
                edits.append((s.span, array ? "[[\(written)]]" : "[\(written)]"))
            case .pair(let keys, let keySpan, _):
                let full = table + keys
                guard table.count < depth, full.count >= depth, Array(full.prefix(depth)) == path else { continue }
                var renamed = keys
                renamed[depth - 1 - table.count] = name
                // A key's span runs on over the space before its `=`.
                var end = keySpan.upperBound
                while end > keySpan.lowerBound, Self.isSpace(chars[end - 1]) { end -= 1 }
                edits.append((keySpan.lowerBound..<end, renamed.map(Self.writeKey).joined(separator: ".")))
            }
        }
        let before = self
        do {
            guard !edits.isEmpty else { throw refuse(address, "is written inside an inline table; rename it in the text") }
            try apply(edits, address)
            guard value(at: address) == nil, value(at: sibling) != nil else { throw refuse(address, "is written in a way a rename cannot reach; rename it in the text") }
        } catch {
            self = before
            throw error
        }
    }

    /// The whole text replaced by `text`, which must read; the file it was read from is kept, so a `save()` is still
    /// guarded by the bytes read or last written there. This is how an undo puts back a text it took away.
    public mutating func setText(_ text: String) throws {
        if text == self.text { return }
        do { document = try TOML.read(text) }
        catch { throw LivenError("the text would leave a file that does not read (\(error))") }
    }

    /// Removes the key or the element at `address`: a key line with its trailing comment; an element of a one-line
    /// array or an entry of an inline table with its separating comma; an element on its own line with its line.
    /// An entry of an array of tables is deleted with its note, as `delete(at:)` does.
    /// A table under a header of its own is removed only once it has no keys left: its header goes, with its note.
    public mutating func remove(at address: Address) throws {
        guard let found = find(address) else { throw refuse(address, "the file has nothing there") }
        switch found.owner {
        case .statement(let i):
            let st = document.statements[i]
            try apply([(st.lineStart..<st.lineEnd, "")], address)
        case .entry:
            try delete(at: address)
        case .element(let array, let i):
            guard !found.dotted, case .array(let items) = array.kind else { throw refuse(address, "cannot be removed") }
            if standsAlone(items[i]) {
                let start = lineStart(items[i].span.lowerBound)
                try apply([(start..<lineEnd(items[i].span.upperBound), "")], address)
            } else {
                try apply([separated(i, of: items.map(\.span), in: array, empty: "[]")], address)
            }
        case .field(let table, let i):
            guard !found.dotted, case .table(let entries) = table.kind else { throw refuse(address, "is inside a dotted key; set it, or remove the whole key") }
            try apply([separated(i, of: entries.map { $0.keySpan.lowerBound..<$0.value.span.upperBound }, in: table, empty: "{}")], address)
        case .slot:
            guard case .table(let table) = found.place, let header = table.header, table.slots.isEmpty else {
                throw refuse(address, "is a table; remove its keys, or delete an entry of an array of tables")
            }
            try apply([(cut(header), "")], address)
        case .root:
            throw refuse(address, "is a table; remove its keys, or delete an entry of an array of tables")
        }
    }

    /// The span that removes item `i` of a one-line list with the comma that separates it from a neighbor.
    func separated(_ i: Int, of spans: [Range<Int>], in whole: TOML.Value, empty: String) -> (Range<Int>, String) {
        if spans.count == 1 { return (whole.span, empty) }
        if i < spans.count - 1 { return (spans[i].lowerBound..<spans[i + 1].lowerBound, "") }
        return (spans[i - 1].upperBound..<spans[i].upperBound, "")
    }

    /// Inserts `value` as element `index` of the array at `address`, written the way the array is: on its one line,
    /// or on a line of its own with its neighbors' indent and trailing comma.
    public mutating func insert(_ value: Any, at index: Int, in address: Address) throws {
        guard let found = find(address), case .value(let array) = found.place, case .array(let items) = array.kind else {
            throw refuse(address, "is not an array")
        }
        guard (0...items.count).contains(index) else { throw refuse(address, "has \(items.count) elements; there is no place \(index)") }
        let written = try Self.write(value)
        guard let last = items.last else {
            try apply([(array.span, "[\(written)]")], address)
            return
        }
        if standsAlone(items[0]) {
            let neighbor = items[min(index, items.count - 1)]
            let indent = String(chars[lineStart(neighbor.span.lowerBound)..<neighbor.span.lowerBound])
            if index < items.count {
                let at = lineStart(items[index].span.lowerBound)
                try apply([(at..<at, indent + written + ",\n")], address)
            } else {
                var j = last.span.upperBound
                while j < chars.count, Self.isSpace(chars[j]) { j += 1 }
                let comma = j < chars.count && chars[j] == ","
                var edits = [lineInsertion(indent + written + (comma ? "," : "") + "\n", at: lineEnd(last.span.upperBound))]
                if !comma { edits.append((last.span.upperBound..<last.span.upperBound, ",")) }
                try apply(edits, address)
            }
        } else if index < items.count {
            let at = items[index].span.lowerBound
            try apply([(at..<at, written + ", ")], address)
        } else {
            let at = last.span.upperBound
            try apply([(at..<at, ", " + written)], address)
        }
    }

    /// Makes the lone inline table at `address` the first of a list: `move = { … }` becomes `move = [{ … }]`, the
    /// table's own characters untouched and a trailing comment on its line kept, so that `insert` can put a second
    /// after it. A value that is a list already is left as it is. A table written under a header of its own, or as
    /// dotted keys, has no one value to wrap and is refused.
    public mutating func wrap(at address: Address) throws {
        guard let found = find(address) else { throw refuse(address, "the file has nothing there") }
        guard case .value(let v) = found.place, !found.synthetic, !found.dotted else {
            throw refuse(address, "is not written as `{ … }`, so it cannot be made a list; add a second in the text")
        }
        switch v.kind {
        case .array: return
        case .table: try apply([replacing(v.span, with: "[" + String(chars[v.span]) + "]")], address)
        default: throw refuse(address, "is not a table")
        }
    }

    /// Appends an entry to the array of tables at `address` (a new `[[shape]]`), with its keys in the order given,
    /// after the array's last entry and a blank line; an array the file does not have yet starts at its end, or,
    /// where it is a table's (`[[shot.<name>.shape]]`), after that table's section, so the table stays in one piece.
    public mutating func append(_ pairs: [(String, Any)], to address: Address) throws {
        var keys: [String] = []
        for step in address.steps {
            guard case .key(let k) = step else { throw refuse(address, "an array of tables is named by keys alone") }
            keys.append(Self.writeKey(k))
        }
        let block = "[[\(keys.joined(separator: "."))]]\n" + (try pairs.map { "\(Self.writeKey($0.0)) = \(try Self.write($0.1))\n" }).joined()
        var at = chars.count
        if let found = find(address) {
            guard case .tables(let a) = found.place, let h = a.items.last?.header else { throw refuse(address, "is not an array of tables") }
            at = extent(h).upperBound
        } else if address.steps.count > 1, let whole = try? section(of: Address(Array(address.steps.dropLast()))) {
            at = whole.range.upperBound
        }
        if at > 0, !Self.isLineEnd(chars[at - 1]) {
            try apply([(at..<at, "\n\n" + block.dropLast())], address)
        } else {
            try apply([(at..<at, at == 0 ? block : "\n" + block)], address)
        }
    }

    /// Deletes the entry of an array of tables at `address` (`shape[3]`) with its note, and the blank lines that
    /// separated it from what follows.
    public mutating func delete(at address: Address) throws {
        let (_, i, a) = try entry(address)
        try apply([(cut(a.items[i].header!), "")], address)
    }

    /// Moves the entry of an array of tables at `address` to place `index` of that array, note and all, so that it
    /// draws in that place.
    public mutating func move(_ address: Address, to index: Int) throws {
        let (_, i, a) = try entry(address)
        guard a.items.indices.contains(index) else { throw refuse(address, "the array has \(a.items.count) entries; there is no place \(index)") }
        if index == i { return }
        let source = a.items[i].header!
        let body = noteStart(document.statements[source].lineStart)..<extent(source).upperBound
        var chunk = String(chars[body])
        if !chunk.hasSuffix("\n") { chunk += "\n" }
        var edits = [(cut(source), "")]
        if index < i || index < a.items.count - 1 {
            let before = a.items[index < i ? index : index + 1].header!
            let at = noteStart(document.statements[before].lineStart)
            edits.append((at..<at, chunk + "\n"))
        } else {
            let at = extent(a.items[a.items.count - 1].header!).upperBound
            let lead = at > 0 && !Self.isLineEnd(chars[at - 1]) ? "\n\n" : "\n"
            edits.append((at..<at, lead + chunk))
        }
        try apply(edits, address)
    }

    /// Appends a copy of the entry of an array of tables at `address`, note and all, as the array's last entry, so
    /// that it draws over everything: the text of the copy is the entry's own, character for character.
    public mutating func duplicate(_ address: Address) throws {
        let (_, i, a) = try entry(address)
        let source = a.items[i].header!
        let body = noteStart(document.statements[source].lineStart)..<extent(source).upperBound
        var chunk = String(chars[body])
        if !chunk.hasSuffix("\n") { chunk += "\n" }
        let at = extent(a.items[a.items.count - 1].header!).upperBound
        // An extent ends before its last line's break when that break ends the file: the copy goes before it.
        if at > 0, !Self.isLineEnd(chars[at - 1]) {
            try apply([(at..<at, "\n\n" + chunk.dropLast())], address)
        } else {
            try apply([(at..<at, "\n" + chunk)], address)
        }
    }

    /// The characters of the one value at `address`, as written; nil for a table under a header of its own, a
    /// dotted key's table, or nothing.
    func valueText(at address: Address) -> String? {
        guard let found = find(address), case .value(let v) = found.place, !found.synthetic, !found.dotted else { return nil }
        return String(chars[v.span])
    }

    /// The text of the table at `address` as written, with its note: an entry of an array of tables (`shape[3]`)
    /// or a table under a header of its own (`template.line`), from the first comment line directly above its
    /// header to the end of its last key line, the tables under it included, and ending in a line break. Nil for
    /// anything else. It is what `duplicate` copies, for a caller that writes the entry into another file.
    public func written(at address: Address) -> String? {
        guard let found = find(address) else { return nil }
        let header: Int
        switch (found.owner, found.place) {
        case (.entry(let a, let i), _):
            guard let h = a.items[i].header else { return nil }
            header = h
        case (_, .table(let t)):
            guard let h = t.header else { return nil }
            header = h
        default:
            return nil
        }
        let text = String(chars[noteStart(document.statements[header].lineStart)..<extent(header).upperBound])
        return text.hasSuffix("\n") ? text : text + "\n"
    }

    func entry(_ address: Address) throws -> (Found, Int, TOML.TableArray) {
        guard let found = find(address), case .entry(let a, let i) = found.owner, a.items[i].header != nil else {
            throw refuse(address, "is not an entry of an array of tables")
        }
        return (found, i, a)
    }

    /// The characters of an entry of an array of tables, from its header to the end of its last key line, the
    /// tables under it (`[shape.fly]`) included.
    func extent(_ header: Int) -> Range<Int> {
        let s = document.statements
        guard case .header(_, let keys) = s[header].kind else { return s[header].span }
        var last = header
        var j = header + 1
        while j < s.count {
            if case .header(let array, let k) = s[j].kind, !(k.count > keys.count && Array(k.prefix(keys.count)) == keys) || (array && k == keys) { break }
            last = j
            j += 1
        }
        return s[header].lineStart..<s[last].lineEnd
    }

    /// What deleting an entry removes: its note, its extent, and the blank lines after it — or, at the end of the
    /// file, the blank lines before it.
    func cut(_ header: Int) -> Range<Int> {
        let start = noteStart(document.statements[header].lineStart)
        var end = extent(header).upperBound
        while isBlankLine(end) { end = lineEnd(end) }
        if end < chars.count { return start..<end }
        var from = start
        while from > 0, isBlankLine(lineStart(from - 1)) { from = lineStart(from - 1) }
        return from..<end
    }

    /// The first line of the run of comment lines directly above the line at `start`, or `start` if there is none.
    func noteStart(_ start: Int) -> Int {
        var at = start
        while at > 0 {
            let above = lineStart(at - 1)
            guard isCommentLine(above) else { break }
            at = above
        }
        return at
    }
}

// MARK: - A table's section

extension SceneFile {
    /// A table's section: the note above its first header, its header and key lines, and every table and array of
    /// tables whose path runs through it (`[shot.open]`, `[[shot.open.shape]]`, `[shot.open.group.title]`).
    struct Section {
        /// From the first line of the note to past the last key line's line end.
        var range: Range<Int>
    }

    /// The section of the table at `address`, which is named by keys alone. Refused where the file has nothing
    /// there, where it is not a table under a header (an inline table, an array of tables, a value), where a dotted
    /// key of another table writes into it, and where its statements are not together in the file.
    func section(of address: Address) throws -> Section {
        var path: [String] = []
        for step in address.steps {
            guard case .key(let k) = step else { throw refuse(address, "a table is named by keys alone") }
            path.append(k)
        }
        guard !path.isEmpty, let found = find(address) else { throw refuse(address, "the file has nothing there") }
        switch found.place {
        case .table: break
        case .tables: throw refuse(address, "is an array of tables, not a table")
        case .value(let v):
            if case .table = v.kind { throw refuse(address, "is written as an inline table: edit it in the text") }
            throw refuse(address, "is not a table")
        }
        if found.dotted || found.synthetic { throw refuse(address, "is written as an inline table: edit it in the text") }
        let s = document.statements
        func under(_ keys: [String]) -> Bool { keys.count >= path.count && Array(keys.prefix(path.count)) == path }
        var headers: [Int] = []
        var table: [String] = []
        for (i, statement) in s.enumerated() {
            switch statement.kind {
            case .header(_, let keys):
                table = keys
                if under(keys) { headers.append(i) }
            case .pair(let keys, _, _):
                // A key line of a table above it that reaches into it: `shot.open.kind = "graphic"`.
                if table.count < path.count, under(table + keys) {
                    throw refuse(address, "is written by dotted keys: edit it in the text")
                }
            }
        }
        guard let first = headers.first else { throw refuse(address, "is written as an inline table: edit it in the text") }
        var last = first
        while last + 1 < s.count {
            if case .header(_, let keys) = s[last + 1].kind, !under(keys) { break }
            last += 1
        }
        guard headers.allSatisfy({ $0 <= last }) else {
            throw refuse(address, "is written in more than one place: move it in the text")
        }
        return Section(range: noteStart(s[first].lineStart)..<s[last].lineEnd)
    }

    /// Whether nothing but blank lines stands between `a` and `b`, two places in the text.
    private func onlyBlank(_ a: Int, _ b: Int) -> Bool {
        guard a <= b else { return false }
        var at = a
        while at < b {
            guard isBlankLine(at) else { return false }
            at = lineEnd(at)
        }
        return true
    }

    /// What taking a section out removes: its lines and the blank lines after it; or, at the end of the file, the
    /// blank lines before it, and the line break before those where the file did not end its last line, so that it
    /// still does not.
    private func cut(_ section: Section) -> Range<Int> {
        let start = section.range.lowerBound
        var end = section.range.upperBound
        while isBlankLine(end) { end = lineEnd(end) }
        if end < chars.count { return start..<end }
        var from = start
        while from > 0, isBlankLine(lineStart(from - 1)) { from = lineStart(from - 1) }
        if from > 0, !Self.isLineEnd(chars[end - 1]) { from -= 1 }
        return from..<end
    }

    /// A section's lines, ending in a line break.
    private func lines(of section: Section) -> String {
        let text = String(chars[section.range])
        return text.hasSuffix("\n") ? text : text + "\n"
    }

    /// `lines`, which end in a line break, put at `at`, past the end of a section's last line: after one blank
    /// line, with one before what follows, none doubled, and a file that does not end its last line still not.
    private func placed(_ lines: String, after at: Int) -> (Range<Int>, String) {
        if at == 0 { return (at..<at, lines) }
        if !Self.isLineEnd(chars[at - 1]) { return (at..<at, "\n\n" + lines.dropLast()) }
        if at == chars.count { return (at..<at, (isBlankLine(lineStart(at - 1)) ? "" : "\n") + lines) }
        return (at..<at, "\n" + lines + (isBlankLine(at) ? "" : "\n"))
    }

    /// `lines` put at `at`, the first line of a section's note: with one blank line after them, and one before
    /// where the line above is not blank.
    private func placed(_ lines: String, before at: Int) -> (Range<Int>, String) {
        let lead = at > 0 && !isBlankLine(lineStart(at - 1)) ? "\n" : ""
        return (at..<at, lead + lines + "\n")
    }

    /// Writes a new table `[<address>]` with its keys in the order given: after the section of the table `after`,
    /// or at the file's end with none, one blank line before it. Refused where the file has the address already.
    public mutating func insertTable(_ address: Address, pairs: [(String, Any)], after: Address?) throws {
        var keys: [String] = []
        for step in address.steps {
            guard case .key(let k) = step else { throw refuse(address, "a table is named by keys alone") }
            keys.append(Self.writeKey(k))
        }
        guard !keys.isEmpty else { throw refuse(address, "a table is named by keys alone") }
        if find(address) != nil { throw refuse(address, "the file has one already") }
        let at = try after.map { try section(of: $0).range.upperBound } ?? chars.count
        let block = "[\(keys.joined(separator: "."))]\n" + (try pairs.map { "\(Self.writeKey($0.0)) = \(try Self.write($0.1))\n" }).joined()
        let before = self
        do {
            try apply([placed(block, after: at)], address)
            guard case .table? = find(address)?.place else { throw refuse(address, "cannot be written as a table of its own there") }
        } catch {
            self = before
            throw error
        }
    }

    /// Removes the table at `address` whole: its section, with the note above it and the blank lines that
    /// separated it from what follows. Nothing else in the file changes.
    public mutating func removeTable(at address: Address) throws {
        try apply([(cut(try section(of: address)), "")], address)
    }

    /// Moves the table at `address`, its whole section and its note, to stand before the table `other`.
    public mutating func moveTable(at address: Address, before other: Address) throws {
        let (moved, target) = try sections(address, other)
        // Already there: only blank lines between its end and the other's start.
        if onlyBlank(moved.range.upperBound, target.range.lowerBound) { return }
        try apply([(cut(moved), ""), placed(lines(of: moved), before: target.range.lowerBound)], address)
    }

    /// Moves the table at `address`, its whole section and its note, to stand after the table `other`: how a
    /// table is moved to the end of its kind, where there is nothing to stand before.
    public mutating func moveTable(at address: Address, after other: Address) throws {
        let (moved, target) = try sections(address, other)
        if onlyBlank(target.range.upperBound, moved.range.lowerBound) { return }
        try apply([(cut(moved), ""), placed(lines(of: moved), after: target.range.upperBound)], address)
    }

    /// The sections of a table being moved and of the one it is moved beside, which must be two tables neither of
    /// which holds the other.
    private func sections(_ address: Address, _ other: Address) throws -> (Section, Section) {
        let a = address.steps, b = other.steps
        guard Array(a.prefix(b.count)) != b, Array(b.prefix(a.count)) != a else {
            throw refuse(address, "cannot be moved beside `\(other)`, which is itself or holds it or is held by it")
        }
        return (try section(of: address), try section(of: other))
    }
}

// MARK: - Notes

extension SceneFile {
    /// The note of the table at `address` (an entry of an array of tables, `shape[3]`, or a table with a header):
    /// the comment lines directly above its header, with no blank line between, and the header's own trailing
    /// comment, one line each, without their `#`. A comment set apart by a blank line belongs to no table.
    public func note(at address: Address) -> String? {
        guard let h = try? header(address) else { return nil }
        let lines = noteLines(h).map(Self.commentText) + (document.statements[h].comment.map { [Self.commentText(String(chars[$0]))] } ?? [])
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    /// Sets the note of the table at `address`; nil or an empty note removes it. A one-line note set where the
    /// note is the header's trailing comment stays one; any other is written as comment lines above the header.
    public mutating func setNote(_ note: String?, at address: Address) throws {
        let h = try header(address)
        let st = document.statements[h]
        let aboveStart = noteStart(st.lineStart)
        var edits: [(Range<Int>, String)] = []
        let trailing = st.comment.map { c -> Range<Int> in
            var gap = c.lowerBound
            while gap > st.span.upperBound, Self.isSpace(chars[gap - 1]) { gap -= 1 }
            return gap..<c.upperBound
        }
        let lines = (note ?? "").isEmpty ? [] : note!.components(separatedBy: "\n")
        func comment(_ line: String) -> String { line.isEmpty ? "#" : "# " + line }
        if lines.count == 1, aboveStart == st.lineStart, let c = st.comment {
            edits.append((c, comment(lines[0])))
        } else {
            let indent = String(chars[st.lineStart..<st.span.lowerBound])
            edits.append((aboveStart..<st.lineStart, lines.map { indent + comment($0) + "\n" }.joined()))
            if let t = trailing { edits.append((t, "")) }
        }
        try apply(edits, address)
    }

    func header(_ address: Address) throws -> Int {
        guard let found = find(address), case .table(let t) = found.place, let h = t.header else {
            throw refuse(address, "is not a table with a header of its own")
        }
        return h
    }

    func noteLines(_ header: Int) -> [String] {
        let start = document.statements[header].lineStart
        var at = noteStart(start)
        var lines: [String] = []
        while at < start {
            let end = lineEnd(at)
            lines.append(String(chars[at..<end]).trimmingCharacters(in: .newlines))
            at = end
        }
        return lines
    }

    static func commentText(_ line: String) -> String {
        var s = Substring(line.trimmingCharacters(in: .whitespaces))
        if s.hasPrefix("#") { s = s.dropFirst() }
        if s.hasPrefix(" ") { s = s.dropFirst() }
        return String(s)
    }
}

// MARK: - Saving

extension SceneFile {
    /// A save refused because the file on disk is not what this one read or last wrote: somebody else changed it.
    public struct ChangedOnDisk: Error, CustomStringConvertible {
        public let url: URL
        /// What the file holds now, or nil if it is gone (or is not UTF-8 text).
        public let text: String?

        public var description: String {
            text == nil ? "\(url.path) is gone or unreadable since it was read; nothing was saved"
                        : "\(url.path) changed on disk since it was read; nothing was saved"
        }
    }

    /// Writes the text to `url` (by default the file it was read from or last saved to), atomically, and only over
    /// the bytes this file read there or last wrote there; a file that holds anything else — or a file at a place
    /// this one never read — throws `ChangedOnDisk` with what is there, and nothing is written.
    public mutating func save(to url: URL? = nil) throws {
        guard let target = url ?? self.url else { throw LivenError("no file to save to: the movie was read from text") }
        let now = try? Data(contentsOf: target)
        let mine = self.url?.standardizedFileURL == target.standardizedFileURL ? known : nil
        guard now == mine else {
            throw ChangedOnDisk(url: target, text: now.flatMap { String(data: $0, encoding: .utf8) })
        }
        let data = Data(text.utf8)
        try data.write(to: target, options: .atomic)
        self.url = target
        known = data
    }
}

// MARK: - Addresses

extension SceneFile {
    /// Where a value is in a file: a path of keys and indices, from a table key down to a leaf. Its written form is
    /// `shape[3].fly.land`, `beats.plug`, `shape[0].move[1].dur`, `style.ground.pattern`; a key that is not bare
    /// (letters, digits, `_` and `-`) is written quoted, `palette."dark blue"`.
    public struct Address: Hashable, CustomStringConvertible, ExpressibleByStringLiteral {
        public enum Step: Hashable {
            case key(String)
            case index(Int)
        }

        public var steps: [Step]

        public init(_ steps: [Step]) { self.steps = steps }

        /// The address written as `text`, read at run time; a malformed one throws a `LivenError` naming it.
        public init(parsing text: String) throws {
            let s = Array(text)
            var i = 0
            var steps: [Step] = []
            func bad(_ why: String) -> LivenError { LivenError("`\(text)` is not an address: \(why)") }
            func bare(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "_" || c == "-" }
            while true {
                if i < s.count, s[i] == "\"" {
                    i += 1
                    var k = ""
                    while i < s.count, s[i] != "\"" {
                        if s[i] == "\\", i + 1 < s.count { i += 1 }
                        k.append(s[i])
                        i += 1
                    }
                    guard i < s.count else { throw bad("a quoted key is not closed") }
                    i += 1
                    steps.append(.key(k))
                } else {
                    var k = ""
                    while i < s.count, bare(s[i]) { k.append(s[i]); i += 1 }
                    guard !k.isEmpty else { throw bad("expected a key at character \(i + 1)") }
                    steps.append(.key(k))
                }
                while i < s.count, s[i] == "[" {
                    i += 1
                    var n = ""
                    while i < s.count, s[i].isASCII, s[i].isNumber { n.append(s[i]); i += 1 }
                    guard let index = Int(n), i < s.count, s[i] == "]" else { throw bad("an index is a whole number in `[` `]`") }
                    i += 1
                    steps.append(.index(index))
                }
                if i == s.count { break }
                guard s[i] == "." else { throw bad("unexpected `\(s[i])` at character \(i + 1)") }
                i += 1
            }
            self.steps = steps
        }

        /// For an address written in code: `"shape[3].fly.land"`. A malformed literal is a programming error.
        public init(stringLiteral text: String) {
            do { try self.init(parsing: text) } catch { preconditionFailure("\(error)") }
        }

        public var description: String {
            var out = ""
            for step in steps {
                switch step {
                case .index(let n):
                    out += "[\(n)]"
                case .key(let k):
                    if !out.isEmpty { out += "." }
                    out += SceneFile.writeKey(k)
                }
            }
            return out
        }
    }
}
