import XCTest
@testable import LivenKit

/// The speed and strike readers given no name: each reads the thing its formula is on, as `jaunt()` and
/// `material('key')` do, so a behavior's formula, which never knows its thing's name, and a shape with no `id` can read
/// their own motion; and each is refused where its formula is on no thing.
final class OwnReadsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-own-reads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String) -> String {
        do {
            _ = try scene(text)
            return ""
        } catch {
            return "\(error)"
        }
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 4\n[style]\nname = \"neomod\"\n"

    /// A disc that crosses on a slant, `id` written or not, turned to its way by `tilt`.
    func turning(id: String?, tilt: String) -> String {
        head + "\n[[shape]]\nkind = \"disc\"\n" + (id.map { "id = \"\($0)\"\n" } ?? "") + "color = \"blue\"\nat = [200, 500]\nsize = 40\n"
            + "move = { at = 1, dur = 1, to = [800, 300], ease = \"in-out-cubic\" }\nframe = { tilt = \"\(tilt)\" }\n"
    }

    func testAShapeWithNoIdReadsItsOwnSpeedAsANamedOneDoes() throws {
        let own = try scene(turning(id: nil, tilt: "= angle(vel())"))
        let named = try scene(turning(id: "d", tilt: "= angle(vel('d'))"))
        let a = own.actors[0], b = named.actors[0]
        var turned = false
        for k in 0..<120 {
            let t = Double(k) / 30
            let p = try XCTUnwrap(own.framePose(a, t)?.0), q = try XCTUnwrap(named.framePose(b, t)?.0)
            XCTAssertEqual(p.tilt, q.tilt, accuracy: 1e-9, "frame \(k)")
            if abs(p.tilt) > 1 { turned = true }
        }
        XCTAssertTrue(turned, "it turns to its way while it moves")
        // It stirs as the named read does: while it moves and a short step after.
        XCTAssertEqual(own.frameKeys, named.frameKeys)
    }

    func testSquashAndImpactWithNoNameReadTheThingTheyAreOn() throws {
        func landing(_ squash: String) -> String {
            head + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 800]\nsize = 40\nmaterial = \"rubber\"\n"
                + "fly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\nframe = { scale = \"= [1 + \(squash), 1 - \(squash)]\" }\n"
        }
        let own = try scene(landing("squash()")), named = try scene(landing("squash('ball')"))
        let a = own.actor(try XCTUnwrap(own.named["ball"])), b = named.actor(try XCTUnwrap(named.named["ball"]))
        for k in 0..<120 {
            let t = Double(k) / 30
            // Before its flight it is not in the frame, in either.
            XCTAssertEqual(own.framePose(a, t)?.0.sx, named.framePose(b, t)?.0.sx, "frame \(k)")
        }
        XCTAssertGreaterThan(try XCTUnwrap(own.framePose(a, 31.0 / 30)?.0).sx, 1, "it flattens as it lands")
        // `impact()` gives what `impact('ball')` gives, read in the ball's own formula.
        let kept = try XCTUnwrap(a.frame["scale"]?.last)
        for t in [0.5, 1.0, 1.2, 3.0] {
            let mine = try own.read(Bingo.Read(what: "impact", name: "", copy: nil, offset: 0), for: kept, reader: a, at: t)
            let its = try own.read(Bingo.Read(what: "impact", name: "ball", copy: nil, offset: 0), for: kept, reader: a, at: t)
            XCTAssertEqual(mine, its, "at \(t)")
        }
    }

    func testAFormulaOnNoThingRefusesTheNoNameForm() {
        // A camera's formula is on no thing.
        let camera = refusal(head + "\n[camera]\nat = [500, 500, 1500]\nlook = [500, 500, 0]\n\n[camera.frame]\nat = \"= [500 + vel()[0], 500, 1500]\"\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 40\n")
        XCTAssertTrue(camera.contains("reads the thing its formula is on"), camera)
        // Nor is a step formula: it reads the step before, from the bake's state.
        let step = refusal(head + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 40\n"
            + "physics = { gravity = [0, 100], state = { h = 0 }, step = { h = \"= vel()[0]\" } }\n")
        XCTAssertTrue(step.contains("reads the thing its formula is on"), step)
        // And the readers of motion over time are a `frame` formula's alone.
        let named = refusal(head + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 40\n"
            + "physics = { gravity = [0, 100], state = { h = 0 }, step = { h = \"= carry('ball')[0]\" } }\n")
        XCTAssertTrue(named.contains("read in a `frame` formula"), named)
    }

    func testANameStillReadsTheThingItNames() throws {
        // Given a name, a reader reads that thing as it always has, whatever its formula is on.
        let text = head + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [200, 500]\nsize = 40\nmaterial = \"rubber\"\n"
            + "move = { at = 1, dur = 1, to = [800, 500], ease = \"linear\" }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - vel('ball')[0] / 1000\" }\n"
        let s = try scene(text)
        let marker = s.actor(try XCTUnwrap(s.named["marker"]))
        XCTAssertEqual(try XCTUnwrap(s.framePose(marker, 1.5)?.0).alpha, 0.4, accuracy: 1e-6)
    }
}
