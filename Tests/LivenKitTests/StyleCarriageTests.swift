import XCTest
@testable import LivenKit

/// What a moved thing carries, from three places: its move's own `carriage`, its style's `[motion] carriage` and the
/// thing's own `carriage`, the nearest winning. A thing that writes none takes its move's and its style's together,
/// the style's use of a behavior standing in for the move's; a thing that writes one takes that list alone.
final class StyleCarriageTests: XCTestCase {
    func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-style-carriage-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("moves"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// A one-shape movie: a rect of flesh named `ball` with `act` on it, `top` at the file's top and `motion` as its
    /// style's `[motion]` override.
    func movie(_ act: String, top: String = "jaunt = 1", motion: String = "") -> String {
        let style = motion.isEmpty ? "" : "[style]\nmotion = { \(motion) }\n"
        return "size = [800, 600]\nfps = 30\nend = 4\n\(top)\n\(style)\n[[shape]]\nid = \"ball\"\nkind = \"rect\"\ncolor = \"blue\"\nmaterial = \"flesh\"\nat = [400, 300]\nsize = [100, 60]\n\(act)\n"
    }

    func load(_ text: String, in dir: URL, moves: [String: String] = [:]) throws -> Scene {
        for (name, move) in moves {
            try move.write(to: dir.appendingPathComponent("moves/\(name).toml"), atomically: true, encoding: .utf8)
        }
        let url = dir.appendingPathComponent("s-\(UUID().uuidString).liven")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    func refusal(_ text: String, in dir: URL) -> String {
        let url = dir.appendingPathComponent("s-\(UUID().uuidString).liven")
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            _ = try loadDrawing(scene: url)
            return ""
        } catch { return "\(error)" }
    }

    func frame(_ drawing: Scene, _ t: Double) throws -> Data {
        try XCTUnwrap(try drawing.image(at: t, scale: 1, ground: true).dataProvider?.data) as Data
    }

    /// Every behavior a move carried to `ball`, by the frame key its link is on.
    func carried(_ s: Scene) -> [String: [String]] {
        var out: [String: [String]] = [:]
        for (key, chain) in s.actors[0].frame {
            let names = chain.filter { $0.carrier != nil }.compactMap(\.carriage)
            if !names.isEmpty { out[key] = names }
        }
        return out
    }

    /// An enter that brings no carriage, half a second long.
    static let bare = """
        role = "enter"
        summary = "Flies in and lands hard."
        dur = 0.5
        ease = "in-cubic"

        [acts]
        fly = { land = "$end", flight = "$dur", from = [-300, 0], ease = "$ease" }
        """

    func testAStylesCarriageRidesANamedMoveAndNothingElse() throws {
        let dir = try folder()
        let motion = "jaunt = 0.5, carriage = [\"settle\"]"
        let s = try load(movie("enter = { move = \"bare\", at = 1 }", top: "", motion: motion), in: dir, moves: ["bare": Self.bare])
        let chain = try XCTUnwrap(s.actors[0].frame["skew"])
        XCTAssertEqual(chain.map(\.carrier), ["enter"])
        XCTAssertEqual(chain.map(\.carriage), ["settle"])
        let window = try XCTUnwrap(chain[0].window)
        XCTAssertEqual(window.lowerBound, 1, accuracy: 1e-12)
        XCTAssertEqual(window.upperBound, 1.5 + LivenKit.Move.settle, accuracy: 1e-12)
        // A built-in move that brings none of its own takes the style's too.
        let slid = try load(movie("enter = { move = \"slide-in\", at = 1 }", top: "", motion: motion), in: dir)
        XCTAssertEqual(carried(slid), ["skew": ["settle"]])
        // Hand-written acts are no named move, so the thing takes nothing.
        let written = try load(movie("fly = { land = 1.5, flight = 0.5, from = [-300, 0] }", top: "", motion: motion), in: dir)
        XCTAssertTrue(written.actors[0].frame.isEmpty)
        // `liven style` shows the list, which is how a load's context changes with it.
        XCTAssertTrue(s.env.style.toml.contains("carriage = [\"settle\"]"), s.env.style.toml)
    }

    func testAThingsOwnCarriageReplacesItsMovesAndItsStyles() throws {
        let dir = try folder()
        let motion = "carriage = [\"settle\"]"
        let s = try load(movie("enter = { move = \"hop-in\", at = 1 }\ncarriage = [\"lean\"]", motion: motion), in: dir)
        XCTAssertEqual(carried(s), ["tilt": ["lean"]], "lean alone: neither the style's settle nor the move's")
        // With none of its own it takes its move's and its style's together.
        let both = try load(movie("enter = { move = \"hop-in\", at = 1 }", motion: "carriage = [\"lean\"]"), in: dir)
        XCTAssertEqual(carried(both), ["tilt": ["lean"], "skew": ["settle"]])
        // A group's `carriage` does not reach the things in it.
        let grouped = try load(movie("in = \"g\"\nenter = { move = \"hop-in\", at = 1 }") + "\n[group.g]\nat = [0, 0]\ncarriage = []\n", in: dir)
        XCTAssertEqual(carried(grouped), ["skew": ["settle"]])
    }

    func testAnEmptyCarriageDrawsThePlainMove() throws {
        let dir = try folder()
        let plain = BuiltInMoves.hopIn.replacingOccurrences(of: "carriage = [\"settle\"]\n", with: "")
        XCTAssertNotEqual(plain, BuiltInMoves.hopIn)
        let none = try load(movie("enter = { move = \"hop-in\", at = 1 }\ncarriage = []"), in: dir, moves: ["plain-hop": plain])
        XCTAssertEqual(carried(none), [:])
        let bare = try load(movie("enter = { move = \"plain-hop\", at = 1 }"), in: dir)
        for k in 0..<120 { XCTAssertEqual(try frame(none, Double(k) / 30), try frame(bare, Double(k) / 30), "frame \(k)") }
        // The move's own settle shows where the thing does not take it off.
        let own = try load(movie("enter = { move = \"hop-in\", at = 1 }"), in: dir)
        XCTAssertEqual(carried(own), ["skew": ["settle"]])
        XCTAssertTrue(try (0..<120).contains { try frame(own, Double($0) / 30) != frame(bare, Double($0) / 30) })
        // A thing with a `carriage` and nothing else of Bingo still reads: the key never reaches a reader.
        XCTAssertNoThrow(try load(movie("carriage = []", top: ""), in: dir))
        XCTAssertNoThrow(try load(movie("in = \"g\"", top: "") + "\n[group.g]\nat = [0, 0]\ncarriage = [\"settle\"]\n", in: dir))
    }

    func testTheStylesUseOfABehaviorStandsInForTheMoves() throws {
        let dir = try folder()
        let act = "enter = { move = \"hop-in\", at = 1 }"
        let styled = try load(movie(act, motion: "carriage = [{ use = \"settle\", amount = 0.2 }]"), in: dir)
        XCTAssertEqual(carried(styled), ["skew": ["settle"]], "settle once")
        // At 0.2: the run a thing gets that writes that amount itself, and not the move's own default.
        func skew(_ s: Scene) throws -> [Bingo.Value?] { try XCTUnwrap(s.run(of: .named("ball"), key: "skew")).values }
        let own = try load(movie(act + "\ncarriage = [{ use = \"settle\", amount = 0.2 }]"), in: dir)
        let moves = try load(movie(act), in: dir)
        XCTAssertEqual(try skew(styled), try skew(own))
        XCTAssertNotEqual(try skew(styled), try skew(moves))
        // A movie turns its style's carriage off whole, which leaves each move's own.
        let off = try load(movie(act, motion: "carriage = []"), in: dir)
        XCTAssertEqual(try skew(off), try skew(moves))
    }

    func testWhatIsNoCarriageBehaviorIsRefused() throws {
        let dir = try folder()
        let act = "enter = { move = \"hop-in\", at = 1 }"
        let there = "(there are: lean, stretch, settle, trail, roll, face)"
        XCTAssertTrue(refusal(movie(act + "\ncarriage = [\"bob\"]"), in: dir).contains("`shape[0].carriage` names `bob`, which is no carriage behavior \(there)"), refusal(movie(act + "\ncarriage = [\"bob\"]"), in: dir))
        XCTAssertTrue(refusal(movie(act + "\ncarriage = [\"nope\"]"), in: dir).contains("names `nope`, which is no carriage behavior"))
        XCTAssertTrue(refusal(movie(act, motion: "carriage = [\"bob\"]"), in: dir).contains("`[motion].carriage` names `bob`, which is no carriage behavior \(there)"), refusal(movie(act, motion: "carriage = [\"bob\"]"), in: dir))
        let word = refusal(movie(act + "\ncarriage = \"settle\""), in: dir)
        XCTAssertTrue(word.contains("`shape[0].carriage` is a list of the carriage behaviors"), word)
        let styled = refusal(movie(act, motion: "carriage = \"settle\""), in: dir)
        XCTAssertTrue(styled.contains("carriage` is a list of the carriage behaviors"), styled)
        // A movie's top level takes none.
        XCTAssertFalse(refusal(movie(act, top: "carriage = [\"settle\"]"), in: dir).isEmpty)
    }

    func testAMovieAtJauntZeroTakesNoneOfItsStylesCarriage() throws {
        let dir = try folder()
        let act = "enter = { move = \"slide-in\", at = 1 }"
        let with = try load(movie(act, top: "jaunt = 0", motion: "jaunt = 0.5, carriage = [\"settle\"]"), in: dir)
        let without = try load(movie(act, top: "jaunt = 0", motion: "jaunt = 0.5"), in: dir)
        XCTAssertEqual(carried(with), [:])
        XCTAssertEqual(with.frameKeys, without.frameKeys, "the same pictures")
        // A thing that writes a `jaunt` of its own brings it back.
        let lively = try load(movie(act + "\njaunt = 0.5", top: "jaunt = 0", motion: "carriage = [\"settle\"]"), in: dir)
        XCTAssertEqual(carried(lively), ["skew": ["settle"]])
        // The move's own is unchanged by this.
        let hop = try load(movie("enter = { move = \"hop-in\", at = 1 }", top: "jaunt = 0", motion: "carriage = [\"lean\"]"), in: dir)
        XCTAssertEqual(carried(hop), ["skew": ["settle"]])
    }

    func testAStylesTrailGoesToASpritesPartsAndIsLeftOutElsewhere() throws {
        try requireCarried("neomod")
        let dir = try folder()
        let motion = "[style]\nname = \"neomod\"\nmotion = { carriage = [\"trail\"] }\n"
        let head = "size = [1400, 1000]\nfps = 30\nend = 4\njaunt = 1\n" + motion
        let sprite = "\n[[shape]]\ncast-member = \"gal\"\nid = \"gal\"\nat = [700, 700]\nsize = 400\nenter = { move = \"slide-in\", at = 1 }\n"
        let s = try load(head + sprite, in: dir)
        XCTAssertTrue(s.groups.contains { g in g.frame["tilt"]?.contains { $0.carriage == "trail" } == true }, "a part of the sprite trails")
        let disc = "\n[[shape]]\nkind = \"disc\"\nid = \"disc\"\ncolor = \"blue\"\nat = [400, 500]\nsize = 40\nenter = { move = \"slide-in\", at = 1 }\n"
        XCTAssertTrue(try load(head + disc, in: dir).actors[0].frame.isEmpty)
    }
}
