import CoreGraphics
import Foundation

/// How each thing stands at rest, worked out once a thing and kept for the scene: its box's height in the frame and
/// which way it hangs from its pivot (`Scene.restHeight(of:)`, `Scene.hang(of:)`). Read by frames on several threads
/// at once, so behind a lock; two threads that ask for one at once both work it out, and work out the same thing.
final class RestBoxes {
    typealias Rest = (height: Double, hang: (x: Double, y: Double), across: (x: Double, y: Double), down: (x: Double, y: Double))

    private let kept = StripedTable<Scene.Target, Rest>()

    /// `x`'s rest, worked out by `make` the first time it is asked.
    func answer(_ x: Scene.Target, _ make: () -> Rest) -> Rest {
        if let known = kept.get(x) { return known }
        let made = make()
        kept.set(x, made, cap: nil)
        return made
    }
}

/// The velocities `carry` and `accel` read a thing at, kept for the scene by thing and moment on `Carry.onGrid`'s
/// grid. `carry` reads 49 of them a frame, and each of a part's poses the parts above it, whose own `carry` reads 49
/// more; a frame's pass keeps a pose for that frame alone, so without this every frame would work out again the
/// moments the frame before it read, and a rig three parts deep would cost tens of thousands of poses a frame. A
/// thing's velocity at a moment is what it is however often it is asked, so keeping it changes no value. Behind a
/// lock, read by frames on several threads at once; emptied whole past `cap` moments, so a long scrub holds no more.
final class SpeedSamples {
    struct Key: StripedKey {
        let thing: Scene.Target
        let acts: Bool
        let t: UInt64

        var mix: UInt64 { StripedTable<Key, Int>.finish((thing.mix << 1 | (acts ? 1 : 0)) &* 0x9E37_79B9_7F4A_7C15 ^ t) }
    }

    static let cap = 200_000
    private let kept = StripedTable<Key, (x: Double, y: Double)>()

    /// `thing`'s velocity at `t`, read by `make` the first time it is asked.
    func answer(_ thing: Scene.Target, acts: Bool, at t: Double, _ make: () -> (x: Double, y: Double)) -> (x: Double, y: Double) {
        let key = Key(thing: thing, acts: acts, t: t.bitPattern)
        if let known = kept.get(key) { return known }
        let made = make()
        kept.set(key, made, cap: SpeedSamples.cap / StripedTable<Key, (x: Double, y: Double)>.stripes)
        return made
    }

    // MARK: The track

    /// A thing's velocities on the grid of `Stretch.step` are its track: slot `i` stands at `slotTime(i)`, the
    /// moment `Carry.onGrid` names `i` steps from 0 by, which is the moment `carry` and `accel` read a step or a
    /// `Carry.step` back from a time on the grid. A carriage behavior's `carry` reads 48 slots a frame; kept in runs
    /// of `run` slots under one lock each, a read is an array read where the table above was a locked lookup by hash.
    /// A slot's velocity is worked out from its own time alone, so whichever reader fills it fills it alike.
    struct RunKey: StripedKey {
        let thing: Scene.Target
        let acts: Bool
        let run: Int

        var mix: UInt64 {
            StripedTable<RunKey, Int>.finish((thing.mix << 1 | (acts ? 1 : 0)) &* 0x9E37_79B9_7F4A_7C15 ^ UInt64(bitPattern: Int64(run)))
        }
    }

    /// One run of a track's slots, each filled once, and the lock its slots are read and written under.
    final class Run: @unchecked Sendable {
        let values = UnsafeMutablePointer<(x: Double, y: Double)>.allocate(capacity: SpeedSamples.run)
        let filled = UnsafeMutablePointer<UInt64>.allocate(capacity: SpeedSamples.run / 64)
        let lock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)

        init() {
            values.initialize(repeating: (0, 0), count: SpeedSamples.run)
            filled.initialize(repeating: 0, count: SpeedSamples.run / 64)
            lock.initialize(to: os_unfair_lock())
        }

        deinit {
            values.deallocate()
            filled.deallocate()
            lock.deallocate()
        }

        func get(_ k: Int) -> (x: Double, y: Double)? {
            os_unfair_lock_lock(lock)
            defer { os_unfair_lock_unlock(lock) }
            return filled[k >> 6] & (1 << UInt64(k & 63)) != 0 ? values[k] : nil
        }

