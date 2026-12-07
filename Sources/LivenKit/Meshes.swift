import Foundation
import CoreGraphics
import LivenEngine

/// A mesh: a surface lofted from rings along an axis in a part of a member in depth (`Loft`), drawn at its true
/// place in the world with its depth written as it paints, in two tones stepped by the light. It is lofted once
/// when the movie is read, and every use whose rings give the same numbers shares the one surface.
struct MeshShape: Form {
    let paint: Paint
    let tones: FormTones
    /// The share of a sphere's width the light falls on: the facing past which a fragment is in color.
    let lit: Double
    /// The surface as its rings and axis are written: in its part's space, or for a lock in its root's frame, where
    /// the scene lofts it again once its host is lofted (`Scene.rootedMeshes`).
    let loft: Loft
    let mesh: SurfaceMesh
    /// For a lock: the `id` of the mesh of its part it grows from, and the address on it it grows from.
    let over: String?
    let address: SurfaceAddress?

    init(_ t: Table, _ env: Env) throws {
        guard let raw = t.values["axis"] as? [Any] else {
            throw LivenError(t.has("axis") ? "\(t.here("axis")) is two or more points of three numbers, `[[x, y, z], …]`" : "`\(t.path)` needs `axis`, two or more points of three numbers, `[[x, y, z], …]`, in its part's space")
        }
        let axis = try raw.enumerated().map { k, v -> Point3 in
            guard let p = v as? [Any], p.count == 3, let n = p.map({ Table.double($0) }) as? [Double], n.allSatisfy(\.isFinite) else {
                throw LivenError("`\(t.path).axis[\(k)]` is a point of three numbers, `[x, y, z]`")
            }
            return Point3(n[0], n[1], n[2])
        }
        guard let ringList = t.values["rings"] as? [Any] else {
            throw LivenError(t.has("rings") ? "\(t.here("rings")) is a list of rings, each `{ at, size }` or `{ at, radii }`" : "`\(t.path)` needs `rings`, a list of rings, each `{ at, size }` or `{ at, radii }`")
        }
        let stations = try ringList.enumerated().map { k, v -> LoftSpec.Station in
            guard let values = v as? [String: Any] else { throw LivenError("`\(t.path).rings[\(k)]` is a ring, `{ at, size }` or `{ at, radii }`") }
            let r = Table(values, path: "\(t.path).rings[\(k)]")
            try r.only(["at", "size", "radii", "shift"])
            let at = try r.require("at", try r.number("at"))
            let shift = try r.numbers("shift", count: [2]) ?? [0, 0]
            let ring: LoftSpec.Ring
            switch (r.has("size"), r.has("radii")) {
            case (true, false):
                let size = try r.numbers("size", count: [2])!
                ring = .ellipse(w: size[0], d: size[1])
            case (false, true):
                guard let list = r.values["radii"] as? [Any], let radii = list.map({ Table.double($0) }) as? [Double] else {
                    throw LivenError("\(r.here("radii")) is three or more distances from the axis, the first at the front")
                }
                ring = .radii(radii)
            case (true, true): throw LivenError("`\(r.path)` is an ellipse by `size` or a ring of `radii`, not both")
            case (false, false): throw LivenError("`\(r.path)` needs `size = [w, d]` or `radii = [r0, r1, …]`")
            }
            return LoftSpec.Station(at: at, ring: ring, shift: SIMD2(shift[0], shift[1]))
        }
        func whole(_ key: String, _ fallback: Int) throws -> Int {
            guard let d = try t.number(key) else { return fallback }
            guard d == d.rounded(), abs(d) < 1e6 else { throw LivenError("\(t.here(key)) is a whole number") }
            return Int(d)
        }
        let around = try whole("around", 32), steps = try whole("steps", 8)
        // A lock: grown from an address on another mesh of its part, its axis written in the root's frame from there.
        over = try t.string("over")
        switch (over, t.has("address")) {
        case (nil, true):
            throw LivenError("\(t.here("address")): an `address` places a mesh grown from another, which `over` names")
        case (_?, false):
            throw LivenError("`\(t.path)` grows from the mesh `over` names: give it `address = [along, around]`, the share of the host's axis from 0 to 1 and degrees from its front")
        case (_?, true):
            guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite), (0...1).contains(a[0]) else {
                throw LivenError("\(t.here("address")) is `[along, around]`: the share of the host's axis from 0 to 1, and degrees from its front")
            }
            let turned = a[1].truncatingRemainder(dividingBy: 360)
            address = SurfaceAddress(a[0], turned < 0 ? turned + 360 : turned)
            if axis[0] != Point3(0, 0, 0) {
                throw LivenError("`\(t.path).axis[0]`: a mesh grown from another starts at its address, so its axis is written in the root's frame from `[0, 0, 0]`")
            }
        case (nil, false):
            address = nil
        }
        lit = try t.number("lit") ?? 0.5
        guard (0...1).contains(lit) else { throw LivenError("\(t.here("lit")) is the share of a ball's width the light would fall on, from 0 to 1") }
        // A mesh is always lit in two tones: `lit` written or not.
        var values = t.values
        values["lit"] = lit
        let toned = Table(values, path: t.path, written: t.written)
        paint = try Paint(toned, env, color: "blue")
        // A surface is painted in flat tones of one color: no gradient across it, and never left unfilled.
        switch paint.fill {
        case .color?: break
        case .gradient?: throw LivenError("\(t.here("color")): a `mesh` is painted in flat tones of one color, and takes no gradient")
        case nil: throw LivenError("\(t.here("fill")): a `mesh` is drawn by its surface, which is always filled")
        }
        tones = try FormTones(toned, env, paint: paint, kind: "mesh")
        let spec = LoftSpec(axis: axis, stations: stations, around: around, steps: steps, front: .near)
        do {
            (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
        } catch {
            let words = "\(error)"
            let key = words.contains("axis") ? "axis" : words.contains("around") ? "around" : words.contains("steps") ? "steps" : "rings"
            throw LivenError("\(t.here(key)): \(words)")
        }
    }
}

