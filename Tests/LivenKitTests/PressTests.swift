import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// A mesh's `press`: where it rests on its use's floor it gives that far, flat on the floor and spread at its foot,
/// worked on each vertex as it is painted and by `SurfacePress.pressed` alike; its art, the meshes grown from it, its
/// cast shadow and its patch pressed with it; and nothing changed in a picture that writes none.
final class PressTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-press-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func load(_ text: String, member: String) throws -> Scene {
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/thing.toml"))
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        return try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
    }

    func refusal(_ text: String, member: String) -> String {
        do {
            try Data(member.utf8).write(to: scratch.appendingPathComponent("props/thing.toml"))
            let at = scratch.appendingPathComponent("r-\(UUID().uuidString).liven")
            try Data(text.utf8).write(to: at)
            _ = try loadDrawing(scene: at)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// A use of the member at the middle of a frame 400 square, with `floor` standing on a floor in the picture
    /// plane that covers the frame, so a height over the floor is a z.
    func movie(floor: Bool = true, camera: String = "") -> String {
        """
        size = [400, 400]
        end = 1

        \(camera)

        [style]
        name = "neomod"

        [light]
        sky = "#b9dfea"
        from = [1, 0, 1]

        [[shape]]
        kind = "rect"
        id = "ground"
        radius = 0
        at = [200, 200]
        size = [400, 400]
        color = "#e0b07a"

        [[shape]]
        cast-member = "thing"
        id = "f"
        at = [200, 200]
        \(floor ? "floor = \"ground\"" : "")
        """
    }

    /// A wheel, a tire 52 across lofted along x, its axle `z` before the floor, where 26 rests it there, with `keys`
    /// written on its mesh and `axle` on its part.
    func wheel(z: Double = 26, _ keys: String = "", axle: String = "") -> String {
        """
        about = "A wheel in depth."

        [group.axle]
        joint = [0, 0, \(z)]
        \(axle)

        [[shape]]
        in = "axle"
        id = "tire"
        kind = "mesh"
        axis = [[-11, 0, 0], [11, 0, 0]]
        rings = [
          { at = 0, size = [0, 0] },
          { at = 0.02, size = [30, 30] },
          { at = 0.12, size = [48, 48] },
          { at = 0.2, size = [52, 52] },
          { at = 0.8, size = [52, 52] },
          { at = 0.88, size = [48, 48] },
          { at = 0.98, size = [30, 30] },
          { at = 1, size = [0, 0] },
        ]
        around = 72
        steps = 12
        color = "black"
        \(keys)
        """
    }

    /// A wheel with a dot of art on its tread and a stud grown from it, both at its foot, a quarter turn round from
    /// its front, which is toward the viewer and so, the floor being the picture plane, straight up from the floor.
    func dressed(_ keys: String, stud: String = "") -> String {
        wheel(keys) + """

        [[shape]]
        in = "axle"
        id = "dot"
        kind = "disc"
        over = "tire"
        address = [0.5, 180]
        at = [0, 0]
        size = [6, 6]
        color = "cream"

        [[shape]]
        in = "axle"
        id = "stud"
        kind = "mesh"
        over = "tire"
        address = [0.5, 150]
        axis = [[0, 0, 0], [0, 0, 6]]
        rings = [{ at = 0, size = [6, 6] }, { at = 1, size = [0, 0] }]
        color = "red"
        \(stud)
        """
    }

    func index(_ s: Scene, _ id: String, line: UInt = #line) throws -> Int {
        guard case .shape(let n)? = s.named["f/\(id)"] else { throw XCTSkip("no shape f/\(id) among \(s.named.keys.sorted())") }
        return n
    }

    /// Shape `id` as it is drawn at `t`.
    func drawn(_ s: Scene, _ id: String = "tire", at t: Double = 0, line: UInt = #line) throws -> Scene.FormDrawn {
        let n = try index(s, id, line: line)
        let pose = try XCTUnwrap(s.framePose(s.actors[n], t), line: line).0
        return try XCTUnwrap(s.formDrawn(n, pose, at: t, lens: s.formLens(at: t)), line: line)
    }

    /// Where each vertex of a drawn surface stands in the world, pressed as the painter presses it: x, y and its
    /// height over the floor, which is the picture plane.
    func stood(_ d: Scene.FormDrawn, line: UInt = #line) throws -> [SIMD3<Double>] {
        let surface = try XCTUnwrap(d.surface, line: line), solid = try XCTUnwrap(d.solid, line: line)
        XCTAssertNil(surface.bones, line: line)
        return zip(surface.mesh.positions, surface.mesh.normals).map { v, n in
            var q = SIMD3(Double(v.x), Double(v.y), Double(v.z))
            if let press = surface.press { q = press.pressed(q, normal: SIMD3(Double(n.x), Double(n.y), Double(n.z))) }
            return solid.moved(Point3(q)).vector
        }
    }

    func bytes(_ s: Scene, at t: Double = 0) throws -> Data {
        try XCTUnwrap(try s.image(at: t, scale: 1, ground: true).dataProvider?.data as Data?)
    }

    // MARK: - The rule

    func testThePressIsWorkedByNumbers() {
        // A floor at z = 0 read in a space twice the world's size: heights are twice a point's z.
        let press = SurfacePress(floor: SIMD4(0, 0, 2, 0), give: 3, band: 12, share: 0.5)
        // Clear of the band, it is lowered by what the surface gives and no more.
        let high = press.pressed(SIMD3(5, 7, 20), normal: SIMD3(1, 0, 0))
        XCTAssertEqual(high.x, 5, accuracy: 1e-12)
        XCTAssertEqual(high.y, 7, accuracy: 1e-12)
        XCTAssertEqual(press.height(high), 37, accuracy: 1e-12)
        // One that would be below the floor is laid on it, and spreads by its share along its level normal.
        let low = press.pressed(SIMD3(5, 7, 1), normal: SIMD3(1, 0, 0))
        XCTAssertEqual(press.height(low), 0, accuracy: 1e-12)
        XCTAssertEqual(low.x, 5 + 0.5 * 3 / 2, accuracy: 1e-12)
        // A normal square to the floor has no level part: it is laid there and moves nowhere else.
        let under = press.pressed(SIMD3(5, 7, 1), normal: SIMD3(0, 0, -1))
        XCTAssertEqual(under.x, 5, accuracy: 1e-12)
        XCTAssertEqual(under.y, 7, accuracy: 1e-12)
        XCTAssertEqual(press.height(under), 0, accuracy: 1e-12)
        // Half way up the band it spreads by half as much, and at its top by nothing.
        let half = press.pressed(SIMD3(5, 7, 4.5), normal: SIMD3(0, 1, 0))
        XCTAssertEqual(press.height(half), 6, accuracy: 1e-12)
        XCTAssertEqual(half.y, 7 + 0.5 * 0.5 * 3 / 2, accuracy: 1e-12)
        let top = press.pressed(SIMD3(5, 7, 7.5), normal: SIMD3(0, 1, 0))
        XCTAssertEqual(top.y, 7, accuracy: 1e-12)
        // No give, no change.
        let none = SurfacePress(floor: SIMD4(0, 0, 2, 0), give: 0, band: 0, share: 0.5)
        XCTAssertEqual(none.pressed(SIMD3(5, 7, 1), normal: SIMD3(1, 0, 0)), SIMD3(5, 7, 1))
    }

    func testAPressedVertexLiesOnTheFloor() throws {
        let rigid = try stood(try drawn(try load(movie(), member: wheel())))
        let d = try drawn(try load(movie(), member: wheel("press = 3")))
        let press = try XCTUnwrap(d.surface?.press)
        let points = try stood(d)
        // The tire rests on the floor, a hair into it where the loft swells past its rings, so it gives all of its
        // press: none of it is below the floor, its axle rides that much lower, and it is flat where it had a line.
        let low = rigid.map(\.z).min()!
        XCTAssertEqual(low, 0, accuracy: 0.5)
        XCTAssertEqual(press.give, 3 - max(low, 0), accuracy: 1e-9)
        XCTAssertEqual(points.map(\.z).min()!, 0, accuracy: 1e-9)
        XCTAssertEqual(points.map(\.z).max()!, rigid.map(\.z).max()! - press.give, accuracy: 1e-6)
        let flat = points.filter { $0.z < 1e-6 }
        XCTAssertGreaterThan(flat.count, 3 * rigid.filter { $0.z < 1e-6 }.count)
        // A tire 26 in radius sunk 3 is flat for about 24 px, and spread a little past that at its foot.
        let length = flat.map(\.y).max()! - flat.map(\.y).min()!
        XCTAssertGreaterThan(length, 20)
        XCTAssertLessThan(length, 30)
        XCTAssertEqual(flat.map(\.y).max()! + flat.map(\.y).min()!, 400, accuracy: 0.01)
        // It spreads across its width at the floor, by no more than its share of the press each side.
        let wide = points.filter { $0.z < 1 }.map(\.x).max()!, was = rigid.filter { $0.z < 4 }.map(\.x).max()!
        XCTAssertGreaterThan(wide, was + 0.2)
        XCTAssertLessThanOrEqual(points.map(\.x).max()!, rigid.map(\.x).max()! + ContactShadow.pressShare * 3 + 1e-6)
    }

    func testATurningWheelsFlatSpotStaysDown() throws {
        let straight = try stood(try drawn(try load(movie(), member: wheel("press = 3"))))
        // Turned about its axle, other vertices are at its foot, and the flat spot is where it was: under the axle.
        let turned = try stood(try drawn(try load(movie(), member: wheel("press = 3", axle: "turn = [37.5, 0, 0]"))))
        func spot(_ points: [SIMD3<Double>]) -> (from: Double, to: Double) {
            let flat = points.filter { $0.z < 1e-6 }.map(\.y)
            return (flat.min()!, flat.max()!)
        }
        XCTAssertEqual(turned.map(\.z).min()!, 0, accuracy: 1e-9)
        XCTAssertEqual(spot(turned).from, spot(straight).from, accuracy: 2.5)
        XCTAssertEqual(spot(turned).to, spot(straight).to, accuracy: 2.5)
        XCTAssertEqual(spot(turned).from + spot(turned).to, 400, accuracy: 2.5)
        // And it is another part of the tire that is flat: the vertex lowest in the straight wheel is not in this one.
        let s = try load(movie(), member: wheel("press = 3", axle: "turn = [37.5, 0, 0]"))
        let d = try drawn(s), surface = try XCTUnwrap(d.surface), press = try XCTUnwrap(surface.press)
        let lowest = try XCTUnwrap(surface.mesh.positions.min { $0.z < $1.z })
        XCTAssertGreaterThan(press.height(SIMD3(Double(lowest.x), Double(lowest.y), Double(lowest.z))) - press.give, 1)
    }

    func testAMeshLiftedClearByMoreThanItsPressIsUntouched() throws {
        // Lifted 5 clear of the floor with a press of 3, it is not pressed at all.
        let lifted = try load(movie(), member: wheel(z: 31, "press = 3"))
        XCTAssertNil(try drawn(lifted).surface?.press)
        XCTAssertEqual(try bytes(lifted), try bytes(try load(movie(), member: wheel(z: 31))))
        // Lifted 2, it gives what is left of its press, about 1: it comes down little by little.
        let near = try XCTUnwrap(try drawn(try load(movie(), member: wheel(z: 28, "press = 3"))).surface?.press)
        XCTAssertEqual(near.give, 1, accuracy: 0.5)
        XCTAssertEqual(near.band, ContactShadow.pressBand * near.give, accuracy: 1e-12)
    }

    // MARK: - Nothing changed where none is written

    func testNoPressPaintsTheBytesItDid() throws {
        let plain = try bytes(try load(movie(), member: wheel()))
        XCTAssertEqual(try bytes(try load(movie(), member: wheel("press = 0"))), plain)
        // A use with no floor has nothing to be pressed on.
        let floorless = try load(movie(floor: false), member: wheel("press = 3"))
        XCTAssertNil(try drawn(floorless).surface?.press)
        XCTAssertEqual(try bytes(floorless), try bytes(try load(movie(floor: false), member: wheel())))
        // And a press on its floor is seen: under a camera low at its side, the tire is another shape.
        let side = "[camera]\nat = [200, -200, 40]\nlook = [200, 200, 20]"
        XCTAssertNotEqual(try bytes(try load(movie(camera: side), member: wheel("press = 6"))), try bytes(try load(movie(camera: side), member: wheel())))
    }

    // MARK: - What is pressed with it

    func testItsShadowAndItsPatchAreOfTheMeshAsPressed() throws {
        let s = try load(movie(), member: wheel("press = 3"))
        let o = try XCTUnwrap(s.contactOwners.first)
        let press = try XCTUnwrap(try drawn(s).surface?.press)
        let shadows = try XCTUnwrap(s.meshShadows(o, at: 0)), patches = try XCTUnwrap(s.meshPatches(o, at: 0))
        XCTAssertEqual(shadows.shadows.map(\.press), [press])
        XCTAssertEqual(patches.patches.map(\.press), [press])
        // The patch is cut at the lowest share of the tire as it stands pressed: from the floor up to where its top
        // has come down to, read off the vertices as the painter moves them.
        let rigid = try load(movie(), member: wheel())
        let was = try XCTUnwrap(rigid.meshPatches(try XCTUnwrap(rigid.contactOwners.first), at: 0)).patches[0].cut
        let heights = try stood(try drawn(rigid)).map(\.z), low = heights.min()!, high = heights.max()!
        let cutWas = low + ContactShadow.patchShare * (high - low), cutNow = ContactShadow.patchShare * (high - press.give)
        XCTAssertEqual(patches.patches[0].cut.w, was.w + cutWas - cutNow, accuracy: 1e-6)
        XCTAssertEqual(SIMD3(patches.patches[0].cut.x, patches.patches[0].cut.y, patches.patches[0].cut.z), SIMD3(was.x, was.y, was.z))
        // And the painted item carries it.
        let plan = try s.plan(at: 0, scale: 1, ground: true)
        let pressed = plan.items.flatMap(\.ops).compactMap { op -> SurfacePress? in if case .surface(_, let paint) = op { paint.press } else { nil } }
        XCTAssertEqual(pressed, [press, press, press], "the tire's shadow, its patch and the tire")
    }

    func testItsArtAndItsLocksArePressedWithIt() throws {
        let s = try load(movie(), member: dressed("press = 3"))
        let tire = try drawn(s), press = try XCTUnwrap(tire.surface?.press)
        // Art stands in its mesh's space: the floor's row and the give are its mesh's own.
        let dot = try drawn(s, "dot")
        XCTAssertEqual(dot.surface?.press, press)
        // And the tire drawn again to mark where its art may be painted is pressed as it was painted: the mark
        // changes no pixel of the art.
        let moved = try ArtHostTests.markMoves(try s.plan(at: 0, scale: 1, ground: true))
        XCTAssertGreaterThan(moved.art, 0)
        XCTAssertEqual(moved.pixels, 0, "pixels the mark changes on a pressed mesh")
        // A mesh grown from it stands in its own, and gives what its host does against the same floor.
        let stud = try drawn(s, "stud"), studPress = try XCTUnwrap(stud.surface?.press)
        XCTAssertEqual(studPress.give, press.give, accuracy: 1e-12)
        XCTAssertEqual(studPress.band, press.band, accuracy: 1e-12)
        // So neither is left below the floor, or floating where the tire was: the dot lies on the floor at the
        // tire's foot, and the stud's root comes down with the tread it grows from.
        let rigid = try load(movie(), member: dressed(""))
        XCTAssertNil(try drawn(rigid, "dot").surface?.press)
        let dots = try stood(dot), were = try stood(try drawn(rigid, "dot"))
        XCTAssertLessThan(were.map(\.z).max()!, 1)
        XCTAssertGreaterThanOrEqual(dots.map(\.z).min()!, -1e-9)
        XCTAssertLessThan(dots.map(\.z).max()!, 1e-6)
        let studs = try stood(stud), studsWere = try stood(try drawn(rigid, "stud"))
        XCTAssertGreaterThanOrEqual(studs.map(\.z).min()!, -1e-9)
        XCTAssertLessThan(studs.map(\.z).max()!, studsWere.map(\.z).max()! - 2)
    }

    // MARK: - Reading it

    func testPressIsRefusedBelowNothingAndOnAMeshGrownFromAnother() throws {
        XCTAssertTrue(refusal(movie(), member: wheel("press = -1")).contains("how far the mesh gives where it rests on its use's floor, px, 0 or more"))
        XCTAssertTrue(refusal(movie(), member: dressed("press = 3", stud: "press = 2")).contains("is pressed with it, by its host's `press`"))
        XCTAssertTrue(refusal(movie(), member: dressed("press = 3", stud: "frame = { press = \"= 2\" }")).contains("is pressed with it, by its host's `press`"))
        XCTAssertTrue(Scene.frameKeys(group: false, kind: "mesh").contains("press"))
        XCTAssertFalse(Scene.frameKeys(group: false, kind: "disc").contains("press"))
        XCTAssertEqual(Array(Scene.frameKeys.prefix(23)).last, "press", "appended after every key before it, so a memo keeps each key's values where it did")
    }

    func testAFramePressSetsItInEachFrame() throws {
        let s = try load(movie(), member: wheel("frame = { press = \"= 6 * t\" }"))
        XCTAssertNil(try drawn(s, at: 0).surface?.press)
        XCTAssertEqual(try XCTUnwrap(try drawn(s, at: 0.5).surface?.press).give, 3, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(try drawn(s, at: 1).surface?.press).give, 6, accuracy: 0.5)
        // A formula below nothing presses nothing.
        let under = try load(movie(), member: wheel("press = 3\nframe = { press = \"= pose - 5\" }"))
        XCTAssertNil(try drawn(under, at: 0.5).surface?.press)
        // Its art and what grows from it follow it frame by frame.
        let both = try load(movie(), member: dressed("frame = { press = \"= 6 * t\" }"))
        for id in ["dot", "stud"] {
            XCTAssertNil(try drawn(both, id, at: 0).surface?.press, id)
            XCTAssertEqual(try XCTUnwrap(try drawn(both, id, at: 1).surface?.press, id).give, 6, accuracy: 0.5, id)
        }
    }

    // MARK: - What it costs

    /// The warm picture of `s` at `t`, after one painted cold.
    func warm(_ s: Scene, at t: Double) throws -> PaintTiming.Picture {
        _ = try s.image(at: t, scale: 1, ground: true)
        let timing = PaintTiming()
        _ = try PaintTiming.during(timing) { try s.image(at: t, scale: 1, ground: true) }
        return try XCTUnwrap(timing.pictures.first)
    }

    func testAPressedRestingMeshIsKept() throws {
        // At rest, pressed or not, every item is painted from what the store keeps but the ground, and nothing is made.
        let rigid = try warm(try load(movie(), member: dressed("")), at: 0.5)
        let pressed = try warm(try load(movie(), member: dressed("press = 3")), at: 0.5)
        XCTAssertEqual(pressed.kept, rigid.kept)
        XCTAssertEqual(pressed.direct, rigid.direct)
        XCTAssertEqual(pressed.surfaces, rigid.surfaces)
        XCTAssertGreaterThanOrEqual(pressed.kept, 3, "the tire, its dot and its stud")
        XCTAssertEqual(pressed.surfacesMade, 0)
        XCTAssertEqual(pressed.cut, 0)
    }

    func testAFramePressCostsWhatAFrameColorDoes() throws {
        // Either moves a value in the mesh's row: nothing is lofted, lifted or cut again from frame to frame.
        func frames(_ keys: String) throws -> [PaintTiming.Picture] {
            let s = try load(movie(), member: dressed(keys))
            let painter = try MetalPainter.shared
            return try (0 ..< 6).map { f in
                let plan = try s.plan(at: Double(f) / 6, scale: 1, ground: true, store: s.paintStore)
                var timing = PaintTiming.Picture()
                _ = try painter.paint(plan, store: s.paintStore, timing: &timing)
                return timing
            }
        }
        let pressed = try frames("frame = { press = \"= 1 + 4 * t\" }")
        let colored = try frames("frame = { color = \"= mix('black', 'red', t)\" }")
        for (f, (p, c)) in zip(pressed, colored).enumerated().dropFirst() {
            XCTAssertEqual(p.surfacesMade, 0, "frame \(f) made a surface")
            XCTAssertEqual(p.surfacesMade, c.surfacesMade, "frame \(f)")
            XCTAssertEqual(p.cut, c.cut, "frame \(f)")
            XCTAssertEqual(p.surfaces, c.surfaces, "frame \(f)")
        }
    }
}
