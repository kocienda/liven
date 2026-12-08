import XCTest
import LivenEngine
@testable import LivenKit

/// A member in depth inside a shot: a movie's own route written in the world stays in the world when a shot's group
/// holds it, and a shot's `floor` and `route` that name its own things, a set's part among them, are read as the
/// shot's names, as a whole-movie one is.
final class ShotDepthTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shot-depth-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/skeleton/props")
        for name in ["room", "skeleton-figure"] {
            try FileManager.default.copyItem(at: fixture.appendingPathComponent("\(name).toml"), to: scratch.appendingPathComponent("props/\(name).toml"))
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        return try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
    }

    let head = """
        size = [1280, 720]
        fps = 30

        [style]
        name = "neomod"

        [light]
        sky = "#b9dfea"

        [camera]
        view = "room.wide"

        """

    /// The room, a route on its floor and the mannequin riding it with its shadow on the floor, each written under
    /// `table`.
    func things(_ table: String) -> String {
        """
        [[\(table)]]
        cast-member = "room"
        id = "room"
        at = [640, 360]

        [[\(table)]]
        kind = "route"
        id = "walk"
        through = [[180, 0, -700], [620, 0, -700], [620, 0, -350]]
        radius = 60

        [[\(table)]]
        cast-member = "skeleton-figure"
        id = "man"
        route = "walk"
        travel = 400
        floor = "room/floor"

        """
    }

    func point(_ s: Scene, _ name: String) throws -> Point3 {
        let x = try XCTUnwrap(s.named[name], "no thing `\(name)`")
        guard case .point3(let px, let py, let pz) = try s.jointValue(Bingo.Read(what: "joint", name: name, copy: nil, offset: 0), x, parent: nil, at: 1) else {
            throw LivenError("`joint('\(name)')` is no point in depth")
        }
        return Point3(px, py, pz)
    }

    func testAWalkerInAShotStandsOnItsRouteInTheWorld() throws {
        let whole = try scene("end = 4\n" + head + things("shape"))
        let shot = try scene(head + "[shot.a]\nkind = \"graphic\"\nlength = 4\n\n" + things("shot.a.shape"))
        let a = try point(whole, "man"), b = try point(shot, "a/man")
        XCTAssertEqual(b.y, 0, accuracy: 1e-6, "the walker's root is on the floor, not the frame's top")
        XCTAssertEqual(a.x, b.x, accuracy: 1e-6)
        XCTAssertEqual(a.z, b.z, accuracy: 1e-6)
        // Its `floor`, a part of the shot's own room, is the shot's room's floor.
        guard case .group(let o) = try XCTUnwrap(shot.contactOwners.first) else { return XCTFail("the walker owns no shadow") }
        let floor = try XCTUnwrap(shot.groups[o].floor)
        XCTAssertEqual(shot.named["a/room/floor"], .shape(floor))
    }
}