extension Scene {
    /// The `frame` keys a mesh takes: its paint and its order. Its rings are fixed when the movie is read.
    static let meshFrameKeys = ["color", "opacity", "z"]
    /// The keys a mesh does not take besides those no form takes: it is drawn by its surface, with no line.
    static let meshRefused = ["stroke", "stroke_width", "draw", "radius", "side", "at", "size"]

    /// Refuses, when the shape is read, what a mesh does not take.
    static func checkMesh(_ t: Table) throws {
        for key in formRefused + meshRefused where t.has(key) {
            throw LivenError("\(t.here(key)): a `mesh` is drawn by its surface where its part stands, and takes no `\(key)`")
        }
        if let frame = t.values["frame"] as? [String: Any] {
            for key in frame.keys.sorted() where !meshFrameKeys.contains(key) {
                throw LivenError("`\(t.path).frame.\(key)`: a `mesh` is lofted once when the movie is read, so its `frame` takes \(meshFrameKeys.joined(separator: ", "))")
            }
        }
    }

    /// Refuses a mesh under a `clip` or a `trace`: its surface is not cut by either.
    static func checkMeshMasks(actors: [Actor], groups: [Actor], here: (Int) -> String) throws {
        for (n, a) in actors.enumerated() where a.shape is MeshShape {
            var up = a.parent
            while let g = up {
                if groups[g].clip != nil || groups[g].trace != nil {
                    throw LivenError("\(here(n)) stands in `\(groups[g].name)`, which has a \(groups[g].clip != nil ? "`clip`" : "`trace`"): a mesh is drawn by its surface and is not cut by a `clip` or a `trace` yet")
                }
                up = groups[g].parent
            }
        }
    }

    /// A lock lofted where it grows: its surface in its part's space, its axis carried from its root's frame.
    struct Rooted {
        var loft: Loft
        var mesh: SurfaceMesh
    }

