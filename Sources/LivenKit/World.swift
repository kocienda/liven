import CoreGraphics
import Foundation
import LivenEngine
import simd

/// How a movie's things stand in the world a camera sees.
///
/// Everything a scene works out of a thing, its pose, its outline, its clips, its light edge and its lamp, is
/// worked out flat, as it always was, and read under a camera as being on the thing's own plane, in the frame's
/// coordinates. A thing's **standing** is the transform in depth that carries that plane into the world: x right, y
/// up and z toward the viewer, with the frame laid on z = 0. Only the planner, the layout, the guides and the
/// light's marks read it. A thing with none is on the picture plane, the world's z = 0.
extension Scene {
    /// A thing's standing at a moment: the transform that takes its plane, laid on the world's z = 0 as the frame
    /// is, to where it stands in the world, every standing above it included; and the plane it lies on, by which
    /// the painter groups what shares one.
    struct Standing {
        var world: Transform3
        var plane: Int
    }

    /// Which things stand in the world by more than the picture plane, worked out once when the movie is read. A
    /// thing has a standing of its own when it, a move of it or a formula gives it a `depth` other than 0 at any
    /// time, when it writes a `plane`, or when its `stand` is not a card's.
    struct Standings {
        /// Whether each shape and each group has a standing of its own.
        var shapes: [Bool] = []
        var groups: [Bool] = []
        /// The plane each lies on: a shape's own index where it has a standing, else `-(g + 1)` for the innermost
        /// group `g` at or above it that has one, else the picture plane.
        var shapePlane: [Int] = []
        var groupPlane: [Int] = []
        /// Whether anything stands off the picture plane.
        var any = false
        /// Whether each shape faces the camera, as a billboard or a held thing or inside one, so its standing
        /// changes as the camera does; and whether it is held, its lines widened on the picture.
        var facing: [Bool] = []
        var held: [Bool] = []
    }

    /// A table's `depth`, `plane` and `stand`. A billboard and a held thing face the camera, so neither takes a
    /// `plane`.
    static func readStanding(_ t: Table) throws -> (depth: Double, plane: SIMD3<Double>?, stand: Stand) {
        let depth = try t.number("depth", or: 0)
        guard depth.isFinite else { throw LivenError("\(t.here("depth")) is how deep a thing stands, a number, positive away from the viewer") }
        let plane = try faces(t, key: "plane")
        var stand = Stand.card
        if let word = try t.string("stand") {
            guard let known = Stand(rawValue: word) else {
                throw LivenError("\(t.here("stand")) is \"\(word)\": a thing stands as one of \(Stand.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", "))")
            }
            stand = known
        }
        if stand != .card, plane != nil {
            throw LivenError("\(t.here("plane")) beside `stand = \"\(stand.rawValue)\"`: such a thing faces the camera, so it has no plane of its own to turn")
        }
        return (depth, plane, stand)
    }

    /// Whether `a` has a standing of its own. A thing simulated in depth has, its depth being the simulation's.
    static func stands(_ a: Actor) -> Bool {
        a.depth != 0 || a.plane != nil || a.stand != .card || a.frame["depth"] != nil || a.moves.contains { ($0.depth ?? 0) != 0 }
            || a.physics?.depth == true
    }

    /// Refuses, once the standings are known, a thing simulated in depth that is not in the frame's own space: one
    /// inside a group with a standing of its own, whose depth and place would have to be carried through that
    /// group's plane at every step; and a use of a member in depth whose body is not a written sphere, since it has
    /// no flat outline to find one from.
    func checkDeepPhysics() throws {
        for k in 0 ..< groups.count + actors.count {
            let target = k < groups.count ? Target.group(k) : .shape(k - groups.count)
            let physics = k < groups.count ? groups[k].physics : actors[k - groups.count].physics
            guard let p = physics, p.depth else { continue }
            var up = k < groups.count ? groups[k].parent : actors[k - groups.count].parent, seen = 0
            while let g = up, seen <= groups.count {
                if standings.groups[g] {
                    throw LivenError("`\(label(target)).physics.depth`: it is inside `\(label(.group(g)))`, which stands in the world by a `depth`, `plane` or `stand` of its own: a thing simulated in depth stands in the frame's own space, in groups that stand on the picture plane")
                }
                up = groups[g].parent
                seen += 1
            }
            if case .group(let g) = target, useRigs[g] != nil {
                guard case .radius = p.body else {
                    throw LivenError("`\(label(target)).physics.depth`: a use of a member in depth has no flat outline to find its body from: give it `body = { radius = r }`")
                }
            }
        }
    }

