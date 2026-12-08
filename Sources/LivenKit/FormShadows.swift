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
    /// it: nil where the floor's plane cannot be read.
    func shadowLens(onto floor: Int, light from: SIMD3<Double>, at t: Double) -> FormLens? {
        let laid = restingWorld(.shape(floor), at: t)
        guard let back = laid.inverse, let o = laid.applied(to: Point3(0, 0, 0)),
              let (light, normal) = Scene.castingLight(Direction3(from), normal: laid.applied(to: Direction3.near)),
              let plane = Plane(through: o, normal: normal) else { return nil }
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
    func meshShadow(_ n: Int, at t: Double, lens: FormLens) -> (mesh: SurfaceMesh, world: Transform3, box: CGRect, alpha: Double, bones: SurfaceBones?)? {
        guard let onto = lens.onto, formPlaces[n] != nil, actors[n].shape is MeshShape,
              let (p, _) = framePose(actors[n], t), p.alpha > 0, !dark(actors[n], t),
              let drawn = formDrawn(n, p, at: t, lens: lens), let solid = drawn.solid, let surface = drawn.surface,
              let slide = Scene.sliding(onto: onto.plane, light: onto.light, lift: ContactShadow.meshLift / onto.k) else { return nil }
        let box = CGRect(x: drawn.transform.tx - drawn.w / 2, y: drawn.transform.ty - drawn.h / 2, width: drawn.w, height: drawn.h)
        return (surface.mesh, slide * solid, box, p.alpha, surface.bones)
    }

    /// The meshes' shadows of `o`, a use of a member in depth standing on its floor, at `t`: each mesh set down on the
    /// floor's plane as one flat color, the floor's shade at the mesh's alpha, in the band its meshes are, and the floor's outline in its frame
    /// coordinates, which the painter cuts them to as it cuts a clipped mark. Nil where it has no mesh or casts none.
    func meshShadows(_ o: Target, at t: Double) -> (shadows: [(mesh: SurfaceMesh, world: Transform3, color: CGColor, bones: SurfaceBones?)], floor: Int, outline: CGPath, rule: CGPathFillRule, band: Int)? {
        guard case .group(let g) = o, useRigs[g] != nil else { return nil }
        let owner = groups[g]
        guard let floor = owner.floor, let ink = owner.contactInk,
              let lens = shadowLens(onto: floor, light: owner.light?.from ?? SceneLight.defaultFrom, at: t),
              let (ground, rule) = frameOutline(floor, t) else { return nil }
        var out: [(mesh: SurfaceMesh, world: Transform3, color: CGColor, bones: SurfaceBones?)] = []
        for n in contactShapes(o) {
            guard let s = meshShadow(n, at: t, lens: lens), let color = (try? env.style.color(ink, s.alpha))?.pulled(by: owner.pull) else { continue }
            out.append((s.mesh, s.world, color, s.bones))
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
