import XCTest
import CoreGraphics
import Foundation
import simd
import LivenEngine
@testable import LivenKit

/// The lit finish as it paints: a mesh in its tones paints as it did whether it writes `finish = "toned"` or nothing,
/// a lit sphere is brightest where it faces the light, and its highlight lies between the light and the eye, so it
/// moves when the camera does.
final class LitSurfaceTests: XCTestCase {
    /// A ball of radius 100 lofted from rings, with `keys` written on it.
    func ball(_ keys: String) -> String {
        let rings = (0...16).map { k -> String in
            let at = Double(k) / 16
            let size = (200 * sin(Double.pi * at) * 1000).rounded() / 1000
            return "  { at = \(at), size = [\(size), \(size)] },"
        }.joined(separator: "\n")
        return """
        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "mesh"
        axis = [[0, -100, 0], [0, 100, 0]]
        rings = [
        \(rings)
        ]
        color = "#c06040"
        \(keys)
        """
    }

    /// The ball at the frame's middle, under a light from the left and in front, seen by a camera at `camera`.
    func movie(camera: String) -> String {
        """
        size = [800, 600]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [light]
        sky = "#202020"
        from = [-1, 0, 1]

        [camera]
        \(camera)

        [[shape]]
        cast-member = "orb"
        id = "o"
        at = [400, 300]
        """
    }

    func draw(member: String, camera: String = "") throws -> LookBitmap {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lit-surface-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("orb.liven")
        try movie(camera: camera).write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func rgb(_ b: LookBitmap, _ x: Int, _ y: Int) -> SIMD3<Double> {
        let i = (y * b.width + x) * 4
        return SIMD3(Double(b.bytes[i]), Double(b.bytes[i + 1]), Double(b.bytes[i + 2]))
    }

    /// Where the brightest part of the ball stands, as its offset from the ball's middle in the picture over its
    /// radius there: the middle of the pixels within `within` of the brightest.
    func brightest(_ b: LookBitmap, within: Double = 3) -> SIMD2<Double> {
        let ground = rgb(b, 2, 2)
        var lo = SIMD2<Double>(.infinity, .infinity), hi = -lo
        var levels: [(SIMD2<Double>, Double)] = []
        for y in 0..<b.height {
            for x in 0..<b.width {
                let c = rgb(b, x, y)
                guard simd_length(c - ground) > 40 else { continue }
                let p = SIMD2(Double(x), Double(y))
                lo = simd_min(lo, p)
                hi = simd_max(hi, p)
                levels.append((p, simd_dot(c, SIMD3(0.2126, 0.7152, 0.0722))))
            }
        }
        let most = levels.map(\.1).max() ?? 0
        let top = levels.filter { $0.1 >= most - within }.map(\.0)
        let at = top.reduce(SIMD2<Double>(0, 0), +) / Double(max(top.count, 1))
        let middle = (lo + hi) / 2, radius = (hi.x - lo.x) / 2
        return (at - middle) / radius
    }

    func testAMeshInItsTonesPaintsAsItDid() throws {
        let none = try draw(member: ball("tones = 3"))
        let toned = try draw(member: ball("tones = 3\nfinish = \"toned\""))
        XCTAssertEqual(none.bytes, toned.bytes)
        let lit = try draw(member: ball("finish = \"lit\""))
        XCTAssertNotEqual(none.bytes, lit.bytes)
    }

    func testALitSphereIsBrightestWhereItFacesTheLight() throws {
        // Facing the light, [-1, 0, 1], is 45° to the left of the eye's way: sin 45° of the radius left of the middle.
        let peak = brightest(try draw(member: ball("finish = \"lit\"\nhighlight = 0")))
        XCTAssertEqual(peak.x, -0.707, accuracy: 0.1)
        XCTAssertEqual(peak.y, 0, accuracy: 0.1)
    }

    func testTheHighlightLiesBetweenTheLightAndTheEyeAndMovesWithTheCamera() throws {
        let shiny = ball("finish = \"lit\"\nhighlight = 1\nhighlight_size = 0")
        // Straight on, the half way between the light and the eye is 22.5° left: sin 22.5° of the radius.
        let ahead = brightest(try draw(member: shiny))
        XCTAssertEqual(ahead.x, -0.383, accuracy: 0.1)
        XCTAssertEqual(ahead.y, 0, accuracy: 0.1)
        // From 45° to the right the half way faces straight out of the frame, seen 45° to the left of the middle.
        let aside = brightest(try draw(member: shiny, camera: "at = [1400, 300, 1000]\nlook = [400, 300, 0]"))
        XCTAssertEqual(aside.x, -0.707, accuracy: 0.12)
        XCTAssertGreaterThan(ahead.x - aside.x, 0.2)
    }
}
