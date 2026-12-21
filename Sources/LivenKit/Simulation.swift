import Foundation

/// How far a scene's simulation is worked out when the scene is read: all of it, as far as a moment, or none yet,
/// for a caller that bakes it later (`Drawing.bake(through:progress:)`), off the main thread.
public enum BakeExtent: Equatable {
    case whole
    case through(Double)
    case later
}

/// A bake stopped by its progress callback.
public struct BakeCanceled: Error {}

/// The things a scene simulates, in the bake's one fixed order: shapes in file order, copies consecutive, then
/// groups in name order. A thing moved by its acts that collides (`pushed = false`) is not among them: it is one of
/// the `pushers`, bodies the simulation reads and never moves.
struct Simulation {
    struct Thing {
        let target: Scene.Target
        let physics: Physics
        /// The first step it may be handed over at: its `from` on the grid.
        let from: Int
        /// The step it is let go at, handed back to its acts: its `until` on the grid, always after `from`; nil for a
        /// thing simulated to the scene's end.
        var until: Int? = nil
        /// How many local seconds pass in a scene second, the product of the keyed clocks' speeds above it: 1 for a
        /// thing under no clock. Its forces are scaled by it so its motion is the local motion played that fast.
        var pace: Double = 1
    }
    let things: [Thing]
    let rate: Double
    /// The things that push and are not pushed, in the same order.
    var pushers: [Scene.Target] = []
    /// The flocks: each the things of one run of copies that flock together, by index, in the things' order.
    var flocks: [[Int]] = []
    /// For each thing, the index of its flock in `flocks`; nil for a thing that does not flock.
    var flockOf: [Int?] = []

    /// The step at or after time `t` on a grid of `rate` steps a second: a time within a hair of a step is that step.
    static func step(atOrAfter t: Double, rate: Double) -> Int {
        whole((t * rate - 1e-9).rounded(.up))
    }

    /// `v`, already rounded, as an `Int` that cannot trap: held within ±2⁵², an infinity at that bound, NaN as 0. Every
    /// conversion the bake makes goes through it, so a value a diverging simulation or an outlandish moment gives
    /// stops nothing; the bake refuses such a simulation itself, by name (`checkBounded`).
    static func whole(_ v: Double) -> Int {
        let bound = 4_503_599_627_370_496.0
        if v.isNaN { return 0 }
        return Int(min(max(v, -bound), bound))
    }

    /// How far outside the frame a simulated thing may go before the bake refuses it as having left the numbers.
    static let reach = 1_000_000.0

    /// Why `p`, a simulated thing's physics, most likely sent it out of the numbers, in words for a refusal.
    static func likelyCause(_ p: Physics) -> String {
        if !p.step.isEmpty { return "its `step` formulas" }
        if p.flock != nil { return "its flock" }
        if !p.springs.isEmpty { return p.springs.count == 1 ? "its spring" : "its springs" }
        if p.collide != nil { return "a collision" }
        if p.drag > 0 { return "its drag" }
        return "gravity"
    }

    /// The simulated things of a scene's shapes and groups, each told its index; nil where there are none.
    static func make(actors: inout [Scene.Actor], groups: inout [Scene.Actor], settings: PhysicsSettings) -> Simulation? {
        let rate = Double(settings.rate)
        var things: [Thing] = []
        func add(_ a: inout Scene.Actor, _ target: Scene.Target) {
            guard let p = a.physics, p.simulated else { return }
            a.simulation = things.count
            let from = max(0, step(atOrAfter: p.from, rate: rate))
            var thing = Thing(target: target, physics: p, from: from, pace: a.pace)
            if let u = p.until { thing.until = max(from + 1, step(atOrAfter: u, rate: rate)) }
            things.append(thing)
        }
        for n in actors.indices { add(&actors[n], .shape(n)) }
        for i in groups.indices { add(&groups[i], .group(i)) }
        guard !things.isEmpty else { return nil }
        var simulation = Simulation(things: things, rate: rate)
        // Flock mates are one run of copies of one entry under one parent. A shape's copies are consecutive, so
        // the run is keyed by the index of its first; a group's are not (groups stand in name order), so its run is
        // keyed by its name with its own copy's suffix taken off.
        struct Run: Hashable { let group: Bool, parent: Int?, first: Int, name: String }
        var runs: [Run: Int] = [:]
        simulation.flockOf = Array(repeating: nil, count: things.count)
        for (i, thing) in things.enumerated() where thing.physics.flock != nil {
            let run: Run
            switch thing.target {
            case .shape(let n):
                let a = actors[n]
                run = Run(group: false, parent: a.parent, first: n - (a.copy?.index ?? 0), name: "")
            case .group(let n):
                let a = groups[n]
                let suffix = "-\((a.copy?.index ?? 0) + 1)"
                let name = a.name.hasSuffix(suffix) ? String(a.name.dropLast(suffix.count)) : a.name
                run = Run(group: true, parent: a.parent, first: 0, name: name)
            }
            if let f = runs[run] {
                simulation.flocks[f].append(i)
                simulation.flockOf[i] = f
            } else {
                runs[run] = simulation.flocks.count
                simulation.flockOf[i] = simulation.flocks.count
                simulation.flocks.append([i])
            }
        }
        simulation.pushers = actors.indices.filter { actors[$0].physics?.pushed == false }.map { .shape($0) }
            + groups.indices.filter { groups[$0].physics?.pushed == false }.map { .group($0) }
        return simulation
    }

    /// The first step of the bake, and the last it needs to reach `t`: never past the latest `until` when every thing
    /// has one, since nothing is stepped after it.
    var first: Int { things.map(\.from).min()! }
    func last(through t: Double) -> Int {
        let k = max(first, Simulation.step(atOrAfter: t, rate: rate))
        guard let settled else { return k }
        return min(k, settled)
    }

    /// The step the last thing is let go at, when every thing has an `until`; nil while any is simulated to the end.
    var settled: Int? {
        var latest = Int.min
        for thing in things {
            guard let u = thing.until else { return nil }
            latest = max(latest, u)
        }
        return latest
    }
}

extension Scene {
    /// The simulation as far as it is worked out; nil before any of it is. A copy of the whole store: a reader in a
    /// frame reads `stored`, through its box.
    var store: SimulationStore? { stored?.store }

    /// The box the simulation as far as it is worked out is published in; nil before any of it is. One reference
    /// taken under `storeLock`, the store read through it where it stands.
    var stored: StoreBox? {
        storeLock.lock()
        defer { storeLock.unlock() }
        return published
    }

    /// Where simulated thing `i` is in the frame at `t`; nil while its acts hold it, before its handover or from its
    /// `until` on, or the bake has not reached it.
    func simulatedPlace(_ i: Int, at t: Double) -> (x: Double, y: Double)? {
        guard let box = stored, !letGo(i, at: t) else { return nil }
        return box.store.place(i, at: t, segment: { self.state(at: $0, in: box.store) })
    }

