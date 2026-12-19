import Foundation
import CoreGraphics
import LivenEngine
import simd

/// A shell: a mesh that lies on a region of another mesh of its part, raised off it by `rise`. It is written with
/// `over`, the `id` of the mesh it lies on, an `address` on that mesh and the region as a path `d`, flat about the
/// address as art is, x px around and y px down the axis, or built by `op` from the outlines of art `of` names, art
/// laid on the same mesh at the same address that stands still. Its edge comes down to its host as a `wall`, a
/// `round` or a `taper` over its `lip`, and a `swell` makes it stand higher or lower about a place. It is made on its
/// host once its host is lofted (`Scene.rootedMeshes`), bends with its host's bones vertex by vertex and is pressed
/// with it. Art laid `over` a shell lies on it at the host's addresses, and a lock grown `over` one starts at its
/// surface.
extension MeshShape {
    /// What a shell writes of its surface: its region, its rise, its edge and its swells.
    struct ShellKeys {
        /// The region as written in `d` or `through`; for a region built from art, empty until the scene builds it.
        var path: CGPath
        var evenOdd: Bool
        var rise: Double
        var edge: ShellSpec.Edge
        /// The width its edge comes down over; nil where it writes none, which is its rise.
        var lip: Double?
        var swells: [ShellSpec.Swell]
        /// For a region built from art: how its outlines are combined, nil for one piece, and the `id`s of the art, in
        /// order.
        var op: PathShape.Op? = nil
        var of: [String] = []

        /// The most swells a shell takes.
        static let mostSwells = 8

        /// The shell's spec about `address`, its region cut within `tolerance` and no edge longer than `maxEdge`.
        func spec(at address: SurfaceAddress, tolerance: Double, maxEdge: Double) -> ShellSpec {
            ShellSpec(address: address, path: path, evenOdd: evenOdd, rise: rise, edge: edge, lip: lip, swells: swells, tolerance: tolerance, maxEdge: maxEdge)
        }

        /// The spec on `host` sampled for `step` of the size it is drawn at: a quarter px of the picture, and as fine
        /// as art on the host is cut there.
        func spec(at address: SurfaceAddress, on host: Loft, step: Int) -> ShellSpec {
            spec(at: address, tolerance: 0.25 / Double(max(step, 1)), maxEdge: SurfaceArt.edgeShare * host.gridStep(at: address))
        }
    }

    /// Whether a mesh's table writes a shell: `over` with a region, `d`, `through` or `of`.
    static func writesShell(_ t: Table) -> Bool { t.has("over") && (t.has("d") || t.has("through") || t.has("of")) }

    /// A shell's keys read from its table, with what it refuses: its host's `id`, its address and its surface.
    static func readShell(_ t: Table) throws -> (keys: ShellKeys, over: String, address: SurfaceAddress) {
        if t.has("thick") {
            throw LivenError("\(t.here("thick")): `thick` is a slab's whole thickness; a shell stands off the mesh it lies on, so write `rise`, how far, in px")
        }
        for key in ["at", "side"] where t.has(key) {
            throw LivenError("\(t.here(key)): `\(key)` stands a slab in its part; a shell lies on the mesh `over` names at its `address`, and takes no `\(key)`")
        }
        for key in ["rings", "axis"] where t.has(key) {
            throw LivenError("\(t.here(key)): a shell's surface is its region `d` raised off the mesh it lies on, not lofted, and takes no `\(key)`")
        }
        for key in ["around", "steps"] where t.has(key) {
            throw LivenError("\(t.here(key)): a shell is cut as fine as the mesh it lies on, and takes no `\(key)`")
        }
        if t.has("blend") {
            throw LivenError("\(t.here("blend")): a shell bends with the mesh it lies on, by that mesh's `blend`, and takes none of its own")
        }
        if t.has("soften") {
            throw LivenError("\(t.here("soften")): `soften` smooths the tones of a mesh lofted on a grid, and a shell is cut from its region on no grid of its own: it takes none")
        }
        if t.has("pattern") {
            throw LivenError("\(t.here("pattern")): a shell is painted in the tones of its one color, and takes no `pattern`")
        }
        let written = try WrittenRegion.read(t, what: "shell")
        let over = try t.require("over", try t.string("over"))
        guard t.has("address") else {
            throw LivenError("`\(t.path)` lies on the mesh `over` names: give it `address = [along, around]`, the share of that mesh's axis from 0 to 1 and degrees from its front")
        }
        guard let a = try? t.numbers("address", count: [2]), a.allSatisfy(\.isFinite), (0...1).contains(a[0]) else {
            throw LivenError("\(t.here("address")) is `[along, around]`: the share of the host's axis from 0 to 1, and degrees from its front")
        }
        let turned = a[1].truncatingRemainder(dividingBy: 360)
        let address = SurfaceAddress(a[0], turned < 0 ? turned + 360 : turned)
        guard let rise = try t.number("rise") else {
            throw LivenError("`\(t.path)` is a shell: give it `rise`, how far it stands off the mesh it lies on, in px")
        }
        guard rise > 0, rise.isFinite else { throw LivenError("\(t.here("rise")) is how far the shell stands off the mesh it lies on, px, more than 0") }
        let word = try t.string("edge") ?? ShellSpec.Edge.round.rawValue
        guard let edge = ShellSpec.Edge(rawValue: word) else {
            throw LivenError("\(t.here("edge")) is how the shell's edge comes down, wall, round or taper, not `\(word)`")
        }
        let lip = try t.number("lip")
        if let lip {
            if edge == .wall {
                throw LivenError("\(t.here("lip")): `lip` is the width a `round` or a `taper` comes down over, and a `wall` comes straight down")
            }
            guard lip > 0, lip.isFinite else { throw LivenError("\(t.here("lip")) is the width from its edge the shell comes down over, px, more than 0") }
        }
        let swells = try readSwells(t, of: "shell")
        return (ShellKeys(path: written.path, evenOdd: written.evenOdd, rise: rise, edge: edge, lip: lip, swells: swells, op: written.op, of: written.of), over, address)
    }