        func set(_ k: Int, _ v: (x: Double, y: Double)) {
            os_unfair_lock_lock(lock)
            defer { os_unfair_lock_unlock(lock) }
            values[k] = v
            filled[k >> 6] |= 1 << UInt64(k & 63)
        }
    }

    /// Slots a run.
    static let run = 256
    /// The most runs kept, about 16 MB of them; a stripe past its share is emptied whole, as the table above is.
    static let runCap = 4096
    private let runs = StripedTable<RunKey, Run>()

    /// The slot `t` stands at on the grid of `Stretch.step`, nil for a time off it.
    static func slot(_ t: Double) -> Int? {
        let f = t / Stretch.step
        guard f.isFinite, abs(f) < 1e12 else { return nil }
        let i = f.rounded()
        return abs(f - i) < 1e-6 ? Int(i) : nil
    }

    /// The moment slot `i` stands for: `i` steps of `Stretch.step` from 0, laid on `Carry.onGrid`'s grid.
    static func slotTime(_ i: Int) -> Double { Carry.onGrid(Double(i) * Stretch.step) }

    /// `thing`'s velocity at slot `i` of its track, read by `make` at `slotTime(i)` the first time it is asked.
    func answer(_ thing: Scene.Target, acts: Bool, slot i: Int, _ make: (Double) -> (x: Double, y: Double)) -> (x: Double, y: Double) {
        let (r, k) = (i >= 0 ? i / Self.run : (i + 1) / Self.run - 1, ((i % Self.run) + Self.run) % Self.run)
        let key = RunKey(thing: thing, acts: acts, run: r)
        let run = runs.answer(key, cap: Self.runCap / StripedTable<RunKey, Run>.stripes) { Run() }
        if let v = run.get(k) { return v }
        let made = make(Self.slotTime(i))
        run.set(k, made)
        return made
    }

    /// `answer` at each of `slots` in order, each run found once for the slots of it that follow one another.
    func answers<S: Sequence>(_ thing: Scene.Target, acts: Bool, slots: S, _ make: (Double) -> (x: Double, y: Double)) -> [(x: Double, y: Double)] where S.Element == Int {
        var out: [(x: Double, y: Double)] = []
        out.reserveCapacity(slots.underestimatedCount)
        var held: (r: Int, run: Run)?
        for i in slots {
            let (r, k) = (i >= 0 ? i / Self.run : (i + 1) / Self.run - 1, ((i % Self.run) + Self.run) % Self.run)
            let run: Run
            if let h = held, h.r == r {
                run = h.run
            } else {
                run = runs.answer(RunKey(thing: thing, acts: acts, run: r), cap: Self.runCap / StripedTable<RunKey, Run>.stripes) { Run() }
                held = (r, run)
            }
            if let v = run.get(k) { out.append(v); continue }
            let made = make(Self.slotTime(i))
            run.set(k, made)
            out.append(made)
        }
        return out
    }
}

/// A key a `StripedTable` finds by: its 64-bit mix, worked out once a lookup from its numbers alone, which chooses
/// both the stripe and the slot in it, so a lookup runs no `Hasher`.
protocol StripedKey: Equatable {
    var mix: UInt64 { get }
}

extension Scene.Target: StripedKey {
    var mix: UInt64 {
        switch self {
        case .shape(let i): return StripedTable<Self, Int>.finish(UInt64(bitPattern: Int64(i)) << 1)
        case .group(let i): return StripedTable<Self, Int>.finish(UInt64(bitPattern: Int64(i)) << 1 | 1)
        }
    }
}

/// A table read and written by many threads at once, split by key into stripes each under a small lock of its own,
/// so threads reading different keys seldom meet on one lock and a reader holds it for one lookup alone. Each
/// stripe is a table of its own, open addressed over a power-of-two run of slots at most three quarters full and
/// found by the key's mix (`StripedKey`): the top six bits choose the stripe and the low bits the slot, so a key is
/// mixed once and never hashed by `Hasher`, inside the lock or out of it.
final class StripedTable<Key: StripedKey, Value>: @unchecked Sendable {
    static var stripes: Int { 64 }
    /// One stripe, its lock and its slots, padded to a cache line so two stripes' locks never share one.
    private struct Stripe {
        var lock = os_unfair_lock()
        var slots: [(key: Key, value: Value)?] = []
        var count = 0
        var pad: (Int, Int, Int, Int, Int) = (0, 0, 0, 0, 0)
    }
    /// The stripes in memory of the table's own, read in place: no lock or table is retained to be used.
    private let parts: UnsafeMutablePointer<Stripe>

