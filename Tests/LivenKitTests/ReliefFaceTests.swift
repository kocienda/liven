import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The face egg (`Fixtures/relief-face/`): a nose and two lips raised from the egg's own surface, and a nose tip grown
/// from the bridge's foot whose shading `meld` blends into the egg's, so its tone crosses the join unbroken.
final class ReliefFaceTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/relief-face")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func testTheNoseAndLipsAreTheEggsOwnSurface() throws {
        let s = try load("face.liven")
        XCTAssertEqual(s.planeNotes, [])
        let egg = try index(s, "relief/egg")
        XCTAssertEqual(try XCTUnwrap(s.rootedMeshes[egg]).loft.spec.reliefs.count, 6)
        XCTAssertNil(s.actors.indices.first { s.named["relief/nose-tip"] == .shape($0) }, "a use with `tip = 0` grows no tip")
        let bare = try XCTUnwrap((s.actors[egg].shape as? MeshShape)?.loft)
        let relieved = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
        func off(_ a: SurfaceAddress) -> Double { simd_dot(relieved.point(at: a).vector - bare.point(at: a).vector, bare.normal(at: a).vector) }
        let ways = bare.tangents(at: SurfaceAddress(0.355, 0))
        XCTAssertGreaterThan(off(SurfaceAddress(0.355 + 1 / ways.perShare, 0)), 2, "the upper lip stands out")
        XCTAssertGreaterThan(off(SurfaceAddress(0.355 - 7 / ways.perShare, 0)), 2, "the lower lip stands out")
        XCTAssertLessThan(off(SurfaceAddress(0.355 - 3 / ways.perShare, 0)), off(SurfaceAddress(0.355 - 7 / ways.perShare, 0)) - 2, "the parting lies below both lips")
    }

    func testAMeldedTipIsPaintedWithTheEggsNormalsAtItsFootAndItsOwnPastTheReach() throws {
        let s = try load("face.liven")
        let tip = try index(s, "melded/nose-tip"), hard = try index(s, "hard/nose-tip")
        let melded = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[tip]).loft), plain = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[hard]).loft)
        let meld = try XCTUnwrap(melded.spec.meld)
        XCTAssertEqual(meld.reach, 6)
        XCTAssertNil(plain.spec.meld, "`meld = 0` melds nothing")
        let host = meld.host.loft
        for around in stride(from: 0.0, to: 360, by: 360 / Double(melded.spec.around)) {
            // At the foot the tip is painted with the egg's own normal where it stands; at its point, with its own.
            let foot = SurfaceAddress(0, around)
            let into = host.normal(at: host.nearestAddress(to: melded.point(at: foot).vector, from: meld.address)).vector
            XCTAssertGreaterThan(simd_dot(melded.paintedNormal(at: foot).vector, into), 0.999, "foot at \(around)°")
            let point = SurfaceAddress(0.9, around)
            XCTAssertGreaterThan(simd_dot(melded.paintedNormal(at: point).vector, plain.paintedNormal(at: point).vector), 0.999, "point at \(around)°")
        }
        // Unmelded, the foot's normal is the tip's own, which faces well away from the egg's at its sides.
        let side = SurfaceAddress(0, 90)
        let egg = host.normal(at: host.nearestAddress(to: plain.point(at: side).vector, from: meld.address)).vector
        XCTAssertLessThan(simd_dot(plain.paintedNormal(at: side).vector, egg), 0.8)
        // Drawn at a size, the tip is sampled again and melded again.
        XCTAssertEqual(try XCTUnwrap(s.sized(tip, step: 2)).loft.spec.meld?.reach, 6)
    }

    /// How often, round the tip of use `use` just above its foot, the tip's pixel is the tone the egg with no tip
    /// (`bare`, the same egg moved across the picture) is painted in at the same place, counting the places that face
    /// the camera, and how many places were counted.
    func footAgreement(_ s: Scene, _ bitmap: LookBitmap, _ use: String, against bare: String) throws -> (share: Double, seen: Int) {
        let n = try index(s, "\(use)/nose-tip"), other = try index(s, "\(bare)/egg")
        let place = try XCTUnwrap(s.formPlaces[n]), otherPlace = try XCTUnwrap(s.formPlaces[other])
        let tip = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[n]).loft)
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let otherPart = try XCTUnwrap(s.skeleton(of: otherPlace.use, at: 0)).worlds[otherPlace.part]
        let forward = try XCTUnwrap(s.camera(at: 0)).axes.forward.vector
        let lens = s.formLens(at: 0)
        func rgb(_ q: CGPoint) -> SIMD3<Double> {
            let i = (Int(q.y) * bitmap.width + Int(q.x)) * 4
            return SIMD3(Double(bitmap.bytes[i]), Double(bitmap.bytes[i + 1]), Double(bitmap.bytes[i + 2]))
        }
        var same = 0, counted = 0
        for around in stride(from: 0.0, to: 360, by: 5) {
            let (p, normal) = tip.pointAndNormal(at: SurfaceAddress(0.05, around))
            guard simd_dot(simd_normalize(part.applied(to: Direction3(normal)).vector), -forward) > 0.3,
                  let a = lens.seen(part.moved(Point3(p)))?.point, let b = lens.seen(otherPart.moved(Point3(p)))?.point else { continue }
            counted += 1
            if simd_distance(rgb(a), rgb(b)) < 12 { same += 1 }
        }
        return (counted > 0 ? Double(same) / Double(counted) : 0, counted)
    }

    /// The tone step crosses a melded foot unbroken: round the tip just above its foot, its pixels are the tone of the
    /// egg's beside them, where the same tip unmelded breaks from them in a hard line.
    func testTheToneStepCrossesAMeldedFootUnbroken() throws {
        let s = try load("face.liven")
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        // Turned a little, where the egg's own tone steps down the side of the nose: in profile the tip's foot stands
        // on the egg's outline, where the egg with no tip shows the ground.
        let melded = try footAgreement(s, bitmap, "melded", against: "relief"), hard = try footAgreement(s, bitmap, "hard", against: "relief")
        XCTAssertGreaterThan(melded.seen, 15)
        XCTAssertEqual(melded.seen, hard.seen)
        XCTAssertGreaterThanOrEqual(melded.share, 0.8, "a melded foot is painted as the egg under it is")
        XCTAssertLessThanOrEqual(hard.share, melded.share - 0.1, "an unmelded foot breaks from the egg under it")
    }

    // MARK: Refusals

    func loadWith(_ extra: String) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("relief-face-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let member = try String(contentsOf: folder.appendingPathComponent("props/relief-face.toml"), encoding: .utf8)
        try (member + "\n" + extra).write(to: dir.appendingPathComponent("props/relief-face.toml"), atomically: true, encoding: .utf8)
        let movie = "size = [400, 400]\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"relief-face\"\nid = \"one\"\nat = [200, 200]\n"
        try movie.write(to: dir.appendingPathComponent("movie.liven"), atomically: true, encoding: .utf8)
        return try loadDrawing(scene: dir.appendingPathComponent("movie.liven")) as! Scene
    }

    func refusal(_ extra: String, _ words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try loadWith(extra), file: file, line: line) { error in
            XCTAssertTrue("\(error)".contains(words), "\(error)", file: file, line: line)
        }
    }

    func testWhatMayNotMeldIsRefused() throws {
        _ = try loadWith("")
        let lofted = "axis = [[0, 0, 0], [0, 0, 10]]\nrings = [{ at = 0, size = [4, 4] }, { at = 1, size = [0, 0] }]\ncolor = \"red\"\n"
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\nover = \"egg\"\naddress = [0.6, 40]\nmeld = -1\n" + lofted, "0 or more")
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\nmeld = 2\n" + lofted, "grows from none")
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\nd = \"M 0 0 L 20 0 L 20 10 Z\"\nthick = 4\nmeld = 2\ncolor = \"red\"\n", "a slab grows from nothing")
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\nover = \"egg\"\naddress = [0.9, 0]\nd = \"M -20 -10 L 20 -10 L 20 10 L -20 10 Z\"\nrise = 3\nmeld = 2\ncolor = \"red\"\n", "comes down to its host by its `edge`")
        let shell = "[[shape]]\nin = \"head\"\nid = \"cap\"\nkind = \"mesh\"\nover = \"egg\"\naddress = [0.9, 0]\nd = \"M -20 -10 L 20 -10 L 20 10 L -20 10 Z\"\nrise = 3\ncolor = \"red\"\n"
        refusal(shell + "[[shape]]\nin = \"head\"\nkind = \"mesh\"\nover = \"cap\"\naddress = [0.9, 0]\nmeld = 2\n" + lofted, "not shaded into it yet")
    }
}
