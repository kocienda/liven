import XCTest
import LivenEngine
@testable import LivenKit

/// The layout under a camera: each outline says how the camera sees its plane, so its corners are where the
/// picture shows them, a point is inside it where the picture shows it, and a point of the picture goes back to
/// the thing's plane, where an edit is written.
final class LayoutUnderCameraTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-layout-camera-\(UUID().uuidString)")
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

    /// A 400 by 400 movie in Neomod under a camera with the keys given.
    func head(_ camera: String?) -> String {
        "size = [400, 400]\nend = 3\n[style]\nname = \"neomod\"\n" + (camera.map { "[camera]\n\($0)\n" } ?? "")
    }

    /// A rect with square corners and no shadow.
    func rect(_ id: String, at: [Double], size: [Double], _ keys: String = "") -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\nat = [\(at[0]), \(at[1])]\nsize = [\(size[0]), \(size[1])]\ncolor = \"red\"\nradius = 0\nshadow = false\n\(keys)\n"
    }

    /// The outline of the movie's last shape at `t`.
    func outline(_ s: Scene, _ t: Double = 0) throws -> SceneLayout.Outline {
        try XCTUnwrap(s.layout(at: t).items.last?.outline)
    }

    /// Each way a thing stands, with a camera that sees its front from off its axis: the five planes, a billboard
    /// and a held thing under a rolled camera.
    var stands: [(name: String, camera: String, keys: String)] {
        [
            ("front", "at = [260, 290, 520]", "plane = \"front\"\ndepth = 100"),
            ("up", "at = [250, 330, 520]", "plane = \"up\"\ndepth = 100"),
            ("down", "at = [250, 60, 520]", "plane = \"down\"\ndepth = 100"),
            ("left", "at = [40, 260, 520]", "plane = \"left\"\ndepth = 100"),
            ("right", "at = [350, 260, 520]", "plane = \"right\"\ndepth = 100"),
            ("billboard", "at = [380, 240, 480]", "stand = \"billboard\"\ndepth = 150"),
            ("held", "at = [330, 280, 520]\nroll = 20", "stand = \"held\"\ndepth = 150"),
        ]
    }

    func testCornersAreWhereThePictureShowsThem() throws {
        let k = 4.0
        for stand in stands {
            let s = try scene(head(stand.camera) + rect("card", at: [200, 200], size: [120, 80], stand.keys))
            let corners = try outline(s).corners
            // The painted quad: every pixel that is not the ground's, at four pixels a unit of the frame.
            let p = try LookBitmap(try s.image(at: 0, scale: k, ground: true))
            let ground = Array(p.bytes[0..<3])
            var painted: [(x: Double, y: Double)] = []
            for y in 0..<p.height {
                for x in 0..<p.width {
                    let i = (y * p.width + x) * 4
                    if (0..<3).contains(where: { abs(Int(p.bytes[i + $0]) - Int(ground[$0])) > 6 }) {
                        painted.append(((Double(x) + 0.5) / k, (Double(y) + 0.5) / k))
                    }
                }
            }
            XCTAssertFalse(painted.isEmpty, stand.name)
            let mid = (x: corners.map(\.x).reduce(0, +) / 4, y: corners.map(\.y).reduce(0, +) / 4)
            for (i, c) in corners.enumerated() {
                // The corner is the painted point farthest along the direction between its two edges' outward
                // normals.
                let a = corners[(i + 3) % 4], b = corners[(i + 1) % 4]
                func outward(_ from: (x: Double, y: Double), _ to: (x: Double, y: Double)) -> (x: Double, y: Double) {
                    let ex = to.x - from.x, ey = to.y - from.y, l = hypot(ex, ey)
                    var n = (x: ey / l, y: -ex / l)
                    if n.x * (from.x - mid.x) + n.y * (from.y - mid.y) < 0 { n = (-n.x, -n.y) }
                    return n
                }
                let n1 = outward(a, c), n2 = outward(c, b)
                let d = (x: n1.x + n2.x, y: n1.y + n2.y)
                let found = try XCTUnwrap(painted.max { $0.x * d.x + $0.y * d.y < $1.x * d.x + $1.y * d.y })
                XCTAssertLessThanOrEqual(hypot(found.x - c.x, found.y - c.y), 0.5, "\(stand.name) corner \(i): layout \(c), painted \(found)")
            }
        }
    }

    func testContainsFollowsTheSeenQuad() throws {
        let s = try scene(head("at = [350, 260, 520]") + rect("wall", at: [200, 200], size: [200, 100], "plane = \"right\""))
        let o = try outline(s)
        var flat = o
        flat.seen = nil
        func inward(_ c: (x: Double, y: Double), of all: [(x: Double, y: Double)]) -> (x: Double, y: Double) {
            let m = (x: all.map(\.x).reduce(0, +) / 4, y: all.map(\.y).reduce(0, +) / 4)
            let l = hypot(m.x - c.x, m.y - c.y)
            return (c.x + (m.x - c.x) / l * 3, c.y + (m.y - c.y) / l * 3)
        }
        // A point inside the flat rect that the picture shows no wall at.
        let flatOnly = o.planeCorners.map { inward($0, of: o.planeCorners) }.filter { !o.contains(x: $0.x, y: $0.y) }
        XCTAssertFalse(flatOnly.isEmpty)
        for q in flatOnly { XCTAssertTrue(flat.contains(x: q.x, y: q.y)) }
        // And one inside the seen quad that is outside the flat rect.
        let inside = o.corners.map { inward($0, of: o.corners) }
        for q in inside { XCTAssertTrue(o.contains(x: q.x, y: q.y), "\(q)") }
        XCTAssertTrue(inside.contains { !flat.contains(x: $0.x, y: $0.y) })
        // Picking goes by the picture: the wall is hit where it is seen.
        let layout = s.layout(at: 0)
        let hit = inside[0]
        XCTAssertTrue(layout.items.contains { $0.outline?.contains(x: hit.x, y: hit.y) == true })
    }

    func testInPlaneUndoesSeen() throws {
        for stand in stands {
            let s = try scene(head(stand.camera) + rect("card", at: [200, 200], size: [120, 80], stand.keys))
            let o = try outline(s)
            let camera = try XCTUnwrap(s.camera(at: 0))
            XCTAssertEqual(s.layout(at: 0).camera, camera)
            // The plane in the world, by its standing: what the camera's ray is met with.
            let world = s.toWorld(.shape(0), at: 0)
            let origin = try XCTUnwrap(world.applied(to: Point3(0, 0, 0)))
            let plane = try XCTUnwrap(Plane(through: origin, normal: world.applied(to: Direction3(0, 0, 1))))
            let back = try XCTUnwrap(world.inverse)
            for q in o.planeCorners + [(o.x, o.y), (o.x + 17, o.y - 9)] {
                let shown = o.onPicture(x: q.x, y: q.y)
                let again = try XCTUnwrap(o.inPlane(x: shown.x, y: shown.y), stand.name)
                XCTAssertEqual(again.x, q.x, accuracy: 1e-6, stand.name)
                XCTAssertEqual(again.y, q.y, accuracy: 1e-6, stand.name)
                // The same point by the camera's ray through the picture's point.
                let ray = try XCTUnwrap(camera.ray(throughClipX: shown.x / 200 - 1, y: 1 - shown.y / 200, aspect: 1))
                let met = try XCTUnwrap(ray.meeting(plane), stand.name)
                let onPlane = try XCTUnwrap(back.applied(to: met))
                XCTAssertEqual(onPlane.x, q.x, accuracy: 1e-6, stand.name)
                XCTAssertEqual(onPlane.y, q.y, accuracy: 1e-6, stand.name)
            }
        }
        // A floor through the frame's foot, seen by a level camera: the horizon is the picture's middle row, and a
        // ray through a point above it never meets the floor.
        let s = try scene(head("at = [200, 300, 520]\nlook = [200, 300, 0]") + rect("floor", at: [200, 400], size: [400, 400], "plane = \"up\""))
        let floor = try outline(s)
        XCTAssertNil(floor.inPlane(x: 200, y: 100))
        XCTAssertNotNil(floor.inPlane(x: 200, y: 300))
        XCTAssertFalse(floor.contains(x: 200, y: 100))
    }

    func testADragReadsThePlaneAtMovesIn() throws {
        // A wall turned by its own `plane`: its `at` is written on the picture plane's side of things, at its
        // depth, so a drag is read there, and the wall moved by what the drag reads stands under the pointer.
        let camera = "at = [350, 260, 520]"
        let s = try scene(head(camera) + rect("wall", at: [200, 200], size: [200, 100], "plane = \"right\"\ndepth = 80"))
        let o = try outline(s)
        XCTAssertNotEqual(o.seen, o.moves)
        let from = o.onPicture(x: o.x, y: o.y)
        let pointer = (x: from.x + 40, y: from.y - 25)
        let a = try XCTUnwrap(o.inMovePlane(x: from.x, y: from.y)), b = try XCTUnwrap(o.inMovePlane(x: pointer.x, y: pointer.y))
        XCTAssertEqual(a.x, 200, accuracy: 1e-6)
        XCTAssertEqual(a.y, 200, accuracy: 1e-6)
        let moved = try scene(head(camera) + rect("wall", at: [200 + b.x - a.x, 200 + b.y - a.y], size: [200, 100], "plane = \"right\"\ndepth = 80"))
        let now = try outline(moved)
        let center = now.onPicture(x: now.x, y: now.y)
        XCTAssertEqual(center.x, pointer.x, accuracy: 1e-6)
        XCTAssertEqual(center.y, pointer.y, accuracy: 1e-6)
        // A thing on a plane of a group's is moved in that plane: the two are one.
        let room = try scene(head(camera) + "[group.side]\nat = [200, 200]\nplane = \"right\"\n" + rect("picture", at: [20, 0], size: [60, 40], "in = \"side\""))
        let inRoom = try outline(room)
        XCTAssertEqual(inRoom.seen, inRoom.moves)
        // A wall taken up by a poster on it, far from the wall's own `at`: the drag is read through the point
        // taken up, so the poster stays under the pointer.
        func wall(_ at: [Double]) -> String {
            "[group.wall]\nat = [\(at[0]), \(at[1])]\nplane = \"left\"\n" + rect("back", at: [0, 0], size: [300, 240], "in = \"wall\"") + rect("poster", at: [-110, -40], size: [60, 40], "in = \"wall\"")
        }
        let eye = "at = [-150, 300, 560]"
        let first = try scene(head(eye) + wall([300, 200])).layout(at: 0)
        let poster = try XCTUnwrap(first.items.last?.outline), group = try XCTUnwrap(first.items.first?.outline)
        let grab = poster.onPicture(x: poster.x, y: poster.y), drop = (x: grab.x + 35, y: grab.y + 20)
        let taken = group.taken(x: grab.x, y: grab.y, on: poster)
        let was = try XCTUnwrap(taken.inMovePlane(x: grab.x, y: grab.y)), to = try XCTUnwrap(taken.inMovePlane(x: drop.x, y: drop.y))
        let second = try scene(head(eye) + wall([300 + to.x - was.x, 200 + to.y - was.y])).layout(at: 0)
        let landed = try XCTUnwrap(second.items.last?.outline)
        let seenAt = landed.onPicture(x: landed.x, y: landed.y)
        XCTAssertEqual(seenAt.x, drop.x, accuracy: 1e-4)
        XCTAssertEqual(seenAt.y, drop.y, accuracy: 1e-4)
        // Read through the wall's own `at`, the same drag leaves the poster off the pointer.
        let plain = try XCTUnwrap(group.inMovePlane(x: drop.x, y: drop.y)), start = try XCTUnwrap(group.inMovePlane(x: grab.x, y: grab.y))
        XCTAssertGreaterThan(hypot(plain.x - start.x - (to.x - was.x), plain.y - start.y - (to.y - was.y)), 1)
    }

    func testAGroupsOutlineHoldsWhatIsSeenOfIt() throws {
        // A room with a floor turned by its own plane: the room's outline, on the room's plane, holds every corner
        // the picture shows of the floor.
        let s = try scene(head("at = [250, 330, 520]") + "[group.room]\nat = [0, 0]\ndepth = 50\n"
            + rect("back", at: [200, 200], size: [200, 120], "in = \"room\"") + rect("floor", at: [200, 260], size: [200, 160], "in = \"room\"\nplane = \"up\""))
        let layout = s.layout(at: 0)
        let room = try XCTUnwrap(layout.items.first { if case .group = $0.kind { return true } else { return false } }?.outline)
        let floor = try XCTUnwrap(layout.items.last?.outline)
        var grown = room
        grown.w += 0.01
        grown.h += 0.01
        for c in floor.corners { XCTAssertTrue(grown.contains(x: c.x, y: c.y), "\(c)") }
    }

    func testGuidesAreWhereThePictureShowsThem() throws {
        let path = "[[shape]]\nkind = \"path\"\nid = \"p\"\nat = [200, 200]\nsize = [100, 100]\nd = \"M 0 0 L 100 0 L 100 100 Z\"\nstroke = \"red\"\nplane = \"right\"\ndepth = 60\n"
        let s = try scene(head("at = [350, 260, 520]") + path)
        let o = try outline(s)
        let place = try XCTUnwrap(s.pathPlace(try XCTUnwrap(s.actors[0].address), at: 0))
        let flat = Guides.points(place.data, place.transform)[0]
        let shown = try XCTUnwrap(s.guides(at: 0).paths.first).subpaths[0]
        XCTAssertEqual(flat.count, shown.count)
        for (a, b) in zip(flat, shown) {
            let want = o.onPicture(x: Double(a.anchor.x), y: Double(a.anchor.y))
            XCTAssertEqual(Double(b.anchor.x), want.x, accuracy: 1e-9)
            XCTAssertEqual(Double(b.anchor.y), want.y, accuracy: 1e-9)
        }
        XCTAssertNotEqual(flat.map(\.anchor), shown.map(\.anchor))
    }

    func testAFlatLayoutIsUnchanged() throws {
        let s = try scene(head(nil) + "[group.g]\nat = [50, 50]\n" + rect("a", at: [100, 100], size: [80, 40], "in = \"g\"\ntilt = 20") + rect("b", at: [300, 200], size: [60, 60]))
        let layout = s.layout(at: 0)
        XCTAssertNil(layout.camera)
        XCTAssertNil(layout.seen)
        for item in layout.items {
            let o = try XCTUnwrap(item.outline)
            XCTAssertNil(o.seen)
            XCTAssertNil(o.moves)
            for (a, b) in zip(o.corners, o.planeCorners) { XCTAssertTrue(a == b) }
            let back = try XCTUnwrap(o.inPlane(x: 12, y: 34))
            XCTAssertTrue(back == (12, 34))
        }
        let p = try XCTUnwrap(layout.inPlane(x: 5, y: 6))
        XCTAssertTrue(p == (5, 6))
    }
}