    init() {
        parts = .allocate(capacity: 64)
        parts.initialize(repeating: Stripe(), count: 64)
    }

    deinit {
        parts.deinitialize(count: 64)
        parts.deallocate()
    }

    /// The last step of a key's mix, splitmix64's, so every bit of the result reads every bit of the numbers.
    @inline(__always) static func finish(_ x: UInt64) -> UInt64 {
        var z = x &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    func get(_ key: Key) -> Value? {
        let mix = key.mix
        let p = parts + Int(mix >> 58)
        os_unfair_lock_lock(&p.pointee.lock)
        defer { os_unfair_lock_unlock(&p.pointee.lock) }
        let n = p.pointee.slots.count
        guard n > 0 else { return nil }
        var i = Int(truncatingIfNeeded: mix) & (n - 1)
        while let entry = p.pointee.slots[i] {
            if entry.key == key { return entry.value }
            i = (i + 1) & (n - 1)
        }
        return nil
    }

    /// Keeps `value` for `key`; a stripe past `cap` is emptied whole first.
    func set(_ key: Key, _ value: Value, cap: Int?) {
        let mix = key.mix
        let p = parts + Int(mix >> 58)
        os_unfair_lock_lock(&p.pointee.lock)
        defer { os_unfair_lock_unlock(&p.pointee.lock) }
        if let cap, p.pointee.count >= cap {
            for i in p.pointee.slots.indices { p.pointee.slots[i] = nil }
            p.pointee.count = 0
        }
        if (p.pointee.count + 1) * 4 > p.pointee.slots.count * 3 { Self.grow(p) }
        let n = p.pointee.slots.count
        var i = Int(truncatingIfNeeded: mix) & (n - 1)
        while let entry = p.pointee.slots[i] {
            if entry.key == key { p.pointee.slots[i] = (key, value); return }
            i = (i + 1) & (n - 1)
        }
        p.pointee.slots[i] = (key, value)
        p.pointee.count += 1
    }

    /// The value kept for `key`, or, where none is, `make`'s, kept: under the stripe's lock, so two threads that ask
    /// at once share one value. `make` is called under the lock and must be quick and touch no table.
    func answer(_ key: Key, cap: Int?, _ make: () -> Value) -> Value {
        let mix = key.mix
        let p = parts + Int(mix >> 58)
        os_unfair_lock_lock(&p.pointee.lock)
        defer { os_unfair_lock_unlock(&p.pointee.lock) }
        let n = p.pointee.slots.count
        if n > 0 {
            var i = Int(truncatingIfNeeded: mix) & (n - 1)
            while let entry = p.pointee.slots[i] {
                if entry.key == key { return entry.value }
                i = (i + 1) & (n - 1)
            }
        }
        if let cap, p.pointee.count >= cap {
            for i in p.pointee.slots.indices { p.pointee.slots[i] = nil }
            p.pointee.count = 0
        }
        if (p.pointee.count + 1) * 4 > p.pointee.slots.count * 3 { Self.grow(p) }
        let m = p.pointee.slots.count
        var i = Int(truncatingIfNeeded: mix) & (m - 1)
        while p.pointee.slots[i] != nil { i = (i + 1) & (m - 1) }
        let value = make()
        p.pointee.slots[i] = (key, value)
        p.pointee.count += 1
        return value
    }

    /// Doubles a stripe's slots, 16 at the least, and places every entry again; under the stripe's lock.
    private static func grow(_ p: UnsafeMutablePointer<Stripe>) {
        let old = p.pointee.slots
        let n = max(16, old.count * 2)
        p.pointee.slots = Array(repeating: nil, count: n)
        for case let entry? in old {
            var i = Int(truncatingIfNeeded: entry.key.mix) & (n - 1)
            while p.pointee.slots[i] != nil { i = (i + 1) & (n - 1) }
            p.pointee.slots[i] = entry
        }
    }
}

/// The readers carriage reads a thing's motion by, `accel`, `carry` and `rolled`, and the fixed read `hang`: each
/// answered for a thing named, or, given no name, for the thing its formula is on.
extension Scene {
    /// The speed readers that read a flat thing's motion over time, which a thing in depth is refused as `at` is.
    static let flatSpeedReaders: Set<String> = ["accel", "carry", "rolled"]