    /// The most locks a chain may grow through, each from the one before.
    static let rootChain = 8

    /// Each lock's host, by shape index: the mesh of its own part whose `id` its `over` names, which is lofted from
    /// rings itself. A loop and a chain longer than `rootChain` are refused, naming the chain.
    static func meshRoots(actors: [Actor], places: inout [Int: FormPlace], table: (Int) -> Table) throws {
        let locks = actors.indices.filter { (actors[$0].shape as? MeshShape)?.over != nil && places[$0] != nil }
        func name(_ n: Int) -> String { (table(n).values["id"] as? String).map { "`\($0)`" } ?? "`\(table(n).path)`" }
        for n in locks {
            let t = table(n), over = (actors[n].shape as! MeshShape).over!
            let host = places.keys.sorted().first { m in
                guard m != n, places[m]?.over == nil, actors[m].parent == actors[n].parent, let id = table(m).values["id"] as? String else { return false }
                return id == over || id.hasSuffix("/" + over)
            }
            guard let host else {
                throw LivenError("\(t.here("over")) names `\(over)`, which is no mesh's `id` in the lock's own part: a mesh grows from a mesh of its part")
            }
            guard actors[host].shape is MeshShape else {
                throw LivenError("\(t.here("over")) names `\(over)`, a `\(actors[host].kind)`: a mesh grows only from a mesh lofted from rings")
            }
            places[n]?.root = host
        }
        for n in locks {
            var chain = [n], up = places[n]?.root
            while let h = up {
                if chain.contains(h) {
                    throw LivenError("\(table(n).here("over")): the meshes \((chain + [h]).map(name).joined(separator: " → ")) grow from one another in a loop")
                }
                chain.append(h)
                if chain.count > rootChain + 1 {
                    throw LivenError("\(table(n).here("over")): the meshes \(chain.map(name).joined(separator: " → ")) grow from one another more than \(rootChain) deep")
                }
                up = places[h]?.root
            }
        }
    }

    /// How many hosts a lock grows from up to a mesh that grows from none.
    static func rootDepth(_ n: Int, _ places: [Int: FormPlace]) -> Int {
        var depth = 0, up = places[n]?.root
        while let h = up, depth <= rootChain { depth += 1; up = places[h]?.root }
        return depth
    }

    /// Each lock lofted in its part's space, hosts before their locks: its axis carried through its root's frame at
    /// its address on its host as lofted, and its first ring's front along the root's way along the host.
    static func rootedMeshes(actors: [Actor], places: [Int: FormPlace], table: (Int) -> Table) throws -> [Int: Rooted] {
        let locks = places.keys.filter { places[$0]?.root != nil }.sorted { (rootDepth($0, places), $0) < (rootDepth($1, places), $1) }
        var out: [Int: Rooted] = [:]
        for n in locks {
            let lock = actors[n].shape as! MeshShape, host = places[n]!.root!
            guard let hostLoft = out[host]?.loft ?? (actors[host].shape as? MeshShape)?.loft, let address = lock.address else { continue }
            let spec = lock.loft.spec.rooted(on: hostLoft, at: address)
            do {
                let (loft, mesh) = try SurfaceCache.shared.mesh(for: spec)
                out[n] = Rooted(loft: loft, mesh: mesh)
            } catch {
                throw LivenError("\(table(n).here("address")): grown from there, \(error)")
            }
        }
        return out
    }

    /// The use whose band a use's surfaces are painted in under the flat camera: its outermost holder.
    func outermostUse(_ u: Int) -> Int {
        var use = u, steps = 0
        while let h = useRigs[use]?.holder, steps <= useRigs.count {
            use = h.use
            steps += 1
        }
        return use
    }

