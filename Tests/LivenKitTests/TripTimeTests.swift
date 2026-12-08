import XCTest
@testable import LivenKit

/// `trip_time(dur, distance)`, the law of timing: `dur` times the square root of the trip over 600 px, times the
/// fourth root of the thing's material's weight, held between a half and twice `dur`, then laid between `dur` and
/// that by its `jaunt` held to 1; read in a move's arithmetic and in a frame, worked out once when the movie is read.
final class TripTimeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-trip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("moves"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func trip(_ dur: Double, _ distance: Double, weight: Double = 1, jaunt: Double = 1) -> Double {
        Jaunt.tripTime(dur: dur, distance: distance, weight: weight, jaunt: jaunt)
    }

    // MARK: - By numbers

    func testATrueThingTakesItsDurWhateverItsTrip() {
        for distance in [0.0, 50, 600, 2400, 10_000] {
            for weight in [0.05, 1, 4] {
                XCTAssertEqual(trip(0.6, distance, weight: weight, jaunt: 0), 0.6, accuracy: 1e-12)
            }
        }
    }

    func testAThingOfNoMaterialGoing600PxTakesItsDurAtAnyJaunt() {
        for jaunt in [0.0, 0.5, 1, 2] { XCTAssertEqual(trip(0.6, 600, jaunt: jaunt), 0.6, accuracy: 1e-12) }
    }

    func testTheTripGrowsByTheSquareRootOfItsLength() {
        XCTAssertEqual(trip(0.6, 1350), 0.6 * 1.5, accuracy: 1e-12, "2.25 times as far takes 1.5 times as long")
        XCTAssertEqual(trip(0.6, 150), 0.3, accuracy: 1e-12, "a quarter as far takes half as long")
    }

    func testBothClampsHold() {
        XCTAssertEqual(trip(0.6, 60), 0.3, accuracy: 1e-12, "never under half its dur")
        XCTAssertEqual(trip(0.6, 0), 0.3, accuracy: 1e-12)
        XCTAssertEqual(trip(0.6, 6000), 1.2, accuracy: 1e-12, "never over twice its dur")
        XCTAssertEqual(trip(0.6, 600, weight: 100), 1.2, accuracy: 1e-12)
    }

    func testAHeavyAndALightMaterial() {
        XCTAssertEqual(trip(0.6, 600, weight: 4), 0.6 * pow(4, 0.25), accuracy: 1e-12, "metal, 4, takes √2 as long")
        XCTAssertEqual(trip(0.6, 600, weight: 0.2), 0.6 * pow(0.2, 0.25), accuracy: 1e-12, "a leaf, 0.2, about two thirds")
        XCTAssertLessThan(trip(0.6, 600, weight: 0.2), trip(0.6, 600, weight: 1))
    }

    func testTheDialLaysItBetweenDurAndTheLaw() {
        let law = trip(0.6, 1350)
        XCTAssertEqual(trip(0.6, 1350, jaunt: 0.5), (0.6 + law) / 2, accuracy: 1e-12)
        XCTAssertEqual(trip(0.6, 1350, jaunt: 2), law, accuracy: 1e-12, "a jaunt above 1 gives what 1 gives")
        XCTAssertEqual(trip(0.6, 6000, weight: 4, jaunt: 1.7), trip(0.6, 6000, weight: 4, jaunt: 1), accuracy: 1e-12)
    }

    // MARK: - In a movie

    func scene(_ things: String, top: String = "", move: String? = nil) throws -> Scene {
        if let move { try Data(move.utf8).write(to: scratch.appendingPathComponent("moves/trip.toml")) }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data("size = [400, 300]\nend = 3\n\(top)\n[style]\nname = \"neomod\"\n\(things)".utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func disc(_ id: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"blue\"\nat = [100, 100]\nsize = 40\n\(keys)\n"
    }

    func testAMoveTimesItsFlightByTheThingsMaterialAndJaunt() throws {
        let move = """
            role = "enter"
            summary = "Flies in from 1350 px away over the time the trip takes it."
            dur = 0.6

            [acts]
            fly = { land = "= $at + trip_time($dur, 1350)", flight = "= trip_time($dur, 1350)", from = [-1350, 0] }
            """
        let s = try scene(
            disc("plain", "enter = \"trip\"") + disc("metal", "material = \"metal\"\nenter = \"trip\"")
            + disc("leaf", "material = \"leaf\"\nenter = \"trip\"") + disc("true", "jaunt = 0\nmaterial = \"metal\"\nenter = \"trip\"")
            + "\n[group.crate]\nat = [200, 200]\nmaterial = \"metal\"\n" + disc("inside", "in = \"crate\"\nenter = \"trip\"")
            + disc("massed", "material = \"metal\"\nphysics = { mass = 1, from = 3 }\nenter = \"trip\""),
            top: "jaunt = 1", move: move)
        func flight(_ id: String) throws -> Double {
            guard case .fly(let f) = s.actor(try XCTUnwrap(s.named[id])).enter else { XCTFail("`\(id)` flies"); return 0 }
            return f.flight
        }
        XCTAssertEqual(try flight("plain"), 0.9, accuracy: 1e-12)
        XCTAssertEqual(try flight("metal"), min(0.9 * pow(4, 0.25), 1.2), accuracy: 1e-12)
        XCTAssertEqual(try flight("leaf"), 0.9 * pow(0.2, 0.25), accuracy: 1e-12)
        XCTAssertEqual(try flight("true"), 0.6, accuracy: 1e-12, "at jaunt 0 the move is the move it was")
        XCTAssertEqual(try flight("inside"), try flight("metal"), accuracy: 1e-12, "a thing takes its group's material")
        XCTAssertEqual(try flight("massed"), 0.9, accuracy: 1e-12, "a mass its own physics writes wins over its material's weight, as in a frame")
    }

    func testAFrameFormulaReadsTheThingItIsOn() throws {
        let s = try scene(disc("a", "material = \"stone\"\njaunt = 0.5\nframe = { tilt = \"= trip_time(1, 600)\" }"))
        let run = try XCTUnwrap(s.run(of: .named("a"), key: "tilt"))
        guard case .number(let tilt)?? = run.values.first else { return XCTFail("a number") }
        XCTAssertEqual(tilt, 1 + (pow(3, 0.25) - 1) / 2, accuracy: 1e-12)
    }

    func testItsRefusals() {
        func refusal(_ text: String, jaunt: Double? = 1) -> String {
            var scope = Bingo.Scope()
            scope.jaunt = jaunt
            do { _ = try Bingo.evaluate(text, in: scope); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal("= trip_time(0.6)").contains("takes the seconds a 600 px trip takes"))
        XCTAssertTrue(refusal("= trip_time(0, 600)").contains("`dur` is seconds, more than 0"))
        XCTAssertTrue(refusal("= trip_time(0.6, -1)").contains("`distance` is px, 0 or more"))
        XCTAssertTrue(refusal("= trip_time(0.6, 600)", jaunt: nil).contains("read in a `frame` or `step` formula, or in a move's arithmetic"))
        XCTAssertEqual(refusal("= trip_time(0.6, 600)"), "", "in a move's scope it is read")
    }
}
