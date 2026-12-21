import Foundation

/// The whole simulated system at one step: everything the next step is worked out from, so a step re-run from it
/// gives the same bits the bake gave.
struct SimulationState: Equatable {
    /// Per thing, whether it has been handed over.
    var on: [Bool]
    /// Per thing, whether it has been let go at its `until`: still `on`, at rest where it lay, and in no part of a
    /// step again.
    var off: [Bool]
    /// Per thing, its place and velocity in the frame's pixels and pixels a second; 0 before its handover.
    var x: [Double], y: [Double], vx: [Double], vy: [Double]
    /// Per thing, its depth and its speed in depth, in the frame's pixels away from the viewer, the sense a thing's
    /// `depth` key has; 0 for a flat thing, which no step moves in depth.
    var depth: [Double], vdepth: [Double]
    /// Per thing, its own `state` values by name; empty before its handover.
    var values: [[String: Bingo.Value]]
    /// The step at which each pair of bodies was first found touching.
    var hits: [BodyPair: Int] = [:]
    /// Per thing, every strike the bake found on it, in step order: each contact that was a bounce and not a rest,
    /// with the speed it changed the thing's velocity by (`impact`, `squash`).
    var impacts: [[Impact]]

    /// The state before any step: nothing handed over.
    init(things: Int) {
        on = Array(repeating: false, count: things)
        off = on
        x = Array(repeating: 0, count: things)
        y = x; vx = x; vy = x
        depth = x; vdepth = x
        values = Array(repeating: [:], count: things)
        impacts = Array(repeating: [], count: things)
    }
}

/// A strike on a simulated body: the step it was found at, how much it changed the body's speed, px a second, and
/// the line it was struck along, the way it was traveling into the strike as a point of length 1 in the frame, or
/// nothing where its speed across the frame did not change.
struct Impact: Equatable {
    let step: Int
    let speed: Double
    var lx = 0.0, ly = 0.0
}

/// A published `SimulationStore`, shared by reference: what a reader takes under the scene's `storeLock` is this one
/// reference, and the store is read through it where it stands.
final class StoreBox {
    let store: SimulationStore
    init(_ store: SimulationStore) { self.store = store }
}

/// A simulation worked out: each simulated thing's place and velocity in the frame's space at every step from the
/// one it was handed over at, up to the frontier, the last step worked out. Step `k` is at `k / rate` exactly, so
/// any frame rate reads the same numbers, and a time between two steps reads the place between them.
///
/// Under `denseLimit` (things × steps to the scene's end) every step is kept. Past it the whole state is kept every
/// `every` steps, and a lookup between two checkpoints is answered by re-stepping from the one before it with the
/// bake's own step, which the caller supplies as `segment`.
struct SimulationStore: Equatable {
    /// Things × steps past which a store keeps checkpoints rather than every step: 2,000,000 `Double`s a value,
    /// 64 MB for place and velocity. Measured on 1,000 discs falling for 10 s at 120 steps a second (1,201,000
    /// thing-steps, kept dense), `liven check` in a release build: 0.21 s wall, 108 MB resident at most, 78 MB peak
    /// footprint, so the limit stands.
    static var denseLimit = 2_000_000

    let rate: Double
    /// The first step of the bake: the earliest any thing could be handed over.
    let first: Int
    /// The last step worked out; `first - 1` before any.
    var frontier: Int
    /// Per thing, the step it was handed over at; nil while it has not been.
    var start: [Int?]
    /// Per thing, the step it was let go at, the last it keeps; nil while it has not been.
    var end: [Int?]
    /// Dense: per thing, its place and velocity at each step from `start`.
    var x: [[Double]], y: [[Double]], vx: [[Double]], vy: [[Double]]
    /// Per thing, whether it is simulated in depth: only such a thing's depth is kept, a flat thing's being 0.
    let deep: [Bool]
    /// Dense: per deep thing, its depth and speed in depth at each step from `start`; empty for a flat thing.
    var depth: [[Double]], vdepth: [[Double]]
    /// Dense: per thing with `state` values, those values at each step from `start`; empty for one with none.
    var values: [[[String: Bingo.Value]]]
    /// Checkpointed: the steps between two checkpoints; nil for a dense store.
    let every: Int?
    /// Checkpointed: the state at step `first + c · every` for each `c` reached.
    var checkpoints: [SimulationState] = []
    /// The state at the frontier, which a later bake continues from.
    var last: SimulationState