    /// The scene's `Standings`, from its shapes and groups as built. A billboard or a held thing inside another
    /// is refused: what is inside one already faces the camera.
    func makeStandings() throws -> Standings {
        var s = Standings()
        /// The nearest group above `start` that faces the camera, and how.
        func facer(above start: Int?) -> (group: Int, stand: Stand)? {
            var up = start, steps = 0
            while let g = up, steps <= groups.count {
                if groups[g].stand != .card { return (g, groups[g].stand) }
                if heldFlat[g] != nil { return (g, .held) }
                up = groups[g].parent
                steps += 1
            }
            return nil
        }
        for k in 0 ..< groups.count + actors.count {
            let stand = k < groups.count ? groups[k].stand : actors[k - groups.count].stand
            guard stand != .card else { continue }
            if let f = facer(above: k < groups.count ? groups[k].parent : actors[k - groups.count].parent) {
                let name = k < groups.count ? groups[k].name : actors[k - groups.count].name
                throw LivenError("`\(name)` is written `stand = \"\(stand.rawValue)\"` inside `\(groups[f.group].name)`, a \(f.stand.rawValue == "held" ? "held thing" : "billboard"): it already faces the camera, so leave `stand` out")
            }
        }
        s.facing = actors.indices.map { actors[$0].stand != .card || facer(above: actors[$0].parent) != nil }
        s.held = actors.indices.map { actors[$0].stand == .held || facer(above: actors[$0].parent)?.stand == .held }
        // A flat use held in a part of a use in depth stands at the part's joint, as a held thing does.
        s.groups = groups.indices.map { Scene.stands(groups[$0]) || heldFlat[$0] != nil }
        s.shapes = actors.indices.map { Scene.stands(actors[$0]) }
        s.groupPlane = [Int](repeating: Scene.picturePlane, count: groups.count)
        // A group's plane is its own or the one above it; each is asked once, the groups above it first.
        var done = [Bool](repeating: false, count: groups.count)
        func plane(ofGroup g: Int, steps: Int) -> Int {
            if done[g] || steps > groups.count { return s.groupPlane[g] }
            done[g] = true
            s.groupPlane[g] = s.groups[g] ? -(g + 1) : (groups[g].parent.map { plane(ofGroup: $0, steps: steps + 1) } ?? Scene.picturePlane)
            return s.groupPlane[g]
        }
        for g in groups.indices { _ = plane(ofGroup: g, steps: 0) }
        s.shapePlane = actors.indices.map { n in
            s.shapes[n] ? n : (actors[n].parent.map { s.groupPlane[$0] } ?? Scene.picturePlane)
        }
        s.any = s.shapes.contains(true) || s.groups.contains(true)
        return s
    }

    /// The plane `x` lies on.
    func plane(of x: Target) -> Int {
        switch x {
        case .shape(let n): return standings.shapePlane.isEmpty ? Scene.picturePlane : standings.shapePlane[n]
        case .group(let g): return standings.groupPlane.isEmpty ? Scene.picturePlane : standings.groupPlane[g]
        }
    }

    /// The standing of a shape or a group at `t`: nil for a thing on the picture plane, which is every thing of a
    /// movie that writes no `depth`, `plane` or `stand`. Each thing with a standing of its own, from the outermost
    /// group down to the thing, stands as a card in the space of what is above it, so a wall in a room that is
    /// itself set back stands in the room. `camera` is the one the frame is seen by, which a card does not read.
    func standing(of x: Target, at t: Double, camera: Camera?) -> Standing? {
        let plane = plane(of: x)
        guard plane != Scene.picturePlane else { return nil }
        switch x {
        case .group(let g):
            return Standing(world: world(ofGroup: g, at: t, camera: camera), plane: plane)
        case .shape(let n):
            let a = actors[n]
            let above = a.parent.map { world(ofGroup: $0, at: t, camera: camera) } ?? .identity
            return Standing(world: standings.shapes[n] ? own(a, above: above, at: t, camera: camera) : above, plane: plane)
        }
    }