    /// How deep simulated thing `i` stands at `t`, in the frame's px away from the viewer; nil while its acts hold
    /// it, as for its place, and 0 for a thing simulated in the flat.
    func simulatedDepth(_ i: Int, at t: Double) -> Double? {
        guard let box = stored, !letGo(i, at: t) else { return nil }
        return box.store.depth(i, at: t, segment: { self.state(at: $0, in: box.store) })
    }

    /// How fast simulated thing `i` moves at `t`; nil before its handover or before the bake has reached it, and
    /// (0, 0) from its `until` on, since a thing let go is handed back at rest.
    func simulatedVelocity(_ i: Int, at t: Double) -> (x: Double, y: Double)? {
        guard let box = stored else { return nil }
        if letGo(i, at: t) { return box.store.start[i] == nil ? nil : (0, 0) }
        return box.store.velocity(i, at: t, segment: { self.state(at: $0, in: box.store) })
    }

    /// How fast simulated thing `i` moves in depth at `t`, by the rule `simulatedVelocity` reads its speed by: 0 for
    /// a thing simulated in the flat.
    func simulatedDepthSpeed(_ i: Int, at t: Double) -> Double? {
        guard let box = stored else { return nil }
        if letGo(i, at: t) { return box.store.start[i] == nil ? nil : 0 }
        return box.store.depth(i, at: t, velocity: true, segment: { self.state(at: $0, in: box.store) })
    }

    /// When simulated thing `i` is let go, in the scene's time; nil for one simulated to the end.
    func letGoTime(of i: Int) -> Double? {
        guard let simulation, let u = simulation.things[i].until else { return nil }
        return Double(u) / simulation.rate
    }

    /// True from simulated thing `i`'s `until` on.
    func letGo(_ i: Int, at t: Double) -> Bool {
        guard let u = letGoTime(of: i) else { return false }
        return t >= u - 1e-9
    }

    /// Where `a`, let go by `now`, lay when it was, in the space it is written in as that space stood then, and its
    /// `until` on its own clock; nil for a thing not simulated, not yet let go, never handed over, or let go where
    /// the bake has not reached. `depth` is where a thing simulated in depth lay in depth, in the space it is written
    /// in; nil for a thing simulated in the flat, which keeps its own.
    func handedBack(_ a: Actor, at now: Double) -> (x: Double, y: Double, depth: Double?, local: Double)? {
        guard let i = a.simulation, let u = letGoTime(of: i), now >= u - 1e-9 else { return nil }
        storeLock.lock()
        let q = laid[i]
        storeLock.unlock()
        guard let q else { return nil }
        let l = intoSpace(ofParent: a.parent, x: q.x, y: q.y, tilt: 0, w: 0, h: 0, at: u)
        let deep = simulation?.things[i].physics.depth == true
        let depth = deep ? q.depth / (a.parent.map { frameScale(ofGroup: $0, at: u) } ?? 1) : nil
        return (l.x, l.y, depth, ownTime(a, u))
    }

    /// The whole state at step `k` of a checkpointed store: from the segment holding it, re-stepped from the
    /// checkpoint before it with the bake's own step, and kept among the four segments most recently read.
    func state(at k: Int, in s: SimulationStore) -> SimulationState {
        let (c, from) = s.segment(of: k)
        let length = s.length(of: c)
        storeLock.lock()
        if let n = segments.firstIndex(where: { $0.c == c && $0.states.count == length }) {
            let hit = segments.remove(at: n)
            segments.append(hit)
            storeLock.unlock()
            return hit.states[k - from]
        }
        storeLock.unlock()
        var states = [s.checkpoints[c]]
        let simulation = simulation!
        while states.count < length {
            // The bake already took every one of these steps without a failure, so re-taking one cannot fail. A step
            // formula's `ago` reads this segment's own states and earlier segments' through this, never this one's.
            let history: (Int) -> SimulationState = { j in
                if j >= from { return states[j - from] }
                if j < simulation.first { return SimulationState(things: simulation.things.count) }
                return self.state(at: j, in: s)
            }
            states.append(try! step(from + states.count, simulation, states[states.count - 1], history: history))
        }
        storeLock.lock()
        // Keyed by length too: a segment re-stepped from a store a later bake has since extended is shorter.
        segments.removeAll { $0.c == c }
        segments.append((c, states))
        if segments.count > 4 { segments.removeFirst() }
        storeLock.unlock()
        return states[k - from]
    }

    /// When simulated thing `i` is handed over: the step the bake handed it over at, or while the bake has not, the
    /// first step it may be, at its `from`.
    func handoverTime(of i: Int) -> Double {
        let simulation = simulation!
        let k = stored?.store.start[i] ?? simulation.things[i].from
        return Double(k) / simulation.rate
    }

    /// True while there is a simulation not yet worked out to the scene's end.
    public var needsBake: Bool {
        guard let simulation else { return false }
        return (stored?.store.frontier ?? Int.min) < simulation.last(through: until)
    }

    /// Simulated things times steps to the scene's end: how big the whole bake is. 0 with none.
    public var bakeSize: Int {
        guard let simulation else { return 0 }
        return simulation.things.count * (simulation.last(through: until) - simulation.first + 1)
    }

    /// Works the simulation out to `through` (the scene's end where nil, and never past it), from where it has
    /// reached, then works out every `frame` formula over the frames it now covers. `progress` is told the share
    /// done every 64 steps and stops the bake by answering false, which throws `BakeCanceled` and publishes
    /// nothing new. One bake runs at a time on a scene; a call that finds the simulation already that far returns.
    /// A scene whose `frame` formulas read `hit` or a later moment (`readsLater`) is baked to its end whatever
    /// `through` says, so a frame's value never hangs on how far the bake went.
    public func bake(through: Double? = nil, progress: ((Double) -> Bool)? = nil) throws {
        guard let simulation else { return }
        bakeLock.lock()
        defer { bakeLock.unlock() }
        let end = readsLater ? until : min(through ?? until, until)
        let last = simulation.last(through: end)
        var s = store ?? SimulationStore(rate: simulation.rate, first: simulation.first, things: simulation.things.count,
                                         steps: simulation.last(through: until) - simulation.first + 1,
                                         deep: simulation.things.map(\.physics.depth))
        if s.frontier < last {
            let from = s.frontier + 1
            var state = s.last
            // A checkpointed bake whose step formulas read another moment keeps the states since its last checkpoint,
            // so reading one re-steps nothing.
            let keepRecent = s.every != nil && simulation.things.contains { $0.physics.step.values.contains { $0.readsMoment } }
            var recent: [SimulationState] = [], recentFrom = 0
            for k in from...last {
                let p = state
                var rebuilt: [Int: SimulationState] = [:]
                let history: (Int) -> SimulationState = { j in
                    if j == k - 1 { return p }
                    if j < simulation.first { return SimulationState(things: simulation.things.count) }
                    if !recent.isEmpty, j >= recentFrom { return recent[j - recentFrom] }
                    if let h = rebuilt[j] { return h }
                    let h = s.state(at: j, segment: { self.state(at: $0, in: s) })
                    rebuilt[j] = h
                    return h
                }
                state = try step(k, simulation, p, history: history)
                try checkBounded(k, simulation, state)
                for i in state.off.indices where state.off[i] && !p.off[i] {
                    storeLock.lock()
                    laid[i] = (state.x[i], state.y[i], state.depth[i])
                    storeLock.unlock()
                }
                s.append(k, state)
                if keepRecent, let every = s.every {
                    if (k - s.first) % every == 0 { recent = [state]; recentFrom = k } else if !recent.isEmpty { recent.append(state) }
                }
                if let progress, (k - from) % 64 == 63, !progress(last == from ? 1 : Double(k - from) / Double(last - from)) {
                    throw BakeCanceled()
                }
            }
            storeLock.lock()
            published = StoreBox(s)
            segments.removeAll()
            storeLock.unlock()
        }
        try sweepFrames(through: end)
        try sweepCameras(through: end)
    }

