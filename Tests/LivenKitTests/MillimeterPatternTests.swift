import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A material written in millimeters (`unit = "mm"`), laid by its member's `mm`, px a millimeter at its written size:
/// the millimeters fixture (`Fixtures/patterns/millimeters.liven`) draws one oak on a board at 2 px a millimeter and on
/// the same board written at half the size at 1 px a millimeter and drawn at scale 2, which must show one figure; and a
/// material in px is read as it always was.
final class MillimeterPatternTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/millimeters.liven")
    let scale = 2

    override func setUpWithError() throws { try requireCarried("neomod") }

    func scene(_ url: URL? = nil) throws -> Scene { try XCTUnwrap(try loadDrawing(scene: url ?? movie) as? Scene) }

    private func style(_ text: String) throws -> Style {
        try Style(Table(try TOML.parse(text), path: "style"), source: "look.toml")
    }

    /// The painter's rings for each board: the one at 2 px a millimeter takes twice the half board's lengths.
    func testEachBoardIsLaidByItsMembersMillimeters() throws {
        let s = try scene()
        let meshes = s.actors.indices.filter { s.actors[$0].shape is MeshShape }
        XCTAssertEqual(meshes.count, 2)
        let mms = meshes.map { s.actors[$0].mmOf }
        XCTAssertEqual(Set(mms.compactMap { $0 }), [1, 2], "each board takes its member's `mm`")
        var widths: [Double: Float] = [:]
        for n in meshes {
            let lit = try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape))
            let pattern = try XCTUnwrap(lit.pattern)
            widths[s.actors[n].mmOf!] = pattern.words[0].w
        }
        XCTAssertEqual(widths[2], 10, "5 mm at 2 px a millimeter")
        XCTAssertEqual(widths[1], 5, "5 mm at 1 px a millimeter")
    }

    /// The luma of the row through a board's middle, across its face clear of its ends.
    func row(_ b: LookBitmap, y: Int) -> [Int] {
        stride(from: 120 * scale, to: 680 * scale, by: 1).map { x in
            let i = (y * scale * b.width + x) * 4
            return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
        }
    }

    /// The two boards draw one figure: the rings cross both faces alike, pixel by pixel, and they are drawn at all.
    func testBothBoardsDrawTheSameFigure() throws {
        let b = try LookBitmap(try scene().image(at: 0, scale: Double(scale), ground: true))
        for dy in [-30, 0, 30] {
            let top = row(b, y: 90 + dy), bottom = row(b, y: 250 + dy)
            XCTAssertGreaterThan((top.max() ?? 0) - (top.min() ?? 0), 120, "the rings are drawn at \(dy)")
            let off = zip(top, bottom).filter { abs($0 - $1) > 24 }.count
            XCTAssertLessThan(off, top.count / 50, "\(off) of \(top.count) pixels differ at \(dy)")
        }
    }

    /// A material with no `unit`, or `unit = "px"`, is in px, and its pattern is laid as written whatever the
    /// member's `mm`; `unit` chains through `like`.
    func testAPxMaterialIsReadAsBefore() throws {
        let s = try style("""
        [material.plain]
        pattern = { kind = "rings", width = 6 }
        [material.said]
        unit = "px"
        pattern = { kind = "rings", width = 6 }
        [material.metric]
        unit = "mm"
        pattern = { kind = "rings", width = 6 }
        [material.child]
        like = "metric"
        [material.back]
        like = "metric"
        unit = "px"
        """)
        XCTAssertNil(try XCTUnwrap(s.material("plain")).unit)
        XCTAssertNil(try XCTUnwrap(s.material("said")).unit)
        XCTAssertEqual(try XCTUnwrap(s.material("metric")).unit, "mm")
        XCTAssertEqual(try XCTUnwrap(s.material("child")).unit, "mm", "a unit chains through `like`")
        XCTAssertNil(try XCTUnwrap(s.material("back")).unit, "its own `px` wins over its family's")
        for name in ["plain", "said"] {
            let p = MeshShape.Finish.pattern(of: name, own: nil, real: 0, mm: 4, style: s)
            XCTAssertEqual(p?.values["width"], .number(6), "\(name) is laid as written")
        }
        let metric = MeshShape.Finish.pattern(of: "metric", own: nil, real: 0, mm: 4, style: s)
        XCTAssertEqual(metric?.values["width"], .number(24))
    }

    /// Lengths, the pith and a knot's lengths are converted; a way, a count, a share, a knot's angles and size and a
    /// weave's `scale` are not.
    func testOnlyLengthsAreConverted() throws {
        let rings = MaterialPattern(kind: "rings", values: [
            "width": .number(2), "pores": .number(8), "latewood": .number(0.3), "pore_length": .number(1.5),
            "pith": .list([1, 2, 3]), "way": .list([0, 1, 0]), "knot_1": .list([10, 90, 20, 0.4, 5, 30]),
        ]).inPx(perMillimeter: 3)
        XCTAssertEqual(rings.values["width"], .number(6))
        XCTAssertEqual(rings.values["pore_length"], .number(4.5))
        XCTAssertEqual(rings.values["pores"], .number(8))
        XCTAssertEqual(rings.values["latewood"], .number(0.3))
        XCTAssertEqual(rings.values["pith"], .list([3, 6, 9]))
        XCTAssertEqual(rings.values["way"], .list([0, 1, 0]))
        XCTAssertEqual(rings.values["knot_1"], .list([30, 90, 20, 0.4, 15, 90]))
        let checked = MaterialPattern(kind: "rings", values: [
            "knot_1": .list([10, 90, 20, 0.4, 5, 30, 0.6]), "pore_size": .number(0.3), "taper": .number(0.05), "knot_flow": .number(3),
        ]).inPx(perMillimeter: 3)
        XCTAssertEqual(checked.values["knot_1"], .list([30, 90, 20, 0.4, 15, 90, 0.6]), "a check is no length")
        XCTAssertEqual(checked.values["pore_size"], .number(0.3 * 3))
        XCTAssertEqual(checked.values["taper"], .number(0.05), "a taper is a slope")
        XCTAssertEqual(checked.values["knot_flow"], .number(3), "a reach in knot sizes")
        let veins = MaterialPattern(kind: "veins", values: [
            "bands": .number(60), "band_width": .number(20), "breaks": .number(0.5), "band_cloud": .number(0.4),
        ]).inPx(perMillimeter: 3)
        XCTAssertEqual(veins.values["bands"], .number(180))
        XCTAssertEqual(veins.values["band_width"], .number(60))
        XCTAssertEqual(veins.values["breaks"], .number(0.5))
        XCTAssertEqual(veins.values["band_cloud"], .number(0.4))
        let weave = MaterialPattern(kind: "weave", values: ["pitch": .number(0.5), "scale": .number(2)]).inPx(perMillimeter: 3)
        XCTAssertEqual(weave.values["pitch"], .number(1.5))
        XCTAssertEqual(weave.values["scale"], .number(2))
    }

    /// A unit that is neither, a member's `mm` that is no length, and a mesh of a material in millimeters under no
    /// `mm` are refused.
    func testTheRefusals() throws {
        XCTAssertThrowsError(try style("""
        [material.odd]
        unit = "inch"
        """)) { XCTAssertTrue("\($0)".contains("`inch`"), "\($0)") }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mm-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let member = """
        material = "metric"
        MM
        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "mesh"
        axis = [[0, -20, 0], [0, 20, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [40, 40] }, { at = 1, size = [0, 0] }]
        finish = "lit"
        """
        let text = """
        size = [200, 200]
        [style]
        name = "neomod"
        [material.metric]
        unit = "mm"
        pattern = { kind = "rings", width = 2 }
        [[shape]]
        cast-member = "orb"
        at = [100, 100]
        """
        let url = folder.appendingPathComponent("m.liven")
        try text.write(to: url, atomically: true, encoding: .utf8)
        try member.replacingOccurrences(of: "MM", with: "mm = 0").write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(scene: url)) { XCTAssertTrue("\($0)".contains("`mm`"), "\($0)") }
        try member.replacingOccurrences(of: "MM", with: "").write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(scene: url)) { XCTAssertTrue("\($0)".contains("millimeters"), "\($0)") }
        try member.replacingOccurrences(of: "MM", with: "mm = 2").write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        XCTAssertNoThrow(try loadDrawing(scene: url))
    }
}
