import CoreGraphics
@testable import LivenEngine
import Metal
import simd
import XCTest

/// The bend by numbers, through the CPU's rule, and in a painted picture, through the shader's: a straight tube bent
/// at one joint by a right angle.
final class SurfaceBonesTests: XCTestCase {
    /// A tube 20 across, upright from `low` to `high` on y, its rings fine enough to read a bend from.
    func tube(from low: Double = 0, to high: Double = 200) throws -> Loft {
        try Loft(LoftSpec(axis: [Point3(0, low, 0), Point3(0, high, 0)],
                          stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 40, d: 40)), LoftSpec.Station(at: 1, ring: .ellipse(w: 40, d: 40))],
                          around: 24, steps: 32))
    }

    /// A turn by `degrees` about z that keeps `pivot` where it is.
    func about(_ pivot: Point3, by degrees: Double) -> SurfaceBones.Place {
        let turn = Turn3.z(degrees * .pi / 180)
        return SurfaceBones.Place(turn: turn, move: Direction3(pivot.vector - turn.turned(pivot).vector))
    }

    /// The tube's middle bent by a right angle: the stretch past the joint turned a quarter about it.
    func elbow(width: Double = 1) throws -> SurfaceBones {
        let joint = Point3(0, 100, 0)
        return try SurfaceBones(joints: [SurfaceBones.Joint(along: 0.5, at: joint, place: about(joint, by: 90))], width: width)
    }

    /// The tube's vertices by their `along`, rest and bent.
    func rings(of mesh: SurfaceMesh, bent bones: SurfaceBones) -> [Float: [(rest: Point3, bent: Point3)]] {
        var rings: [Float: [(rest: Point3, bent: Point3)]] = [:]
        for (p, a) in zip(mesh.positions, mesh.addresses) {
            let rest = Point3(Double(p.x), Double(p.y), Double(p.z))
            rings[a.x, default: []].append((rest, bones.bent(rest, along: Double(a.x))))
        }
        return rings
    }

    func assertNear(_ a: Point3, _ b: Point3, _ tolerance: Double, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThanOrEqual(a.distance(to: b), tolerance, "\(what): \(a) against \(b)", file: file, line: line)
    }

    // MARK: By numbers

    /// Every ring keeps its size through the bend: each is the same distance across bent as at rest, which adding
    /// two matrices together would pinch at the joint.
    func testEachRingKeepsItsWidth() throws {
        let loft = try tube()
        let mesh = loft.mesh()
        let bones = try elbow()
        for (along, ring) in rings(of: mesh, bent: bones) where ring.count > 2 {
            let restCenter = ring.map(\.rest.vector).reduce(.zero, +) / Double(ring.count)
            let bentCenter = ring.map(\.bent.vector).reduce(.zero, +) / Double(ring.count)
            for v in ring {
                XCTAssertEqual(simd_distance(v.bent.vector, bentCenter), simd_distance(v.rest.vector, restCenter), accuracy: 1e-6, "the ring at \(along)")
            }
        }
    }

    /// The ring at the joint is turned half the joint's turn, 45°, about the joint; the stretch past the blend
    /// stands where its part puts it; the stretch before it has not moved.
    func testTheJointsRingTurnsHalfAndTheStretchesFollowTheirParts() throws {
        let joint = Point3(0, 100, 0)
        let bones = try elbow()
        let half = about(joint, by: 45), whole = about(joint, by: 90)
        let mesh = try tube().mesh()
        var seen = (joint: 0, after: 0, before: 0)
        for (along, ring) in rings(of: mesh, bent: bones) {
            for v in ring {
                if abs(along - 0.5) < 1e-6 {
                    assertNear(v.bent, half.applied(to: v.rest), 1e-6, "the ring at the joint")
                    seen.joint += 1
                } else if along >= 0.75 {
                    assertNear(v.bent, whole.applied(to: v.rest), 1e-6, "past the blend, at \(along)")
                    seen.after += 1
                } else if along <= 0.25 {
                    assertNear(v.bent, v.rest, 1e-9, "before the blend, at \(along)")
                    seen.before += 1
                }
            }
        }
        XCTAssertGreaterThan(seen.joint, 0)
        XCTAssertGreaterThan(seen.after, 0)
        XCTAssertGreaterThan(seen.before, 0)
        // Normals take the same turn: the side of the tube facing +x at the joint now faces 45° up from it.
        let n = bones.bent(Direction3(1, 0, 0), along: 0.5)
        XCTAssertEqual(simd_distance(n.vector, SIMD3(cos(.pi / 4), sin(.pi / 4), 0)), 0, accuracy: 1e-9)
        // The tip of the axis lies where the part carries it: a quarter turn about the joint puts (0, 200) at (-100, 100).
        assertNear(bones.bent(Point3(0, 200, 0), along: 1), Point3(-100, 100, 0), 1e-9, "the tip")
    }

    /// The bend runs smoothly: the turn rises without a step from none to all of it across the blend.
    func testTheTurnRisesSmoothlyAcrossTheBlend() throws {
        let bones = try elbow()
        var last = 0.0
        for i in 0 ... 100 {
            let along = Double(i) / 100
            let angle = bones.place(at: along).turn.angle
            XCTAssertGreaterThanOrEqual(angle, last - 1e-12, "at \(along)")
            XCTAssertLessThanOrEqual(angle - last, 0.06, "no step at \(along)")
            last = angle
        }
        XCTAssertEqual(last, .pi / 2, accuracy: 1e-9)
    }

    /// A narrower width gathers the turn nearer the joint: at 0.65 the narrow bend is whole and the wide one not yet.
    func testAWidthGathersTheTurnNearTheJoint() throws {
        let wide = try elbow(), narrow = try elbow(width: 0.5)
        XCTAssertEqual(narrow.place(at: 0.65).turn.angle, .pi / 2, accuracy: 1e-9)
        XCTAssertLessThan(wide.place(at: 0.65).turn.angle, .pi / 2 - 0.1)
        XCTAssertEqual(narrow.place(at: 0.35).turn.angle, 0, accuracy: 1e-9)
        XCTAssertEqual(narrow.place(at: 0.5).turn.angle, .pi / 4, accuracy: 1e-9, "half at the joint whatever the width")
    }

    /// Two joints down a chain: the stretch past the second follows the second's part, which carries the first's.
    func testTheSecondJointRidesTheFirst() throws {
        let first = Point3(0, 100, 0), second = Point3(0, 150, 0)
        let upper = about(first, by: 90)
        // The second part turned a further quarter about where the second joint now stands.
        let lower = about(upper.applied(to: second), by: 90) * upper
        let bones = try SurfaceBones(joints: [SurfaceBones.Joint(along: 0.5, at: first, place: upper),
                                              SurfaceBones.Joint(along: 0.75, at: second, place: lower)])
        assertNear(bones.bent(second, along: 0.75), upper.applied(to: second), 1e-9, "the second joint where the first part carries it")
        assertNear(bones.bent(Point3(0, 200, 0), along: 1), lower.applied(to: Point3(0, 200, 0)), 1e-9, "the tip")
        XCTAssertEqual(bones.place(at: 0.75).turn.angle, 3 * .pi / 4, accuracy: 1e-9, "the second joint's ring turned half its own turn past the first")
    }

    func testBonesAtRestAreAtRestAndWhatTheyRefuse() throws {
        let joint = SurfaceBones.Joint(along: 0.5, at: Point3(0, 100, 0))
        XCTAssertTrue(try SurfaceBones(joints: [joint]).atRest)
        XCTAssertFalse(try elbow().atRest)
        XCTAssertThrowsError(try SurfaceBones(joints: []))
        XCTAssertThrowsError(try SurfaceBones(joints: (0 ... SurfaceBones.most).map { SurfaceBones.Joint(along: Double($0) / 20, at: .origin) })) { error in
            XCTAssertEqual("\(error)", "a surface bends by at most 16 joints, and this one names 17")
        }
        XCTAssertThrowsError(try SurfaceBones(joints: [joint, joint]))
        XCTAssertThrowsError(try SurfaceBones(joints: [SurfaceBones.Joint(along: 1.5, at: .origin)]))
        XCTAssertThrowsError(try SurfaceBones(joints: [joint], width: 0))
        XCTAssertThrowsError(try SurfaceBones(joints: [joint], width: 1.5))
    }

    /// A joint's row is laid out as the shader reads it.
    func testTheBoneRowIsTheShadersOwn() throws {
        XCTAssertEqual(MemoryLayout<PaintSurfaceBone>.stride, 96)
        XCTAssertEqual(MemoryLayout<PaintSurfaceBone>.offset(of: \.span), 80)
        let row = try XCTUnwrap(try elbow().rows.first)
        XCTAssertEqual(row.span, SIMD4(0.25, 0.5, 0.75, 0))
        XCTAssertEqual(row.pivot, SIMD4(0, 100, 0, 0))
    }

    // MARK: Painted

    /// The camera the picture is seen by: 300 in front of the origin, looking at it, through a field of 60°.
    let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)

    func projected(_ p: Point3) -> (Int, Int) {
        let h = camera.clip(aspect: 1).homogeneous(p)
        return (Int(100 * (h.x / h.w + 1)), Int(100 * (1 - h.y / h.w)))
    }

    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)

    func paint(_ items: [FramePlan.Item]) throws -> (at: (_ x: Int, _ y: Int) -> [Int], record: PaintTiming.Picture, bytes: Data) {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var record = PaintTiming.Picture()
        let plan = FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: camera, space: .identity)
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        return ({ x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }, record, data)
    }

    func item(_ mesh: SurfaceMesh, bones: SurfaceBones?, shape: Int = 0) -> FramePlan.Item {
        FramePlan.Item(source: .shape(shape), place: .identity, ops: [.surface(mesh, SurfacePaint(color: red, bones: bones))], route: .direct)
    }

    /// The tube upright from -80 to 80, bent at its middle a quarter to the left: the painted silhouette holds the
    /// CPU's points, the upper stretch lying along -x where it stood along +y, and the elbow filled.
    func testAPaintedBendHoldsTheTwinsPoints() throws {
        let mesh = try tube(from: -80, to: 80).mesh()
        let joint = Point3(0, 0, 0)
        let bones = try SurfaceBones(joints: [SurfaceBones.Joint(along: 0.5, at: joint, place: about(joint, by: 90))])
        let painted = try paint([item(mesh, bones: bones)])
        func covered(_ p: Point3) -> Bool { let (x, y) = projected(p); return painted.at(x, y)[3] > 250 }
        // Just inside each end: the tube is open, so its very end is the rim's edge.
        for along in [0.05, 0.1, 0.2, 0.5, 0.8, 0.9, 0.95] {
            let axis = bones.bent(Point3(0, -80 + 160 * along, 0), along: along)
            XCTAssertTrue(covered(Point3(axis.x, axis.y, 20)), "the axis at \(along), bent to \(axis)")
        }
        XCTAssertTrue(covered(Point3(-60, 0, 20)), "the upper stretch lies along -x")
        XCTAssertFalse(covered(Point3(0, 60, 0)), "and no longer along +y")
        XCTAssertFalse(covered(Point3(25, 25, 0)), "outside the elbow")
        XCTAssertTrue(covered(Point3(-12, 12, 20)), "the elbow filled, with no gap")
        let straight = try paint([item(mesh, bones: nil)])
        let (x, y) = projected(Point3(0, 60, 20))
        XCTAssertGreaterThan(straight.at(x, y)[3], 250, "the same tube unbent stands along +y")
    }

    /// Bones all at rest paint exactly as no bones: the plain path.
    func testBonesAtRestPaintAsNone() throws {
        let mesh = try tube(from: -80, to: 80).mesh()
        let rest = try SurfaceBones(joints: [SurfaceBones.Joint(along: 0.5, at: .origin)])
        XCTAssertEqual(try paint([item(mesh, bones: rest)]).bytes, try paint([item(mesh, bones: nil)]).bytes)
    }

    /// A bent surface is a draw of its own: two under one row are joined into one draw unbent, and drawn apart bent.
    func testABentSurfaceIsNotJoined() throws {
        let mesh = try tube(from: -80, to: 80).mesh()
        let bones = try SurfaceBones(joints: [SurfaceBones.Joint(along: 0.5, at: .origin, place: about(.origin, by: 30))])
        let plain = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, SurfacePaint(color: red)), .surface(mesh, SurfacePaint(color: red))], route: .direct)
        let bent = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, SurfacePaint(color: red, bones: bones)), .surface(mesh, SurfacePaint(color: red, bones: bones))], route: .direct)
        XCTAssertEqual(try paint([plain]).record.surfaces, 1)
        XCTAssertEqual(try paint([bent]).record.surfaces, 2)
    }
}