    /// The refusal of `accel`, `carry` or `rolled` in a step formula: each reads a thing's motion over time, which a
    /// `frame` formula reads.
    static func readInFrame(_ what: String) -> String {
        "`\(what)` reads a thing's motion over time, so it is read in a `frame` formula, not a `step` formula"
    }

    /// How far back in time a speed reader reads, by which its stirs are lengthened past the thing's own: `vel`,
    /// `stretch` and `rolled` one `Stretch.step`, `accel` two, and `carry` the whole of `Squash.time` and one
    /// `Carry.step` more.
    static func speedReach(_ what: String) -> Double {
        switch what {
        case "accel": return 2 * Stretch.step
        case "carry": return Squash.time + Carry.step
        default: return Stretch.step
        }
    }

    /// What the speed reader `what` gives of `x` at `t`, in the space of the group `parent`. With `acts`, `x` is the
    /// thing the formula is on and not simulated, and its motion is its acts' alone, as a thing reads its own speed;
    /// else its velocity is the bake's for a simulated thing and its place in the frame for any other. `since` is
    /// where the stretch the formula is held to starts, for a behavior held to one: `rolled` counts from there.
    func speedRead(_ what: String, _ x: Target, parent: Int?, at t: Double, acts: Bool, since: Double? = nil) -> Bingo.Value {
        speedRead(what, x, actorAt(x), parent: parent, at: t, acts: acts, since: since)
    }

    /// `speedRead` for the actor at `ap`, `x`'s, read where it stands.
    private func speedRead(_ what: String, _ x: Target, _ ap: UnsafePointer<Actor>, parent: Int?, at t: Double, acts: Bool, since: Double?) -> Bingo.Value {
        func vel(_ u: Double) -> (x: Double, y: Double) {
            // A simulated thing's velocity is the bake's, which may not yet have reached `u`: it is never kept.
            guard acts || ap.pointee.simulation == nil else { return velocity(x, at: u) }
            return speedSamples.answer(x, acts: acts, at: u) { acts ? movingVelocity(ap.pointee, at: u, acts: true) : velocity(x, at: u) }
        }
        // A simulated thing's velocity is the bake's, which may not yet have reached a moment: it is never kept.
        let keeps = acts || ap.pointee.simulation == nil
        func worked(_ u: Double) -> (x: Double, y: Double) {
            acts ? movingVelocity(ap.pointee, at: u, acts: true) : velocity(x, at: u)
        }
        /// The velocities `back` slots of the track apart, `count` of them before `t`, from the track where `t` stands
        /// on its grid, else each worked out at its moment on `Carry.onGrid`'s grid.
        func before(_ back: Int, _ count: Int) -> [(x: Double, y: Double)] {
            if keeps, let i = SpeedSamples.slot(t) {
                return speedSamples.answers(x, acts: acts, slots: stride(from: i - back, through: i - back * count, by: -back), worked)
            }
            return (1...count).map { vel(Carry.onGrid(t - Double($0 * back) * Stretch.step)) }
        }
        switch what {
        case "accel":
            // The change of the speed over one step, the step the speed itself is read over.
            let simulated = ap.pointee.simulation != nil && !acts
            let s = simulated ? 1 / Double(physics.rate) : Stretch.step
            let now = vel(t), was = simulated ? vel(Carry.onGrid(t - s)) : before(1, 1)[0]
            return speedValue("vel", x, ((now.x - was.x) / s, (now.y - was.y) / s), parent: parent, at: t)
        case "carry":
            let m = materialNumbers(of: x)
            guard let give = m?.give, give > 0 else { return .point(0, 0) }
            let velocities = [vel(t)] + before(Int((Carry.step / Stretch.step).rounded()), Carry.samples)
            let share = Carry.share(give: give, ring: m?.ring ?? 0, velocities: velocities)
            // A share has no size of its own: it is turned into the reader's space and keeps its length.
            let length = hypot(share.x, share.y)
            guard length > 0, case .point(let qx, let qy) = speedValue("vel", x, share, parent: parent, at: t) else { return .point(0, 0) }
            let q = hypot(qx, qy)
            return q > 0 ? .point(qx / q * length, qy / q * length) : .point(0, 0)
        case "rolled":
            return .number(rolled(ap.pointee, x, at: t, acts: acts, since: since))
        default:
            return speedValue(what, x, vel(t), parent: parent, at: t)
        }
    }