    /// The standings at and above group `g` at `t`, outermost first, as one transform; the identity where none of
    /// them has one. Kept for a pass in its `PoseMemo`, beside the group's pose in the frame: a pass sees by one
    /// camera at each time, so the time is the key, and a standing read with no camera is kept there only where no
    /// billboard or held thing is in the chain, which then reads none.
    private func world(ofGroup g: Int, at t: Double, camera: Camera?) -> Transform3 {
        guard standings.groupPlane[g] != Scene.picturePlane else { return .identity }
        let memo = camera != nil || !facesCamera(.group(g)) ? PoseMemo.current : nil
        let key = PoseMemo.FrameKey(scene: ObjectIdentifier(self), thing: .group(g), t: t.bitPattern)
        if let known = memo?.worlds[key] { return known }
        let above = groups[g].parent.map { world(ofGroup: $0, at: t, camera: camera) } ?? .identity
        let world = standings.groups[g] ? own(groups[g], above: above, at: t, camera: camera) : above
        memo?.worlds[key] = world
        return world
    }

    /// A thing's standing at `t` with `above` the standing of what it is in. A card stands in the space of what is
    /// above it. A billboard and a held thing take only their place from it: where `above` and the thing's own
    /// depth put its `at` in the world, `q`, they stand turned to `camera`, a billboard about the upright axis to
    /// face the eye, and a held thing square to the camera at its written size, as a thing on the picture plane
    /// is seen by the default camera. With no camera they face front at their size.
    private func own(_ a: Actor, above: Transform3, at t: Double, camera: Camera?) -> Transform3 {
        if case .group(let g)? = a.target, let h = heldFlat[g] { return heldFlatWorld(a, h, at: t, camera: camera) ?? above }
        if a.stand == .card { return above * card(a, at: t) }
        guard let (p, _) = framePose(a, t) else { return above }
        let scale = a.parent.map { frameScale(ofGroup: $0, at: t) } ?? 1
        let c = Point3(p.x, env.height - p.y, 0)
        let q = above.moved(Point3(c.x, c.y, -p.depth * scale))
        let toQ = Transform3.move(q - .origin), fromC = Transform3.move(.origin - c)
        guard let camera else { return toQ * fromC }
        switch a.stand {
        case .card:
            return above * card(a, at: t)
        case .billboard:
            let phi = atan2(camera.eye.x - q.x, camera.eye.z - q.z)
            return toQ * .turn(.y(phi)) * fromC
        case .held:
            let (r, u, f) = camera.axes
            let k: Double
            switch camera.lens {
            case .perspective(let field): k = (q - camera.eye).dot(f) * tan(field / 2) * 2 / env.height
            case .orthographic(let tall): k = tall / env.height
            }
            let square = Transform3(simd_double4x4(columns: (
                SIMD4(r.vector * k, 0),
                SIMD4(u.vector * k, 0),
                SIMD4(-f.vector * k, 0),
                SIMD4(0, 0, 0, 1)
            )))
            return toQ * square * fromC
        }
    }

    /// The standing of the plane `x`'s `at` moves in at `t`: its own standing for a thing with none of its own, and
    /// for one with its own what is above it, set back by the thing's depth and not turned, since a thing's `at` is
    /// written in the space of what it is in. Nil for a thing whose `at` moves on the picture plane.
    func placing(of x: Target, at t: Double, camera: Camera?) -> Transform3? {
        let own: Bool
        switch x {
        case .shape(let n): own = n < standings.shapes.count && standings.shapes[n]
        case .group(let g): own = g < standings.groups.count && standings.groups[g]
        }
        guard own else { return standing(of: x, at: t, camera: camera)?.world }
        let a = actor(x)
        let above = a.parent.map { world(ofGroup: $0, at: t, camera: camera) } ?? .identity
        guard let (p, _) = framePose(a, t) else { return above }
        let scale = a.parent.map { frameScale(ofGroup: $0, at: t) } ?? 1
        return above * .move(Direction3(0, 0, -p.depth * scale))
    }

    /// The world to the picture in the frame's coordinates, x right and y down, as `camera` sees it: the camera's
    /// clip coordinates laid on a picture the frame's size, w kept. What `FramePlan.world` is for a picture of one
    /// pixel a unit.
    static func picture(_ camera: Camera, width: Double, height: Double) -> Transform3 {
        let viewport = Transform3(simd_double4x4(rows: [
            SIMD4(width / 2, 0, 0, width / 2),
            SIMD4(0, -height / 2, 0, height / 2),
            SIMD4(0, 0, -1, 1),
            SIMD4(0, 0, 0, 1),
        ]))
        return viewport * camera.clip(aspect: width / height)
    }

