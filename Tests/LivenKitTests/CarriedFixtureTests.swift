import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// What rides the carried egg (`Fixtures/carried/egg.liven`): the slit's rims, the chin's mark, the beard lying on the
/// chin, the tuft grown from it, the box the egg is drawn in and the heights its contact is read from, each held against
/// the jaw's own place, read from the use's skeleton apart from the bones the surface is carried by.
final class CarriedFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/carried")

    /// The egg of the use `use` in the fixture, with its loft and what it is carried by.
    struct Egg {
        let s: Scene
        let n: Int
        let use: String
        let place: Scene.FormPlace
        let rooted: Scene.Rooted

        func shape(_ id: String) throws -> Int {
            guard case .shape(let k)? = s.named["\(use)/\(id)"] else { throw LivenError("no shape `\(use)/\(id)`") }
            return k
        }

        func pose(_ t: Double = 0) throws -> Scene.SkeletonPose { try XCTUnwrap(s.skeleton(of: place.use, at: t)) }

        func bones(_ t: Double = 0) throws -> SurfaceBones { try XCTUnwrap(Scene.surfaceBones(rooted, pose: try pose(t))) }

        /// The jaw in the head's space, the egg's own, as the use's skeleton stands.
        func jawInHead() throws -> Transform3 {
            let rig = try XCTUnwrap(s.useRigs[place.use])
            let pose = try pose()
            let head = try XCTUnwrap(rig.names.firstIndex(of: "head")), jaw = try XCTUnwrap(rig.names.firstIndex(of: "jaw"))
            return try XCTUnwrap(pose.worlds[head].inverse) * pose.worlds[jaw]
        }
    }

    func egg(_ use: String, in name: String = "egg.liven") throws -> Egg {
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
        guard case .shape(let n)? = s.named["\(use)/egg"] else { throw LivenError("no egg in `\(use)`") }
        return Egg(s: s, n: n, use: use, place: try XCTUnwrap(s.formPlaces[n]), rooted: try XCTUnwrap(s.rootedMeshes[n]))
    }

    /// The jaw's place from rest in the head's space: where it stands in `open` against where it stands shut.
    func jawPlace(_ moved: Egg, shut: Egg) throws -> Transform3 {
        try moved.jawInHead() * XCTUnwrap(try shut.jawInHead().inverse)
    }

    func point(_ v: SIMD3<Float>) -> Point3 { Point3(Double(v.x), Double(v.y), Double(v.z)) }

    func share(_ c: CarriedShare) -> Double { (0..<CarriedShare.most).reduce(0) { $0 + Double(c.share[$1]) } }

    /// Open, the slit's lower rim goes with the jaw and its upper rim stays: the lower rim's vertices of share 1, a
    /// third of it or more and all in its middle, stand where the jaw's place puts them, those near its corners go
    /// partly, the upper rim does not move, and a cheek beside the mouth, in the chin's lip, goes partly.
    func testTheLowerRimGoesWithTheJawAndTheUpperRests() throws {
        let open = try egg("open"), shut = try egg("shut")
        let jaw = try jawPlace(open, shut: shut), bones = try open.bones()
        // The egg as it is drawn: its grid laid closer over the slit, which opens it.
        let sized = try XCTUnwrap(open.s.sized(open.n, step: 1))
        let loft: Loft = sized.loft, mesh = sized.mesh
        let shares = try XCTUnwrap(mesh.carried)
        let mouth = try SurfaceHeight(relief: try XCTUnwrap(loft.spec.reliefs.first), on: loft)
        var lower: [(flat: SIMD2<Double>, share: Double)] = [], upper = 0, cheek = 0
        for i in mesh.positions.indices {
            let a = SurfaceAddress(Double(mesh.addresses[i].x), Double(mesh.addresses[i].y))
            let p = point(mesh.positions[i]), q = mouth.flat(a), w = share(shares[i])
            let carried = bones.carried(p, along: a.along, shares: shares[i])
            if abs(mouth.past(at: a)) < 0.05, abs(q.x) < 30 {
                if q.y > 0 {
                    lower.append((q, w))
                    if w > 1 - 1e-6 { XCTAssertLessThan(carried.distance(to: jaw.moved(p)), 1e-3, "a lower rim vertex at \(q) goes with the jaw") }
                } else {
                    upper += 1
                    XCTAssertEqual(w, 0, "an upper rim vertex at \(q) is carried by nothing")
                    XCTAssertLessThan(carried.distance(to: p), 1e-9, "an upper rim vertex at \(q) stays")
                }
            } else if abs(q.x) > 36, abs(q.x) < 70, w > 0.05, w < 0.95 {
                cheek += 1
                XCTAssertGreaterThan(carried.distance(to: p), 1e-3, "a cheek vertex at \(q) moves")
                XCTAssertGreaterThan(carried.distance(to: jaw.moved(p)), 1e-3, "a cheek vertex at \(q) does not go wholly")
            }
        }
        XCTAssertGreaterThan(upper, 3)
        XCTAssertGreaterThan(lower.count, 3)
        XCTAssertGreaterThan(cheek, 0, "the chin's lip reaches the cheeks beside the mouth")
        let whole = lower.filter { $0.share > 1 - 1e-6 }
        XCTAssertGreaterThanOrEqual(3 * whole.count, lower.count, "a third of the lower rim or more goes wholly")
        let reach = lower.map { abs($0.flat.x) }.max() ?? 0
        XCTAssertTrue(whole.allSatisfy { abs($0.flat.x) < reach - 1 }, "the lower rim goes wholly in its middle")
        XCTAssertTrue(lower.contains { $0.share > 0 && $0.share < 1 - 1e-6 }, "near its corners the lower rim goes partly")
    }

    /// The chin's mark, art lifted onto the egg, keeps the host's shares: its vertices of share 1, carried by the
    /// egg's bones, stand where the jaw's place puts them.
    func testTheChinsArtFollows() throws {
        let open = try egg("open"), shut = try egg("shut")
        let jaw = try jawPlace(open, shut: shut), bones = try open.bones()
        let mark = try open.shape("chin-mark")
        let address = try XCTUnwrap(open.s.formPlaces[mark]?.address)
        let drawn = try XCTUnwrap(open.s.markDrawn(mark, over: open.n, side: nil, address: address, at: 0, lens: open.s.formLens(at: 0)))
        let surface = try XCTUnwrap(drawn.surface)
        XCTAssertEqual(surface.bones, bones, "the mark is carried by its egg's bones")
        let art = surface.mesh, shares = try XCTUnwrap(art.carried)
        var whole = 0
        for i in art.positions.indices where share(shares[i]) > 1 - 1e-6 {
            whole += 1
            let p = point(art.positions[i])
            XCTAssertLessThan(bones.carried(p, along: Double(art.addresses[i].x), shares: shares[i]).distance(to: jaw.moved(p)), 1e-3)
        }
        XCTAssertGreaterThan(whole, 3, "the mark lies on the chin, where it goes wholly")
    }

    /// The beard, a shell on the chin, keeps the host's shares: its vertices of share 1 go with the jaw.
    func testTheBeardFollows() throws {
        let open = try egg("open"), shut = try egg("shut")
        let jaw = try jawPlace(open, shut: shut), bones = try open.bones()
        let beard = try XCTUnwrap(open.s.rootedMeshes[try open.shape("beard")])
        XCTAssertNotNil(beard.carried, "the beard is carried as its host is")
        let mesh = beard.mesh, shares = try XCTUnwrap(mesh.carried, "the beard's mesh has shares")
        var whole = 0
        for i in mesh.positions.indices where share(shares[i]) > 1 - 1e-6 {
            whole += 1
            let p = point(mesh.positions[i])
            XCTAssertLessThan(bones.carried(p, along: Double(mesh.addresses[i].x), shares: shares[i]).distance(to: jaw.moved(p)), 1e-3)
        }
        XCTAssertGreaterThan(whole, 3)
    }

    /// The tuft, grown from the chin, rides it whole: its foot and its turn are the jaw's place.
    func testTheTuftRidesWhole() throws {
        let open = try egg("open"), shut = try egg("shut")
        let jaw = try jawPlace(open, shut: shut)
        let tuft = try open.shape("tuft")
        let ride = try XCTUnwrap(open.s.meshRide(tuft, pose: try open.pose()))
        let axis = try XCTUnwrap(open.s.rootedMeshes[tuft]?.loft.spec.axis)
        let foot = axis[0], end = axis[axis.count - 1]
        XCTAssertLessThan(ride.moved(foot).distance(to: jaw.moved(foot)), 1e-3, "the tuft's foot goes with the jaw")
        XCTAssertLessThan(ride.moved(end).distance(to: jaw.moved(end)), 1e-3, "the tuft turns as the jaw turns")
        XCTAssertGreaterThan(jaw.moved(foot).distance(to: foot), 5, "open, the jaw has carried the tuft away")
        XCTAssertLessThan(try XCTUnwrap(shut.s.meshRide(try shut.shape("tuft"), pose: try shut.pose())).moved(foot).distance(to: foot), 1e-9)
    }

    /// Shut, open and swung, from the front and three-quarters, the egg's box on the picture holds every vertex as
    /// it is carried, and its nearness is no farther than the nearest of them.
    func testTheBoxHoldsTheCarriedMeshAtEveryPose() throws {
        for use in ["shut", "open", "swung", "shut-three", "open-three", "swung-three"] {
            let e = try egg(use), t = 0.0
            let lens = e.s.formLens(at: t)
            let (p, _) = try XCTUnwrap(e.s.framePose(e.s.actors[e.n], t))
            let drawn = try XCTUnwrap(e.s.formDrawn(e.n, p, at: t, lens: lens))
            let solid = try XCTUnwrap(drawn.solid)
            let bones = Scene.surfaceBones(e.rooted, pose: try e.pose(t))
            let mesh = e.rooted.mesh, shares = try XCTUnwrap(mesh.carried)
            let box = CGRect(x: drawn.transform.tx - drawn.w / 2, y: drawn.transform.ty - drawn.h / 2, width: drawn.w, height: drawn.h)
            for i in mesh.positions.indices {
                let v = point(mesh.positions[i])
                let carried = bones.map { $0.carried(v, along: Double(mesh.addresses[i].x), shares: shares[i]) } ?? v
                let seen = try XCTUnwrap(lens.seen(solid.moved(carried)))
                XCTAssertTrue(box.insetBy(dx: -0.01, dy: -0.01).contains(seen.point), "\(use): the box \(box) holds \(seen.point)")
                XCTAssertLessThanOrEqual(drawn.near, seen.w + 1e-9)
            }
        }
    }

    /// The heights a contact is read from read the carried skin: over a floor facing the chin, so the chin stands
    /// lowest, the egg's lowest point open is the lowest of its vertices each moved by its share of the jaw's place,
    /// and not where it stands shut.
    func testTheContactHeightsReadTheCarriedSkin() throws {
        let open = try egg("open"), shut = try egg("shut")
        let jaw = try jawPlace(open, shut: shut)
        let mesh = open.rooted.mesh
        let shares = try XCTUnwrap(mesh.carried)
        let chin = mesh.positions.indices.filter { share(shares[$0]) > 1 - 1e-6 }.map { point(mesh.positions[$0]).vector }
        let middle = Point3(chin.reduce(SIMD3<Double>.zero, +) / Double(max(chin.count, 1)))
        let floor = try XCTUnwrap(Plane(through: Point3(middle.vector * 4), normal: Direction3(-middle.vector)))
        let atRest = try XCTUnwrap(Scene.heights(of: mesh, bones: nil, solid: .identity, over: floor))
        let opened = try XCTUnwrap(Scene.heights(of: mesh, bones: try open.bones(), solid: .identity, over: floor))
        let low = mesh.positions.indices.map { i -> Double in
            let p = point(mesh.positions[i]), w = share(shares[i])
            return floor.distance(to: Point3((1 - w) * p.vector + w * jaw.moved(p).vector))
        }.min()!
        XCTAssertEqual(opened.low, low, accuracy: 1e-3, "the lowest point is the carried skin's")
        let k = try XCTUnwrap(mesh.positions.indices.min { floor.distance(to: point(mesh.positions[$0])) < floor.distance(to: point(mesh.positions[$1])) })
        XCTAssertGreaterThan(share(shares[k]), 0, "shut, the lowest point lies on the chin")
        XCTAssertGreaterThan(abs(atRest.low - opened.low), 1, "open, the jaw has carried the lowest point")
    }

    /// A jaw moving in time lofts nothing: once the first frame has made the egg, its shells and its art, every later
    /// frame of `opening.liven`, the jaw dropping and swinging back, makes nothing in the surface cache, since only the
    /// carriers' places change from frame to frame.
    func testAMovingJawLoftsNothing() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("opening.liven")) as? Scene)
        let fps = s.env.fps
        let first = try s.image(at: 1 / fps, scale: 1, ground: true)
        let made = SurfaceCache.shared.made
        var last = first
        for f in 2...10 { last = try s.image(at: Double(f) / fps, scale: 1, ground: true) }
        XCTAssertEqual(SurfaceCache.shared.made, made, "frames 2 through 10 make no loft, shell or art")
        let bytes = { (image: CGImage) in image.dataProvider?.data as Data? }
        XCTAssertNotEqual(bytes(first), bytes(last), "the jaw has moved between the first frame and the last")
    }

    /// Loading the carried egg, six uses, takes about 0.16 s of processor time alone; the bound is several times
    /// that, so only a cost of a worse order fails it.
    func testTheFixtureLoadsCheaply() throws {
        let (s, seconds) = try cpuSeconds { try loadDrawing(scene: folder.appendingPathComponent("egg.liven")) }
        XCTAssertNotNil(s as? Scene)
        XCTAssertLessThan(seconds, 1.5, "loading the carried egg costs \(seconds) s of processor time")
    }
}
