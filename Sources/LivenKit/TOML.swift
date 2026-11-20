import Foundation

/// What is wrong with a TOML file, and on which line.
struct TOMLError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

/// The part of TOML a scene or a style is written in: tables, arrays of tables, dotted keys, basic and literal
/// strings, integers, floats, booleans, arrays (over several lines if need be) and inline tables. No dates and no
/// multi-line strings. The package's own reader, for a scene and a style; it is internal, so a program that has a
/// TOML reader of its own can import this package beside it.
enum TOML {
    static func parse(_ text: String) throws -> [String: Any] {
        var p = Parser(Array(text))
        return try p.document()
    }

    private final class Node {
        var values: [String: Any] = [:]
    }
    private final class List {
        var items: [Node] = []
    }

    private static func plain(_ any: Any) -> Any {
        if let n = any as? Node { return n.values.mapValues(plain) }
        if let l = any as? List { return l.items.map { plain($0) } }
        if let a = any as? [Any] { return a.map(plain) }
        return any
    }

    private struct Parser {
        let s: [Character]
        var i = 0
        var line = 1

        init(_ s: [Character]) { self.s = s }

        var eof: Bool { i >= s.count }
        var peek: Character? { eof ? nil : s[i] }

        func fail(_ what: String) -> TOMLError { TOMLError("TOML, line \(line): \(what)") }

        mutating func space() {
            while let c = peek, c == " " || c == "\t" { i += 1 }
        }

        /// Blank space, comments and line ends.
        mutating func blank() {
            while let c = peek {
                if c == " " || c == "\t" || c == "\r" { i += 1 }
                else if c == "\n" || c == "\r\n" { i += 1; line += 1 }
                else if c == "#" { while let d = peek, d != "\n", d != "\r\n" { i += 1 } }
                else { break }
            }
        }

        mutating func endOfLine() throws {
            space()
            if peek == "#" { while let d = peek, d != "\n", d != "\r\n" { i += 1 } }
            if eof { return }
            guard peek == "\n" || peek == "\r\n" || peek == "\r" else { throw fail("unexpected `\(s[i])` after a value") }
        }

        mutating func expect(_ c: Character) throws {
            guard peek == c else { throw fail("expected `\(c)`") }
            i += 1
        }

        mutating func document() throws -> [String: Any] {
            let root = Node()
            var current = root
            while true {
                blank()
                if eof { break }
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
                        let list: List
                        if let have = t.values[last] as? List { list = have }
                        else if t.values[last] == nil { list = List(); t.values[last] = list }
                        else { throw fail("`\(last)` is not an array of tables") }
                        let n = Node()
                        list.items.append(n)
                        current = n
                    } else {
                        current = try descend(t, last)
                    }
                } else {
                    let keys = try keyPath()
                    space()
                    try expect("=")
                    space()
                    let v = try value()
                    var t = current
                    for k in keys.dropLast() { t = try descend(t, k) }
                    let last = keys[keys.count - 1]
                    guard t.values[last] == nil else { throw fail("`\(last)` is set twice") }
                    t.values[last] = v
                }
                try endOfLine()
            }
            return root.values.mapValues(TOML.plain)
        }

        func descend(_ t: Node, _ k: String) throws -> Node {
            if let n = t.values[k] as? Node { return n }
            if let l = t.values[k] as? List, let n = l.items.last { return n }
            guard t.values[k] == nil else { throw fail("`\(k)` is not a table") }
            let n = Node()
            t.values[k] = n
            return n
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

        mutating func value() throws -> Any {
            guard let c = peek else { throw fail("expected a value") }
            if c == "\"" { return try basicString() }
            if c == "'" { return try literalString() }
            if c == "[" {
                i += 1
                var items: [Any] = []
                while true {
                    blank()
                    if peek == "]" { i += 1; return items }
                    items.append(try value())
                    blank()
                    if peek == "," { i += 1 } else if peek != "]" { throw fail("expected `,` or `]` in an array") }
                }
            }
            if c == "{" {
                i += 1
                let n = Node()
                space()
                if peek == "}" { i += 1; return n }
                while true {
                    space()
                    let keys = try keyPath()
                    space()
                    try expect("=")
                    space()
                    let v = try value()
                    var t = n
                    for k in keys.dropLast() { t = try descend(t, k) }
                    t.values[keys[keys.count - 1]] = v
                    space()
                    if peek == "," { i += 1 } else if peek == "}" { i += 1; return n } else { throw fail("expected `,` or `}` in an inline table") }
                }
            }
            var word = ""
            while let d = peek, d.isLetter || d.isNumber || d == "+" || d == "-" || d == "." || d == "_" { word.append(d); i += 1 }
            if word == "true" { return true }
            if word == "false" { return false }
            let digits = word.replacingOccurrences(of: "_", with: "")
            if let n = Int(digits) { return n }
            if let x = Double(digits), digits.first.map({ $0.isNumber || $0 == "-" || $0 == "+" || $0 == "." }) == true { return x }
            throw fail("`\(word)` is not a value (strings are quoted)")
        }
    }
}