    /// Refuses a step that sent a simulated thing out of the numbers: a place or a velocity that is not finite, or a
    /// place farther than `Simulation.reach` outside the frame. The refusal names the thing, the moment and the force
    /// most likely at fault.
    func checkBounded(_ k: Int, _ simulation: Simulation, _ s: SimulationState) throws {
        let reach = Simulation.reach
        for (i, thing) in simulation.things.enumerated() where s.on[i] && !s.off[i] {
            let x = s.x[i], y = s.y[i]
            let finite = x.isFinite && y.isFinite && s.vx[i].isFinite && s.vy[i].isFinite
            guard !finite || x < -reach || x > env.width + reach || y < -reach || y > env.height + reach else { continue }
            let what = finite ? "it is at [\(String(format: "%.0f", x)), \(String(format: "%.0f", y))], more than a million pixels outside the frame"
                              : "its place or velocity is no longer a number"
            let t = Double(k) / simulation.rate
            throw LivenError("`\(label(thing.target)).physics`: the simulation left the numbers at t = \(String(format: "%.2f", t)) s (step \(k)): \(what), most likely from \(Simulation.likelyCause(thing.physics))")
        }
    }

    /// Refuses, when the scene is read, a simulated thing whose springs and drag cannot be stepped stably at the
    /// scene's `rate`. The step is semi-implicit Euler, which holds a spring of stiffness `k` and damping `c` under drag
    /// `d` only while `k / m · dt² + 2 · (d + c / m) · dt < 4`, springs summed and each scaled by the pace of the
    /// clocks above the thing; past it the thing rings ever wider or settles somewhere false. The refusal names the
    /// thing and the least `rate` that would hold it.
    func checkStability() throws {
        guard let simulation else { return }
        let dt = 1 / simulation.rate
        for thing in simulation.things {
            let p = thing.physics, pace = abs(thing.pace)
            let k = p.springs.reduce(0) { $0 + $1.stiffness } * pace * pace / p.mass
            let g = p.drag * pace + p.springs.reduce(0) { $0 + $1.damping } * pace / p.mass
            let measure = k * dt * dt + 2 * g * dt
            guard measure >= 4 else { continue }
            let forces = p.springs.isEmpty ? "its drag is" : p.drag > 0 ? "its springs and drag are" : p.springs.count == 1 ? "its spring is" : "its springs are"
            // The longest step that holds it, `k dt² + 2 g dt = 4` solved for `dt`.
            let longest = k > 0 ? (-g + (g * g + 4 * k).squareRoot()) / k : 2 / g
            let least = Simulation.whole((1 / longest).rounded(.down)) + 1
            let paced = pace != 1 ? ", played at \(String(format: "%g", pace))× under its clock" : ""
            let fix = least <= 1000 ? "`[physics] rate = \(least)` holds it" : "no `rate` up to 1,000 holds it: lower its stiffness or drag, or raise its mass"
            throw LivenError("`\(label(thing.target)).physics`: \(forces) too strong to be worked out stably at \(Int(simulation.rate)) steps a second\(paced) (stiffness ÷ mass × dt² + 2 × (drag + damping ÷ mass) × dt is \(String(format: "%.3g", measure)), and must stay under 4); \(fix)")
        }
    }

    /// One step of the simulation, from the state at step `k − 1`: things whose handover is now take their place and
    /// velocity from their acts and skip the rest; a thing whose `until` is now is let go, at rest where it lay, and
    /// from then on is in no part of a step; every other simulated thing moves under its forces, its velocity
    /// first; the colliding bodies are resolved; and then each thing's `step` formulas replace the values they name,
    /// each worked out from the state at `k − 1`. Pure over the state and `k`, so a checkpoint re-stepped gives the
    /// bake's bits.
    /// `history` is the whole state at any step before `k`, which a step formula's `ago` and `at_time` read.
    private func step(_ k: Int, _ simulation: Simulation, _ p: SimulationState, history: @escaping (Int) -> SimulationState) throws -> SimulationState {
        let rate = simulation.rate
        let t = Double(k) / rate, before = Double(k - 1) / rate
        let dt = 1 / rate
        var s = p
        let flocking = flock(simulation, p)
        for (i, thing) in simulation.things.enumerated() {
            if !p.on[i] {
                guard k >= thing.from, k < thing.until ?? Int.max, let here = actsPlace(actor(thing.target), t) else { continue }
                var v = (x: 0.0, y: 0.0)
                if let was = actsPlace(actor(thing.target), before) { v = ((here.x - was.x) * rate, (here.y - was.y) * rate) }
                s.on[i] = true
                s.x[i] = here.x; s.y[i] = here.y
                s.vx[i] = v.x; s.vy[i] = v.y
                if thing.physics.depth, let d = actsDepth(actor(thing.target), t) {
                    // In depth as across: where its acts stand it, at the speed they move it then.
                    s.depth[i] = d
                    if let was = actsDepth(actor(thing.target), before) { s.vdepth[i] = (d - was) * rate }
                }
                s.values[i] = thing.physics.state
                continue
            }
            if p.off[i] { continue }
            if let u = thing.until, k >= u {
                // Let go: where the step before left it, and still.
                s.off[i] = true
                s.vx[i] = 0; s.vy[i] = 0; s.vdepth[i] = 0
                continue
            }
            let g = thing.physics.gravity ?? physics.gravity
            var gx = g.x, gy = g.y
            if thing.pace != 1 {
                // An acceleration is length over time squared: played `pace` times as fast, it is `pace²` as strong.
                gx *= thing.pace * thing.pace; gy *= thing.pace * thing.pace
            }
            let f = forces(i, thing, k, p)
            var vx = p.vx[i] + (gx + f.x + flocking[i].x) * dt, vy = p.vy[i] + (gy + f.y + flocking[i].y) * dt
            if var cap = thing.physics.flock?.speed {
                if thing.pace != 1 { cap *= abs(thing.pace) }
                let speed = (vx * vx + vy * vy).squareRoot()
                if speed > cap { vx *= cap / speed; vy *= cap / speed }
            }
            s.x[i] = p.x[i] + vx * dt; s.y[i] = p.y[i] + vy * dt
            s.vx[i] = vx; s.vy[i] = vy
            if thing.physics.depth {
                // Depth moves by its own speed, slowed by drag and pulled by its springs; gravity is down the picture
                // and pulls nothing in depth. A flat thing's depth is never touched.
                let vd = p.vdepth[i] + f.depth * dt
                s.depth[i] = p.depth[i] + vd * dt
                s.vdepth[i] = vd
            }
        }
        collide(k, simulation, p, &s)
        for (i, thing) in simulation.things.enumerated() where p.on[i] && !s.off[i] && !thing.physics.step.isEmpty {
            try applySteps(i, thing, k, p, &s, history: history)
        }
        return s
    }

