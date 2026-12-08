import CoreGraphics
import Foundation

/// Two things that may touch, keyed in one order whichever is named first: shapes before groups, each by index.
struct BodyPair: Hashable {
    let a: Scene.Target, b: Scene.Target

    init(_ x: Scene.Target, _ y: Scene.Target) {
        if BodyPair.rank(x) <= BodyPair.rank(y) { a = x; b = y } else { a = y; b = x }
    }

    static func rank(_ x: Scene.Target) -> (Int, Int) {
        switch x {
        case .shape(let n): return (0, n)
        case .group(let i): return (1, i)
        }
    }
}

/// A body in the frame: a circle of `r` or an unturned box of half-sides `hw`, `hh`, about a center.
struct BodyShape {
    var x: Double, y: Double
    var r: Double?
    var hw: Double, hh: Double

    /// The normal from `a` to `b` and how deep they overlap; nil where they do not. With a `tolerance`, two bodies
    /// that far apart or nearer count: a body the bake has just pushed out of another stands exactly touching it.
    static func contact(_ a: BodyShape, _ b: BodyShape, tolerance: Double = 0) -> (nx: Double, ny: Double, d: Double)? {
        switch (a.r, b.r) {
        case (let ra?, let rb?):
            let dx = b.x - a.x, dy = b.y - a.y
            let dist = (dx * dx + dy * dy).squareRoot()
            let d = ra + rb - dist
            guard d > -tolerance else { return nil }
            return dist > 0 ? (dx / dist, dy / dist, d) : (1, 0, d)
        case (let ra?, nil):
            return circleBox(a.x, a.y, ra, b, tolerance: tolerance)
        case (nil, let rb?):
            guard let c = circleBox(b.x, b.y, rb, a, tolerance: tolerance) else { return nil }
            return (-c.nx, -c.ny, c.d)
        case (nil, nil):
            let dx = b.x - a.x, dy = b.y - a.y
            let ox = a.hw + b.hw - abs(dx), oy = a.hh + b.hh - abs(dy)
            guard ox > -tolerance, oy > -tolerance else { return nil }
            return ox < oy ? (dx < 0 ? -1 : 1, 0, ox) : (0, dy < 0 ? -1 : 1, oy)
        }
    }

    /// A circle at `cx`, `cy` against box `b`: the normal from the circle to the box and the depth.
    static func circleBox(_ cx: Double, _ cy: Double, _ r: Double, _ b: BodyShape, tolerance: Double = 0) -> (nx: Double, ny: Double, d: Double)? {
        let qx = min(max(cx, b.x - b.hw), b.x + b.hw), qy = min(max(cy, b.y - b.hh), b.y + b.hh)
        let vx = qx - cx, vy = qy - cy
        let dist = (vx * vx + vy * vy).squareRoot()
        if dist > 0 {
            guard dist < r + tolerance else { return nil }
            return (vx / dist, vy / dist, r - dist)
        }
        // The center is inside the box: out through the nearest face.
        let left = cx - (b.x - b.hw), right = (b.x + b.hw) - cx, top = cy - (b.y - b.hh), bottom = (b.y + b.hh) - cy
        let m = min(left, right, top, bottom)
        if m == top { return (0, 1, r + top) }
        if m == bottom { return (0, -1, r + bottom) }
        if m == left { return (1, 0, r + left) }
        return (-1, 0, r + right)
    }
}

extension Scene {
    /// `a`'s pose in the frame at `t` by its acts alone, through groups by their acts alone too: what a body's size
    /// and its offset from its place are worked out from during the bake, which reads no simulated place.
    func actsChainPose(_ a: Actor, _ t: Double) -> Pose? {
        guard let (l, _) = try? posed(a, t, strict: false, simulate: false) else { return nil }
        guard let i = a.parent else { return l }
        guard let g = actsChainPose(groups[i], t) else { return nil }
        return Scene.mapped(l, through: g, group: a.shape == nil)
    }