    /// Mesh `mesh` in part `part` of use `use` as it is drawn: its box on the picture from its bounds' eight corners,
    /// nearest of them its nearness, and its surface placed by the part's world. Nil where a corner is at or behind
    /// the eye.
    func meshDrawn(_ mesh: MeshShape, rooted: Rooted?, use: Int, part: Transform3, light: Direction3?, lens: FormLens, isFar: (Double?, Double) -> Bool) -> FormDrawn? {
        let loft = rooted?.loft ?? mesh.loft, surface = rooted?.mesh ?? mesh.mesh
        var seen: [CGPoint] = [], near = Double.infinity
        for corner in loft.bounds.corners {
            guard let sc = lens.seen(part.moved(corner)) else { return nil }
            seen.append(sc.point)
            near = min(near, sc.w)
        }
        let x0 = seen.map(\.x).min()!, x1 = seen.map(\.x).max()!, y0 = seen.map(\.y).min()!, y1 = seen.map(\.y).max()!
        let far = isFar(mesh.tones.far, near)
        var drawn = FormDrawn(shape: mesh, w: x1 - x0, h: y1 - y0, transform: CGAffineTransform(translationX: (x0 + x1) / 2, y: (y0 + y1) / 2),
                              path: nil, near: near, sheet: near, away: nil, paint: far ? mesh.tones.farPaint ?? mesh.paint : mesh.paint)
        drawn.shade = far ? mesh.tones.farShade ?? mesh.tones.shade : mesh.tones.shade
        drawn.solid = part
        drawn.surface = FormDrawn.Surface(mesh: surface,threshold: 1 - 2 * mesh.lit, toWorld: part, light: light ?? .near, band: outermostUse(use))
        return drawn
    }

    /// Mark `n` laid on mesh `over` as flat art about `address`, as it is drawn at `t`: its outline in its own px, as
    /// its pose in its part places it, filled, cut fine and lifted onto the mesh's surface (`SurfaceArt`), placed where
    /// the mesh is and a hair nearer, so it paints after its mesh, over it, and is hidden where the mesh is between it
    /// and the eye. Its box on the picture is its lifted art's.
    func meshArtDrawn(_ n: Int, over: Int, mesh: MeshShape, form: FormDrawn, address: SurfaceAddress, at t: Double, lens: FormLens) -> FormDrawn? {
        guard let solid = form.solid, let surface = form.surface, let (own, _) = self.pose(actors[n], t),
              let outlined = framedShape(actors[n], own) as? Outlined, let flat = meshArtOutline(n, at: t) else { return nil }
        let loft = rootedMeshes[over]?.loft ?? mesh.loft
        let maxEdge = SurfaceArt.edgeShare * loft.gridStep(at: address), paint = outlined.paint
        // Its fill and its stroke each cut flat at the art's own scale, in its part's px, and lifted alike: kept by the
        // cache where its flat outline has stopped, and lifted for this frame alone where it still moves.
        let keep = meshArtRests(n, at: t)
        func lifted(_ triangles: [Tessellator.Point]) -> SurfaceMesh? {
            triangles.isEmpty ? nil : SurfaceCache.shared.art(triangles: triangles, on: loft, at: address, maxEdge: maxEdge, keep: keep)
        }
        let filled = paint.fill == nil ? nil : lifted(TessellationCache.shared.fill(flat, rule: .winding, tolerance: 0.25))
        let stroked = paint.stroke == nil || paint.width <= 0 ? nil
            : lifted(TessellationCache.shared.stroke(flat, StrokeStyle(width: paint.width, cap: paint.cap, join: paint.join, dash: paint.dash), lineSpace: nil, tolerance: 0.25))
        guard let art = filled ?? stroked else { return nil }
        var seen: [CGPoint] = []
        for corner in art.bounds.corners + (filled == nil ? [] : stroked?.bounds.corners ?? []) {
            guard let sc = lens.seen(solid.moved(corner)) else { return nil }
            seen.append(sc.point)
        }
        let x0 = seen.map(\.x).min()!, x1 = seen.map(\.x).max()!, y0 = seen.map(\.y).min()!, y1 = seen.map(\.y).max()!
        var drawn = FormDrawn(shape: actors[n].shape!, w: x1 - x0, h: y1 - y0, transform: CGAffineTransform(translationX: (x0 + x1) / 2, y: (y0 + y1) / 2),
                              path: nil, near: form.near - 1e-6, sheet: form.sheet, away: nil, paint: paint)
        drawn.solid = solid
        // Toned art takes its mesh's step and its shade, so a patch of the mesh's color is its two tones.
        let toned = formPlaces[n]?.toned == true
        if toned { drawn.shade = form.shade }
        drawn.surface = FormDrawn.Surface(mesh: art, threshold: toned ? surface.threshold : 0, toWorld: surface.toWorld, light: surface.light, band: surface.band,
                                          art: true, toned: toned, filled: filled != nil, stroke: filled == nil ? nil : stroked)
        return drawn
    }