    /// Each thing's acceleration from its flock, from the state at `k − 1`, (0, 0) for one that does not flock. A
    /// mate's neighbors are its mates in the frame then within its `radius`: it moves away from them, the nearer the
    /// harder, `separation · 800 · Σ unit(p − q) · (1 − d / radius)`; toward their mean velocity, `alignment · 2 ·
    /// (mean v − v)`; and toward their mean place, `cohesion · 1.5 · (mean q − p)`. Pairs are taken in index order,
    /// every pair below 32 mates and those of neighboring cells of a grid `radius` wide above.
    private func flock(_ simulation: Simulation, _ p: SimulationState) -> [(x: Double, y: Double)] {
        var out = Array(repeating: (x: 0.0, y: 0.0), count: simulation.things.count)
        for mates in simulation.flocks {
            let present = mates.filter { p.on[$0] && !p.off[$0] }
            guard present.count > 1, let f = simulation.things[present[0]].physics.flock else { continue }
            // Mates share one parent, so one pace: separation and cohesion pull as accelerations, alignment as a rate.
            let pace = simulation.things[present[0]].pace
            let (sepK, aliK, cohK) = pace != 1 ? (f.separation * pace * pace, f.alignment * pace, f.cohesion * pace * pace)
                                               : (f.separation, f.alignment, f.cohesion)
            let r = f.radius
            var sep = Array(repeating: (x: 0.0, y: 0.0), count: present.count)
            var vel = sep, at = sep
            var count = Array(repeating: 0, count: present.count)
            let points = present.map { (x: p.x[$0], y: p.y[$0]) }
            for (a, b) in Scene.gridPairs(points, cell: r) {
                let i = present[a], j = present[b]
                let dx = p.x[i] - p.x[j], dy = p.y[i] - p.y[j]
                let d = (dx * dx + dy * dy).squareRoot()
                guard d < r else { continue }
                if d > 0 {
                    let w = (1 - d / r) / d
                    sep[a].x += dx * w; sep[a].y += dy * w
                    sep[b].x -= dx * w; sep[b].y -= dy * w
                }
                vel[a].x += p.vx[j]; vel[a].y += p.vy[j]
                vel[b].x += p.vx[i]; vel[b].y += p.vy[i]
                at[a].x += p.x[j]; at[a].y += p.y[j]
                at[b].x += p.x[i]; at[b].y += p.y[i]
                count[a] += 1; count[b] += 1
            }
            for (a, i) in present.enumerated() where count[a] > 0 {
                let n = Double(count[a])
                let ali = (x: vel[a].x / n - p.vx[i], y: vel[a].y / n - p.vy[i])
                let coh = (x: at[a].x / n - p.x[i], y: at[a].y / n - p.y[i])
                out[i] = (sepK * 800 * sep[a].x + aliK * 2 * ali.x + cohK * 1.5 * coh.x,
                          sepK * 800 * sep[a].y + aliK * 2 * ali.y + cohK * 1.5 * coh.y)
            }
        }
        return out
    }

    /// The acceleration on thing `i` at step `k` beside gravity, from the state at `k − 1`: drag against its velocity,
    /// and each spring toward its target, `(stiffness · (|D| − length) · unit(D) + damping · (V − v)) / mass`. A thing
    /// in depth is pulled across depth too, `D` and `V` taking the target's depth and its speed in depth; `depth` is
    /// 0 for a flat thing, which no force moves in depth.
    private func forces(_ i: Int, _ thing: Simulation.Thing, _ k: Int, _ p: SimulationState) -> (x: Double, y: Double, depth: Double) {
        let ph = thing.physics
        let deep = ph.depth
        // Under a clock at `pace`, a rate (drag, damping) is `pace` times as strong and a stiffness `pace²`.
        let pace = thing.pace
        let drag = pace != 1 ? ph.drag * pace : ph.drag
        var ax = -drag * p.vx[i], ay = -drag * p.vy[i]
        var ad = deep ? -drag * p.vdepth[i] : 0
        let rate = Double(physics.rate), before = Double(k - 1) / rate
        for (n, spring) in ph.springs.enumerated() {
            var target: (x: Double, y: Double), v = (x: 0.0, y: 0.0)
            var targetDepth = 0.0, vDepth = 0.0
            if let to = spring.target {
                target = bakePlace(to, p, before)
                if let j = actor(to).simulation, p.on[j], !p.off[j] {
                    v = (p.vx[j], p.vy[j])
                } else {
                    let was = bakePlace(to, p, Double(k - 2) / rate)
                    v = ((target.x - was.x) * rate, (target.y - was.y) * rate)
                }
                if deep {
                    // A target in depth is where the bake has it, and any other as its acts stand it.
                    if let j = actor(to).simulation, p.on[j], !p.off[j], simulation?.things[j].physics.depth == true {
                        targetDepth = p.depth[j]; vDepth = p.vdepth[j]
                    } else {
                        targetDepth = actsDepth(actor(to), before) ?? 0
                        vDepth = (targetDepth - (actsDepth(actor(to), Double(k - 2) / rate) ?? targetDepth)) * rate
                    }
                }
            } else {
                let anchor = anchors[i][n]!
                target = (anchor.x, anchor.y)
                targetDepth = anchor.depth
            }
            let dx = target.x - p.x[i], dy = target.y - p.y[i], dd = deep ? targetDepth - p.depth[i] : 0
            let d = deep ? (dx * dx + dy * dy + dd * dd).squareRoot() : (dx * dx + dy * dy).squareRoot()
            let stiffness = pace != 1 ? spring.stiffness * pace * pace : spring.stiffness
            let damping = pace != 1 ? spring.damping * pace : spring.damping
            let pull = d > 0 ? stiffness * (d - spring.length) / d : 0
            ax += (pull * dx + damping * (v.x - p.vx[i])) / ph.mass
            ay += (pull * dy + damping * (v.y - p.vy[i])) / ph.mass
            if deep { ad += (pull * dd + damping * (vDepth - p.vdepth[i])) / ph.mass }
        }
        return (ax, ay, ad)
    }

