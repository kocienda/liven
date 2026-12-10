import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// What rides a mesh that bends (`Fixtures/bend/dressed.liven`): an eye laid on it as flat art, a horn grown from it
/// and a tip grown from the horn, the box it is drawn in, and its shadow on the floor, each held against the CPU twin of
/// the bones the surface bends by.
final class BentRidersTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/bend")

    /// The dressed movie, its arm's index, the shape named `id` under the arm and the arm's bones at `t`.
    struct Dressed {
        let s: Scene
        let arm: Int
        let place: Scene.FormPlace
        let rooted: Scene.Rooted
        let bent: Scene.Bent

        func shape(_ id: String) throws -> Int {
            guard case .shape(let n)? = s.named["arm/" + id] else { throw LivenError("no shape `arm/\(id)`") }
            return n
        }

        func pose(_ t: Double) throws -> Scene.SkeletonPose { try XCTUnwrap(s.skeleton(of: place.use, at: t)) }

        func bones(_ t: Double) throws -> SurfaceBones { try XCTUnwrap(Scene.surfaceBones(rooted, pose: try pose(t))) }
    }

    func dressed() throws -> Dressed {
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("dressed.liven")) as? Scene)
        let arm = try XCTUnwrap(s.actors.indices.first { s.rootedMeshes[$0]?.bent != nil })
        let rooted = try XCTUnwrap(s.rootedMeshes[arm])
        return Dressed(s: s, arm: arm, place: try XCTUnwrap(s.formPlaces[arm]), rooted: rooted, bent: try XCTUnwrap(rooted.bent))
    }

    func point(_ v: SIMD3<Float>) -> Point3 { Point3(Double(v.x), Double(v.y), Double(v.z)) }

    /// Curled, the eye is the arm's own art carried by the arm's bones: each of its corners, bent by its address's
    /// share as the shader bends it, stands a quarter px off the bent surface at that address, and its middle on the
    /// curled arm where the twin puts the address.
    func testAnEyeRidesTheBendAtItsAddress() throws {
        let d = try dressed(), t = 1.5
        let eye = try d.shape("eye")
        let address = try XCTUnwrap(d.s.formPlaces[eye]?.address)
        let lens = d.s.formLens(at: t)
        let drawn = try XCTUnwrap(d.s.markDrawn(eye, over: d.arm, side: nil, address: address, at: t, lens: lens))
        let surface = try XCTUnwrap(drawn.surface)
        let bones = try d.bones(t)
        XCTAssertEqual(surface.bones, bones, "the eye bends by its arm's bones")
        XCTAssertFalse(bones.atRest)
        let art = surface.mesh
        XCTAssertGreaterThan(art.positions.count, 3)
        var middle = SIMD3<Double>.zero
        for (p, a) in zip(art.positions, art.addresses) {
            let at = SurfaceAddress(Double(a.x), Double(a.y))
            let corner = bones.bent(point(p), along: at.along)
            let under = bones.bent(d.rooted.loft.point(at: at), along: at.along)
            XCTAssertEqual(corner.distance(to: under), SurfaceArt.lift, accuracy: 0.1, "a corner at \(at) stands off the bent surface by the lift")
            middle += corner.vector
        }
        middle /= Double(art.positions.count)
        let expected = bones.bent(d.rooted.loft.point(at: address), along: address.along)
        XCTAssertLessThan(Point3(middle).distance(to: expected), 1.5, "the eye's middle stands at its address on the curled arm")
        // The address lies past the elbow, so the curl has carried it well away from where it rests.
        XCTAssertGreaterThan(expected.distance(to: d.rooted.loft.point(at: address)), 40)
    }

    /// Curled, the horn takes the one place the arm's surface is carried to at its address and stays whole, and the
    /// tip grown from it rides with it.
    func testAHornRidesTheBendWholeAndATipRidesTheHorn() throws {
        let d = try dressed(), t = 1.5
        let horn = try d.shape("horn"), tip = try d.shape("tip")
        let address = try XCTUnwrap((d.s.actors[horn].shape as? MeshShape)?.address)
        let lens = d.s.formLens(at: t)
        let pose = try d.pose(t), bones = try d.bones(t)
        let part = pose.worlds[d.place.part]
        func drawn(_ n: Int) throws -> Scene.FormDrawn {
            let (p, _) = try XCTUnwrap(d.s.framePose(d.s.actors[n], t))
            return try XCTUnwrap(d.s.formDrawn(n, p, at: t, lens: lens))
        }
        let hornLoft = try XCTUnwrap(d.s.rootedMeshes[horn]?.loft), tipLoft = try XCTUnwrap(d.s.rootedMeshes[tip]?.loft)
        let hornSolid = try XCTUnwrap(try drawn(horn).solid), tipSolid = try XCTUnwrap(try drawn(tip).solid)
        XCTAssertNil(try drawn(horn).surface?.bones, "a lock rides whole and does not itself bend")
        // Its foot, at rest on the arm's surface at its address, stands on the curled arm where the twin carries it.
        let foot = hornLoft.spec.axis[0]
        XCTAssertLessThan(foot.distance(to: d.rooted.loft.point(at: address)), 0.5)
        let carried = part.moved(bones.bent(foot, along: address.along))
        XCTAssertLessThan(hornSolid.moved(foot).distance(to: carried), 1e-6)
        // Whole: its end stands as far from its foot as at rest, and is turned by the one turn at its address.
        let end = hornLoft.spec.axis[hornLoft.spec.axis.count - 1]
        XCTAssertEqual(hornSolid.moved(end).distance(to: hornSolid.moved(foot)), end.distance(to: foot), accuracy: 1e-6)
        let way = part.applied(to: bones.bent(end - foot, along: address.along))
        XCTAssertLessThan((hornSolid.moved(end) - hornSolid.moved(foot) - way).length, 1e-6)
        // The tip, grown from the horn, rides by the horn's place, whatever its own address on the horn.
        let apart = tipSolid.matrix - hornSolid.matrix
        XCTAssertLessThan([apart.columns.0, apart.columns.1, apart.columns.2, apart.columns.3].map { simd_length($0) }.max()!, 1e-9)
        let tipFoot = tipLoft.spec.axis[0]
        XCTAssertLessThan(tipSolid.moved(tipFoot).distance(to: part.moved(bones.bent(tipFoot, along: address.along))), 1e-6)
        // At rest each stands as lofted.
        let rest = try d.pose(0)
        XCTAssertLessThan(try XCTUnwrap(d.s.meshRide(horn, pose: rest).map { $0.moved(foot).distance(to: foot) }), 1e-9)
    }

    /// At every pose the curl passes through, the arm's box on the picture holds every vertex of the twin's bent
    /// mesh, and its nearness is no farther than the nearest of them.
    func testTheBoxHoldsTheBentMeshAtEveryPose() throws {
        let d = try dressed()
        let mesh = d.rooted.mesh
        var widths: [Double] = []
        for t in [0, 0.25, 0.5, 0.75, 1.5] {
            let lens = d.s.formLens(at: t)
            let (p, _) = try XCTUnwrap(d.s.framePose(d.s.actors[d.arm], t))
            let drawn = try XCTUnwrap(d.s.formDrawn(d.arm, p, at: t, lens: lens))
            let solid = try XCTUnwrap(drawn.solid), bones = try d.bones(t)
            let box = CGRect(x: drawn.transform.tx - drawn.w / 2, y: drawn.transform.ty - drawn.h / 2, width: drawn.w, height: drawn.h)
            for (v, a) in zip(mesh.positions, mesh.addresses) {
                let world = solid.moved(bones.bent(point(v), along: Double(a.x)))
                let seen = try XCTUnwrap(lens.seen(world))
                XCTAssertTrue(box.insetBy(dx: -0.01, dy: -0.01).contains(seen.point), "at \(t) the box \(box) holds \(seen.point)")
                XCTAssertLessThanOrEqual(drawn.near, seen.w + 1e-9)
            }
            widths.append(drawn.w)
        }
        // The curl widens the box: at rest it is the arm's width, curled it reaches across.
        XCTAssertGreaterThan(widths.last!, widths.first! + 80)
    }

    /// Curled, the arm's shadow on the floor is the bent arm: it carries the arm's bones, and the twin's bent shadow
    /// reaches as far left as the curl does, where the unbent arm's would stand upright over the use.
    func testTheShadowBendsAsTheArmDoes() throws {
        let d = try dressed(), t = 1.5
        let owner = try XCTUnwrap(d.s.contactOwners.first)
        let shadows = try XCTUnwrap(d.s.meshShadows(owner, at: t)).shadows
        XCTAssertEqual(shadows.count, 3, "the arm, the horn and the tip cast themselves")
        let bones = try d.bones(t)
        let arm = try XCTUnwrap(shadows.first { $0.mesh === d.rooted.mesh })
        XCTAssertEqual(arm.bones, bones)
        XCTAssertTrue(shadows.filter { $0.mesh !== d.rooted.mesh }.allSatisfy { $0.bones == nil })
        let toFrame = try XCTUnwrap(Transform3.frame(height: d.s.env.height).inverse)
        let bent = zip(arm.mesh.positions, arm.mesh.addresses).map { (toFrame * arm.world).moved(bones.bent(point($0.0), along: Double($0.1.x))) }
        let straight = arm.mesh.positions.map { (toFrame * arm.world).moved(point($0)) }
        // The use stands at x 350; upright the arm keeps within its width of it, curled it reaches far to its left.
        XCTAssertGreaterThan(straight.map(\.x).min()!, 350 - 30)
        XCTAssertLessThan(bent.map(\.x).min()!, 350 - 100)
    }
}