    /// How the camera at `t` sees the plane `x` lies on, and the plane its `at` moves in: each the plane in the
    /// frame's coordinates to the picture in the frame's coordinates, to be divided by w. Nil at a flat moment.
    func seen(_ x: Target, at t: Double) -> (plane: Transform3, moves: Transform3)? {
        guard let camera = camera(at: t) else { return nil }
        return seen(x, at: t, camera: camera, picture: Scene.picture(camera, width: env.width, height: env.height))
    }

    /// `seen(_:at:)` for a camera in hand and its `picture`.
    func seen(_ x: Target, at t: Double, camera: Camera, picture: Transform3) -> (plane: Transform3, moves: Transform3) {
        let f = Transform3.frame(height: env.height)
        guard standings.any else { return (picture * f, picture * f) }
        let plane = standing(of: x, at: t, camera: camera).map { picture * $0.world * f } ?? picture * f
        let moves = placing(of: x, at: t, camera: camera).map { picture * $0 * f } ?? picture * f
        return (plane, moves)
    }

    /// A point of a plane in the frame's coordinates where `seen` shows it on the picture; nil where the division
    /// cannot place it.
    static func shown(_ p: CGPoint, through seen: Transform3) -> CGPoint? {
        let h = seen.homogeneous(Point3(Double(p.x), Double(p.y), 0))
        guard h.w != 0, (h.x / h.w).isFinite, (h.y / h.w).isFinite else { return nil }
        return CGPoint(x: h.x / h.w, y: h.y / h.w)
    }

    /// Refuses a cast shade that does not stand on its receiver's plane: it is laid on its receiver, so it is drawn
    /// where the receiver is.
    func checkCastPlanes() throws {
        for n in actors.indices {
            guard actors[n].operands.count > 1, let path = actors[n].shape as? PathShape, path.reach != nil else { continue }
            let receiver = actors[n].operands[1]
            guard plane(of: .shape(n)) != plane(of: .shape(receiver)) else { continue }
            throw LivenError("`\(actors[n].name)` is a cast shade onto `\(actors[receiver].name)`, which stands on another plane: write the cast shade in the group its receiver is in")
        }
    }

    /// Whether `x` faces the camera, a billboard or a held thing or inside one.
    func facesCamera(_ x: Target) -> Bool {
        var up: Int?
        switch x {
        case .shape(let n): return n < standings.facing.count && standings.facing[n]
        case .group(let g): up = g
        }
        var steps = 0
        while let g = up, steps <= groups.count {
            if groups[g].stand != .card || heldFlat[g] != nil { return true }
            up = groups[g].parent
            steps += 1
        }
        return false
    }

    /// The way the light comes from, `from` in the world, as it is read in the plane `x` lies on at `t`: taken back
    /// through the standing of a thing on a card seen by a camera, so its x and y are across that plane. Unchanged
    /// for a thing on the picture plane, a flat moment, and a billboard or a held thing, which take the light as a
    /// thing facing the viewer does. A thing with no standing reads no pose.
    func lightFrom(_ from: SIMD3<Double>, on x: Target, at t: Double) -> SIMD3<Double> {
        guard plane(of: x) != Scene.picturePlane, !facesCamera(x), seenByCamera(at: t),
              let s = standing(of: x, at: t, camera: nil), let back = s.world.inverse else { return from }
        return back.applied(to: Direction3(from)).vector
    }

    /// The transform that carries a point of the plane `x` lies on, in the frame's coordinates, into the world at
    /// `t`, seen by the camera of that moment: `standing · F`, or `F` for a thing on the picture plane or at a flat
    /// moment.
    func toWorld(_ x: Target, at t: Double) -> Transform3 {
        let f = Transform3.frame(height: env.height)
        guard plane(of: x) != Scene.picturePlane, let camera = camera(at: t), let s = standing(of: x, at: t, camera: camera) else { return f }
        return s.world * f
    }

    /// The same as it stands with no camera turning it, a billboard and a held thing facing front, at a moment a
    /// camera sees: what a contact shadow is laid by, so it stays where its thing stands as the camera moves.
    /// Asks whether a camera sees and never works its formulas out, so it is what `toWorld` gives for a thing that
    /// stands as a card, with no camera in hand.
    func restingWorld(_ x: Target, at t: Double) -> Transform3 {
        let f = Transform3.frame(height: env.height)
        guard plane(of: x) != Scene.picturePlane, seenByCamera(at: t), let s = standing(of: x, at: t, camera: nil) else { return f }
        return s.world * f
    }

