import Foundation
import XCTest

/// No function in `Sources/` is longer than 400 lines. The optimizer's cost grows with a function's size and with
/// what its nested functions capture far faster than with the module's: `Scene.init`, about 2,000 lines with 52
/// nested functions capturing 65 locals, once cost two minutes of every optimized build, in the job that emits the
/// module and again in its own compile, where the whole rest of the module cost seconds; split into phases, the same
/// rebuild takes about 11 s. Length is the proxy the suite can hold cheaply, by reading the sources as text.
final class FunctionLengthTests: XCTestCase {
    static let most = 400

    /// The functions allowed past `most`, each at its length when it was listed, which it may fall below and never
    /// pass. A function is named `<file> <name>(<labels>)`. None is added without a measurement of what it costs
    /// the optimizer beside it.
    static let ceilings: [String: Int] = [
        // Measured at about 1 s of the module's optimized compile, cheap for its length.
        "CastMemberFile.swift body(_:reading:into:)": 1017,
        // An optimized rebuild after touching `States.swift` took 8.3 s, as one after touching `Clock.swift` did.
        "States.swift readStates(_:groups:actors:groupNames:ids:groupOrigins:shapeOrigins:poses:faces:heads:sprites:expressions:liveParams:_:)": 461,
    ]

    private static let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources")

    struct Function: Equatable {
        let file: String, line: Int, name: String, length: Int
    }

    func testNoFunctionIsTooLong() throws {
        let functions = try Self.scan(Self.sources)
        XCTAssertFalse(functions.isEmpty, "no function found under \(Self.sources.path)")
        var found: [String] = []
        for f in functions {
            let key = "\((f.file as NSString).lastPathComponent) \(f.name)"
            let limit = Self.ceilings[key] ?? Self.most
            if f.length > limit {
                let why = Self.ceilings[key] == nil ? "over \(Self.most)" : "over its ceiling of \(limit), which only falls"
                found.append("\(f.file):\(f.line): \(f.name) is \(f.length) lines, \(why)")
            }
        }
        XCTAssertEqual(found, [], """
            a function longer than \(Self.most) lines costs the optimizer out of all proportion (Scene.init at about \
            2,000 lines cost two minutes of every optimized build; split, the rebuild takes about 11 s): split it \
            into phases, methods or a small value carrying its state, never by moving it whole into one helper:
            """ + "\n" + found.joined(separator: "\n"))
    }

    /// Every listed exception still names a function, so a ceiling never outlives what it held.
    func testEveryCeilingNamesAFunction() throws {
        let names = Set(try Self.scan(Self.sources).map { "\(($0.file as NSString).lastPathComponent) \($0.name)" })
        for key in Self.ceilings.keys { XCTAssertTrue(names.contains(key), "the ceiling for `\(key)` names no function") }
    }

    /// The scan finds a function's own length by its indentation, less the functions nested in it, and names it by
    /// its labels.
    func testTheScanMeasuresAndNames() throws {
        let text = """
            struct S {
                func short(_ a: Int, reading b: Int) -> Int {
                    func inner() {
                        print(a)
                    }
                    return b
                }
                init(
                    file: String,
                    env: Int
                ) throws {
                    let x = 1
                }
                func required()
                func oneLine() { }
            }
            """
        let found = Self.functions(in: text, file: "S.swift")
        XCTAssertEqual(found, [
            Function(file: "S.swift", line: 2, name: "short(_:reading:)", length: 3),
            Function(file: "S.swift", line: 3, name: "inner()", length: 3),
            Function(file: "S.swift", line: 8, name: "init(file:env:)", length: 6),
            Function(file: "S.swift", line: 15, name: "oneLine()", length: 1),
        ])
    }

    /// A function made too long fails the rule by name.
    func testALongFunctionIsNamed() {
        let body = Array(repeating: "        x += 1", count: Self.most)
        let text = (["struct T {", "    func grown(into x: inout Int) {"] + body + ["    }", "}"]).joined(separator: "\n")
        let found = Self.functions(in: text, file: "T.swift")
        XCTAssertEqual(found, [Function(file: "T.swift", line: 2, name: "grown(into:)", length: Self.most + 2)])
        XCTAssertGreaterThan(found[0].length, Self.most)
    }

