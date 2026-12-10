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
        let host = try XCTUnwrap(s.rootedMeshes[egg]).loft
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
        let loft = try XCTUnwrap(s.rootedMeshes[try index(s, "one/egg")]).loft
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
