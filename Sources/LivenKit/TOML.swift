import Foundation

/// What is wrong with a TOML file, and on which line.
struct TOMLError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

/// The part of TOML a scene or a style is written in: tables, arrays of tables, dotted keys, basic and literal
/// strings, multi-line basic (`"""…"""`) and literal (`'''…'''`) strings, integers, floats, booleans, arrays (over
/// several lines if need be) and inline tables. No dates. The package's own reader, for a scene, a style and a cast member; it is internal, so a program that has
/// a TOML reader of its own can import this package beside it, and the public face of it is `SceneFile`.
///
/// It reads a file without losing anything: the characters it was read from, every statement with the span it was
/// written in, and the tables its values make with each value's place in the text. The text is kept whole, so the
/// file written back from it is the file read, byte for byte; comments, blank lines and spacing are whatever lies
/// between the spans.
enum TOML {
    /// The values of a file, as the engine reads them.
    static func parse(_ text: String) throws -> [String: Any] {
        try SceneFile(text: text).values
    }

    /// A value as it is written: what it is, its span in the file's characters, and the line it starts on.
    struct Value {
        indirect enum Kind {
            case string(String)
            case integer(Int)
            case float(Double)
            case bool(Bool)
            case array([Value])
            case table([Entry])
        }
        let kind: Kind
        let span: Range<Int>
        let line: Int
        /// The value as `TOML.parse` gives it.
        let plain: Any
    }

    /// One `key = value` of an inline table.
    struct Entry {
        let keys: [String]
        let keySpan: Range<Int>
        let value: Value
    }

    /// One line of the document that is not blank and not a comment: a table header or a key and its value (which may
    /// run over several lines).
    struct Statement {
        enum Kind {
            case header(array: Bool, keys: [String])
            case pair(keys: [String], keySpan: Range<Int>, value: Value)
        }
        let kind: Kind
        /// The line it starts on.
        let line: Int
        /// The first character of that line.
        let lineStart: Int
        /// From the `[` or the key to the `]` or the end of the value.
        let span: Range<Int>
        /// The trailing `# …`, without the line end.
        let comment: Range<Int>?
        /// Past the line end, or the end of the file.
        let lineEnd: Int
    }

    /// A table the document makes: by a header, by a dotted key, or the root.
    final class Table {
        var order: [String] = []
        var slots: [String: Slot] = [:]
        /// The statement whose header opened it, if a header did.
        var header: Int?

        func put(_ key: String, _ slot: Slot) {
            if slots[key] == nil { order.append(key) }
            slots[key] = slot
        }

        var plain: [String: Any] { slots.mapValues(\.plain) }
    }

    /// The entries of an array of tables, in file order.
    final class TableArray {
        var items: [Table] = []
    }

    /// What a key of a table holds.
    enum Slot {
        case table(Table)
        case tables(TableArray)
        /// A value, and the statement that set it.
        case value(Value, statement: Int)

        var plain: Any {
            switch self {
            case .table(let t): return t.plain
            case .tables(let a): return a.items.map { $0.plain as Any }
            case .value(let v, _): return v.plain
            }
        }
    }

    /// A parsed file.
    struct Document {
        let chars: [Character]
        let statements: [Statement]
        let root: Table

        var text: String { String(chars) }
        var values: [String: Any] { root.plain }
    }

    static func read(_ text: String) throws -> Document {
        var p = Reader(Array(text))
        return try p.document()
    }

    private struct Reader {
        let s: [Character]
        var i = 0
        var line = 1
        var statements: [Statement] = []

        init(_ s: [Character]) { self.s = s }

        var eof: Bool { i >= s.count }
        var peek: Character? { eof ? nil : s[i] }

        func fail(_ what: String) -> TOMLError { TOMLError("TOML, line \(line): \(what)") }

        func isLineEnd(_ c: Character) -> Bool { c == "\n" || c == "\r\n" }

        mutating func space() {
            while let c = peek, c == " " || c == "\t" { i += 1 }
        }

        /// Blank space, comments and line ends.
        mutating func blank() {
            while let c = peek {
                if c == " " || c == "\t" || c == "\r" { i += 1 }
                else if isLineEnd(c) { i += 1; line += 1 }
                else if c == "#" { while let d = peek, !isLineEnd(d) { i += 1 } }
                else { break }
            }
        }

        /// The rest of a statement's line: a trailing comment, if there is one, and where the line ends.
        mutating func lineTail() throws -> (comment: Range<Int>?, lineEnd: Int) {
            space()
            var comment: Range<Int>?
            if peek == "#" {
                let start = i
                while let d = peek, !isLineEnd(d) { i += 1 }
                comment = start..<i
            }
            if eof { return (comment, i) }
            guard peek == "\n" || peek == "\r\n" || peek == "\r" else { throw fail("unexpected `\(s[i])` after a value") }
            return (comment, i + 1)
        }

        mutating func expect(_ c: Character) throws {
            guard peek == c else { throw fail("expected `\(c)`") }
            i += 1
        }

