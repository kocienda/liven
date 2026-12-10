import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A mesh whose axis names parts (`Fixtures/bend/`): what it refuses, its picture at rest the same as the axis written
/// in numbers, a curl with no gap at a joint, and a load that lofts it once.
final class BentMeshTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/bend")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    // MARK: What it refuses

    /// The arm's three parts and then `shapes`.
    func member(_ shapes: String) -> String {
        """
        [group.upper]
        joint = [0, 0, 0]

        [group.lower]
        in = "upper"
        joint = [0, 90, 0]

        [group.hand]
        in = "lower"
        joint = [0, 180, 0]

        [group.side]
        in = "upper"
        joint = [30, 90, 0]

        [group.knuckle]
        in = "hand"
        joint = [0, 180, 0]

        """ + shapes
    }

    /// A mesh in `part` along `axis`, with `more` lines after it.
    func arm(in part: String = "upper", axis: String, _ more: String = "") -> String {
        "[[shape]]\nin = \"\(part)\"\nid = \"arm\"\nkind = \"mesh\"\naxis = \(axis)\nrings = [{ at = 0, size = [40, 40] }, { at = 1, size = [40, 40] }]\n" + more
    }

    func scene(member: String) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bend-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: dir.appendingPathComponent("props/bent.toml"), atomically: true, encoding: .utf8)
        let url = dir.appendingPathComponent("bent.liven")
        try "size = [300, 400]\nfps = 2\nend = 1\n\n[camera]\n\n[[shape]]\ncast-member = \"bent\"\nat = [150, 300]\n".write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func assertRefused(_ member: String, says words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            XCTAssertTrue("\(error)".contains(words), "\(error)", file: file, line: line)
        }
    }

    func testWhatAMeshThroughPartsRefuses() throws {
        XCTAssertNoThrow(try scene(member: member(arm(axis: "[\"upper\", \"lower\", \"hand\", [0, 230, 0]]"))))
        assertRefused(member(arm(axis: "[\"upper\", \"elbow\"]")),
                      says: ".axis[1]` names `elbow`, which is no part of its member: its parts are `upper`, `lower`, `side`, `hand`, `knuckle`")
        assertRefused(member(arm(axis: "[\"upper\", \"lower\", \"side\"]")),
                      says: ".axis[2]` names `side`, which does not hang below `lower`: an axis through parts runs down one chain, here `upper` → `lower`")
        assertRefused(member(arm(axis: "[\"hand\", \"lower\"]")),
                      says: ".axis[1]` names `lower`, which does not hang below `hand`: an axis through parts runs down one chain, here `upper` → `hand`")
        assertRefused(member(arm(in: "lower", axis: "[\"upper\", \"hand\"]")),
                      says: ".axis[0]` names `upper`, which is neither the mesh's own part `lower` nor below it")
        assertRefused(member(arm(axis: "[\"upper\", [0, 50, 0], \"hand\"]")),
                      says: ".axis[1]`: an axis through parts runs from joint to joint, and three numbers stand only before the first part's name or after the last")
        assertRefused(member(arm(axis: "[" + (0 ..< 17).map { "\"p\($0)\"" }.joined(separator: ", ") + "]")),
                      says: "names 17 parts, and a mesh bends through at most 16: a longer one is two meshes that meet at a shared joint")
        assertRefused(member(arm(axis: "[\"hand\", \"knuckle\", [0, 230, 0]]")),
                      says: ".axis[1]` names `knuckle`, whose joint stands where `hand`'s does: a bend needs a stretch between two joints")
        assertRefused(member(arm(axis: "[\"upper\", \"lower\"]", "blend = 0\n")),
                      says: "is how much of the stretch to either side of a joint its turn is spread over, more than 0 and at most 1")
        assertRefused(member(arm(axis: "[[0, 0, 0], [0, 90, 0]]", "blend = 0.5\n")),
                      says: "`blend` spreads the turn of a mesh bent through parts at each joint, and this axis names no part")
        assertRefused(member(arm(axis: "[\"upper\", \"lower\"]", "frame.at = \"[0, 0]\"\n")), says: "so its `frame` takes color, opacity, z")
        // A lock rides its host whole, so its own axis names no part.
        let lock = "\n[[shape]]\nin = \"upper\"\nkind = \"mesh\"\nover = \"arm\"\naddress = [0.5, 0]\naxis = [[0, 0, 0], \"lower\"]\nrings = [{ at = 0, size = [5, 5] }, { at = 1, size = [5, 5] }]\n"
        assertRefused(member(arm(axis: "[\"upper\", \"lower\"]") + lock),
                      says: "a mesh grown from another rides its host whole, so its axis names no part")
        // A lock grows from a mesh through parts, at rest where its host was lofted.
        let horn = "\n[[shape]]\nin = \"upper\"\nkind = \"mesh\"\nover = \"arm\"\naddress = [0.5, 0]\naxis = [[0, 0, 0], [0, 0, 20]]\nrings = [{ at = 0, size = [5, 5] }, { at = 1, size = [0, 0] }]\n"
        XCTAssertNoThrow(try scene(member: member(arm(axis: "[\"upper\", \"lower\"]") + horn)))
    }

    // MARK: At rest

    /// At rest, the arm lofted through its parts is the arm written in numbers: one surface, painted by the plain
    /// path, byte for byte.
    func testAtRestItPaintsAsTheAxisWrittenInNumbers() throws {
        let bent = try load("rest.liven"), numbers = try load("rest-numbers.liven")
        let n = try XCTUnwrap(bent.actors.indices.first { bent.actors[$0].shape is MeshShape })
        let rooted = try XCTUnwrap(bent.rootedMeshes[n])
        let bones = try XCTUnwrap(rooted.bent)
        XCTAssertEqual(bones.parts.count, 3)
        XCTAssertEqual(bones.alongs[0], 10.0 / 240, accuracy: 1e-9)
        XCTAssertEqual(bones.alongs[1], 100.0 / 240, accuracy: 1e-9)
        XCTAssertEqual(bones.alongs[2], 190.0 / 240, accuracy: 1e-9)
        let place = try XCTUnwrap(bent.formPlaces[n])
        let pose = try XCTUnwrap(bent.skeleton(of: place.use, at: 0))
        XCTAssertEqual(Scene.surfaceBones(rooted, pose: pose)?.atRest, true)
        let m = try XCTUnwrap(numbers.actors.indices.first { numbers.actors[$0].shape is MeshShape })
        XCTAssertEqual(rooted.loft.spec, try XCTUnwrap((numbers.actors[m].shape as? MeshShape)?.loft).spec, "one spec, so one surface")
        let a = try LookBitmap(try bent.image(at: 0, scale: 1, ground: true))
        let b = try LookBitmap(try numbers.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(a.bytes, b.bytes)
    }

    // MARK: Curled

    /// Whether the picture is the arm's red at `p`.
    func red(_ bitmap: LookBitmap, _ p: CGPoint) -> Bool {
        let i = (Int(p.y.rounded(.down)) * bitmap.width + Int(p.x.rounded(.down))) * 4
        return Int(bitmap.bytes[i]) > Int(bitmap.bytes[i + 1]) + 60
    }

    /// Curled at the elbow by 80° and at the wrist by 70°: every vertex of the bent surface near each joint that faces
    /// the camera is painted, so the bend leaves no gap; the tip stands where the hand puts it; and the arm curls
    /// toward -x as its parts turn.
    func testACurledPoseLeavesNoGapAtAJoint() throws {
        let s = try load("curl.liven")
        let t = 1.5
        guard case .group(let left)? = s.named["left"] else { return XCTFail("no use `left`") }
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape && s.formPlaces[$0]?.use == left })
        let place = try XCTUnwrap(s.formPlaces[n])
        let rooted = try XCTUnwrap(s.rootedMeshes[n])
        let bent = try XCTUnwrap(rooted.bent)
        let pose = try XCTUnwrap(s.skeleton(of: place.use, at: t))
        let bones = try XCTUnwrap(Scene.surfaceBones(rooted, pose: pose))
        XCTAssertFalse(bones.atRest)
        let part = pose.worlds[place.part], lens = s.formLens(at: t)
        let bitmap = try LookBitmap(try s.image(at: t, scale: 1, ground: true))
        var checked = 0
        for (p, (address, normal)) in zip(rooted.mesh.positions, zip(rooted.mesh.addresses, rooted.mesh.normals)) {
            let along = Double(address.x)
            guard bent.alongs[1 ... 2].contains(where: { abs($0 - along) < 0.04 }) else { continue }
            let rest = Point3(Double(p.x), Double(p.y), Double(p.z))
            let world = part.moved(bones.bent(rest, along: along))
            let facing = part.applied(to: bones.bent(Direction3(Double(normal.x), Double(normal.y), Double(normal.z)), along: along))
            // Only the side toward the camera, and not its very rim, where a pixel is half the ground.
            guard facing.dot(lens.toward(world)) > 0.5, let seen = lens.seen(world) else { continue }
            XCTAssertTrue(red(bitmap, seen.point), "the bent surface at along \(along) shows at \(seen.point)")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 20)
        // The tip, past the hand's joint, stands where the hand's part carries it, and the arm curls toward -x.
        let tip = part.moved(bones.bent(Point3(0, 230, 0), along: 1))
        let hand = pose.worlds[bent.parts[2]].moved(Point3(0, 50, 0))
        XCTAssertLessThan(tip.distance(to: hand), 1e-6)
        let shoulder = part.moved(.origin)
        XCTAssertLessThan(tip.x, shoulder.x - 60)
    }

    /// Two uses of the arm and every frame they curl through loft it once: a second load and its frames ask the cache
    /// for nothing new, since bending moves nothing on the CPU.
    func testALoadLoftsItOnce() throws {
        let before = SurfaceCache.shared.made
        let s = try load("curl.liven")
        XCTAssertLessThanOrEqual(SurfaceCache.shared.made - before, 1, "two uses of the arm loft one surface")
        let warm = SurfaceCache.shared.made
        let again = try load("curl.liven")
        for f in stride(from: 0, to: again.frames, by: 4) { _ = try again.plan(at: Double(f) / again.env.fps, scale: 1, ground: true) }
        XCTAssertEqual(SurfaceCache.shared.made, warm, "a second load and the frames it curls through loft nothing")
        let arms = s.actors.indices.filter { s.actors[$0].shape is MeshShape }
        XCTAssertEqual(arms.count, 2)
        XCTAssertTrue(s.rootedMeshes[arms[0]]!.mesh.positions == s.rootedMeshes[arms[1]]!.mesh.positions, "both uses share the one surface")
    }
}