    /// A store for `things` things over `steps` steps to the scene's end, dense under `denseLimit`. `deep` says which
    /// things are simulated in depth, none where it is empty.
    init(rate: Double, first: Int, things: Int, steps: Int, deep: [Bool] = []) {
        self.rate = rate
        self.first = first
        frontier = first - 1
        start = Array(repeating: nil, count: things)
        end = start
        x = Array(repeating: [], count: things)
        y = x; vx = x; vy = x
        self.deep = deep.isEmpty ? Array(repeating: false, count: things) : deep
        depth = x; vdepth = x
        values = Array(repeating: [], count: things)
        let size = things * steps
        every = size > SimulationStore.denseLimit ? (size + SimulationStore.denseLimit - 1) / SimulationStore.denseLimit : nil
        last = SimulationState(things: things)
    }

    /// Keeps step `k`'s state, the step after the frontier. A thing let go is kept as far as the step it was let go
    /// at and no further, since it stays there.
    mutating func append(_ k: Int, _ state: SimulationState) {
        for i in state.on.indices where state.on[i] && end[i] == nil {
            if start[i] == nil { start[i] = k }
            if state.off[i] { end[i] = k }
            if every == nil {
                x[i].append(state.x[i]); y[i].append(state.y[i])
                vx[i].append(state.vx[i]); vy[i].append(state.vy[i])
                if deep[i] { depth[i].append(state.depth[i]); vdepth[i].append(state.vdepth[i]) }
                if !state.values[i].isEmpty { values[i].append(state.values[i]) }
            }
        }
        if let every, (k - first) % every == 0 { checkpoints.append(state) }
        frontier = k
        last = state
    }

    /// The segment step `k` falls in, and the step it begins at, for a checkpointed store.
    func segment(of k: Int) -> (c: Int, from: Int) {
        let c = (k - first) / every!
        return (c, first + c * every!)
    }

    /// How many steps segment `c` holds: `every`, or fewer for the last, which ends at the frontier.
    func length(of c: Int) -> Int { min(every!, frontier - (first + c * every!) + 1) }

    /// The stored step at or before `t` and how far `t` is past it towards the next, by the grid's rule: a time
    /// within a hair of a step is that step.
    private func locate(_ t: Double) -> (k: Int, f: Double) {
        let u = t * rate
        let k = (u + 1e-9).rounded(.down)
        return (Simulation.whole(k), u - k)
    }

    /// Place (`velocity` false) or velocity of thing `i` at step `k`, which it has.
    private func values(_ i: Int, _ k: Int, velocity: Bool, _ segment: (Int) -> SimulationState) -> (Double, Double) {
        if every == nil {
            let j = kept(i, k) - start[i]!
            return velocity ? (vx[i][j], vy[i][j]) : (x[i][j], y[i][j])
        }
        let s = k == frontier ? last : segment(k)
        return velocity ? (s.vx[i], s.vy[i]) : (s.x[i], s.y[i])
    }

    /// A value of thing `i` at `t`: nil before its handover or before any step is worked out; past the frontier,
    /// the frontier's; between two steps, the straight line between them.
    private func value(_ i: Int, at t: Double, velocity: Bool, _ segment: (Int) -> SimulationState) -> (x: Double, y: Double)? {
        guard let s = start[i], frontier >= s else { return nil }
        let (k, f) = locate(t)
        if k < s { return nil }
        if k >= frontier { return values(i, frontier, velocity: velocity, segment) }
        let p = values(i, k, velocity: velocity, segment)
        if f < 1e-9 { return p }
        let q = values(i, k + 1, velocity: velocity, segment)
        return (p.0 + (q.0 - p.0) * f, p.1 + (q.1 - p.1) * f)
    }

