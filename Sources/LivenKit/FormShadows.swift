import Foundation
import CoreGraphics
import LivenEngine
import simd

extension ContactShadow {
    /// The least rise over its floor a form's shadow is cast from, 30°: no shadow is longer than about 1.7 times its
    /// thing is tall, long enough to be seen beside its thing under the default light, which comes from the viewer's
    /// side and would hide a shorter one behind it. A light higher than this is honored exactly; a lower one keeps its
    /// way across the floor and rises to it.
    static let leastRise = Double.pi / 6
    /// How far along the light a mesh's shadow keeps its height over the floor: a thousandth, nearly flat but whole.
    static let meshSqueeze = 1e-3
    /// How far a mesh's shadow stands over its floor along its normal, in the floor's px, as art stands over its mesh.
    static let meshLift = 0.25
    /// How near its floor a form's or a mesh's lowest point must stand to lay a contact patch, in the floor's px.
    static let patchReach = 4.0
    /// The lowest share of its height, measured up from its lowest point, a form or a mesh lays its patch by.
    static let patchShare = 0.15
    /// How many tones deeper than the cast shadow a patch is painted, so it shows inside one.
    static let patchDepth = 1.0
    /// How far a mesh's patch stands over its floor, in the floor's px: over the cast shadow of a mesh up to 1,250
    /// px tall, which keeps `meshSqueeze` of its height, so where the two overlap the patch is what is seen.
    static let patchLift = 1.5
    /// How high over its floor a pressed mesh bulges, in presses: four times as far as it gives.
    static let pressBand = 4.0
    /// The share of its press a pressed mesh spreads by at the floor, where its surface stands upright.
    static let pressShare = 0.5
}

/// The shadow of a member in depth on the floor its use names: each of its forms laid along the light onto the
/// floor's plane, read in the floor's own frame coordinates, as one outline cut to the floor's and filled in the
/// floor's shade. It is worked from the use's joints and the light, both in the world, and asks nothing of the camera,
/// so it is kept from when the use and its floor stop however the camera moves.
extension Scene {
    /// The light a form's shadow is cast by onto a floor whose normal is `normal`, toward it and of length 1, and the
    /// normal on the light's side: `from` itself where it stands at least `ContactShadow.leastRise` over the floor, and
    /// else raised to that rise with its way across the floor kept, straight down where it has none. Nil where either
    /// has no length.
    static func castingLight(_ from: Direction3, normal: Direction3) -> (light: Direction3, normal: Direction3)? {
        guard let l = from.unit, var n = normal.unit else { return nil }
        if l.dot(n) < 0 { n = -n }
        let rise = l.dot(n), least = sin(ContactShadow.leastRise)
        if rise >= least { return (l, n) }
        guard let across = (l - n * rise).unit else { return (n, n) }
        return ((n * least + across * cos(ContactShadow.leastRise)).unit ?? n, n)
    }

    /// The shadow lens onto shape `floor` at `t` of a light from `from`, the floor as it stands with no camera turning
    /// it, or with `overhead` of a light straight over the floor on that light's side, which a contact patch is cast
    /// by: nil where the floor's plane cannot be read.
    func shadowLens(onto floor: Int, light from: SIMD3<Double>, at t: Double, overhead: Bool = false) -> FormLens? {
        let laid = restingWorld(.shape(floor), at: t)
        guard let back = laid.inverse, let o = laid.applied(to: Point3(0, 0, 0)),
              let (cast, normal) = Scene.castingLight(Direction3(from), normal: laid.applied(to: Direction3.near)),
              let plane = Plane(through: o, normal: normal) else { return nil }
        // A contact patch is cast straight down onto the floor, from the side the light is on.
        let light = overhead ? normal : cast
        let across = (laid.applied(to: Direction3.right).length + laid.applied(to: Direction3.up).length) / 2
        guard across > 1e-12 else { return nil }
        return FormLens(onto: plane, light: light, back: back, k: 1 / across, width: env.width, height: env.height)
    }