    static func scan(_ root: URL) throws -> [Function] {
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        var out: [Function] = []
        for case let file as URL in walker where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            out += functions(in: text, file: file.path.replacingOccurrences(of: root.deletingLastPathComponent().path + "/", with: ""))
        }
        return out
    }

    /// Each `func`, `init` and `subscript` with a body: from its declaration to the `}` at its own indentation.
    static func functions(in text: String, file: String) -> [Function] {
        let lines = text.components(separatedBy: "\n")
        var out: [Function] = []
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let name = declared(trimmed) else { continue }
            let indent = line.prefix { $0 == " " }.count
            // The declaration runs to the line that opens its body; one that never opens one is a requirement.
            var open: Int?
            for j in i..<min(lines.count, i + 40) {
                let t = code(lines[j]).trimmingCharacters(in: .whitespaces)
                if j > i, t.isEmpty || (lines[j].prefix(while: { $0 == " " }).count <= indent && !t.hasPrefix(")")) { break }
                if t.contains("{") { open = j; break }
            }
            guard let open else { continue }
            let signature = lines[i...open].map(code).joined(separator: " ")
            let full = name + "(" + labels(signature) + ")"
            let opened = code(lines[open]).trimmingCharacters(in: .whitespaces)
            if opened.hasSuffix("}") && opened.filter({ $0 == "{" }).count == opened.filter({ $0 == "}" }).count {
                out.append(Function(file: file, line: i + 1, name: full, length: open - i + 1))
                continue
            }
            var close: Int?
            for k in (open + 1)..<lines.count {
                let l = lines[k]
                if l.prefix(while: { $0 == " " }).count == indent && l.dropFirst(indent).hasPrefix("}") { close = k; break }
            }
            if let close { out.append(Function(file: file, line: i + 1, name: full, length: close - i + 1)) }
        }
        return own(out)
    }

    /// Each function's own lines: its span less the spans of the functions nested directly in it, which the
    /// compiler makes and optimizes as functions apart.
    static func own(_ spans: [Function]) -> [Function] {
        func last(_ f: Function) -> Int { f.line + f.length - 1 }
        return spans.map { f in
            let inside = spans.filter { $0.line > f.line && last($0) <= last(f) }
            let direct = inside.filter { c in !inside.contains { $0.line < c.line && last($0) >= last(c) } }
            return Function(file: f.file, line: f.line, name: f.name, length: f.length - direct.reduce(0) { $0 + $1.length })
        }
    }

    /// The function's base name, where the line declares one.
    static func declared(_ t: String) -> String? {
        guard !t.hasPrefix("//"), !t.hasPrefix("*"), !t.hasPrefix("\"") else { return nil }
        let words = t.components(separatedBy: " ")
        for (n, w) in words.enumerated() {
            let modifiers: Set<String> = ["public", "private", "fileprivate", "internal", "package", "open", "static", "class",
                                         "final", "override", "mutating", "nonmutating", "convenience", "required", "@objc",
                                         "@discardableResult", "@inlinable", "@MainActor", "nonisolated", "dynamic", "@_optimize(none)",
                                         "private(set)", "public(set)", "@usableFromInline", "@IBAction"]
            if w == "func", n + 1 < words.count {
                let rest = words[n + 1]
                return String(rest.prefix { $0 != "(" && $0 != "<" })
            }
            if w.hasPrefix("init(") || w.hasPrefix("init?(") || w.hasPrefix("init<") || w == "init" { return "init" }
            if w.hasPrefix("subscript(") || w.hasPrefix("subscript<") { return "subscript" }
            if !modifiers.contains(w) && !w.hasPrefix("@") { return nil }
        }
        return nil
    }

    /// The argument labels of a signature's first parenthesized list, as `a:_:b:`.
    static func labels(_ signature: String) -> String {
        guard let start = signature.firstIndex(of: "(") else { return "" }
        var depth = 0, params: [String] = [], current = ""
        var previous: Character = " "
        for c in signature[start...] {
            defer { previous = c }
            if c == "(" || c == "[" || c == "<" { depth += 1; if depth == 1 { continue } }
            if c == ")" || c == "]" || (c == ">" && previous != "-") {
                depth -= 1
                if depth == 0 { params.append(current); break }
            }
            if c == ",", depth == 1 { params.append(current); current = ""; continue }
            current.append(c)
        }
        return params.compactMap { p -> String? in
            let head = p.split(separator: ":", maxSplits: 1).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
            guard !head.isEmpty else { return nil }
            return (head.split(separator: " ").first.map(String.init) ?? head) + ":"
        }.joined()
    }

    /// A line less its `//` comment, where the comment is outside a string.
    static func code(_ line: String) -> String {
        var inString = false, previous: Character = " "
        var out = ""
        for c in line {
            if c == "\"" && previous != "\\" { inString.toggle() }
            if !inString && c == "/" && previous == "/" { out.removeLast(); return out }
            out.append(c)
            previous = c
        }
        return out
    }
}
