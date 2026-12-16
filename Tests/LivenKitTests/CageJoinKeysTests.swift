import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage's `into` and `meld`: the meshes of its member it is shaded into across its border and how far from where
/// it meets them, read from its member's file and resolved to the member's meshes, with what each may not name. The
/// cage stands in `body` beside a ball lofted about the origin; a bar lofted along x stands in `arm`, under it.
final class CageJoinKeysTests: XCTestCase {
    static let ball = """

    [[shape]]
    in = "body"
    id = "ball"
    kind = "mesh"
    axis = [[0, -40, 0], [0, 40, 0]]
    rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [80, 80] }, { at = 1, size = [0, 0] }]
    color = "#cc8866"
    """

    static let bar = """

    [[shape]]
    in = "arm"
    id = "bar"
    kind = "mesh"
    axis = [[-60, 0, 0], [60, 0, 0]]
    rings = [{ at = 0, size = [0, 0] }, { at = 0.02, size = [12, 12] }, { at = 0.98, size = [12, 12] }, { at = 1, size = [0, 0] }]
    color = "#cc8866"
    """

    /// The member: a cage written with `keys` beside it, the ball and the bar, and `more` after them.
    func member(_ keys: String, more: String = "") -> String {
        """
        [group.body]
        joint = [0, 0, 0]

        [group.arm]
        in = "body"
        joint = [0, -50, 0]

        [[shape]]
        in = "body"
        id = "skin"
        kind = "mesh"
        color = "#cc8866"
        cage = { points = [[0, 60, 0], [30, 60, 0], [0, 45, 30], [30, 45, 30]], faces = [[0, 2, 3, 1]] }
        \(keys)
        \(Self.ball + Self.bar)
        \(more)
        """
    }

    static let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"caged\"\nid = \"it\"\nat = [150, 200]\n"

    /// The movie loaded, its member written as `props/caged.toml` and any others beside it by name.
    func scene(member: String, movie: String = movie, others: [String: String] = [:]) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-join-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        for (name, text) in others { try text.write(to: folder.appendingPathComponent("props/\(name).toml"), atomically: true, encoding: .utf8) }
        try movie.write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("caged.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: What it reads

    func testOneNameIsReadWithItsReach() throws {
        let s = try scene(member: member("into = \"ball\"\nmeld = 4"))
        let n = try index(s, "it/skin")
        let mesh = try XCTUnwrap(s.actors[n].shape as? MeshShape)
        XCTAssertEqual(mesh.cage?.into, ["ball"])
        XCTAssertEqual(mesh.meld, 4)
        XCTAssertEqual(s.cageSources[n]?.joins, [try index(s, "it/ball")])
    }

    func testAListOfNamesIsResolvedInOrderAcrossParts() throws {
        let s = try scene(member: member("into = [\"bar\", \"ball\"]\nmeld = 2.5"))
        let n = try index(s, "it/skin")
        XCTAssertEqual(s.cageSources[n]?.joins, [try index(s, "it/bar"), try index(s, "it/ball")])
    }

    func testACageWithNoIntoJoinsNothing() throws {
        let s = try scene(member: member(""))
        let n = try index(s, "it/skin")
        XCTAssertEqual(s.cageSources[n]?.joins, [])
        XCTAssertEqual((s.actors[n].shape as? MeshShape)?.meld, 0)
    }

    func testAnotherCageMayBeNamed() throws {
        let other = """

        [[shape]]
        in = "body"
        id = "flap"
        kind = "mesh"
        color = "#cc8866"
        cage = { points = [[0, -60, 0], [30, -60, 0], [0, -45, 30]], faces = [[0, 2, 1]] }
        """
        let s = try scene(member: member("into = \"flap\"\nmeld = 3", more: other))
        XCTAssertEqual(s.cageSources[try index(s, "it/skin")]?.joins, [try index(s, "it/flap")])
    }

    // MARK: What it may not say

    func testTheTwoKeysComeTogether() {
        assertRefused(member("into = \"ball\""), says: ["shape[0].into`", "give `meld`"])
        assertRefused(member("meld = 3"), says: ["shape[0].meld`", "names none", "give it `into`"])
        assertRefused(member("into = \"ball\"\nmeld = -1"), says: ["shape[0].meld`", "more than 0"])
    }

    func testIntoIsANameOrAListOfNames() {
        for bad in ["3", "[]", "[\"ball\", 3]", "\"\""] {
            assertRefused(member("into = \(bad)\nmeld = 2"), says: ["shape[0].into`", "one mesh's `id` or a list of them"])
        }
        assertRefused(member("into = [\"ball\", \"ball\"]\nmeld = 2"), says: ["`ball` twice"])
    }

    func testANameThatIsNoMeshOfTheMemberIsRefused() {
        assertRefused(member("into = \"nose\"\nmeld = 2"), says: ["shape[0].into`", "`nose`", "no mesh's `id` in this member"])
        assertRefused(member("into = \"skin\"\nmeld = 2"), says: ["`skin`, the cage itself"])
        assertRefused(member("into = \"ball\"\nmeld = 2").replacingOccurrences(of: "id = \"ball\"", with: "id = \"ball\"\nhide = \"= 1\""),
                      says: ["`ball`", "left out of the movie"])
    }

    func testAReliefOrARegionIsRefusedForItsHost() {
        let relief = "\n[[shape]]\nin = \"body\"\nid = \"ridge\"\nkind = \"relief\"\nover = \"ball\"\naddress = [0.5, 0]\nwidth = 2\nrise = 1\nthrough = [[0, 0], [4, 0]]"
        assertRefused(member("into = \"ridge\"\nmeld = 2", more: relief), says: ["`ridge`, a relief", "no triangles of its own", "name its host, `"])
    }

    func testAMeshOfAnotherUseIsRefused() {
        let pebble = "[group.body]\njoint = [0, 0, 0]\n\n[[shape]]\nin = \"body\"\nid = \"pebble\"\nkind = \"mesh\"\naxis = [[0, -4, 0], [0, 4, 0]]\nrings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [8, 8] }, { at = 1, size = [0, 0] }]\ncolor = \"#cc8866\"\n"
        let movie = Self.movie + "\n[[shape]]\ncast-member = \"stone\"\nid = \"rock\"\nat = [50, 50]\n"
        XCTAssertThrowsError(try scene(member: member("into = \"pebble\"\nmeld = 2"), movie: movie, others: ["stone": pebble])) { error in
            XCTAssertTrue("\(error)".contains("`pebble`, a mesh of another use"), "\(error)")
        }
    }

    func testAMeshIsNotShadedIntoACage() {
        let crossing = "\n[[shape]]\nin = \"body\"\nid = \"rod\"\nkind = \"mesh\"\naxis = [[0, 0, -50], [0, 0, 50]]\nrings = [{ at = 0, size = [4, 4] }, { at = 1, size = [4, 4] }]\ncolor = \"#cc8866\"\ninto = \"skin\"\nmeld = 2"
        assertRefused(member("", more: crossing), says: ["`skin`, a cage", "a mesh is not shaded into a cage", "its own `into`"])
    }
}
