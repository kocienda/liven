import XCTest
@testable import LivenKit

/// `material` on a shape, a group, a part, a cast member and a use, the nearest winning; the one resolver of a thing's
/// numbers, a written one first; the Bingo reader `material`; and the `material:` line of a cast member.
final class MaterialResolverTests: XCTestCase {
    override func setUpWithError() throws { try requireCarried("neomod") }

    private var folder: URL!

    override func setUp() {
        super.setUp()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("material-resolver-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
        super.tearDown()
    }

    /// A toy of plastic with a rubber wheel part, a metal badge of its own and a body that names nothing.
    private let toy = """
    label = "toy"
    material = "plastic"

    [group.wheel]
    joint = [10, 10]
    material = "rubber"

    [[shape]]
    kind = "rect"
    id = "body"
    at = [0, 0]
    size = [40, 20]
    color = "red"

    [[shape]]
    kind = "disc"
    id = "tire"
    in = "wheel"
    at = [0, 0]
    size = [10, 10]
    color = "black"

    [[shape]]
    kind = "disc"
    id = "badge"
    at = [5, -5]
    size = [6, 6]
    color = "gold"
    material = "metal"
    """

    private func scene(_ body: String) throws -> Scene {
        try toy.write(to: folder.appendingPathComponent("props/toy.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 300]\nend = 1\n[style]\nname = \"neomod\"\n" + body
        let drawing = try loadDrawing(text: text, at: folder.appendingPathComponent("movie.liven"), props: folder.appendingPathComponent("props"))
        guard let s = drawing as? Scene else { throw LivenError("not a scene") }
        return s
    }

    private func made(_ s: Scene, _ name: String) throws -> String? {
        let x = try XCTUnwrap(s.target(.named(name)), name)
        return s.material(of: x)?.name
    }

    private func value(_ s: Scene, _ name: String, _ key: String = "opacity") throws -> Double {
        let run = try XCTUnwrap(s.run(of: .named(name), key: key), "\(name).\(key)")
        guard case .number(let v) = try XCTUnwrap(run.values.first ?? nil) else { XCTFail("\(name).\(key) is no number"); return .nan }
        return v
    }

    /// In a movie's own things: a shape's own, else the nearest group's above it, else none.
    func testAMoviesThingsTakeTheNearest() throws {
        let s = try scene("""
        [group.crate]
        at = [100, 100]
        material = "wood"

        [group.lid]
        in = "crate"
        at = [0, 0]

        [[shape]]
        kind = "rect"
        id = "plank"
        in = "lid"
        at = [0, 0]
        size = [20, 4]
        color = "red"

        [[shape]]
        kind = "disc"
        id = "nail"
        in = "crate"
        at = [0, 0]
        size = [3, 3]
        color = "steel"
        material = "metal"

        [[shape]]
        kind = "disc"
        id = "free"
        at = [300, 100]
        size = [10, 10]
        color = "red"
        """)
        XCTAssertEqual(try made(s, "plank"), "wood", "the group two above")
        XCTAssertEqual(try made(s, "lid"), "wood")
        XCTAssertEqual(try made(s, "nail"), "metal", "its own wins")
        XCTAssertNil(try made(s, "free"), "none anywhere above it")
        XCTAssertEqual(s.materialNumber("bounce", of: try XCTUnwrap(s.target(.named("free")))), 0.5, "a thing with none reads today's values")
        XCTAssertEqual(s.materialNumber("weight", of: try XCTUnwrap(s.target(.named("free")))), 1)
        XCTAssertEqual(s.materialNumber("friction", of: try XCTUnwrap(s.target(.named("plank")))), 0.5, "wood's")
    }

    /// In a cast member: a shape's own, else its part's, else the member's; a use's `material` stands in for the
    /// member's alone, leaving a part's and a shape's own.
    func testAUseStandsInForTheMembersAlone() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "toy"
        id = "plain"
        at = [100, 150]

        [[shape]]
        cast-member = "toy"
        id = "wooden"
        at = [300, 150]
        material = "wood"
        """)
        XCTAssertEqual(try made(s, "plain"), "plastic", "the member's top-level")
        XCTAssertEqual(try made(s, "plain/body"), "plastic")
        XCTAssertEqual(try made(s, "plain/wheel"), "rubber", "the part's own")
        XCTAssertEqual(try made(s, "plain/tire"), "rubber", "its part's")
        XCTAssertEqual(try made(s, "plain/badge"), "metal", "its own")
        XCTAssertEqual(try made(s, "wooden"), "wood", "the use's in the member's place")
        XCTAssertEqual(try made(s, "wooden/body"), "wood")
        XCTAssertEqual(try made(s, "wooden/tire"), "rubber", "the part keeps its own")
        XCTAssertEqual(try made(s, "wooden/badge"), "metal", "the shape keeps its own")
    }

    /// A name found nowhere is refused when the movie is read, with the names there are.
    func testAnUnknownNameIsRefused() throws {
        for (body, at) in [
            ("[[shape]]\nkind = \"disc\"\nat = [10, 10]\nsize = [4, 4]\ncolor = \"red\"\nmaterial = \"unobtainium\"\n", "shape[0]"),
            ("[group.g]\nat = [0, 0]\nmaterial = \"unobtainium\"\n", "group.g"),
            ("[[shape]]\ncast-member = \"toy\"\nat = [10, 10]\nmaterial = \"unobtainium\"\n", "shape[0]"),
        ] {
            XCTAssertThrowsError(try scene(body)) { error in
                let said = "\(error)"
                XCTAssertTrue(said.contains("`\(at).material` names `unobtainium`: no material `unobtainium` in style `neomod`"), said)
                XCTAssertTrue(said.contains("(it has: air, aluminum, birch, blood, bone, brass, brick, bronze, canvas, cardboard, cartilage, ceramic, chrome, clay, cloth"), said)
            }
        }
        XCTAssertThrowsError(try scene("[[shape]]\nkind = \"disc\"\nat = [10, 10]\nsize = [4, 4]\ncolor = \"red\"\nmaterial = 3\n")) { error in
            XCTAssertTrue("\(error)".contains("material` must be a string"), "\(error)")
        }
    }

    /// `material('name', 'key')` reads a thing's material, a written number first, and `material('key')` the thing the
    /// formula is on; two resting things with the same formula keep their own values.
    func testTheReader() throws {
        let disc = "kind = \"disc\"\nsize = [10, 10]\ncolor = \"red\"\n"
        let s = try scene("""
        [[shape]]
        \(disc)id = "ball"
        at = [50, 50]
        material = "rubber"
        frame.opacity = "=material('bounce')"

        [[shape]]
        \(disc)id = "bell"
        at = [100, 50]
        material = "metal"
        frame.opacity = "=material('bounce')"

        [[shape]]
        \(disc)id = "plain"
        at = [150, 50]
        frame.opacity = "=material('friction')"

        [[shape]]
        \(disc)id = "reader"
        at = [200, 50]
        frame.opacity = "=material('ball', 'give') * 10"

        [[shape]]
        \(disc)id = "written"
        at = [250, 50]
        material = "rubber"
        physics = { pushed = false, collide = { bounce = 0.1 } }
        frame.opacity = "=material('bounce')"

        [[shape]]
        cast-member = "toy"
        id = "toy"
        at = [300, 150]

        [[shape]]
        \(disc)id = "wheel-reader"
        at = [350, 50]
        frame.opacity = "=material('toy/tire', 'ring')"
        """)
        XCTAssertEqual(try value(s, "ball"), 0.85, accuracy: 1e-12)
        XCTAssertEqual(try value(s, "bell"), 0.9, accuracy: 1e-12, "the same formula on another resting thing is its own")
        XCTAssertEqual(try value(s, "plain"), 0.2, accuracy: 1e-12, "a thing with no material reads the neutral value")
        XCTAssertEqual(try value(s, "reader"), 0.6, accuracy: 1e-12)
        XCTAssertEqual(try value(s, "written"), 0.1, accuracy: 1e-12, "a written number wins")
        XCTAssertEqual(try value(s, "wheel-reader"), 0.4, accuracy: 1e-12, "a member's shape read by its address")
    }

    /// `material('key')` reads the thing its formula is on wherever that formula is worked out: inside a moment of a
    /// `frame` formula, and in a use's param formula, which is the use's own.
    func testTheReaderOnItsOwnThingEverywhere() throws {
        try """
        [params]
        lift = 0

        [[shape]]
        kind = "disc"
        id = "dot"
        at = [0, 0]
        size = [10, 10]
        color = "red"
        frame.opacity = "=$lift"
        """.write(to: folder.appendingPathComponent("props/knob.toml"), atomically: true, encoding: .utf8)
        let s = try scene("""
        [[shape]]
        kind = "disc"
        size = [10, 10]
        color = "red"
        id = "past"
        at = [50, 50]
        material = "clay"
        frame.opacity = "=ago(0.1, material('give')) + at_time(0, material('ring'))"

        [[shape]]
        cast-member = "knob"
        id = "knob"
        at = [100, 100]
        material = "jelly"
        with = { lift = "= t * 0 + material('give')" }
        """)
        XCTAssertEqual(try value(s, "past"), 0.2, accuracy: 1e-12, "a moment reads the formula's own thing")
        XCTAssertEqual(try value(s, "knob/dot"), 0.25, accuracy: 1e-12, "a use's param formula reads the use")
    }

    /// The reader's refusals: a key that is none of the five, a thing no one has, and a read outside a frame.
    func testTheReadersRefusals() throws {
        let disc = "kind = \"disc\"\nsize = [10, 10]\ncolor = \"red\"\nat = [50, 50]\n"
        XCTAssertThrowsError(try scene("[[shape]]\n\(disc)frame.opacity = \"=material('shine')\"\n")) { error in
            XCTAssertTrue("\(error)".contains("no key `shine` (a material's keys are bounce, friction, give, ring, weight)"), "\(error)")
        }
        XCTAssertThrowsError(try scene("[[shape]]\n\(disc)frame.opacity = \"=material('nobody', 'give')\"\n")) { error in
            XCTAssertTrue("\(error)".contains("nobody"), "\(error)")
        }
        XCTAssertThrowsError(try scene("[[shape]]\n\(disc)opacity = \"=material('give')\"\n")) { error in
            XCTAssertTrue("\(error)".contains("is read in a `frame` or `step` formula"), "\(error)")
        }
    }

    /// `liven check`'s line of what a member is made of, its parts' own beside its own.
    func testTheMaterialLine() throws {
        let file = folder.appendingPathComponent("props/toy.toml")
        try toy.write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(try CastMemberFile(contentsOf: file).materialLine(), "material: plastic; parts wheel rubber")
        try "label = \"bare\"\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [4, 4]\ncolor = \"red\"\n".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(try CastMemberFile(contentsOf: file).materialLine(), "material: none")
        // A member of a family is said with the chain it is found by.
        try "label = \"crate\"\nmaterial = \"oak\"\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [4, 4]\ncolor = \"red\"\n".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(try CastMemberFile(contentsOf: file).materialLine(), "material: oak ← wood")
        let own = try Style.load(name: "neomod", dir: nil, overrides: [:])
        XCTAssertEqual(try CastMemberFile(contentsOf: file).materialLine(in: own), "material: oak ← wood")
    }

    /// A member drawn alone takes its material as a use of it does.
    func testAMemberDrawnAlone() throws {
        let file = folder.appendingPathComponent("props/toy.toml")
        try toy.write(to: file, atomically: true, encoding: .utf8)
        let s = try loadDrawing(castMember: file, style: "neomod")
        let body = try XCTUnwrap(s.actors.indices.first { s.actors[$0].address == SceneFile.Address("shape[0]") })
        XCTAssertEqual(s.material(of: .shape(body))?.name, "plastic")
    }
}
