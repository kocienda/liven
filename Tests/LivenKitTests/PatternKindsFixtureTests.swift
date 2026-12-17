import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The kinds fixture (`Fixtures/patterns/kinds.liven`): each pattern kind on each kind of mesh it takes, a slab, a
/// lofted ball and a cage, at `real` 0 and 1, the weave on no cage. A row a kind, a cell 200 px square.
final class PatternKindsFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/kinds.liven")

    override func setUpWithError() throws { try requireCarried("neomod") }

    func scene() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: movie) as? Scene) }

    /// The rows top to bottom and the meshes across, each at 0 and then 1.
    let kinds: [(String, PatternPaint.Kind)] = [("oak", .rings), ("marble", .veins), ("denim", .weave), ("granite", .cells)]
    let meshes = ["plate", "orb", "lump"]

    let scale = 2

    /// The luma of each pixel of a cell's middle, 80 px of the frame square, 0 to 765.
    func cell(_ b: LookBitmap, row: Int, column: Int) -> [Int] {
        let cx = (100 + 200 * column) * scale, cy = (100 + 200 * row) * scale
        var out: [Int] = []
        for y in cy - 40 * scale ..< cy + 40 * scale {
            for x in cx - 40 * scale ..< cx + 40 * scale {
                let i = (y * b.width + x) * 4
                out.append(Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2]))
            }
        }
        return out
    }

    /// Every mesh takes its row's kind, laid where its kind lays it: the weave on the surface and the rest in space.
    func testEachMeshTakesItsKind() throws {
        let s = try scene()
        var found: [String: PatternPaint] = [:]
        for n in s.actors.indices {
            guard let mesh = s.actors[n].shape as? MeshShape, let parent = s.actors[n].parent,
                  let name = s.groups[parent].name.split(separator: "/").first else { continue }
            found[String(name)] = try XCTUnwrap(s.litFinish(n, mesh)?.pattern, "\(name) takes a pattern")
        }
        XCTAssertEqual(found.count, 22, "a mesh a cell, the weave's cage cells empty")
        for (material, kind) in kinds {
            for mesh in meshes where !(kind == .weave && mesh == "lump") {
                for real in 0 ... 1 {
                    let p = try XCTUnwrap(found["\(material)-\(mesh)-\(real)"], "\(material) on the \(mesh) at \(real)")
                    XCTAssertEqual(p.kind, kind, "\(material) on the \(mesh)")
                    XCTAssertEqual(p.onSurface, kind == .weave, "\(material) on the \(mesh) is laid \(kind == .weave ? "on the surface" : "in space")")
                }
            }
        }
    }

    /// Every cell wears its pattern, its middle far from flat; and at each kind's real end it differs from its
    /// caricature on every mesh, the dial adding what the real end writes.
    func testEveryCellIsPatternedAndTheRealEndDiffers() throws {
        let b = try LookBitmap(try scene().image(at: 0, scale: Double(scale), ground: true))
        for (row, (material, kind)) in kinds.enumerated() {
            for (m, mesh) in meshes.enumerated() where !(kind == .weave && mesh == "lump") {
                let caricature = cell(b, row: row, column: 2 * m), real = cell(b, row: row, column: 2 * m + 1)
                for (end, luma) in [("caricature", caricature), ("real end", real)] {
                    let range = (luma.max() ?? 0) - (luma.min() ?? 0)
                    XCTAssertGreaterThan(range, 90, "\(material) on the \(mesh), its \(end): \(range)")
                }
                let differ = zip(caricature, real).filter { abs($0 - $1) > 24 }.count
                XCTAssertGreaterThan(differ, 160, "\(material) on the \(mesh): its real end differs at \(differ) pixels")
            }
        }
    }
}
