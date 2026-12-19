import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A mesh's `edge_line`: what it reads, what it refuses, and how it reaches the painter.
final class EdgeLineKeysTests: XCTestCase {
    let path = "props/lined.toml.shape[0]"

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "neomod", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    func read(_ v: [String: Any]) throws -> MeshShape {
        let t = Table(v, path: path)
        let mesh = try MeshShape(t, try env())
        try Scene.checkMesh(t)
        return mesh
    }

    func rings(_ line: Any?) -> [String: Any] {
        var v: [String: Any] = [
            "kind": "mesh", "id": "tube", "in": "body", "color": "#cc8866", "shade": "#884433",
            "axis": [[0, 0, 0], [0, 100, 0]] as [Any],
            "rings": [["at": 0, "size": [40, 40]], ["at": 1, "size": [40, 40]]] as [Any],
        ]
        v["edge_line"] = line
        return v
    }

    // MARK: What it reads

    func testItReadsEveryKey() throws {
        let line = try XCTUnwrap(try read(rings(["width": 0.35, "color": "#112233", "where": "always", "outline": true])).edgeLine)
        XCTAssertEqual(line.width, 0.35)
        XCTAssertEqual(line.color?.components?.prefix(3).map { ($0 * 255).rounded() }, [0x11, 0x22, 0x33])
        XCTAssertTrue(line.always)
        XCTAssertTrue(line.outline)
    }

    func testItsDefaultsAreSameToneTheMeshsDeepestToneAndNoOutline() throws {
        let line = try XCTUnwrap(try read(rings(["width": 2])).edgeLine)
        XCTAssertNil(line.color, "the painter takes the mesh's deepest tone")
        XCTAssertFalse(line.always)
        XCTAssertFalse(line.outline)
    }

    func testAColorMayBeARole() throws {
        XCTAssertNotNil(try XCTUnwrap(try read(rings(["width": 1, "color": "ink"])).edgeLine).color)
    }

    func testAbsentItAsksForNone() throws {
        XCTAssertNil(try read(rings(nil)).edgeLine)
    }

    func testAWidthOfZeroAsksForNone() throws {
        XCTAssertNil(try read(rings(["width": 0])).edgeLine)
        XCTAssertNil(try read(rings(["width": 0, "color": "ink", "where": "always", "outline": true])).edgeLine)
    }

    func testASlabAndALockMayAsk() throws {
        let slab: [String: Any] = ["kind": "mesh", "id": "plate", "in": "body", "color": "#cc8866", "shade": "#884433", "d": "M -10 -10 L 10 -10 L 10 10 Z", "thick": 4,
                                   "edge_line": ["width": 1]]
        XCTAssertNotNil(try read(slab).edgeLine)
        var lock = rings(["width": 1])
        lock["over"] = "host"
        lock["address"] = [0.5, 0] as [Any]
        lock["axis"] = [[0, 0, 0], [0, 0, 20]] as [Any]
        XCTAssertNotNil(try read(lock).edgeLine)
    }

    // MARK: What it refuses

