import Foundation
import simd
import LivenEngine

extension Scene {
    /// Mesh `n`'s `surface`, made for `step` in its own space (its part's, or a slab's own), given each vertex's open
    /// share: the hemisphere about its normal cast within `reach`, px in its member's own space, against every mesh of
    /// its use as it rests (`occluders`), each ray that meets one of them giving back the light that mesh bounces by
    /// its albedo (`Occlusion.bounce`). The cast is made once for what it is cast from and kept by `SurfaceCache`, so
    /// a load that moves none of those triangles, warm or cold, casts nothing again. It stands still while the use's
    /// parts move: a lid that closes carries the shares it had at rest.
    func opened(_ n: Int, _ surface: SurfaceMesh, step: Int, reach: Double, own: Transform3 = .identity) -> SurfaceMesh {
        guard !surface.positions.isEmpty, let (sources, itself, albedos) = occluders(of: n, step: step, own: own) else { return surface }
        let key = OcclusionKey(surface: surface, sources: sources, own: itself, reach: reach, albedos: albedos)
        let shares = SurfaceCache.shared.open(for: key, surface: surface) { sources }
        return shares.count == surface.positions.count ? surface.opened(shares) : surface
    }

    /// Every mesh of the use mesh `n` is drawn in, itself among them, as each rests: its surface sampled for `step`
    /// with no shares cast (`sizedBare`), or a slab's as cut, placed into `n`'s own space by the member's skeleton at
    /// rest, `own` the place of that space in `n`'s part. In shape order, so a cast is the same each load, with the
    /// place of `n`'s own among them. A mesh a `frame` formula draws at less than full opacity is left out of the others' casts:
    /// the cast is made once, and a skin faded away to show what is under it must not leave its darkening there. Nil
    /// where `n` stands in no use. Beside each, its albedo: its written color's linear luminance, which is what its
    /// surface bounces back into the hollows it closes.
    func occluders(of n: Int, step: Int, own: Transform3 = .identity) -> (sources: [WrapSource], itself: Int?, albedos: [Double])? {
        guard let place = formPlaces[n] else { return nil }
        let rest = useRigs[place.use].map { $0.skeleton.worlds(root: .identity, turns: []) }
        func partRest(_ p: Int) -> Transform3 { rest.flatMap { p < $0.count ? $0[p] : nil } ?? .identity }
        /// Whether mesh `m` is ever drawn at less than full opacity: a `frame` formula of its opacity that moves, or
        /// still ones that hold it below 1. A still formula of 1, a moving param left at its default, fades nothing.
        func fades(_ m: Int) -> Bool {
            guard let chain = actors[m].frame["opacity"], !chain.isEmpty else { return false }
            var pose = Bingo.Value.number(1)
            for link in chain {
                guard link.inputs.still,
                      let value = try? link.evaluate(t: 0, pose: pose, read: { _ in throw LivenError("") }, strict: false)
                else { return true }
                pose = value
            }
            if case .number(let v) = pose { return v < 1 }
            return true
        }
        guard let into = (partRest(place.part) * own).inverse else { return nil }
        var sources: [WrapSource] = []
        var albedos: [Double] = []
        var itself: Int?
        for m in formPlaces.keys.sorted() {
            guard let at = formPlaces[m], at.use == place.use, let mesh = actors[m].shape as? MeshShape,
                  m == n || !fades(m) else { continue }
            let surface: SurfaceMesh
            var slab = Transform3.identity
            if let made = sizedBare(m, step: step) {
                surface = made.mesh
            } else if mesh.thick != nil {
                surface = mesh.mesh
                slab = mesh.place ?? .identity
            } else {
                continue
            }
            guard !surface.indices.isEmpty else { continue }
            if m == n { itself = sources.count }
            sources.append(WrapSource(mesh: surface, place: (into * partRest(at.part) * slab).matrix, depth: 0))
            albedos.append(Self.albedo(of: mesh.paint))
        }
        return (sources, itself, albedos)
    }

    /// A paint's albedo, its fill's linear luminance from 0 to 1; 0 for a paint with no flat color.
    static func albedo(of paint: Paint) -> Double {
        guard case .color(let c)? = paint.fill else { return 0 }
        let k = Ink.components(c).prefix(3).map(Shade.linear)
        return min(max(0.2126 * k[0] + 0.7152 * k[1] + 0.0722 * k[2], 0), 1)
    }

    /// Slab `n` as it is drawn for `step`: its surface with its open shares where its lit finish casts them, else nil
    /// for the surface as cut.
    func openedSlab(_ n: Int, _ mesh: MeshShape, step: Int) -> SurfaceMesh? {
        guard mesh.thick != nil, let finish = mesh.finish, finish.occlusion > 0 else { return nil }
        return slabsOpened.answer(n, step: step) {
            opened(n, mesh.mesh, step: step, reach: finish.reach, own: mesh.place ?? .identity)
        }
    }

    /// Each lit slab's surface with its open shares, by shape and step, made once (`openedSlab`).
    final class SlabOpenKeep {
        private struct Key: Hashable {
            var shape: Int
            var step: Int
        }

        private let lock = NSLock()
        private var kept: [Key: SurfaceMesh] = [:]

        func answer(_ n: Int, step: Int, _ make: () -> SurfaceMesh) -> SurfaceMesh {
            let key = Key(shape: n, step: step)
            lock.lock()
            if let known = kept[key] {
                lock.unlock()
                return known
            }
            lock.unlock()
            let made = make()
            lock.lock()
            defer { lock.unlock() }
            if let known = kept[key] { return known }
            kept[key] = made
            return made
        }
    }
}
