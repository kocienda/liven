import XCTest
import LivenEngine
@testable import LivenKit

/// A camera whose formulas read where a thing stands in the world: it follows a walker and a billboard, a loop
/// through the camera is refused with its chain named, and a camera that follows a walker stops when it stops.
final class CameraFollowTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-follow-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data(figure.utf8).write(to: scratch.appendingPathComponent("props/figure.toml"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A small member in depth: a chest with an arm, and a ball on the chest.
    let figure = """
    height = 240

    [group.chest]
    joint = [0, 160, 0]

    [group.arm]
    in = "chest"
    joint = [30, 0, 0]
    turn = [0, 0, -60]

    [[shape]]
    in = "chest"
    kind = "ball"
    radius = 30
    """

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// A four-second movie under a light, its camera's keys and its things given.
    func movie(camera: String, _ things: String) -> String {
        "size = [1280, 720]\nfps = 24\nend = 4\n\n[style]\nname = \"neomod\"\n\n[light]\nsky = \"#b9dfea\"\n\n[camera]\n\(camera)\n\n\(things)"
    }

    /// The figure `f`, walking from the left to the right over the first two seconds, then standing; `keys` added.
    func walker(_ keys: String = "") -> String {
        "[[shape]]\ncast-member = \"figure\"\nid = \"f\"\nat = [300, 600]\nsize = 240\nmove = { at = 0, dur = 2, to = [900, 600], ease = \"linear\" }\n\(keys)\n"
    }

    /// What the reader `what` of `name` gives at `t`, as a formula at the top of the movie reads it.
    func world(_ s: Scene, _ what: String, _ name: String, at t: Double) throws -> Point3 {
        let x = try XCTUnwrap(s.named[name], "no thing `\(name)`")
        guard case .point3(let px, let py, let pz) = try s.jointValue(Bingo.Read(what: what, name: name, copy: nil, offset: 0), x, parent: nil, at: t) else {
            throw LivenError("`\(what)('\(name)')` is no point in depth")
        }
        return Point3(px, py, pz)
    }

    func assertNear(_ a: SIMD3<Double>, _ b: Point3, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: 1e-6, "x", line: line)
        XCTAssertEqual(a.y, b.y, accuracy: 1e-6, "y", line: line)
        XCTAssertEqual(a.z, b.z, accuracy: 1e-6, "z", line: line)
    }

    let follow = "at = [640, 400, 1600]\nlook = [640, 360, 0]\n[camera.frame]\nlook = \"= joint('f/chest')\"\nat = \"= joint('f/chest') + [0, 150, 1200]\""

    func testACameraFollowsAWalker() throws {
        let s = try scene(movie(camera: follow, walker()))
        for t in [0.0, 0.5, 1.25, 2.0, 3.0] {
            let chest = try world(s, "joint", "f/chest", at: t)
            let v = try XCTUnwrap(s.cameraValues(at: t))
            assertNear(v.look, chest)
            assertNear(v.at, chest + Direction3(0, 150, 1200))
        }
        // It went with the walker, from the left of the frame to the right.
        let start = try XCTUnwrap(s.cameraValues(at: 0)).look.x, end = try XCTUnwrap(s.cameraValues(at: 2)).look.x
        XCTAssertGreaterThan(end - start, 500)
        // `focus` follows by the same read: the walker's distance from the camera, the length of its offset.
        let focused = try scene(movie(camera: follow + "\nfocus = \"= 1200 + joint('f/chest')[1] * 0\"\naperture = \"= 4\"", walker()))
        XCTAssertEqual(try XCTUnwrap(focused.focus(at: 1)).distance, 1200, accuracy: 1e-9)
    }

    func testACameraFollowsABillboard() throws {
        let sign = "[[shape]]\nkind = \"rect\"\nid = \"sign\"\nat = [200, 400]\nsize = [100, 60]\ncolor = \"red\"\ndepth = 100\nstand = \"billboard\"\nmove = { at = 0, dur = 2, to = [1000, 300], ease = \"linear\" }\n"
        let camera = "at = [640, 400, 1600]\nlook = [640, 360, 0]\n[camera.frame]\nlook = \"= world('sign')\""
        let s = try scene(movie(camera: camera, sign))
        for t in [0.0, 1.0, 2.0] {
            assertNear(try XCTUnwrap(s.cameraValues(at: t)).look, try world(s, "world", "sign", at: t))
        }
        XCTAssertNotEqual(try XCTUnwrap(s.cameraValues(at: 0)).look, try XCTUnwrap(s.cameraValues(at: 2)).look)
    }

    func testACameraThatFollowsAWalkerStopsWhenItStops() throws {
        let s = try scene(movie(camera: follow, walker()))
        XCTAssertNotNil(s.cameraStirs, "a following camera stirs where its walker does, not throughout")
        let keys = s.frameKeys, fps = s.env.fps
        func frame(_ t: Double) -> Int { Int((t * fps).rounded()) }
        // While the walker walks each frame is its own picture; once it stands the camera stands, and one picture
        // serves the rest of the movie.
        XCTAssertNotEqual(keys[frame(0.5)], keys[frame(1.0)])
        XCTAssertEqual(keys[frame(2.5)], keys[frame(3.5)])
        XCTAssertEqual(keys[frame(2.5)], keys[frame(3.9)])
    }

    func testAFlatReaderIsRefusedToACameraNamingTheOneToUse() {
        for what in ["at", "size", "tilt"] {
            let said = refusal(movie(camera: "[camera.frame]\nlook = \"= \(what)('dot')\"", "[[shape]]\nkind = \"disc\"\nid = \"dot\"\nat = [100, 100]\nsize = 20\n"))
            XCTAssertTrue(said.contains("`camera.frame.look`") && said.contains("with `world('dot')`"), said)
        }
        let seen = refusal(movie(camera: "[camera.frame]\nlook = \"= joint_seen('f/chest')\"", walker()))
        XCTAssertTrue(seen.contains("a camera cannot read of itself"), seen)
    }

    /// Each way a thing's place needs the camera, refused when a camera reads it, with the chain named.
    func testALoopThroughTheCameraIsRefusedWithItsChain() {
        // A billboard walker's skeleton is set down by the camera.
        let billboard = refusal(movie(camera: follow, walker("stand = \"billboard\"")))
        XCTAssertTrue(billboard.contains("`camera.frame.") && billboard.contains("the camera reads a joint of `f`, which turns with the camera"), billboard)
        // A thing inside a billboard is carried by the camera's turn of it.
        let inside = refusal(movie(camera: "[camera.frame]\nlook = \"= world('lamp')\"",
                                   "[group.post]\nat = [500, 500]\ndepth = 100\nstand = \"billboard\"\n[[shape]]\nkind = \"disc\"\nid = \"lamp\"\nin = \"post\"\nat = [0, -40]\nsize = 20\n"))
        XCTAssertTrue(inside.contains("the camera reads where `lamp` stands, which the camera's turn of what holds it carries"), inside)
        // A thing that reads a joint as the camera sees it.
        let seen = refusal(movie(camera: "[camera.frame]\nlook = \"= world('dot')\"",
                                 walker() + "[[shape]]\nkind = \"disc\"\nid = \"dot\"\nsize = 20\nat = [0, 0]\nframe.at = \"= joint_seen('f/chest')\"\n"))
        XCTAssertTrue(seen.contains("the camera reads `dot`, which reads `f/chest` as the camera sees it: a camera cannot follow a thing whose place needs the camera"), seen)
        // A thing that reads the outline of a cast shade carried across planes, through another thing.
        let room = "[group.room]\nat = [0, 0]\ndepth = 200\n"
            + "[[shape]]\nkind = \"rect\"\nid = \"wall\"\nin = \"room\"\nradius = 0\nshadow = false\nat = [640, 360]\nsize = [1280, 720]\ncolor = \"cream\"\n"
            + "[[shape]]\nkind = \"rect\"\nid = \"card\"\nradius = 0\nshadow = false\nat = [640, 360]\nsize = [60, 60]\ncolor = \"red\"\ndepth = 100\n"
            + "[[shape]]\nkind = \"path\"\nid = \"shade\"\nin = \"room\"\ncast = \"card\"\nonto = \"wall\"\nreach = 8\nshadow = false\n"
            + "[[shape]]\nkind = \"disc\"\nid = \"dot\"\nsize = 10\nat = [0, 0]\nframe.at = \"= along('shade', 0)\"\n"
            + "[[shape]]\nkind = \"disc\"\nid = \"mark\"\nsize = 10\nat = [0, 0]\nframe.at = \"= at('dot')\"\n"
        let cast = refusal(movie(camera: "[camera.frame]\nlook = \"= world('mark')\"", room))
        XCTAssertTrue(cast.contains("the camera reads `mark`, which reads `dot`, which reads `shade`, which is a cast shade from `card` on another plane"), cast)
        // A camera that reads a card walker reads no camera, and is no loop.
        XCTAssertNoThrow(try scene(movie(camera: follow, walker())))
    }
}