    func assertRefused(_ line: Any, says words: [String], file: StaticString = #filePath, line at: UInt = #line) {
        XCTAssertThrowsError(try read(rings(line)), file: file, line: at) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "\(error)", file: file, line: at) }
        }
    }

    func testItIsATable() {
        assertRefused(2, says: ["`\(path).edge_line` is a table", "`{ width, color, where, outline }`"])
    }

    func testItNeedsAWidthOfZeroOrMore() {
        assertRefused([String: Any](), says: ["`\(path).edge_line` needs `width`"])
        for bad in [-1, -0.001, Double.infinity, Double.nan] as [Double] {
            assertRefused(["width": bad], says: ["`\(path).edge_line.width` is how wide the line is in px of the member, 0 for no line"])
        }
    }

    func testWhereIsSameToneOrAlways() {
        assertRefused(["width": 1, "where": "sometimes"], says: ["`\(path).edge_line.where` is `same-tone`", "or `always`, not `sometimes`"])
    }

    func testItTakesNoOtherKey() {
        assertRefused(["width": 1, "tone": 2], says: ["`\(path).edge_line.tone`", "`edge_line` takes `width`, `color`, `where`, `outline`, not `tone`"])
    }

    func testOutlineIsTrueOrFalse() {
        assertRefused(["width": 1, "outline": "yes"], says: ["`\(path).edge_line.outline` must be true or false"])
    }

    // MARK: In a movie

    /// A tube in the part `body` asking for `line`, with art over it whose keys `shapes` goes on with.
    func member(line: String = "", _ shapes: String = "") -> String {
        """
        [group.body]
        joint = [0, 0, 0]

        [group.jaw]
        in = "body"
        joint = [0, 40, 0]

        [[shape]]
        in = "body"
        id = "tube"
        kind = "mesh"
        axis = [[0, 0, 0], [0, 100, 0]]
        rings = [{ at = 0, size = [40, 40] }, { at = 1, size = [40, 40] }]
        color = "#cc2222"
        \(line)

        [[shape]]
        in = "body"
        over = "tube"
        address = [0.5, 0]
        d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"

        """ + shapes
    }

    /// What makes the art over the tube a mark, flat art in a color of its own.
    static let art = "kind = \"path\"\nbox = [20, 20]\nat = [0, 0]\nsize = [20, 20]\ncolor = \"#2222cc\"\n"

    func scene(member: String, use: String = "") throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("edge-line-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/lined.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("lined.liven")
        try "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"lined\"\nid = \"it\"\nat = [150, 300]\n\(use)\n"
            .write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    /// Each surface the plan paints at the start, with its line.
    func painted(_ s: Scene) throws -> [SurfacePaint] {
        try s.plan(at: 0, scale: 1, ground: true).items.flatMap(\.ops).compactMap { op -> SurfacePaint? in
            if case .surface(_, let paint) = op { paint } else { nil }
        }
    }

    func scale(_ t: Transform3) -> Double {
        let m = t.matrix
        return (simd_length(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z)) + simd_length(SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z))
            + simd_length(SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))) / 3
    }

    func testTheMeshCarriesItToThePainterAndItsArtDoesNot() throws {
        let paints = try painted(try scene(member: member(line: "edge_line = { width = 0.5, where = \"always\", outline = true }", Self.art)))
        let tube = try XCTUnwrap(paints.first { !$0.art }), art = try XCTUnwrap(paints.first(where: \.art))
        let line = try XCTUnwrap(tube.edgeLine)
        XCTAssertEqual(line.width, 0.5 * scale(tube.toWorld), accuracy: 1e-9)
        XCTAssertTrue(line.always)
        XCTAssertTrue(line.outline)
        XCTAssertNil(line.color)
        XCTAssertNil(art.edgeLine, "art is its host's surface and asks for nothing")
    }

    func testItsWidthScalesWithItsUse() throws {
        let one = try XCTUnwrap(try painted(try scene(member: member(line: "edge_line = { width = 0.5 }", Self.art))).first { !$0.art }?.edgeLine)
        let two = try XCTUnwrap(try painted(try scene(member: member(line: "edge_line = { width = 0.5 }", Self.art), use: "scale = 2")).first { !$0.art }?.edgeLine)
        XCTAssertEqual(two.width, 2 * one.width, accuracy: 1e-6)
    }

    func testAMeshThatAsksForNoneCarriesNone() throws {
        XCTAssertTrue(try painted(try scene(member: member(Self.art))).allSatisfy { $0.edgeLine == nil })
    }

    func testAShellAsksForOneOfItsOwn() throws {
        let s = try scene(member: member(line: "", "kind = \"mesh\"\nrise = 4\ncolor = \"#2244cc\"\nedge_line = { width = 1 }\n"))
        let lined = try painted(s).filter { $0.edgeLine != nil }
        XCTAssertEqual(lined.count, 1, "the shell, and not its host")
        XCTAssertFalse(lined[0].art)
    }

    /// A relief and a region are part of their host's surface, and refuse it as no key of theirs.
    func testAReliefAndARegionRefuseIt() {
        for shapes in ["kind = \"relief\"\nrise = 3\nedge_line = { width = 1 }\n", "kind = \"region\"\nlip = 4\ncarrier = \"jaw\"\nedge_line = { width = 1 }\n"] {
            XCTAssertThrowsError(try scene(member: member(shapes))) { error in
                for w in ["edge_line", "is not a key here"] { XCTAssertTrue("\(error)".contains(w), "\(error)") }
            }
        }
    }
}