    /// A shell's or a relief's `swell`: up to `ShellKeys.mostSwells` of `{ at = [x, y], rise, reach }`.
    static func readSwells(_ t: Table, of what: String) throws -> [ShellSpec.Swell] {
        var swells: [ShellSpec.Swell] = []
        guard let raw = t.values["swell"] else { return swells }
        guard let list = raw as? [Any], list.allSatisfy({ $0 is [String: Any] }) else {
            throw LivenError("\(t.here("swell")) is a list of swells, each `{ at = [x, y], rise, reach }`")
        }
        guard list.count <= ShellKeys.mostSwells else {
            throw LivenError("\(t.here("swell")) holds \(list.count) swells, and a \(what) takes at most \(ShellKeys.mostSwells)")
        }
        for (k, item) in list.enumerated() {
            let s = Table(item as! [String: Any], path: "\(t.path).swell[\(k)]")
            try s.only(["at", "rise", "reach"])
            guard let at = try s.numbers("at", count: [2]), at.allSatisfy(\.isFinite) else {
                throw LivenError("\(s.here("at")) is where the swell stands in the region's coordinates, `[x, y]`")
            }
            guard let more = try s.number("rise"), more.isFinite else {
                throw LivenError("\(s.here("rise")) is how much higher the \(what) stands at the swell, px, or lower where it is less than 0")
            }
            guard let reach = try s.number("reach"), reach > 0, reach.isFinite else {
                throw LivenError("\(s.here("reach")) is how far from its `at` the swell reaches, px, more than 0")
            }
            swells.append(ShellSpec.Swell(at: SIMD2(at[0], at[1]), rise: more, reach: reach))
        }
        return swells
    }
}

extension Scene {
    /// The region of each shell and each relief built from art, by shape index: its art's flat outlines about its
    /// address as they stand when the movie starts, one piece's outline as it is filled or several combined as a
    /// path's `op` combines its operands. Each is made once
    /// when the movie is read, so art that moves, by an act or a formula of its own or of what it is built from or
    /// clipped to, is refused, and so is art with no outline then.
    func shellRegions(table: (Int) -> Table) throws -> [Int: CGPath] {
        var out: [Int: CGPath] = [:]
        for (n, a) in actors.enumerated() {
            let built: (op: PathShape.Op?, of: [String], what: String)
            if let keys = (a.shape as? MeshShape)?.shell {
                built = (keys.op, keys.of, "shell")
            } else if let relief = a.shape as? ReliefShape {
                built = (relief.op, relief.of, "relief")
            } else if let region = a.shape as? RegionShape {
                built = (region.op, region.of, "region")
            } else {
                continue
            }
            guard !built.of.isEmpty, formPlaces[n]?.root != nil else { continue }
            var parts: [(path: CGPath, rule: CGPathFillRule)] = []
            for (i, m) in a.operands.enumerated() {
                let named = "`\(table(n).path).of[\(i)]` names `\(i < built.of.count ? built.of[i] : "")`"
                guard let stirs = flatArtStirs(of: actors[m]), stirs.isEmpty else {
                    throw LivenError("\(named), which moves: a \(built.what)'s region is made once when the movie is read, so the art it is built from stands still")
                }
                guard let part = meshArtOutline(m, at: 0) else {
                    throw LivenError("\(named), which has no outline when the movie starts: a \(built.what)'s region is made once, from its art as it stands then")
                }
                parts.append((part, (actors[m].shape as? PathShape)?.rule ?? .winding))
            }
            if let op = built.op {
                out[n] = PathShape.combine(op, parts)
            } else if let one = parts.first {
                // One piece's outline, filled by the nonzero rule as its own rule fills it.
                out[n] = one.path.normalized(using: one.rule)
            }
        }
        return out
    }

