import XCTest

/// The registry of the Complete Cast Milestones, `notes/ccm/registry.tsv`, held
/// against the built-in cast as it stands in the three styles' `props/`. A
/// member has landed when it has a file in all three; no list says so by hand,
/// so this is where landed is worked out. A member added to the cast without a
/// registry row is a red test here.
final class CastRegistryTests: XCTestCase {

    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    static let ccm = root.appendingPathComponent("notes/ccm")

    static let styles = ["tooled", "default", "neomod"]

    /// Whether m2 has had its naming pass, which its names are then held to.
    static let m2Named = true

    struct Row {
        let name: String
        let milestone: String
    }

    /// Reads a tab-separated file of `ccm/` as rows of fields, its header left out.
    static func table(_ file: String) throws -> [[String]] {
        let text = try String(contentsOf: ccm.appendingPathComponent(file), encoding: .utf8)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        return lines.dropFirst().map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
    }

    static func registry() throws -> [Row] {
        try table("registry.tsv").map { Row(name: $0[0], milestone: $0[1]) }
    }

    /// The names of one style's `props/`.
    static func cast(_ style: String) throws -> Set<String> {
        let folder = root.appendingPathComponent("Sources/LivenKit/Styles/\(style)/props")
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        return Set(files.filter { $0.hasSuffix(".toml") }.map { String($0.dropLast(5)) })
    }

    func testEveryCastFileIsARegistryRow() throws {
        let names = Set(try Self.registry().map(\.name))
        for style in Self.styles {
            let stray = try Self.cast(style).subtracting(names).sorted()
            XCTAssertEqual(stray, [], "\(style)/props/ holds members `notes/ccm/registry.tsv` has no row for")
        }
    }

    func testTheLandedAreCountedByMilestone() throws {
        let rows = try Self.registry()
        let casts = try Self.styles.map(Self.cast)
        let landed = casts.dropFirst().reduce(casts[0]) { $0.intersection($1) }
        var counts: [String: (landed: Int, all: Int)] = [:]
        for row in rows {
            let count = counts[row.milestone] ?? (0, 0)
            counts[row.milestone] = (count.landed + (landed.contains(row.name) ? 1 : 0), count.all + 1)
        }
        for milestone in counts.keys.sorted() {
            let count = counts[milestone]!
            print("CastRegistryTests: \(milestone) \(count.landed) of \(count.all) landed")
        }
        let m1 = rows.filter { $0.milestone == "m1" }
        XCTAssertEqual(counts["m1"]?.landed, m1.count, "m1 is complete: every m1 member has a file in all three styles")
        XCTAssertEqual(Set(try Self.table("m1.tsv").map { $0[0] }), Set(m1.map(\.name)), "`m1.tsv` and the registry's m1 rows name the same members")
    }

    func testEveryNameIsWrittenToTheRule() throws {
        let rows = try Self.registry()
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789-")
        for row in rows {
            XCTAssertTrue(!row.name.isEmpty && row.name.allSatisfy(allowed.contains), "`\(row.name)` is not lowercase letters, digits and hyphens")
            XCTAssertFalse(row.name.hasPrefix("-") || row.name.hasSuffix("-") || row.name.contains("--"), "`\(row.name)` has an empty word")
            XCTAssertFalse(row.name.hasPrefix("my-"), "`\(row.name)`: a `my-` name is kept for the tests' own props")
        }
        let twice = Dictionary(grouping: rows, by: \.name).filter { $0.value.count > 1 }.keys.sorted()
        XCTAssertEqual(twice, [], "names that appear twice in the registry")
    }

    /// The part of the naming rule a machine can check that only m2 has had its
    /// pass for: at most three words, and no joining word or possessive.
    func testTheM2NamesAreShort() throws {
        try XCTSkipUnless(Self.m2Named, "held once the naming pass of CCM 0.5 is applied to m2")
        let joins: Set<String> = ["with", "and", "of", "in", "on"]
        let possessives = try Self.possessives()
        for row in try Self.registry() where row.milestone == "m2" {
            let words = row.name.split(separator: "-").map(String.init)
            XCTAssertLessThanOrEqual(words.count, 3, "`\(row.name)` has more than three words")
            let joined = words.dropFirst().dropLast().filter(joins.contains)
            XCTAssertEqual(joined, [], "`\(row.name)` holds a joining word")
            XCTAssertEqual(words.filter(possessives.contains), [], "`\(row.name)` holds a possessive")
        }
    }

    /// The possessives the emoji's own names write (`man’s shoe`), each as the
    /// hyphenated word a member's name would carry (`mans`).
    static func possessives() throws -> Set<String> {
        var words: Set<String> = []
        for source in try table("xref-m2-emoji.tsv").map({ $0[0].lowercased() }) {
            for word in source.split(whereSeparator: { $0 == " " || $0 == "-" }) {
                for mark in ["’s", "'s"] where word.hasSuffix(mark) {
                    words.insert(String(word.dropLast(2)).filter(\.isLetter) + "s")
                }
            }
        }
        return words
    }
}
