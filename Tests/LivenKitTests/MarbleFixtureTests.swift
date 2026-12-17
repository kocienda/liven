import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The marble fixture (`Fixtures/patterns/marble.liven`): three planks of one marble whose veins cross the face as
/// upright lines, whole, broken by `breaks`, and broken and gathered into clouded bands by `bands`. Read from the
/// picture at scale 2.
final class MarbleFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/marble.liven")
    let scale = 2

    override func setUpWithError() throws { try requireCarried("neomod") }

    func picture() throws -> LookBitmap {
        let scene = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        return try LookBitmap(try scene.image(at: 0, scale: Double(scale), ground: true))
    }

    /// The planks' middles in the frame, top to bottom.
    enum Plank: Int { case plain = 80, broken = 220, banded = 360 }

    /// The luma, 0 to 765, at a drawn pixel of a plank, `x` drawn px from the frame's left and `dy` frame px from
    /// the plank's middle.
    func luma(_ b: LookBitmap, _ plank: Plank, x: Int, dy: Int) -> Int {
        let i = (((plank.rawValue + dy) * scale) * b.width + x) * 4
        return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
    }

    /// The veins on the plain plank: the drawn columns darkest at their middle row, clear of the plank's ends.
    func veins(_ b: LookBitmap) -> (columns: [Int], ground: Int) {
        let xs = Array(120 * scale ..< 680 * scale)
        let row = xs.map { luma(b, .plain, x: $0, dy: 0) }
        let ground = row.sorted()[row.count / 2]
        var columns: [Int] = []
        for k in 1 ..< row.count - 1 where row[k] < ground - 300 && row[k] <= row[k - 1] && row[k] < row[k + 1] {
            columns.append(xs[k])
        }
        return (columns, ground)
    }

    /// Each vein of the plain plank is dark from one side of the plank to the other; on the broken plank most veins
    /// have a gap where the stone shows, and still a stretch where they are dark.
    func testBrokenVeinsHaveGaps() throws {
        let b = try picture()
        let (columns, ground) = veins(b)
        XCTAssertGreaterThanOrEqual(columns.count, 12, "the veins one in every 40 px")
        let rows = Array(-50 ... 50)
        for x in columns {
            XCTAssertTrue(rows.allSatisfy { luma(b, .plain, x: x, dy: $0) < ground - 300 }, "the plain vein at \(x) is whole")
        }
        var gapped = 0, kept = 0
        for x in columns {
            let down = rows.map { luma(b, .broken, x: x, dy: $0) }
            if down.contains(where: { $0 > ground - 60 }) { gapped += 1 }
            if down.contains(where: { $0 < ground - 300 }) { kept += 1 }
        }
        XCTAssertGreaterThanOrEqual(gapped, columns.count / 2, "most broken veins have a gap")
        XCTAssertGreaterThanOrEqual(kept, columns.count / 2, "and most are still dark somewhere")
    }

    /// On the banded plank some veins are gone the whole height of the plank, clear stone, and the rest stand in
    /// bands, whose stone between the veins is clouded darker than the plain plank's.
    func testBandedVeinsGatherWithClearStoneBetween() throws {
        let b = try picture()
        let (columns, ground) = veins(b)
        let rows = Array(-50 ... 50)
        var gone = 0, banded = 0
        for x in columns {
            let down = rows.map { luma(b, .banded, x: x, dy: $0) }
            if down.allSatisfy({ $0 > ground - 40 }) { gone += 1 }
            if down.contains(where: { $0 < ground - 300 }) { banded += 1 }
        }
        XCTAssertGreaterThanOrEqual(gone, 3, "veins gone between the bands, of \(columns.count)")
        XCTAssertGreaterThanOrEqual(banded, 2, "veins standing in a band")
        let between = stride(from: 120 * scale, to: 680 * scale, by: 1).filter { x in columns.allSatisfy { abs($0 - x) > 8 * scale } }
        let clouded = between.filter { luma(b, .banded, x: $0, dy: 0) < luma(b, .plain, x: $0, dy: 0) - 60 }.count
        XCTAssertGreaterThan(clouded, 40, "a band's stone is clouded")
    }
}