    /// Where `x` is in the frame at `t`, a time of the step before, as the bake reads it: a simulated thing handed
    /// over by then and not let go from the state, anything else as its acts put it, at rest while it is not in the
    /// frame; a thing let go is where it lay until its `until`, then as its acts move it from there. `p` is the state
    /// at the step before `t`'s step or at it; a simulated thing's own place is read only from the state.
    private func bakePlace(_ x: Target, _ p: SimulationState, _ t: Double) -> (x: Double, y: Double) {
        let a = actor(x)
        if let j = a.simulation, p.on[j], !p.off[j] || !letGo(j, at: t) { return (p.x[j], p.y[j]) }
        let q = (a.simulation != nil ? actsFramePose(a, t) : framePose(a, t)?.0) ?? restFrame(a)
        return (q.x, q.y)
    }

    /// A thing's springs' point anchors in the frame: written in its own space, taken through its parent at rest.
    /// A written depth is in its own space too, scaled by the groups above it as a depth key is.
    func springAnchors(_ thing: Simulation.Thing) -> [(x: Double, y: Double, depth: Double)?] {
        thing.physics.springs.map { spring in
            guard case .point(let x, let y) = spring.to else { return nil }
            let depth = spring.depth ?? 0
            guard let up = actor(thing.target).parent else { return (x, y, depth) }
            let m = Scene.mapped(Pose(x: x, y: y, w: 1, h: 1, tilt: 0), through: restFrame(groups[up]), group: false)
            return (m.x, m.y, depth * frameScale(ofGroup: up, at: 0))
        }
    }

    /// Part (4) of step `k` for thing `i`: each `step` formula worked out at `t_k` with `pose` the value the forces
    /// gave its key (a `state` value's own, before), `dt`, `place`, `velocity` and the `state` names as they were at
    /// step `k − 1`, and readers at `t_{k−1}`. A failure, or a value of the wrong kind, is refused with its step.
    /// A formula's `ago` or `at_time` falls on the step `m` its moment is in: never after `k`, which the bake has not
    /// made; at `k`, this step's own frame; before it, the formula as the bake worked it out at step `m`, its names as
    /// step `m − 1` ended (its acts' place and speed and its starting `state` before its handover), `pose` its key's
    /// value as step `m` was taken, and readers at `t_{m−1}`.
    private func applySteps(_ i: Int, _ thing: Simulation.Thing, _ k: Int, _ p: SimulationState, _ s: inout SimulationState, history: @escaping (Int) -> SimulationState) throws {
        let rate = Double(physics.rate), t = Double(k) / Double(physics.rate), before = Double(k - 1) / rate
        var names = p.values[i]
        names["dt"] = .number(1 / rate)
        // A thing in depth reads its place and speed as three numbers, `[x, y, depth]`, as its state holds them.
        let deep = thing.physics.depth
        names["place"] = deep ? .point3(p.x[i], p.y[i], p.depth[i]) : .point(p.x[i], p.y[i])
        names["velocity"] = deep ? .point3(p.vx[i], p.vy[i], p.vdepth[i]) : .point(p.vx[i], p.vy[i])
        let a = actor(thing.target)
        func refused(_ kept: Bingo.Kept, _ why: String) -> LivenError {
            LivenError("`\(kept.path)` is `\(kept.text)`: \(why) at t = \(String(format: "%.2f", t)) s (step \(k))")
        }
        for key in thing.physics.step.keys.sorted() {
            let kept = thing.physics.step[key]!
            let pose: Bingo.Value
            switch key {
            case "place": pose = deep ? .point3(s.x[i], s.y[i], s.depth[i]) : .point(s.x[i], s.y[i])
            case "velocity": pose = deep ? .point3(s.vx[i], s.vy[i], s.vdepth[i]) : .point(s.vx[i], s.vy[i])
            default: pose = p.values[i][key]!
            }
            let value: Bingo.Value
            do {
                value = try kept.evaluate(t: t, pose: pose, read: { try self.stepRead($0, for: kept, reader: a, state: p, at: before) }, strict: true, names: names, moment: { u in
                    let m = Simulation.whole((u * rate + 1e-9).rounded(.down))
                    if m > k {
                        throw Bingo.Failure(offset: 0, expected: "a moment no later than this step: a step formula reads the simulation as it was, never ahead of it")
                    }
                    if m == k { return (pose: pose, read: { try self.stepRead($0, for: kept, reader: a, state: p, at: before) }, names: names, place: nil) }
                    return self.stepMoment(m, of: i, thing, key: key, kept: kept, history: history)
                })
            } catch let failure as Bingo.Failure {
                throw refused(kept, "\(failure)")
            }
            switch (key, value) {
            case ("place", .point(let x, let y)) where !deep: s.x[i] = x; s.y[i] = y
            case ("velocity", .point(let x, let y)) where !deep: s.vx[i] = x; s.vy[i] = y
            case ("place", .point3(let x, let y, let d)) where deep: s.x[i] = x; s.y[i] = y; s.depth[i] = d
            case ("velocity", .point3(let x, let y, let d)) where deep: s.vx[i] = x; s.vy[i] = y; s.vdepth[i] = d
            case ("place", _) where deep, ("velocity", _) where deep:
                throw refused(kept, "three numbers, `[x, y, depth]`, for `step.\(key)` of a thing simulated in depth, not \(value.kind) (\(value))")
            case ("place", _), ("velocity", _):
                throw refused(kept, "a point for `step.\(key)`, not \(value.kind) (\(value))")
            default:
                guard value.kind == pose.kind else {
                    throw refused(kept, "\(pose.kind) for `step.\(key)`, as its starting value is, not \(value.kind) (\(value))")
                }
                s.values[i][key] = value
            }
        }
    }

    /// The frame a step formula of thing `i` was worked out in at step `m`, before the step being taken: its names as
    /// step `m − 1` ended, `pose` its key's value as step `m` was taken (`place` and `velocity` as it ended, a `state`
    /// value as it began), and readers at `t_{m−1}` over that step's state. Before its handover, its acts' place and
    /// speed and its starting `state` stand in.
    private func stepMoment(_ m: Int, of i: Int, _ thing: Simulation.Thing, key: String, kept: Bingo.Kept,
                            history: @escaping (Int) -> SimulationState) -> (pose: Bingo.Value?, read: (Bingo.Read) throws -> Bingo.Value, names: [String: Bingo.Value], place: Bingo.Value?) {
        let rate = Double(physics.rate), before = Double(m - 1) / rate, at = Double(m) / rate
        let a = actor(thing.target)
        let was = history(m - 1), then = history(m)
        func acts(_ t: Double) -> (x: Double, y: Double) {
            actsPlace(a, t) ?? { let r = restFrame(a); return (r.x, r.y) }()
        }
        var names: [String: Bingo.Value]
        let deep = thing.physics.depth
        if was.on[i] {
            names = was.values[i]
            names["place"] = deep ? .point3(was.x[i], was.y[i], was.depth[i]) : .point(was.x[i], was.y[i])
            names["velocity"] = deep ? .point3(was.vx[i], was.vy[i], was.vdepth[i]) : .point(was.vx[i], was.vy[i])
        } else {
            names = thing.physics.state
            let place = acts(before), v = movingVelocity(a, at: before)
            names["place"] = deep ? .point3(place.x, place.y, depthNow(thing.target, at: before)) : .point(place.x, place.y)
            names["velocity"] = deep ? .point3(v.x, v.y, depthSpeed(thing.target, at: before)) : .point(v.x, v.y)
        }
        names["dt"] = .number(1 / rate)
        let pose: Bingo.Value?
        switch key {
        case "place":
            if then.on[i] {
                pose = deep ? .point3(then.x[i], then.y[i], then.depth[i]) : .point(then.x[i], then.y[i])
            } else {
                let q = acts(at)
                pose = deep ? .point3(q.x, q.y, depthNow(thing.target, at: at)) : .point(q.x, q.y)
            }
        case "velocity":
            if then.on[i] {
                pose = deep ? .point3(then.vx[i], then.vy[i], then.vdepth[i]) : .point(then.vx[i], then.vy[i])
            } else {
                let v = movingVelocity(a, at: at)
                pose = deep ? .point3(v.x, v.y, depthSpeed(thing.target, at: at)) : .point(v.x, v.y)
            }
        default:
            pose = was.on[i] ? was.values[i][key] : thing.physics.state[key]
        }
        return (pose: pose, read: { try self.stepRead($0, for: kept, reader: a, state: was, at: before) }, names: names, place: nil)
    }

