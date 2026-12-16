import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Toned art over a lit mesh is lit as its host is, smooth in its own color, while untoned art stays flat; and a lit
/// surface read for `liven measure` has no tones.
final class LitArtAndMeasureTests: XCTestCase {
    /// An egg in `finish` with a red patch laid on its front, toned or not.
    func member(finish: String, toned: Bool) -> String {
        """
        [group.head]
        joint = [0, 0, 0]

        [[shape]]
        in = "head"
        id = "egg"
        kind = "mesh"
        axis = [[0, -110, 0], [0, 110, 0]]
        rings = [
          { at = 0, size = [0, 0] },
          { at = 0.15, size = [150, 140] },
          { at = 0.45, size = [180, 170] },
          { at = 0.75, size = [150, 140] },
          { at = 1, size = [0, 0] },
        ]
        color = "cream"
        finish = "\(finish)"

        [[shape]]
        in = "head"
        id = "patch"
        kind = "rect"
        over = "egg"
        address = [0.5, 0]
        at = [0, 0]
        size = [120, 90]
        color = "#ff2020"
        toned = \(toned)
        """
    }

    let movie = """
        size = [600, 400]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [light]
        sky = "#d9cdb4"
        from = [-1, 0.6, 0.6]

        [camera]

        [[shape]]
        cast-member = "egged"
        id = "e"
        at = [300, 200]
        """

    func scene(finish: String, toned: Bool) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lit-art-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member(finish: finish, toned: toned).write(to: folder.appendingPathComponent("props/egged.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("egged.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    /// The distinct red levels of the patch's pixels, those clearly red.
    func redLevels(_ s: Scene) throws -> Set<Int> {
        let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        var levels = Set<Int>()
        for i in stride(from: 0, to: b.bytes.count, by: 4) {
            let (r, g, bl) = (Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
            if r > 90, r > 2 * g + 30, r > 2 * bl + 30 { levels.insert(r) }
        }
        return levels
    }

    func testTonedArtOverALitMeshIsLitSmooth() throws {
        let lit = try redLevels(try scene(finish: "lit", toned: true))
        let flat = try redLevels(try scene(finish: "lit", toned: false))
        XCTAssertGreaterThan(lit.count, 20, "toned art over a lit host should shade smoothly")
        // Untoned art is its one color, but for the antialiasing at its edge.
        XCTAssertLessThan(flat.count, lit.count / 2)
    }

    func testALitSurfaceHasNoTonesToMeasure() throws {
        let reading = try scene(finish: "lit", toned: true).surfaceReading(at: 0)
        let egg = try XCTUnwrap(reading.surfaces.first { $0.name.hasSuffix("egg") })
        let patch = try XCTUnwrap(reading.surfaces.first { $0.name.hasSuffix("patch") })
        XCTAssertTrue(egg.lit)
        XCTAssertFalse(egg.tone.toned)
        XCTAssertTrue(patch.lit)
        XCTAssertFalse(patch.tone.toned)

        let toned = try scene(finish: "toned", toned: true).surfaceReading(at: 0)
        let stepped = try XCTUnwrap(toned.surfaces.first { $0.name.hasSuffix("egg") })
        XCTAssertFalse(stepped.lit)
        XCTAssertTrue(stepped.tone.toned)
    }

    func testMeasureSaysALitSurfaceHasNoTones() throws {
        let reading = try scene(finish: "lit", toned: false).surfaceReading(at: 0)
        let egg = try XCTUnwrap(reading.surfaces.first { $0.name.hasSuffix("egg") })
        let spec = MeasureSpec(surface: egg.name)
        var row = MeasureRow(setting: nil, folds: SurfaceMeasures.folds(of: egg, angle: 120, seen: nil, rule: .all))
        row.lit = egg.lit
        XCTAssertTrue(spec.lines([row]).contains { $0.contains("is lit") && $0.contains("no tones") })
    }
}
