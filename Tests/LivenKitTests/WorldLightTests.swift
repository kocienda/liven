import XCTest
import LivenEngine
@testable import LivenKit

/// The light in the world: a lit limb on a card takes the light turned into the card's plane, a billboard's as it
/// would flat, a contact shadow lies on its floor's plane, and a cast shade is carried along the light from one
/// plane onto another.
final class WorldLightTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-world-light-\(UUID().uuidString)")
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

    func refusal(_ text: String) -> String {
        do { _ = try scene(text); return "" } catch { return "\(error)" }
    }

    func picture(_ s: Scene) throws -> LookBitmap {
        try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> [UInt8] {
        let i = (y * b.width + x) * 4
        return Array(b.bytes[i..<i + 4])
    }

    func near(_ a: [UInt8], _ hex: String) -> Bool {
        guard let (rgb, _) = Shade.parse(hex) else { return false }
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= 3 }
    }

    func shape(_ s: Scene, _ name: String) throws -> Int {
        guard case .shape(let n)? = s.named[name] else { throw LivenError("no shape \(name)") }
        return n
    }

    /// A 400 by 400 movie in Neomod under a scene's light, with the camera's keys given, or none.
    func head(camera: String? = "", from: String = "[-0.3, 0.15, 0.8]") -> String {
        "size = [400, 400]\n[style]\nname = \"neomod\"\n[light]\nsky = \"#b9dfea\"\nfrom = \(from)\n" + (camera.map { "[camera]\n\($0)\n" } ?? "")
    }

    func limb(_ keys: String) -> String {
        "[[shape]]\nkind = \"limb\"\nid = \"arm\"\nfrom = [150, 200]\nto = [250, 200]\nwidth = 40\ncolor = \"red\"\nlit = 0.64\n\(keys)\n"
    }

    func testALimbOnAWallIsLitFromTheWorld() throws {
        // A left wall faces right: the light from the upper left and toward the viewer, read across the wall, comes
        // from its far side, so the side away from it is the wall's near side, much more than flat.
        let wall = try scene(head() + limb("plane = \"right\"\ndepth = 200"))
        let a = try shape(wall, "arm")
        let turned = try XCTUnwrap(wall.frameAway(wall.actors[a], at: 0))
        let k = (0.8 * 0.8 + 0.15 * 0.15).squareRoot()
        XCTAssertEqual(turned.dx, 0.8 / k, accuracy: 1e-9)
        XCTAssertEqual(turned.dy, 0.15 / k, accuracy: 1e-9)
        // With no standing it is as a flat movie has it.
        let flat = try scene(head() + limb(""))
        let plain = try XCTUnwrap(flat.frameAway(flat.actors[try shape(flat, "arm")], at: 0))
        XCTAssertEqual(plain.dx, 0.894427, accuracy: 1e-6)
        XCTAssertEqual(plain.dy, 0.447214, accuracy: 1e-6)
        // And the same wall seen by no camera is flat.
        let unseen = try scene(head(camera: nil) + limb("plane = \"right\"\ndepth = 200"))
        let unturned = try XCTUnwrap(unseen.frameAway(unseen.actors[try shape(unseen, "arm")], at: 0))
        XCTAssertEqual(unturned.dx, 0.894427, accuracy: 1e-6)
    }

    func testABillboardsLimbIsLitAsFlat() throws {
        let figure = "[group.man]\nat = [200, 200]\nstand = \"billboard\"\ndepth = 100\n"
        let arm = "[[shape]]\nkind = \"limb\"\nid = \"arm\"\nin = \"man\"\nfrom = [-50, 0]\nto = [50, 20]\nwidth = 40\ncolor = \"red\"\nlit = 0.64\n"
        var aways: [CGVector] = []
        for camera in ["at = [-300, 200, 600]", "at = [700, 300, 500]"] {
            let s = try scene(head(camera: camera) + figure + arm)
            let n = try shape(s, "arm")
            let (p, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
            aways.append(try XCTUnwrap(s.away(s.actors[n], p, at: 0)))
        }
        XCTAssertEqual(aways[0].dx, aways[1].dx, accuracy: 1e-12)
        XCTAssertEqual(aways[0].dy, aways[1].dy, accuracy: 1e-12)
        let flat = try scene(head() + "[group.man]\nat = [200, 200]\n" + arm)
        let n = try shape(flat, "arm")
        let (p, _) = try XCTUnwrap(flat.framePose(flat.actors[n], 0))
        let plain = try XCTUnwrap(flat.away(flat.actors[n], p, at: 0))
        XCTAssertEqual(aways[0].dx, plain.dx, accuracy: 1e-12)
        XCTAssertEqual(aways[0].dy, plain.dy, accuracy: 1e-12)
    }

    func testAContactShadowLiesOnTheFloor() throws {
        // A floor laid flat through the frame's bottom edge, and a figure standing 100 back on it, its foot at the
        // floor's height, seen from above.
        let back = 400 * 50.0 / 36
        let floor = "[[shape]]\nkind = \"rect\"\nid = \"floor\"\nradius = 0\nat = [200, 400]\nsize = [400, 400]\ncolor = \"#e0b07a\"\nplane = \"up\"\n"
        let figure = "[group.man]\nat = [200, 300]\nstand = \"billboard\"\ndepth = 100\nfloor = \"floor\"\n"
            + "[[shape]]\nkind = \"rect\"\nid = \"body\"\nin = \"man\"\nradius = 0\nat = [0, 0]\nsize = [60, 200]\ncolor = \"red\"\n"
        let s = try scene(head(camera: "at = [200, 400, \(back)]") + floor + figure)
        let f = try shape(s, "floor")
        let man = try XCTUnwrap(s.groups.firstIndex { $0.name == "man" })
        let c = try XCTUnwrap(s.contact(.group(man), at: 0))
        XCTAssertEqual(c.on, f)
        // The foot stands at the world's (200, 0, −100); on the floor, laid up about (200, 400), that is (200, 300).
        let box = c.path.boundingBoxOfPath
        XCTAssertEqual(box.midY, 300, accuracy: 0.5)
        XCTAssertGreaterThan(box.midX, 200, "it leans away from the light")
        let plan = try s.plan(at: 0, scale: 1, ground: true)
        let item = try XCTUnwrap(plan.items.first { if case .contact = $0.source { return true } else { return false } })
        XCTAssertEqual(item.plane, s.plane(of: .shape(f)))
        // Its middle's near half, painted where the camera sees that place on the floor.
        let camera = try XCTUnwrap(s.camera(at: 0))
        let spot = s.toWorld(.shape(f), at: 0).moved(Point3(box.midX, box.midY + box.height * 0.3, 0))
        let clip = try XCTUnwrap(camera.clip(aspect: 1).applied(to: spot))
        let x = Int(((clip.x + 1) / 2 * 400).rounded()), y = Int(((1 - clip.y) / 2 * 400).rounded())
        let shade = try Shade.of("#e0b07a", depth: 1, style: s.env.style)
        XCTAssertTrue(near(pixel(try picture(s), x, y), shade), "the shadow at (\(x), \(y))")
    }

    /// A wall 200 back across the frame, and a card 100 back in front of it, with the card's shade cast on it.
    func room(from: String) -> String {
        head(from: from) + "[group.room]\nat = [0, 0]\ndepth = 200\n"
            + "[[shape]]\nkind = \"rect\"\nid = \"wall\"\nin = \"room\"\nradius = 0\nshadow = false\nat = [200, 200]\nsize = [400, 400]\ncolor = \"cream\"\n"
            + "[[shape]]\nkind = \"rect\"\nid = \"card\"\nradius = 0\nshadow = false\nat = [200, 200]\nsize = [60, 60]\ncolor = \"red\"\ndepth = 100\n"
            + "[[shape]]\nkind = \"path\"\nid = \"shade\"\nin = \"room\"\ncast = \"card\"\nonto = \"wall\"\nreach = 8\nshadow = false\n"
    }

    func testACastShadeIsCarriedAlongTheLight() throws {
        // From the upper left: 100 between them, at the light's slope of 0.3 and 0.15 across to 0.8 toward the
        // viewer, down 18.75 and right 37.5 on the wall.
        let s = try scene(room(from: "[-0.3, 0.15, 0.8]"))
        let (path, _) = try XCTUnwrap(s.frameOutline(try shape(s, "shade"), 0))
        let box = path.boundingBoxOfPath
        XCTAssertEqual(box.midX, 237.5, accuracy: 1)
        XCTAssertEqual(box.midY, 218.75, accuracy: 1)
        XCTAssertEqual(box.width, 60, accuracy: 1)
        XCTAssertEqual(box.height, 60, accuracy: 1)
        // A light along the wall casts nothing on it.
        let along = try scene(room(from: "[1, 0, 0]"))
        XCTAssertNil(along.frameOutline(try shape(along, "shade"), 0))
        // A cast shade must stand on its receiver's plane.
        let outside = room(from: "[-0.3, 0.15, 0.8]").replacingOccurrences(of: "id = \"shade\"\nin = \"room\"\n", with: "id = \"shade\"\n")
        XCTAssertTrue(refusal(outside).contains("write the cast shade in the group its receiver is in"), refusal(outside))
    }

    func testOnOnePlaneBothAreTodays() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let docs = try String(contentsOf: package.appendingPathComponent("docs/liven.md"), encoding: .utf8)
        let section = try XCTUnwrap(docs.range(of: "#### A scene, worked"))
        let open = try XCTUnwrap(docs.range(of: "```toml\n", range: section.upperBound..<docs.endIndex))
        let close = try XCTUnwrap(docs.range(of: "\n```", range: open.upperBound..<docs.endIndex))
        let worked = String(docs[open.upperBound..<close.lowerBound]) + "\n"
        let flat = try scene(worked), seen = try scene(worked + "\n[camera]\n")
        XCTAssertNotNil(seen.camera(at: 0))
        let result = LookComparison.compare(try picture(flat), try picture(seen))
        XCTAssertTrue(result.passes, "\(result)")
    }
}
