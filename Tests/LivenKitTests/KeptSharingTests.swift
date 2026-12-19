import XCTest
@testable import LivenKit

/// A use's kept `let`s are shared with every use whose inputs to each are the same (`Program.letReads`,
/// `CastMembers.KeptCell`), and come out exactly as they do worked out by each use alone: over the examples, over a
/// member whose uses differ in a param one `let` reads and another does not and stand in shots with beats of their own,
/// and over the individual.
final class KeptSharingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-kept-sharing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// Every kept table a scene's formulas read, by the formula's path, each value written out so a NaN compares.
    static func tables(_ scene: Scene) -> [String: [String: String]] {
        var out: [String: [String: String]] = [:]
        for (path, k) in KeptReadsTests.kept(scene) {
            out[path] = Dictionary(uniqueKeysWithValues: k.scope.kept.map { ($0.key.text, "\($0.value)") })
        }
        return out
    }

    /// The movie loaded with its kept `let`s shared and again with each use working its own out.
    func loads(_ url: URL) throws -> (shared: Scene, alone: Scene) {
        let shared = try XCTUnwrap(try loadDrawing(scene: url) as? Scene, url.lastPathComponent)
        let alone = try XCTUnwrap(try KeptSharing.withheld { try loadDrawing(scene: url) } as? Scene, url.lastPathComponent)
        return (shared, alone)
    }

    /// The two loads' formulas' kept tables equal value for value. How many values were compared.
    @discardableResult
    func assertSharedEqualsAlone(_ shared: Scene, _ alone: Scene, _ name: String, file: StaticString = #filePath, line: UInt = #line) -> Int {
        XCTAssertTrue(shared.env.sharesKept, name, file: file, line: line)
        XCTAssertFalse(alone.env.sharesKept, name, file: file, line: line)
        let a = Self.tables(shared), b = Self.tables(alone)
        XCTAssertEqual(Set(a.keys), Set(b.keys), name, file: file, line: line)
        for (path, table) in a { XCTAssertEqual(table, b[path], "\(name): \(path)", file: file, line: line) }
        return a.values.reduce(0) { $0 + $1.count }
    }

    func testEveryExampleSharedEqualsAlone() throws {
        for name in ChangeSpanTests.sweep {
            let url = package.appendingPathComponent("Examples").appendingPathComponent(name)
            let (shared, alone) = try loads(url)
            assertSharedEqualsAlone(shared, alone, name)
            // No example's formulas read a member's kept `let` today, so each is held to the same pictures too.
            try assertSame(shared, alone, name, every: 60)
        }
    }

    /// Two shots, each reading the markers from its own start, and three uses of one member: `wide` reads `$size`,
    /// a beat and a shot's marker, `far` reads the light, `deep` reads `wide`, and `plain` reads none of them, so the
    /// uses share some values and not others.
    func testUsesThatDifferShareOnlyWhatTheyReadAlike() throws {
        try """
        bingo = \"\"\"
        let plain = 3 * 4
        let wide = $size * 2 + start + two
        let far = light_amount * 10
        let deep = wide + plain
        \"\"\"

        [params]
        size = 20

        [[shape]]
        kind = "disc"
        color = "red"
        size = "$size"
        at = ["= deep + far", 0]
        frame.opacity = "= 0.5 + 0 * plain"
        """.write(to: scratch.appendingPathComponent("props/dot.toml"), atomically: true, encoding: .utf8)
        try """
        size = [600, 400]
        fps = 10

        [beats]
        start = 0.2

        [shots]

        [shot.one]
        kind = "graphic"
        length = 1

          [[shot.one.shape]]
          cast-member = "dot"
          at = [100, 200]
          with = { size = 10 }

          [[shot.one.shape]]
          cast-member = "dot"
          at = [300, 200]
          with = { size = 30 }

        [shot.two]
        kind = "graphic"
        length = 1

          [shot.two.light]
          sky = "#b9dfea"
          amount = 0.3

          [[shot.two.shape]]
          cast-member = "dot"
          at = [100, 200]
          with = { size = 10 }
        """.write(to: scratch.appendingPathComponent("dots.liven"), atomically: true, encoding: .utf8)
        let (shared, alone) = try loads(scratch.appendingPathComponent("dots.liven"))
        XCTAssertGreaterThan(assertSharedEqualsAlone(shared, alone, "dots"), 0)
        try assertSame(shared, alone, "dots")
    }

    /// The individual, a large member with a long block: two uses in two shots that differ in params its block reads.
    static func individuals(package: URL) -> String {
        let castings = package.appendingPathComponent("reels/people-castings.liven").path
        return """
        refer = "\(castings)"
        size = [960, 540]
        fps = 10

        [style]
        name = "neomod"

        [camera]
        kind = "orthographic"

        [shots]

        [shot.plain]
        kind = "graphic"
        length = 0.2

          [[shot.plain.shape]]
          like = "jobs"
          at = [480, 270]
          size = 200

        [shot.changed]
        kind = "graphic"
        length = 0.2

          [[shot.changed.shape]]
          like = "jobs"
          at = [480, 270]
          size = 200
          with = { head = 49, jaw_w = 0.6, mood = "intent" }
        """
    }

    func testTheIndividualSharedEqualsAlone() throws {
        try Self.individuals(package: package).write(to: scratch.appendingPathComponent("individuals.liven"), atomically: true, encoding: .utf8)
        let (shared, alone) = try loads(scratch.appendingPathComponent("individuals.liven"))
        XCTAssertGreaterThan(assertSharedEqualsAlone(shared, alone, "individuals"), 0)
    }
}