        func startOfLine(_ at: Int) -> Int {
            var j = at
            while j > 0, !isLineEnd(s[j - 1]) { j -= 1 }
            return j
        }

        mutating func document() throws -> Document {
            let root = Table()
            var current = root
            while true {
                blank()
                if eof { break }
                let start = i
                let startLine = line
                let kind: Statement.Kind
                var opened: Table?
                var valueKey: (table: Table, key: String, value: Value)?
                if peek == "[" {
                    i += 1
                    let array = peek == "["
                    if array { i += 1 }
                    space()
                    let keys = try keyPath()
                    space()
                    try expect("]")
                    if array { try expect("]") }
                    var t = root
                    for k in keys.dropLast() { t = try descend(t, k) }
                    let last = keys[keys.count - 1]
                    if array {
                        let list: TableArray
                        if case .tables(let have)? = t.slots[last] { list = have }
                        else if t.slots[last] == nil { list = TableArray(); t.put(last, .tables(list)) }
                        else { throw fail("`\(last)` is not an array of tables") }
                        let n = Table()
                        list.items.append(n)
                        current = n
                        opened = n
                    } else {
                        current = try descend(t, last)
                        if current.header == nil { opened = current }
                    }
                    kind = .header(array: array, keys: keys)
                } else {
                    let keyStart = i
                    let keys = try keyPath()
                    let keyEnd = i
                    space()
                    try expect("=")
                    space()
                    let v = try value()
                    var t = current
                    for k in keys.dropLast() { t = try descend(t, k) }
                    let last = keys[keys.count - 1]
                    guard t.slots[last] == nil else { throw fail("`\(last)` is set twice") }
                    valueKey = (t, last, v)
                    kind = .pair(keys: keys, keySpan: keyStart..<keyEnd, value: v)
                }
                let end = i
                let tail = try lineTail()
                let index = statements.count
                opened?.header = index
                if let (t, k, v) = valueKey { t.put(k, .value(v, statement: index)) }
                statements.append(Statement(kind: kind, line: startLine, lineStart: startOfLine(start), span: start..<end,
                                            comment: tail.comment, lineEnd: tail.lineEnd))
            }
            return Document(chars: s, statements: statements, root: root)
        }

        /// The table under `k`: made if there is none, the last entry of an array of tables, and refused over a value
        /// (an inline table is a value: it is written whole where it stands, and a header or a dotted key does not
        /// add to it).
        func descend(_ t: Table, _ k: String) throws -> Table {
            switch t.slots[k] {
            case .table(let n)?: return n
            case .tables(let l)?: if let n = l.items.last { return n }
            case nil:
                let n = Table()
                t.put(k, .table(n))
                return n
            case .value?: break
            }
            throw fail("`\(k)` is not a table")
        }

        mutating func keyPath() throws -> [String] {
            var keys: [String] = []
            while true {
                space()
                if peek == "\"" { keys.append(try basicString()) }
                else if peek == "'" { keys.append(try literalString()) }
                else {
                    var k = ""
                    while let c = peek, c.isLetter || c.isNumber || c == "_" || c == "-" { k.append(c); i += 1 }
                    guard !k.isEmpty else { throw fail("expected a key") }
                    keys.append(k)
                }
                space()
                if peek == "." { i += 1 } else { break }
            }
            return keys
        }

        mutating func basicString() throws -> String {
            try expect("\"")
            var out = ""
            while let c = peek {
                i += 1
                if c == "\"" { return out }
                if c == "\n" { throw fail("a string runs past the end of its line") }
                if c == "\\" {
                    guard let e = peek else { break }
                    i += 1
                    switch e {
                    case "n": out.append("\n")
                    case "t": out.append("\t")
                    case "\"": out.append("\"")
                    case "\\": out.append("\\")
                    case "u":
                        let hex = String(s[i..<min(i + 4, s.count)])
                        guard let v = UInt32(hex, radix: 16), let u = Unicode.Scalar(v) else { throw fail("bad \\u escape") }
                        out.unicodeScalars.append(u)
                        i += 4
                    default: throw fail("unknown escape \\\(e)")
                    }
                } else {
                    out.append(c)
                }
            }
            throw fail("a string is not closed")
        }

        mutating func literalString() throws -> String {
            try expect("'")
            var out = ""
            while let c = peek {
                i += 1
                if c == "'" { return out }
                if c == "\n" { throw fail("a string runs past the end of its line") }
                out.append(c)
            }
            throw fail("a string is not closed")
        }

        /// Whether three of `q` start here: a multi-line string's opening.
        func opensThree(_ q: Character) -> Bool {
            i + 2 < s.count && s[i] == q && s[i + 1] == q && s[i + 2] == q
        }

