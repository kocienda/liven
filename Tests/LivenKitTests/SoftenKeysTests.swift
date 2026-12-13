import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A mesh's `soften`: the kinds of mesh that read it onto their spec, what it may say, and what refuses it.
final class SoftenKeysTests: XCTestCase {
    let path = "props/soft.toml.shape[0]"

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    func read(_ v: [String: Any]) throws -> MeshShape {
        let t = Table(v, path: path)
        let mesh = try MeshShape(t, try env())
        try Scene.checkMesh(t)
        return mesh
    }

    /// A tube lofted from rings, with `more` laid over it.
    func rings(_ more: [String: Any] = [:]) -> [String: Any] {
        var v: [String: Any] = [
            "kind": "mesh", "id": "tube", "in": "body", "color": "#cc8866", "shade": "#884433",
            "axis": [[0, 0, 0], [0, 100, 0]] as [Any],
            "rings": [["at": 0, "size": [40, 40]], ["at": 1, "size": [40, 40]]] as [Any],
        ]
        for (k, x) in more { v[k] = x }
        return v
    }

    /// A tube of rings in space, 64 round by 16 rings.
    func grid() -> FreePoints {
        FreePoints((0 ..< 16).flatMap { r in
            (0 ..< 64).map { c in
                let round = 2 * Double.pi * Double(c) / 64
                return SIMD3(30 * sin(round), 4 * Double(r) - 30, 30 * cos(round))
            }
        })
    }

    // MARK: The kinds that carry it

    func testAMeshFromRingsCarriesItOnItsSpec() throws {
        XCTAssertEqual(try read(rings(["soften": 3.5])).loft?.spec.soften, 3.5)
    }

    func testAMeshBentThroughPartsCarriesIt() throws {
        let mesh = try read(rings(["axis": ["upper", "lower", [0, 100, 0]] as [Any], "soften": 2]))
        XCTAssertEqual(try XCTUnwrap(mesh.bend).spec.soften, 2)
    }

    func testAWrapCarriesIt() throws {
        var v = rings(["wrap": [["mesh": "upper", "depth": 4]] as [Any], "soften": 6])
        v["rings"] = nil
        XCTAssertEqual(try XCTUnwrap(try read(v).wrap).spec.soften, 6)
    }

    func testAMeshOfRingsInSpaceCarriesIt() throws {
        let v: [String: Any] = ["kind": "mesh", "id": "band", "in": "body", "color": "#cc8866", "shade": "#884433", "surface": "band",
                                MeshShape.gridKey: grid(), "soften": 1.25]
        let mesh = try read(v)
        XCTAssertEqual(try XCTUnwrap(mesh.free).spec.soften, 1.25)
        XCTAssertEqual(mesh.loft?.spec.soften, 1.25)
    }

    /// A lock is lofted from rings on a grid of its own, so it takes the key as any loft does.
    func testAMeshGrownFromAnotherCarriesIt() throws {
        let mesh = try read(rings(["over": "host", "address": [0.5, 0] as [Any], "axis": [[0, 0, 0], [0, 0, 20]] as [Any], "soften": 2]))
        XCTAssertEqual(mesh.loft?.spec.soften, 2)
    }

    // MARK: Absent, it changes nothing

    func testAbsentTheSpecIsTheOneItWas() throws {
        let plain = try XCTUnwrap(try read(rings()).loft).spec
        XCTAssertEqual(plain.soften, 0)
        XCTAssertEqual(plain, LoftSpec(axis: plain.axis, stations: plain.stations, around: plain.around, steps: plain.steps, front: plain.front))
        XCTAssertEqual(try XCTUnwrap(try read(rings(["soften": 0])).loft).spec, plain, "a written 0 is the spec with none written")
        XCTAssertNotEqual(try XCTUnwrap(try read(rings(["soften": 2])).loft).spec, plain, "a softened mesh shares no surface with the plain one")
    }

    // MARK: What it may say

    func testItIsADistanceOfZeroOrMore() {
        for bad in [-1, Double.infinity] as [Double] {
            XCTAssertThrowsError(try read(rings(["soften": bad]))) { error in
                let said = "\(error)"
                XCTAssertTrue(said.contains("`\(path).soften`"), said)
                XCTAssertTrue(said.contains("is the distance, px, on the mesh's surface its tones are smoothed over"), said)
            }
        }
    }

    // MARK: What refuses it

    func testASlabRefusesItByName() {
        let slab: [String: Any] = ["kind": "mesh", "id": "plate", "in": "body", "color": "#cc8866", "d": "M -10 -10 L 10 -10 L 10 10 Z", "thick": 4, "soften": 2]
        XCTAssertThrowsError(try read(slab)) { error in
            let said = "\(error)"
            XCTAssertTrue(said.contains("`\(path).soften`"), said)
            XCTAssertTrue(said.contains("is a slab, its edges creased by design, and takes none"), said)
        }
    }

