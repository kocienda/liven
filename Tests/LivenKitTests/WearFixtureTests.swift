import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The wear fixture (`Fixtures/patterns/wear.liven`): two overlapping balls and a rod above them, lit dark slate, at
/// the left with no wear and 400 px to the right worn whole. Read by comparing each pixel with its twin.
final class WearFixtureTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/patterns/wear.liven")

    override func setUpWithError() throws { try requireCarried("neomod") }

    func scene() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: movie) as? Scene) }

    func picture() throws -> LookBitmap { try LookBitmap(try scene().image(at: 0, scale: 1, ground: true)) }

    func luma(_ b: LookBitmap, _ x: Int, _ y: Int) -> Int {
        let i = (y * b.width + x) * 4
        return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
    }

    /// The mean luma over a box, at the left and at its twin on the right.
    func means(_ b: LookBitmap, x: ClosedRange<Int>, y: ClosedRange<Int>) -> (bare: Double, worn: Double) {
        var bare = 0, worn = 0, n = 0
        for yy in y { for xx in x { bare += luma(b, xx, yy); worn += luma(b, xx + 400, yy); n += 1 } }
        return (Double(bare) / Double(n), Double(worn) / Double(n))
    }

    /// The painter takes each mesh's wear and its color.
    func testTheMeshesTakeTheirWear() throws {
        let s = try scene()
        let meshes = s.actors.indices.filter { s.actors[$0].shape is MeshShape }
        XCTAssertEqual(meshes.count, 6)
        let lits = try meshes.map { try XCTUnwrap(s.litFinish($0, s.actors[$0].shape as! MeshShape)) }
        XCTAssertEqual(lits.map(\.wear), [0, 0, 0, 1, 1, 1])
        XCTAssertTrue(lits.allSatisfy { $0.wearColor != nil })
    }

    /// The rod, bent tighter than wear's edge, is worn pale across most of it; the balls' faces, bent gently, draw as
    /// they did; and the crease where the balls meet, closed in, is darker with grime.
    func testWearFollowsBendAndOpen() throws {
        let b = try picture()
        // The rod stands at y 140 in the frame, from x 90 to 310.
        let rod = means(b, x: 110 ... 290, y: 138 ... 142)
        XCTAssertGreaterThan(rod.worn - rod.bare, 150, "the rod is worn toward the pale tone")
        // Each ball's face about its middle, clear of its tips and of the crease.
        for x in [150, 250] {
            let face = means(b, x: (x - 20) ... (x + 20), y: 215 ... 245)
            XCTAssertEqual(face.worn, face.bare, accuracy: 1, "a ball's face at \(x) is bent too gently to wear")
        }
        // The crease, closed in by both balls.
        let crease = means(b, x: 197 ... 203, y: 215 ... 245)
        XCTAssertLessThan(crease.worn, crease.bare - 4, "the crease holds grime")
    }
}
