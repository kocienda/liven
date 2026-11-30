import XCTest
@testable import LivenKit

/// The lossless reader over the real files: the in-repo examples and fixtures, and the posted Shorts' scenes and the
/// overture styles copied unedited from `vids` into `Fixtures/vids/`.
final class SceneFileTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    var corpus: [URL] {
        let inRepo = ["Examples/hello.toml", "Examples/chirp.toml", "Examples/props/phone.toml",
                      "Tests/LivenKitTests/Fixtures/chirp-flat.toml"].map { package.appendingPathComponent($0) }
        let vids = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids")
        let copied = (try? FileManager.default.contentsOfDirectory(at: vids, includingPropertiesForKeys: nil)) ?? []
        return inRepo + copied.filter { $0.pathExtension == "toml" }.sorted { $0.path < $1.path }
    }

    func file(_ path: String) throws -> SceneFile {
        try SceneFile(contentsOf: package.appendingPathComponent(path))
    }

    /// Values written out one leaf to a line, `address = kind value`, keys sorted, so a recorded reading keeps the
    /// difference between `1` and `1.0`. `Fixtures/values/` holds the reading the reader before this one gave of each
    /// file of the corpus.
    static func dump(_ values: [String: Any]) -> String {
        var lines: [String] = []
        func walk(_ v: Any, _ at: [SceneFile.Address.Step]) {
            let here = SceneFile.Address(at).description
            switch v {
            case let d as [String: Any]:
                if d.isEmpty { lines.append("\(here) = table {}") }
                for k in d.keys.sorted() { walk(d[k]!, at + [.key(k)]) }
            case let a as [Any]:
                if a.isEmpty { lines.append("\(here) = array []") }
                for (i, e) in a.enumerated() { walk(e, at + [.index(i)]) }
            case let b as Bool where type(of: v) == Bool.self: lines.append("\(here) = bool \(b)")
            case let n as Int where type(of: v) == Int.self: lines.append("\(here) = int \(n)")
            case let x as Double where type(of: v) == Double.self: lines.append("\(here) = float \(x)")
            case let s as String: lines.append("\(here) = string \(s.debugDescription)")
            default: lines.append("\(here) = unknown \(type(of: v))")
            }
        }
        for k in values.keys.sorted() { walk(values[k]!, [.key(k)]) }
        return lines.joined(separator: "\n") + "\n"
    }

    func testTheCorpusIsThirteenFiles() {
        XCTAssertEqual(corpus.count, 13, corpus.map(\.lastPathComponent).joined(separator: ", "))
    }

    func testEveryFileIsWrittenBackByteForByte() throws {
        for url in corpus {
            let bytes = try Data(contentsOf: url)
            let f = try SceneFile(contentsOf: url)
            XCTAssertEqual(Data(f.text.utf8), bytes, url.lastPathComponent)
        }
    }

    static func lines(_ dump: String) -> [String] { dump.split(separator: "\n").map(String.init) }

    /// A recorded line in today's names: where its address is an old key in one of the tables the upgrade step
    /// renames it in, the key is the new one.
    static func inTodaysNames(_ line: String) throws -> String {
        guard let cut = line.range(of: " = ") else { return line }
        let steps = try SceneFile.Address(parsing: String(line[..<cut.lowerBound])).steps
        guard case .key(let last)? = steps.last else { return line }
        let table = Array(steps.dropLast())
        for rename in Upgrade.renames where rename.old == last {
            let reached = rename.tables.contains { pattern in
                pattern.count == table.count && zip(pattern, table).allSatisfy { want, step in
                    switch (want, step) {
                    case (.key(let k), .key(let j)): return k == j
                    case (.anyKey, .key), (.anyIndex, .index): return true
                    default: return false
                    }
                }
            }
            if reached { return SceneFile.Address(table + [.key(rename.new)]).description + line[cut.lowerBound...] }
        }
        return line
    }

    /// The reader gives the values recorded for each file. The recorded files are never edited, and were written
    /// when a use's key was `prop`; `Examples/chirp.toml` now writes `cast-member`. So each recorded line is put in
    /// today's names by the upgrade step's own table, and the two sides are compared with their lines sorted: the
    /// dump walks keys in sorted order, and `cast-member` sorts ahead of `at` where `prop` sorted after `id`.
    func testEveryFilesValuesAreTheValuesRecordedForIt() throws {
        let recorded = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/values")
        for url in corpus {
            let name = url.deletingPathExtension().lastPathComponent + ".values"
            let expected = try String(contentsOf: recorded.appendingPathComponent(name), encoding: .utf8)
            let read = Self.dump(try SceneFile(contentsOf: url).values)
            XCTAssertEqual(Self.lines(read).sorted(), try Self.lines(expected).map(Self.inTodaysNames).sorted(), url.lastPathComponent)
        }
    }

    func testAnAddressReachesALeaf() throws {
        let chirp = try file("Examples/chirp.toml")
        XCTAssertEqual(chirp.value(at: "style.ground.pattern") as? String, "plain")
        XCTAssertEqual(chirp.value(at: "beats.plug") as? Double, 1.2)
        XCTAssertEqual(chirp.value(at: "end") as? Double, 6.9)
        XCTAssertEqual(chirp.value(at: "size[1]") as? Int, 1080)
        XCTAssertEqual(chirp.value(at: "group.cable.fly.land") as? String, "plug")
        XCTAssertEqual(chirp.value(at: "group.cable.fly.from[1]") as? Int, 420)
        XCTAssertEqual(chirp.value(at: "group.cable.at") as? [Int], [1400, 862])

        let shell = try file("Tests/LivenKitTests/Fixtures/vids/short-shell.toml")
        XCTAssertEqual(shell.value(at: "shape[0].color") as? String, "blue")
        XCTAssertEqual(shell.value(at: "shape[1].color") as? String, "amber")
        XCTAssertEqual(shell.value(at: "shape[0].move[1].dur") as? Double, 0.17)
        XCTAssertEqual(shell.value(at: "shape[1].move[2].at") as? String, "part")
        XCTAssertEqual(shell.value(at: "shape[0].fly.land") as? Double, 0.2)
        XCTAssertEqual(shell.value(at: "shape[0].tuck.cell") as? String, "rows.0")
        XCTAssertEqual(shell.value(at: "style.palette.slate") as? String, "#465066")
        XCTAssertEqual((shell.value(at: "shape") as? [Any])?.count, (shell.values["shape"] as? [Any])?.count)
    }

    func testAnAddressTheFileDoesNotHaveIsNothing() throws {
        let chirp = try file("Examples/chirp.toml")
        XCTAssertNil(chirp.value(at: "beats.nope"))
        XCTAssertNil(chirp.value(at: "size[2]"))
        XCTAssertNil(chirp.value(at: "end.more"))
        XCTAssertNil(chirp.value(at: "beats[0]"))
    }

    func testAnAddressReachesIntoDottedAndQuotedKeys() throws {
        let f = try SceneFile(text: """
        [palette]
        "dark blue" = "#001"
        [[shape]]
        fly = { land = 1, from.x = 3, from.y = 4 }
        """)
        XCTAssertEqual(f.value(at: try .init(parsing: "palette.\"dark blue\"")) as? String, "#001")
        XCTAssertEqual(f.value(at: "shape[0].fly.from.y") as? Int, 4)
        XCTAssertEqual(f.value(at: "shape[0].fly.from") as? [String: Int], ["x": 3, "y": 4])
    }

    func testAFormsShapesAreReadAndAddressedInItsTable() throws {
        let text = "height = 240\n[[shape]]\nkind = \"rect\"\n\n[form.small]\nheight = 48\nunder = 80\n\n[[form.small.shape]]\nkind = \"disc\"\nat = [1, 2]\n\n[[form.small.shape]]\nkind = \"rect\"\n"
        let values = try TOML.parse(text)
        let small = try XCTUnwrap((values["form"] as? [String: Any])?["small"] as? [String: Any])
        XCTAssertEqual((small["shape"] as? [Any])?.count, 2)
        let f = try SceneFile(text: text)
        let address = SceneFile.Address([.key("form"), .key("small"), .key("shape"), .index(0)])
        XCTAssertEqual(address.description, "form.small.shape[0]")
        XCTAssertEqual(try SceneFile.Address(parsing: "form.small.shape[0]"), address)
        XCTAssertEqual(f.value(at: "form.small.shape[0].kind") as? String, "disc")
        XCTAssertEqual(f.value(at: "form.small.shape[1].kind") as? String, "rect")
        // An edit there leaves the rest of the file as it was.
        var edited = f
        try edited.set(5, at: "form.small.shape[0].at")
        XCTAssertEqual(edited.text, text.replacingOccurrences(of: "at = [1, 2]", with: "at = 5"))
    }

    func testAnAddressIsWrittenAsItIsRead() throws {
        for text in ["shape[3].fly.land", "beats.plug", "shape[0].move[1].dur", "style.ground.pattern", "palette.\"dark blue\"", "size[0]"] {
            XCTAssertEqual(try SceneFile.Address(parsing: text).description, text)
        }
        XCTAssertEqual(SceneFile.Address("shape[0].move[1].dur").steps,
                       [.key("shape"), .index(0), .key("move"), .index(1), .key("dur")])
        for bad in ["", "a.", ".a", "a[", "a[x]", "a]b", "a[1]b", "\"open"] {
            XCTAssertThrowsError(try SceneFile.Address(parsing: bad), bad)
        }
    }

    /// Each broken input and the message the reader has always refused it with, line and all.
    func testABrokenFileIsRefusedWithTheMessageItHasAlwaysHad() {
        let broken: [(String, String)] = [
            ("a = 1\nb = nonsense\n", "TOML, line 2: `nonsense` is not a value (strings are quoted)"),
            ("a = 1\na = 2\n", "TOML, line 2: `a` is set twice"),
            ("a = \"open\n", "TOML, line 1: a string runs past the end of its line"),
            ("a = 'open\n", "TOML, line 1: a string runs past the end of its line"),
            ("a = \"\\q\"\n", "TOML, line 1: unknown escape \\q"),
            ("a = \"\\uZZZZ\"\n", "TOML, line 1: bad \\u escape"),
            ("a = 1 2\n", "TOML, line 1: unexpected `2` after a value"),
            ("a =\n", "TOML, line 1: `` is not a value (strings are quoted)"),
            ("= 1\n", "TOML, line 1: expected a key"),
            ("[a\nb = 1\n", "TOML, line 1: expected `]`"),
            ("[[a]\n", "TOML, line 1: expected `]`"),
            ("a = [1, 2\n", "TOML, line 2: expected `,` or `]` in an array"),
            ("a = [1 2]\n", "TOML, line 1: expected `,` or `]` in an array"),
            ("a = { b = 1 c = 2 }\n", "TOML, line 1: expected `,` or `}` in an inline table"),
            ("a = { b = 1, b.c = 2 }\n", "TOML, line 1: `b` is not a table"),
            ("x = 1\n[x]\n", "TOML, line 2: `x` is not a table"),
            ("x = 1\n[[x]]\n", "TOML, line 2: `x` is not an array of tables"),
            ("[a]\n[[a]]\n", "TOML, line 2: `a` is not an array of tables"),
            ("x = 1\nx.y = 2\n", "TOML, line 2: `x` is not a table"),
            ("# a comment\n\nlist = [\n  1,\n  2,\n]\nbad = [\n  1,\n  oops,\n]\n", "TOML, line 9: `oops` is not a value (strings are quoted)"),
            ("a = nan\n", "TOML, line 1: `nan` is not a value (strings are quoted)"),
            ("a = { b = [\n1,\n2] c }\n", "TOML, line 3: expected `,` or `}` in an inline table"),
            // An inline table is written whole where it stands: a header or a dotted key does not add to it.
            ("x = { a = 1 }\n[x]\nb = 2\n", "TOML, line 2: `x` is not a table"),
            ("x = { a = 1 }\nx.b = 2\n", "TOML, line 2: `x` is not a table"),
        ]
        for (text, message) in broken {
            var got = "parsed"
            do { _ = try SceneFile(text: text) } catch { got = "\(error)" }
            XCTAssertEqual(got, message, text)
        }
    }

    func testCommentsBlankLinesAndSpellingSurviveTheRead() throws {
        let text = "# head\n\nn = 1_000   # big\nx = 0.50\ns = 'lit'\nt = { a = 1,b=2 }\r\n\n[[shape]] # one\nat = [ 1 ,2 ]"
        let f = try SceneFile(text: text)
        XCTAssertEqual(f.text, text)
        XCTAssertEqual(f.value(at: "n") as? Int, 1000)
        XCTAssertEqual(f.value(at: "x") as? Double, 0.5)
        XCTAssertEqual(f.value(at: "t.b") as? Int, 2)
        XCTAssertEqual(f.value(at: "shape[0].at[1]") as? Int, 2)
    }
}