    /// How far `a` has turned rolling by `t`, in degrees: how far it has gone across the frame since it was first
    /// drawn, or since `since` where that is later, over half its height at rest, clockwise as it goes right. Zero
    /// for a thing of no height.
    private func rolled(_ a: Actor, _ x: Target, at t: Double, acts: Bool, since: Double? = nil) -> Double {
        let height = restHeight(of: x)
        guard height > 0 else { return 0 }
        func across(_ u: Double) -> Double? {
            if acts { return actsPlace(a, u)?.x }
            if let j = a.simulation, let p = simulatedPlace(j, at: u) { return p.x }
            if a.simulation != nil { return actsPlace(a, u)?.x }
            return framePose(a, u)?.0.x
        }
        let first = max(firstDrawn(a), since ?? -.infinity)
        guard let now = across(t), let then = across(min(first, t)) else { return 0 }
        return (now - then) / (height / 2) * 180 / .pi
    }

    /// When `a` is first drawn, in the movie's time: 0 for a thing there from the start, else the start of its
    /// entrance (a flight's take-off, the point an appearance is first drawn), through the clocks above it.
    func firstDrawn(_ a: Actor) -> Double {
        let local: Double
        switch a.enter {
        case .still: return 0
        case .fly(let e): local = e.land - e.flight
        case .appear(let e): local = e.at + e.dur * 0.3
        }
        guard a.underClock else { return max(local, 0) }
        return max(firstPassScene(local, for: a) ?? 0, 0)
    }

    /// The height of `x`'s box at rest in the frame: a shape's box, a group's the box round every shape drawn in it.
    /// Worked out once a thing and kept for the scene.
    func restHeight(of x: Target) -> Double { restOf(x).height }

    /// Which way `x` hangs from its pivot at rest, in px in the space it is written in: from the point it turns
    /// about, a shape's pivot or a group's origin (a part's joint), to the middle of its box at rest, a group's the
    /// box round every shape drawn in it; `[0, 0]` for a group with none. Down for an arm, up for a head on its neck.
    func hang(of x: Target) -> (x: Double, y: Double) { restOf(x).hang }

    /// Where a hinge stands on `x` at rest, in px from the point it turns about in the space it is written in:
    /// `share` of its box from the box's middle, each -0.5, 0 or 0.5 as a pivot's name gives it (y grows down), a
    /// group's box the box round every shape drawn in it.
    func hinge(of x: Target, at share: [Double]) -> (x: Double, y: Double) {
        let rest = restOf(x)
        return (rest.hang.x + 2 * share[0] * rest.across.x + 2 * share[1] * rest.down.x,
                rest.hang.y + 2 * share[0] * rest.across.y + 2 * share[1] * rest.down.y)
    }