    /// Whether `a` and `b` lie on one plane at `t`: the same plane, or both seen flat.
    func onePlane(_ a: Target, _ b: Target, at t: Double) -> Bool {
        plane(of: a) == plane(of: b) || !seenByCamera(at: t)
    }

    /// The affine that carries a caster's outline, in the frame's coordinates on its plane, along the light onto
    /// the receiver's plane and into its frame coordinates: each point taken into the world, moved along `−from`
    /// until it meets the receiver's plane, and taken back. Nil where the light runs along the receiver's plane, or
    /// where the caster's `center` stands on the far side of it from the light.
    func carried(from caster: Target, onto receiver: Target, light from: SIMD3<Double>, center: CGPoint, at t: Double) -> CGAffineTransform? {
        let c = toWorld(caster, at: t), r = toWorld(receiver, at: t)
        guard let back = r.inverse, let o = r.applied(to: Point3(0, 0, 0)) else { return nil }
        guard let normal = r.applied(to: Direction3(0, 0, 1)).unit, let plane = Plane(through: o, normal: normal) else { return nil }
        let l = Direction3(from), lean = l.dot(plane.normal)
        guard abs(lean) > 1e-9 else { return nil }
        func onto(_ p: CGPoint) -> (Double, CGPoint)? {
            guard let w = c.applied(to: Point3(p.x, p.y, 0)) else { return nil }
            let s = plane.distance(to: w) / lean
            guard let q = back.applied(to: w - l * s) else { return nil }
            return (s, CGPoint(x: q.x, y: q.y))
        }
        guard let (s, _) = onto(center), s > 0,
              let (_, a) = onto(.zero), let (_, x) = onto(CGPoint(x: 1, y: 0)), let (_, y) = onto(CGPoint(x: 0, y: 1)) else { return nil }
        return CGAffineTransform(a: x.x - a.x, b: x.y - a.y, c: y.x - a.x, d: y.y - a.y, tx: a.x, ty: a.y)
    }

