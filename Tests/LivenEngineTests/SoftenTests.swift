import CoreGraphics
@testable import LivenEngine
import simd
import XCTest

/// A loft painted softened, by numbers: its grid's normals smoothed over a distance on its own surface, its shape
/// untouched.
final class SoftenTests: XCTestCase {
    /// A map of one distance at every place of `rows` by `around`, but `inside` from the share `from` to `to` along.
    func map(_ distance: Double, _ inside: Double? = nil, from: Double = 0, to: Double = 0, rows: Int = 65, around: Int = 16) -> SoftenMap {
        SoftenMap(rows: rows, around: around, distances: (0 ..< rows * around).map {
            let along = Double($0 / around) / Double(rows - 1)
            return inside != nil && along >= from && along <= to ? inside! : distance
        })!
    }

    func testAMapGivesItsDistanceBetweenItsPlaces() throws {
        let m = try XCTUnwrap(SoftenMap(rows: 2, around: 4, distances: [0, 10, 20, 30, 40, 50, 60, 70]))
        XCTAssertEqual(m.distance(along: 0, degrees: 0), 0)
        XCTAssertEqual(m.distance(along: 0, degrees: 45), 5, accuracy: 1e-9)
        XCTAssertEqual(m.distance(along: 0, degrees: 315), 15, accuracy: 1e-9, "the last place blends round the seam to the first")
        XCTAssertEqual(m.distance(along: 0, degrees: 360), 0, accuracy: 1e-9)
        XCTAssertEqual(m.distance(along: 0, degrees: -90), 30, accuracy: 1e-9)
        XCTAssertEqual(m.distance(along: 0.5, degrees: 90), 30, accuracy: 1e-9)
        XCTAssertEqual(m.distance(along: 2, degrees: 90), 50, "past an end it is the end's")
        XCTAssertNil(SoftenMap(rows: 2, around: 4, distances: [0, 1, 2]))
        XCTAssertNil(SoftenMap(rows: 2, around: 3, distances: [0, 1, 2, 3, -1, 5]))
        XCTAssertNil(SoftenMap(rows: 1, around: 3, distances: [0, 1, 2]))
    }

    /// A map of one distance everywhere is that distance.
    func testAMapOfOneDistanceIsThatDistance() throws {
        var mapped = ridged()
        mapped.softenMap = map(80)
        let a = try Loft(ridged(soften: 80)).mesh(), b = try Loft(mapped).mesh()
        XCTAssertEqual(a.positions, b.positions)
        for k in a.normals.indices { XCTAssertLessThan(angle(a.normals[k], b.normals[k]), 0.01) }
    }

    /// A map softens where it gives a distance and leaves what it gives none: the ridge keeps its lean under a map
    /// that is 0 across it and 80 px elsewhere, and loses it under one that is 80 across it.
    func testAMapKeepsWhatItGivesNoDistance() throws {
        let plain = lean(try Loft(ridged()))
        var kept = ridged(), lost = ridged()
        kept.softenMap = map(80, 0, from: 0.4, to: 0.6)
        lost.softenMap = map(0, 80, from: 0.4, to: 0.6)
        XCTAssertTrue(kept.softens)
        XCTAssertGreaterThan(lean(try Loft(kept)), plain * 0.95, "the ridge stands where the map gives no distance")
        XCTAssertLessThan(lean(try Loft(lost)), plain / 3, "and is smoothed where it gives one")
        // A map of no distance anywhere paints the mesh as it was.
        var none = ridged()
        none.softenMap = map(0)
        let a = try Loft(ridged()).mesh(), b = try Loft(none).mesh()
        for k in a.normals.indices { XCTAssertLessThan(angle(a.normals[k], b.normals[k]), 0.01) }
        XCTAssertNotEqual(kept, ridged(), "a mapped spec shares no surface with the plain one")
    }

