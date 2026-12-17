import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A mesh written as a cage: its points, their names, its faces and creases read from its member's file, the
/// arrangement checked, and every key a cage takes none of refused by name.
final class CageKeysTests: XCTestCase {
    /// A cube's eight corners as a cage, the first named `tip` and its x a formula of the param `wide`.
    static let cube = """
    cage = { points = [
      { name = "tip", at = ["= -$wide", -20, -20] }, [20, -20, -20], [20, 20, -20], [-20, 20, -20],
      [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20],
    ], faces = [
      ["tip", 3, 2, 1], [4, 5, 6, 7], ["tip", 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, "tip", 4, 7],
    ] }
    """

    func member(cage: String = cube, more: String = "", shapes: String = "") -> String {
        """
        [params]
        wide = 20

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "skin"
        kind = "mesh"
        color = "#cc8866"
        \(cage)
        \(more)
        \(shapes)
        """
    }

    let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"caged\"\nid = \"it\"\nat = [150, 200]\n"

    func scene(member: String, movie: String? = nil) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try (movie ?? self.movie).write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("caged.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func caged(_ s: Scene, _ name: String) throws -> MeshShape.Caged {
        let n = try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
        return try XCTUnwrap((s.actors[n].shape as? MeshShape)?.cage, name)
    }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: What it reads

    func testACubeReadsItsPointsNamesFacesAndArrangement() throws {
        let c = try caged(try scene(member: member()), "it/skin")
        XCTAssertEqual(c.cage.points.count, 8)
        XCTAssertEqual(c.names, ["tip"] + [String?](repeating: nil, count: 7))
        XCTAssertEqual(c.cage.arrangement.faces[0], [0, 3, 2, 1], "a name stands for its point's place")
        XCTAssertEqual(c.cage.arrangement.faces[5], [3, 0, 4, 7])
        XCTAssertEqual(c.cage.arrangement.edges.count, 12)
        XCTAssertTrue((0 ..< 12).allSatisfy { !c.cage.arrangement.isBorder($0) }, "a cube is closed")
        XCTAssertEqual(c.cage.points[0], Point3(-20, -20, -20))
    }

    func testAPointIsAFormulaOfTheMembersParams() throws {
        let two = movie + "\n[[shape]]\ncast-member = \"caged\"\nid = \"other\"\nat = [100, 200]\nwith = { wide = 35 }\n"
        let s = try scene(member: member(), movie: two)
        XCTAssertEqual(try caged(s, "it/skin").cage.points[0], Point3(-20, -20, -20))
        XCTAssertEqual(try caged(s, "other/skin").cage.points[0], Point3(-35, -20, -20))
    }

    func testCreasesAreReadByNumberOrName() throws {
        let cage = "cage = { points = [{ name = \"tip\", at = [0, 0, 0] }, [10, 0, 0], [10, 10, 0], [0, 10, 0]], faces = [[\"tip\", 1, 2, 3]], creases = [[\"tip\", 1], [3, 2]] }"
        let c = try caged(try scene(member: member(cage: cage)), "it/skin")
        XCTAssertEqual(c.cage.arrangement.creases, [Cage.Edge(0, 1), Cage.Edge(2, 3)])
    }

    func testAnOpenSheetIsACage() throws {
        let c = try caged(try scene(member: member(cage: "cage = { points = [[0, 0, 0], [10, 0, 0], [10, 10, 0], [0, 10, 0]], faces = [[0, 1, 2, 3]] }")), "it/skin")
        XCTAssertTrue((0 ..< 4).allSatisfy { c.cage.arrangement.isBorder($0) })
    }

    func testItsGirthIsItsWidestExtent() throws {
        let s = try scene(member: member())
        let n = try XCTUnwrap(s.actors.indices.first { s.named["it/skin"] == .shape($0) })
        XCTAssertEqual((s.actors[n].shape as? MeshShape)?.girth, 40)
    }

    // MARK: Its refusals