    /// Whether art `n`'s flat outline has stopped by `t`, past the last stir of it and of its operands and its clip
    /// (`RestPoses.artFlat`). Nothing is known at rest before the rest poses are made.
    func meshArtRests(_ n: Int, at t: Double) -> Bool {
        guard let settle = restPoses?.artFlat[n] else { return false }
        return t > settle
    }

    /// The flat outline of art `n` over a mesh at `t`, in its part's space about its address: its own outline as its
    /// pose places it, or for a path built by `op` its operands' combined, and cut to its `clip`'s, all art at the same
    /// address, so the surface lifts one outline. Nil where any of them is not posed.
    func meshArtOutline(_ n: Int, at t: Double, depth: Int = 0) -> CGPath? {
        guard depth <= actors.count else { return nil }
        let a = actors[n]
        let rule = (a.shape as? PathShape)?.rule ?? .winding
        var flat: CGPath
        if let op = (a.shape as? PathShape)?.op, !a.operands.isEmpty {
            var parts: [(path: CGPath, rule: CGPathFillRule)] = []
            for m in a.operands {
                guard let part = meshArtOutline(m, at: t, depth: depth + 1) else { return nil }
                parts.append((part, (actors[m].shape as? PathShape)?.rule ?? .winding))
            }
            flat = PathShape.combine(op, parts)
        } else {
            guard let (own, _) = pose(a, t), let outlined = framedShape(a, own) as? Outlined,
                  let placed = Scene.placed(outlined.outline(w: own.w, h: own.h), by: own) else { return nil }
            flat = placed
        }
        if let c = a.clip {
            guard let clip = meshArtOutline(c, at: t, depth: depth + 1) else { return nil }
            flat = PathShape.combine(.intersect, [(flat, rule), (clip, (actors[c].shape as? PathShape)?.rule ?? .winding)])
        }
        return flat
    }

    /// A drawn mesh's one mark: its surface in its color and shade as the frame `f` paints them; art in its color
    /// alone, or toned in its color and its mesh's shade, its fill and then its stroke.
    static func meshOps(_ surface: FormDrawn.Surface, _ drawn: FormDrawn, _ f: ShapeFrame) throws -> [PaintOp] {
        guard let own = drawn.paint?.at(f) else { return [] }
        var shade: CGColor?
        if !surface.art, let dark = f.tint?.dark { shade = dark } else if case .color(let c)? = drawn.shade { shade = c }
        func painted(_ mesh: SurfaceMesh, _ color: CGColor) -> PaintOp {
            .surface(mesh, SurfacePaint(color: color, shade: surface.art && !surface.toned ? nil : shade ?? color, threshold: surface.threshold, art: surface.art,
                                        toWorld: surface.toWorld, light: surface.light, band: surface.band))
        }
        var ops: [PaintOp] = []
        if surface.filled, case .color(let color)? = own.fill { ops.append(painted(surface.mesh, color)) }
        if surface.art, let line = surface.stroke ?? (surface.filled ? nil : surface.mesh), case .color(let color)? = own.stroke { ops.append(painted(line, color)) }
        return ops
    }
}