    /// The place a shape's item stands at `t`, worked out from its pose with nothing asked of its kind: its flat
    /// place in the frame, before the Stage's move and a panel's transform. What `planned(of:at:…)` gives an item
    /// of a thing with a standing, which sets no type on the picture's pixels.
    func flatPlace(of n: Int, at t: Double) -> CGAffineTransform? {
        let a = actors[n]
        guard let (p, _) = a.parent == nil ? pose(a, t) : framePose(a, t) else { return nil }
        return p.isPlain ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180) : p.frameMatrix(group: false)
    }

    /// Whether two places differ by no more than 1e-9 in any element.
    static func samePlace(_ a: Transform3, _ b: Transform3) -> Bool {
        let d = a.matrix - b.matrix
        return [d.columns.0, d.columns.1, d.columns.2, d.columns.3].allSatisfy { abs($0).max() <= 1e-9 }
    }

    /// A card's own standing at `t`, in the space of what is above it: turned about its own `at` by the shortest
    /// turn that takes the way the picture plane faces to its `plane`, then set back by its pose's `depth` times
    /// the scale of the groups above it. The identity while it is not in the frame.
    private func card(_ a: Actor, at t: Double) -> Transform3 {
        guard let (p, _) = framePose(a, t) else { return .identity }
        let scale = a.parent.map { frameScale(ofGroup: $0, at: t) } ?? 1
        let back = Transform3.move(Direction3(0, 0, -p.depth * scale))
        guard let turn = turn(of: a, at: t) else { return back }
        let at = Point3(p.x, env.height - p.y, 0)
        return back * .move(at - .origin) * .turn(turn) * .move(.origin - at)
    }

    /// The turn a thing's `plane` gives it at `t`, nil for one that faces front. The plane's way is written in the
    /// space the thing is written in, so its x and y go through the turn and the flip of the groups above it as they
    /// stand in the frame, in the frame's sense with y down, and not through their scale: a wall in a mirrored room
    /// faces the other way, and one in a room drawn at twice its size faces as it did.
    private func turn(of a: Actor, at t: Double) -> Turn3? {
        guard let n = a.plane else { return nil }
        var x = n.x, y = -n.y
        if let g = a.parent, let (u, _) = groupPose(g, t) {
            let m = u.frameMatrix(group: true)
            let k = sqrt(abs(Double(m.a * m.d - m.b * m.c)))
            if k > 0 {
                (x, y) = ((Double(m.a) * x + Double(m.c) * y) / k, (Double(m.b) * x + Double(m.d) * y) / k)
            }
        }
        let way = Direction3(x, -y, n.z)
        guard let unit = way.unit, unit.dot(.near) < 1 - 1e-12 else { return nil }
        return Turn3(from: .near, to: unit)
    }

    /// The box the world rests in: the frame's rect on z = 0, every drawn thing that stands off the picture
    /// plane as it stands at the movie's start and at its end, each by a square that holds its box however it is
    /// turned in its plane, and every route a use rides, its rider held at each point along it (`ridersBox`).
    func makeWorldBox() -> Box3 {
        var box = Box3(Point3(0, 0, 0), Point3(env.width, env.height, 0))
        if let riders = ridersBox() { box = box.union(riders) }
        guard standings.any else { return box }
        let toWorld = Transform3.frame(height: env.height)
        PoseMemo.during {
            for t in Set([0, until]) {
                for n in actors.indices where standings.shapePlane[n] != Scene.picturePlane {
                    guard let s = standing(of: .shape(n), at: t, camera: nil), let (p, _) = framePose(actors[n], t) else { continue }
                    let r = (p.w * p.w + p.h * p.h).squareRoot() / 2
                    let corners = [(-r, -r), (r, -r), (r, r), (-r, r)].map { s.world.moved(toWorld.moved(Point3(p.x + $0.0, p.y + $0.1, 0))) }
                    guard corners.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }), let held = Box3(holding: corners) else { continue }
                    box = box.union(held)
                }
            }
        }
        return box
    }

    /// Every route a use rides, sampled along its length, each point the center of a cube that holds the rider
    /// however it turns: twice the reach of its joints from its root at the movie's start, which leaves room for the
    /// forms on them. A rider may be anywhere along its route at some moment, so the whole route is taken in.
    func ridersBox() -> Box3? {
        var box: Box3?
        PoseMemo.during {
            for (g, group) in groups.enumerated() {
                guard let ride = group.route else { continue }
                var reach = 0.0
                if let pose = skeleton(of: g, at: 0) {
                    let root = pose.root.moved(.origin)
                    for w in pose.worlds { reach = max(reach, w.moved(.origin).distance(to: root)) }
                }
                let r = 2 * reach
                guard r.isFinite, ride.route.length.isFinite else { continue }
                let samples = 32
                for k in 0...samples {
                    let p = ride.route.point(at: ride.route.length * Double(k) / Double(samples))
                    guard p.x.isFinite, p.y.isFinite, p.z.isFinite else { continue }
                    let cube = Box3(Point3(p.x - r, p.y - r, p.z - r), Point3(p.x + r, p.y + r, p.z + r))
                    box = box.map { $0.union(cube) } ?? cube
                }
            }
        }
        return box
    }

    /// What `liven check` notes of things that stand in depth: a movie that stands things in depth and states no
    /// camera, which draws them flat; and a `clip`, a `trace`, a move's `along` or a `frame` formula's reader that
    /// names a thing standing on another plane, which is read flat, as it lies on its own plane. A note, never a
    /// refusal: the movie draws as it is.
    func makePlaneNotes() -> [String] {
        guard standings.any else { return [] }
        func name(_ x: Target) -> String { "`\(actor(x).name)`" }
        if !hasCamera {
            let first = groups.indices.first { standings.groups[$0] }.map { Target.group($0) } ?? actors.indices.first { standings.shapes[$0] }.map { Target.shape($0) }
            return first.map { ["\(name($0)) stands in depth, and the movie states no `[camera]`: `depth`, `plane` and `stand` draw nothing differently without one"] } ?? []
        }
        var notes: [String] = []
        func note(_ x: Target, _ key: String, _ y: Target) {
            guard plane(of: x) != plane(of: y) else { return }
            notes.append("\(name(x))'s \(key) names \(name(y)), which stands on another plane: it is read as it lies on its own plane, flat")
        }
        for a in groups + actors {
            guard let x = a.target else { continue }
            if let n = a.clip { note(x, "`clip`", .shape(n)) }
            if let n = a.trace?.shape { note(x, "`trace`", .shape(n)) }
            for m in a.moves {
                if case .shape(let n, _, _, _)? = m.along { note(x, "move's `along`", .shape(n)) }
            }
            var seen = Set<Target>()
            for y in frameReadEdges[x] ?? [] where seen.insert(y).inserted { note(x, "`frame` formula", y) }
        }
        return notes
    }
}
