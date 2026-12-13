@testable import LivenEngine
import simd
import XCTest

/// The open edges of a surface written as rings in space: no cap at either end, and a wall under each by its `rim`.
final class FreeLoftEdgeTests: XCTestCase {
    let rows = 12, around = 64

    func band(rim: Double, hollow: Double = 0, reliefs: [ReliefSpec] = []) throws -> Loft {
        var spec = FreeLoftTests.spec(rows: rows, around: around, FreeLoftTests.band(rows: rows, around: around, radius: 40), rim: rim)
        spec.hollow = hollow
        spec.reliefs = reliefs
        return try Loft(spec)
    }

    /// A raised patch in the middle of the band, far from both edges.
    var patch: ReliefSpec {
        ReliefSpec(address: SurfaceAddress(0.5, 90), region: ReliefSpec.area(CGPath(ellipseIn: CGRect(x: -6, y: -6, width: 12, height: 12), transform: nil)),
                   rise: 3, edge: .taper, lip: 3, tolerance: 0.25)
    }

    /// The mesh's boundary, its edges of one triangle with vertices that stand at one place read as one, as closed
    /// loops: how many edges each loop has.
    func boundaryLoops(of mesh: SurfaceMesh) -> [Int] {
        struct Place: Hashable { var x: UInt32, y: UInt32, z: UInt32 }
        var ids: [Place: Int] = [:]
        let welded = mesh.positions.map { p -> Int in
            let place = Place(x: p.x.bitPattern, y: p.y.bitPattern, z: p.z.bitPattern)
            if let id = ids[place] { return id }
            ids[place] = ids.count
            return ids.count - 1
        }
        struct Edge: Hashable { var a: Int, b: Int }
        var uses: [Edge: Int] = [:]
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let v = (0 ..< 3).map { welded[Int(mesh.indices[t + $0])] }
            for k in 0 ..< 3 {
                let a = v[k], b = v[(k + 1) % 3]
                uses[Edge(a: min(a, b), b: max(a, b)), default: 0] += 1
            }
        }
        var next: [Int: [Int]] = [:]
        for (edge, count) in uses where count == 1 {
            next[edge.a, default: []].append(edge.b)
            next[edge.b, default: []].append(edge.a)
        }
        // Every boundary vertex joins two boundary edges, or the boundary is no set of closed loops.
        guard next.values.allSatisfy({ $0.count == 2 }) else { return [] }
        var seen = Set<Int>(), loops: [Int] = []
        for start in next.keys.sorted() where !seen.contains(start) {
            var count = 0, at = start, from = -1
            repeat {
                seen.insert(at)
                let to = next[at]!.first { $0 != from } ?? next[at]![0]
                from = at
                at = to
                count += 1
            } while at != start && count <= mesh.positions.count
            loops.append(count)
        }
        return loops.sorted()
    }

    func testWithNoRimTheEdgesAreBare() throws {
        let loft = try band(rim: 0)
        let mesh = loft.mesh()
        XCTAssertEqual(boundaryLoops(of: mesh), [around, around])
        XCTAssertEqual(loft.laid()?.edgeWalls.count, 0)
        XCTAssertNil(mesh.sunk)
    }

    func testARimHangsAWallUnderEachEdge() throws {
        let loft = try band(rim: 3)
        let mesh = loft.mesh()
        let walls = try XCTUnwrap(loft.laid()?.edgeWalls)
        XCTAssertEqual(walls.count, 2)
        // The boundary is still two loops, now the walls' feet.
        XCTAssertEqual(boundaryLoops(of: mesh), [around, around])
        let addresses = try XCTUnwrap(mesh.addresses)
        var firstWall = mesh.positions.count
        for wall in walls {
            XCTAssertEqual(wall.count, around + 1)
            firstWall = min(firstWall, wall.top)
            for i in 0 ..< wall.count {
                let at = SurfaceAddress(Double(addresses[wall.top + i].x), Double(addresses[wall.top + i].y))
                XCTAssertEqual(addresses[wall.foot + i], addresses[wall.top + i])
                let top = SIMD3<Double>(mesh.positions[wall.top + i]), foot = SIMD3<Double>(mesh.positions[wall.foot + i])
                XCTAssertLessThan(simd_distance(top, loft.point(at: at).vector), 1e-4)
                // Each foot stands the rim's depth from its top, against the normal the rings give there.
                XCTAssertLessThan(simd_distance(foot, top - 3 * loft.ringedNormal(at: at)), 1e-4)
            }
        }
        // Every wall triangle faces out of the surface past its edge.
        var wallTriangles = 0
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let v = (0 ..< 3).map { Int(mesh.indices[t + $0]) }
            guard v.allSatisfy({ $0 >= firstWall }) else { continue }
            wallTriangles += 1
            let p = v.map { SIMD3<Double>(mesh.positions[$0]) }
            let face = simd_normalize(simd_cross(p[1] - p[0], p[2] - p[0]))
            let along = Double(addresses[v[0]].x), degrees = v.map { Double(addresses[$0].y) }.reduce(0, +) / 3
            let inside = along < 0.5 ? 0.02 : 0.98
            let past = loft.point(at: SurfaceAddress(along, degrees)).vector - loft.point(at: SurfaceAddress(inside, degrees)).vector
            XCTAssertGreaterThan(simd_dot(face, simd_normalize(past)), 0.5, "triangle \(t / 3)")
            for k in v { XCTAssertGreaterThan(simd_dot(SIMD3<Double>(mesh.normals[k]), face), 0.9) }
        }
        XCTAssertEqual(wallTriangles, 2 * 2 * around)
    }

    func testAWallIsTonedByHollow() throws {
        XCTAssertNil(try band(rim: 3).mesh().sunk)
        let loft = try band(rim: 3, hollow: 2)
        let mesh = loft.mesh()
        let sunk = try XCTUnwrap(mesh.sunk)
        let walls = try XCTUnwrap(loft.laid()?.edgeWalls)
        XCTAssertEqual(walls.count, 2)
        for wall in walls {
            for i in 0 ..< wall.count {
                XCTAssertEqual(sunk[wall.top + i], 1, accuracy: 1e-4)
                XCTAssertEqual(sunk[wall.foot + i], 2.5, accuracy: 1e-4)
            }
        }
        // The skin itself is sunk nowhere.
        for i in 0 ..< walls.map(\.top).min()! { XCTAssertEqual(sunk[i], 0, accuracy: 1e-3) }
    }

    func testAMovingRiseLeavesTheWallsTonedAsWritten() throws {
        let loft = try band(rim: 3, hollow: 2, reliefs: [patch])
        let base = loft.mesh()
        let walls = try XCTUnwrap(loft.laid()?.edgeWalls)
        XCTAssertEqual(walls.count, 2)
        let written = try XCTUnwrap(base.sunk)
        for rise in [0.0, 1.5, 5] {
            let (_, mesh) = try XCTUnwrap(loft.risen([rise], mesh: base))
            let sunk = try XCTUnwrap(mesh.sunk)
            XCTAssertEqual(mesh.positions.count, base.positions.count)
            for wall in walls {
                for i in 0 ..< wall.count {
                    XCTAssertEqual(sunk[wall.top + i], written[wall.top + i], "rise \(rise)")
                    XCTAssertEqual(sunk[wall.foot + i], written[wall.foot + i], "rise \(rise)")
                    XCTAssertEqual(sunk[wall.top + i], 1, accuracy: 1e-4)
                    XCTAssertEqual(mesh.positions[wall.foot + i], base.positions[wall.foot + i])
                }
            }
        }
    }

    /// A relief that reaches an edge creases the edge's own line, and the wall meets it vertex for vertex.
    func testAReliefAcrossAnEdgeLeavesItsWallWhole() throws {
        var edge = patch
        edge.address = SurfaceAddress(0.04, 90)
        let loft = try band(rim: 3, hollow: 2, reliefs: [edge])
        let base = loft.mesh()
        let (risen, mesh) = try XCTUnwrap(loft.risen([6], mesh: base))
        let walls = try XCTUnwrap(risen.laid()?.edgeWalls)
        let addresses = try XCTUnwrap(mesh.addresses), sunk = try XCTUnwrap(mesh.sunk)
        // The same surface with no rim: its two edges, the first with the crease's vertices on it. The walls leave
        // no other edge open, so nothing stands between an edge and its wall.
        let bare = boundaryLoops(of: try band(rim: 0, reliefs: [edge]).mesh())
        XCTAssertEqual(bare.filter { $0 >= around }.count, 2)
        XCTAssertGreaterThan(try XCTUnwrap(bare.last), around)
        XCTAssertEqual(boundaryLoops(of: base), bare)
        XCTAssertEqual(boundaryLoops(of: mesh), bare)
        XCTAssertEqual(walls.map { $0.count - 1 }.sorted(), bare.filter { $0 >= around })
        for wall in walls {
            for i in 0 ..< wall.count {
                let at = SurfaceAddress(Double(addresses[wall.top + i].x), Double(addresses[wall.top + i].y))
                let top = SIMD3<Double>(mesh.positions[wall.top + i])
                XCTAssertLessThan(simd_distance(top, risen.point(at: at).vector), 1e-3)
                XCTAssertLessThan(simd_distance(SIMD3<Double>(mesh.positions[wall.foot + i]), top - 3 * risen.ringedNormal(at: at)), 1e-3)
                XCTAssertEqual(sunk[wall.foot + i] - sunk[wall.top + i], 1.5, accuracy: 1e-4)
            }
        }
    }
}
