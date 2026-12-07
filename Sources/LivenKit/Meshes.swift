import Foundation
import CoreGraphics
import LivenEngine

/// A mesh: a surface lofted from rings along an axis in a part of a member in depth (`Loft`), drawn at its true
/// place in the world with its depth written as it paints, in tones stepped by the light: two by default, up to five
/// with `tones`, blended with `smooth`, with a cap of `shine` where it most faces the light and a `[pattern]` laid
/// by its address in its own tones. It is lofted once when the movie is read, and every use whose rings give the
/// same numbers shares the one surface.
struct MeshShape: Form {
    let paint: Paint
    let tones: FormTones
    /// The share of a sphere's width the light falls on: the facing past which a fragment is in color.
    let lit: Double
    /// How many tones the light steps it in, 2 to 5, and whether they blend into one another.
    let toneCount: Int
    let smooth: Bool
    /// The width of its cap of shine, 0 for none to 1 for the whole side facing the light.
    let shine: Double
    /// Its tones past its shade, near and far; its shine's color, near and far; and its pattern, near and far.
    let deeper: [Fill], farDeeper: [Fill]?
    let shineFill: Fill?, farShineFill: Fill?
    let pattern: Pattern?, farPattern: Pattern?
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
        toneCount = try whole("tones", 2)
        guard (2 ... SurfacePaint.mostTones).contains(toneCount) else {
            throw LivenError("\(t.here("tones")) is how many tones the light steps a mesh in, a whole number from 2 to \(SurfacePaint.mostTones)")
        }
        smooth = try t.bool("smooth")
        shine = try t.number("shine") ?? 0
        guard (0...1).contains(shine) else {
            throw LivenError("\(t.here("shine")) is the width of a mesh's cap of shine, from 0 for none to 1 for the whole side facing the light")
        }
        let written = try Pattern.Written(t)
        if let written {
            guard case .color = try Fill.named(written.color, env.style, at: "`\(t.path).pattern.color`") else {
                throw LivenError("`\(t.path).pattern.color` is a color, a role or hex: a pattern is laid in flat tones of one color, and takes no gradient")
            }
        }
        // Its ramps as the build worked them out in the style as written (`MeshShape.ramps`), read here in the
        // style it is made in, so a pulled mesh's tones are pulled; and each a step deeper for its far tone.
        let style = env.style, hasFar = tones.far != nil
        func fills(_ key: String) throws -> [Fill] {
            try ((t.values[key] as? [String]) ?? []).map { try Fill.named($0, style, at: t.here(key)) }
        }
        func farFills(_ key: String) throws -> [Fill]? {
            guard hasFar else { return nil }
            return try ((t.values[key] as? [String]) ?? []).map {
                try Fill.named(try Shade.of($0, depth: FormTones.farDepth, style: style), style, at: t.here(key))
            }
        }
        deeper = try fills(Self.rampKey)
        farDeeper = try farFills(Self.rampKey)
        shineFill = try fills(Self.shineKey).first
        farShineFill = try farFills(Self.shineKey)?.first
        pattern = try written.map { Pattern(written: $0, ramp: try fills(Self.patternRampKey)) }
        farPattern = try written.flatMap { w in try farFills(Self.patternRampKey).map { Pattern(written: w, ramp: $0) } }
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

extension MeshShape {
    /// A mesh's pattern: a second color laid by its address, `count` stripes along its axis, bands round it or
    /// checks of both, slid round by `turn` degrees, in its color's tones.
    struct Pattern {
        /// The pattern as its table writes it.
        struct Written {
            static let kinds: [String: SurfacePaint.Pattern.Kind] = ["stripes": .stripes, "bands": .bands, "checks": .checks]
            var kind: SurfacePaint.Pattern.Kind
            var count: Int
            var color: String
            var turn: Double

            /// The mesh's `[pattern]`, read with its refusals; nil where it writes none.
            init?(_ t: Table) throws {
                guard t.has("pattern") else { return nil }
                guard let p = try? t.table("pattern") else {
                    throw LivenError("\(t.here("pattern")) is a table, `{ kind, count, color, turn }`")
                }
                try p.only(["kind", "count", "color", "turn"])
                let name = try p.require("kind", try p.string("kind"))
                guard let kind = Self.kinds[name] else {
                    throw LivenError("\(p.here("kind")) is `stripes` along the axis, `bands` round it or `checks`, and `\(name)` is none of them")
                }
                let count = try p.require("count", try p.number("count"))
                guard count == count.rounded(), (1...64).contains(count) else {
                    throw LivenError("\(p.here("count")) is how many stripes, bands or checks of the pattern's color, a whole number from 1 to 64")
                }
                let color = try p.require("color", try p.string("color"))
                let turn = try p.number("turn") ?? 0
                guard turn.isFinite else { throw LivenError("\(p.here("turn")) is the degrees the pattern slides round") }
                self.kind = kind
                self.count = Int(count)
                self.color = color
                self.turn = turn
            }
        }