    /// Where thing `i` is in the frame at `t`; nil while its acts hold it. `segment` gives the state at a step, for a
    /// checkpointed store; a dense one never calls it.
    func place(_ i: Int, at t: Double, segment: (Int) -> SimulationState = { _ in fatalError("a dense store") }) -> (x: Double, y: Double)? {
        value(i, at: t, velocity: false, segment)
    }

    /// Thing `i`'s place and velocity at step `k`, which it has, in a dense store.
    func state(_ i: Int, step k: Int) -> (x: Double, y: Double, vx: Double, vy: Double) {
        let j = kept(i, k) - start[i]!
        return (x[i][j], y[i][j], vx[i][j], vy[i][j])
    }

    /// The step a dense store keeps thing `i`'s values at for step `k`: `k`, or the step it was let go at past it.
    private func kept(_ i: Int, _ k: Int) -> Int { end[i].map { min(k, $0) } ?? k }

    /// Thing `i`'s `state` values at `t`: those of the step at or before it, the frontier's past it; nil before its
    /// handover. A value is a step's and is never drawn between two.
    func stateValues(_ i: Int, at t: Double, segment: (Int) -> SimulationState = { _ in fatalError("a dense store") }) -> [String: Bingo.Value]? {
        guard let s = start[i], frontier >= s else { return nil }
        let k = min(locate(t).k, frontier)
        if k < s { return nil }
        if every == nil { return values[i].isEmpty ? [:] : values[i][kept(i, k) - s] }
        return (k == frontier ? last : segment(k)).values[i]
    }

    /// The whole state at step `m`, from `first` to the frontier: the frontier's own, a checkpointed store's from
    /// `segment`, a dense store's rebuilt from what it keeps, with the touches found by then. A step formula's `ago`
    /// reads the simulation as it was through this.
    func state(at m: Int, segment: (Int) -> SimulationState) -> SimulationState {
        precondition(first <= m && m <= frontier, "step \(m) is outside \(first)…\(frontier)")
        if m == frontier { return last }
        if every != nil { return segment(m) }
        var out = SimulationState(things: start.count)
        for i in start.indices {
            guard let s = start[i], m >= s else { continue }
            let j = kept(i, m) - s
            out.on[i] = true
            out.off[i] = end[i].map { m >= $0 } ?? false
            out.x[i] = x[i][j]; out.y[i] = y[i][j]
            out.vx[i] = vx[i][j]; out.vy[i] = vy[i][j]
            if deep[i] { out.depth[i] = depth[i][j]; out.vdepth[i] = vdepth[i][j] }
            if !values[i].isEmpty { out.values[i] = values[i][j] }
        }
        out.hits = last.hits.filter { $0.value <= m }
        out.impacts = last.impacts.map { $0.filter { $0.step <= m } }
        return out
    }

    /// Thing `i`'s depth (`velocity` false) or speed in depth at `t`, by the rule `place` reads a place by: nil before
    /// its handover, the frontier's past it and the straight line between two steps; 0 for a flat thing.
    func depth(_ i: Int, at t: Double, velocity: Bool = false, segment: (Int) -> SimulationState = { _ in fatalError("a dense store") }) -> Double? {
        guard let s = start[i], frontier >= s else { return nil }
        guard deep[i] else { return 0 }
        func at(_ k: Int) -> Double {
            if every == nil {
                let j = kept(i, k) - s
                return velocity ? vdepth[i][j] : depth[i][j]
            }
            let state = k == frontier ? last : segment(k)
            return velocity ? state.vdepth[i] : state.depth[i]
        }
        let (k, f) = locate(t)
        if k < s { return nil }
        if k >= frontier { return at(frontier) }
        let p = at(k)
        if f < 1e-9 { return p }
        return p + (at(k + 1) - p) * f
    }

    /// How fast thing `i` moves at `t`, in pixels a second; nil while its acts hold it.
    func velocity(_ i: Int, at t: Double, segment: (Int) -> SimulationState = { _ in fatalError("a dense store") }) -> (x: Double, y: Double)? {
        value(i, at: t, velocity: true, segment)
    }
}
