import XCTest
@testable import LivenKit

/// The readers of a material: a colliding body's bounce, friction and mass, the rule two bodies made of materials
/// meet by, and a mesh's resting press.
final class MaterialPhysicsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-material-physics-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, member: String? = nil) throws -> Scene {
        if let member { try Data(member.utf8).write(to: scratch.appendingPathComponent("props/thing.toml")) }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    /// A disc 40 across at `at`, with `keys` beside.
    func disc(_ at: String, _ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = \(at)\nsize = 40\n\(keys)\n"
    }

    /// Two balls rolled toward each other at 100 px/s each and handed over at 0.5 s, `left` and `right` the keys
    /// beside each one's `physics`.
    func headOn(_ left: String, _ right: String) -> String {
        "size = [1000, 1000]\nfps = 30\nend = 5\n[style]\nname = \"neomod\"\n"
            + disc("[200, 500]", "id = \"left\"\nmove = { at = 0, dur = 1, to = [300, 500], ease = \"linear\" }\n\(left)")
            + disc("[800, 500]", "id = \"right\"\nmove = { at = 0, dur = 1, to = [700, 500], ease = \"linear\" }\n\(right)")
    }

    /// The speed the two balls of `headOn` part at, against the 200 px/s they closed at.
    func parting(_ left: String, _ right: String, line: UInt = #line) throws -> Double {
        let s = try scene(headOn(left, right))
        let a = try XCTUnwrap(s.simulatedVelocity(0, at: 4), line: line), b = try XCTUnwrap(s.simulatedVelocity(1, at: 4), line: line)
        return (b.x - a.x) / 200
    }

    // MARK: - A body's numbers

    func testABodyTakesItsMaterialsNumbersAndAWrittenOneWins() throws {
        let s = try scene("size = [400, 300]\nend = 1\n[style]\nname = \"neomod\"\n"
            + disc("[50, 50]", "id = \"rubber\"\nmaterial = \"rubber\"\nphysics = { collide = true }")
            + disc("[100, 50]", "id = \"metal\"\nmaterial = \"metal\"\nphysics = { collide = true }")
            + disc("[150, 50]", "id = \"written\"\nmaterial = \"metal\"\nphysics = { mass = 2, collide = { bounce = 0.3 } }")
            + disc("[200, 50]", "id = \"none\"\nphysics = { collide = true }"))
        func physics(_ id: String) throws -> Physics { try XCTUnwrap(s.actor(try XCTUnwrap(s.named[id])).physics) }
        let rubber = try physics("rubber"), metal = try physics("metal"), written = try physics("written"), none = try physics("none")
        XCTAssertEqual(rubber.collide, Physics.Collide(bounce: 0.85, friction: 0.9, material: true))
        XCTAssertEqual(rubber.mass, 1)
        XCTAssertEqual(metal.collide, Physics.Collide(bounce: 0.9, friction: 0.3, material: true))
        XCTAssertEqual(metal.mass, 4, "a mass it does not write is its material's weight")
        XCTAssertEqual(written.collide, Physics.Collide(bounce: 0.3, friction: 0.3, material: true), "a written bounce stands in for the material's")
        XCTAssertEqual(written.mass, 2, "a written mass stands in for the material's weight")
        XCTAssertEqual(none.collide, Physics.Collide(bounce: 0.5, friction: 0.2, material: false), "no material, today's numbers")
        XCTAssertEqual(none.mass, 1)
    }

    func testAPairOfMaterialsMeetsByTheProduct() {
        func side(_ bounce: Double, _ material: Bool = true) -> Physics.Collide { Physics.Collide(bounce: bounce, friction: 0.5, material: material) }
        XCTAssertEqual(Scene.pairBounce(side(0.85), side(0.9)), 0.765, accuracy: 1e-12, "rubber on metal, 0.77")
        XCTAssertEqual(Scene.pairBounce(side(0.85), side(0.15)), 0.1275, accuracy: 1e-12, "rubber on cloth, 0.13")
        XCTAssertEqual(Scene.pairBounce(side(0), side(0.9)), 0, "clay on metal")
        XCTAssertEqual(Scene.pairBounce(side(0.85), side(0.5, false)), 0.85, "a side with no material: the larger, as today")
    }