    /// What a reader in a step formula of `a` gives at `t`, the step before: a simulated thing's place from that
    /// step's state, and everything else as its acts put it, all in the frame's space.
    func stepRead(_ r: Bingo.Read, for kept: borrowing Bingo.Kept, reader a: Actor, state p: SimulationState, at t: Double) throws -> Bingo.Value {
        if Scene.isFixed(r.what) { return try readFixed(r, for: kept, own: a.target) }
        if r.name.isEmpty, Bingo.ownReaders.contains(r.what) { throw Bingo.Failure(offset: r.offset, expected: Bingo.readsOwnThing(r.what)) }
        if Scene.flatSpeedReaders.contains(r.what) { throw Bingo.Failure(offset: r.offset, expected: Scene.readInFrame(r.what)) }
        if r.second != nil { return try stepReadPair(r, for: kept, state: p, at: t) }
        let (base, found) = lookup(r.name, copy: r.copy, for: kept)
        guard let x = found else {
            if let k = r.copy {
                let n = copies(of: base)
                if n > 0 { throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` has \(n) copies, 0 to \(n - 1), not \(k)") }
            }
            throw Bingo.Failure(offset: r.offset, expected: unknown(r.name, for: kept))
        }
        let target = actor(x)
        // An outline in the frame's space, as a step formula reads every place.
        if Bingo.outlineReaders.contains(r.what) { return try outlineValue(r, x, parent: nil, at: t) }
        // How a thing was struck, as the bake had found it by the step before.
        if Bingo.strikeReaders.contains(r.what) { return strikeValue(r.what, x, at: t, impacts: p.impacts, parent: nil) }
        switch r.what {
        case "land", "leave":
            // When a thing lands or leaves comes from its acts, in no space, and on the scene's clock, as a step
            // formula's `t` is: the first pass of every clock above it.
            guard target.underClock else { return try read(r, for: kept, reader: a, at: t) }
            let when = r.what == "land" ? firstPassScene(landing(target), for: target) : firstLeave(target)
            guard let when else {
                throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` \(readerTimeRefusal(of: target, inParent: nil))")
            }
            guard when.isFinite else { throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` never leaves") }
            return .number(when)
        case "size":
            if case .group = x { throw Bingo.Failure(offset: r.offset, expected: Scene.groupHasNoSize(r.name)) }
        case "vel":
            // In the frame's space at the step before: a simulated thing's from the state, any other's as it moves.
            if let j = target.simulation, p.on[j] { return .point(p.vx[j], p.vy[j]) }
            let v = movingVelocity(target, at: t)
            return .point(v.x, v.y)
        case "stretch":
            var v = movingVelocity(target, at: t)
            if let j = target.simulation, p.on[j] { v = (p.vx[j], p.vy[j]) }
            return .number(Stretch.share(give: materialNumbers(of: x)?.give ?? 0, speed: hypot(v.x, v.y)))
        case "world_vel":
            // In the world's axes, y up and z toward the viewer, from the state where the bake holds the thing.
            if let j = target.simulation, p.on[j] { return .point3(p.vx[j], -p.vy[j], -p.vdepth[j]) }
            let v = movingVelocity(target, at: t)
            return .point3(v.x, -v.y, -depthSpeed(x, at: t))
        default:
            break
        }
        if r.what == "at", let j = target.simulation, p.on[j] { return .point(p.x[j], p.y[j]) }
        let pose = target.simulation != nil ? actsFramePose(target, t) : framePose(target, t)?.0
        let q = pose ?? restFrame(target)
        switch r.what {
        case "at": return .point(q.x, q.y)
        case "size": return .point(q.w, q.h)
        default: return .number(q.tilt)
        }
    }

    /// `hit` and `overlaps` as a step formula reads them at `t`, the step before: a touch the bake had found by then,
    /// and both bodies as they stood, a simulated one at its place in that step's state.
    private func stepReadPair(_ r: Bingo.Read, for kept: borrowing Bingo.Kept, state p: SimulationState, at t: Double) throws -> Bingo.Value {
        let (x, y) = try pairTargets(r, for: kept)
        if r.what == "hit" { return .number(hitTime(x, y, in: p.hits)) }
        func bodyThen(_ z: Target) -> BodyShape? {
            let a = actor(z)
            if let j = a.simulation, p.on[j] {
                guard let (shape, place) = body(z, pose: { self.actsChainPose($0, t) }) else { return nil }
                var b = shape
                b.x = p.x[j] + shape.x - place.x; b.y = p.y[j] + shape.y - place.y
                return isDeep(z) ? BodyShape.sphere(b, depth: p.depth[j]) : b
            }
            guard let b = body(z, pose: { self.framePose($0, t)?.0 })?.shape else { return nil }
            return isDeep(z) ? BodyShape.sphere(b, depth: depthNow(z, at: t)) : b
        }
        guard let a = bodyThen(x), let b = bodyThen(y) else { return .number(0) }
        if isDeep(x), isDeep(y) { return .number(BodyShape.sphereContact(a, b, tolerance: 1e-6) == nil ? 0 : 1) }
        return .number(BodyShape.contact(a, b, tolerance: 1e-6) == nil ? 0 : 1)
    }

    /// Where `a`, a simulated thing, is in the frame at `t` by its acts alone, the simulation's place left out for it;
    /// nil while it is not in the frame. Its `frame` formulas write no place, so they are not worked out.
    func actsPlace(_ a: Actor, _ t: Double) -> (x: Double, y: Double)? {
        actsFramePose(a, t, frames: false).map { ($0.x, $0.y) }
    }

    /// How deep `a`, a simulated thing, stands at `t` by its acts alone, in the frame's px: its pose's depth times
    /// the scale of the groups above it, none of which has a standing of its own; nil while it is not in the frame.
    func actsDepth(_ a: Actor, _ t: Double) -> Double? {
        guard let (l, _) = try? posed(a, t, strict: false, simulate: false, frames: false) else { return nil }
        return l.depth * (a.parent.map { frameScale(ofGroup: $0, at: t) } ?? 1)
    }

    /// `a`'s whole pose in the frame at `t` by its acts alone; nil while it is not in the frame.
    func actsFramePose(_ a: Actor, _ t: Double, frames: Bool = true) -> Pose? {
        guard let (l, _) = try? posed(a, t, strict: false, simulate: false, frames: frames) else { return nil }
        guard let i = a.parent else { return l }
        guard let (g, _) = framePose(groupAt(i), t) else { return nil }
        return Scene.mapped(l, through: g, group: a.shape == nil)
    }

    /// Refuses, when the scene is read, a step formula's read of a name no thing has, `size` of a group, a copy
    /// worked out from what is known only in a frame, a `hit` or `overlaps` of things that cannot touch, and a group
    /// that pushes holding a simulated shape. What the bake may read across its edge is `checkPhysicsReads`' to
    /// refuse. Step reads join no loop of reads: the bake reads the step before, so a step may read itself and its
    /// mates.
    func checkStepReads() throws {
        guard let simulation else { return }
        for thing in simulation.things {
            for key in thing.physics.step.keys.sorted() {
                let kept = thing.physics.step[key]!
                try checkPairs(kept.reads(), for: kept)
                for r in kept.reads() {
                    if Scene.flatSpeedReaders.contains(r.what), !r.name.isEmpty { throw LivenError("`\(kept.path)` is `\(kept.text)`: \(Scene.readInFrame(r.what))") }
                    _ = try reached(r, for: kept)
                }
            }
        }
        for x in simulation.pushers {
            // A group's body is its shapes', so a simulated shape in a group that pushes would push itself.
            if case .group(let i) = x, let n = actors.indices.first(where: { actors[$0].simulation != nil && isUnder($0, group: i) }) {
                throw LivenError("`\(label(x)).physics`: `\(label(x))` pushes the simulated things, and its body is its shapes', among them the simulated `\(label(.shape(n)))`: a group that pushes holds no simulated thing")
            }
        }
    }

    /// The thing-frames a sweep poses below which it runs on the calling thread alone.
    static let sweepFloor = 2_000

    /// Every `frame` formula worked out at every frame time up to `through` that it has not been yet, strictly, so a
    /// formula that fails at some moment is refused with that moment named.
    func sweepFrames(through: Double) throws {
        let framed = groups.indices.filter { !groups[$0].frame.isEmpty }.map { Target.group($0) }
            + actors.indices.filter { !actors[$0].frame.isEmpty }.map { Target.shape($0) }
        let fps = env.fps
        let count = Simulation.whole((min(through, until) * fps).rounded(.up)) + 1
        // With nothing of its own to pose, the sweep still works each use in depth's reaches and looks out strictly.
        guard !framed.isEmpty else { return try sweepSkeletons(to: count) }
        guard count > swept else { return }
        /// What the sweep keeps of each thing it poses, as it works it out: a run a thing.
        typealias Runs = [Target: SweptRun]
        // A thing is posed again at a frame only where one of its stirs meets the stretch since the frame before;
        // between them its pose stands, as `ChangeSpans` and the rest poses hold, so a thing that moves for a tenth of
        // a second is worked out in the frames that tenth meets and not once a frame, and kept once for the stretch it
        // stands still (`SweptRun`). A thing that rests throughout has one quiet span for the whole movie, whatever
        // clock it runs under: its one pose is worked out at the first frame swept and stands for the rest. Its stirs
        // nil, it stirs the whole movie and is posed in every frame.
        let quiet: [ChangeSpans] = framed.map { x in
            if rests(x) { return ChangeSpans(stirs: [], whole: false) }
            guard let s = stirs(of: actor(x)) else { return .unknown }
            return ChangeSpans(stirs: s, whole: false)
        }
        let first = swept
        // Read once here and carried into every worker, which never reads its own thread's switch.
        let keeps = keepsFrames
        // Each use in depth whose reaches or looks hold a formula is worked out strictly in the frame's own pass,
        // before the things, so a formula of its that fails at some moment is refused with that moment, and a thing
        // that reads a joint reads what the pass already worked out.
        let rigs = sweptSkeletons()
        /// The poses of `things` at frame `k`, in one pass, after the skeletons of `uses`: a time-reading `let` is
        /// worked out once for a use at this moment, and a thing's pose, a reader's answer and an outline's measure
        /// once for the pass.
        func pose<C: Collection>(_ things: C, skeletons uses: [Int], at k: Int, into runs: inout Runs) throws where C.Element == Target {
            let at = Double(k) / fps
            try PoseMemo.fresh { try FrameLetMemo.during(keeps) { try checkSkeletons(uses, atFrame: k); for x in things {
                let p: (Pose, Double?)?, own: Double
                do {
                    let ap = actorAt(x)
                    (p, own) = (try posed(ap.pointee, at, strict: true), ownTime(ap, at))
                } catch let e as LivenError {
                    throw LivenError("\(e.description) at t = \(String(format: "%.2f", at)) s (frame \(k))")
                }
                runs[x, default: SweptRun()].append(k, (p, p?.1.map { own - $0 }))
            } } }
        }
        /// The runs of the frames `frames`, and the frames at which some thing was posed anew: every thing at the
        /// call's first frame, and after it a thing where a stir of it meets the stretch from the frame before. That
        /// frame may be another chunk's: the runs are joined in frame order, so a frame reads the last pose at or
        /// before it whichever chunk made it. A frame not posed has the same inputs as the one before, so it would
        /// give the same pose or the same failure.
        func sweep(_ frames: Range<Int>, into runs: inout Runs, anew: inout [Int]) throws {
            for k in frames {
                guard k > first else {
                    // Each frame is a pass of its own.
                    try pose(framed, skeletons: rigs.uses, at: k, into: &runs)
                    anew.append(k)
                    continue
                }
                let (was, at) = (Double(k - 1) / fps, Double(k) / fps)
                var moved: [Target] = []
                for (i, x) in framed.enumerated() {
                    let q = quiet[i]
                    if let s = q.span(at: was), s == q.span(at: at) { continue }
                    moved.append(x)
                }
                var due: [Int] = []
                for (i, u) in rigs.uses.enumerated() {
                    let q = rigs.quiet[i]
                    if let s = q.span(at: was), s == q.span(at: at) { continue }
                    due.append(u)
                }
                guard !moved.isEmpty || !due.isEmpty else { continue }
                try pose(moved, skeletons: due, at: k, into: &runs)
                if !moved.isEmpty { anew.append(k) }
            }
        }
        // Frames are split across the cores wherever there are enough of them and no thing posed is simulated.
        // Nothing ties one frame's poses to another's: a formula at a moment `ago` or `at_time` names is a function of
        // the movie alone, so each chunk, and each part of the first frame, keeps its moments in a `MomentMemo` of its
        // own, and a chunk that looks back past its first frame works those moments out itself and gets the values
        // another chunk would have; and a simulation is baked before the sweep and read from its store under
        // `storeLock`, a checkpointed segment re-stepped by its reader on its own, as a picture painted on another
        // thread does. But a simulated thing posed by a formula reads the store at every read of its place or speed,
        // each a copy of the store taken under the one lock, so many workers wait on one another there: a split of
        // `flock`, whose boids are tilted by their own speed, spent two and a half times the processor time and
        // bought nothing. A movie whose simulation stands beside the things its formulas pose splits as any other.
        let workers = Cores.workers
        let posesSimulated = simulation != nil && framed.contains { x in
            if case .shape(let i) = x { return actors[i].simulation != nil }
            return false
        }
        let split = !posesSimulated && workers > 1
            && ((count - swept) * framed.count >= Scene.sweepFloor || Cores.ignoresFloors)
        var runs = Runs(minimumCapacity: framed.count)
        var anew: [Int] = []
        if split {
            // The first frame's things are split across the workers, each part a pass of its own, and each part
            // stopped at its own first failure, so the earliest part's is the first thing's in the order one thread
            // meets them.
            let parts = Cores.chunks(framed.count, workers: workers) { range -> Result<Runs, Error> in
                var part = Runs(minimumCapacity: range.count)
                // The skeletons go with the first part, whose failure is the first one thread would meet.
                return Result {
                    try MomentMemo.during(hasMoments) { try pose(framed[range], skeletons: range.lowerBound == 0 ? rigs.uses : [], at: first, into: &part) }
                    return part
                }
            }
            for part in parts { runs.merge(try part.get()) { a, _ in a } }
            anew.append(first)
            // Dealt in pieces several to a worker, each worker taking the next as it finishes the last: a movie's work
            // lies unevenly along its time, one shot's things busy and the next's still, and a piece's first frame
            // poses only what moved since the frame before it, as any frame does, so a smaller piece costs nothing.
            // A movie that reads another moment is dealt one piece a worker: each piece works out again the moments
            // it looks back to, which a smaller piece would pay for again and again.
            let frames = count - first - 1
            let pieces = min(frames, hasMoments ? workers : workers * 4)
            let chunks = Cores.each(pieces, workers: workers) { c -> Result<(Runs, [Int]), Error> in
                let range = (c * frames / pieces)..<((c + 1) * frames / pieces)
                var (part, posed) = (Runs(), [Int]())
                return Result {
                    try MomentMemo.during(hasMoments) { try sweep((range.lowerBound + first + 1)..<(range.upperBound + first + 1), into: &part, anew: &posed) }
                    return (part, posed)
                }
            }
            // Each chunk stopped at its own first failure, so the earliest chunk's is the earliest frame's; joined in
            // frame order, each run stays ascending.
            for chunk in chunks {
                let (part, posed) = try chunk.get()
                for (x, run) in part { runs[x, default: SweptRun()].append(run) }
                anew += posed
            }
        } else {
            try MomentMemo.during(hasMoments) { try sweep(swept..<count, into: &runs, anew: &anew) }
        }
        let segment = SweptSegment(first: first, runs: runs)
        // Each frame's draw order, from the poses just kept: a `frame.z` is worked out once, in the sweep, and only at
        // a frame where some thing was posed anew, the frame before's standing otherwise. Each such frame's order reads
        // that frame's poses alone, so they are worked out across the cores, and the loop below only gathers them.
        let orders: [[Int]?] = depthOrder.map { depthOrder in
            let work = { (i: Int) -> [Int]? in
                let k = anew[i]
                return depthOrder.frameOrder { thing in Scene.orderOf(segment.runs[Scene.target(thing)]?.entry(at: k)?.entry.pose?.0) }
            }
            guard split, anew.count > 1 else { return anew.indices.map(work) }
            return Cores.chunks(anew.count, workers: workers) { range in range.map(work) }.flatMap { $0 }
        } ?? []
        var order: [Int]? = nil
        var next = anew.indices.makeIterator(), due = next.next()
        var rows: [SweptFrame] = []
        rows.reserveCapacity(count - first)
        for k in first..<count {
            if let i = due, k == anew[i] {
                if depthOrder != nil { order = orders[i] }
                due = next.next()
            }
            rows.append(SweptFrame(frame: k, order: order, segment: segment))
        }
        storeLock.lock()
        sweptFrames.append(contentsOf: rows)
        storeLock.unlock()
        swept = count
    }

    /// Whether a thing's pose is the same at every time: no act moves it, no simulation or outline of other shapes
    /// places it, and each of its `frame` formulas is still (`Bingo.Kept.still`), so `posed` reads no time for it.
    /// With `reads`, a formula that reads other things but neither the clock nor a moving param passes too: the thing
    /// then rests where everything it reads does (`widenRests`).
    static func restsThroughout(_ a: Actor, reads: Bool = false) -> Bool {
        guard case .still = a.enter else { return false }
        guard a.moves.isEmpty, a.accents.isEmpty, a.tuck == nil, a.exit == nil, a.simulation == nil else { return false }
        if let path = a.shape as? PathShape, path.op != nil { return false }
        return a.frame.values.allSatisfy { $0.allSatisfy { $0.still || (reads && !$0.readsClock && !$0.readsStrikes && !$0.readsSpeeds && $0.params.isEmpty) } }
    }

    /// Each thing that `restsThroughout` refuses only for formulas that read other things, where every thing it reads
    /// rests, with every group above that thing and above it: a reader answers from the read thing's pose in the
    /// frame, in the reader's group's space, so when none of those moves its answer is one value. Worked out once the
    /// loops of reads are refused (`checkReads`), with its edges; a thing met again on its own walk does not rest.
    func restingReaders(reads: [Target: [Target]]) -> Set<Target> {
        var memo: [Target: Bool] = [:]
        var path = Set<Target>()
        func rests(_ x: Target) -> Bool {
            let a = actor(x)
            if a.rests { return true }
            if let r = memo[x] { return r }
            guard path.insert(x).inserted else { return false }
            defer { path.remove(x) }
            func above(_ start: Int?) -> Bool {
                var up = start, steps = 0
                while let g = up, steps <= groups.count {
                    guard rests(.group(g)) else { return false }
                    up = groups[g].parent
                    steps += 1
                }
                return true
            }
            let r = Scene.restsThroughout(a, reads: true) && above(a.parent)
                && (reads[x] ?? []).allSatisfy { rests($0) && above(actor($0).parent) }
            memo[x] = r
            return r
        }
        return Set((groups.indices.map(Target.group) + actors.indices.map(Target.shape)).filter { !actor($0).rests && rests($0) })
    }

    /// Whether a thing's pose is the same at every time: it rests throughout (`Actor.rests`), or reads only things
    /// that do (`restingReaders`).
    func rests(_ x: Target) -> Bool {
        actor(x).rests || readersAtRest.contains(x)
    }
}