    func angle(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Double {
        let a = SIMD3<Double>(a), b = SIMD3<Double>(b)
        return atan2(simd_length(simd_cross(a, b)), simd_dot(a, b)) * 180 / .pi
    }

    /// A tube up the y axis, 400 px long and 100 in radius, with a ridge round its middle 4 px high and 48 long.
    func ridged(around: Int = 64, steps: Int = 8, soften: Double = 0) -> LoftSpec {
        let stations = [(0.0, 200.0), (0.44, 200), (0.5, 208), (0.56, 200), (1, 200)].map {
            LoftSpec.Station(at: $0.0, ring: .ellipse(w: $0.1, d: $0.1))
        }
        var spec = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 400, 0)], stations: stations, around: around, steps: steps)
        spec.soften = soften
        return spec
    }

    /// How far, in degrees, a tube's grid normals lean along its axis at most: 0 for a plain tube.
    func lean(_ loft: Loft) -> Double {
        let mesh = loft.mesh(), grid = loft.gridSize.around * loft.gridSize.along
        return (0 ..< grid).reduce(0) { max($0, abs(asin(Double(min(max(mesh.normals[$1].y, -1), 1)))) * 180 / .pi) }
    }

    func testASpecWithNoSoftenIsTheMeshItWas() throws {
        var zero = ridged()
        zero.soften = 0
        let plain = try Loft(ridged()).mesh(), same = try Loft(zero).mesh()
        XCTAssertEqual(plain.positions, same.positions)
        XCTAssertEqual(plain.normals, same.normals)
        XCTAssertEqual(plain.indices, same.indices)
    }

    func testSofteningMovesNoPointOfTheSurface() throws {
        let plain = try Loft(ridged()), soft = try Loft(ridged(soften: 80))
        let a = plain.mesh(), b = soft.mesh()
        XCTAssertEqual(a.positions, b.positions)
        XCTAssertEqual(a.indices, b.indices)
        XCTAssertEqual(a.addresses, b.addresses)
        XCTAssertNotEqual(a.normals, b.normals)
        XCTAssertEqual(plain.bounds.min.vector, soft.bounds.min.vector)
        XCTAssertEqual(plain.bounds.max.vector, soft.bounds.max.vector)
        for along in [0.2, 0.47, 0.5, 0.9] {
            let at = SurfaceAddress(along, 33)
            XCTAssertEqual(plain.point(at: at).vector, soft.point(at: at).vector)
            XCTAssertEqual(plain.normal(at: at).vector, soft.normal(at: at).vector, "the surface's own normal is not the painted one")
        }
    }

    func testABumpSmallerThanTheDistanceTurnsItsNormalsFarLess() throws {
        let plain = lean(try Loft(ridged())), soft = lean(try Loft(ridged(soften: 80)))
        XCTAssertGreaterThan(plain, 8, "the ridge leans its normals \(plain)°")
        XCTAssertLessThan(soft, plain / 3, "softened over 80 px they lean \(soft)° of \(plain)°")
        // A distance far under the ridge's size leaves it standing.
        let slight = lean(try Loft(ridged(soften: 4)))
        XCTAssertGreaterThan(slight, plain * 0.8, "softened over 4 px they lean \(slight)° of \(plain)°")
    }

    /// Art takes the softened normal where it lies, since it is painted with the grid's.
    func testThePaintedNormalIsTheSoftenedOne() throws {
        let plain = try Loft(ridged()), soft = try Loft(ridged(soften: 80))
        var most = 0.0, mostSoft = 0.0
        for k in 0 ... 40 {
            let at = SurfaceAddress(0.42 + 0.16 * Double(k) / 40, 71.3)
            most = max(most, abs(asin(plain.paintedNormal(at: at).vector.y)) * 180 / .pi)
            mostSoft = max(mostSoft, abs(asin(soft.paintedNormal(at: at).vector.y)) * 180 / .pi)
        }
        XCTAssertGreaterThan(most, 8)
        XCTAssertLessThan(mostSoft, most / 3)
    }

    /// The distance is the surface's own px: a grid laid twice as close softens over the same stretch of it.
    func testAGridLaidCloserSoftensOverTheSameDistance() throws {
        let coarse = try Loft(ridged(around: 64, steps: 12, soften: 80)), fine = try Loft(ridged(around: 128, steps: 24, soften: 80))
        var worst = 0.0
        for k in 0 ... 60 {
            let at = SurfaceAddress(0.3 + 0.4 * Double(k) / 60, 12.5 + 5 * Double(k))
            worst = max(worst, angle(SIMD3<Float>(coarse.paintedNormal(at: at).vector), SIMD3<Float>(fine.paintedNormal(at: at).vector)))
        }
        XCTAssertLessThan(worst, 0.5, "the two grids' softened normals differ by \(worst)°")
    }

    /// A tube with a bump on one side, 6 px high over 3 of its 48 radii, centered `at` radii round from its front.
    func bumped(at: Int, soften: Double) -> LoftSpec {
        var radii = [Double](repeating: 100, count: 48)
        for (off, rise) in [(-1, 3.0), (0, 6), (1, 3)] { radii[(at + off + 48) % 48] += rise }
        let stations = [0.0, 1].map { LoftSpec.Station(at: $0, ring: .radii(radii)) }
        var spec = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 200, 0)], stations: stations, around: 96, steps: 4)
        spec.soften = soften
        return spec
    }

    /// A bump across the seam, where the columns wrap from the last to the first, is softened as the same bump half
    /// a turn round is.
    func testARowWrapsRoundTheSeam() throws {
        let seam = try Loft(bumped(at: 0, soften: 80)).mesh(), middle = try Loft(bumped(at: 24, soften: 80)).mesh()
        let plain = try Loft(bumped(at: 0, soften: 0)).mesh()
        let around = 96, row = 2 * around
        var worst = 0.0, turned = 0.0, softTurned = 0.0
        for c in 0 ..< around {
            let n = seam.normals[row + c], m = middle.normals[row + (c + around / 2) % around]
            worst = max(worst, angle(n, SIMD3(-m.x, m.y, -m.z)))
            let out = simd_normalize(SIMD3<Float>(plain.positions[row + c].x, 0, plain.positions[row + c].z))
            turned = max(turned, angle(plain.normals[row + c], out))
            softTurned = max(softTurned, angle(n, out))
        }
        XCTAssertLessThan(worst, 1e-3, "the bump on the seam is softened \(worst)° off the bump half a turn round")
        XCTAssertGreaterThan(turned, 15)
        XCTAssertLessThan(softTurned, turned / 3, "softened, the bump on the seam turns its normals \(softTurned)° of \(turned)°")
    }

    /// Rings about the y axis written in space: a flat sheet going out, a tight turn, and the same sheet coming back
    /// in 3 px above it, so the two sheets stand 3 px apart in space and 100 px and more apart on the surface.
    func hairpin(soften: Double) -> (spec: LoftSpec, rows: Int, around: Int) {
        let around = 32
        var profile: [(far: Double, high: Double)] = stride(from: 40.0, through: 120, by: 10).map { ($0, 0) }
        profile.append((126, 1.5))
        profile += stride(from: 120.0, through: 40, by: -10).map { ($0, 3) }
        var points: [SIMD3<Double>] = []
        for (far, high) in profile {
            for c in 0 ..< around {
                let theta = 2 * Double.pi * Double(c) / Double(around)
                points.append(SIMD3(far * sin(theta), high, far * cos(theta)))
            }
        }
        var spec = LoftSpec(free: LoftSpec.Free(rows: profile.count, around: around, points: FreePoints(points)), steps: 2)
        spec.soften = soften
        return (spec, profile.count, around)
    }

    /// A surface of rings in space is softened too, and a fold's two sides, near in space and far on the surface,
    /// are not mixed: each sheet's middle keeps the normals it had, facing opposite ways.
    func testAFoldsTwoSidesAreNotMixed() throws {
        let made = hairpin(soften: 30), around = made.around
        let plain = try Loft(hairpin(soften: 0).spec).mesh(), soft = try Loft(made.spec).mesh()
        XCTAssertEqual(plain.positions, soft.positions)
        // The grid lays two rows a written ring: the lower sheet's middle is rings 3 to 5 and the upper's 13 to 15.
        var worst = 0.0, facing: Float = -1
        for ring in [3, 4, 5] {
            for c in 0 ..< around {
                let low = ring * 2 * around + c, high = (18 - ring) * 2 * around + c
                XCTAssertLessThan(simd_distance(soft.positions[low], soft.positions[high]), 3.01)
                worst = max(worst, angle(plain.normals[low], soft.normals[low]), angle(plain.normals[high], soft.normals[high]))
                facing = max(facing, simd_dot(soft.normals[low], soft.normals[high]))
            }
        }
        XCTAssertLessThan(worst, 0.05, "a sheet's middle turned \(worst)° under a fold 3 px off it")
        XCTAssertLessThan(facing, -0.99, "the two sheets face opposite ways")
        // The turn itself, rings of the same surface, is softened.
        let turned = (16 * around ..< 21 * around).reduce(0) { max($0, angle(plain.normals[$1], soft.normals[$1])) }
        XCTAssertGreaterThan(turned, 1)
    }

    /// A ball about the origin, its poles on the y axis, each end closed at a point.
    func ball(soften: Double) -> LoftSpec {
        let radius = 100.0, count = 24
        let stations: [LoftSpec.Station] = (0 ... count).map { k in
            let y = -cos(Double.pi * Double(k) / Double(count)), wide = k == 0 || k == count ? 0 : 2 * radius * (1 - y * y).squareRoot()
            return LoftSpec.Station(at: (y + 1) / 2, ring: .ellipse(w: wide, d: wide))
        }
        var spec = LoftSpec(axis: [Point3(0, -radius, 0), Point3(0, radius, 0)], stations: stations, around: 48, steps: 2)
        spec.soften = soften
        return spec
    }

    /// A ball is as round softened as it was: a column is walked on across a pole, so the normals about a pole lean
    /// no way, and a ring smaller than the distance keeps facing out.
    func testABallKeepsItsNormalsAcrossItsPoles() throws {
        let plain = try Loft(ball(soften: 0)), soft = try Loft(ball(soften: 40))
        let a = plain.mesh(), b = soft.mesh(), grid = plain.gridSize.around * plain.gridSize.along
        var worst = 0.0
        for i in 0 ..< grid { worst = max(worst, angle(a.normals[i], b.normals[i])) }
        XCTAssertLessThan(worst, 3, "a ball's softened normals turned \(worst)°")
    }

    /// A softened surface stood again at another rise is painted as the surface lofted at that rise, and where the
    /// rise does not reach, to the bit as it was.
    func testARisenSurfaceIsSoftenedAsOneLoftedAtItsRises() throws {
        let square = CGPath(rect: CGRect(x: -10, y: -10, width: 20, height: 20), transform: nil)
        var spec = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 200, 0)], stations: [0.0, 1].map { LoftSpec.Station(at: $0, ring: .ellipse(w: 100, d: 100)) }, around: 96, steps: 48)
        spec.reliefs = [ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square), rise: 2, edge: .round, lip: 4, tolerance: 0.25)]
        spec.soften = 12
        let loft = try Loft(spec), base = loft.mesh()
        let (risen, mesh) = try XCTUnwrap(loft.risen([5], mesh: base))
        var high = spec
        high.reliefs[0].rise = 5
        let whole = try Loft(high).mesh()
        XCTAssertEqual(mesh.positions.count, whole.positions.count)
        XCTAssertEqual(mesh.indices, whole.indices)
        let grid = loft.gridSize.around * loft.gridSize.along
        var worst = 0.0, off: Float = 0, kept = 0, changed = 0
        for i in 0 ..< grid {
            worst = max(worst, angle(mesh.normals[i], whole.normals[i]))
            off = max(off, simd_distance(mesh.positions[i], whole.positions[i]))
            if mesh.normals[i] == base.normals[i] { kept += 1 } else { changed += 1 }
        }
        XCTAssertLessThan(off, 1e-3)
        XCTAssertLessThan(worst, 0.2, "the risen surface's softened normals are \(worst)° off the lofted one's")
        XCTAssertGreaterThan(changed, 20)
        XCTAssertGreaterThan(kept, grid / 2, "a rise changed the normals of \(changed) of \(grid) vertices")
        // Round the back, where the rise reaches nothing, the lofted surface's normals are the written one's too.
        let around = loft.gridSize.around
        for r in 0 ..< loft.gridSize.along {
            let i = r * around + around / 2
            XCTAssertEqual(mesh.normals[i], base.normals[i])
            XCTAssertEqual(whole.normals[i], base.normals[i])
        }
        // And the art over it is painted with what the risen surface is.
        let at = SurfaceAddress(0.5, 3)
        XCTAssertLessThan(angle(SIMD3<Float>(risen.paintedNormal(at: at).vector), SIMD3<Float>(try Loft(high).paintedNormal(at: at).vector)), 0.2)
    }

    /// A taper relief's fall is creased into the grid, each crossing a vertex of its own. On a softened surface those
    /// vertices are painted as the grid about them is, so the fall's creases draw no line of another tone.
    func testATaperReliefsCreasesAreSoftenedWithTheGrid() throws {
        let square = CGPath(rect: CGRect(x: -10, y: -10, width: 20, height: 20), transform: nil)
        var spec = LoftSpec(axis: [Point3(0, 0, 0), Point3(0, 200, 0)], stations: [0.0, 1].map { LoftSpec.Station(at: $0, ring: .ellipse(w: 100, d: 100)) }, around: 96, steps: 48)
        spec.reliefs = [ReliefSpec(address: SurfaceAddress(0.5, 0), region: ReliefSpec.area(square), rise: 3, edge: .taper, lip: 4, tolerance: 0.25)]
        func worst(_ spec: LoftSpec) throws -> (off: Double, added: Int) {
            let loft = try Loft(spec), mesh = loft.mesh(), grid = loft.gridSize.around * loft.gridSize.along
            var off = 0.0, added = 0
            for i in grid ..< mesh.positions.count where abs(mesh.addresses[i].x - 0.5) < 0.2 && (mesh.addresses[i].y < 60 || mesh.addresses[i].y > 300) {
                added += 1
                let painted = loft.paintedNormal(at: SurfaceAddress(Double(mesh.addresses[i].x), Double(mesh.addresses[i].y)))
                off = max(off, angle(mesh.normals[i], SIMD3<Float>(painted.vector)))
            }
            return (off, added)
        }
        spec.soften = 40
        let soft = try worst(spec)
        XCTAssertGreaterThan(soft.added, 20, "the fall is creased into the grid")
        XCTAssertLessThan(soft.off, 3, "a crease's vertex is painted \(soft.off)° off the softened grid about it")
    }

    /// The pass costs a grid's vertices times the neighbors within the distance, and no more.
    func testSofteningALargeGridIsCheap() throws {
        let spec = ridged(around: 256, steps: 60, soften: 40)
        let cost = try cpuSeconds { _ = try Loft(spec) }.seconds
        XCTAssertLessThan(cost, 20, "a softened grid of 61,000 vertices took \(cost) s of processor time")
    }
}