    /// Form `n`'s shadow at `t` through the shadow lens `lens`, in the floor's frame coordinates: a limb's outline with
    /// its widths, a block's hull of its eight corners, and a ball's ellipse, the shadow a sphere casts, as wide as the
    /// ball across the light's way and longer along it by one over the light's rise. Nil for a mark, a mesh, and a form
    /// not drawn, unseen or wholly faded at `t`.
    func formShadow(_ n: Int, at t: Double, lens: FormLens) -> CGPath? {
        guard let place = formPlaces[n], place.over == nil, !(actors[n].shape is MeshShape),
              let (p, _) = framePose(actors[n], t), p.alpha > 0, !dark(actors[n], t) else { return nil }
        if let ball = actors[n].shape as? BallShape {
            guard let onto = lens.onto, let rig = useRigs[place.use], let pose = skeleton(of: place.use, at: t),
                  let c = Scene.formWorld(ball.at, rig: rig, pose: pose, part: pose.worlds[place.part]), let sc = lens.seen(c) else { return nil }
            let r = (p.radius ?? ball.radius) * Scene.drawnScale(pose.root) * sc.k
            let rise = onto.light.dot(onto.plane.normal)
            var angle = 0.0, long = r
            if let way = (onto.light - onto.plane.normal * rise).unit, let a = lens.seen(c + way) {
                angle = atan2(a.point.y - sc.point.y, a.point.x - sc.point.x)
                long = r / max(rise, 1e-9)
            }
            var m = CGAffineTransform(translationX: sc.point.x, y: sc.point.y).rotated(by: angle)
            return CGPath(ellipseIn: CGRect(x: -long, y: -r, width: 2 * long, height: 2 * r), transform: &m)
        }
        guard let drawn = formDrawn(n, p, at: t, lens: lens) else { return nil }
        var m = drawn.transform
        if let path = drawn.path { return path.copy(using: &m) }
        return (drawn.shape as? Outlined)?.outline(w: drawn.w, h: drawn.h).copy(using: &m)
    }

    /// The transform that slides a point in the world along `light` onto `plane` and lifts it `lift` along the plane's
    /// normal: squeezed along the light to `ContactShadow.meshSqueeze` of its height over the plane rather than to
    /// nothing, so it keeps an inverse and is the same picture. Nil where the light runs along the plane.
    static func sliding(onto plane: Plane, light: Direction3, lift: Double) -> Transform3? {
        let l = light.vector, n = plane.normal.vector, lean = simd_dot(l, n)
        guard lean > 1e-9 else { return nil }
        let k = (1 - ContactShadow.meshSqueeze) / lean
        var m = matrix_identity_double4x4
        for j in 0 ..< 3 { m[j] = SIMD4(SIMD3(m[j].x, m[j].y, m[j].z) - l * (k * n[j]), 0) }
        m[3] = SIMD4(l * (k * plane.offset) + n * lift, 1)
        return Transform3(m)
    }

    /// Mesh `n`'s shadow on the floor the lens `lens` lays onto at `t`: the mesh itself, a rooted lock among them, set
    /// down in the world by `world`, which slides its part's world onto the floor along the lens's light and lifts it a
    /// quarter px over it, and its box on the floor in the floor's frame coordinates, its bounds' corners laid there.
    /// A mesh that bends casts the bent mesh: the same bones carry it before it is slid onto the floor.
    /// Nil for anything but a mesh, and a mesh not drawn, unseen or wholly faded at `t`.
    func meshShadow(_ n: Int, at t: Double, lens: FormLens) -> (mesh: SurfaceMesh, world: Transform3, box: CGRect, alpha: Double, bones: SurfaceBones?, press: SurfacePress?, morph: SurfaceMorph?, amounts: [Float])? {
        guard let onto = lens.onto, formPlaces[n] != nil, actors[n].shape is MeshShape,
              let (p, _) = framePose(actors[n], t), p.alpha > 0, !dark(actors[n], t),
              let drawn = formDrawn(n, p, at: t, lens: lens), let solid = drawn.solid, let surface = drawn.surface,
              let slide = Scene.sliding(onto: onto.plane, light: onto.light, lift: ContactShadow.meshLift / onto.k) else { return nil }
        let box = CGRect(x: drawn.transform.tx - drawn.w / 2, y: drawn.transform.ty - drawn.h / 2, width: drawn.w, height: drawn.h)
        // Pressed, it casts the mesh as pressed: the press is worked in its own space, before it is slid here.
        return (surface.mesh, slide * solid, box, p.alpha, surface.bones, surface.press, surface.morph, surface.amounts)
    }

