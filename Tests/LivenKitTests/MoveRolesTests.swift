import XCTest
@testable import LivenKit

/// What a move file may hold beyond one act: the `travel` role, which names a trip from one place to another and
/// becomes a `move`; `accent` entries beside its role's act; and the carriage it brings, behaviors held to the move's
/// own stretch. And `arc` on a `fly` and an `exit`, which lifts the way as a `move`'s does.
final class MoveRolesTests: XCTestCase {
    /// A folder with a `moves/` in it, for a scene with moves of its own.
    func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-move-roles-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("moves"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// A one-shape scene, its shape named `ball`, with `act` on it and `top` at the file's top.
    func scene(_ act: String, top: String = "") -> String {
        "size = [400, 400]\nfps = 30\nend = 4\n\(top)\n[[shape]]\nid = \"ball\"\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\n\(act)\n"
    }

    /// The scene `text` loaded from `dir`, with `moves` written into its `moves/` first.
    func load(_ text: String, in dir: URL, moves: [String: String] = [:]) throws -> Scene {
        for (name, move) in moves {
            try move.write(to: dir.appendingPathComponent("moves/\(name).toml"), atomically: true, encoding: .utf8)
        }
        let url = dir.appendingPathComponent("s.liven")
        try text.write(to: url, atomically: true, encoding: .utf8)
        let drawing = try loadDrawing(scene: url)
        return try XCTUnwrap(drawing as? Scene)
    }

    func frame(_ drawing: Scene, _ t: Double) throws -> Data {
        try XCTUnwrap(try drawing.image(at: t, scale: 1, ground: true).dataProvider?.data) as Data
    }

    static let glide = """
        role = "travel"
        summary = "A straight eased trip."
        dur = 0.8

        [acts]
        move = { at = "$at", dur = "$dur", to = "$to", ease = "$ease" }
        """

    /// A trip whose time is its distance over 100 px a second, and which says where it started.
    static let paced = """
        role = "travel"
        summary = "A trip timed by its distance."
        dur = 1

        [acts]
        move = { at = "$at", dur = "= $distance / 100", to = "$to", tilt = "= x($start)" }
        """

    func testATravelMoveIsTheMoveItWrites() throws {
        let dir = try folder()
        let named = try load(scene("travel = { move = \"glide\", to = [300, 260], at = 1 }"), in: dir, moves: ["glide": Self.glide])
        let written = try load(scene("move = { at = 1, dur = 0.8, to = [300, 260], ease = \"in-out-cubic\" }"), in: dir)
        for t in [0.5, 1.2, 1.5, 1.8, 2.5] { XCTAssertEqual(try frame(named, t), try frame(written, t), "t = \(t)") }
        let acts = try XCTUnwrap(named.schedule.items.first).acts
        XCTAssertEqual(acts.map(\.name), ["move"])
        XCTAssertEqual(acts[0].named?.move, "glide")
        XCTAssertEqual(acts[0].named?.key, "travel")
        XCTAssertEqual(acts[0].named?.address?.description, "shape[0].travel")
        XCTAssertEqual(acts[0].start, 1, accuracy: 1e-12)
        XCTAssertEqual(acts[0].end, 1.8, accuracy: 1e-12)
        XCTAssertTrue(named.env.sources.contains(dir.appendingPathComponent("moves/glide.toml")))
    }

    func testATripIsMeasuredFromWhereTheThingStandsAsItStarts() throws {
        let dir = try folder()
        // From rest, 300 px down.
        let rest = try load(scene("travel = { move = \"paced\", to = [200, 500] }"), in: dir, moves: ["paced": Self.paced])
        XCTAssertEqual(rest.actors[0].moves.map(\.dur), [3])
        XCTAssertEqual(rest.actors[0].moves[0].tilt, 200)
        // From where a written move left it, and then from where the first trip did: each in the order of its time.
        let after = try load(scene("""
            move = { at = 0, dur = 0.5, to = [300, 200] }
            travel = [{ move = "paced", to = [300, 600], at = 3 }, { move = "paced", to = [300, 400], at = 1 }]
            """), in: dir)
        XCTAssertEqual(after.actors[0].moves.map(\.at), [0, 1, 3])
        XCTAssertEqual(after.actors[0].moves.map(\.dur), [0.5, 2, 2])
        XCTAssertEqual(after.actors[0].moves.map(\.tilt), [0, 300, 300])
        XCTAssertEqual(after.actors[0].moves.map { $0.named?.index }, [nil, 1, 0])
    }

    func testATravelIsRefusedWhereItSaysTooLittleOrNamesAnotherRole() throws {
        let dir = try folder()
        _ = try load(scene(""), in: dir, moves: ["glide": Self.glide])
        let refusals = ["travel = \"glide\"": "needs `to`, the place the trip ends",
                        "travel = { move = \"glide\" }": "needs `to`",
                        "travel = { move = \"pop\", to = [0, 0] }": "`pop` is a move to enter, not to travel",
                        "enter = \"glide\"": "`glide` is a move to travel, not to enter",
                        "travel = { move = \"glide\", to = [0, 0], from = 2 }": "shape[0].travel"]
        for (act, words) in refusals {
            XCTAssertThrowsError(try load(scene(act), in: dir), act) { error in
                XCTAssertTrue("\(error)".contains(words), "\(act): \(error)")
            }
        }
        // A file's own refusals: a param may not take a name every trip has, and a role is one of the four.
        XCTAssertThrowsError(try Move(name: "m", text: Self.glide + "\n[params]\ndistance = 3\n", at: nil)) { XCTAssertTrue("\($0)".contains("a name every use has"), "\($0)") }
        XCTAssertThrowsError(try Move(name: "m", text: Self.glide.replacingOccurrences(of: "\"travel\"", with: "\"wander\""), at: nil)) {
            XCTAssertTrue("\($0)".contains("enter, leave, travel or accent"), "\($0)")
        }
        XCTAssertNoThrow(try Move(name: "m", text: Self.glide.replacingOccurrences(of: "\"travel\"", with: "\"enter\"").replacingOccurrences(of: "move = {", with: "fly = {") + "\n[params]\ndistance = 3\n", at: nil))
    }

    static let bob = """
        role = "enter"
        summary = "Grows in, then nods."
        dur = 0.5
        ease = "back"

        [params]
        dip = 12

        [acts]
        appear = { at = "$at", dur = "$dur", scale = 0.5, ease = "$ease" }
        accent = [{ at = "$end", dur = 0.4, by = [0, "$dip"] }]
        """

    func testAMoveWritesAccentsBesideItsAct() throws {
        let dir = try folder()
        let named = try load(scene("enter = { move = \"bob\", at = 1, dip = 20 }"), in: dir, moves: ["bob": Self.bob])
        let written = try load(scene("appear = { at = 1, dur = 0.5, scale = 0.5, ease = \"back\" }\naccent = { at = 1.5, dur = 0.4, by = [0, 20] }"), in: dir)
        for t in [1.2, 1.45, 1.6, 1.7, 1.8, 2.5] { XCTAssertEqual(try frame(named, t), try frame(written, t), "t = \(t)") }
        let acts = try XCTUnwrap(named.schedule.items.first).acts
        XCTAssertEqual(acts.map(\.name), ["appear", "accent"])
        XCTAssertEqual(acts.map { $0.named?.move }, ["bob", "bob"])
        XCTAssertEqual(acts.map { $0.named?.key }, ["enter", "enter"])
        // Its own accents stand beside the move's.
        let both = try load(scene("enter = \"bob\"\naccent = { at = 3, dur = 0.2, scale = 1.2 }"), in: dir)
        XCTAssertEqual(both.actors[0].accents.map(\.at), [3, 0.5])
        // One act of its role, and only an accent beside it.
        XCTAssertThrowsError(try Move(name: "m", text: Self.bob.replacingOccurrences(of: "accent = [", with: "fly = { land = 1, from = [0, 9] }\naccent = ["), at: nil)) {
            XCTAssertTrue("\($0)".contains("holds one of fly, appear, draw"), "\($0)")
        }
        XCTAssertThrowsError(try Move(name: "m", text: Self.bob.replacingOccurrences(of: "accent = [", with: "exit = { at = 1 }\naccent = ["), at: nil))
    }

    /// Flies in on a curve that lands at speed, and brings `settle`.
    static let thud = """
        role = "enter"
        summary = "Flies in and lands hard."
        dur = 0.5
        ease = "in-cubic"
        carriage = [{ use = "settle", amount = "$sway" }]

        [params]
        sway = 1

        [acts]
        fly = { land = "$end", flight = "$dur", from = [-300, 0], spin = 1, ease = "$ease" }
        """

    func testAMovesCarriageWorksFromItsStartUntilItsSettleIsOver() throws {
        let dir = try folder()
        let soft = "jaunt = 1\n"
        let act = "material = \"jelly\"\nenter = { move = \"thud\", at = 1 }"
        let carried = try load(scene(act, top: soft), in: dir, moves: ["thud": Self.thud, "bare": Self.thud.replacingOccurrences(of: "carriage = [{ use = \"settle\", amount = \"$sway\" }]\n", with: "")])
        let chain = try XCTUnwrap(carried.actors[0].frame["skew"])
        XCTAssertEqual(chain.count, 1)
        XCTAssertEqual(chain[0].carrier, "enter")
        let window = try XCTUnwrap(chain[0].window)
        XCTAssertEqual(window.lowerBound, 1, accuracy: 1e-12)
        XCTAssertEqual(window.upperBound, 1.5 + LivenKit.Move.settle, accuracy: 1e-12)
        // It sways after it lands, and is true again once its settle is over, when it no longer stirs.
        let bare = try load(scene(act.replacingOccurrences(of: "thud", with: "bare"), top: soft), in: dir)
        XCTAssertNil(bare.actors[0].frame["skew"])
        XCTAssertNotEqual(try frame(carried, 1.6), try frame(bare, 1.6))
        for t in [0.5, 2.6, 3.5] { XCTAssertEqual(try frame(carried, t), try frame(bare, t), "t = \(t)") }
        let last = try XCTUnwrap(carried.stirs(of: carried.actors[0])?.map(\.upperBound).max())
        XCTAssertLessThan(last, 3)
        // With no jaunt the carriage is there and does nothing.
        let still = try load(scene(act), in: dir), stillBare = try load(scene(act.replacingOccurrences(of: "thud", with: "bare")), in: dir)
        for t in [1.2, 1.6, 2] { XCTAssertEqual(try frame(still, t), try frame(stillBare, t), "t = \(t)") }
        // Carriage that moves a sprite's parts is nothing to a thing with none, and what it names is a behavior.
        let trailing = Self.thud.replacingOccurrences(of: "{ use = \"settle\", amount = \"$sway\" }", with: "\"trail\"")
        XCTAssertNil(try load(scene(act, top: soft), in: dir, moves: ["thud": trailing]).actors[0].frame["tilt"])
        XCTAssertThrowsError(try load(scene(act, top: soft), in: dir, moves: ["thud": Self.thud.replacingOccurrences(of: "\"settle\"", with: "\"nope\"")])) {
            XCTAssertTrue("\($0)".contains("no behavior `nope`"), "\($0)")
        }
        XCTAssertThrowsError(try Move(name: "m", text: Self.thud.replacingOccurrences(of: "carriage = [{ use = \"settle\", amount = \"$sway\" }]", with: "carriage = \"settle\""), at: nil)) {
            XCTAssertTrue("\($0)".contains("a list of the behaviors the move brings"), "\($0)")
        }
    }

    /// A trip that lands at speed and brings `settle`.
    static let shove = """
        role = "travel"
        summary = "A trip that lands hard."
        dur = 0.5
        ease = "in-cubic"
        carriage = ["settle"]

        [acts]
        move = { at = "$at", dur = "$dur", to = "$to", ease = "$ease" }
        """

    func testMovesCloseTogetherShareOneStretchOfCarriage() throws {
        let dir = try folder()
        let soft = "jaunt = 1\n"
        // The second trip starts while the first one's settle is still running.
        let act = "material = \"jelly\"\ntravel = [{ move = \"shove\", at = 1, to = [260, 200] }, { move = \"shove\", at = 1.7, to = [140, 200] }]"
        let carried = try load(scene(act, top: soft), in: dir, moves: ["shove": Self.shove, "bare": Self.shove.replacingOccurrences(of: "carriage = [\"settle\"]\n", with: "")])
        // One link for the two trips, held from the first one's start to the settle after the second.
        let chain = try XCTUnwrap(carried.actors[0].frame["skew"])
        XCTAssertEqual(chain.count, 1)
        let window = try XCTUnwrap(chain[0].window)
        XCTAssertEqual(window.lowerBound, 1, accuracy: 1e-12)
        XCTAssertEqual(window.upperBound, 2.2 + LivenKit.Move.settle, accuracy: 1e-12)
        // It sways after each landing and stands true once the last settle is over.
        let bare = try load(scene(act.replacingOccurrences(of: "shove", with: "bare"), top: soft), in: dir)
        XCTAssertNotEqual(try frame(carried, 1.6), try frame(bare, 1.6))
        XCTAssertNotEqual(try frame(carried, 2.3), try frame(bare, 2.3))
        for t in [0.5, 3.2, 3.9] { XCTAssertEqual(try frame(carried, t), try frame(bare, t), "t = \(t)") }
        // Trips far apart keep a stretch each.
        let apart = try load(scene(act.replacingOccurrences(of: "at = 1.7", with: "at = 4"), top: soft).replacingOccurrences(of: "end = 4", with: "end = 8"), in: dir)
        let links = try XCTUnwrap(apart.actors[0].frame["skew"])
        XCTAssertEqual(links.compactMap { $0.window?.lowerBound }.sorted(), [1, 4])
        for t in [3, 6.5] { XCTAssertEqual(try XCTUnwrap(apart.run(of: .named("ball"), key: "skew")?.values[Int(t * 30)]), .point(0, 0), "t = \(t)") }
    }

    func testACastMembersOwnShapeCarriesItsMovesBehaviors() throws {
        let dir = try folder()
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        // A member with no Bingo of its own: nothing in it but the move says a behavior is used.
        try "height = 100\nmaterial = \"jelly\"\n[[shape]]\nkind = \"rect\"\nid = \"body\"\ncolor = \"blue\"\nat = [50, 50]\nsize = [100, 60]\nenter = { move = \"thud\", at = 1 }\n"
            .write(to: dir.appendingPathComponent("props/blob.toml"), atomically: true, encoding: .utf8)
        let movie = "size = [400, 400]\nfps = 30\nend = 4\njaunt = 1\n[[shape]]\ncast-member = \"blob\"\nid = \"blob\"\nat = [200, 200]\nsize = 100\n"
        let scene = try load(movie, in: dir, moves: ["thud": Self.thud])
        let body = try XCTUnwrap(scene.actors.first { $0.frame["skew"] != nil })
        XCTAssertEqual(body.frame["skew"]?.map(\.carrier), ["enter"])
        let skew = try XCTUnwrap(scene.run(of: .named("blob/body"), key: "skew")).values
        XCTAssertNotEqual(skew[48], .point(0, 0))
        XCTAssertEqual(skew[110], .point(0, 0))
    }

    func testEachRollTurnsByItsOwnTrip() throws {
        let dir = try folder()
        let rolling = try load(scene("travel = [{ move = \"roll\", at = 0.5, to = [280, 200] }, { move = \"roll\", at = 2.2, to = [360, 200] }]", top: "jaunt = 1\n"), in: dir)
        let tilt = try XCTUnwrap(rolling.run(of: .named("ball"), key: "tilt")).values
        func turn(_ t: Double) throws -> Double {
            guard case .number(let n)? = tilt[Int((t * 30).rounded())] else { return .nan }
            return n
        }
        // Nothing before the first trip, the first trip's turn between them, and twice it after the second.
        XCTAssertEqual(try turn(0), 0, accuracy: 1e-6)
        XCTAssertEqual(try turn(0.4), 0, accuracy: 1e-6)
        let one = try turn(2.1)
        XCTAssertGreaterThan(one, 10)
        XCTAssertEqual(try turn(3.9), 2 * one, accuracy: 0.01)
    }

    func testAFlyAndAnExitArcAsAMoveDoes() throws {
        let dir = try folder()
        let flat = try load(scene("fly = { land = 1, flight = 1, from = [-150, 0], ease = \"linear\" }\nexit = { at = 2, dur = 1, by = [150, 0], fade = false, ease = \"linear\" }"), in: dir)
        let zero = try load(scene("fly = { land = 1, flight = 1, from = [-150, 0], ease = \"linear\", arc = 0 }\nexit = { at = 2, dur = 1, by = [150, 0], fade = false, ease = \"linear\", arc = 0 }"), in: dir)
        let arced = try load(scene("fly = { land = 1, flight = 1, from = [-150, 0], ease = \"linear\", arc = 60 }\nexit = { at = 2, dur = 1, by = [150, 0], fade = false, ease = \"linear\", arc = 40 }"), in: dir)
        for t in [0.25, 0.5, 1.5, 2.5] { XCTAssertEqual(try frame(flat, t), try frame(zero, t), "t = \(t)") }
        let a = arced.actors[0], f = flat.actors[0]
        // Lifted most at the middle of its way, and nothing where it lands and where it starts to leave.
        XCTAssertEqual(try XCTUnwrap(arced.pose(a, 0.5)).0.y, try XCTUnwrap(flat.pose(f, 0.5)).0.y - 60, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(arced.pose(a, 0.25)).0.y, try XCTUnwrap(flat.pose(f, 0.25)).0.y - 45, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(arced.pose(a, 0.5)).0.x, try XCTUnwrap(flat.pose(f, 0.5)).0.x, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(arced.pose(a, 1.5)).0.y, 200, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(arced.pose(a, 2.5)).0.y, 200 - 40, accuracy: 1e-9)
        // An arced flight comes down as it lands: its strike has the fall in it.
        let level = try XCTUnwrap(flat.actStrikes[try XCTUnwrap(flat.named["ball"])]?.first)
        let falling = try XCTUnwrap(arced.actStrikes[try XCTUnwrap(arced.named["ball"])]?.first)
        XCTAssertEqual(level.vy, 0, accuracy: 1e-9)
        XCTAssertEqual(falling.vx, level.vx, accuracy: 1e-9)
        XCTAssertEqual(falling.vy, 240, accuracy: 1e-9)
    }
}
