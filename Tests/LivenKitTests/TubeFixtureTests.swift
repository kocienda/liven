import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// Tubes on straight, tilted axes (`Fixtures/tubes/`): a loft whose axis leans out of the upright far from its part's
/// joint paints whole at eight headings, and one loft inside another, or under another, is painted by depth.
final class TubeFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/tubes")
    let headings = [0, 45, 90, 135, 180, 225, 270, 315]

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// The colors the fixture paints in, flat under its light: Neomod's roles.
    enum Tone: String, CaseIterable {
        case cream, red, amber, ground

        var rgb: SIMD3<Double> {
            switch self {
            case .cream: SIMD3(0xf7, 0xec, 0xd7)
            case .red: SIMD3(0xe2, 0x26, 0x2c)
            case .amber: SIMD3(0xf2, 0xb3, 0x32)
            case .ground: SIMD3(0x2f, 0x4f, 0x5a)
            }
        }
    }

    /// The tone a pixel of the picture is nearest.
    func tone(_ bitmap: LookBitmap, at p: CGPoint) -> Tone {
        let i = (Int(p.y) * bitmap.width + Int(p.x)) * 4
        let c = SIMD3(Double(bitmap.bytes[i]), Double(bitmap.bytes[i + 1]), Double(bitmap.bytes[i + 2]))
        return Tone.allCases.min { simd_distance($0.rgb, c) < simd_distance($1.rgb, c) }!
    }

    /// A straight tube of the use `id`: its axis's two ends in the world, its radius in the world, and its lens.
    struct Tube {
        var from: Point3, to: Point3, radius: Double
        var across: SIMD3<Double>, front: SIMD3<Double>

        /// The place a share of the way along the axis, moved `x` and `z` radii off it.
        func place(_ share: Double, x: Double = 0, z: Double = 0) -> Point3 {
            Point3(from.vector + share * (to.vector - from.vector) + radius * (x * across + z * front))
        }
    }

    func tube(_ s: Scene, _ name: String) throws -> Tube {
        let n = try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
        let place = try XCTUnwrap(s.formPlaces[n])
        let loft = try XCTUnwrap(try XCTUnwrap(s.actors[n].shape as? MeshShape).loft)
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let axis = loft.spec.axis
        let from = part.moved(axis.first!), to = part.moved(axis.last!)
        guard case let .ellipse(w, _) = loft.spec.stations[0].ring else { throw LivenError("\(name) is no round tube") }
        // The part's scale, read off a unit step across it.
        let unit = simd_distance(part.moved(Point3(1, 0, 0)).vector, part.moved(.origin).vector)
        let way = simd_normalize(to.vector - from.vector)
        var across = simd_cross(way, SIMD3(0, 0, 1))
        if simd_length(across) < 1e-6 { across = SIMD3(1, 0, 0) }
        across = simd_normalize(across)
        return Tube(from: from, to: to, radius: w / 2 * unit, across: across, front: simd_cross(across, way))
    }

    /// Where a point in the world lies on the picture.
    func seen(_ s: Scene, _ p: Point3) throws -> CGPoint {
        try XCTUnwrap(s.formLens(at: 0).seen(p)).point
    }

    /// Every sampled point inside a tilted tube, along its axis and half its radius to each side, is painted in the
    /// tube's color: a point inside a solid lies inside its silhouette, so a pixel of ground there is a gap in it.
    func testATiltedTubePaintsWholeAtEightHeadings() throws {
        let s = try load("tilted.liven")
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        for (member, color) in [("plain", Tone.cream), ("three", .amber)] {
            for heading in headings {
                let t = try tube(s, "\(member)-\(heading)/tube")
                for k in 1 ... 49 {
                    let share = Double(k) / 50
                    for (x, z) in [(0.0, 0.0), (0.5, 0), (-0.5, 0), (0, 0.5), (0, -0.5)] {
                        let p = try seen(s, t.place(share, x: x, z: z))
                        XCTAssertEqual(tone(bitmap, at: p), color, "\(member) headed \(heading): \(share) of the way along, [\(x), \(z)] off its axis, at \(p)")
                    }
                }
            }
        }
    }

    /// A tube inside a wider, shorter one, neither passing through the other: across the middle of the outer's span
    /// the outer is seen, and beyond its ends the inner. And a short tube under a rim: from the tube's foot to the
    /// rim's top every pixel on the axis is one of the two, with no ground between.
    func testNestedTubesPaintByDepth() throws {
        let s = try load("nested.liven")
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        for heading in headings {
            let inner = try tube(s, "nested-\(heading)/inner"), outer = try tube(s, "nested-\(heading)/outer")
            for k in 0 ... 20 {
                let share = 0.3 + 0.4 * Double(k) / 20
                let p = try seen(s, outer.place(share))
                XCTAssertEqual(tone(bitmap, at: p), .red, "nested, headed \(heading): the outer \(share) of the way along, at \(p)")
            }
            // The outer covers the inner from 0.3 to 0.7 of the inner's length.
            for share in stride(from: 0.04, through: 0.2, by: 0.02) {
                for end in [share, 1 - share] {
                    let p = try seen(s, inner.place(end))
                    XCTAssertEqual(tone(bitmap, at: p), .cream, "nested, headed \(heading): the inner \(end) of the way along, at \(p)")
                }
            }

            let under = try tube(s, "rim-\(heading)/under"), rim = try tube(s, "rim-\(heading)/rim")
            var tones: [Tone] = []
            for k in 2 ... 98 { tones.append(tone(bitmap, at: try seen(s, under.place(Double(k) / 100)))) }
            for k in 2 ... 98 { tones.append(tone(bitmap, at: try seen(s, rim.place(Double(k) / 100)))) }
            XCTAssertFalse(tones.contains(.ground), "the rim, headed \(heading): ground shows between the tube's foot and the rim's top")
            XCTAssertFalse(tones.contains(.cream), "the rim, headed \(heading)")
            XCTAssertEqual(tones.first, .amber, "the rim, headed \(heading): the tube's foot")
            XCTAssertEqual(tones.last, .red, "the rim, headed \(heading): the rim's top")
            XCTAssertEqual(tone(bitmap, at: try seen(s, under.place(0.3))), .amber, "the rim, headed \(heading): the tube well under the rim")
        }
    }
}
