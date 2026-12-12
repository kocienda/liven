import XCTest
import CoreGraphics
@testable import LivenKit
import LivenEngine
import simd

/// The hood egg (`Fixtures/hood/`): the blink egg's host, an opening and two carried lids, with a roll of skin over
/// the upper lid, a mesh in a part of its own, `hood`, that turns by a share of the upper lid's turn. The sheet
/// `hood.liven` draws it at rest, half shut and shut from the front, from below and in profile, and `blinking.liven`
/// blinks it in time.
final class HoodFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/hood")

    /// The share the member's `follow` gives, and the lid's full turn, as `props/hood-egg.toml` writes them.
    let follow = 0.4, full = 26.0

    func scene(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// The rig of the use named `use`.
    func rig(_ s: Scene, _ use: String) throws -> Scene.UseRig {
        let group = try XCTUnwrap(s.groups.indices.first { s.named[use] == .group($0) }, use)
        return try XCTUnwrap(s.useRigs[group], use)
    }

    /// How far the part `part` of `rig` is turned about x from its head at `t`, in degrees: the angle its own up
    /// stands at in the head's space, whatever the use's own turn and size.
    func turn(_ s: Scene, _ rig: Scene.UseRig, _ part: String, at t: Double) throws -> Double {
        let pose = try XCTUnwrap(s.skeleton(of: rig.use, at: t))
        let head = pose.worlds[try XCTUnwrap(rig.names.firstIndex(of: "head"))]
        let own = pose.worlds[try XCTUnwrap(rig.names.firstIndex(of: part), part)]
        let up = (try XCTUnwrap(head.inverse) * own).applied(to: Direction3(0, 1, 0))
        XCTAssertEqual(up.x, 0, accuracy: 1e-9, "\(part) turns about x alone")
        return atan2(up.z, up.y) * 180 / .pi
    }

    /// On the sheet, every view of the egg has its lid turned by how far it is shut and its hood by the share of
    /// that, and the roll stands in the hood's part.
    func testTheHoodFollowsTheLidByItsShareOnTheSheet() throws {
        let s = try scene("hood.liven")
        for (state, shut) in [("rest", 0.0), ("half", 0.5), ("shut", 1.0)] {
            for view in ["", "-below", "-profile"] {
                let use = state + view, rig = try rig(s, use)
                let lid = try turn(s, rig, "lid", at: 0), hood = try turn(s, rig, "hood", at: 0)
                XCTAssertEqual(lid, full * shut, accuracy: 1e-6, "\(use): the lid's turn")
                XCTAssertEqual(hood, follow * lid, accuracy: 1e-6, "\(use): the hood's turn")
                let roll = try XCTUnwrap(s.actors.indices.first { s.named["\(use)/roll"] == .shape($0) }, use)
                let place = try XCTUnwrap(s.formPlaces[roll], use)
                XCTAssertEqual(rig.names[place.part], "hood", "\(use): the roll's part")
            }
        }
    }

    /// Through a blink, in every frame, the hood's turn is its share of the lid's, and the lid goes all the way shut
    /// and comes back.
    func testTheHoodFollowsTheLidThroughABlink() throws {
        let s = try scene("blinking.liven"), rig = try rig(s, "blinker")
        var most = 0.0
        for k in 0...10 {
            let t = Double(k) / 10
            let lid = try turn(s, rig, "lid", at: t), hood = try turn(s, rig, "hood", at: t)
            XCTAssertEqual(hood, follow * lid, accuracy: 1e-6, "at \(t) s")
            most = max(most, lid)
        }
        XCTAssertEqual(most, full, accuracy: 0.01, "the lid shuts whole at the blink's middle")
        XCTAssertEqual(try turn(s, rig, "lid", at: 0), 0, accuracy: 1e-6, "and starts open")
    }

    /// The roll is shaded into the egg, a host that carries the lids in a part above the roll's own, at rest: its
    /// join reads the egg through the placement from the head to the hood's joint, and where the roll's surface
    /// meets the skin, as it does all round its two ends, its normals are the skin's within a tolerance, which the
    /// same roll with no join is far from. The egg's grid is wider there than the roll's `meld`, so this holds only
    /// because a join is measured to the host's surface.
    func testTheRollIsShadedIntoTheSkin() throws {
        let s = try scene("hood.liven")
        let at = try XCTUnwrap(s.actors.indices.first { s.named["rest/roll"] == .shape($0) })
        let roll = try XCTUnwrap(s.rootedMeshes[at], "the roll is joined")
        let join = try XCTUnwrap(roll.loft.spec.joins.first)
        XCTAssertEqual(join.share, 1, "named one way, the roll takes the skin's tone whole")
        XCTAssertEqual(join.reach, 2)
        XCTAssertEqual(join.place, .move(Direction3(0, -11, -56)), "the egg as it stands from the hood's joint at rest")
        XCTAssertFalse(join.host.loft.spec.carried.isEmpty, "the host carries the lids")
        let egg = join.host.loft, back = try XCTUnwrap(join.place.inverse)
        let plain = try Loft({ var spec = roll.loft.spec; spec.joins = []; return spec }()).mesh()
        XCTAssertEqual(plain.normals.count, roll.mesh.normals.count)
        // Each end: the vertices past 15 px from the roll's middle that stand within a fifth of a px of the skin, a tenth of the reach.
        var met = [0, 0], worst = 0.0, worstPlain = 0.0, start = SurfaceAddress(0.6, 0)
        for k in roll.mesh.positions.indices {
            let p = SIMD3<Double>(roll.mesh.positions[k])
            guard abs(p.x) > 15 else { continue }
            let q = back.moved(Point3(p))
            start = egg.nearestAddress(to: q.vector, from: start)
            let on = egg.point(at: start).vector
            guard simd_distance(on, q.vector) < 0.2 else { continue }
            let skin = simd_normalize(join.place.applied(to: egg.paintedNormal(at: start)).vector)
            // Under the skin the roll is never seen.
            guard simd_dot(join.place.applied(to: Direction3(q.vector - on)).vector, skin) >= 0 else { continue }
            func off(_ n: SIMD3<Float>) -> Double { acos(min(1, max(-1, simd_dot(simd_normalize(SIMD3<Double>(n)), skin)))) * 180 / .pi }
            met[p.x < 0 ? 0 : 1] += 1
            worst = max(worst, off(roll.mesh.normals[k]))
            worstPlain = max(worstPlain, off(plain.normals[k]))
        }
        XCTAssertGreaterThan(met[0], 8, "the roll's left end meets the skin")
        XCTAssertGreaterThan(met[1], 8, "the roll's right end meets the skin")
        XCTAssertLessThan(worst, 20, "where it meets the skin its normals are the skin's, within 20 degrees")
        XCTAssertGreaterThan(worstPlain, 60, "which the roll's own normals there are far from")
    }

    /// The roll comes down as the lid shuts: shut, its middle stands lower in the picture than at rest, from the
    /// front.
    func testTheRollComesDownWithTheLid() throws {
        let s = try scene("hood.liven")
        func middle(_ use: String) throws -> CGPoint {
            let roll = try XCTUnwrap(s.actors.indices.first { s.named["\(use)/roll"] == .shape($0) }, use)
            let place = try XCTUnwrap(s.formPlaces[roll])
            let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
            let loft = try XCTUnwrap((s.actors[roll].shape as? MeshShape)?.loft)
            return try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: SurfaceAddress(0.5, 0))))).point
        }
        let rest = try middle("rest"), shut = try middle("shut")
        // The uses stand 1600 px apart across the sheet and at one height.
        XCTAssertEqual(shut.x - rest.x, 1600, accuracy: 1)
        XCTAssertGreaterThan(shut.y - rest.y, 10, "the roll's middle comes down by more than 10 px of the picture")
    }
}