    /// The bounds in the frame of shape actor `a` posed as `p`: its outline placed, or its box where it has none.
    func placedBounds(_ a: Actor, _ p: Pose) -> CGRect? {
        // A path built by `op` posed with no outline, a union read only as a clip, is its box.
        guard let outlined = framedShape(a, p) as? Outlined, p.path != nil || (outlined as? PathShape)?.op == nil else {
            let w = abs(p.w * p.sx), h = abs(p.h * p.sy)
            return CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h)
        }
        var path = p.path ?? outlined.outline(w: p.w, h: p.h)
        if let shape = outlined as? PathShape, let o = p.outline { path = shape.outline(o, w: p.w, h: p.h) }
        var place = p.isPlain ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180) : p.frameMatrix(group: false)
        guard let placed = path.copy(using: &place) else { return nil }
        let box = placed.boundingBoxOfPath
        return box.isNull ? nil : box
    }

    /// `x`'s body with each thing posed by `pose`, and the place its pose gives it: a `body` written on it, centered
    /// on its place; a `disc` a circle of half its larger side now and a `rect` an unturned box of its size now, each
    /// centered on its outline's box; any other shape, and a group (all its shapes), a circle of half the larger side
    /// of its bounds, centered on them. Nil while it is not in the frame, and for a group with no shape in it.
    func body(_ x: Target, pose: (Actor) -> Pose?) -> (shape: BodyShape, place: (x: Double, y: Double))? {
        let a = actor(x)
        guard let p = pose(a) else { return nil }
        let place = (x: p.x, y: p.y)
        switch a.physics?.body {
        case .radius(let r)?: return (BodyShape(x: p.x, y: p.y, r: r, hw: r, hh: r), place)
        case .box(let w, let h)?: return (BodyShape(x: p.x, y: p.y, r: nil, hw: w / 2, hh: h / 2), place)
        case nil: break
        }
        var bounds: CGRect
        if a.shape != nil {
            guard let box = placedBounds(a, p) else { return nil }
            if let block = a.shape as? Block {
                let w = abs(p.w * p.sx), h = abs(p.h * p.sy)
                let c = (x: Double(box.midX), y: Double(box.midY))
                if block.disc { return (BodyShape(x: c.x, y: c.y, r: max(w, h) / 2, hw: max(w, h) / 2, hh: max(w, h) / 2), place) }
                return (BodyShape(x: c.x, y: c.y, r: nil, hw: w / 2, hh: h / 2), place)
            }
            bounds = box
        } else {
            guard case .group(let i) = x else { return nil }
            bounds = .null
            for (n, s) in actors.enumerated() where s.shape != nil && isUnder(n, group: i) {
                guard let q = pose(s), let box = placedBounds(s, q) else { continue }
                bounds = bounds.union(box)
            }
            guard !bounds.isNull else { return nil }
        }
        let r = max(Double(bounds.width), Double(bounds.height)) / 2
        return (BodyShape(x: Double(bounds.midX), y: Double(bounds.midY), r: r, hw: r, hh: r), place)
    }

    /// Whether shape `n` is in group `i`, at any depth.
    func isUnder(_ n: Int, group i: Int) -> Bool {
        var up = actors[n].parent
        while let g = up {
            if g == i { return true }
            up = groups[g].parent
        }
        return false
    }

    /// Whether `x` may have a body at all: a shape, a group with a shape in it, or a thing with its own `body`.
    func hasBody(_ x: Target) -> Bool {
        if actor(x).physics?.body != nil { return true }
        guard case .group(let i) = x else { return true }
        return actors.indices.contains { actors[$0].shape != nil && isUnder($0, group: i) }
    }

    /// Part (3) of step `k`: the bodies present now, simulated things at the places the forces gave them and things
    /// that push at their acts' places, resolved in four passes over the pairs in index order and against the walls.
    /// Each pair's first overlap is kept in `s.hits`. A contact closing slower than `resting` holds weight rather than
    /// strikes, so it takes no bounce and leaves no speed across it (`Scene.contact`).
    func collide(_ k: Int, _ simulation: Simulation, _ p: SimulationState, _ s: inout SimulationState) {
        let rate = simulation.rate
        let t = Double(k) / rate, before = Double(k - 1) / rate
        struct Live {
            let target: Target
            let sim: Int?
            var shape: BodyShape
            let offset: (x: Double, y: Double)
            let w: Double, collide: Physics.Collide
            var vx: Double, vy: Double
        }
        var bodies: [Live] = []
        for (i, thing) in simulation.things.enumerated() {
            // A thing handed over at this step takes its acts' place and nothing else this step, and one let go is no
            // body from the step it is let go at.
            guard let c = thing.physics.collide, p.on[i], s.on[i], !s.off[i] else { continue }
            guard let (shape, place) = body(thing.target, pose: { self.actsChainPose($0, before) }) else { continue }
            var b = shape
            let offset = (x: shape.x - place.x, y: shape.y - place.y)
            b.x = s.x[i] + offset.x; b.y = s.y[i] + offset.y
            let area = b.r.map { .pi * $0 * $0 } ?? 4 * b.hw * b.hh
            bodies.append(Live(target: thing.target, sim: i, shape: b, offset: offset, w: Scene.contactWeight(thing.physics, area: area), collide: c, vx: s.vx[i], vy: s.vy[i]))
        }
        for x in simulation.pushers {
            let a = actor(x)
            guard let c = a.physics?.collide, let (shape, now) = body(x, pose: { self.framePose($0, t)?.0 }) else { continue }
            let was = framePose(a, before)?.0
            let v = was.map { ((now.x - $0.x) * rate, (now.y - $0.y) * rate) } ?? (0, 0)
            bodies.append(Live(target: x, sim: nil, shape: shape, offset: (0, 0), w: 0, collide: c, vx: v.0, vy: v.1))
        }
        bodies.sort { BodyPair.rank($0.target) < BodyPair.rank($1.target) }
        guard !bodies.isEmpty else { return }
        let shapes = bodies.map(\.shape)
        let pairs = Scene.gridPairs(shapes.map { (x: $0.x, y: $0.y) }, cell: 2 * (shapes.map { max($0.hw, $0.hh) }.max() ?? 1))
        let frame = (w: env.width, h: env.height)
        let resting = Scene.restingSpeed(simulation, scene: physics.gravity)
        // How much each body's speed was changed this step by contacts that struck rather than rested, by body.
        var struck = Array(repeating: 0.0, count: bodies.count)
        for pass in 0..<4 {
            for (i, j) in pairs {
                let wa = bodies[i].w, wb = bodies[j].w
                guard wa + wb > 0, let c = BodyShape.contact(bodies[i].shape, bodies[j].shape) else { continue }
                if pass == 0 {
                    let key = BodyPair(bodies[i].target, bodies[j].target)
                    if s.hits[key] == nil { s.hits[key] = k }
                }
                let share = c.d / (wa + wb)
                bodies[i].shape.x -= c.nx * share * wa; bodies[i].shape.y -= c.ny * share * wa
                bodies[j].shape.x += c.nx * share * wb; bodies[j].shape.y += c.ny * share * wb
                let rx = bodies[j].vx - bodies[i].vx, ry = bodies[j].vy - bodies[i].vy
                let vn = rx * c.nx + ry * c.ny
                guard vn < 0 else { continue }
                let mu = (bodies[i].collide.friction * bodies[j].collide.friction).squareRoot()
                let change = Scene.contact(rx, ry, nx: c.nx, ny: c.ny, bounce: Scene.pairBounce(bodies[i].collide, bodies[j].collide), friction: mu, resting: resting)
                // The change in `j`'s speed relative to `i`, shared by their weights: a body of no weight is not moved.
                let weigh = 1 / (wa + wb)
                if -vn >= resting {
                    let size = (change.x * change.x + change.y * change.y).squareRoot() * weigh
                    struck[i] += size * wa; struck[j] += size * wb
                }
                bodies[i].vx -= change.x * weigh * wa; bodies[i].vy -= change.y * weigh * wa
                bodies[j].vx += change.x * weigh * wb; bodies[j].vy += change.y * weigh * wb
            }
            for n in bodies.indices where bodies[n].sim != nil && !physics.walls.isEmpty {
                var b = bodies[n]
                struck[n] += wall(&b.shape, &b.vx, &b.vy, bounce: b.collide.bounce, friction: b.collide.friction, resting: resting, frame: frame)
                bodies[n] = b
            }
        }
        for (n, b) in bodies.enumerated() {
            guard let i = b.sim else { continue }
            s.x[i] = b.shape.x - b.offset.x; s.y[i] = b.shape.y - b.offset.y
            s.vx[i] = b.vx; s.vy[i] = b.vy
            if struck[n] > 0 { s.impacts[i].append(Impact(step: k, speed: struck[n])) }
        }
    }

    /// The speed a contact closing at relative velocity (`rx`, `ry`) along the normal (`nx`, `ny`) adds to it, as
    /// the one rule pairs and walls share. Across the contact the closing speed is turned back by `bounce`, or
    /// stopped dead where it closes slower than `resting`, a contact that only holds weight. Along it the speed lost
    /// is at most `friction` times the speed changed across it, Coulomb's law as a change of speed: at rest that is
    /// `friction × gravity` a second at any `rate`, and on a bounce a share of the impact. A contact that is opening
    /// adds nothing.
    static func contact(_ rx: Double, _ ry: Double, nx: Double, ny: Double, bounce: Double, friction: Double, resting: Double) -> (x: Double, y: Double) {
        let vn = rx * nx + ry * ny
        guard vn < 0 else { return (0, 0) }
        let e = -vn < resting ? 0 : bounce
        let across = -(1 + e) * vn
        var x = across * nx, y = across * ny
        let tx = rx - vn * nx, ty = ry - vn * ny
        let tl = (tx * tx + ty * ty).squareRoot()
        if tl > 0 {
            let along = min(friction * across, tl)
            x -= along * tx / tl; y -= along * ty / tl
        }
        return (x, y)
    }

    /// The closing speed below which a contact holds weight rather than strikes: what the strongest gravity on any
    /// simulated thing, played at its clock's pace, adds in two steps. Below it a body resting on another would
    /// otherwise bounce the speed gravity gave it that step and never come to rest.
    static func restingSpeed(_ simulation: Simulation, scene gravity: (x: Double, y: Double)) -> Double {
        var most = 0.0
        for thing in simulation.things {
            let g = thing.physics.gravity ?? gravity
            most = max(most, (g.x * g.x + g.y * g.y).squareRoot() * thing.pace * thing.pace)
        }
        return 2 * most / simulation.rate + 1e-9
    }

    /// A body against the frame's edges `[physics] walls` names: pushed back inside, and if it was moving out, its
    /// speed across the edge and along it changed by the rule pairs take (`Scene.contact`). Gives how much its speed
    /// was changed by edges it struck rather than rested on.
    private func wall(_ b: inout BodyShape, _ vx: inout Double, _ vy: inout Double, bounce: Double, friction: Double, resting: Double, frame: (w: Double, h: Double)) -> Double {
        let walls = physics.walls
        var struck = 0.0
        // Each wall as a body of no weight standing still, its normal from the wall into the frame.
        func push(_ nx: Double, _ ny: Double) {
            let vn = vx * nx + vy * ny
            let c = Scene.contact(vx, vy, nx: nx, ny: ny, bounce: bounce, friction: friction, resting: resting)
            if vn < 0, -vn >= resting { struck += (c.x * c.x + c.y * c.y).squareRoot() }
            vx += c.x; vy += c.y
        }
        if walls.contains(.left), b.x - b.hw < 0 { b.x = b.hw; push(1, 0) }
        if walls.contains(.right), b.x + b.hw > frame.w { b.x = frame.w - b.hw; push(-1, 0) }
        if walls.contains(.top), b.y - b.hh < 0 { b.y = b.hh; push(0, 1) }
        if walls.contains(.bottom), b.y + b.hh > frame.h { b.y = frame.h - b.hh; push(0, -1) }
        return struck
    }

    /// The pairs `i < j` of `points` worth testing, in index order: every pair below 32 points, else those sharing
    /// a cell of a uniform grid `cell` wide, or neighboring cells. Collide's grid is twice the largest half-extent
    /// wide, a flock's its `radius`.
    static func gridPairs(_ points: [(x: Double, y: Double)], cell: Double) -> [(Int, Int)] {
        let n = points.count
        if n < 32 {
            var out: [(Int, Int)] = []
            for i in 0..<n { for j in (i + 1)..<n { out.append((i, j)) } }
            return out
        }
        let cell = max(cell, 1)
        var grid: [Int: [Int: [Int]]] = [:]
        func key(_ v: Double) -> Int { Simulation.whole((v / cell).rounded(.down)) }
        for (i, b) in points.enumerated() { grid[key(b.x), default: [:]][key(b.y), default: []].append(i) }
        var seen = Set<Int>()
        var out: [(Int, Int)] = []
        for (i, b) in points.enumerated() {
            let cx = key(b.x), cy = key(b.y)
            for gx in (cx - 1)...(cx + 1) {
                for gy in (cy - 1)...(cy + 1) {
                    for j in grid[gx]?[gy] ?? [] where j > i && seen.insert(i * n + j).inserted { out.append((i, j)) }
                }
            }
        }
        return out.sorted { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
    }

    /// The two things a `hit` or `overlaps` reads, by name and copy.
    func pairTargets(_ r: Bingo.Read, for kept: Bingo.Kept) throws -> (Target, Target) {
        func one(_ name: String, _ copy: Int?) throws -> Target {
            let (base, found) = lookup(name, copy: copy, for: kept)
            guard let x = found else {
                if let k = copy {
                    let n = copies(of: base)
                    if n > 0 { throw Bingo.Failure(offset: r.offset, expected: "`\(name)` has \(n) copies, 0 to \(n - 1), not \(k)") }
                }
                throw Bingo.Failure(offset: r.offset, expected: unknown(name, for: kept))
            }
            return x
        }
        return (try one(r.name, r.copy), try one(r.second!, r.secondCopy))
    }

    /// When the bake first found the two touching, `known` the last step it may have found it by; the scene's end
    /// plus one second where it never did.
    func hitTime(_ x: Target, _ y: Target, in hits: [BodyPair: Int], known: Int = .max) -> Double {
        if let k = hits[BodyPair(x, y)], k <= known { return Double(k) / Double(physics.rate) }
        return until + 1
    }

    /// `hit` and `overlaps` as a `frame` formula reads them at `t`: the bake's record, and both bodies as they stand,
    /// a simulated thing let go by then being no body.
    func readPair(_ r: Bingo.Read, for kept: Bingo.Kept, at t: Double) throws -> Bingo.Value {
        let (x, y) = try pairTargets(r, for: kept)
        if r.what == "hit" { return .number(hitTime(x, y, in: store?.last.hits ?? [:])) }
        for z in [x, y] { if let j = actor(z).simulation, letGo(j, at: t) { return .number(0) } }
        guard let a = body(x, pose: { self.framePose($0, t)?.0 }), let b = body(y, pose: { self.framePose($0, t)?.0 }) else { return .number(0) }
        return .number(BodyShape.contact(a.shape, b.shape, tolerance: 1e-6) == nil ? 0 : 1)
    }

    /// Refuses, when the scene is read, a `hit` of two things that are not both colliding or of which neither is
    /// simulated, and an `overlaps` naming a thing that has no body. A pair's two reads come next to each other.
    func checkPairs(_ calls: [Bingo.Call], for kept: Bingo.Kept) throws {
        var n = 0
        while n + 1 < calls.count {
            let r = calls[n]
            guard Bingo.pairReaders.contains(r.what), calls[n + 1].what == r.what, calls[n + 1].offset == r.offset else { n += 1; continue }
            let first = try reached(r, for: kept), second = try reached(calls[n + 1], for: kept)
            let call = "`\(r.what)('\(r.name)', '\(calls[n + 1].name)')`"
            for x in first + second {
                if r.what == "hit", actor(x).physics?.collide == nil {
                    throw LivenError("`\(kept.path)`: \(call): `\(label(x))` does not collide, so it never touches anything: `hit` reads when two colliding things first touched")
                }
                if r.what == "overlaps", !hasBody(x) {
                    throw LivenError("`\(kept.path)`: \(call): `\(label(x))` is a group with no shape in it and no `body`, so it has no body to overlap")
                }
            }
            if r.what == "hit" {
                for x in first {
                    for y in second where actor(x).simulation == nil && actor(y).simulation == nil {
                        throw LivenError("`\(kept.path)`: \(call): neither is simulated, so the bake never brings them together: `overlaps` reads whether they overlap now")
                    }
                }
            }
            n += 2
        }
    }
}