        var written: Written
        /// Its color and its deeper tones, as many as the mesh's.
        var ramp: [Fill]
    }

    /// The keys the build writes onto a mesh's table, which no file writes: its tones past its shade, its pattern's
    /// tones and its shine's color, each as hex in the style as written.
    static let rampKey = "tone-ramp", patternRampKey = "pattern-ramp", shineKey = "shine-color"

    /// A mesh's table with its ramps worked out (`rampKey`, `patternRampKey`, `shineKey`), under a light of
    /// `amount` and `strength`: tone k of its color k times `amount` deep by `Shade`, as its shade is one time, or
    /// where it writes a `shade`, that shade k - 1 times `amount` deep; its pattern's color and that color's tones by
    /// the same rule; and its shine its color tinted toward its `-shine` role, or `cream` where the style names none,
    /// by the light's strength. A key a mesh writes wrongly is left for the mesh to refuse.
    static func ramps(_ t: Table, amount: Double, strength: Double, style: Style) throws -> Table {
        guard t.values["fill"] as? Bool != false, let color = t.values["color"] == nil ? "blue" : t.values["color"] as? String,
              style.gradients[color] == nil else { return t }
        let count = (t.values["tones"].flatMap(Table.double)).flatMap { $0 == $0.rounded() && (2...Double(SurfacePaint.mostTones)).contains($0) ? Int($0) : nil } ?? 2
        var values = t.values
        values[rampKey] = try deeper(color, shade: t.values["shade"] as? String, tones: count, amount: amount, style: style)
        if let pattern = try? Pattern.Written(t), style.gradients[pattern.color] == nil, let first = try? style.hex(pattern.color) {
            values[patternRampKey] = try [first] + (1 ..< count).map { try Shade.of(pattern.color, depth: Double($0) * amount, style: style) }
        }
        if let shine = t.values["shine"].flatMap(Table.double), shine > 0 {
            values[shineKey] = [try shineColor(color, strength: strength, style: style)]
        }
        return Table(values, path: t.path, written: t.written)
    }

    /// `color`'s tones past its shade, as hex, for a mesh of `tones`: from the color, or from a written `shade`.
    static func deeper(_ color: String, shade: String?, tones: Int, amount: Double, style: Style) throws -> [String] {
        guard tones > 2 else { return [] }
        if let shade, style.gradients[shade] == nil {
            return try (2 ..< tones).map { try Shade.of(shade, depth: Double($0 - 1) * amount, style: style) }
        }
        return try (2 ..< tones).map { try Shade.of(color, depth: Double($0) * amount, style: style) }
    }