    /// The meshes' shadows of `o`, a use of a member in depth standing on its floor, at `t`: each mesh set down on the
    /// floor's plane as one flat color, the floor's shade at the mesh's alpha, in the band its meshes are, and the floor's outline in its frame
    /// coordinates, which the painter cuts them to as it cuts a clipped mark. Nil where it has no mesh or casts none.
    func meshShadows(_ o: Target, at t: Double) -> (shadows: [(mesh: SurfaceMesh, world: Transform3, color: CGColor, bones: SurfaceBones?, press: SurfacePress?, morph: SurfaceMorph?, amounts: [Float])], floor: Int, outline: CGPath, rule: CGPathFillRule, band: Int)? {
        guard case .group(let g) = o, useRigs[g] != nil else { return nil }
        let owner = groups[g]
        guard let floor = owner.floor, let ink = owner.contactInk,
              let lens = shadowLens(onto: floor, light: owner.light?.from ?? SceneLight.defaultFrom, at: t),
              let (ground, rule) = frameOutline(floor, t) else { return nil }
        var out: [(mesh: SurfaceMesh, world: Transform3, color: CGColor, bones: SurfaceBones?, press: SurfacePress?, morph: SurfaceMorph?, amounts: [Float])] = []
        for n in contactShapes(o) {
            guard let s = meshShadow(n, at: t, lens: lens), let color = (try? env.style.color(ink, s.alpha))?.pulled(by: owner.pull) else { continue }
            out.append((s.mesh, s.world, color, s.bones, s.press, s.morph, s.amounts))
        }
        if out.isEmpty { return nil }
        return (shadows: out, floor: floor, outline: ground, rule: rule, band: outermostUse(g))
    }

    /// The shadow of `o`, a use of a member in depth standing on `floor`, at `t`: its forms' shadows as one outline
    /// laid on the floor's plane, cut to the floor's outline, in `ink` at the use's alpha. Nil where it casts none
    /// there.
    func formShadows(_ o: Target, owner: Actor, floor: Int, ink: String, at t: Double) -> (path: CGPath, color: CGColor, on: Int?)? {
        guard let lens = shadowLens(onto: floor, light: owner.light?.from ?? SceneLight.defaultFrom, at: t),
              let (ground, rule) = frameOutline(floor, t) else { return nil }
        var shadow: CGPath?, alpha = 0.0
        for n in contactShapes(o) {
            guard let path = formShadow(n, at: t, lens: lens), !path.isEmpty, let (p, _) = framePose(actors[n], t) else { continue }
            // One opaque color: where two forms' shadows overlap they darken the floor once.
            shadow = shadow.map { $0.union(path) } ?? path
            alpha = max(alpha, p.alpha)
        }
        guard let shadow, alpha > 0 else { return nil }
        let path = shadow.intersection(ground, using: rule)
        guard !path.isEmpty, let color = (try? env.style.color(ink, alpha))?.pulled(by: owner.pull) else { return nil }
        return (path, color, floor)
    }

    // MARK: - The contact patch

    /// The height over the plane a patch is cut at for a thing whose lowest point stands `low` over it and its
    /// highest `high`: its lowest `ContactShadow.patchShare`. Nil where the thing stands more than `reach` clear of
    /// the plane, and lays none.
    static func patchCut(low: Double, high: Double, reach: Double) -> Double? {
        guard low <= reach, high > low else { return nil }
        return low + ContactShadow.patchShare * (high - low)
    }

