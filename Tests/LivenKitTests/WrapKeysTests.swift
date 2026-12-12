import XCTest
import LivenEngine
@testable import LivenKit

/// A wrapped mesh's keys, read over plain tables: what it refuses and what it reads.
final class WrapKeysTests: XCTestCase {
    let path = "props/skull.toml.shape[3]"

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    /// A well-formed wrap of two meshes, with `more` laid over it.
    func values(_ more: [String: Any] = [:]) -> [String: Any] {
        var v: [String: Any] = [
            "kind": "mesh", "id": "skin", "in": "body", "color": "#cc8866", "shade": "#884433",
            "axis": [[0, -110, 0], [0, 100, 0]] as [Any],
            "wrap": [["mesh": "upper", "depth": 4], ["mesh": "lower", "depth": 6]] as [Any],
        ]
        for (k, x) in more { v[k] = x }
        return v
    }

    func read(_ v: [String: Any]) throws -> MeshShape {
        let t = Table(v, path: path)
        let mesh = try MeshShape(t, try env())
        try Scene.checkMesh(t)
        return mesh
    }

    func assertRefused(_ v: [String: Any], at key: String, says words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try read(v), file: file, line: line) { error in
            let said = "\(error)"
            XCTAssertTrue(said.contains("`\(path).\(key)"), "names `\(key)`: \(said)", file: file, line: line)
            XCTAssertTrue(said.contains(words), said, file: file, line: line)
        }
    }

    func testAWellFormedWrapReadsWithItsDefaults() throws {
        let mesh = try read(values())
        let wrap = try XCTUnwrap(mesh.wrap)
        XCTAssertEqual(wrap.sources, [.init(mesh: "upper", depth: 4), .init(mesh: "lower", depth: 6)])
        XCTAssertEqual(wrap.bridge, 0)
        XCTAssertEqual(wrap.stations, 32)
        XCTAssertEqual(wrap.spec.around, 128)
        XCTAssertEqual(wrap.spec.steps, 2)
        XCTAssertEqual(wrap.spec.axis, [Point3(0, -110, 0), Point3(0, 100, 0)])
        XCTAssertNil(mesh.loft)
        XCTAssertNil(mesh.bend)
        XCTAssertTrue(mesh.mesh.indices.isEmpty)
        XCTAssertEqual(mesh.girth, 0)
    }

    func testWrittenKeysAndALoneTableRead() throws {
        let mesh = try read(values(["wrap": ["mesh": "upper", "depth": 0] as [String: Any], "bridge": 30, "stations": 48,
                                    "around": 64, "steps": 3, "hollow": 2, "front": [1, 0, 0] as [Any], "press": 3]))
        let wrap = try XCTUnwrap(mesh.wrap)
        XCTAssertEqual(wrap.sources, [.init(mesh: "upper", depth: 0)])
        XCTAssertEqual(wrap.bridge, 30)
        XCTAssertEqual(wrap.stations, 48)
        XCTAssertEqual(wrap.spec.around, 64)
        XCTAssertEqual(wrap.spec.steps, 3)
        XCTAssertEqual(wrap.spec.hollow, 2)
        XCTAssertEqual(mesh.press, 3)
        XCTAssertEqual(mesh.girth, 0, "a wrap rests on nothing of its own, so its material gives it no press")
    }

    /// List item 1: what a wrap does not take beside it.
    func testAWrapRefusesTheKeysOfALockABendAndASlab() {
        let words = "a mesh that wraps others takes its rings from them"
        assertRefused(values(["rings": [["at": 0, "size": [10, 10]]] as [Any]]), at: "rings", says: words)
        assertRefused(values(["over": "upper", "address": [0.5, 0] as [Any]]), at: "over", says: words)
        assertRefused(values(["address": [0.5, 0] as [Any]]), at: "address", says: words)
        assertRefused(values(["meld": 4]), at: "meld", says: words)
        assertRefused(values(["into": "upper"]), at: "into", says: words)
        assertRefused(values(["blend": 0.5]), at: "blend", says: words)
        assertRefused(values(["d": "M 0 0 L 10 0 L 10 10 Z"]), at: "d", says: words)
        assertRefused(values(["thick": 4]), at: "thick", says: words)
        assertRefused(values(["rule": "evenodd"]), at: "rule", says: words)
        assertRefused(values(["axis": ["neck", [0, 100, 0]] as [Any]]), at: "axis[0]", says: "does not bend through parts")
    }

    func testAShellWithAWrapIsRefused() {
        var shell = values(["over": "upper", "address": [0.5, 0] as [Any], "d": "M -10 -10 L 10 -10 L 10 10 Z", "rise": 4])
        shell["axis"] = nil
        assertRefused(shell, at: "over", says: "a mesh that wraps others")
    }

    /// List item 2: a wrap's own keys written wrong.
    func testAWrapsOwnKeysAreHeldToTheirRanges() {
        assertRefused(values(["wrap": [["mesh": "upper"]] as [Any]]), at: "wrap[0]", says: "depth")
        assertRefused(values(["wrap": [["mesh": "upper", "depth": 4, "grow": 2]] as [Any]]), at: "wrap[0]", says: "grow")
        assertRefused(values(["wrap": ["upper"] as [Any]]), at: "wrap[0]", says: "a mesh this one wraps")
        assertRefused(values(["wrap": [] as [Any]]), at: "wrap", says: "names no mesh")
        assertRefused(values(["wrap": [["mesh": "upper", "depth": -1]] as [Any]]), at: "wrap[0].depth", says: "0 or more")
        assertRefused(values(["wrap": [["mesh": "upper", "depth": Double.infinity]] as [Any]]), at: "wrap[0].depth", says: "0 or more")
        assertRefused(values(["bridge": -2]), at: "bridge", says: "0 or more")
        assertRefused(values(["stations": 3]), at: "stations", says: "4 to 128")
        assertRefused(values(["stations": 129]), at: "stations", says: "4 to 128")
        assertRefused(values(["stations": 32.5]), at: "stations", says: "4 to 128")
        assertRefused(values(["around": 4]), at: "around", says: "8 to 256")
        assertRefused(values(["around": 300]), at: "around", says: "8 to 256")
    }

    /// List item 3: a wrap's keys on a mesh with no wrap.
    func testBridgeAndStationsGoWithAWrap() {
        var plain = values(["rings": [["at": 0, "size": [10, 10]], ["at": 1, "size": [10, 10]]] as [Any]])
        plain["wrap"] = nil
        XCTAssertNoThrow(try read(plain))
        for key in ["bridge", "stations"] {
            var with = plain
            with[key] = 8
            assertRefused(with, at: key, says: "goes with `wrap`")
        }
    }
}
