import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The shell's fixture (`Fixtures/shell/`): the capped egg, whose cap stands off its crown and is sewn at its seam and
/// its pole, whose three edges and whose hole read from every side, and the sleeved arm, whose cuff bends with its
/// elbow; a shell drawn large is cut for the picture, and one worker loads what many do.
final class ShellFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/shell")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// What a pixel is painted as: the ground, the egg, or one of the shells by its hue, in its color or its shade.
    enum Ink: Equatable { case ground, egg, cap, stripe, band, patch, beard, other }

    struct Picture {
        let bitmap: LookBitmap
        let ground: [Int]

        init(_ image: CGImage) throws {
            bitmap = try LookBitmap(image)
            ground = [Int(bitmap.bytes[0]), Int(bitmap.bytes[1]), Int(bitmap.bytes[2])]
        }

        func rgb(_ x: Int, _ y: Int) -> [Int] {
            let i = (y * bitmap.width + x) * 4
            return [Int(bitmap.bytes[i]), Int(bitmap.bytes[i + 1]), Int(bitmap.bytes[i + 2])]
        }

        func isGround(_ x: Int, _ y: Int) -> Bool { zip(rgb(x, y), ground).allSatisfy { abs($0 - $1) <= 6 } }

        func ink(_ p: CGPoint) -> Ink {
            let x = Int(p.x.rounded(.down)), y = Int(p.y.rounded(.down))
            if isGround(x, y) { return .ground }
            let c = rgb(x, y).map(Double.init), r = c[0], g = c[1], b = c[2]
            if r > 1.8 * g, r > 1.8 * b { return .cap }
            if r > 2 * b, g > 2 * b, g > 0.7 * r { return .stripe }
            if b > 1.5 * g, r > 1.5 * g { return .beard }
            if b > 1.5 * g, b > 1.5 * r { return .band }
            if g > 1.5 * r, g > 1.5 * b { return .patch }
            if r >= g, g >= b, r > 150 { return .egg }
            return .other
        }

        /// The topmost row holding a pixel that is not the ground, among the columns `columns`.
        func top(in columns: Range<Int>) -> Int? {
            for y in 0 ..< bitmap.height where columns.contains(where: { !isGround($0, y) }) { return y }
            return nil
        }
    }

    /// One use of the capped egg: its egg, the lens, and where a place on it stands on the picture.
    struct Egg {
        let s: Scene
        let id: String
        let host: Int
        let loft: Loft
        let part: Transform3
        let lens: FormLens

        init(_ s: Scene, use id: String) throws {
            self.s = s
            self.id = id
            guard case .shape(let n)? = s.named["\(id)/egg"] else { throw LivenError("no `\(id)/egg`") }
            host = n
            loft = try XCTUnwrap((s.actors[n].shape as? MeshShape)?.loft)
            let place = try XCTUnwrap(s.formPlaces[n])
            part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
            lens = s.formLens(at: 0)
        }

        func shell(_ name: String) throws -> Shell {
            guard case .shape(let n)? = s.named["\(id)/\(name)"] else { throw LivenError("no `\(id)/\(name)`") }
            return try XCTUnwrap(s.rootedMeshes[n]?.shell, name)
        }

        /// The place `height` off the egg at `a`, in the world, and how squarely the egg faces the camera there.
        func place(_ a: SurfaceAddress, off height: Double = 0) -> (world: Point3, facing: Double) {
            let normal = loft.normal(at: a)
            let world = part.moved(loft.point(at: a) + normal * height)
            let out = part.applied(to: normal)
            return (world, (out.unit ?? out).dot(lens.toward(world)))
        }

        func seen(_ a: SurfaceAddress, off height: Double = 0) throws -> CGPoint {
            try XCTUnwrap(lens.seen(place(a, off: height).world)).point
        }

        /// Of the eight ways round the egg, the one that most faces the camera at `along`.
        func facingAround(along: Double) -> Double {
            stride(from: 0.0, to: 360, by: 45).max { place(SurfaceAddress(along, $0)).facing < place(SurfaceAddress(along, $1)).facing }!
        }
    }

    static let headings = [0, 45, 90, 135, 180, 225, 270, 315]

    func testTheShellsLoadAndCheck() throws {
        for name in ["egg.liven", "arm-rest.liven", "arm-curl.liven"] {
            let s = try load(name)
            XCTAssertTrue(s.actors.contains { ($0.shape as? MeshShape)?.shell != nil }, "\(name) holds a shell")
            XCTAssertEqual(s.planeNotes, [], "\(name)")
            XCTAssertEqual(s.rigNotes, [], "\(name)")
        }
    }

    /// Seen from the side, the capped egg stands taller than its egg alone by the cap's rise and its swell at the
    /// crown, over the quarter px art stands at. The egg alone is read from its loft, the point it closes at: the
    /// bare egg of `Fixtures/mesh/` wears locks at its crown, which stand higher than either.
    func testTheCapWidensTheEggsOutline() throws {
        let s = try load("egg.liven")
        let capped = try Picture(try s.image(at: 0, scale: 1, ground: true))
        // The use headed 90 stands at x = 674.
        let columns = 674 - 120 ..< 674 + 120
        let withCap = try XCTUnwrap(capped.top(in: columns))
        let crown = try Egg(s, use: "at-90").seen(SurfaceAddress(1, 0))
        XCTAssertEqual(Double(crown.x), 674, accuracy: 0.5)
        XCTAssertEqual(Double(crown.y) - Double(withCap), 8 + 6 + SurfaceArt.lift, accuracy: 1.5, "the cap stands off the crown by its rise and its swell")
    }

    /// Each shell shows in its own color where its middle faces the camera, and does not where it is turned away.
    func testEachEdgeReadsAtEightHeadings() throws {
        let s = try load("egg.liven")
        let picture = try Picture(try s.image(at: 0, scale: 1, ground: true))
        // A place well inside each shell: the band's and the beard's middles, and the patch's ring beside its hole.
        let middles: [(name: String, ink: Ink, at: SurfaceAddress)] = [("band", .band, SurfaceAddress(0.51, 0)), ("patch", .patch, SurfaceAddress(0.45, 102)),
                                                                       ("beard", .beard, SurfaceAddress(0.15, 0))]
        var shown = 0, hidden = 0
        for heading in Self.headings {
            let egg = try Egg(s, use: "at-\(heading)")
            for middle in middles {
                let height = try egg.shell(middle.name).height(at: middle.at)
                XCTAssertGreaterThan(height, 1, "\(middle.name) stands off the egg at its middle")
                let facing = egg.place(middle.at, off: height).facing
                let ink = picture.ink(try egg.seen(middle.at, off: height))
                if facing > 0.3 {
                    XCTAssertEqual(ink, middle.ink, "heading \(heading): the \(middle.name) faces the camera")
                    shown += 1
                } else if facing < -0.3 {
                    XCTAssertNotEqual(ink, middle.ink, "heading \(heading): the \(middle.name) is turned away")
                    hidden += 1
                }
            }
            // The cap goes all the way round: whichever way most faces the camera shows it.
            let cap = SurfaceAddress(0.8, egg.facingAround(along: 0.8))
            XCTAssertEqual(picture.ink(try egg.seen(cap, off: try egg.shell("cap").height(at: cap))), .cap, "heading \(heading): the cap")
        }
        XCTAssertGreaterThanOrEqual(shown, 8)
        XCTAssertGreaterThanOrEqual(hidden, 8)
    }

    /// Through the patch's hole the egg shows, and the patch's height there is none.
    func testAHoleShowsTheHost() throws {
        let s = try load("egg.liven")
        let picture = try Picture(try s.image(at: 0, scale: 1, ground: true))
        // The patch lies on the egg's left, which faces the camera in the use headed 270.
        let egg = try Egg(s, use: "at-270")
        let hole = SurfaceAddress(0.45, 90)
        XCTAssertGreaterThan(egg.place(hole).facing, 0.9)
        XCTAssertEqual(try egg.shell("patch").height(at: hole), 0)
        XCTAssertEqual(picture.ink(try egg.seen(hole)), .egg, "the egg shows through the hole")
        XCTAssertEqual(picture.ink(try egg.seen(SurfaceAddress(0.45, 102), off: 6)), .patch, "and the patch beside it")
    }

    /// From the cap's front edge over the crown to its back edge no ground shows: it is sewn to itself at the egg's
    /// seam, half a turn from its address, and at the point the egg closes at.
    func testNoGroundShowsInsideACap() throws {
        let s = try load("egg.liven")
        let picture = try Picture(try s.image(at: 0, scale: 1, ground: true))
        for heading in [0, 90, 180] {
            let egg = try Egg(s, use: "at-\(heading)")
            let front = egg.facingAround(along: 0.8)
            // In the use headed 180 the line toward the camera is the seam itself.
            if heading == 180 { XCTAssertEqual(front, 180) }
            var checked = 0
            for around in [front, front + 180] {
                for k in 0 ... 60 {
                    let along = 0.72 + 0.28 * Double(k) / 60
                    let ink = picture.ink(try egg.seen(SurfaceAddress(along, around)))
                    XCTAssertTrue(ink == .cap || ink == .egg, "heading \(heading): \(ink) shows at along \(along), around \(around)")
                    checked += 1
                }
            }
            XCTAssertEqual(checked, 122)
        }
    }

    /// The stripe, art laid over the cap at an address on the egg, lies on the cap's surface, not under it: it shows
    /// in its own color at every heading that faces it, and does not where it is turned away.
    func testArtOnTheCapShowsAndIsNotBuried() throws {
        let s = try load("egg.liven")
        let picture = try Picture(try s.image(at: 0, scale: 1, ground: true))
        let middle = SurfaceAddress(0.87, 45)
        var shown = 0, hidden = 0
        for heading in Self.headings {
            let egg = try Egg(s, use: "at-\(heading)")
            let height = try egg.shell("cap").height(at: middle)
            XCTAssertEqual(height, 8 + SurfaceArt.lift, accuracy: 0.01, "the cap stands its rise off the egg under the stripe")
            // The art is lifted onto the egg and stood off it by the cap's height there, and a quarter px more.
            guard case .shape(let n)? = s.named["at-\(heading)/stripe"] else { return XCTFail("no stripe") }
            let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
            if let drawn = s.formDrawn(n, pose, at: 0, lens: egg.lens), let art = drawn.surface {
                XCTAssertTrue(art.art && art.toned)
                var least = Double.infinity, most = 0.0
                for (p, a) in zip(art.mesh.positions, art.mesh.addresses) {
                    let off = (Point3(Double(p.x), Double(p.y), Double(p.z)) - egg.loft.point(at: SurfaceAddress(Double(a.x), Double(a.y)))).length
                    least = min(least, off)
                    most = max(most, off)
                }
                XCTAssertEqual(least, 8 + 2 * SurfaceArt.lift, accuracy: 0.02, "heading \(heading)")
                XCTAssertEqual(most, 8 + 2 * SurfaceArt.lift, accuracy: 0.02, "heading \(heading)")
            }
            let facing = egg.place(middle, off: height).facing
            let ink = picture.ink(try egg.seen(middle, off: height + SurfaceArt.lift))
            if facing > 0.3 {
                XCTAssertEqual(ink, .stripe, "heading \(heading): the stripe faces the camera")
                shown += 1
            } else if facing < -0.3 {
                XCTAssertNotEqual(ink, .stripe, "heading \(heading): the stripe is turned away")
                hidden += 1
            }
        }
        XCTAssertGreaterThanOrEqual(shown, 2)
        XCTAssertGreaterThanOrEqual(hidden, 2)
    }

    /// The tuft, a lock grown over the cap at an address on the egg, starts at the cap's surface: its axis's first
    /// point stands the cap's height off the egg along the egg's normal there.
    func testALockOnTheCapStartsAtTheCapsSurface() throws {
        let s = try load("egg.liven")
        let egg = try Egg(s, use: "at-0")
        guard case .shape(let n)? = s.named["at-0/tuft"], case .shape(let cap)? = s.named["at-0/cap"] else { return XCTFail("no tuft") }
        XCTAssertEqual(s.formPlaces[n]?.root, cap)
        XCTAssertEqual(s.formPlane(n), egg.host, "the tuft, the cap and the egg are one group under a camera")
        let root = SurfaceAddress(0.9, 135)
        let height = try egg.shell("cap").height(at: root)
        XCTAssertEqual(height, 8 + SurfaceArt.lift, accuracy: 0.01)
        let first = try XCTUnwrap(s.rootedMeshes[n]?.loft.spec.axis.first)
        let surface = egg.loft.point(at: root) + egg.loft.normal(at: root) * height
        XCTAssertEqual((first - surface).length, 0, accuracy: 0.05)
        XCTAssertEqual((first - egg.loft.point(at: root)).length, height, accuracy: 0.05)
        // Drawn large it is sampled finer from the same place.
        XCTAssertEqual(s.sized(n, step: 8)?.loft.spec.axis.first, first)
    }

    /// The beard's region is built from two pieces of hidden art at its address, a band less the bare chin: inside
    /// the chin's outline the egg shows and the beard has no height, and in the band beside it the beard stands.
    func testABeardIsItsBandLessTheBareFace() throws {
        let s = try load("egg.liven")
        let picture = try Picture(try s.image(at: 0, scale: 1, ground: true))
        let egg = try Egg(s, use: "at-0")
        let beard = try egg.shell("beard")
        let about = SurfaceAddress(0.22, 0), ways = egg.loft.tangents(at: about)
        // A place by its flat px about the beard's address: x around, y down the axis.
        func at(_ x: Double, _ y: Double) -> SurfaceAddress { SurfaceAddress(about.along - y / ways.perShare, about.around + x / ways.perDegree) }
        let chin = at(0, -14), beside = at(-36, -8), below = at(0, 16)
        XCTAssertEqual(beard.height(at: chin), 0, "the bare chin is cut out of the band")
        XCTAssertEqual(beard.height(at: beside), 5 + SurfaceArt.lift, accuracy: 0.01)
        XCTAssertEqual(beard.height(at: below), 5 + SurfaceArt.lift, accuracy: 0.01)
        XCTAssertEqual(picture.ink(try egg.seen(chin)), .egg, "the egg shows inside the bare chin")
        XCTAssertEqual(picture.ink(try egg.seen(beside, off: beard.height(at: beside))), .beard, "the beard stands in the band beside it")
        // The art it is built from is hidden: nothing of its color is painted on the chin.
        for name in ["beard-band", "beard-bare"] {
            guard case .shape(let n)? = s.named["at-0/\(name)"] else { return XCTFail("no `\(name)`") }
            XCTAssertTrue(s.hidden(s.actors[n]), name)
        }
    }

    /// Curled, the cuff is carried by the arm's own bones: each place of its top over the elbow that faces the camera,
    /// bent as the shader bends it, is painted in the cuff's color.
    func testACuffStaysOnTheArmAsItCurls() throws {
        let s = try load("arm-curl.liven")
        let t = 1.5
        guard case .shape(let n)? = s.named["left/cuff"] else { return XCTFail("no `left/cuff`") }
        let place = try XCTUnwrap(s.formPlaces[n])
        let rooted = try XCTUnwrap(s.sized(n, step: 1))
        let shell = try XCTUnwrap(rooted.shell), bent = try XCTUnwrap(rooted.bent, "the cuff's host bends")
        let pose = try XCTUnwrap(s.skeleton(of: place.use, at: t))
        let bones = try XCTUnwrap(Scene.surfaceBones(rooted, pose: pose))
        XCTAssertFalse(bones.atRest)
        let part = pose.worlds[place.part], lens = s.formLens(at: t)
        let bitmap = try LookBitmap(try s.image(at: t, scale: 1, ground: true))
        func blue(_ p: CGPoint) -> Bool {
            let i = (Int(p.y.rounded(.down)) * bitmap.width + Int(p.x.rounded(.down))) * 4
            return Int(bitmap.bytes[i + 2]) > Int(bitmap.bytes[i]) + 60
        }
        let elbow = bent.alongs[1]
        XCTAssertEqual(elbow, 0.4167, accuracy: 0.01)
        var checked = 0
        for i in 0 ..< shell.topCount {
            let p = shell.mesh.positions[i], normal = shell.mesh.normals[i], along = Double(shell.mesh.addresses[i].x)
            guard abs(along - elbow) < 0.03 else { continue }
            let world = part.moved(bones.bent(Point3(Double(p.x), Double(p.y), Double(p.z)), along: along))
            let facing = part.applied(to: bones.bent(Direction3(Double(normal.x), Double(normal.y), Double(normal.z)), along: along))
            // Only the side toward the camera, and not its very rim, where a pixel is half the ground.
            guard facing.dot(lens.toward(world)) > 0.5, let seen = lens.seen(world) else { continue }
            XCTAssertTrue(blue(seen.point), "the cuff at along \(along) shows at \(seen.point)")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 20)
    }

    /// Drawn at ten times its written size, the cap is asked for at a step above 1, cut finer than it is at its
    /// written size, and made once however often it is drawn.
    func testAShellDrawnLargeIsCutForThePicture() throws {
        let s = try load("egg-large.liven")
        guard case .shape(let n)? = s.named["egg/cap"] else { return XCTFail("no `egg/cap`") }
        let lens = s.formLens(at: 0)
        let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
        let drawn = try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: lens))
        let step = try XCTUnwrap(drawn.surface).step
        XCTAssertEqual(step, 16, "ten times its written size is the step 16")
        let written = try XCTUnwrap(s.rootedMeshes[n]).mesh.positions.count
        XCTAssertGreaterThan(try XCTUnwrap(drawn.surface).mesh.positions.count, written, "the cap is cut finer for the picture")
        let made = SurfaceCache.shared.made
        let again = try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: lens))
        XCTAssertEqual(SurfaceCache.shared.made, made, "a second drawing at the same step makes nothing")
        XCTAssertEqual(again.surface?.mesh.positions.count, drawn.surface?.mesh.positions.count)
    }

    func testOneWorkerAndManyLoadTheShellAlike() throws {
        for name in ["egg.liven", "arm-curl.liven"] {
            let url = folder.appendingPathComponent(name)
            let one = try Cores.splitting(workers: 1) { try loadDrawing(scene: url) }
            let many = try Cores.splitting(workers: 8, ignoringFloors: true) { try loadDrawing(scene: url) }
            try assertSame(try XCTUnwrap(one as? Scene), try XCTUnwrap(many as? Scene), name, every: 30)
        }
    }
}
