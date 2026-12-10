import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// How finely art laid over a mesh is cut (`SurfaceArt.lift`): by what the surface needs where each part of it lies, a
/// quarter px of stray from the smooth surface at the size it is drawn, and no finer. The mouth egg's dark
/// (`Fixtures/relief-mouth/`), about 44 by 40 px over a pocket whose 15 px fall runs over a 3 px lip, was once cut
/// into 46,000 to 55,000 corners, about a hundred thousand triangles, by one step a quarter of a quarter of the
/// finest grid step the relief laid; cut by its stray, and no piece longer than 8 px, it is 160 to 1,950.
final class ArtCutTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    func load(_ path: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent(path)) as? Scene)
    }

    /// Art `name` of scene `s` as it is drawn at 0: its index, its lifted mesh and the step it was drawn at.
    func drawn(_ s: Scene, _ name: String) throws -> (n: Int, mesh: SurfaceMesh, step: Int) {
        guard case .shape(let n)? = s.named[name] else { throw XCTSkip("no `\(name)`") }
        let lens = s.formLens(at: 0)
        let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0), name)
        let surface = try XCTUnwrap(try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: lens), name).surface, name)
        return (n, surface.mesh, surface.step)
    }

    /// How far art `name`'s flat triangles stand from where the art stands on the smooth surface, lifted, at the
    /// middle of each edge and of each triangle, in px of the picture: the worst of them where the cut could have gone
    /// finer, and where it went as fine as it goes (no side longer than 0.3 px), which only a kink in the surface
    /// leaves straying, the worst of those and the flat places about the art's address where they stray past 0.25.
    func stray(_ s: Scene, _ name: String) throws -> (worst: Double, at: SIMD2<Double>, kinked: Double, kinks: [SIMD2<Double>]) {
        let (n, mesh, step) = try drawn(s, name)
        let place = try XCTUnwrap(s.formPlaces[n]), over = try XCTUnwrap(place.over), home = try XCTUnwrap(place.address)
        let sized = try XCTUnwrap(s.sized(over, step: step))
        let ways = sized.loft.flatWays(at: home)
        func on(_ a: SurfaceAddress) -> SIMD3<Double> {
            let (point, normal) = sized.loft.pointAndNormal(at: a)
            return point + normal * ((sized.shell?.height(at: a) ?? 0) + SurfaceArt.lift)
        }
        func flat(_ a: SIMD2<Double>) -> SIMD2<Double> { SIMD2((a.y - home.around) * ways.perDegree, (home.along - a.x) * ways.perShare) }
        var worst = 0.0, worstAt = SIMD2<Double>.zero, kinked = 0.0, kinks: [SIMD2<Double>] = []
        let weights: [SIMD3<Double>] = [SIMD3(0.5, 0.5, 0), SIMD3(0, 0.5, 0.5), SIMD3(0.5, 0, 0.5), SIMD3(1, 1, 1) / 3]
        var k = 0
        while k + 2 < mesh.indices.count {
            let corners = [Int(mesh.indices[k]), Int(mesh.indices[k + 1]), Int(mesh.indices[k + 2])]
            k += 3
            let sides = corners.map { flat(SIMD2<Double>(mesh.addresses[$0])) }
            let finest = max(simd_distance(sides[0], sides[1]), simd_distance(sides[1], sides[2]), simd_distance(sides[2], sides[0])) * Double(step) <= 0.3
            for w in weights {
                var address = SIMD2<Double>.zero, chord = SIMD3<Double>.zero
                for c in 0 ..< 3 {
                    address += SIMD2<Double>(mesh.addresses[corners[c]]) * w[c]
                    chord += SIMD3<Double>(mesh.positions[corners[c]]) * w[c]
                }
                let off = simd_distance(on(SurfaceAddress(address.x, address.y)), chord) * Double(step)
                if finest {
                    kinked = max(kinked, off)
                    if off > 0.25 { kinks.append(flat(address)) }
                } else if off > worst {
                    (worst, worstAt) = (off, flat(address))
                }
            }
        }
        return (worst, worstAt, kinked, kinks)
    }

    /// The dark and the tongue over the mouth egg's pocket are cut into two thousand corners at most, shut, half
    /// open and open, fine across the pocket's fall alone; and art on the bare egg into a few dozen.
    func testArtOverAReliefIsCutForWhatTheSurfaceNeeds() throws {
        let mouth = try load("relief-mouth/mouth.liven")
        // Measured: the dark 159 shut, 570 half and 1,945 open, the tongue 81 half and 298 open, at step 1.
        for use in ["shut", "half", "open"] {
            let dark = try drawn(mouth, "\(use)/dark")
            XCTAssertEqual(dark.step, 1, use)
            XCTAssertLessThan(dark.mesh.positions.count, 12_000, "\(use): the dark")
            XCTAssertGreaterThan(dark.mesh.positions.count, 100, "\(use): the dark is still cut across the pocket's fall")
        }
        for use in ["half", "open"] { XCTAssertLessThan(try drawn(mouth, "\(use)/tongue").mesh.positions.count, 2_500, "\(use): the tongue") }
        // The egg's eye, a disc laid on the bare egg, was 704 corners and is 45.
        let egg = try load("mesh/egg.liven")
        XCTAssertLessThan(try drawn(egg, "at-0/eye-right").mesh.positions.count, 1_500)
    }

    /// Cut no finer than it needs, art still lies on its surface within a quarter px of the picture: over the mouth
    /// egg's pocket wherever the pocket's falls bend; over the relief egg's socket; on a shell; and on the bare egg.
    /// Where the pocket narrows to less than twice its lip its falls meet in a crease down its middle line, a kink no
    /// cut follows, and there the art is cut as fine as it goes and strays within the host's own reach there
    /// (`ReliefMouthTests`, its walls held by its host's grid), and nowhere off that line.
    func testArtLiesOnItsSurfaceWithinAQuarterPx() throws {
        let mouth = try load("relief-mouth/mouth.liven")
        for (use, open) in [("shut", 0.0), ("half", 0.5), ("open", 1.0)] {
            // The pocket's middle line, 3 px below its address and 3 more as it opens.
            let middle = 3 + 3 * open
            for art in ["dark", "tongue"] where !(art == "tongue" && open < 0.25) {
                let (worst, at, kinked, kinks) = try stray(mouth, "\(use)/\(art)")
                XCTAssertLessThan(worst, 0.25, "\(use)/\(art) at \(at)")
                XCTAssertLessThan(kinked, 0.75, "\(use)/\(art): the crease")
                for p in kinks { XCTAssertLessThan(abs(p.y - middle), 1.5, "\(use)/\(art): a kink off the crease at \(p)") }
            }
        }
        XCTAssertLessThan(try stray(try load("relief/egg.liven"), "at-0/eye").worst, 0.25, "the eye in the socket")
        let shelled = try load("shell/egg.liven")
        XCTAssertLessThan(try stray(shelled, "at-0/stripe").worst, 0.25, "the stripe on the cap")
        XCTAssertLessThan(try stray(shelled, "at-0/mouth").worst, 0.25, "the mouth on the bare egg")
    }
}
