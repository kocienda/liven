import XCTest
import LivenEngine
@testable import LivenKit

/// A thing's standing in the world, by numbers: its `depth`, its `plane`, the groups above it, and its depth in time.
final class WorldTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-world-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String) -> String {
        do { _ = try scene(text); return "" } catch { return "\(error)" }
    }

    /// A 1000 by 1000 movie under a bare camera, four seconds long, to which shapes and groups are added.
    let head = """
    size = [1000, 1000]
    end = 4
    [style]
    name = "neomod"
    [camera]

    """

    /// A rect 400 by 600 at `[200, 500]`, with the keys given.
    func wall(_ keys: String, at: String = "[200, 500]") -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"wall\"\nat = \(at)\nsize = [400, 600]\ncolor = \"red\"\n\(keys)\n"
    }

    /// Where shape `n`'s standing takes a point of the frame, in the world.
    func stood(_ s: Scene, _ x: Double, _ y: Double, shape n: Int = 0, at t: Double = 0, file: StaticString = #filePath, line: UInt = #line) throws -> Point3 {
        let standing = try XCTUnwrap(s.standing(of: .shape(n), at: t, camera: nil), file: file, line: line)
        return standing.world.moved(Transform3.frame(height: s.env.height).moved(Point3(x, y, 0)))
    }

    func assertAt(_ p: Point3, _ x: Double, _ y: Double, _ z: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(p.x, x, accuracy: 1e-9, file: file, line: line)
        XCTAssertEqual(p.y, y, accuracy: 1e-9, file: file, line: line)
        XCTAssertEqual(p.z, z, accuracy: 1e-9, file: file, line: line)
    }

    func testACardsStandingByNumbers() throws {
        // A left wall: it faces right, set 200 back, and runs back from the picture plane.
        let right = try scene(head + wall("plane = \"right\"\ndepth = 200"))
        assertAt(try stood(right, 200, 500), 200, 500, -200)
        assertAt(try stood(right, 400, 500), 200, 500, -400)
        assertAt(try stood(right, 0, 500), 200, 500, 0)
        assertAt(try stood(right, 400, 200), 200, 800, -400)
        XCTAssertEqual(right.standings.shapePlane, [0])
        // A right wall faces left: its left edge is the far one.
        let left = try scene(head + wall("plane = \"left\"\ndepth = 200"))
        assertAt(try stood(left, 0, 500), 200, 500, -400)
        assertAt(try stood(left, 400, 500), 200, 500, 0)
        // A floor is written as seen from above, its far edge at the top; a ceiling, its far edge at the bottom.
        let up = try scene(head + wall("plane = \"up\"\ndepth = 200"))
        assertAt(try stood(up, 200, 200), 200, 500, -500)
        assertAt(try stood(up, 200, 800), 200, 500, 100)
        assertAt(try stood(up, 400, 500), 400, 500, -200)
        let down = try scene(head + wall("plane = \"down\"\ndepth = 200"))
        assertAt(try stood(down, 200, 200), 200, 500, 100)
        assertAt(try stood(down, 200, 800), 200, 500, -500)
        // A card that faces front is set back and not turned, and one that faces away is turned about the upright.
        let front = try scene(head + wall("plane = \"front\"\ndepth = 200"))
        assertAt(try stood(front, 400, 200), 400, 800, -200)
        let away = try scene(head + wall("plane = [0, 0, -1]"))
        assertAt(try stood(away, 400, 200), 0, 800, 0)
        // Three numbers are a way in the world, of any length.
        let canted = try scene(head + wall("plane = [3, 0, 3]"))
        let r = 200 / 2.0.squareRoot()
        assertAt(try stood(canted, 400, 500), 200 + r, 500, -r)
        // A thing that says none of the three is on the picture plane and has no standing.
        let flat = try scene(head + wall(""))
        XCTAssertNil(flat.standing(of: .shape(0), at: 0, camera: nil))
        XCTAssertEqual(flat.standings.shapePlane, [Scene.picturePlane])
    }

    func testDepthScalesWithTheGroupsAbove() throws {
        let s = try scene(head + "[group.room]\nat = [500, 500]\nscale = 2\n" + wall("in = \"room\"\ndepth = 100", at: "[0, 0]"))
        assertAt(try stood(s, 500, 500), 500, 500, -200)
        // A group's own depth is in the frame's units, and what is in it stands on the group's plane.
        let deep = try scene(head + "[group.room]\nat = [500, 500]\nscale = 2\ndepth = 50\n" + wall("in = \"room\"", at: "[0, 0]"))
        assertAt(try stood(deep, 500, 500), 500, 500, -50)
        XCTAssertEqual(deep.standings.shapePlane, [-1])
        // And the two compose: the wall stands on its own plane, set back by the room's depth and its own.
        let both = try scene(head + "[group.room]\nat = [500, 500]\nscale = 2\ndepth = 50\n" + wall("in = \"room\"\ndepth = 100", at: "[0, 0]"))
        assertAt(try stood(both, 500, 500), 500, 500, -250)
        XCTAssertEqual(both.standings.shapePlane, [0])
    }

    func testAMirroredGroupTurnsItsWalls() throws {
        let s = try scene(head + "[group.room]\nat = [500, 500]\nscale = [-1, 1]\n" + wall("in = \"room\"\nplane = \"right\"", at: "[0, 0]"))
        let standing = try XCTUnwrap(s.standing(of: .shape(0), at: 0, camera: nil))
        let way = standing.world.applied(to: Direction3.near)
        XCTAssertEqual(way.x, -1, accuracy: 1e-9)
        XCTAssertEqual(way.z, 0, accuracy: 1e-9)
        // A room drawn at twice its size leaves a canted wall facing as it did.
        let big = try scene(head + "[group.room]\nat = [500, 500]\nscale = 2\n" + wall("in = \"room\"\nplane = [1, 0, 1]", at: "[0, 0]"))
        let canted = try XCTUnwrap(big.standing(of: .shape(0), at: 0, camera: nil)).world.applied(to: Direction3.near)
        XCTAssertEqual(canted.x, 0.5.squareRoot(), accuracy: 1e-9)
        XCTAssertEqual(canted.z, 0.5.squareRoot(), accuracy: 1e-9)
    }

    func testDepthMovesInTime() throws {
        func depth(_ s: Scene, _ t: Double) throws -> Double { try XCTUnwrap(s.pose(s.actors[0], t)).0.depth }
        // A move arrives at its depth and holds, eased as its place is; one that gives none leaves it.
        let moved = try scene(head + wall("depth = 100\nmove = [{ at = 1, dur = 1, ease = \"linear\", depth = 300 }, { at = 2.5, dur = 0.5, to = [300, 500] }]"))
        XCTAssertEqual(try depth(moved, 0.5), 100)
        XCTAssertEqual(try depth(moved, 1.5), 200, accuracy: 1e-9)
        XCTAssertEqual(try depth(moved, 2.2), 300)
        XCTAssertEqual(try depth(moved, 3.5), 300)
        assertAt(try stood(moved, 200, 500, at: 1.5), 200, 500, -200)
        // A state gives a depth, and a go takes the thing there.
        let stated = try scene(head + wall("") + "[state.far]\nwall = { depth = 400 }\n[[go]]\nto = \"far\"\nat = 1\ndur = 1\nease = \"linear\"\n")
        XCTAssertEqual(try depth(stated, 0.5), 0)
        XCTAssertEqual(try depth(stated, 1.5), 200, accuracy: 1e-9)
        XCTAssertEqual(try depth(stated, 3), 400)
        XCTAssertEqual(stated.standings.shapes, [true])
        // A formula sets it in each frame, from the depth its acts gave.
        let framed = try scene(head + wall("depth = 100\nframe = { depth = \"= pose + 50 * t\" }"))
        XCTAssertEqual(try depth(framed, 0), 100)
        XCTAssertEqual(try depth(framed, 2), 200, accuracy: 1e-9)
        assertAt(try stood(framed, 200, 500, at: 2), 200, 500, -200)
    }

    func testRefusals() throws {
        XCTAssertTrue(refusal(head + wall("plane = [0, 0, 0]")).contains("`shape[0].plane` is the way a plane faces"))
        XCTAssertTrue(refusal(head + wall("plane = \"sideways\"")).contains("`shape[0].plane` is the way a plane faces: one of front, up, down, left, right"))
        XCTAssertTrue(refusal(head + wall("stand = \"floating\"")).contains("`shape[0].stand` is \"floating\": a thing stands as one of \"card\", \"billboard\", \"held\""))
        XCTAssertTrue(refusal(head + wall("plane = \"up\"\nstand = \"billboard\"")).contains("`shape[0].plane` beside `stand = \"billboard\"`"))
        XCTAssertTrue(refusal(head + "[group.room]\nat = [0, 0]\nplane = \"up\"\nstand = \"held\"\n" + wall("in = \"room\"")).contains("`group.room.plane` beside `stand = \"held\"`"))
        XCTAssertTrue(refusal(head + wall("depth = \"deep\"")).contains("depth"))
    }

    func testCheckNotesWhatStandsInDepth() throws {
        // Depth under no camera is read and checked and draws nothing differently, which is noted once.
        let flat = try scene(head.replacingOccurrences(of: "[camera]\n", with: "") + wall("depth = 200") + wall("depth = 300").replacingOccurrences(of: "\"wall\"", with: "\"other\""))
        XCTAssertEqual(flat.planeNotes.count, 1)
        XCTAssertTrue(flat.planeNotes[0].contains("stands in depth, and the movie states no `[camera]`"), flat.planeNotes[0])
        XCTAssertTrue(flat.summary.joined(separator: "\n").contains("stands in depth"))
        // A clip that names a thing on another plane is read flat, and said.
        let window = "[[shape]]\nkind = \"rect\"\nid = \"window\"\nat = [200, 500]\nsize = [100, 100]\ncolor = \"red\"\n"
        let clipped = try scene(head + window + wall("depth = 200\nclip = \"window\""))
        XCTAssertEqual(clipped.planeNotes.count, 1)
        XCTAssertTrue(clipped.planeNotes[0].contains("`clip` names") && clipped.planeNotes[0].contains("another plane"), clipped.planeNotes[0])
        // On one plane there is nothing to say.
        let together = try scene(head + "[group.room]\nat = [0, 0]\ndepth = 200\n" + window.replacingOccurrences(of: "color", with: "in = \"room\"\ncolor") + wall("in = \"room\"\nclip = \"window\""))
        XCTAssertEqual(together.planeNotes, [])
    }

    func testABillboardFacesTheEyeAboutTheUpright() throws {
        let s = try scene(head + wall("stand = \"billboard\"\ndepth = 100"))
        // It stands at (200, 500, −100); each eye looks at it from its own side.
        let q = Point3(200, 500, -100)
        for eye in [Point3(-800, 500, 600), Point3(1200, 500, 900), Point3(200, 1400, 800), Point3(600, 300, 2000)] {
            let camera = Camera(eye: eye, target: q, up: .up, lens: .perspective(fieldOfView: 0.8), near: 1, far: 10_000)
            let standing = try XCTUnwrap(s.standing(of: .shape(0), at: 0, camera: camera))
            // Its place is the same whatever the eye: its `at`, set back by its depth.
            assertAt(standing.world.moved(Point3(200, 500, 0)), 200, 500, -100)
            let normal = standing.world.applied(to: Direction3.near)
            XCTAssertEqual(normal.y, 0, accuracy: 1e-9, "no tilt from the upright, for \(eye)")
            let heading = atan2(eye.x - q.x, eye.z - q.z)
            XCTAssertEqual(atan2(normal.x, normal.z), heading, accuracy: 1e-9, "the eye's heading, for \(eye)")
            XCTAssertEqual(standing.world.applied(to: Direction3.up).y, 1, accuracy: 1e-9)
        }
        // A billboard inside a billboard is refused; a card inside one is not.
        let refused = refusal(head + "[group.post]\nat = [500, 500]\nstand = \"billboard\"\n" + wall("in = \"post\"\nstand = \"held\"", at: "[0, 0]"))
        XCTAssertTrue(refused.contains("`stand = \"held\"` inside `post`, a billboard: it already faces the camera"), refused)
        XCTAssertNoThrow(try scene(head + "[group.post]\nat = [500, 500]\nstand = \"billboard\"\n" + wall("in = \"post\"\ndepth = 20\nplane = \"up\"", at: "[0, 0]")))
    }

    func testAHeldThingIsItsWrittenSize() throws {
        // A 100 px square held at three depths, seen through each kind of lens, is 100 px across in the picture.
        for kind in ["perspective", "orthographic"] {
            for depth in [0.0, 500, 2000] {
                let s = try scene(head.replacingOccurrences(of: "[camera]\n", with: "[camera]\nat = [300, 600, 1800]\nlook = [500, 500, -300]\nroll = 10\nkind = \"\(kind)\"\n")
                                  + "[[shape]]\nkind = \"rect\"\nid = \"tag\"\nat = [600, 300]\nsize = [100, 100]\ncolor = \"red\"\nstand = \"held\"\ndepth = \(depth)\n")
                let camera = try XCTUnwrap(s.camera(at: 0))
                let standing = try XCTUnwrap(s.standing(of: .shape(0), at: 0, camera: camera))
                let toWorld = Transform3.frame(height: 1000), clip = camera.clip(aspect: 1)
                func seen(_ x: Double, _ y: Double) throws -> (Double, Double) {
                    let p = try XCTUnwrap(clip.applied(to: standing.world.moved(toWorld.moved(Point3(x, y, 0)))))
                    return ((p.x + 1) / 2 * 1000, (1 - p.y) / 2 * 1000)
                }
                let left = try seen(550, 300), right = try seen(650, 300), top = try seen(600, 250), bottom = try seen(600, 350)
                XCTAssertEqual(hypot(right.0 - left.0, right.1 - left.1), 100, accuracy: 1e-6, "\(kind) at depth \(depth)")
                XCTAssertEqual(hypot(bottom.0 - top.0, bottom.1 - top.1), 100, accuracy: 1e-6, "\(kind) at depth \(depth)")
                // Square to the camera: what is across it in the picture stays across it.
                XCTAssertEqual((right.0 - left.0) * (bottom.0 - top.0) + (right.1 - left.1) * (bottom.1 - top.1), 0, accuracy: 1e-6)
            }
        }
    }

    /// A dot whose formulas read where `wall` stands in the world: its `at` that point's x and y, and its opacity
    /// `0.5 - z / 1000`, so a point set back reads as more than a half.
    let reader = "[[shape]]\nkind = \"rect\"\nid = \"dot\"\nat = [0, 0]\nsize = [4, 4]\ncolor = \"red\"\nframe.at = \"= [world('wall')[0], world('wall')[1]]\"\nframe.opacity = \"= 0.5 - world('wall')[2] / 1000\"\n"

    /// Where the dot's formulas say `wall` stands in the world at `t`, read back from the dot's pose.
    func worldRead(_ s: Scene, at t: Double = 0, file: StaticString = #filePath, line: UInt = #line) throws -> Point3 {
        guard case .shape(let n)? = s.named["dot"] else { throw LivenError("no dot") }
        let p = try XCTUnwrap(s.framePose(s.actors[n], t), file: file, line: line).0
        return Point3(p.x, p.y, (0.5 - p.alpha) * 1000)
    }

    func testWorldReadsWhereAThingOnThePicturePlaneStands() throws {
        // On the picture plane, its `at` in the frame laid on z = 0 with y up: 500 up from the foot of a 1000 frame.
        assertAt(try worldRead(try scene(head + wall("", at: "[200, 300]") + reader)), 200, 700, 0)
        // And the same with no camera at all.
        let flat = head.replacingOccurrences(of: "[camera]\n", with: "")
        assertAt(try worldRead(try scene(flat + wall("", at: "[200, 300]") + reader)), 200, 700, 0)
    }

    func testWorldReadsWhereACardsStandingPutsItsAt() throws {
        // A left wall set 200 back stands at its `at`, 200 back, whatever its turn.
        assertAt(try worldRead(try scene(head + wall("plane = \"right\"\ndepth = 200") + reader)), 200, 500, -200)
        // Inside a room set back 300 and moved, the room's standing carries it: its `at` is the room's space.
        let room = "[group.room]\nat = [100, 0]\ndepth = 300\n"
        assertAt(try worldRead(try scene(head + room + wall("in = \"room\"\nplane = \"right\"\ndepth = 200") + reader)), 300, 500, -500)
    }

    func testWorldReadsOneBillboardPointUnderTwoCameras() throws {
        // A billboard turns about its `at`, so the camera turns it and does not move it.
        for camera in ["at = [-800, 500, 600]\nlook = [200, 500, -100]", "at = [1200, 900, 900]\nlook = [500, 500, 0]"] {
            let s = try scene(head.replacingOccurrences(of: "[camera]\n", with: "[camera]\n\(camera)\n") + wall("stand = \"billboard\"\ndepth = 100") + reader)
            assertAt(try worldRead(s), 200, 500, -100)
        }
    }

    func testWorldRefusesWhatItCannotRead() throws {
        let nothing = refusal(head + wall("") + reader.replacingOccurrences(of: "world('wall')", with: "world('door')"))
        XCTAssertTrue(nothing.contains("world('door')"), nothing)
        // Two things that read where each other stands is a loop.
        let back = wall("frame.opacity = \"= 0.5 + world('dot')[2] / 1000\"")
        let loop = refusal(head + back + reader)
        XCTAssertTrue(loop.contains("dot") && loop.contains("wall"), loop)
        let unquoted = refusal(head + wall("") + reader.replacingOccurrences(of: "world('wall')", with: "world(wall)"))
        XCTAssertTrue(unquoted.contains("`world(name)` takes a thing's name in quotes"), unquoted)
    }

    func testTheWorldsBoxHoldsWhatStandsInIt() throws {
        let s = try scene(head + wall("plane = \"right\"\ndepth = 200"))
        XCTAssertLessThanOrEqual(s.worldBox.min.z, -400)
        XCTAssertEqual(try scene(head + wall("")).worldBox.min.z, 0)
    }
}
