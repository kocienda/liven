import XCTest
@testable import LivenKit

/// Each of the twelve behaviors Liven carried before the set grew to its families draws what it drew: a movie that uses
/// one, at its defaults and with every param given, holds the same values frame by frame whether the behavior is the
/// built-in or a verbatim copy of its old file.
///
/// `Fixtures/behaviors-twelve/` holds those twelve files exactly as `BuiltInBehaviors.swift` held them, `wiggle`'s as
/// `jitter.toml`, the name it is carried under. It is never edited: it is what the built-ins are held to.
final class BehaviorsKeptTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/behaviors-twelve")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-behaviors-kept-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 3\n"

    func disc(_ id: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"blue\"\nat = [400, 400]\nsize = 40\n\(keys)\n"
    }

    /// A leader that moves, for the behaviors that read a thing.
    let leader = "\n[[shape]]\nkind = \"disc\"\nid = \"leader\"\ncolor = \"red\"\nat = [200, 300]\nsize = 30\nmove = { at = 0.2, dur = 2, to = [800, 650], ease = \"in-out-cubic\" }\n"
    /// A ball that flies in and lands, for `ripple`.
    let ball = "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"red\"\nat = [600, 500]\nsize = 30\nfly = { land = 1.1, flight = 0.8, from = [600, -100] }\n"
    /// An outline to ride.
    let ring = "\n[[shape]]\nkind = \"disc\"\nid = \"ring\"\ncolor = \"gray\"\nat = [500, 500]\nsize = 500\n"

    /// One movie a behavior is held in: the text with the behavior's use, the things it is read on.
    struct Case {
        let name: String
        let defaults: String
        let given: String
        var extra = ""
        var physics = false
        var things: [String] = ["mover"]
        /// The name a movie of the built-in writes, where the built-in was renamed: read through the upgrade.
        var written: String? = nil
    }

    var cases: [Case] {
        let flockShape = { (use: String) in
            "\n[[shape]]\nkind = \"disc\"\nid = \"bird\"\neach = 6\ncolor = \"blue\"\nsize = 12\nat = \"= [500 + 60 * cos(i * 97), 500 + 60 * sin(i * 97)]\"\nmove = { at = 0, dur = 0.5, to = \"= [560 + 60 * cos(i * 97), 520 + 60 * sin(i * 53)]\", ease = \"linear\" }\nbehave = \(use)\n"
        }
        return [
            Case(name: "orbit", defaults: "{ use = \"orbit\", around = [500, 500] }",
                 given: "{ use = \"orbit\", around = \"leader\", radius = 90, period = 1.5, phase = 30 }", extra: leader),
            Case(name: "follow", defaults: "{ use = \"follow\", of = \"leader\" }",
                 given: "{ use = \"follow\", of = \"leader\", lag = 0.35, offset = [10, -5] }", extra: leader),
            Case(name: "look-at", defaults: "{ use = \"look-at\", target = [800, 200] }",
                 given: "{ use = \"look-at\", target = \"leader\", offset = 15 }", extra: leader),
            // A movie that writes `wiggle` reads it as `jitter`, and draws what the old file drew.
            Case(name: "jitter", defaults: "\"jitter\"", given: "{ use = \"jitter\", amount = 20, speed = 2, seed = 3 }", written: "wiggle"),
            Case(name: "drift", defaults: "\"drift\"", given: "{ use = \"drift\", distance = 40, turn = 5, speed = 0.5, seed = 2 }"),
            Case(name: "bob", defaults: "\"bob\"", given: "{ use = \"bob\", height = 30, period = 0.8, phase = 45 }"),
            Case(name: "ripple", defaults: "{ use = \"ripple\", of = \"ball\" }",
                 given: "{ use = \"ripple\", of = \"ball\", height = 30, speed = 400, period = 0.4, decay = 3 }", extra: ball),
            Case(name: "ride", defaults: "{ use = \"ride\", thing = \"ring\" }",
                 given: "{ use = \"ride\", thing = \"ring\", speed = 200, turns = 0.5, start = 0.1, face = \"yes\" }", extra: ring),
            Case(name: "fall", defaults: "\"fall\"", given: "{ use = \"fall\", from = 0.5, gravity = [0, 1000] }", physics: true),
            Case(name: "bounce", defaults: "\"bounce\"",
                 given: "{ use = \"bounce\", from = 0.2, gravity = [0, 1200], bounce = 0.5, friction = 0.3 }", physics: true),
            Case(name: "spring-to", defaults: "{ use = \"spring-to\", to = [700, 700] }",
                 given: "{ use = \"spring-to\", to = \"leader\", from = 0.3, stiffness = 80, damping = 3, length = 20 }", extra: leader, physics: true),
            Case(name: "flock", defaults: flockShape("\"flock\""),
                 given: flockShape("{ use = \"flock\", from = 0.2, radius = 300, separation = 2, alignment = 3, cohesion = 0.5, speed = 150 }"),
                 physics: true, things: (1...6).map { "bird-\($0)" }),
        ]
    }

    /// The movie of `c` with `use` as its thing's `behave`.
    func movie(_ c: Case, _ use: String) -> String {
        let walls = c.physics ? "[physics]\nwalls = true\n" : ""
        let body = c.name == "flock" ? use : disc("mover", "behave = \(use)")
        return head + walls + c.extra + body
    }

    func testTheTwelveDrawWhatTheyDrew() throws {
        for c in cases {
            let folder = fixtures
            let old = try Behavior(name: c.name, text: String(contentsOf: folder.appendingPathComponent("\(c.name).toml"), encoding: .utf8), at: nil)
            let keys = c.physics ? ["at"] : old.frame.keys.sorted()
            for use in [c.defaults, c.given] {
                let text = movie(c, use)
                let url = scratch.appendingPathComponent("\(c.name).liven")
                // The built-in, under the name a movie wrote it by.
                let builtText = c.written.map { text.replacingOccurrences(of: "\"\(c.name)\"", with: "\"\($0)\"") } ?? text
                if let w = c.written { XCTAssertTrue(builtText.contains("\"\(w)\""), builtText) }
                let built = try loadDrawing(text: builtText, at: url)
                let kept = try loadDrawing(text: text, at: url, behaviors: folder)
                for thing in c.things {
                    for key in keys {
                        let a = try XCTUnwrap(built.run(of: .named(thing), key: key), "\(c.name) \(thing).\(key)")
                        let b = try XCTUnwrap(kept.run(of: .named(thing), key: key), "\(c.name) \(thing).\(key) of the old file")
                        XCTAssertEqual(a.values.count, 91, "\(c.name): three seconds at 30 fps")
                        XCTAssertEqual(a, b, "\(c.name) with `\(use)`: \(thing).\(key)")
                    }
                }
            }
        }
    }

    /// The old file is what is read where the folder is given: the test would hold nothing if the built-in won.
    func testTheOldFileWinsWhereItIsGiven() throws {
        let folder = scratch.appendingPathComponent("changed")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "summary = \"Changed.\"\n[params]\nheight = 20\nperiod = 1\nphase = 0\n[frame]\nat = \"= pose + [0, 2 * $height]\"\n"
            .write(to: folder.appendingPathComponent("bob.toml"), atomically: true, encoding: .utf8)
        let text = head + disc("mover", "behave = \"bob\"")
        let url = scratch.appendingPathComponent("bob.liven")
        let built = try XCTUnwrap(try loadDrawing(text: text, at: url).run(of: .named("mover"), key: "at"))
        let changed = try XCTUnwrap(try loadDrawing(text: text, at: url, behaviors: folder).run(of: .named("mover"), key: "at"))
        XCTAssertNotEqual(built, changed)
    }
}