    /// A tube in the part `body` with a part `jaw` under it, then `shapes`.
    func member(_ shapes: String) -> String {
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

        [[shape]]
        in = "body"
        over = "tube"
        address = [0.5, 0]
        d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"

        """ + shapes
    }

    func scene(member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("soften-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/soft.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("soft.liven")
        try "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"soft\"\nid = \"it\"\nat = [150, 300]\n"
            .write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func assertRefused(_ shapes: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member(shapes)), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "\(error)", file: file, line: line) }
        }
    }

    func testEachLoadsWithoutIt() throws {
        XCTAssertNoThrow(try scene(member: member("kind = \"mesh\"\nrise = 4\ncolor = \"#2244cc\"\n")))
        XCTAssertNoThrow(try scene(member: member("kind = \"relief\"\nrise = 3\n")))
        XCTAssertNoThrow(try scene(member: member("kind = \"region\"\nlip = 4\ncarrier = \"jaw\"\n")))
    }

    func testAShellRefusesItInASentence() {
        assertRefused("kind = \"mesh\"\nrise = 4\ncolor = \"#2244cc\"\nsoften = 2\n",
                      says: [".soften`", "a shell is cut from its region on no grid of its own: it takes none"])
    }

    /// A relief and a region take no paint, and refuse `soften` as they refuse every other paint key.
    func testAReliefAndARegionRefuseItAsNoKeyOfTheirs() {
        assertRefused("kind = \"relief\"\nrise = 3\nsoften = 2\n", says: ["soften", "is not a key here"])
        assertRefused("kind = \"region\"\nlip = 4\ncarrier = \"jaw\"\nsoften = 2\n", says: ["soften", "is not a key here"])
        assertRefused("kind = \"relief\"\nrise = 3\ntones = 3\n", says: ["tones", "is not a key here"])
    }

    // MARK: A distance at each place

    /// A tube whose `soften` names a `fn` of its member's `bingo` block.
    func mapped(_ fn: String, soften: String = "soft") -> String {
        "bingo = \"\"\"\n\(fn)\n\"\"\"\n\n" + member("kind = \"relief\"\nrise = 3\n")
            .replacingOccurrences(of: "color = \"#cc2222\"", with: "color = \"#cc2222\"\nsoften = \"\(soften)\"")
    }

    func testAFunctionGivesTheDistanceAtEachPlace() throws {
        let s = try scene(member: mapped("fn soft(round, along) = 2 + 8 * along + round"))
        guard case .shape(let n)? = s.named["it/tube"] else { return XCTFail("no tube") }
        let spec = try XCTUnwrap(s.rootedMeshes[n]?.loft.spec), map = try XCTUnwrap(spec.softenMap)
        XCTAssertEqual(spec.soften, 0)
        XCTAssertTrue(spec.softens)
        XCTAssertEqual([map.around, map.rows], [MeshShape.softenAround, MeshShape.softenRows])
        XCTAssertEqual(map.distance(along: 0, degrees: 0), 2, accuracy: 1e-9)
        XCTAssertEqual(map.distance(along: 1, degrees: 0), 10, accuracy: 1e-9)
        XCTAssertEqual(map.distance(along: 0.5, degrees: 90), 6.25, accuracy: 1e-9)
    }

    func testANameThatGivesNoDistanceIsRefused() {

        func refused(_ fn: String, soften: String = "soft", says words: [String], line: UInt = #line) {
            XCTAssertThrowsError(try scene(member: mapped(fn, soften: soften)), line: line) { error in
                for w in [".soften`"] + words { XCTAssertTrue("\(error)".contains(w), "\(error)", line: line) }
            }
        }
        refused("fn other(round, along) = 2", says: ["is `soft`, which is no `fn` of its member's `bingo` block"])
        refused("fn soft(a) = 2", says: ["written `fn soft(a)`", "`fn <name>(round, along)`"])
        refused("fn soft(round, along) = along - 0.5", says: ["a number of 0 or more"])
        refused("fn soft(round, along) = [round, along]", says: ["a number of 0 or more"])
        refused("fn soft(round, along) = 2", soften: "not a name", says: ["is `not a name`", "a distance in px or the name of a `fn`"])
    }

    /// Outside a member no `bingo` block gives the function, so the mesh's table carries no map.
    func testANameOnAMeshNoMemberMadeIsRefused() {
        XCTAssertThrowsError(try read(rings(["soften": "soft"]))) { error in
            XCTAssertTrue("\(error)".contains("names `soft`"), "\(error)")
            XCTAssertTrue("\(error)".contains("a shape of a member in depth"), "\(error)")
        }
    }

    func testASlabAndAShellRefuseANameToo() {
        let slab: [String: Any] = ["kind": "mesh", "id": "plate", "in": "body", "color": "#cc8866", "d": "M -10 -10 L 10 -10 L 10 10 Z", "thick": 4, "soften": "soft"]
        XCTAssertThrowsError(try read(slab)) { XCTAssertTrue("\($0)".contains("is a slab"), "\($0)") }
        assertRefused("kind = \"mesh\"\nrise = 4\ncolor = \"#2244cc\"\nsoften = \"soft\"\n", says: [".soften`", "it takes none"])
    }

    /// A softened tube in a member loads, and the scene's own loft of it carries the number.
    func testASoftenedMeshLoads() throws {
        let s = try scene(member: member("kind = \"relief\"\nrise = 3\n").replacingOccurrences(of: "color = \"#cc2222\"", with: "color = \"#cc2222\"\nsoften = 5"))
        guard case .shape(let n)? = s.named["it/tube"] else { return XCTFail("no tube") }
        XCTAssertEqual(s.rootedMeshes[n]?.loft.spec.soften, 5, "the host relieved again keeps its soften")
    }
}
