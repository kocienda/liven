import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The contact patch of a use of a member in depth with `floor`: what of each mesh and form stands in its lowest
/// share, set straight down on the floor under it, only where it stands near the floor, in the floor's shade a tone
/// deeper so it shows inside the cast shadow, and painted after that shadow so the two never darken the floor twice.
final class ContactPatchTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-contact-patch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, member: String) throws -> Scene {
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/thing.toml"))
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        return try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
    }

    /// A use of the member at the middle of a frame 400 square, standing on a floor in the picture plane that covers
    /// the frame, so a height over the floor is a z and a patch lies about (200, 200). `extra` is written at the top.
    func movie(from: String = "[1, 0, 1]", extra: String = "") -> String {
        """
        size = [400, 400]
        end = 1
        \(extra)

        [style]
        name = "neomod"

        [light]
        sky = "#b9dfea"
        from = \(from)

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
        floor = "ground"
        """
    }

    /// A wheel, a tire 52 across lofted along x, its axle `z` before the floor: at 26 it rests on it.
    func wheel(z: Double) -> String {
        """
        about = "A wheel in depth."

        [group.axle]
        joint = [0, 0, \(z)]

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
        around = 24
        steps = 12
        color = "black"
        """
    }

    func ball(z: Double) -> String {
        """
        about = "A ball in depth."

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "ball"
        at = [0, 0, \(z)]
        radius = 30
        color = "#ff0000"
        """
    }

    /// A limb 20 across from 60 left of its use to `to`.
    func limb(to: String) -> String {
        """
        about = "A limb in depth."

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "limb"
        kind = "limb"
        from = [-60, 0, 10]
        to = \(to)
        width = 20
        color = "blue"
        """
    }

    /// A block 80 by 40 and 30 high over the floor, its middle `z` before it.
    func block(z: Double) -> String {
        """
        about = "A block in depth."

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "box"
        kind = "block"
        at = [0, 0, \(z)]
        size = [80, 40, 30]
        color = "blue"
        """
    }

    func owner(_ s: Scene, line: UInt = #line) throws -> Scene.Target { try XCTUnwrap(s.contactOwners.first, line: line) }

    /// The vertices of the scene's mesh patches that their cut leaves in, in the floor's frame coordinates with their
    /// height over the floor.
    func patchPoints(_ s: Scene, line: UInt = #line) throws -> [(x: Double, y: Double, z: Double)] {
        let m = try XCTUnwrap(s.meshPatches(try owner(s), at: 0), "no mesh patch", line: line)
        let toFrame = try XCTUnwrap(Transform3.frame(height: s.env.height).inverse)
        return m.patches.flatMap { patch in
            patch.mesh.positions.compactMap { v -> (x: Double, y: Double, z: Double)? in
                let q = SIMD3(Double(v.x), Double(v.y), Double(v.z))
                guard simd_dot(SIMD3(patch.cut.x, patch.cut.y, patch.cut.z), q) + patch.cut.w <= 0 else { return nil }
                let p = (toFrame * patch.world).moved(Point3(q))
                return (p.x, p.y, p.vector.z)
            }
        }
    }

    func box(_ s: Scene, line: UInt = #line) throws -> CGRect {
        try XCTUnwrap(s.patch(try owner(s), at: 0), "no patch", line: line).path.boundingBoxOfPath
    }

    func assertBox(_ box: CGRect, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, line: UInt = #line) {
        for (got, want) in [(box.minX, x0), (box.minY, y0), (box.maxX, x1), (box.maxY, y1)] {
            XCTAssertEqual(Double(got), want, accuracy: 0.5, "\(box)", line: line)
        }
    }

    // MARK: - Meshes

    func testAWheelOnTheFloorLaysAPatchUnderItsAxle() throws {
        // Its lowest 15 % is 7.8 high, which a tire 26 in radius reaches 18.6 either side of its axle: the ring's
        // vertices as far round as 45° are in, 18.4 out, and the loft swells a little past its rings. However low the
        // light, the patch is straight under the axle.
        let half = Scene.chord(26, ContactShadow.patchShare * 52)
        XCTAssertEqual(half, 18.57, accuracy: 0.01)
        for from in ["[1, 0, 1]", "[0, 0, 1]", "[-1, 1, 0.2]"] {
            let points = try patchPoints(try scene(movie(from: from), member: wheel(z: 26)))
            XCTAssertEqual(points.map(\.y).min()!, 200 - half, accuracy: 0.5, from)
            XCTAssertEqual(points.map(\.y).max()!, 200 + half, accuracy: 0.5, from)
            XCTAssertGreaterThanOrEqual(points.map(\.x).min()!, 189, from)
            XCTAssertLessThanOrEqual(points.map(\.x).max()!, 211, from)
            XCTAssertEqual(points.map(\.x).min()! + points.map(\.x).max()!, 400, accuracy: 0.01, from)
            // Set down flat, a little over the cast shadow.
            for p in points { XCTAssertEqual(p.z, ContactShadow.patchLift, accuracy: 0.01) }
        }
    }

    func testATurnedWheelLaysThePatchItDid() throws {
        // Its heights are its vertices' own, so a wheel turned a little about its axle is as low and as high as it was.
        let turned = wheel(z: 26).replacingOccurrences(of: "joint = [0, 0, 26.0]", with: "joint = [0, 0, 26.0]\nturn = [37.5, 0, 0]")
        XCTAssertTrue(turned.contains("turn"))
        let s = try scene(movie(), member: turned)
        let cut = try XCTUnwrap(s.meshPatches(try owner(s), at: 0)).patches[0].cut
        let straight = try scene(movie(), member: wheel(z: 26))
        let was = try XCTUnwrap(straight.meshPatches(try owner(straight), at: 0)).patches[0].cut
        // The cut stands 7.8 over the floor either way, 18.2 under the axle but for the loft's own swell past its
        // rings and the tire's 24 sides, and its plane's own length is 1.
        XCTAssertEqual(simd_length(SIMD3(cut.x, cut.y, cut.z)), 1, accuracy: 1e-9)
        XCTAssertEqual(cut.w, 18.2, accuracy: 0.4)
        XCTAssertEqual(was.w, 18.2, accuracy: 0.4)
        XCTAssertEqual(cut.w, was.w, accuracy: 0.2)
    }

    func testALiftedWheelLaysNone() throws {
        // Within the reach of the floor it lays one; clear of it, none.
        let near = try scene(movie(), member: wheel(z: 26 + ContactShadow.patchReach - 1))
        XCTAssertNotNil(near.meshPatches(try owner(near), at: 0))
        let lifted = try scene(movie(), member: wheel(z: 26 + ContactShadow.patchReach + 1))
        XCTAssertNil(lifted.meshPatches(try owner(lifted), at: 0))
        // Its cast shadow is cast all the same.
        XCTAssertNotNil(lifted.meshShadows(try owner(lifted), at: 0))
    }

    // MARK: - Forms

    func testABallLaysTheDiscItsCapIsCutAt() throws {
        let r = Scene.chord(30, ContactShadow.patchShare * 60)
        assertBox(try box(try scene(movie(), member: ball(z: 30))), 200 - r, 200 - r, 200 + r, 200 + r)
        let lifted = try scene(movie(), member: ball(z: 30 + ContactShadow.patchReach + 1))
        XCTAssertNil(lifted.patch(try owner(lifted), at: 0))
        XCTAssertNotNil(lifted.contact(try owner(lifted), at: 0))
    }

    func testALimbLaysTheStretchOfItNearTheFloor() throws {
        // Lying flat, 20 across, its lowest 15 % is 3 high: a strip the chord there wide, as long as the limb with
        // its round ends.
        let half = Scene.chord(10, ContactShadow.patchShare * 20)
        assertBox(try box(try scene(movie(), member: limb(to: "[60, 0, 10]"))), 140 - half, 200 - half, 260 + half, 200 + half)
        // One end raised 60, it is 80 high and its lowest 12 are in: the fifth of its length whose underside is that
        // low, from its low end, pointed where it leaves the cut.
        let raised = try box(try scene(movie(), member: limb(to: "[60, 0, 70]")))
        XCTAssertEqual(raised.minX, 140 - 10, accuracy: 0.5)
        XCTAssertEqual(raised.maxX, 140 + 120 * 0.2, accuracy: 0.5)
        XCTAssertEqual(raised.midY, 200, accuracy: 0.5)
        XCTAssertEqual(raised.height, 20, accuracy: 0.5)
    }

    func testABlockLaysItsFootprint() throws {
        // Resting flat, its lowest share is its whole plan.
        assertBox(try box(try scene(movie(), member: block(z: 15))), 160, 180, 240, 220)
        let lifted = try scene(movie(), member: block(z: 15 + ContactShadow.patchReach + 1))
        XCTAssertNil(lifted.patch(try owner(lifted), at: 0))
    }

    func testAFlatThingLaysNone() throws {
        let s = try scene(movie(), member: "about = \"A disc.\"\n\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [120, 120]\ncolor = \"blue\"\n")
        XCTAssertNotNil(s.contact(try owner(s), at: 0), "its ellipse")
        XCTAssertNil(s.patch(try owner(s), at: 0))
        XCTAssertNil(s.meshPatches(try owner(s), at: 0))
    }

    // MARK: - Tone and order

    func testThePatchIsATonesDeeperThanTheShadow() throws {
        let s = try scene(movie(), member: ball(z: 30))
        let o = try owner(s)
        let group = try XCTUnwrap(s.groups.first { $0.floor != nil })
        let ink = try XCTUnwrap(group.contactInk), deep = try XCTUnwrap(group.patchInk)
        XCTAssertEqual(deep, try Shade.of(ink, depth: ContactShadow.patchDepth, style: s.env.style))
        func lightness(_ hex: String) throws -> Double { Shade.oklab(try XCTUnwrap(Shade.parse(hex)).0).x }
        XCTAssertLessThan(try lightness(deep), try lightness(ink) - 0.03)
        XCTAssertLessThan(try lightness(ink), try lightness("#e0b07a"))
        // The patch is planned after the shadow, so it is what is painted where they overlap.
        let plan = try s.plan(at: 0, scale: 1, ground: true)
        let fills = plan.items.compactMap { item -> CGColor? in
            guard case .contact = item.source, case .fill(_, _, let paint, _)? = item.ops.first, case .color(let c) = paint else { return nil }
            return c
        }
        XCTAssertEqual(fills.count, 2)
        XCTAssertEqual(fills.first, try XCTUnwrap(s.contact(o, at: 0)).color)
        XCTAssertEqual(fills.last, try XCTUnwrap(s.patch(o, at: 0)).color)
    }

    /// Seen by a camera from low before the floor, under a light that throws the shadow toward it: a place of the
    /// floor on the picture.
    func seen(_ s: Scene, _ x: Double, _ y: Double) throws -> (Int, Int) {
        let p = try XCTUnwrap(s.formLens(at: 0).seen(Point3(x, y, 0))).point
        return (Int(p.x.rounded()), Int(p.y.rounded()))
    }

    func assertPatchInsideShadow(member: String, line: UInt = #line) throws {
        let camera = "\n[camera]\nat = [200, -200, 300]\nlook = [200, 200, 0]\n"
        let s = try scene(movie(from: "[0, 1, 1]") + camera, member: member)
        let group = try XCTUnwrap(s.groups.first { $0.floor != nil }, line: line)
        let ink = try XCTUnwrap(group.contactInk, line: line), deep = try XCTUnwrap(group.patchInk, line: line)
        let image = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        func near(_ at: (Int, Int), _ hex: String) -> Bool {
            let i = (at.1 * image.width + at.0) * 4
            guard let (rgb, _) = Shade.parse(hex) else { return false }
            return zip(image.bytes[i..<i + 3], [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }).allSatisfy { abs(Int($0) - $1) <= 3 }
        }
        // In the world, with y up: under the thing's near edge, the patch inside its shadow; farther toward the
        // camera, the shadow alone; farther still, the floor.
        XCTAssertTrue(near(try seen(s, 200, 188), deep), "the patch is not its own tone inside the shadow", line: line)
        XCTAssertTrue(near(try seen(s, 200, 165), ink), "the shadow past the patch is not the shadow's tone", line: line)
        XCTAssertTrue(near(try seen(s, 200, 60), "#e0b07a"), "the floor past both is not the floor", line: line)
    }

    func testAMeshsPatchShowsInsideItsShadowAndDarkensTheFloorOnce() throws {
        try assertPatchInsideShadow(member: wheel(z: 26))
    }

    func testAFormsPatchShowsInsideItsShadowAndDarkensTheFloorOnce() throws {
        try assertPatchInsideShadow(member: ball(z: 30))
    }

    /// A member of a form and a mesh: the form's patch shows inside the mesh's cast shadow too, which is set down a
    /// little over the floor.
    func testAFormsPatchShowsInsideAMeshsShadow() throws {
        // A ball resting on the floor, and a wheel held 60 over it and 60 behind, whose shadow under this light falls
        // round the ball's foot.
        let member = ball(z: 30) + "\n" + wheel(z: 60).replacingOccurrences(of: "about = \"A wheel in depth.\"\n", with: "")
            .replacingOccurrences(of: "joint = [0, 0, 60.0]", with: "joint = [0, 60, 60]")
        XCTAssertTrue(member.contains("joint = [0, 60, 60]"))
        let camera = "\n[camera]\nat = [200, -200, 300]\nlook = [200, 200, 0]\n"
        let s = try scene(movie(from: "[0, 1, 1]") + camera, member: member)
        let o = try owner(s)
        XCTAssertNotNil(s.meshShadows(o, at: 0))
        XCTAssertNil(s.meshPatches(o, at: 0), "the wheel stands clear of the floor")
        let group = try XCTUnwrap(s.groups.first { $0.floor != nil })
        let deep = try XCTUnwrap(group.patchInk)
        let image = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        let at = try seen(s, 200, 188), i = (at.1 * image.width + at.0) * 4
        let rgb = try XCTUnwrap(Shade.parse(deep)).0
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        XCTAssertTrue(zip(image.bytes[i..<i + 3], want).allSatisfy { abs(Int($0) - $1) <= 3 }, "\(Array(image.bytes[i..<i + 3])) against \(want)")
    }

    // MARK: - Kept

    func testARestingThingsPatchIsKept() throws {
        let s = try scene(movie(), member: ball(z: 30))
        let o = try owner(s)
        XCTAssertNotNil(s.contactSettle(o))
        let a = try XCTUnwrap(s.patch(o, at: 0.5)), b = try XCTUnwrap(s.patch(o, at: 0.9))
        XCTAssertTrue(a.path === b.path, "a resting thing's patch is worked out once")
    }
}
