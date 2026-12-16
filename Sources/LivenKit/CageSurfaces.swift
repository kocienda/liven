import Foundation
import LivenEngine
import simd

extension Scene {
    /// A cage as it is made when the movie is read: its points as they rest, landed where their `land` sets them down,
    /// its control points' shares of the parts that carry them, and how its smoothed surface sags at level one, from
    /// which the level any drawn size needs is read without smoothing it again.
    struct CageMade {
        /// The cage with its points as they rest, in its part's space.
        var cage: Cage
        /// Each control point's shares of the carriers; nil where every point goes with the mesh's own part alone.
        var shares: [CarriedShare]?
        /// How far, px of its part's space, the surface smoothed one level sags from its limit at its points as they rest.
        var sag: Double
        /// How much a level shrinks that sag (`CageLimit.rate`).
        var rate: Double
        /// The arrangement smoothed one level, which the level's count of vertices is counted from.
        var one: Cage.Arrangement
        /// Each point's rest place less its written place: where `land` moved it, and zero for a point not landed. A
        /// point a `frame.points` moves is moved by the same, so a landed point keeps its landing as it moves.
        var landedBy: [SIMD3<Double>]

        /// The level the cage is smoothed to at drawn step `step`, px of the picture to one of its part's space.
        func level(step: Int) -> Int {
            CageLimit.level(sag: sag, rate: rate, at: one, step: Double(max(step, 1)))
        }

        /// The cage's surface at drawn step `step`, its control points at `points`, or as they rest where nil; kept by
        /// `SurfaceCache` by the arrangement, the level and the points, so a frame whose points stand as another's did
        /// smooths nothing, and one whose points moved applies the kept map alone.
        func mesh(step: Int, points: [Point3]? = nil) -> SurfaceMesh {
            var placed = cage
            if let points { placed.points = points }
            return SurfaceCache.shared.mesh(for: placed, levels: level(step: step), shares: shares)
        }

        /// The control points in the frame, for `framed` points given in its part's space as written: each moved by
        /// how far its landing moved it at rest. Nil where `framed` is not one point in depth for each control point.
        func points(framed: [Bingo.Value]) -> [Point3]? {
            guard framed.count == cage.points.count else { return nil }
            var out: [Point3] = []
            out.reserveCapacity(framed.count)
            for (k, v) in framed.enumerated() {
                guard case .point3(let x, let y, let z) = v, x.isFinite, y.isFinite, z.isFinite else { return nil }
                out.append(Point3(SIMD3(x, y, z) + landedBy[k]))
            }
            return out
        }
    }

    /// Cage `n` made once the meshes its points land on are made: its points set down and their shares derived
    /// (`cagePoints`), its surface smoothed one level, and the sag that level stands within, read once so a drawn
    /// size's level is chosen with no further smoothing. Nil while a mesh a point lands on waits to be made.
    static func cageRooted(_ n: Int, sources: CageSources, actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig],
                           out: [Int: Rooted]) throws -> Rooted? {
        guard let caged = (actors[n].shape as? MeshShape)?.cage,
              let resting = try cagePoints(n, sources: sources, actors: actors, places: places, useRigs: useRigs, out: out) else { return nil }
        let cage: Cage
        do {
            cage = try Cage(points: resting.points.map { Point3($0) }, arrangement: caged.cage.arrangement)
        } catch {
            throw LivenError("`\(sources.path)`: \(error)")
        }
        let one = SurfaceCache.shared.cageSurface(for: cage.arrangement, levels: 1).limit
        let two = SurfaceCache.shared.cageSurface(for: cage.arrangement, levels: 2).limit
        let made = CageMade(cage: cage, shares: resting.shares, sag: one.sag(for: cage.points, finer: two), rate: CageLimit.rate(of: one.map.arrangement),
                            one: one.map.arrangement, landedBy: zip(resting.points, caged.cage.points).map { $0 - $1.vector })
        return Rooted(loft: nil, mesh: made.mesh(step: 1), carried: resting.carried, cage: made)
    }

    /// Every cage of `cages` made, by shape index, into `out`: after the meshes no wrap, landing or cast reaches, which
    /// are all a cage's points land on, and before the wraps, landings and casts, which may read a cage as a source.
    /// A cage one of whose points lands on a mesh that waits waits with it.
    static func makeCages(_ cages: [Int: CageSources], actors: [Actor], places: [Int: FormPlace], useRigs: [Int: UseRig], into out: inout [Int: Rooted]) throws {
        for n in cages.keys.sorted() {
            if let made = try cageRooted(n, sources: cages[n]!, actors: actors, places: places, useRigs: useRigs, out: out) { out[n] = made }
        }
    }

    /// The points a `frame.points` gives cage `n` in pose `p`, moved as the cage's landing moved them at rest; nil
    /// for any other mesh, and where the formula gave no list of one point in depth a control point.
    func framedCagePoints(_ n: Int, _ p: Pose) -> [Point3]? {
        guard case .list(let framed)? = p.framed["points"], let made = rootedMeshes[n]?.cage else { return nil }
        return made.points(framed: framed)
    }
}