    func testItsPointsFacesAndCreasesAreRefusedWhereWrittenWrong() {
        assertRefused(member(cage: "cage = [1, 2]"), says: ["shape[0].cage` is the cage's points and faces"])
        assertRefused(member(cage: "cage = { points = [[0, 0, 0]], faces = [[0, 0, 0]], holes = 1 }"), says: ["holes"])
        assertRefused(member(cage: "cage = { faces = [[0, 1, 2]] }"), says: ["needs `points`"])
        assertRefused(member(cage: "cage = { points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]] }"), says: ["needs `faces`"])
        assertRefused(member(cage: "cage = { points = [[0, 0], [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 2]] }"), says: ["cage.points[0]` is a point, three numbers"])
        assertRefused(member(cage: "cage = { points = [{ name = \"a\" }, [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 2]] }"), says: ["cage.points[0]` needs `at`"])
        assertRefused(member(cage: "cage = { points = [{ name = \"\", at = [0, 0, 0] }, [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 2]] }"), says: ["cage.points[0].name"])
        assertRefused(member(cage: "cage = { points = [{ name = \"a\", at = [0, 0, 0] }, { name = \"a\", at = [1, 0, 0] }, [0, 1, 0]], faces = [[0, 1, 2]] }"),
                      says: ["cage.points[1].name` is `a`", "points[0]` is named already"])
        assertRefused(member(cage: "cage = { points = [{ name = \"a\", at = [0, 0, 0] }, [1, 0, 0], [0, 1, 0]], faces = [[\"b\", 1, 2]] }"),
                      says: ["cage.faces[0][0]` names `b`", "its named points are `a`"])
        assertRefused(member(cage: "cage = { points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 3]] }"),
                      says: ["cage.faces[0][2]` is a point of the cage", "0 to 2"])
        assertRefused(member(cage: "cage = { points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 2]], creases = [[0]] }"),
                      says: ["cage.creases[0]` is an edge kept sharp"])
    }

    func testTheArrangementIsCheckedWithTheFaceAndItsNamedPoints() {
        assertRefused(member(cage: "cage = { points = [{ name = \"a\", at = [0, 0, 0] }, [1, 0, 0], [0, 1, 0]], faces = [[\"a\", 1]] }"),
                      says: ["shape[0].cage`", "face 0 has 2 corners", "its named points: 0 `a`"])
        assertRefused(member(cage: "cage = { points = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0]], faces = [[0, 1, 2], [0, 1, 3]] }"),
                      says: ["faces 0 and 1 run edge 0–1 the same way"])
        assertRefused(member(cage: "cage = { points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 2]], creases = [[0, 0]] }"),
                      says: ["crease 0–0 is no edge of its faces"])
    }

    func testEveryKeyACageTakesNoneOfIsRefusedByName() {
        let refused: [(String, String)] = [
            ("rings = []", "takes no `rings`"), ("surface = \"band\"", "takes no `surface`"), ("d = \"M0 0 L10 0 L0 10 Z\"", "takes no `d`"),
            ("axis = [[0, 0, 0], [0, 1, 0]]", "has no axis"), ("front = [0, 0, 1]", "has no axis"), ("blend = 0.4", "has no axis"),
            ("around = 32", "smoothed to the size it is drawn at"), ("steps = 4", "smoothed to the size"),
            ("pattern = { kind = \"stripes\" }", "a pattern is laid by a loft's address"),
            ("over = \"bone\"", "grows from no mesh"), ("hollow = 2", "takes no relief"), ("soften = 4", "smooth already"),
            ("rim = 2", "with no wall"), ("cut = [0, 1, 0]", "not cut by a plane"), ("thick = 4", "path `d`"),
            ("land = []", "each by its own `land`"), ("cast = []", "set down whole"), ("bridge = 3", "set down whole"),
            ("behind = 4", "set down whole"),
        ]
        for (key, words) in refused {
            let name = String(key.prefix { $0 != " " })
            assertRefused(member(more: key), says: ["shape[0].\(name)`: a `cage` takes no `\(name)`", words])
        }
    }

    func testArtOverACageWithNoChartAReliefAndALockOnOneWithNoChartAreRefused() {
        assertRefused(member(shapes: "\n[[shape]]\nin = \"body\"\nkind = \"disc\"\nover = \"skin\"\naddress = [0.5, 0]\nat = [0, 0]\nsize = [4, 4]\ncolor = \"#000000\""),
                      says: ["names `skin`, a cage with no chart: art lies on a cage by its chart", "`seams = []`"])
        assertRefused(member(shapes: "\n[[shape]]\nin = \"body\"\nkind = \"relief\"\nover = \"skin\"\naddress = [0.5, 0]\nwidth = 2\nrise = 1\nthrough = [[0, 0], [4, 0]]"),
                      says: ["names `skin`, a cage: a relief is laid on its host's rows and columns, which a cage has none of"])
        assertRefused(member(shapes: "\n[[shape]]\nin = \"body\"\nkind = \"mesh\"\nover = \"skin\"\naddress = [0.5, 0]\naxis = [[0, 0, 0], [0, 0, 5]]\nrings = [{ at = 0, size = [2, 2] }, { at = 1, size = [1, 1] }]\ncolor = \"#000000\""),
                      says: ["names `skin`, a cage with no chart: a mesh grows from a cage at a place on its chart"])
    }
}