    func testTheBakeMeetsAPairByTheMaterialsRule() throws {
        let rubber = "material = \"rubber\"\nphysics = { from = 0.5, collide = true }"
        let metal = "material = \"metal\"\nphysics = { from = 0.5, collide = true }"
        let clay = "material = \"clay\"\nphysics = { from = 0.5, collide = true }"
        let plain = "physics = { from = 0.5, collide = true }"
        XCTAssertEqual(try parting(rubber, metal), 0.85 * 0.9, accuracy: 0.01, "rubber on metal parts at 0.77 of the speed they met at")
        XCTAssertEqual(try parting(clay, metal), 0, accuracy: 0.01, "clay meets anything dead")
        XCTAssertEqual(try parting(rubber, plain), 0.85, accuracy: 0.01, "a mixed pair takes the larger bounce, as a pair always has")
        XCTAssertEqual(try parting(plain, plain), 0.5, accuracy: 0.01, "no materials, unchanged")
        // Momentum is kept with the material's weights: rubber 1 at 100, metal 4 at −100.
        let s = try scene(headOn(rubber, metal))
        let a = try XCTUnwrap(s.simulatedVelocity(0, at: 4)), b = try XCTUnwrap(s.simulatedVelocity(1, at: 4))
        XCTAssertEqual(a.x + 4 * b.x, 100 - 400, accuracy: 1e-6)
    }

    func testAWallTakesTheBodysOwnNumbers() throws {
        func rebound(_ keys: String) throws -> Double {
            let s = try scene("size = [1000, 800]\nfps = 30\nend = 3\n[style]\nname = \"neomod\"\n\n[physics]\nwalls = true\n"
                + disc("[500, 400]", "move = { at = 0, dur = 1, to = [900, 400], ease = \"linear\" }\n\(keys)"))
            return try XCTUnwrap(s.simulatedVelocity(0, at: 2.5)).x
        }
        XCTAssertEqual(try rebound("material = \"rubber\"\nphysics = { from = 0.5, collide = true }"), -400 * 0.85, accuracy: 1)
        XCTAssertEqual(try rebound("material = \"clay\"\nphysics = { from = 0.5, collide = true }"), 0, accuracy: 1)
    }

    // MARK: - A mesh's resting press

    /// A wheel's tire 52 across lofted along x, its axle 26 before the floor so it rests on it, with `keys` on its mesh.
    func wheel(_ keys: String) -> String {
        """
        about = "A wheel in depth."

        [group.axle]
        joint = [0, 0, 26]

        [[shape]]
        in = "axle"
        id = "tire"
        kind = "mesh"
        axis = [[-11, 0, 0], [11, 0, 0]]
        rings = [
          { at = 0, size = [0, 0] },
          { at = 0.02, size = [30, 30] },
          { at = 0.12, size = [48, 48] },
          { at = 0.2, size = [52, 52] },
          { at = 0.8, size = [52, 52] },
          { at = 0.88, size = [48, 48] },
          { at = 0.98, size = [30, 30] },
          { at = 1, size = [0, 0] },
        ]
        around = 72
        steps = 12
        color = "black"
        \(keys)
        """
    }

    let onFloor = """
        size = [400, 400]
        end = 1

        [style]
        name = "neomod"

        [light]
        sky = "#b9dfea"
        from = [1, 0, 1]

        [[shape]]
        kind = "rect"
        id = "ground"
        radius = 0
        at = [200, 200]
        size = [400, 400]
        color = "#e0b07a"

        [[shape]]
        cast-member = "thing"
        id = "f"
        at = [200, 200]
        floor = "ground"
        """

    /// How far the tire gives on the floor as it is drawn, in the world; nil where it is not pressed.
    func give(_ keys: String, line: UInt = #line) throws -> Double? {
        let s = try scene(onFloor, member: wheel(keys))
        guard case .shape(let n)? = s.named["f/tire"] else { throw LivenError("no tire among \(s.named.keys.sorted())") }
        let pose = try XCTUnwrap(s.framePose(s.actors[n], 0), line: line).0
        let drawn = try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: s.formLens(at: 0)), line: line)
        return drawn.surface?.press?.give
    }

    func testARubberTireRestsAsAWrittenPressOfThree() throws {
        let written = try XCTUnwrap(try give("press = 3"))
        let rubber = try XCTUnwrap(try give("material = \"rubber\""), "a rubber tire with no press gives by its material")
        XCTAssertEqual(rubber, written, accuracy: 1, "within a pixel of `press = 3`")
        XCTAssertEqual(rubber, 0.06 * 52, accuracy: 1e-6, "rubber's give times the tire's widest ring")
    }

    func testAWrittenPressStandsAndAWrittenZeroIsRigid() throws {
        XCTAssertNil(try give("material = \"rubber\"\npress = 0"), "a written 0 keeps it rigid")
        XCTAssertEqual(try XCTUnwrap(try give("material = \"rubber\"\npress = 3")), try XCTUnwrap(try give("press = 3")), accuracy: 1e-9, "a written press stands in for the material's")
        XCTAssertNil(try give("material = \"metal\""), "metal gives nothing")
        XCTAssertNil(try give(""), "no material, no press: rigid, as today")
    }
}
