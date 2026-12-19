import CoreGraphics
import Foundation
import simd
import LivenEngine

/// A member's surfaces as they stand at a moment, placed and sampled for the size they are drawn at, with each
/// vertex's address on its surface and its point in the member's own space: the one value `liven measure`'s measures
/// read. Nothing is painted to make it; each vertex is carried by its bones, its carriers and its press exactly as the
/// vertex shader carries it, and then set in the world by its surface's place.
public struct SurfaceReading {
    /// One surface as it is drawn.
    public struct Surface {
        /// Its shape's `id`, scoped as the movie knows it, or `shape <n>` for one with none.
        public var name: String
        /// `relief loft`, `plain loft`, `rings in space`, `cage`, `slab`, `shell` or `art`, as `SurfaceListing` names them.
        public var kind: String
        /// The step of the size it is drawn at.
        public var step: Int
        /// Each vertex in the world, as it is drawn.
        public var points: [SIMD3<Double>]
        /// Each vertex's normal in the world, made unit.
        public var normals: [SIMD3<Double>]
        /// Each vertex's address on its surface, `along` a share and `around` in degrees; zeros where it has none.
        public var addresses: [SIMD2<Double>]
        /// Three to a triangle, into `points`.
        public var indices: [UInt32]
        /// For a loft, its grid: columns round by rows along.
        public var grid: (around: Int, along: Int)?
        /// For a mesh of rings in space, the rings and the places round each its member's `surface` function was
        /// sampled at.
        public var rings: (rows: Int, around: Int)?
        /// From the world into its member's own space, x right, y up and z toward the viewer; nil where the surface
        /// is no use's.
        public var toMember: Transform3?
        /// How many px of the world one px of its member's space is drawn at.
        public var scale: Double
        /// How it is toned by the light, as the painter tones it; one tone for untoned art.
        public var tone = SurfaceTone(threshold: 0, tones: 1)
        /// Whether it is painted in the lit finish, smooth in linear light, which has no tones to read.
        public var lit = false
        /// The unit way toward its light, in the world.
        public var light = SIMD3<Double>(0, 0, 1)
        /// For a mesh that tones its hollows, how far under its ringed surface each vertex stands, in hollows.
        public var sunk: [Double]?
        /// For a cage, each control point its member names, with the vertex that stands at its limit place: where the
        /// member's own named places are on the surface as drawn.
        public var named: [(name: String, vertex: Int)] = []

        /// Vertex `i` in its member's own space; its world point where the surface has no member.
        public func memberPoint(_ i: Int) -> SIMD3<Double> {
            toMember.map { $0.moved(Point3(points[i])).vector } ?? points[i]
        }

        /// For a mesh of rings in space, vertex `i`'s ring and place round as its member's `surface` function counts
        /// them, `along · (rows − 1)` and `round · around`, where `fn <name>(round, along)` takes each as a share.
        public func ring(of i: Int) -> (ring: Double, round: Double)? {
            guard let rings else { return nil }
            let a = addresses[i]
            return (a.x * Double(rings.rows - 1), a.y / 360 * Double(rings.around))
        }
    }

    public var surfaces: [Surface] = []

    /// The surface whose name is `name`.
    public func surface(named name: String) -> Surface? { surfaces.first { $0.name == name } }
}

extension Scene {
    /// Every surface the picture at `t` draws, each placed as it is drawn and sampled for the size it is drawn at;
    /// with `named`, those alone. Art is read beside its host, its kind `art`.
    public func surfaceReading(at t: Double, named: Set<String>? = nil) -> SurfaceReading {
        let idOf = Dictionary(self.named.compactMap { name, target -> (Int, String)? in
            if case .shape(let n) = target { return (n, name) }
            return nil
        }, uniquingKeysWith: { a, b in min(a, b) })
        let lens = formLens(at: t)
        var reading = SurfaceReading()
        for (n, a) in actors.enumerated() where formPlaces[n] != nil {
            let name = idOf[n] ?? "shape \(n)"
            if let named, !named.contains(name) { continue }
            if hidden(a) { continue }
            if let i = a.parent, groupPose(i, t) == nil { continue }
            guard let (p, _) = framePose(a, t), let drawn = formDrawn(n, p, at: t, lens: lens), let painted = drawn.surface else { continue }
            // A blended cage is read as smoothed exactly from its points, the surface as written.
            let surface = exactSurface(n, p, painted)
            var kind = "art"
            var grid: (around: Int, along: Int)?
            var rings: (rows: Int, around: Int)?
            if !surface.art, let mesh = a.shape as? MeshShape {
                if mesh.shell != nil {
                    kind = "shell"
                } else if mesh.thick != nil {
                    kind = "slab"
                } else {
                    let loft = sized(n, step: surface.step)?.loft
                    kind = mesh.cage != nil ? "cage" : mesh.free != nil ? "rings in space" : loft?.spec.reliefs.isEmpty == false ? "relief loft" : "plain loft"
                    if let loft { grid = loft.gridSize }
                    if let free = loft?.spec.free { rings = (free.rows, free.around) }
                }
            }
            let root = formPlaces[n].flatMap { skeleton(of: $0.use, at: t) }?.root
            var placed = Scene.placed(surface)
            placed.name = name
            placed.kind = kind
            placed.grid = grid
            placed.rings = rings
            placed.toMember = root?.inverse
            placed.scale = root.map { simd_length(SIMD3($0.matrix.columns.0.x, $0.matrix.columns.0.y, $0.matrix.columns.0.z)) } ?? 1
            placed.tone = Scene.surfaceTone(surface, drawn)
            placed.lit = surface.lit != nil
            if kind == "cage" { placed.named = namedVertices(n, step: surface.step, count: placed.points.count) }
            reading.surfaces.append(placed)
        }
        return reading
    }