    /// Shell `n` on its host as made when the movie was read, at step 1 of the size it is drawn at: its surface and
    /// the host's loft it stands on, with what bends the host and what carries its regions. A region that fills
    /// nothing on the host is refused.
    static func shellRooted(_ keys: MeshShape.ShellKeys, at address: SurfaceAddress, on host: Loft, bent: Bent?, carried: Carried? = nil, step: Int = 1) throws -> Rooted {
        let shell = try SurfaceCache.shared.shell(for: keys.spec(at: address, on: host, step: step), on: host)
        return Rooted(loft: host, mesh: shell.mesh, bent: bent, shell: shell, carried: carried)
    }

    /// Shell `n` of `mesh` as it is drawn at `t` in the pose `p`: its host drawn first, and the shell set down where
    /// the host is, in the host's space, with the host's bones and press, so it bends and gives as the surface under
    /// it does; in its own color and tones. Its box on the picture is its own surface's where its host does not bend,
    /// and the host's where it does; and it stands nearer than its host by the most it rises. Nil where its host is
    /// not drawn.
    func shellDrawn(_ n: Int, mesh: MeshShape, host: Int, pose: SkeletonPose, at t: Double, lens: FormLens, isFar: (Double?, Double) -> Bool) -> FormDrawn? {
        guard let (hostPose, _) = framePose(actors[host], t), let form = formDrawn(host, hostPose, at: t, lens: lens),
              let solid = form.solid, let under = form.surface, let made = sized(n, step: under.step), let shell = made.shell else { return nil }
        var box = (w: form.w, h: form.h, transform: form.transform)
        if under.bones == nil {
            var low = SIMD3<Double>(shell.bounds.low), high = SIMD3<Double>(shell.bounds.high)
            if let pressed = under.press {
                let scale = simd_length(SIMD3(pressed.floor.x, pressed.floor.y, pressed.floor.z))
                if scale > 0 {
                    let grow = SIMD3<Double>(repeating: pressed.share * pressed.give / scale)
                    low -= grow
                    high += grow
                }
            }
            var seen: [CGPoint] = []
            for corner in Box3(Point3(low), Point3(high)).corners {
                guard let sc = lens.seen(solid.moved(corner)) else { return nil }
                seen.append(sc.point)
            }
            let x0 = seen.map(\.x).min()!, x1 = seen.map(\.x).max()!, y0 = seen.map(\.y).min()!, y1 = seen.map(\.y).max()!
            box = (x1 - x0, y1 - y0, CGAffineTransform(translationX: (x0 + x1) / 2, y: (y0 + y1) / 2))
        }
        let near = form.near - shell.highest * Scene.drawnScale(pose.root)
        let far = isFar(mesh.tones.far, near)
        var drawn = FormDrawn(shape: mesh, w: box.w, h: box.h, transform: box.transform, path: nil, near: near, sheet: near, away: nil,
                              paint: far ? mesh.tones.farPaint ?? mesh.paint : mesh.paint)
        drawn.shade = far ? mesh.tones.farShade ?? mesh.tones.shade : mesh.tones.shade
        drawn.deeper = far ? mesh.farDeeper ?? mesh.deeper : mesh.deeper
        drawn.shineFill = far ? mesh.farShineFill ?? mesh.shineFill : mesh.shineFill
        drawn.solid = solid
        // Its surface as made for the step, which carries its open shares where it casts them (`Scene.opened`).
        drawn.surface = FormDrawn.Surface(mesh: made.mesh, threshold: 1 - 2 * mesh.lit, toWorld: under.toWorld, light: under.light, band: under.band)
        drawn.surface?.smooth = mesh.smooth
        drawn.surface?.toneStart = mesh.toneStart
        drawn.surface?.shaded = mesh.shaded
        drawn.surface?.shine = mesh.shine
        drawn.surface?.lit = litFinish(n, mesh, loft: made.loft)
        // Its lay is its host's at its addresses, so a weave on it is never fitted round its own vertices.
        drawn.surface?.lit?.pattern?.fits = false
        drawn.surface?.bones = under.bones
        drawn.surface?.press = under.press
        drawn.surface?.step = under.step
        drawn.surface?.host = [under.mesh]
        drawn.surface?.edgeLine = mesh.edgeLine
        return drawn
    }
}
