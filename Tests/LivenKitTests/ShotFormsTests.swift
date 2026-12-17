import XCTest
import CoreGraphics
@testable import LivenKit

/// A picture builds only the forms it draws: in a movie with shots, a picture of one shot lofts, sizes and sorts none
/// of another shot's meshes, and is the picture it was before, whatever was drawn first.
final class ShotFormsTests: XCTestCase {
    let props = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/mesh/props")

    /// Four eggs a shot, seven forms each, so a picture's first order makes its forms across the cores
    /// (`Scene.warmFloor`). Shot `two` holds nothing where `empty` says so.
    func movie(empty: Bool) -> String {
        func eggs(_ shot: String, turned: Int) -> String {
            (0..<4).map { k in
                """

                  [[shot.\(shot).shape]]
                  cast-member = "egg"
                  id = "egg-\(k)"
                  at = [\(150 + 260 * k), 210]
                  turn = [0, \(turned + 45 * k), 0]
                """
            }.joined(separator: "\n")
        }
        return """
        size = [1100, 420]
        fps = 10

        [style]
        name = "neomod"

        [light]
        sky = "#d9cdb4"
        from = [-1, 0.3, 0.4]

        [camera]

        [shots]

        [shot.one]
        kind = "graphic"
        length = 1
        \(eggs("one", turned: 0))

        [shot.two]
        kind = "graphic"
        length = 1
        \(empty ? "" : eggs("two", turned: 20))
        """
    }

    func load(empty: Bool) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("shot-forms-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.copyItem(at: props.appendingPathComponent("egg.toml"), to: folder.appendingPathComponent("props/egg.toml"))
        let url = folder.appendingPathComponent("shots.liven")
        try movie(empty: empty).write(to: url, atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    func pixels(_ s: Scene, at t: Double) throws -> Data {
        try XCTUnwrap(try s.image(at: t, scale: 1, ground: true).dataProvider?.data) as Data
    }

    func testAPictureOfOneShotBuildsNoOtherShotsMeshes() throws {
        let s = try load(empty: false)
        let shots = try XCTUnwrap(s.env.shots)
        let one = shots.shot(at: 0.5), two = shots.shot(at: 1.5)
        XCTAssertNotEqual(one, two)
        let meshes = s.actors.indices.filter { s.actors[$0].shape is MeshShape }
        let ofOne = Set(meshes.filter { s.shotOf[$0] == one }), ofTwo = Set(meshes.filter { s.shotOf[$0] == two })
        XCTAssertEqual(ofOne.count, 16)
        XCTAssertEqual(ofTwo.count, 16)

        let first = try pixels(s, at: 0.5)
        let sized = s.sizedKept.shapes
        XCTAssertEqual(sized.intersection(ofTwo), [], "a picture of shot one sizes none of shot two's meshes")
        XCTAssertEqual(sized.intersection(ofOne), ofOne, "and sizes every mesh of its own")

        // The same picture whether shot two was drawn first, and with shot two holding nothing at all.
        let other = try load(empty: false)
        _ = try pixels(other, at: 1.5)
        XCTAssertEqual(try pixels(other, at: 0.5), first, "shot one drawn after shot two")
        XCTAssertEqual(try pixels(try load(empty: true), at: 0.5), first, "shot one with shot two empty")
        XCTAssertNotEqual(try pixels(s, at: 1.5), first, "shot two draws its own eggs")
        XCTAssertTrue(s.sizedKept.shapes.isSuperset(of: ofTwo), "which a picture of shot two sizes")
    }
}
