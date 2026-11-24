import XCTest
@testable import LivenKit

/// The limits of the simulation: forces too strong to be stepped stably are refused when the scene is read, a
/// simulation that leaves the numbers is refused by the bake with the thing and the moment, and nothing the bake
/// converts to a whole number can stop the program.
final class SimulationLimitsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-limits-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 1\n"

    /// A disc at `[100, 200]`, 40 across, with `keys` beside.
    func disc(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [100, 200]\nsize = 40\n\(keys)\n"
    }

    /// The audit's scene: forty discs each on a spring far too stiff, colliding, which once stopped the program in the
    /// collision grid. It is refused when it is read, with the walls and without them.
    func testADivergingSpringIsRefusedNotTrapped() {
        for walls in ["", "[physics]\nwalls = true\n"] {
            let why = refusal(head + walls + disc("each = 40\nphysics = { from = 0, collide = true, spring = { to = [500, 500], stiffness = 1000000 } }"))
            XCTAssertTrue(why.contains("`ball-1.physics`"), why)
            XCTAssertTrue(why.contains("too strong to be worked out stably at 120 steps a second"), why)
            XCTAssertTrue(why.contains("`[physics] rate = 502` holds it"), why)
        }
    }

    /// A spring's stiffness and a drag each just inside the bound are read, and just past it refused, naming the
    /// least `rate` that holds it.
    func testTheStabilityBounds() throws {
        // stiffness ÷ mass × dt² < 4 at 120 steps a second: stiffness under 57,600.
        _ = try scene(head + disc("physics = { from = 0, spring = { to = [500, 500], stiffness = 57000, damping = 0 } }"))
        var why = refusal(head + disc("physics = { from = 0, spring = { to = [500, 500], stiffness = 58000, damping = 0 } }"))
        XCTAssertTrue(why.contains("`ball.physics`: its spring is too strong"), why)
        XCTAssertTrue(why.contains("`[physics] rate = 121` holds it"), why)
        _ = try scene(head + "[physics]\nrate = 121\n" + disc("physics = { from = 0, spring = { to = [500, 500], stiffness = 58000, damping = 0 } }"))

        // drag × dt < 2: drag under 240.
        _ = try scene(head + disc("physics = { from = 0, drag = 239 }"))
        why = refusal(head + disc("physics = { from = 0, drag = 241 }"))
        XCTAssertTrue(why.contains("`ball.physics`: its drag is too strong"), why)
        XCTAssertTrue(why.contains("`[physics] rate = 121` holds it"), why)

        // Damping counts with drag, and a heavier thing is held where a light one is not.
        why = refusal(head + disc("physics = { from = 0, spring = { to = [500, 500], stiffness = 0, damping = 241 } }"))
        XCTAssertTrue(why.contains("its spring is too strong"), why)
        _ = try scene(head + disc("physics = { from = 0, mass = 2, spring = { to = [500, 500], stiffness = 58000, damping = 0 } }"))

        // Past what any rate holds.
        why = refusal(head + disc("physics = { from = 0, spring = { to = [500, 500], stiffness = 1e9 } }"))
        XCTAssertTrue(why.contains("no `rate` up to 1,000 holds it"), why)
    }

    /// A step formula that doubles a thing's place each step sends it out of the numbers: the bake refuses it with the
    /// thing, the moment and the force, and forty of them colliding stop nothing on the way.
    func testASimulationThatLeavesTheNumbersIsRefused() {
        let why = refusal(head + disc("physics = { from = 0, step = { place = \"= pose * 2\" } }"))
        XCTAssertTrue(why.contains("`ball.physics`: the simulation left the numbers at t = "), why)
        XCTAssertTrue(why.contains("more than a million pixels outside the frame"), why)
        XCTAssertTrue(why.contains("most likely from its `step` formulas"), why)

        let many = refusal(head + disc("each = 40\nphysics = { from = 0, collide = true, step = { velocity = \"= pose * 2 + [1e6, 1e6]\" } }"))
        XCTAssertTrue(many.contains("the simulation left the numbers"), many)
    }

    /// The collision grid, used at 32 points and more, finds every pair the plain walk over all pairs finds within a
    /// cell of each other, in the same order, and points no grid can hold (huge, infinite, not a number) stop nothing.
    func testTheGridFindsThePairsThePlainWalkFinds() {
        var seed: UInt64 = 7
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        for n in [32, 60, 200] {
            let cell = 50.0
            let points = (0..<n).map { _ in (x: next() * 600 - 100, y: next() * 400 - 100) }
            let grid = Scene.gridPairs(points, cell: cell)
            XCTAssertEqual(grid.map { "\($0.0),\($0.1)" }, grid.sorted { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }.map { "\($0.0),\($0.1)" }, "in index order")
            let found = Set(grid.map { "\($0.0),\($0.1)" })
            for i in 0..<n {
                for j in (i + 1)..<n {
                    let dx = points[i].x - points[j].x, dy = points[i].y - points[j].y
                    if (dx * dx + dy * dy).squareRoot() < cell { XCTAssertTrue(found.contains("\(i),\(j)"), "\(n) points: \(i) and \(j) within a cell") }
                }
            }
        }
        var wild = (0..<40).map { (x: Double($0) * 10, y: 0.0) }
        wild[3] = (.infinity, 0); wild[4] = (-.infinity, .nan); wild[5] = (1e300, -1e300)
        let pairs = Scene.gridPairs(wild, cell: 20)
        XCTAssertTrue(pairs.contains { $0 == (0, 1) }, "the ordinary points still pair")
        XCTAssertEqual(Simulation.whole(.infinity), 4_503_599_627_370_496)
        XCTAssertEqual(Simulation.whole(-.infinity), -4_503_599_627_370_496)
        XCTAssertEqual(Simulation.whole(.nan), 0)
        XCTAssertEqual(Simulation.whole(-3), -3)
    }
}