    /// Half the width a round thing of radius `r` has where it is cut `d` over its lowest point: nothing at 0, its
    /// radius at `r` and past it.
    static func chord(_ r: Double, _ d: Double) -> Double {
        let d = min(max(d, 0), r)
        return (r * r - (r - d) * (r - d)).squareRoot()
    }

    /// Form `n`'s contact patch at `t` through the overhead lens `lens`, in the floor's frame coordinates: what of it
    /// stands in its lowest share, seen from straight over the floor. A ball's is the disc its cap is cut at; a limb's
    /// the stretch of it that low, as wide at each end as a round limb is cut there; a block's the hull of its
    /// corners that low and of where its edges cross the cut. Nil for a mark, a mesh, a form not drawn, unseen or
    /// wholly faded at `t`, and one whose lowest point stands more than `ContactShadow.patchReach` clear of the floor.
    func formPatch(_ n: Int, at t: Double, lens: FormLens) -> CGPath? {
        guard let onto = lens.onto, let place = formPlaces[n], place.over == nil, !(actors[n].shape is MeshShape),
              let (p, _) = framePose(actors[n], t), p.alpha > 0, !dark(actors[n], t),
              let rig = useRigs[place.use], let pose = skeleton(of: place.use, at: t) else { return nil }
        let part = pose.worlds[place.part], s = Scene.drawnScale(pose.root), reach = ContactShadow.patchReach / onto.k
        let world = { (q: FormPoint) in Scene.formWorld(q, rig: rig, pose: pose, part: part) }
        let over = { (q: Point3) in onto.plane.distance(to: q) }
        func disc(_ c: CGPoint, _ r: Double) -> CGPath? {
            r > 1e-9 ? CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil) : nil
        }
        switch actors[n].shape {
        case let ball as BallShape:
            guard let c = world(ball.at), let sc = lens.seen(c) else { return nil }
            let r = (p.radius ?? ball.radius) * s
            guard let cut = Scene.patchCut(low: over(c) - r, high: over(c) + r, reach: reach) else { return nil }
            return disc(sc.point, Scene.chord(r, cut - (over(c) - r)) * sc.k)
        case let form as LimbForm:
            guard let a = world(form.from), let b = world(form.to) else { return nil }
            var limb = form.limb
            if let framed = Scene.framedLimb(limb, p.framed) { limb = framed }
            let ra = limb.width[0] / 2 * s, rb = limb.width[1] / 2 * s
            let la = over(a) - ra, lb = over(b) - rb
            guard let cut = Scene.patchCut(low: min(la, lb), high: max(over(a) + ra, over(b) + rb), reach: reach) else { return nil }
            // The stretch of the limb whose underside is below the cut, by shares of its length.
            var t0 = 0.0, t1 = 1.0
            if la > cut { t0 = (cut - la) / (lb - la) } else if lb > cut { t1 = (cut - la) / (lb - la) }
            func end(_ u: Double) -> (point: CGPoint, half: Double)? {
                guard let sc = lens.seen(a.mixed(with: b, by: u)) else { return nil }
                return (sc.point, Scene.chord(ra + (rb - ra) * u, cut - (la + (lb - la) * u)) * sc.k)
            }
            guard let from = end(t0), let to = end(t1) else { return nil }
            let dx = to.point.x - from.point.x, dy = to.point.y - from.point.y, length = hypot(dx, dy)
            // Stood on end, it is a disc under it.
            if length < 0.5 { return disc(from.half > to.half ? from.point : to.point, max(from.half, to.half)) }
            guard from.half > 1e-9 || to.half > 1e-9 else { return nil }
            limb.width = [2 * from.half, 2 * to.half]
            limb.swell = [0, 0]
            var m = CGAffineTransform(translationX: (from.point.x + to.point.x) / 2, y: (from.point.y + to.point.y) / 2).rotated(by: atan2(dy, dx))
            return limb.outline(w: length, h: limb.thickness).copy(using: &m)
        case let block as BlockShape:
            guard let c = world(block.at) else { return nil }
            let halves = [part.applied(to: Direction3(block.size[0] / 2, 0, 0)), part.applied(to: Direction3(0, block.size[1] / 2, 0)),
                          part.applied(to: Direction3(0, 0, block.size[2] / 2))]
            let corners = (0..<8).map { i in (0..<3).reduce(c) { $0 + halves[$1] * (i & (1 << $1) == 0 ? -1 : 1) } }
            let heights = corners.map(over)
            guard let cut = Scene.patchCut(low: heights.min()!, high: heights.max()!, reach: reach) else { return nil }
            var low = corners.indices.filter { heights[$0] <= cut }.map { corners[$0] }
            for i in 0..<8 {
                for axis in 0..<3 where i & (1 << axis) == 0 {
                    let j = i | (1 << axis)
                    guard (heights[i] - cut) * (heights[j] - cut) < 0 else { continue }
                    low.append(corners[i].mixed(with: corners[j], by: (cut - heights[i]) / (heights[j] - heights[i])))
                }
            }
            let hull = Scene.hull(low.compactMap { lens.seen($0)?.point })
            guard hull.count >= 3 else { return nil }
            let path = CGMutablePath()
            path.addLines(between: hull)
            path.closeSubpath()
            return path
        default:
            return nil
        }
    }

    /// The contact patch of `o`, a use of a member in depth standing on its floor, at `t`: its forms' patches as one
    /// outline laid on the floor's plane straight under them, cut to the floor's outline, in the floor's shade a tone
    /// deeper at the use's alpha, so it shows inside the cast shadow and replaces it there rather than darkening it
    /// again. Nil where it lays none. Once the use and its floor have stopped it is kept, as its shadow is.
    func patch(_ o: Target, at t: Double) -> (path: CGPath, color: CGColor, on: Int?)? {
        guard case .group(let g) = o, useRigs[g] != nil else { return nil }
        if let settle = contactSettle(o), t > settle { return patchKept.answer(o) { workedPatch(o, at: t) } }
        return workedPatch(o, at: t)
    }

    /// The contact patch of `o` at `t`, worked out.
    func workedPatch(_ o: Target, at t: Double) -> (path: CGPath, color: CGColor, on: Int?)? {
        guard case .group(let g) = o else { return nil }
        let owner = groups[g]
        guard let floor = owner.floor, let ink = owner.patchInk,
              let lens = shadowLens(onto: floor, light: owner.light?.from ?? SceneLight.defaultFrom, at: t, overhead: true),
              let (ground, rule) = frameOutline(floor, t) else { return nil }
        var patch: CGPath?, alpha = 0.0
        for n in contactShapes(o) {
            guard let path = formPatch(n, at: t, lens: lens), !path.isEmpty, let (p, _) = framePose(actors[n], t) else { continue }
            patch = patch.map { $0.union(path) } ?? path
            alpha = max(alpha, p.alpha)
        }
        guard let patch, alpha > 0 else { return nil }
        let path = patch.intersection(ground, using: rule)
        guard !path.isEmpty, let color = (try? env.style.color(ink, alpha))?.pulled(by: owner.pull) else { return nil }
        return (path, color, floor)
    }

    /// How far the forms' patch of `o` is set over its floor under a camera where the use's meshes cast shadows too,
    /// in the floor's own frame coordinates: `ContactShadow.patchLift` along the floor's normal on the light's side,
    /// as a mesh's patch is lifted, so a mesh's cast shadow, which stands a little over the floor, does not hide it.
    func patchLift(_ o: Target, at t: Double) -> Transform3 {
        guard case .group(let g) = o, let floor = groups[g].floor else { return .identity }
        let near = restingWorld(.shape(floor), at: t).applied(to: Direction3.near)
        let toward = Direction3(groups[g].light?.from ?? SceneLight.defaultFrom)
        return .move(Direction3(0, 0, near.dot(toward) < 0 ? -ContactShadow.patchLift : ContactShadow.patchLift))
    }

    /// How low and how high a mesh stands over `plane`, placed by `solid` after its `bones`: its vertices' own, so a
    /// wheel that turns keeps the height it has; a cage blended between its shapes, by `morph` at `amounts`, its
    /// blended vertices'. Nil for a mesh of no vertices.
    static func heights(of mesh: SurfaceMesh, bones: SurfaceBones?, solid: Transform3, over plane: Plane,
                        morph: SurfaceMorph? = nil, amounts: [Float] = []) -> (low: Double, high: Double)? {
        let positions = morph?.positions(amounts: amounts) ?? mesh.positions
        guard !positions.isEmpty else { return nil }
        let row = Scene.heightRow(solid, over: plane)
        let bones = bones.flatMap { $0.atRest ? nil : $0 }
        // One place a ring: a bent mesh's vertices share their `along` round each ring.
        var places: [Float: SurfaceBones.Place] = [:]
        var low = Double.infinity, high = -Double.infinity
        // A surface that carries regions: each vertex by its own shares of the carriers.
        let shares = bones.flatMap { $0.carriers.isEmpty ? nil : mesh.carried }
        for (i, v) in positions.enumerated() {
            var q = SIMD3(Double(v.x), Double(v.y), Double(v.z))
            if let bones, let shares {
                q = bones.carried(Point3(q), along: Double(mesh.addresses[i].x), shares: shares[i]).vector
            } else if let bones {
                let along = mesh.addresses[i].x
                let place = places[along] ?? bones.place(at: Double(along))
                places[along] = place
                q = place.applied(to: Point3(q)).vector
            }
            let h = simd_dot(SIMD3(row.x, row.y, row.z), q) + row.w
            low = min(low, h)
            high = max(high, h)
        }
        return (low, high)
    }

    /// The row that reads a height over `plane` off a point of a surface placed by `solid`: `xyz · p + w`.
    static func heightRow(_ solid: Transform3, over plane: Plane) -> SIMD4<Double> {
        let m = solid.matrix, n = plane.normal.vector
        func part(_ c: SIMD4<Double>) -> Double { simd_dot(n, SIMD3(c.x, c.y, c.z)) }
        return SIMD4(part(m[0]), part(m[1]), part(m[2]), part(m[3]) - plane.offset)
    }

    /// The meshes' contact patches of `o`, a use of a member in depth standing on its floor, at `t`: each mesh whose
    /// lowest point stands within `ContactShadow.patchReach` of the floor set straight down on it as its cast shadow
    /// is slid there, a little over it, in the floor's shade a tone deeper, with the cut that leaves out all of it
    /// but its lowest share, and the floor's outline they are cut to. Nil where it has no mesh or lays none.
    func meshPatches(_ o: Target, at t: Double) -> (patches: [(mesh: SurfaceMesh, world: Transform3, color: CGColor, bones: SurfaceBones?, cut: SIMD4<Double>, press: SurfacePress?, morph: SurfaceMorph?, amounts: [Float])], floor: Int, outline: CGPath, rule: CGPathFillRule, band: Int)? {
        guard case .group(let g) = o, useRigs[g] != nil else { return nil }
        let owner = groups[g]
        guard let floor = owner.floor, let ink = owner.patchInk,
              let lens = shadowLens(onto: floor, light: owner.light?.from ?? SceneLight.defaultFrom, at: t, overhead: true), let onto = lens.onto,
              let slide = Scene.sliding(onto: onto.plane, light: onto.light, lift: ContactShadow.patchLift / onto.k),
              let (ground, rule) = frameOutline(floor, t) else { return nil }
        var out: [(mesh: SurfaceMesh, world: Transform3, color: CGColor, bones: SurfaceBones?, cut: SIMD4<Double>, press: SurfacePress?, morph: SurfaceMorph?, amounts: [Float])] = []
        for n in contactShapes(o) {
            guard formPlaces[n] != nil, actors[n].shape is MeshShape, let (p, _) = framePose(actors[n], t), p.alpha > 0, !dark(actors[n], t),
                  let drawn = formDrawn(n, p, at: t, lens: lens), let solid = drawn.solid, let surface = drawn.surface,
                  var heights = patchHeights.answer(n, mesh: surface.mesh, amounts: surface.amounts, solid: solid, bones: surface.bones, plane: onto.plane, {
                      Scene.heights(of: surface.mesh, bones: surface.bones, solid: solid, over: onto.plane, morph: surface.morph, amounts: surface.amounts)
                  }) else { continue }
            // Pressed, it stands lower by what it gives and no lower than the floor: the patch is the flat spot's.
            if let press = surface.press {
                heights.low = max(heights.low - press.give, 0)
                heights.high = max(heights.high - press.give, heights.low)
            }
            guard let cut = Scene.patchCut(low: heights.low, high: heights.high, reach: ContactShadow.patchReach / onto.k),
                  let color = (try? env.style.color(ink, p.alpha))?.pulled(by: owner.pull) else { continue }
            var row = Scene.heightRow(solid, over: onto.plane)
            row.w -= cut
            out.append((surface.mesh, slide * solid, color, surface.bones, row, surface.press, surface.morph, surface.amounts))
        }
        if out.isEmpty { return nil }
        return (patches: out, floor: floor, outline: ground, rule: rule, band: outermostUse(g))
    }

    // MARK: - Press

    /// The mesh that mesh or art `n` is pressed with: itself, or for art the mesh it lies on, and for a mesh grown
    /// from another the mesh at the foot of its chain. Nil for anything else.
    func pressHost(_ n: Int) -> Int? {
        guard let place = formPlaces[n] else { return nil }
        var at = place.over ?? n, steps = 0
        while let host = formPlaces[at]?.root, steps <= Scene.rootChain {
            at = host
            steps += 1
        }
        return actors[at].shape is MeshShape ? at : nil
    }

    /// The floor a mesh of use `use` is pressed on and the use that names it: the use's own, or that of the nearest
    /// use holding it. Nil where none of them names a floor.
    func pressFloor(ofUse use: Int) -> (owner: Actor, floor: Int)? {
        var u = use, steps = 0
        while steps <= useRigs.count {
            if let floor = groups[u].floor { return (groups[u], floor) }
            guard let h = useRigs[u]?.holder else { return nil }
            u = h.use
            steps += 1
        }
        return nil
    }

    /// Whether mesh `n` may be pressed at some moment: it writes a `press`, sets one by `frame.press`, or writes none
    /// and is made of a material that gives (`restingPress`).
    func presses(_ n: Int) -> Bool {
        guard let mesh = actors[n].shape as? MeshShape else { return false }
        return mesh.press > 0 || actors[n].frame["press"] != nil || restingPress(n) != nil
    }

    /// How far mesh `n` gives at rest by its material, in its own px: its material's `give` times its `girth`, the
    /// widest of its rings or its slab's height. Nil for a mesh that writes `press`, 0 included, one that sets it by
    /// `frame.press`, and one whose material gives nothing or that has none.
    func restingPress(_ n: Int) -> Double? {
        guard let mesh = actors[n].shape as? MeshShape, !mesh.pressWritten, actors[n].frame["press"] == nil,
              let give = materialNumbers(of: .shape(n))?.give, give > 0, mesh.girth > 0 else { return nil }
        return give * mesh.girth
    }

    /// How far mesh `n` gives by its material at `t`, in its own px: its resting give (`restingPress`) and, where its
    /// use is simulated, the share its material gives since the use's latest strike (`Squash.share`), both times its
    /// `girth`. So a ball that lands flattens and recovers by its `give` and `ring` with no formula in the movie, and
    /// a stretch can take it below its rest. Nil where `restingPress` is.
    func materialPress(_ n: Int, at t: Double) -> Double? {
        guard let resting = restingPress(n), let mesh = actors[n].shape as? MeshShape,
              let m = materialNumbers(of: .shape(n)) else { return nil }
        guard let use = formPlaces[n]?.use, let i = groups[use].simulation,
              let impacts = stored?.store.last.impacts, impacts.indices.contains(i) else { return resting }
        let rate = Double(physics.rate)
        guard let latest = impacts[i].last(where: { Double($0.step) / rate <= t + 1e-9 }) else { return resting }
        let share = Squash.share(give: m.give, ring: m.ring, speed: latest.speed, since: t - Double(latest.step) / rate)
        return resting + share * mesh.girth
    }

    /// How mesh `n`, standing in the world by `solid` after its `bones` with the pose `p`, is pressed on its use's
    /// floor at `t`: the floor's plane read in its own space and what it gives, its press less how far its lowest
    /// point stands clear of the floor, so a mesh lifted clear by its press or more is not touched and one that
    /// comes down gives little by little. A mesh grown from another gives what its host does, against the same
    /// floor. Nil for a mesh that writes no press, a use with no floor and a mesh that gives nothing now.
    func meshPress(_ n: Int, _ p: Pose, mesh: SurfaceMesh, bones: SurfaceBones?, solid: Transform3, at t: Double, lens: FormLens,
                   morph: (morph: SurfaceMorph, amounts: [Float])? = nil) -> SurfacePress? {
        guard let top = pressHost(n), presses(top), let host = actors[top].shape as? MeshShape, let place = formPlaces[n],
              let (owner, floor) = pressFloor(ofUse: place.use) else { return nil }
        let hostPose = top == n ? p : framePose(actors[top], t)?.0
        var press = host.press
        if case .number(let d)? = hostPose?.framed[slot: FrameSlot.press] { press = d }
        // A material's give is a share of the mesh's own height, in its own px, carried into the world by the scale it
        // stands at there; a written press is in the floor's.
        let up = solid.matrix[1]
        let resting = materialPress(top, at: t).map { $0 * simd_length(SIMD3(up.x, up.y, up.z)) }
        if let resting { press = resting }
        guard press > 0, let onto = shadowLens(onto: floor, light: owner.light?.from ?? SceneLight.defaultFrom, at: t, overhead: true)?.onto else { return nil }
        // How low the pressing mesh stands: its own vertices', or its host's as the host is drawn.
        var low: Double?
        if top == n {
            let amounts = morph?.amounts ?? []
            low = patchHeights.answer(n, mesh: mesh, amounts: amounts, solid: solid, bones: bones, plane: onto.plane, {
                Scene.heights(of: mesh, bones: bones, solid: solid, over: onto.plane, morph: morph?.morph, amounts: amounts)
            })?.low
        } else if let hostPose, let drawn = formDrawn(top, hostPose, at: t, lens: lens), let s = drawn.solid, let surface = drawn.surface {
            low = patchHeights.answer(top, mesh: surface.mesh, amounts: surface.amounts, solid: s, bones: surface.bones, plane: onto.plane, {
                Scene.heights(of: surface.mesh, bones: surface.bones, solid: s, over: onto.plane, morph: surface.morph, amounts: surface.amounts)
            })?.low
        }
        guard let low else { return nil }
        let want = resting ?? press / onto.k, give = min(want, want - low)
        guard give > 0 else { return nil }
        return SurfacePress(floor: Scene.heightRow(solid, over: onto.plane), give: give, band: ContactShadow.pressBand * give, share: ContactShadow.pressShare)
    }

    /// When the shadow of `o`, a use of a member in depth, stops changing but for its floor: the latest settle of its
    /// forms' own acts and of the use, its parts and every use holding it, none of them the camera's. Nil for any
    /// other owner.
    func formShadowSettle(_ o: Target, rest: RestPoses) -> Double? {
        guard case .group(let g) = o, useRigs[g] != nil else { return nil }
        var settle = -Double.infinity
        for n in contactShapes(o) {
            guard let place = formPlaces[n], place.over == nil else { continue }
            guard let own = formOwnStirs(of: actors[n]) else { return .infinity }
            settle = own.reduce(settle) { $1.upperBound.isNaN ? .infinity : max($0, $1.upperBound) }
            for u in formGroups(ofUse: place.use) { settle = max(settle, rest.groupFrame[u]) }
        }
        return settle
    }
}