        /// A multi-line string, `"""…"""` (basic, with the escapes a basic string reads and a line-ending `\` that
        /// trims the line end and the space after it) or `'''…'''` (literal, with none). A line end right after the
        /// opening is dropped, and every line end inside is a `\n`; up to two quotes may stand just before the close.
        mutating func multiLineString(basic: Bool) throws -> String {
            let q: Character = basic ? "\"" : "'"
            let openedOn = line
            i += 3
            if let c = peek, isLineEnd(c) || c == "\r" {
                if c == "\r", i + 1 < s.count, s[i + 1] == "\n" { i += 1 }
                i += 1
                line += 1
            }
            var out = ""
            while let c = peek {
                if c == q, opensThree(q) {
                    var run = 3
                    while i + run < s.count, s[i + run] == q, run < 5 { run += 1 }
                    out += String(repeating: q, count: run - 3)
                    i += run
                    return out
                }
                i += 1
                if isLineEnd(c) || c == "\r" {
                    if c == "\r", peek == "\n" { i += 1 }
                    out.append("\n")
                    line += 1
                    continue
                }
                if basic, c == "\\" {
                    guard let e = peek else { break }
                    // A `\` that ends a line joins it to the next, without the line end or the space that follows.
                    var j = i
                    while j < s.count, s[j] == " " || s[j] == "\t" { j += 1 }
                    if j < s.count, isLineEnd(s[j]) || s[j] == "\r" {
                        i = j
                        while let d = peek, d == " " || d == "\t" || d == "\r" || isLineEnd(d) {
                            if isLineEnd(d) { line += 1 }
                            i += 1
                        }
                        continue
                    }
                    i += 1
                    switch e {
                    case "n": out.append("\n")
                    case "t": out.append("\t")
                    case "\"": out.append("\"")
                    case "\\": out.append("\\")
                    case "u":
                        let hex = String(s[i..<min(i + 4, s.count)])
                        guard let v = UInt32(hex, radix: 16), let u = Unicode.Scalar(v) else { throw fail("bad \\u escape") }
                        out.unicodeScalars.append(u)
                        i += 4
                    default: throw fail("unknown escape \\\(e)")
                    }
                    continue
                }
                out.append(c)
            }
            throw TOMLError("TOML, line \(openedOn): a multi-line string is not closed")
        }

        /// Sets `v` at the dotted `keys` of an inline table's values, as `TOML.parse` does: a later key wins, and a
        /// dotted key descends only into a table.
        func place(_ v: Any, _ keys: ArraySlice<String>, in d: inout [String: Any]) throws {
            let k = keys[keys.startIndex]
            if keys.count == 1 { d[k] = v; return }
            var inner: [String: Any]
            switch d[k] {
            case nil: inner = [:]
            case let have as [String: Any]: inner = have
            default: throw fail("`\(k)` is not a table")
            }
            try place(v, keys.dropFirst(), in: &inner)
            d[k] = inner
        }

        mutating func value() throws -> Value {
            guard let c = peek else { throw fail("expected a value") }
            let start = i
            let startLine = line
            func made(_ kind: Value.Kind, _ plain: Any) -> Value {
                Value(kind: kind, span: start..<i, line: startLine, plain: plain)
            }
            if c == "\"", opensThree("\"") { let v = try multiLineString(basic: true); return made(.string(v), v) }
            if c == "'", opensThree("'") { let v = try multiLineString(basic: false); return made(.string(v), v) }
            if c == "\"" { let v = try basicString(); return made(.string(v), v) }
            if c == "'" { let v = try literalString(); return made(.string(v), v) }
            if c == "[" {
                i += 1
                var items: [Value] = []
                while true {
                    blank()
                    if peek == "]" { i += 1; return made(.array(items), items.map(\.plain)) }
                    items.append(try value())
                    blank()
                    if peek == "," { i += 1 } else if peek != "]" { throw fail("expected `,` or `]` in an array") }
                }
            }
            if c == "{" {
                i += 1
                var entries: [Entry] = []
                var plain: [String: Any] = [:]
                space()
                if peek == "}" { i += 1; return made(.table(entries), plain) }
                while true {
                    space()
                    let keyStart = i
                    let keys = try keyPath()
                    let keyEnd = i
                    space()
                    try expect("=")
                    space()
                    let v = try value()
                    try place(v.plain, keys[...], in: &plain)
                    entries.append(Entry(keys: keys, keySpan: keyStart..<keyEnd, value: v))
                    space()
                    if peek == "," { i += 1 } else if peek == "}" { i += 1; return made(.table(entries), plain) } else { throw fail("expected `,` or `}` in an inline table") }
                }
            }
            var word = ""
            while let d = peek, d.isLetter || d.isNumber || d == "+" || d == "-" || d == "." || d == "_" { word.append(d); i += 1 }
            if word == "true" { return made(.bool(true), true) }
            if word == "false" { return made(.bool(false), false) }
            let digits = word.replacingOccurrences(of: "_", with: "")
            if let n = Int(digits) { return made(.integer(n), n) }
            if let x = Double(digits), digits.first.map({ $0.isNumber || $0 == "-" || $0 == "+" || $0 == "." }) == true { return made(.float(x), x) }
            throw fail("`\(word)` is not a value (strings are quoted)")
        }
    }
}