    /// `color`'s shine, as hex: tinted toward its `-shine` role where the style names one, or `cream`, by `strength`.
    static func shineColor(_ color: String, strength: Double, style: Style) throws -> String {
        let toward = !color.hasPrefix("#") && style.has("\(color)-shine") ? "\(color)-shine" : "cream"
        let mixed = Ink.mix(rgb(try style.hex(color)), rgb(try style.hex(toward)), min(max(strength, 0), 1))
        let k = Ink.components(mixed)
        return Shade.write(SIMD3(k[0], k[1], k[2]), alpha: nil)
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
        drawn.deeper = far ? mesh.farDeeper ?? mesh.deeper : mesh.deeper
        drawn.shineFill = far ? mesh.farShineFill ?? mesh.shineFill : mesh.shineFill
        drawn.solid = part
        drawn.surface = FormDrawn.Surface(mesh: surface, threshold: 1 - 2 * mesh.lit, toWorld: part, light: light ?? .near, band: outermostUse(use))
        drawn.surface?.smooth = mesh.smooth
        drawn.surface?.shine = mesh.shine
        if let pattern = far ? mesh.farPattern ?? mesh.pattern : mesh.pattern {
            let ramp = pattern.ramp.compactMap { fill -> CGColor? in if case .color(let c) = fill { c } else { nil } }
            drawn.surface?.pattern = SurfacePaint.Pattern(kind: pattern.written.kind, count: pattern.written.count, turn: pattern.written.turn, ramp: ramp)
        }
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
        // Toned art takes its mesh's step, smoothing and shine, in its own color's tones: a patch of the mesh's color
        // in the mesh's own, so it is the mesh's tones exactly, and any other color in its tones worked out by
        // `Shade` under its light as a mesh's are.
        let toned = formPlaces[n]?.toned == true
        if toned {
            if case .color(let own)? = paint.fill, case .color(let host)? = form.paint?.fill, Ink.components(own) != Ink.components(host),
               let tones = try? artTones(own, count: mesh.toneCount, light: actors[n].light) {
                drawn.shade = .color(tones.shade)
                drawn.deeper = tones.deeper.map { .color($0) }
                drawn.shineFill = form.shineFill == nil ? nil : .color(tones.shine)
            } else {
                drawn.shade = form.shade
                drawn.deeper = form.deeper
                drawn.shineFill = form.shineFill
            }
        }
        drawn.surface = FormDrawn.Surface(mesh: art, threshold: toned ? surface.threshold : 0, toWorld: surface.toWorld, light: surface.light, band: surface.band,
                                          art: true, toned: toned, filled: filled != nil, stroke: filled == nil ? nil : stroked)
        if toned {
            drawn.surface?.smooth = surface.smooth
            drawn.surface?.shine = surface.shine
        }
        return drawn
    }

    /// Toned art's own tones in `color`, its shade, its tones past it to make `count` and its shine, by `Shade` and
    /// the shine's rule under `light` (the manner's fixed light where it has none), as a mesh's are worked out.
    func artTones(_ color: CGColor, count: Int, light: SceneLight?) throws -> (shade: CGColor, deeper: [CGColor], shine: CGColor) {
        let lit = light ?? SceneLight.panel(style: env.style)
        let k = Ink.components(color)
        let hex = Shade.write(SIMD3(k[0], k[1], k[2]), alpha: nil)
        let shade = rgb(try Shade.of(hex, depth: lit.amount, style: env.style))
        let deeper = try MeshShape.deeper(hex, shade: nil, tones: count, amount: lit.amount, style: env.style).map { rgb($0) }
        return (shade, deeper, rgb(try MeshShape.shineColor(hex, strength: lit.shine, style: env.style)))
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

    /// A drawn mesh's one mark: its surface in its color and its tones as the frame `f` paints them, its shine and
    /// its pattern; art in its color alone, or toned in its color's tones stepped as its mesh is, its fill and then
    /// its stroke. A `frame.color` on a mesh carries its tones and its shine with it.
    static func meshOps(_ surface: FormDrawn.Surface, _ drawn: FormDrawn, _ f: ShapeFrame) throws -> [PaintOp] {
        guard let own = drawn.paint?.at(f) else { return [] }
        var shade: CGColor?
        if !surface.art, let dark = f.tint?.dark { shade = dark } else if case .color(let c)? = drawn.shade { shade = c }
        func flat(_ fill: Fill?) -> CGColor? { if case .color(let c)? = fill { c } else { nil } }
        let deeper = (!surface.art ? f.tint?.deeper : nil) ?? drawn.deeper.compactMap(flat)
        let shine = ((!surface.art ? f.tint?.shine : nil) ?? flat(drawn.shineFill)).flatMap { surface.shine > 0 ? SurfacePaint.Shine(color: $0, width: surface.shine) : nil }
        func painted(_ mesh: SurfaceMesh, _ color: CGColor) -> PaintOp {
            .surface(mesh, SurfacePaint(color: color, shade: surface.art && !surface.toned ? nil : shade ?? color, threshold: surface.threshold,
                                        deeper: deeper, smooth: surface.smooth, shine: shine, pattern: surface.art ? nil : surface.pattern,
                                        art: surface.art, toWorld: surface.toWorld, light: surface.light, band: surface.band))
        }
        var ops: [PaintOp] = []
        if surface.filled, case .color(let color)? = own.fill { ops.append(painted(surface.mesh, color)) }
        if surface.art, let line = surface.stroke ?? (surface.filled ? nil : surface.mesh), case .color(let color)? = own.stroke { ops.append(painted(line, color)) }
        return ops
    }
}
