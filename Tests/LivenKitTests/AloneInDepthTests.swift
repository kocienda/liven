import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A member in depth drawn alone is framed by what it draws: its forms' outlines as the flat lens sees them and its
/// meshes' projected boxes, and a member that rides a route stands at the start of one.
final class AloneInDepthTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    /// The lofted egg, all mesh, and the depth mannequin, limbs and balls riding a route.
    var members: [URL] {
        [fixtures.appendingPathComponent("mesh/props/egg.toml"), fixtures.appendingPathComponent("skeleton/props/skeleton-figure.toml")]
    }

    /// The box of every pixel of the picture at 0 that differs from its ground, the corner pixel, and the picture's size.
    func painted(_ s: Scene) throws -> (box: CGRect, width: Int, height: Int) {
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        let b = bitmap.bytes
        var x0 = Int.max, y0 = Int.max, x1 = Int.min, y1 = Int.min
        for y in 0..<bitmap.height {
            for x in 0..<bitmap.width {
                let i = (y * bitmap.width + x) * 4
                guard (0..<4).contains(where: { abs(Int(b[i + $0]) - Int(b[$0])) > 8 }) else { continue }
                x0 = min(x0, x); y0 = min(y0, y); x1 = max(x1, x); y1 = max(y1, y)
            }
        }
        XCTAssertLessThanOrEqual(x0, x1, "nothing painted")
        return (CGRect(x: x0, y: y0, width: x1 + 1 - x0, height: y1 + 1 - y0), bitmap.width, bitmap.height)
    }

    func testAMemberInDepthDrawnAloneHoldsAllItPaintsInsideItsMargin() throws {
        for url in members {
            for steady in [false, true] {
                let name = "\(url.lastPathComponent)\(steady ? ", steady" : "")"
                let s = try loadDrawing(castMember: url, style: "neomod", size: 240, steady: steady, bake: .later)
                let (box, w, h) = try painted(s)
                // The fit leaves at least 40 px about what it measures; a stroke's half and the hard shadow's drop
                // reach a little into it.
                let margin = 30.0
                XCTAssertTrue(box.minX >= margin && box.minY >= margin && Double(w) - box.maxX >= margin && Double(h) - box.maxY >= margin,
                              "\(name): what it paints, \(box), comes within \(margin) px of the edge of \(w)×\(h)")
                // And it is the member that fills the frame, not a sliver of it.
                XCTAssertGreaterThan(box.height, 0.7 * Double(h - 80), "\(name): \(box) in \(w)×\(h)")
                XCTAssertGreaterThan(box.width, 0.7 * Double(w - 80), "\(name): \(box) in \(w)×\(h)")
            }
        }
    }

    /// A member that rides a route is drawn alone standing at its start, facing out, and one that does not is not
    /// given one.
    func testAMemberThatRidesARouteIsDrawnAloneOnOne() throws {
        let figure = try CastMemberFile(contentsOf: members[1])
        XCTAssertTrue(figure.ridesRoute)
        XCTAssertFalse(try CastMemberFile(contentsOf: members[0]).ridesRoute)
        let s = try loadDrawing(castMember: members[1], style: "neomod", size: 240, bake: .later)
        let use = try XCTUnwrap(s.groups.indices.first { s.groups[$0].route != nil })
        let ride = try XCTUnwrap(s.groups[use].route)
        XCTAssertEqual(Scene.heading(of: ride.route, at: 0), 0, accuracy: 1e-9, "it heads toward the viewer")
    }
}
