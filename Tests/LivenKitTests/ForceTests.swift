import XCTest
@testable import LivenKit

/// The behaviors of force that are new or changed, by number: `toss`'s launch and its arc, `swing`'s length kept and its
/// swing dying away, `float`'s fall by its weight and its rocking, and `bounce` meeting things as what it is made of.
final class ForceTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-force-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("m-\(UUID().uuidString).liven")) as? Scene)
    }

    func head(end: Double = 3) -> String {
        "size = [1000, 1000]\nfps = 30\nend = \(end)\n[style]\nname = \"neomod\"\n"
    }

    func disc(_ keys: String, at: String = "[500, 400]") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"disc\"\ncolor = \"blue\"\nat = \(at)\nsize = 40\n\(keys)\n"
    }

    func points(_ s: Scene, _ key: String) throws -> [(x: Double, y: Double)] {
        try XCTUnwrap(s.run(of: .named("disc"), key: key)).values.map { v in
            guard case .point(let x, let y)? = v else { return (.nan, .nan) }
            return (x, y)
        }
    }

    func tilts(_ s: Scene) throws -> [Double] {
        try XCTUnwrap(s.run(of: .named("disc"), key: "tilt")).values.map { v in
            guard case .number(let n)? = v else { return .nan }
            return n
        }
    }

    // MARK: - toss

    func testTossLaunchesAtItsSpeedAndThenGravityHasIt() throws {
        let s = try scene(head() + disc("behave = { use = \"toss\", from = 0.5, velocity = [300, -900] }"))
        let i = try XCTUnwrap(s.target(.named("disc")).flatMap { s.actor($0).simulation })
        let store = try XCTUnwrap(s.store)
        let step = 1.0 / 120
        let first = try XCTUnwrap(store.velocity(i, at: 0.5 + step))
        XCTAssertEqual(first.x, 300, "its step formula replaces what the forces gave")
        XCTAssertEqual(first.y, -900)
        let second = try XCTUnwrap(store.velocity(i, at: 0.5 + 2 * step))
        XCTAssertEqual(second.x, 300, accuracy: 1e-9)
        XCTAssertEqual(second.y, -900 + 1500 * step, accuracy: 1e-9, "then one step of gravity")
        // Its path is a parabola: across at a steady speed once launched, the launching step moving it at the speed
        // it was handed over with.
        let places = try points(s, "place")
        for k in 17...80 {
            XCTAssertEqual(places[k].x - places[16].x, 300 * Double(k - 16) / 30, accuracy: 1e-6, "frame \(k)")
        }
        XCTAssertLessThan(places[30].y, places[15].y, "it goes up")
        XCTAssertGreaterThan(places[80].y, places[50].y, "and comes down")
    }

    // MARK: - swing

    func testSwingKeepsItsLengthAndDiesAway() throws {
        let s = try scene(head(end: 9) + disc("behave = { use = \"swing\", pivot = [500, 200], from = 1 }"))
        let ats = try points(s, "at"), tilts = try tilts(s)
        for (k, p) in ats.enumerated() {
            XCTAssertEqual(hypot(p.x - 500, p.y - 200), 200, accuracy: 1e-6, "frame \(k) keeps its length")
        }
        for k in 0..<30 { XCTAssertEqual(tilts[k], 30, accuracy: 1e-9, "held at its angle before from, frame \(k)") }
        // Its period by its length, 2π√(200/1500) s; its swing a little less in each.
        let period = 2 * Double.pi * (200.0 / 1500).squareRoot()
        func most(_ from: Double) -> Double {
            let a = Int((from * 30).rounded()), b = Int(((from + period) * 30).rounded())
            return tilts[a...min(b, tilts.count - 1)].map(abs).max()!
        }
        XCTAssertLessThan(most(1 + period), most(1) - 1)
        XCTAssertLessThan(most(1 + 2 * period), most(1 + period) - 1)
        XCTAssertGreaterThan(tilts[30...].min()!, -30.000001, "never past its angle")
        XCTAssertLessThan(tilts[30...].min()!, -10, "it swings to the other side")
    }

    // MARK: - float

    func testFloatFallsByItsWeightAndRocks() throws {
        let leaf = try scene(head() + disc("material = \"leaf\"\nbehave = \"float\"", at: "[500, 100]"))
        let plain = try scene(head() + disc("behave = \"float\"", at: "[500, 100]"))
        let leafs = try points(leaf, "at"), plains = try points(plain, "at")
        XCTAssertGreaterThan(leafs[60].y, 100, "a leaf comes down")
        XCTAssertLessThan(leafs[60].y - 100, plains[60].y - 100, "slower than a thing of no material")
        XCTAssertGreaterThan(Set(try tilts(leaf)).count, 30, "it rocks")
    }

    // MARK: - bounce

    func testBounceMeetsThingsAsWhatItIsMadeOf() throws {
        func collide(_ keys: String) throws -> (Double?, Double?) {
            let s = try scene(head() + disc(keys))
            let c = s.actors.first { $0.physics != nil }?.physics?.collide
            return (c?.bounce, c?.friction)
        }
        let rubber = try collide("material = \"rubber\"\nbehave = \"bounce\"")
        XCTAssertEqual(rubber.0, 0.85)
        XCTAssertEqual(rubber.1, 0.9)
        let plain = try collide("behave = \"bounce\"")
        XCTAssertEqual(plain.0, 0.7)
        XCTAssertEqual(plain.1, 0.1)
        let written = try collide("material = \"rubber\"\nbehave = { use = \"bounce\", bounce = 0.5 }")
        XCTAssertEqual(written.0, 0.5, "a written number wins")
        XCTAssertEqual(written.1, 0.9)
    }
}
