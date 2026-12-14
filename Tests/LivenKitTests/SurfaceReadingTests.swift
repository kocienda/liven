import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// `Scene.surfaceReading(at:)`: a member's surfaces placed as drawn, each vertex with its address on its surface and
/// its point in the member's own space, read over the bending arm of `Fixtures/bend/` and the band of rings in space
/// of `Fixtures/rings/`.
final class SurfaceReadingTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    func load(_ path: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent(path)) as? Scene)
    }

    /// Every surface the listing names is read, with the made mesh's vertices, triangles and addresses.
    func testTheReadingHoldsTheMadeMeshes() throws {
        let scene = try load("bend/curl.liven")
        for t in [0.0, 1.5] {
            let reading = scene.surfaceReading(at: t), listing = scene.surfaceListing(at: t)
            XCTAssertEqual(reading.surfaces.map(\.name).sorted(), listing.rows.map(\.name).sorted())
            for row in listing.rows {
                let s = try XCTUnwrap(reading.surface(named: row.name))
                XCTAssertEqual(s.points.count, row.vertices)
                XCTAssertEqual(s.normals.count, row.vertices)
                XCTAssertEqual(s.indices.count / 3, row.triangles)
                XCTAssertEqual(s.kind, row.kind)
                XCTAssertEqual(s.step, row.step)
            }
            // The addresses are the made mesh's own, vertex for vertex.
            let lens = scene.formLens(at: t)
            let n = try XCTUnwrap(scene.actors.indices.first { scene.formPlaces[$0] != nil && scene.actors[$0].shape is MeshShape })
            let (p, _) = try XCTUnwrap(scene.framePose(scene.actors[n], t))
            let made = try XCTUnwrap(scene.formDrawn(n, p, at: t, lens: lens)?.surface?.mesh)
            let s = try XCTUnwrap(reading.surfaces.first { $0.points.count == made.positions.count })
            XCTAssertEqual(s.addresses, made.addresses.map { SIMD2<Double>($0) })
        }
    }

    /// At rest the arm stands up its member's y axis, from -10 to 230: each vertex at the height its `along` gives
    /// and within a few px of its widest ring's half from the axis (the rings blend smoothly, and overshoot their
    /// written size a little where they close), in the member's own px.
    func testAtRestEachVertexStandsAtItsAddress() throws {
        let reading = try load("bend/curl.liven").surfaceReading(at: 0)
        let arm = try XCTUnwrap(reading.surface(named: "left/arm"))
        XCTAssertEqual(arm.scale, 1, accuracy: 1e-9)
        for i in arm.points.indices {
            let m = arm.memberPoint(i), along = arm.addresses[i].x
            XCTAssertEqual(m.y, -10 + 240 * along, accuracy: 1, "vertex \(i) at along \(along)")
            XCTAssertLessThanOrEqual(simd_length(SIMD2(m.x, m.z)), 26, "vertex \(i)")
        }
    }

    /// Curled, the arm below its elbow's blend stands where it stood at rest, and its tip has swung far round toward
    /// -x: the bones carried every vertex as the vertex shader carries it, normals with them.
    func testCurledTheBonesCarryEachVertex() throws {
        let scene = try load("bend/curl.liven")
        let rest = try XCTUnwrap(scene.surfaceReading(at: 0).surface(named: "left/arm"))
        let curled = try XCTUnwrap(scene.surfaceReading(at: 1.5).surface(named: "left/arm"))
        XCTAssertEqual(rest.points.count, curled.points.count)
        var below = 0, tip = 0
        for i in rest.points.indices {
            let was = rest.memberPoint(i), now = curled.memberPoint(i)
            if was.y < 40 {
                below += 1
                XCTAssertLessThan(simd_distance(was, now), 1e-6, "vertex \(i) below the elbow moved")
                XCTAssertLessThan(simd_distance(rest.normals[i], curled.normals[i]), 1e-6)
            }
            if rest.addresses[i].x > 0.97 {
                tip += 1
                XCTAssertGreaterThan(simd_distance(was, now), 100, "tip vertex \(i)")
                XCTAssertLessThan(now.x, -50, "tip vertex \(i) curls toward -x")
            }
            XCTAssertEqual(simd_length(curled.normals[i]), 1, accuracy: 1e-9)
        }
        XCTAssertGreaterThan(below, 0)
        XCTAssertGreaterThan(tip, 0)
    }

    /// A mesh of rings in space gives each vertex's ring and place round as its member's `surface` function counts
    /// them: the first ring 0, the last its stations less one, each place round between 0 and its count.
    func testRingsInSpaceGiveTheirRingAndPlace() throws {
        let reading = try load("rings/band.liven").surfaceReading(at: 0)
        let band = try XCTUnwrap(reading.surfaces.first { $0.kind == "rings in space" })
        let rings = try XCTUnwrap(band.rings)
        XCTAssertEqual(rings.rows, 24)
        XCTAssertEqual(rings.around, 96)
        var first = false, last = false
        for i in band.points.indices {
            let r = try XCTUnwrap(band.ring(of: i))
            XCTAssertGreaterThanOrEqual(r.ring, -1e-6)
            XCTAssertLessThanOrEqual(r.ring, 23 + 1e-6)
            XCTAssertGreaterThanOrEqual(r.round, -1e-6)
            XCTAssertLessThanOrEqual(r.round, 96 + 1e-6)
            if abs(r.ring) < 1e-6 { first = true }
            if abs(r.ring - 23) < 1e-6 { last = true }
        }
        XCTAssertTrue(first && last)
        XCTAssertNil(reading.surfaces.first { $0.kind == "plain loft" }?.rings)
    }
}
