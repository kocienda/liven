import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The keys a hole through a mesh and two crossing meshes are written by: a relief's `open`, a mesh's `inside`,
/// `front` and `into`, Bingo's `tan`, and the light and camera a referred file gives.
final class MeshHolesTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-holes-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        try text.write(to: scratch.appendingPathComponent(path), atomically: true, encoding: .utf8)
    }

    func member(egg: String = "", bar: String = "meld = 8\ninto = \"egg\"", relief: String = "open = true") -> String {
        """
        about = "an egg with a hole through its front and a bar through its middle"
        height = 240

        [group.head]
        joint = [0, 0, 0]

        [[shape]]
        in = "head"
        id = "egg"
        kind = "mesh"
        axis = [[0, -100, 0], [0, 100, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.2, size = [140, 140] }, { at = 0.8, size = [140, 140] }, { at = 1, size = [0, 0] }]
        color = "cream"
        inside = "#201810"
        \(egg)

        [[shape]]
        in = "head"
        id = "eye"
        kind = "relief"
        over = "egg"
        address = [0.5, 0]
        d = "M -20 -20 L 20 -20 L 20 20 L -20 20 Z"
        rise = -3
        edge = "wall"
        \(relief)

        [[shape]]
        in = "head"
        id = "bar"
        kind = "mesh"
        axis = [[-140, 0, 0], [140, 0, 0]]
        rings = [{ at = 0, size = [30, 30] }, { at = 1, size = [30, 30] }]
        color = "cream"
        \(bar)

        """
    }

    let movie = """
    size = [400, 400]
    fps = 2
    end = 1

    [style]
    name = "neomod"

    [camera]

    [[shape]]
    cast-member = "holed"
    id = "one"
    at = [200, 200]

    """

    func load(_ name: String = "a.liven") throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: scratch.appendingPathComponent(name)) as? Scene)
    }

    func refused() -> String {
        do {
            _ = try loadDrawing(scene: scratch.appendingPathComponent("a.liven"))
            XCTFail("expected a refusal")
            return ""
        } catch {
            return "\(error)"
        }
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func testAnOpenReliefAnInsideAndAnIntoReachTheLofts() throws {
        try write(member(), "props/holed.toml")
        try write(movie, "a.liven")
        let s = try load()
        let egg = try index(s, "one/egg"), bar = try index(s, "one/bar")
        let host = try XCTUnwrap(try XCTUnwrap(s.rootedMeshes[egg]).loft)
        XCTAssertEqual(host.spec.reliefs.map(\.open), [true])
        XCTAssertNotNil((s.actors[egg].shape as? MeshShape)?.inside)
        XCTAssertNil((s.actors[bar].shape as? MeshShape)?.inside)
        let joins = try XCTUnwrap(s.rootedMeshes[bar]).loft.spec.joins
        XCTAssertEqual(joins.map(\.reach), [8])
        XCTAssertEqual(joins.map(\.share), [1], "one way, the bar takes the egg's tone whole")
        // Through the hole, clear of the bar behind it, is the inside's dark; beside the hole is the cream.
        let image = try s.image(at: 0, scale: 1, ground: true)
        XCTAssertLessThan(try red(image, 200, 182), 80, "through the hole")
        XCTAssertGreaterThan(try red(image, 200, 150), 150, "the egg beside it")
    }

    /// The red of the pixel at `x`, `y`, 0 to 255.
    func red(_ image: CGImage, _ x: Int, _ y: Int) throws -> Int {
        var px = [UInt8](repeating: 0, count: 4)
        let c = try XCTUnwrap(CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.draw(image, in: CGRect(x: -x, y: -y, width: image.width, height: image.height))
        return Int(px[0])
    }

    func number(_ text: String) throws -> Double {
        guard case .number(let n) = try Bingo.evaluate(text, in: Bingo.Scope()) else { throw LivenError("not a number") }
        return n
    }

    func testTwoMeshesThatNameEachOtherMeetHalfway() throws {
        try write(member(egg: "meld = 8\ninto = \"bar\""), "props/holed.toml")
        try write(movie, "a.liven")
        let s = try load()
        XCTAssertEqual(try XCTUnwrap(s.rootedMeshes[try index(s, "one/bar")]).loft.spec.joins.map(\.share), [0.5])
        XCTAssertEqual(try XCTUnwrap(s.rootedMeshes[try index(s, "one/egg")]).loft.spec.joins.map(\.share), [0.5])
    }

    /// The member with its bar in a part `arm` hung from the head at `joint`, the bar's axis written in that part's
    /// space so it stands where it stood.
    func armed(egg: String = "", bar: String = "meld = 8\ninto = \"egg\"", joint: SIMD3<Double> = SIMD3(20, 10, 5)) -> String {
        func n(_ v: Double) -> String { String(format: "%g", v) }
        return member(egg: egg, bar: bar)
            .replacingOccurrences(of: "[[shape]]\nin = \"head\"\nid = \"egg\"",
                                  with: "[group.arm]\nin = \"head\"\njoint = [\(n(joint.x)), \(n(joint.y)), \(n(joint.z))]\n\n[[shape]]\nin = \"head\"\nid = \"egg\"")
            .replacingOccurrences(of: "in = \"head\"\nid = \"bar\"", with: "in = \"arm\"\nid = \"bar\"")
            .replacingOccurrences(of: "axis = [[-140, 0, 0], [140, 0, 0]]",
                                  with: "axis = [[\(n(-140 - joint.x)), \(n(-joint.y)), \(n(-joint.z))], [\(n(140 - joint.x)), \(n(-joint.y)), \(n(-joint.z))]]")
    }

    /// A mesh in a part below its host's is shaded into it at rest: the host placed into the mesh's part space by
    /// the rest skeleton, the mesh shaded as the same mesh written in the host's own part is.
    func testAMeshIsShadedIntoAHostInAPartAbove() throws {
        try write(movie, "a.liven")
        // Rows along the bar, so its grid has vertices within the reach of where it crosses the egg.
        let stepped = "meld = 8\ninto = \"egg\"\nsteps = 56"
        try write(member(bar: stepped), "props/holed.toml")
        let same = try XCTUnwrap(try load().rootedMeshes[try index(try load(), "one/bar")])
        try write(armed(bar: stepped), "props/holed.toml")
        let s = try load()
        let below = try XCTUnwrap(s.rootedMeshes[try index(s, "one/bar")])
        let join = try XCTUnwrap(below.loft.spec.joins.first)
        XCTAssertEqual(join.share, 1)
        XCTAssertEqual(join.place, .move(Direction3(-20, -10, -5)), "the head's mesh as it stands from the arm's joint at rest")
        XCTAssertEqual(same.loft.spec.joins.first?.place, .identity, "a host in the mesh's own part is joined where it stands")
        XCTAssertEqual(below.mesh.normals.count, same.mesh.normals.count)
        var most: Float = 0, turned = 0
        let plain = try Loft({ var spec = below.loft.spec; spec.joins = []; return spec }()).mesh()
        for k in below.mesh.normals.indices {
            most = max(most, simd_distance(below.mesh.normals[k], same.mesh.normals[k]))
            if simd_distance(below.mesh.normals[k], plain.normals[k]) > 0.05 { turned += 1 }
        }
        XCTAssertLessThan(most, 1e-4, "shaded as the bar written in the head is")
        XCTAssertGreaterThan(turned, 0)
    }

    func testTwoMeshesAcrossPartsThatNameEachOtherMeetHalfway() throws {
        try write(armed(egg: "meld = 8\ninto = \"bar\""), "props/holed.toml")
        try write(movie, "a.liven")
        let s = try load()
        let bar = try XCTUnwrap(s.rootedMeshes[try index(s, "one/bar")]).loft.spec.joins
        let egg = try XCTUnwrap(s.rootedMeshes[try index(s, "one/egg")]).loft.spec.joins
        XCTAssertEqual(bar.map(\.share), [0.5])
        XCTAssertEqual(egg.map(\.share), [0.5])
        XCTAssertEqual(bar.first?.place, .move(Direction3(-20, -10, -5)))
        XCTAssertEqual(egg.first?.place, .move(Direction3(20, 10, 5)), "each through the other's placement turned about")
    }

    /// `into` looks in the mesh's own part and the parts above it: a mesh in a part beside it or below it that does
    /// not name it back is not found, and the refusal says where it looked.
    func testIntoDoesNotReachAPartBelowOrBeside() throws {
        try write(movie, "a.liven")
        try write(armed(egg: "meld = 8\ninto = \"bar\"", bar: ""), "props/holed.toml")
        XCTAssertTrue(refused().contains("names `bar`, which is no mesh lofted from rings in this mesh's own part or a part above it"), refused())
    }

    func testARelifThatIsNotOpenLeavesItsHostWhole() throws {
        try write(member(relief: ""), "props/holed.toml")
        try write(movie, "a.liven")
        let s = try load()
        XCTAssertEqual(try XCTUnwrap(s.rootedMeshes[try index(s, "one/egg")]).loft.spec.reliefs.map(\.open), [false])
    }

    func testIntoIsRefusedWithoutAMeldAndForANameThatIsNoMesh() throws {
        try write(movie, "a.liven")
        try write(member(bar: "into = \"egg\""), "props/holed.toml")
        XCTAssertTrue(refused().contains("give `meld`"), refused())
        try write(member(bar: "meld = 8\ninto = \"nose\""), "props/holed.toml")
        XCTAssertTrue(refused().contains("names `nose`"), refused())
    }

    func testFrontTurnsWhereAMeshsDegreesAreCountedFrom() throws {
        try write(member(egg: "front = [1, 0, 0]"), "props/holed.toml")
        try write(movie, "a.liven")
        let s = try load()
        let loft = try XCTUnwrap(try XCTUnwrap(s.rootedMeshes[try index(s, "one/egg")]).loft)
        let p = loft.point(at: SurfaceAddress(0.5, 0)).vector
        XCTAssertGreaterThan(p.x, 60, "around 0 now faces x")
        XCTAssertEqual(p.z, 0, accuracy: 1e-6)
        try write(member(egg: "front = [0, 0, 0]"), "props/holed.toml")
        XCTAssertTrue(refused().contains("not all 0"), refused())
    }

    func testTanIsTheTangentInDegrees() throws {
        XCTAssertEqual(try number("= tan(45)"), 1, accuracy: 1e-12)
        XCTAssertEqual(try number("= tan(0)"), 0, accuracy: 1e-12)
        XCTAssertEqual(try number("= tan(-30)"), -(1.0 / 3).squareRoot(), accuracy: 1e-12)
    }

    func testAReferredFileGivesItsLightAndCamera() throws {
        try write(member(), "props/holed.toml")
        try write("size = [400, 400]\nfps = 2\n\n[style]\nname = \"neomod\"\n\n[light]\nsky = \"#d9cdb4\"\nfrom = [0, 1, 0]\n\n[camera]\nkind = \"orthographic\"\n", "show.liven")
        try write("refer = \"show.liven\"\nend = 1\n\n[[shape]]\ncast-member = \"holed\"\nid = \"one\"\nat = [200, 200]\n", "a.liven")
        let s = try load()
        let from = try XCTUnwrap(s.env.light).from
        XCTAssertEqual(simd_normalize(from).y, 1, accuracy: 1e-9)
        XCTAssertEqual(s.env.camera?.kind, .orthographic)
        // The movie's own key wins, table into table.
        try write("refer = \"show.liven\"\nend = 1\n\n[light]\nfrom = [1, 0, 0]\n\n[[shape]]\ncast-member = \"holed\"\nid = \"one\"\nat = [200, 200]\n", "b.liven")
        let own = try load("b.liven")
        XCTAssertEqual(simd_normalize(try XCTUnwrap(own.env.light).from).x, 1, accuracy: 1e-9)
        XCTAssertEqual(own.env.camera?.kind, .orthographic)
    }
}