    /// `x`'s rest, kept.
    private func restOf(_ x: Target) -> RestBoxes.Rest {
        restBoxes.answer(x) {
            var box = CGRect.null
            switch x {
            case .shape(let n): box = frameBox(of: n)
            case .group(let i): for n in actors.indices where isUnder(n, group: i) { box = box.union(frameBox(of: n)) }
            }
            guard !box.isNull else { return (0, (0, 0), (0, 0), (0, 0)) }
            // From the point it turns about in the frame, a shape's pivot or a group's origin, to its box's middle, taken
            // into the space it is written in.
            let a = actor(x)
            let origin = restFrame(a)
            var dx = Double(box.midX) - origin.x, dy = Double(box.midY) - origin.y
            // Half its box across and half down, taken into the same space.
            var across = (x: Double(box.width) / 2, y: 0.0), down = (x: 0.0, y: Double(box.height) / 2)
            if let p = a.parent {
                let g = restFrame(groups[p])
                let inverse = g.frameMatrix(group: true).inverted()
                let linear = CGAffineTransform(a: inverse.a, b: inverse.b, c: inverse.c, d: inverse.d, tx: 0, ty: 0)
                let q = CGPoint(x: dx, y: dy).applying(linear)
                dx = Double(q.x)
                dy = Double(q.y)
                let u = CGPoint(x: across.x, y: across.y).applying(linear), v = CGPoint(x: down.x, y: down.y).applying(linear)
                across = (Double(u.x), Double(u.y))
                down = (Double(v.x), Double(v.y))
            }
            return (Double(box.height), (dx, dy), across, down)
        }
    }

    /// What shape `n` draws at rest, bounded in the frame: its outline, for a kind drawn by one, else the corners of
    /// its box, taken through its placement and every group's above it. A path written with no size stands in its
    /// member's whole box, so its outline, and not its box, says where it is drawn. Read from where things are written
    /// alone, never from a pose: a part whose own `frame` formula reads `hang()` would otherwise ask for itself.
    private func frameBox(of n: Int) -> CGRect {
        let a = actors[n], p = restFrame(a)
        if let outlined = a.shape as? Outlined {
            let path = outlined.outline(w: p.w, h: p.h, geometry: restGeometry(a, p))
            let box = (Scene.placed(path, by: p) ?? path).boundingBoxOfPath
            if !box.isNull, !box.isEmpty { return box }
        }
        let m = p.frameMatrix(group: false)
        let w = p.w / 2, h = p.h / 2
        var box = CGRect.null
        for (cx, cy) in [(-w, -h), (w, -h), (w, h), (-w, h)] {
            let q = CGPoint(x: cx, y: cy).applying(m)
            box = box.union(CGRect(x: q.x, y: q.y, width: 0, height: 0))
        }
        return box
    }

    /// The geometry factor `lineScale` gives a shape's outline, read at rest from where the groups above it are
    /// written: the scale they draw it at where its member's lines follow its scale and the shape keeps no matrix of
    /// its own, else 1.
    private func restGeometry(_ a: Actor, _ p: Pose) -> Double {
        guard p.matrix == nil, let g = a.parent, let lines = groups[g].lines, lines.follows else { return 1 }
        let u = restFrame(groups[g])
        if Scene.similarity(u) { return u.w }
        let m = u.frameMatrix(group: true)
        return sqrt(abs(Double(m.a * m.d - m.b * m.c)))
    }

    /// What `hang('name')` gives, read in `kept`: the named thing's hang, or, with no name, that of `own`, the thing
    /// the formula is on. A thing in depth stands in the world, not the frame, and is refused.
    func readHang(_ r: Bingo.Read, in kp: UnsafePointer<Bingo.Kept>, own: Target?) throws -> Bingo.Value {
        let x: Target
        if r.name.isEmpty {
            guard let own else {
                throw Bingo.Failure(offset: r.offset, expected: "`hang()` reads the thing its formula is on, and this formula is on none: name the thing, as `hang('arm')`")
            }
            x = own
        } else {
            let (base, found) = lookup(r.name, copy: r.copy, in: kp)
            guard let thing = found else {
                if let k = r.copy, copies(of: base) > 0 {
                    throw Bingo.Failure(offset: r.offset, expected: "`\(r.name)` has \(copies(of: base)) copies, 0 to \(copies(of: base) - 1), not \(k)")
                }
                throw Bingo.Failure(offset: r.offset, expected: unknown(r.name, in: kp))
            }
            x = thing
        }
        // The thing's name is looked up only for the refusal, which is rare: a lookup reads every name the scene has.
        var name: String { r.name.isEmpty ? label(x) : r.name }
        if isDeep(x) || { if case .shape(let n) = x { return formPlaces[n] != nil } else { return false } }() {
            throw Bingo.Failure(offset: r.offset, expected: "`hang('\(name)')`: `\(name)` stands in depth, and `hang` reads how a flat thing hangs at rest")
        }
        let h = hang(of: x)
        return .point(h.x, h.y)
    }
}
