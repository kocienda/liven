import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// A shell by numbers: a region of a loft raised off it, its edge of three kinds, its swells, its skirt, and where
/// it is sewn to itself.
final class SurfaceShellTests: XCTestCase {
    /// A cylinder of radius 50 up the y axis, 100 long, open at both ends.
    func cylinder() throws -> Loft {
        try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                          stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 100, d: 100)), LoftSpec.Station(at: 1, ring: .ellipse(w: 100, d: 100))], around: 48, steps: 8))
    }

    /// An egg up the y axis, closed at both ends.
    func egg() throws -> Loft {
        try Loft(LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 100, 0)],
                          stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 0, d: 0)), LoftSpec.Station(at: 0.25, ring: .ellipse(w: 60, d: 60)),
                                     LoftSpec.Station(at: 0.7, ring: .ellipse(w: 70, d: 70)), LoftSpec.Station(at: 1, ring: .ellipse(w: 0, d: 0))], around: 48, steps: 12))
    }

    func square(_ half: Double) -> CGPath { CGPath(rect: CGRect(x: -half, y: -half, width: 2 * half, height: 2 * half), transform: nil) }

    func spec(_ path: CGPath, at address: SurfaceAddress = SurfaceAddress(0.5, 0), evenOdd: Bool = false, rise: Double = 6, edge: ShellSpec.Edge = .round,
              lip: Double? = nil, swells: [ShellSpec.Swell] = [], maxEdge: Double = 4) -> ShellSpec {
        ShellSpec(address: address, path: path, evenOdd: evenOdd, rise: rise, edge: edge, lip: lip, swells: swells, tolerance: 0.25, maxEdge: maxEdge)
    }

    /// The top's triangles, by vertex, and how many triangles have each of its edges.
    func topEdges(_ shell: Shell) -> [SIMD2<UInt32>: Int] {
        var uses: [SIMD2<UInt32>: Int] = [:]
        let indices = shell.mesh.indices
        for k in stride(from: 0, to: indices.count, by: 3) where indices[k ..< k + 3].allSatisfy({ Int($0) < shell.topCount }) {
            for e in 0 ..< 3 {
                let a = indices[k + e], b = indices[k + (e + 1) % 3]
                uses[SIMD2(min(a, b), max(a, b)), default: 0] += 1
            }
        }
        return uses
    }

    func fromAxis(_ p: SIMD3<Float>) -> Double { Double(hypot(p.x, p.z)) }

    func testAWallShellStandsItsRiseOffACylinder() throws {
        let shell = try Shell(spec(square(20), edge: .wall), on: cylinder())
        XCTAssertGreaterThan(shell.topCount, 100)
        for i in 0 ..< shell.topCount { XCTAssertEqual(fromAxis(shell.mesh.positions[i]), 56.25, accuracy: 0.02, "top vertex \(i)") }
        // The skirt: a top corner and its foot, turn about, the foot half a px inside the cylinder.
        let skirt = Array(shell.mesh.positions[shell.topCount...])
        XCTAssertGreaterThan(skirt.count, 16)
        for (i, p) in skirt.enumerated() { XCTAssertEqual(fromAxis(p), i % 2 == 0 ? 56.25 : 49.5, accuracy: 0.02, "skirt vertex \(i)") }
        XCTAssertEqual(shell.highest, 6.25, accuracy: 1e-9)
    }

    func testARoundEdgeIsAQuarterCircle() throws {
        let shell = try Shell(spec(square(30), edge: .round, lip: 8), on: cylinder())
        XCTAssertEqual(shell.height(flat: SIMD2(-30, 0)), 0.25, accuracy: 1e-9, "at the edge")
        XCTAssertEqual(shell.height(flat: SIMD2(-26, 0)), 0.25 + 6 * (0.75).squareRoot(), accuracy: 1e-9, "half the lip in")
        XCTAssertEqual(shell.height(flat: SIMD2(-22, 0)), 6.25, accuracy: 1e-9, "the lip in")
        XCTAssertEqual(shell.height(flat: SIMD2(0, 0)), 6.25, accuracy: 1e-9, "the middle")
    }

    func testATaperFallsToArtsLift() throws {
        let shell = try Shell(spec(square(30), edge: .taper, lip: 8), on: cylinder())
        XCTAssertEqual(shell.height(flat: SIMD2(0, 30)), SurfaceArt.lift, accuracy: 1e-9, "at the edge")
        XCTAssertEqual(shell.height(flat: SIMD2(0, 26)), 0.25 + 3, accuracy: 1e-9, "half the lip in")
        XCTAssertEqual(shell.height(flat: SIMD2(0, 22)), 6.25, accuracy: 1e-9, "the lip in")
        // Its rim stands at art's lift, never on the host's own triangles.
        let lowest = (0 ..< shell.topCount).map { fromAxis(shell.mesh.positions[$0]) }.min() ?? 0
        XCTAssertEqual(lowest, 50.25, accuracy: 0.02)
    }

    func testASwellAddsItsRiseAtItsPlaceAndNothingPastItsReach() throws {
        let swells = [ShellSpec.Swell(at: SIMD2(5, 0), rise: 4, reach: 10), ShellSpec.Swell(at: SIMD2(-20, -20), rise: -20, reach: 4)]
        let shell = try Shell(spec(square(30), edge: .wall, swells: swells), on: cylinder())
        XCTAssertEqual(shell.height(flat: SIMD2(5, 0)), 0.25 + 6 + 4, accuracy: 1e-9, "at its place")
        XCTAssertEqual(shell.height(flat: SIMD2(10, 0)), 0.25 + 6 + 4 * 0.75 * 0.75, accuracy: 1e-9, "half its reach away")
        XCTAssertEqual(shell.height(flat: SIMD2(15, 0)), 6.25, accuracy: 1e-9, "at its reach")
        XCTAssertEqual(shell.height(flat: SIMD2(5, 20)), 6.25, accuracy: 1e-9, "past its reach")
        XCTAssertEqual(shell.height(flat: SIMD2(-20, -20)), 0.25, accuracy: 1e-9, "a swell down holds at art's lift")
        XCTAssertEqual(shell.highest, 10.25, accuracy: 0.3)
    }

    func testAHoleHasAnEdgeOfItsOwn() throws {
        let path = CGMutablePath()
        path.addPath(square(30))
        path.addPath(square(10))
        let loft = try cylinder()
        let shell = try Shell(spec(path, evenOdd: true, edge: .round, lip: 4), on: loft)
        let perDegree = loft.tangents(at: SurfaceAddress(0.5, 0)).perDegree
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 0)), 0, "inside the hole")
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 12 / perDegree)), 0.25 + 6 * (0.75).squareRoot(), accuracy: 1e-6, "2 px from the hole's rim")
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 20 / perDegree)), 6.25, accuracy: 1e-6, "between the two rims")
        // The hole has a skirt: more free edges than the square's own.
        let whole = try Shell(spec(square(30), edge: .round, lip: 4), on: loft)
        XCTAssertGreaterThan(shell.mesh.positions.count - shell.topCount, whole.mesh.positions.count - whole.topCount)
    }

    func testABandRoundTheHostIsSewnAtItsSeam() throws {
        let loft = try cylinder()
        let band = CGPath(rect: CGRect(x: -400, y: -10, width: 800, height: 20), transform: nil)
        let shell = try Shell(spec(band, edge: .round, lip: 3), on: loft)
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 180)), 6.25, accuracy: 1e-9, "full height at the seam")
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, -180)), 6.25, accuracy: 1e-9)
        // No free edge runs along the seam: every edge of the top only one triangle has lies on the band's two rims.
        let addresses = try XCTUnwrap(shell.mesh.addresses)
        let perShare = loft.tangents(at: SurfaceAddress(0.5, 0)).perShare
        var free = 0
        for (edge, count) in topEdges(shell) {
            XCTAssertLessThanOrEqual(count, 2)
            guard count == 1 else { continue }
            free += 1
            for end in [edge.x, edge.y] {
                XCTAssertEqual(abs(Double(addresses[Int(end)].x) - 0.5) * perShare, 10, accuracy: 1e-3, "a free edge off the band's rims")
            }
        }
        XCTAssertEqual(free * 4, shell.mesh.positions.count - shell.topCount, "a skirt for each free edge and no other")
        // Its corners at half a turn one way and the other are one corner: no two of the top stand in one place.
        var seen: [SIMD3<Int32>: Int] = [:]
        for i in 0 ..< shell.topCount {
            let p = shell.mesh.positions[i]
            seen[SIMD3(Int32((p.x * 1000).rounded()), Int32((p.y * 1000).rounded()), Int32((p.z * 1000).rounded())), default: 0] += 1
        }
        XCTAssertEqual(seen.values.max(), 1)
        XCTAssertTrue((0 ..< shell.topCount).contains { abs(abs(addresses[$0].y) - 180) < 1e-3 }, "it has corners at the seam")
    }

    func testARegionPastAClosedEndIsSewnAtThePole() throws {
        let loft = try egg()
        // Everything from 10 px below the address up past the crown, all the way round.
        let cap = CGPath(rect: CGRect(x: -1000, y: -1000, width: 2000, height: 1010), transform: nil)
        let shell = try Shell(spec(cap, at: SurfaceAddress(0.7, 0), edge: .round, lip: 3), on: loft)
        XCTAssertEqual(shell.height(at: SurfaceAddress(1, 0)), 6.25, accuracy: 1e-9, "full height at the pole")
        XCTAssertEqual(shell.height(at: SurfaceAddress(1, 137)), 6.25, accuracy: 1e-9)
        let addresses = try XCTUnwrap(shell.mesh.addresses)
        for i in shell.topCount ..< shell.mesh.positions.count { XCTAssertLessThan(addresses[i].x, 0.9, "a skirt at the pole") }
        // One corner at the pole, the egg's crown raised by the height.
        let poles = (0 ..< shell.topCount).filter { addresses[$0].x == 1 }
        XCTAssertEqual(poles.count, 1)
        XCTAssertEqual(Double(shell.mesh.positions[poles[0]].y), 106.25, accuracy: 0.02)
        // And the top is closed over it: its only free edges are its rim below.
        for (edge, count) in topEdges(shell) where count == 1 {
            XCTAssertLessThan(addresses[Int(edge.x)].x, 0.7)
            XCTAssertLessThan(addresses[Int(edge.y)].x, 0.7)
        }
    }

    func testTheTopIsWatertight() throws {
        let loft = try cylinder()
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: -40, y: -25, width: 80, height: 50))
        path.addPath(square(8))
        for edge in ShellSpec.Edge.allCases {
            let shell = try Shell(spec(path, evenOdd: true, edge: edge, lip: 5, maxEdge: 3), on: loft)
            var free = 0
            for (_, count) in topEdges(shell) {
                XCTAssertLessThanOrEqual(count, 2, "\(edge)")
                if count == 1 { free += 1 }
            }
            XCTAssertGreaterThan(free, 20, "\(edge)")
            XCTAssertEqual(free * 4, shell.mesh.positions.count - shell.topCount, "\(edge): a skirt for each free edge and no other")
        }
    }

    func testEveryVertexCarriesItsHostAddress() throws {
        let loft = try egg()
        let swells = [ShellSpec.Swell(at: SIMD2(4, -6), rise: 3, reach: 12)]
        let shell = try Shell(spec(square(24), at: SurfaceAddress(0.6, 30), edge: .taper, lip: 6, swells: swells), on: loft)
        let addresses = try XCTUnwrap(shell.mesh.addresses)
        XCTAssertEqual(addresses.count, shell.mesh.positions.count)
        for i in 0 ..< shell.topCount {
            let here = SurfaceAddress(Double(addresses[i].x), Double(addresses[i].y))
            let (point, normal) = loft.pointAndNormal(at: here)
            let stood = point + normal * shell.height(flat: shell.flat(here))
            XCTAssertLessThanOrEqual(simd_distance(SIMD3<Double>(shell.mesh.positions[i]), stood), 0.02, "top vertex \(i)")
            // And its normal looks out of the host.
            XCTAssertGreaterThan(simd_dot(SIMD3<Double>(shell.mesh.normals[i]), normal), 0, "top vertex \(i)")
        }
    }

    func testHeightOutsideTheRegionIsZero() throws {
        let loft = try cylinder()
        let shell = try Shell(spec(square(20), edge: .wall), on: loft)
        let perDegree = loft.tangents(at: SurfaceAddress(0.5, 0)).perDegree
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 0)), 6.25, accuracy: 1e-9)
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 21 / perDegree)), 0)
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 180)), 0)
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.75, 0)), 0)
        XCTAssertEqual(shell.height(at: SurfaceAddress(0.5, 360 + 5)), 6.25, accuracy: 1e-9, "a turn on is the same place")
    }

    func testARegionThatFillsNothingOnItsHostIsRefused() throws {
        let loft = try cylinder()
        // A square wholly past the cylinder's far end.
        let off = CGPath(rect: CGRect(x: -10, y: -200, width: 20, height: 20), transform: nil)
        XCTAssertThrowsError(try Shell(spec(off), on: loft)) { XCTAssertTrue("\($0)".contains("fills nothing"), "\($0)") }
        XCTAssertThrowsError(try Shell(spec(square(20), rise: 0), on: loft))
    }

    /// Art lifted over a shell stands the shell's height and a quarter px off the host where the shell is, and a
    /// quarter px off it where it has run off the shell; on the bare host it stands a quarter px off throughout. The
    /// cache keeps the two apart.
    func testArtOverAShellStandsAtItsHeight() throws {
        let loft = try cylinder()
        let shell = try Shell(spec(square(20), edge: .wall), on: loft)
        let address = SurfaceAddress(0.5, 0)
        let inside: [SIMD2<Float>] = [SIMD2(-8, -8), SIMD2(8, -8), SIMD2(0, 8)]
        let outside: [SIMD2<Float>] = [SIMD2(28, -8), SIMD2(40, -8), SIMD2(34, 8)]
        let onShell = SurfaceArt.lift(triangles: inside, loft: loft, at: address, tolerance: 0.25, over: shell)
        XCTAssertGreaterThan(onShell.positions.count, 8)
        for p in onShell.positions { XCTAssertEqual(fromAxis(p), 50 + shell.height(at: address) + SurfaceArt.lift, accuracy: 0.02) }
        XCTAssertEqual(shell.height(at: address), 6.25, accuracy: 1e-9)
        for p in SurfaceArt.lift(triangles: outside, loft: loft, at: address, tolerance: 0.25, over: shell).positions { XCTAssertEqual(fromAxis(p), 50.25, accuracy: 0.02) }
        let bare = SurfaceArt.lift(triangles: inside, loft: loft, at: address, tolerance: 0.25)
        for p in bare.positions { XCTAssertEqual(fromAxis(p), 50.25, accuracy: 0.02) }
        // Each corner carries the host's address it stands over, as art on the bare host does.
        XCTAssertEqual(onShell.addresses, bare.addresses)
        XCTAssertEqual(onShell.indices, bare.indices)

        let cache = SurfaceCache()
        let kept = cache.art(triangles: inside, on: loft, at: address, tolerance: 0.25, keep: true, over: shell)
        let made = cache.made
        XCTAssertEqual(cache.art(triangles: inside, on: loft, at: address, tolerance: 0.25, keep: true, over: shell).positions, kept.positions)
        XCTAssertEqual(cache.made, made, "art that rests on a shell is lifted once")
        XCTAssertEqual(cache.art(triangles: inside, on: loft, at: address, tolerance: 0.25, keep: true).positions, bare.positions)
        XCTAssertEqual(cache.made, made + 1, "and art on the bare host is another")
    }

    func testOneSpecMakesOneShell() throws {
        let cache = SurfaceCache()
        let loft = try cylinder()
        let asked = spec(square(20))
        let first = try cache.shell(for: asked, on: loft)
        let made = cache.made
        let again = try cache.shell(for: asked, on: loft)
        XCTAssertEqual(cache.made, made)
        XCTAssertEqual(first.mesh.positions, again.mesh.positions)
        XCTAssertGreaterThan(cache.heldBytes, 0)
        _ = try cache.shell(for: spec(square(21)), on: loft)
        XCTAssertEqual(cache.made, made + 1)
    }
}
