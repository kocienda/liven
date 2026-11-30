import XCTest

/// The old word for a cast member stays out of the tree. A scene's key is `cast-member` and the code says
/// `CastMember`; the word `prop` is spelled only where it has to be, and each of those places is listed here. A line
/// this test names either says a cast member in the old word, and is to be rewritten, or is a new place the old
/// word must stand, and is to be added to the lists below with the reason.
final class OldNameTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// What is walked, from the package's root.
    static let walked = ["Sources", "Tests", "docs", "Examples", "Presets", "CLAUDE.md"]

    /// Files and folders that are not read at all, as paths from the root.
    static let leftAlone = [
        // The one table of old names, and the tests of the upgrade, which write old text on purpose.
        "Sources/LivenKit/Upgrade.swift",
        "Tests/LivenKitTests/UpgradeTests.swift",
        "Tests/LivenAppTests/UpgradingTests.swift",
        "Tests/LivenKitTests/OldNameTests.swift",
        // The fixtures that are never edited.
        "Tests/LivenKitTests/Fixtures/vids/",
        "Tests/LivenKitTests/Fixtures/values/",
        "Tests/LivenKitTests/Fixtures/chirp-flat.toml",
        "Tests/LivenKitTests/Fixtures/fireworks-baked/",
        "Tests/LivenKitTests/Fixtures/fireworks-load/",
        "Tests/LivenKitTests/Fixtures/fireworks-frame/",
        "Tests/LivenKitTests/Fixtures/fireworks-physics/",
        // The instructions as they were recorded, and the test that maps today's words back to them.
        "Tests/LivenAppTests/Fixtures/instructions/",
        "Tests/LivenAppTests/MannerInstructionsTests.swift",
    ]

    /// Lines that name the old key because they are about it: a file's path from the root and a piece of the line.
    static let aboutTheOldKey: [(file: String, holding: String)] = [
        ("docs/liven.md", "| `prop` | `cast-member` |"),
        ("docs/liven.md", "prop → cast-member"),
        ("Sources/LivenKit/UpgradeRun.swift", "prop → cast-member"),
        ("Tests/LivenKitTests/EachTests.swift", "prop(group:"),
        ("Tests/LivenKitTests/SceneFileTests.swift", "`prop`"),
    ]

    /// The folder's spellings, which keep their name: the `props/` folder, its flag, the parameter and the values
    /// that carry it, and the identifiers that mean the folder.
    static let theFolder = [
        "props/", "/props", "\"props\"", "`props`", "--props", "props:", ".props", "case props,",
        "propsFolder", "PropsFolder", "intoProps", "propsTo", "propsFrom",
    ]

    /// The whole words, and an identifier that holds the word as one of its parts, as `PropFile` or `draw_prop` did.
    /// A word that only has the letters in it, property or proportion, is not one.
    static let oldWord = try! NSRegularExpression(pattern:
        #"\b[Pp]rops?\b|[A-Za-z_]*(?:Props?(?![a-z])|(?<![a-z])props?(?=[A-Z_])|_props?\b)[A-Za-z_]*"#)

    /// The old words on `line` of the file at `path`, once the folder's spellings are taken out. In Swift's code,
    /// though never in a comment, the bare word `props` is the folder too: the engine's parameter is `props:` and
    /// the value handed to it is called the same.
    static func oldWords(in line: String, of path: String) -> [String] {
        var text = line
        if path.hasSuffix(".swift") {
            var code = text, comment = ""
            if let slashes = text.range(of: "//"), !text[..<slashes.lowerBound].hasSuffix(":") {
                code = String(text[..<slashes.lowerBound])
                comment = String(text[slashes.lowerBound...])
            }
            code = code.replacingOccurrences(of: #"\bprops\b"#, with: "", options: .regularExpression)
            text = code + comment
        }
        for spelling in theFolder { text = text.replacingOccurrences(of: spelling, with: " ") }
        let all = NSRange(text.startIndex..., in: text)
        return oldWord.matches(in: text, range: all).map { String(text[Range($0.range, in: text)!]) }
    }

    func testTheOldWordIsWhereTheListsSayAndNowhereElse() throws {
        var found: [String] = []
        var read = 0
        for name in Self.walked {
            let top = Self.root.appendingPathComponent(name)
            var files: [URL] = []
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: top.path, isDirectory: &isFolder) else { return XCTFail("\(name) is missing") }
            if isFolder.boolValue {
                let walk = try XCTUnwrap(FileManager.default.enumerator(at: top, includingPropertiesForKeys: nil))
                for case let file as URL in walk where !file.hasDirectoryPath { files.append(file) }
            } else {
                files = [top]
            }
            for file in files.sorted(by: { $0.path < $1.path }) {
                let path = String(file.path.dropFirst(Self.root.path.count + 1))
                if Self.leftAlone.contains(where: { $0.hasSuffix("/") ? path.hasPrefix($0) : path == $0 }) { continue }
                // A picture, a font or a sound is not text and holds no word.
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                read += 1
                for (n, line) in text.components(separatedBy: "\n").enumerated() {
                    if Self.aboutTheOldKey.contains(where: { $0.file == path && line.contains($0.holding) }) { continue }
                    let words = Self.oldWords(in: line, of: path)
                    if !words.isEmpty { found.append("\(path):\(n + 1): \(words.joined(separator: ", "))") }
                }
            }
        }
        XCTAssertGreaterThan(read, 1000, "the walk read the tree")
        XCTAssertEqual(found, [], "the old word for a cast member:\n" + found.prefix(40).joined(separator: "\n"))
    }

    func testTheRuleFindsTheOldWordAndLeavesTheFolder() {
        func words(_ line: String, _ path: String = "scene.toml") -> [String] { Self.oldWords(in: line, of: path) }
        XCTAssertEqual(words("prop = \"phone\""), ["prop"])
        XCTAssertEqual(words("# the props a scene uses, and a Prop"), ["props", "Prop"])
        XCTAssertEqual(words("let file = PropFile(url)", "a.swift"), ["PropFile"])
        XCTAssertEqual(words("tools: draw_prop, propPrompt, PropsTools", "a.swift"), ["draw_prop", "propPrompt", "PropsTools"])
        XCTAssertEqual(words("// its props are beside it", "a.swift"), ["props"])
        XCTAssertEqual(words("a property in proportion, proposed properly"), [])
        XCTAssertEqual(words("cast-member = \"phone\"   # from props/phone.toml, or --props <dir>"), [])
        XCTAssertEqual(words("loadDrawing(scene: url, props: props, into: propsFolder(of: scene))", "a.swift"), [])
        XCTAssertEqual(words("let props = folder.appendingPathComponent(\"props\")", "a.swift"), [])
        XCTAssertEqual(words("the props beside the scene", "a.md"), ["props"])
    }
}
