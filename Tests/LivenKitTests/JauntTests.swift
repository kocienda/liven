import XCTest
@testable import LivenKit

/// The `jaunt` dial: where a thing's is read from, the nearest of its own, its groups', the movie's and its style's;
/// what is refused; `jaunt()` in a formula and in a move's arithmetic; and `liven check`'s `jaunt:` line.
final class JauntTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-jaunt-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("moves"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, member: String? = nil, move: String? = nil) throws -> Scene {
        if let member { try Data(member.utf8).write(to: scratch.appendingPathComponent("props/thing.toml")) }
        if let move { try Data(move.utf8).write(to: scratch.appendingPathComponent("moves/wind.toml")) }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    /// A movie in `neomod` with `top` at its top level and `style` in its `[style]`, and `things` after.
    func movie(top: String = "", style: String = "", _ things: String) -> String {
        "size = [400, 300]\nend = 1\n\(top)\n[style]\nname = \"neomod\"\n\(style)\n" + things
    }

    func disc(_ id: String, _ keys: String = "") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"blue\"\nat = [100, 100]\nsize = 40\n\(keys)\n"
    }

    func jaunt(_ s: Scene, _ name: String) throws -> Double {
        s.jaunt(of: try XCTUnwrap(s.named[name], "no thing `\(name)`"))
    }

    /// The number a value is; nil for any other value.
    func number(_ v: Bingo.Value??) -> Double? {
        if case .number(let n)?? = v { return n }
        return nil
    }

    // MARK: - Where it is read from

    func testAThingWithNoneAnywhereHasNone() throws {
        let s = try scene(movie(style: "motion = { jaunt = 0 }", disc("a")))
        XCTAssertEqual(try jaunt(s, "a"), 0)
        XCTAssertNil(s.jaunt)
        XCTAssertEqual(s.env.style.motion.jaunt, 0)
    }

    /// The decision changed in the jaunt-manner work: Neomod once wrote no jaunt, so no look moved; it now writes its
    /// settled number, low, below the manner's full measure of 1, and carries no carriage of its own.
    func testNeomodsJauntIsSettledLowAndItCarriesNothing() throws {
        let s = try scene(movie(disc("a")))
        XCTAssertEqual(s.env.style.motion.jaunt, 0.25, "Neomod's jaunt was settled at 0.25 on its spike")
        XCTAssertLessThan(s.env.style.motion.jaunt, 1)
        XCTAssertEqual(try jaunt(s, "a"), 0.25, "a thing with none of its own takes the style's")
        let names = s.env.style.motion.carriage.compactMap { ($0 as? String) ?? (($0 as? [String: Any])?["use"] as? String) }
        XCTAssertFalse(names.contains("stretch"), "Neomod's carriage never holds stretch")
        XCTAssertFalse(names.contains("trail"), "Neomod's carriage never holds trail")
        XCTAssertTrue(s.env.style.motion.carriage.isEmpty, "Neomod carries nothing of its own")
    }

    /// Every other look, carried or in a preset, stands still: jaunt 0 and no carriage.
    func testEveryOtherStyleReadsNoJauntAndNoCarriage() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var styles: [Style] = [try Style.load(name: "tug", dir: nil, overrides: [:]),
                               try Style.load(name: "liven", dir: nil, overrides: [:])]
        for file in ["Presets/tug/styles/tug.toml", "Presets/tug/styles/paper.toml", "Presets/tooled/styles/tooled/style.toml"] {
            styles.append(try Style.load(name: package.appendingPathComponent(file).path, dir: nil, overrides: [:]))
        }
        let carried = package.appendingPathComponent("Sources/LivenKit/Styles")
        for folder in try FileManager.default.contentsOfDirectory(atPath: carried.path) where folder != "neomod" && !folder.hasPrefix(".") {
            let file = carried.appendingPathComponent(folder).appendingPathComponent("style.toml")
            if FileManager.default.fileExists(atPath: file.path) {
                styles.append(try Style.load(name: file.path, dir: nil, overrides: [:]))
            }
        }
        XCTAssertGreaterThanOrEqual(styles.count, 6)
        for style in styles {
            XCTAssertEqual(style.motion.jaunt, 0, "`\(style.name)` writes no jaunt")
            XCTAssertTrue(style.motion.carriage.isEmpty, "`\(style.name)` carries nothing")
        }
    }

    func testTheNearestWins() throws {
        let s = try scene(movie(top: "jaunt = 0.5", style: "motion = { jaunt = 1.5 }",
            disc("own", "jaunt = 2")
            + disc("movie's")
            + "\n[group.outer]\nat = [0, 0]\njaunt = 1\n[group.inner]\nat = [0, 0]\nin = \"outer\"\n"
            + disc("in-inner", "in = \"inner\"")
            + disc("in-inner-own", "in = \"inner\"\njaunt = 0")))
        XCTAssertEqual(try jaunt(s, "own"), 2, "its own first")
        XCTAssertEqual(try jaunt(s, "in-inner"), 1, "then the nearest group's above it that sets one")
        XCTAssertEqual(try jaunt(s, "inner"), 1)
        XCTAssertEqual(try jaunt(s, "in-inner-own"), 0, "a 0 of its own is its own")
        XCTAssertEqual(try jaunt(s, "movie's"), 0.5, "then the movie's, over its style's")
    }

    func testTheStylesWhereTheMovieSetsNone() throws {
        let s = try scene(movie(style: "motion = { jaunt = 1.5 }", disc("a")))
        XCTAssertEqual(try jaunt(s, "a"), 1.5, "a movie's `[style]` reaches the style's `[motion]`")
        XCTAssertEqual(s.movieJauntTaken, 1.5)
        XCTAssertNil(s.movieJaunt.own, "the movie writes none of its own")
        XCTAssertEqual(s.movieJaunt.style, 1.5)
    }

    func testAUsesJauntReachesEveryShapeOfItsMember() throws {
        let member = """
            [[shape]]
            kind = "disc"
            id = "dot"
            color = "blue"
            at = [0, 0]
            size = 20

            [[shape]]
            kind = "disc"
            id = "calm"
            color = "blue"
            at = [0, 0]
            size = 20
            jaunt = 0
            """
        let s = try scene(movie("[[shape]]\ncast-member = \"thing\"\nid = \"t\"\nat = [100, 100]\njaunt = 1.5\n"), member: member)
        XCTAssertEqual(try jaunt(s, "t"), 1.5)
        XCTAssertEqual(try jaunt(s, "t/dot"), 1.5, "a member's shape takes its use's")
        XCTAssertEqual(try jaunt(s, "t/calm"), 0, "and a shape of the member that sets its own keeps it")
    }

    // MARK: - What is refused

    func testOutsideNoughtToTwoIsRefused() throws {
        XCTAssertThrowsError(try scene(movie(disc("a", "jaunt = 2.5")))) { e in
            XCTAssertTrue("\(e)".contains("from 0 (true) to 2"), "\(e)")
        }
        XCTAssertThrowsError(try scene(movie(top: "\n[group.g]\nat = [0, 0]\njaunt = -0.1\n", disc("a", "in = \"g\"")))) { e in
            XCTAssertTrue("\(e)".contains("jaunt"), "\(e)")
        }
        XCTAssertThrowsError(try scene(movie(top: "jaunt = 3", disc("a"))))
        XCTAssertThrowsError(try scene(movie(style: "motion = { jaunt = 2.01 }", disc("a"))))
        XCTAssertThrowsError(try scene(movie(disc("a", "jaunt = \"lots\""))))
        XCTAssertNoThrow(try scene(movie(top: "jaunt = 2", disc("a", "jaunt = 0"))), "both ends are allowed")
    }

    // MARK: - The reader

    func testAFormulaReadsItsOwnAndANamedThingsJaunt() throws {
        let s = try scene(movie(top: "jaunt = 0.5",
            disc("a", "jaunt = 1.5\nframe = { tilt = \"= jaunt() / 2\" }")
            + disc("b", "frame = { tilt = \"= jaunt('a') / 2 + jaunt()\" }")))
        let a = try XCTUnwrap(s.run(of: .named("a"), key: "tilt")), b = try XCTUnwrap(s.run(of: .named("b"), key: "tilt"))
        XCTAssertEqual(number(a.values.first), 0.75)
        XCTAssertEqual(number(b.values.first), 0.75 + 0.5)
        XCTAssertEqual(number(a.values.last), 0.75, "fixed for the movie")
    }

    func testANamedReadOfNoThingIsRefused() throws {
        XCTAssertThrowsError(try scene(movie(disc("a", "frame = { opacity = \"= jaunt('nobody')\" }")))) { e in
            XCTAssertTrue("\(e)".contains("nobody"), "\(e)")
        }
    }

    func testAMovesArithmeticReadsTheJauntOfTheThingItIsUsedOn() throws {
        let move = """
            role = "enter"
            summary = "Appears over a time the dial lengthens."
            dur = 0.4

            [acts]
            appear = { at = "$at", dur = "= $dur + jaunt()", scale = 1 }
            """
        let s = try scene(movie(top: "jaunt = 0.5", style: "",
            disc("still", "jaunt = 0\nenter = \"wind\"") + disc("movie's", "enter = \"wind\"") + disc("own", "jaunt = 2\nenter = \"wind\"")), move: move)
        func dur(_ id: String) throws -> Double {
            guard case .appear(let e) = s.actor(try XCTUnwrap(s.named[id])).enter else { XCTFail("`\(id)` appears"); return 0 }
            return e.dur
        }
        XCTAssertEqual(try dur("still"), 0.4, accuracy: 1e-12, "at jaunt 0 the move is the move it was")
        XCTAssertEqual(try dur("movie's"), 0.9, accuracy: 1e-12)
        XCTAssertEqual(try dur("own"), 2.4, accuracy: 1e-12)
    }

    func testAMovesWindFollowsTheDial() throws {
        let move = """
            role = "enter"
            summary = "Appears after winding back by the law's share at the dial."
            dur = 0.5

            [acts]
            appear = { at = "$at", dur = "$dur", scale = 0.6, ease = { anticipate = "= 0.08 * jaunt()" } }
            """
        let s = try scene(movie(top: "jaunt = 1", style: "",
            disc("true", "jaunt = 0\nenter = \"wind\"") + disc("movie's", "enter = \"wind\"") + disc("most", "jaunt = 2\nenter = \"wind\"")), move: move)
        func ease(_ id: String) throws -> Curve? {
            guard case .appear(let e) = s.actor(try XCTUnwrap(s.named[id])).enter else { XCTFail("`\(id)` appears"); return nil }
            return e.ease
        }
        XCTAssertEqual(try ease("true"), .anticipate(share: 0, back: false), "at jaunt 0 it is the plain ease")
        XCTAssertEqual(try ease("movie's"), .anticipate(share: 0.08, back: false))
        XCTAssertEqual(try ease("most"), .anticipate(share: 0.16, back: false))
        let plain = Curve.power(.cubic, .out)
        for u in stride(from: 0.0, through: 1, by: 0.05) {
            XCTAssertEqual(try XCTUnwrap(try ease("true")).value(u), plain.value(u), accuracy: 1e-12)
        }
    }

    func testOutsideAFrameOrAMoveItIsRefused() {
        XCTAssertThrowsError(try Bingo.evaluate("= jaunt()", in: Bingo.Scope()))
        var scope = Bingo.Scope()
        scope.jaunt = 1
        XCTAssertEqual(number(.some(try Bingo.evaluate("= 0.08 * jaunt()", in: scope))), 0.08)
        XCTAssertThrowsError(try Bingo.evaluate("= jaunt('ball')", in: scope), "a named thing is read in a frame")
        XCTAssertThrowsError(try Bingo.evaluate("= jaunt(1)", in: scope))
    }

    // MARK: - The check line

    func testTheCheckLineSaysTheMoviesAndHowManySetTheirOwn() throws {
        let still = "motion = { jaunt = 0 }"
        XCTAssertFalse(try scene(movie(style: still, disc("a"))).summary.contains { $0.hasPrefix("jaunt:") }, "no line where every thing's is 0")
        XCTAssertFalse(try scene(movie(top: "jaunt = 0", disc("a", "jaunt = 0"))).summary.contains { $0.hasPrefix("jaunt:") })
        XCTAssertTrue(try scene(movie(top: "jaunt = 1", disc("a"))).summary.contains("jaunt: 1 (the movie's)"))
        XCTAssertTrue(try scene(movie(style: "motion = { jaunt = 0.5 }", disc("a"))).summary.contains("jaunt: 0.5 (the style's)"))
        XCTAssertTrue(try scene(movie(style: still, disc("a", "jaunt = 1.25") + disc("b", "jaunt = 0"))).summary.contains("jaunt: 0 (none set), 2 things set their own"))
        XCTAssertTrue(try scene(movie(disc("a", "jaunt = 1"))).summary.contains("jaunt: 0.25 (the style's), 1 thing sets its own"), "Neomod's own")
        XCTAssertTrue(try scene(movie(top: "jaunt = 0.5", disc("a", "jaunt = 1"))).summary.contains("jaunt: 0.5 (the movie's), 1 thing sets its own"))
    }
}