    /// A cage's named control points, each with the first vertex of the surface drawn at `step` that stands at its
    /// limit place: a control point keeps its index through every level, and `CageSurface.vertexPoints` says which
    /// level point each vertex is. Empty where the drawn mesh is not the cage's own `count` vertices.
    func namedVertices(_ n: Int, step: Int, count: Int) -> [(name: String, vertex: Int)] {
        guard let names = (actors[n].shape as? MeshShape)?.cage?.names, let made = rootedMeshes[n]?.cage else { return [] }
        let surface = SurfaceCache.shared.cageSurface(for: made.cage.arrangement, levels: made.level(step: step), chart: made.chart)
        guard surface.vertexPoints.count == count else { return [] }
        var first: [Int: Int] = [:]
        for (v, p) in surface.vertexPoints.enumerated() where first[Int(p)] == nil { first[Int(p)] = v }
        return names.enumerated().compactMap { p, name in
            guard let name, let v = first[p] else { return nil }
            return (name, v)
        }
    }

    /// A drawn surface's vertices carried as the vertex shader carries them (`surface_bent_vertex`,
    /// `surface_carried_vertex` and `surface_raster`): by its bones, or by its bones and carriers where its mesh keeps
    /// its shares, then pressed on its floor, then placed in the world.
    static func placed(_ surface: FormDrawn.Surface) -> SurfaceReading.Surface {
        let mesh = surface.mesh
        let moving = surface.bones.flatMap { $0.atRest ? nil : $0 }
        let carries = moving.map { !$0.carriers.isEmpty && mesh.carried != nil } ?? false
        let bends = moving.map { !$0.joints.isEmpty } ?? false
        let world = surface.toWorld
        // Normals into the world by the inverse transpose of the place's linear part, which a scaled place needs.
        let m = world.matrix
        let linear = simd_double3x3(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z), SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
                                    SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))
        let normalsInto = linear.inverse.transpose
        var points: [SIMD3<Double>] = [], normals: [SIMD3<Double>] = []
        points.reserveCapacity(mesh.positions.count)
        normals.reserveCapacity(mesh.positions.count)
        for i in mesh.positions.indices {
            var p = SIMD3<Double>(mesh.positions[i]), nv = SIMD3<Double>(mesh.normals[i])
            if let moving {
                let along = Double(mesh.addresses[i].x)
                if carries, let shares = mesh.carried?[i] {
                    p = moving.carried(Point3(p), along: along, shares: shares).vector
                    nv = moving.carried(Direction3(nv), along: along, shares: shares).vector
                } else if bends {
                    let place = moving.place(at: along)
                    p = place.applied(to: Point3(p)).vector
                    nv = place.applied(to: Direction3(nv)).vector
                }
            }
            if let press = surface.press, press.give > 0 { p = press.pressed(p, normal: nv) }
            points.append(world.moved(Point3(p)).vector)
            let n = normalsInto * nv, l = simd_length(n)
            normals.append(l > 1e-12 ? n / l : n)
        }
        return SurfaceReading.Surface(name: "", kind: "", step: surface.step, points: points, normals: normals,
                                      addresses: mesh.addresses.map { SIMD2<Double>($0) }, indices: mesh.indices,
                                      grid: nil, rings: nil, toMember: nil, scale: 1)
            .lit(by: surface.light, sunk: mesh.sunk)
    }
}

extension SurfaceReading.Surface {
    func lit(by light: Direction3, sunk: [Float]?) -> SurfaceReading.Surface {
        var s = self
        let l = simd_length(light.vector)
        s.light = l > 0 ? light.vector / l : SIMD3(0, 0, 1)
        s.sunk = sunk.map { $0.map(Double.init) }
        return s
    }
}

extension Scene {
    /// How a drawn surface is toned, read from the paint `meshOps` hands the painter: its shade, its deeper tones
    /// and its shine, and for a mesh that tones its hollows the deeper tones that are its hollows'.
    static func surfaceTone(_ surface: FormDrawn.Surface, _ drawn: FormDrawn) -> SurfaceTone {
        // A lit surface is painted smooth, by no step of tones.
        if surface.lit != nil { return SurfaceTone(threshold: 0, tones: 1) }
        let black = CGColor(gray: 0, alpha: 1)
        func flat(_ fill: Fill?) -> CGColor? { if case .color(let c)? = fill { c } else { nil } }
        var deeper = drawn.deeper.compactMap(flat)
        let shine = flat(drawn.shineFill).flatMap { _ in surface.shine > 0 ? SurfacePaint.Shine(color: black, width: surface.shine) : nil }
        var paint = SurfacePaint(color: black, shade: surface.art && !surface.toned ? nil : black, threshold: surface.threshold,
                                 deeper: deeper, smooth: surface.smooth, shine: shine)
        paint.toneStart = surface.toneStart
        paint.shaded = surface.shaded
        if let own = surface.hollow {
            let spare = max(0, deeper.count - (own - 2))
            if surface.art { deeper = Array(deeper.dropLast(spare)); paint.deeper = deeper } else { paint.hollow = spare }
        }
        return SurfaceTone(paint: paint, mesh: surface.mesh)
    }
}
