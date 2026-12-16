import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The egg with relief (`Fixtures/relief/`): its reliefs are gathered onto its loft before it is lofted, so the
/// surface stands out over the ridge and the plateau and in over the socket, the art laid there follows it, and what
/// a relief may not be is refused.
final class ReliefFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/relief")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// The shape index of `<use>/<id>`.
    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func testTheEggLoadsWithItsReliefsOnItsSurface() throws {
        let s = try load("egg.liven")
        XCTAssertEqual(s.planeNotes, [])
        XCTAssertEqual(s.rigNotes, [])
        let egg = try index(s, "at-0/egg")
        let relieved = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
        XCTAssertEqual(relieved.spec.reliefs.count, 3)
        XCTAssertEqual(try XCTUnwrap(s.sized(egg, step: 1)).loft.spec.reliefs.count, 3, "the egg is drawn with its reliefs")
        // Drawn at a size, its grid is laid within a quarter px of that size over each relief, its columns closer across
        // each relief's stretch round and its rows across its stretch along, and stays even where it crosses neither.
        for step in [1, 2] {
            let sized = try XCTUnwrap(XCTUnwrap(s.sized(egg, step: step)).loft)
            XCTAssertEqual(sized.spec.within, 0.25 / Double(step), "step \(step)")
            XCTAssertLessThan(sized.gridStep(at: SurfaceAddress(0.42, 42)), 1.1, "over the cheek at step \(step)")
            XCTAssertGreaterThan(sized.gridStep(at: SurfaceAddress(0.15, 200)), 4, "across the back below every relief at step \(step)")
        }
        for name in ["brow", "cheek", "socket"] {
            let n = try index(s, "at-0/\(name)")
            XCTAssertTrue(s.actors[n].shape is ReliefShape, name)
            XCTAssertEqual(s.formPlaces[n]?.root, egg, name)
        }
    }

    func testTheSurfaceStandsOutOverTheRidgeAndThePlateauAndInsideTheSocket() throws {
        let s = try load("egg.liven")
        let egg = try index(s, "at-0/egg")
        let bare = try XCTUnwrap((s.actors[egg].shape as? MeshShape)?.loft)
        let relieved = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
        /// How far the relieved surface stands from the bare one at an address, along the bare one's normal.
        func off(_ a: SurfaceAddress) -> Double {
            simd_dot(relieved.point(at: a).vector - bare.point(at: a).vector, bare.normal(at: a).vector)
        }
        XCTAssertEqual(off(SurfaceAddress(0.6, -24)), -8, accuracy: 0.05, "the socket's middle is sunk its rise")
        XCTAssertEqual(off(SurfaceAddress(0.42, 42)), 7, accuracy: 0.05, "the plateau's middle stands its rise")
        // The brow's line bows to 1.5 px above its address at its middle, and stands its full rise over it.
        let brow = bare.tangents(at: SurfaceAddress(0.72, 0))
        XCTAssertEqual(off(SurfaceAddress(0.72 + 1.5 / brow.perShare, 0)), 5, accuracy: 0.05, "the ridge stands its rise over its line")
        XCTAssertEqual(off(SurfaceAddress(0.3, 180)), 0, accuracy: 1e-9, "the back of the egg is the bare egg")
        // Every place sampled inside the socket, an ellipse 20 px across each way and 9 px up and down, stands below
        // the bare egg.
        for x in stride(from: -16.0, through: 16, by: 4) {
            for y in stride(from: -6.0, through: 6, by: 3) where (x / 20) * (x / 20) + (y / 9) * (y / 9) < 0.8 {
                let ways = bare.tangents(at: SurfaceAddress(0.6, -24))
                let a = SurfaceAddress(0.6 - y / ways.perShare, -24 + x / ways.perDegree)
                XCTAssertLessThan(off(a), -0.5, "inside the socket at [\(x), \(y)]")
            }
        }
    }

    func testTheEyeLaidInTheSocketSinksWithIt() throws {
        let s = try load("egg.liven")
        let eye = try index(s, "at-0/eye")
        let egg = try XCTUnwrap(s.formPlaces[eye]?.over)
        let bare = try XCTUnwrap((s.actors[egg].shape as? MeshShape)?.loft)
        let drawn = try XCTUnwrap(XCTUnwrap(s.sized(egg, step: 1)).loft)
        let address = try XCTUnwrap(s.formPlaces[eye]?.address)
        XCTAssertLessThan(simd_length(drawn.pointAndNormal(at: address).point), simd_length(bare.pointAndNormal(at: address).point) - 7, "the eye's place is in the socket")
    }

    // MARK: Refusals

    /// The egg's member with `extra` appended, used once in a movie of its own, loaded.
    func loadWith(_ extra: String) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("relief-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let member = try String(contentsOf: folder.appendingPathComponent("props/relief-egg.toml"), encoding: .utf8)
        try (member + "\n" + extra).write(to: dir.appendingPathComponent("props/relief-egg.toml"), atomically: true, encoding: .utf8)
        let movie = "size = [400, 400]\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"relief-egg\"\nid = \"one\"\nat = [200, 200]\n"
        try movie.write(to: dir.appendingPathComponent("movie.liven"), atomically: true, encoding: .utf8)
        return try loadDrawing(scene: dir.appendingPathComponent("movie.liven")) as! Scene
    }

    func refusal(_ extra: String, _ words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try loadWith(extra), file: file, line: line) { error in
            XCTAssertTrue("\(error)".contains(words), "\(error)", file: file, line: line)
        }
    }

    func relief(_ keys: String) -> String { "[[shape]]\nin = \"head\"\nkind = \"relief\"\n\(keys)\n" }

    func testWhatAReliefMayNotBeIsRefused() throws {
        _ = try loadWith("")
        refusal(relief("over = \"egg\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 0"), "not 0")
        refusal(relief("over = \"egg\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2\ncolor = \"red\""), "color` is not a key here")
        refusal(relief("over = \"egg\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2\nframe = { opacity = \"0.5\" }"), "its `frame` takes rise")
        refusal(relief("over = \"nothing\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2"), "no mesh's `id`")
        refusal(relief("over = \"egg\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2\nwidth = 4\nrule = \"evenodd\""), "no `rule`")
        refusal(relief("over = \"egg\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2\nedge = \"wall\"\nlip = 3"), "a `wall` comes straight")
        refusal(relief("over = \"egg\"\naddress = [0.5, 0]\nd = \"M -5 600 L 5 600 L 5 610 Z\"\nrise = 2"), "fills nothing")
        // On a slab, on a shell and on another relief.
        let slab = "[[shape]]\nin = \"head\"\nid = \"tag\"\nkind = \"mesh\"\nd = \"M 0 0 L 20 0 L 20 10 Z\"\nthick = 4\ncolor = \"red\"\n"
        refusal(slab + relief("over = \"tag\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2"), "a mesh extruded from a path `d`: a relief shapes only")
        let shell = "[[shape]]\nin = \"head\"\nid = \"cap\"\nkind = \"mesh\"\nover = \"egg\"\naddress = [0.9, 0]\nd = \"M -20 -10 L 20 -10 L 20 10 L -20 10 Z\"\nrise = 3\ncolor = \"red\"\n"
        refusal(shell + relief("over = \"cap\"\naddress = [0.9, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2"), "a shell: a relief shapes only")
        refusal(relief("over = \"brow\"\naddress = [0.5, 0]\nd = \"M -5 -5 L 5 -5 L 5 5 Z\"\nrise = 2"), "a `relief`: a relief shapes only")
        // A mark laid over a relief, and a mesh grown from one.
        refusal("[[shape]]\nin = \"head\"\nkind = \"disc\"\nover = \"cheek\"\naddress = [0.5, 0]\nat = [0, 0]\nsize = [4, 4]\ncolor = \"red\"\n", "a relief, which is part of the surface")
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\nover = \"cheek\"\naddress = [0.5, 0]\naxis = [[0, 0, 0], [0, 0, 10]]\nrings = [{ at = 0, size = [4, 4] }, { at = 1, size = [0, 0] }]\ncolor = \"red\"\n", "a `relief`: a mesh grows only")
    }
}
