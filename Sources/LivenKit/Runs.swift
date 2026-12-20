import Foundation

/// A thing whose values are asked for: by its name, as a `frame` formula reads it (an `id`, a group's name, a cast member's
/// shape as `<use>/<id>`, a copy as `<name>-<k+1>`), or by where the scene file writes it, with which copy of its
/// `each` (nil for the first, or a thing written once).
public enum RunThing: Hashable {
    case named(String)
    case address(SceneFile.Address, copy: Int?)
}

/// A value of one thing over the whole scene: its value at each frame, frame `k` at `k / fps`. A value is nil at a
/// frame where the thing is not in the frame, or where a simulation it is worked out from has not been baked yet.
public struct ValueRun: Equatable {
    public let key: String
    public let fps: Double
    public let values: [Bingo.Value?]

    public init(key: String, fps: Double, values: [Bingo.Value?]) {
        self.key = key
        self.fps = fps
        self.values = values
    }

    /// The frame at or before `t`, held to the run.
    public func frame(at t: Double) -> Int {
        max(0, min(values.count - 1, Int((t * fps + 1e-9).rounded(.down))))
    }

    /// The value at the frame at or before `t`.
    public func value(at t: Double) -> Bingo.Value? {
        values.isEmpty ? nil : values[frame(at: t)]
    }
}

/// When a simulated thing first touched another, by the other's name, as `hit` reads it.
public struct RunHit: Equatable {
    public let with: String
    public let at: Double

    public init(with: String, at: Double) {
        self.with = with
        self.at = at
    }
}

/// What there is to show of a thing: the keys its `frame` formulas write, in the order they are worked out; for a
/// simulated thing its place, its velocity and its `state` names; and the touches the bake recorded.
public struct RunKeys: Equatable {
    /// The keys of its `frame` formulas, in the order they are worked out.
    public let formulas: [String]
    /// True for a thing the scene simulates.
    public let simulated: Bool
    /// Its `state` values' names, sorted; empty for a thing not simulated.
    public let states: [String]
    /// Its touches, earliest first, as far as the bake has reached.
    public let hits: [RunHit]
    /// When the simulation lets it go, in the scene's time; nil for a thing simulated to the end or not at all.
    public var until: Double? = nil
    /// True for a thing simulated in depth, which shows its `depth` beside its place.
    public var deep = false

    public init(formulas: [String], simulated: Bool, states: [String], hits: [RunHit]) {
        self.formulas = formulas
        self.simulated = simulated
        self.states = states
        self.hits = hits
    }

    /// Every key it has to show, the formulas' first: then a simulated thing's `place`, its `depth` where it is
    /// simulated in depth, its `velocity` and its states.
    public var keys: [String] {
        guard simulated else { return formulas }
        return formulas + (deep ? ["place", "depth", "velocity"] : Scene.simulatedKeys) + states
    }

    /// True for a thing with nothing of its own to show: no formula and no simulation. Its acts still answer a run.
    public var isEmpty: Bool { formulas.isEmpty && !simulated }
}

/// What one call of the load's sweep kept of a thing with a `frame` formula: the frames it was posed at, ascending and
/// the first the call's first frame, and at each its whole pose in its group's space with its time at rest as
/// `Scene.posed` gave it (nil where it was not in the frame) and that time at rest as a landing in its own time,
/// `ownTime − since`. Between two of its frames nothing it depends on stirs, so the pose stands.
struct SweptRun {
    typealias Entry = (pose: (Scene.Pose, Double?)?, landing: Double?)
    var frames: [Int] = []
    var entries: [Entry] = []

    mutating func append(_ frame: Int, _ entry: Entry) {
        frames.append(frame)
        entries.append(entry)
    }

    mutating func append(_ other: SweptRun) {
        frames += other.frames
        entries += other.entries
    }

    /// The entry standing at frame `k`, the last at or before it, and whether it was posed at `k` itself.
    func entry(at k: Int) -> (entry: Entry, exact: Bool)? {
        var lo = 0, hi = frames.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if frames[mid] <= k { lo = mid + 1 } else { hi = mid }
        }
        guard lo > 0 else { return nil }
        return (entries[lo - 1], frames[lo - 1] == k)
    }
}

/// What one call of the load's sweep of the `frame` formulas kept, a run a thing: made whole by the call and never
/// changed after, so its frames read it with no lock.
final class SweptSegment {
    let first: Int
    let runs: [Scene.Target: SweptRun]

    init(first: Int, runs: [Scene.Target: SweptRun]) {
        self.first = first
        self.runs = runs
    }
}

/// One frame of the load's sweep: its index, its draw order and the segment its poses are read from
/// (`Scene.sweptPose`). Kept so nothing is worked out again: the picture draws a swept frame from it (`Scene.pose`)
/// and a run reads it.
final class SweptFrame {
    let frame: Int
    /// The actors' indices in the order the frame draws them, nil where that is the array's order.
    let order: [Int]?
    let segment: SweptSegment

    init(frame: Int, order: [Int]?, segment: SweptSegment) {
        self.frame = frame
        self.order = order
        self.segment = segment
    }
}

/// The values a run shows of one swept pose.
struct SweptPose {
    let x: Double, y: Double, w: Double, h: Double, tilt: Double, alpha: Double
    /// What the formulas gave the keys beyond place, size, tilt and opacity.
    let framed: FrameValues

    init(_ p: Scene.Pose) {
        x = p.x; y = p.y; w = p.w; h = p.h; tilt = p.tilt; alpha = p.alpha; framed = p.framed
    }

    /// The value of a key: `at` and `size` points, `tilt` and `opacity` numbers, and any other what its formula
    /// gave, nil where it has none.
    func value(_ key: String) -> Bingo.Value? {
        switch key {
        case "at": return .point(x, y)
        case "size": return .point(w, h)
        case "tilt": return .number(tilt)
        case "opacity": return .number(alpha)
        default: return framed[key]
        }
    }
}

extension Scene {
    /// The keys a simulated thing shows beside its states: its place and velocity, in the frame's space.
    public static let simulatedKeys = ["place", "velocity"]

    /// The thing a run is asked of; nil for one the scene has none of.
    func target(_ thing: RunThing) -> Target? {
        switch thing {
        case .named(let name):
            return named[name]
        case .address(let address, let copy):
            let k = copy ?? 0
            if let n = actors.indices.first(where: { actors[$0].address == address && (actors[$0].copy?.index ?? 0) == k }) { return .shape(n) }
            if let i = groups.indices.first(where: { groups[$0].address == address && (groups[$0].copy?.index ?? 0) == k }) { return .group(i) }
            return nil
        }
    }

    /// What there is to show of `thing`; nil for a thing the scene does not have.
    public func runKeys(of thing: RunThing) -> RunKeys? {
        guard let x = target(thing) else { return nil }
        return runKeys(x)
    }

    /// What there is to show of the thing `x`.
    func runKeys(_ x: Target) -> RunKeys {
        let a = actor(x)
        let formulas = Scene.frameKeys.filter { a.frame[$0]?.isEmpty == false }
        guard let i = a.simulation else { return RunKeys(formulas: formulas, simulated: false, states: [], hits: []) }
        let states = simulation!.things[i].physics.state.keys.sorted()
        let rate = Double(physics.rate)
        let hits = (store?.last.hits ?? [:]).compactMap { pair, k -> RunHit? in
            guard pair.a == x || pair.b == x else { return nil }
            return RunHit(with: label(pair.a == x ? pair.b : pair.a), at: Double(k) / rate)
        }.sorted { ($0.at, $0.with) < ($1.at, $1.with) }
        var keys = RunKeys(formulas: formulas, simulated: true, states: states, hits: hits)
        keys.until = letGoTime(of: i)
        keys.deep = simulation!.things[i].physics.depth
        return keys
    }

    /// `thing`'s `key` at every frame of the scene: a `frame` key the thing takes as it stands in the space it is
    /// written in, and a simulated thing's `place`, `velocity` or a `state` name. A thing with a `frame` formula
    /// reads what the load's sweep kept, a simulated one what the bake keeps, and any other is posed by its acts;
    /// none is worked out a second time. A frame the sweep or the bake has not reached is nil. Nil for a thing the
    /// scene does not have, or a key it has no value for.
    public func run(of thing: RunThing, key: String) -> ValueRun? {
        guard let x = target(thing) else { return nil }
        return run(x, key: key)
    }

    /// The thing `x`'s `key` at every frame; nil for a key it has no value for.
    func run(_ x: Target, key: String) -> ValueRun? {
        let a = actor(x)
        let fps = env.fps
        let count = frames
        let times = (0..<count).map { Double($0) / fps }
        // A thing simulated in depth: how deep the bake has it, in the frame's px as its place is, and where its acts
        // stand it before its handover and from its `until` on.
        if key == "depth", let i = a.simulation, simulation!.things[i].physics.depth {
            return ValueRun(key: key, fps: fps, values: times.map { t in
                guard t <= bakedUntil + 1e-9 else { return nil }
                guard framePose(a, t) != nil else { return nil }
                return .number(depthNow(x, at: t))
            })
        }
        if Scene.frameKeys.contains(key) {
            guard Scene.frameKeys(group: a.shape == nil, kind: a.shape == nil ? nil : a.kind, depth: a.depthPart || a.inDepthUse).contains(key), key != "glow" || a.glow != nil else { return nil }
            // The sweep kept a key the formulas set, and the pose the formulas left; any other key is its acts'.
            if a.frame[key] != nil || (!a.frame.isEmpty && Scene.poseFrameKeys.contains(key)) {
                storeLock.lock()
                let rows = sweptFrames
                storeLock.unlock()
                let values = (0..<count).map { k -> Bingo.Value? in
                    guard k < rows.count, let p = sweptPose(rows[k], x, at: times[k], actor: a) ?? nil else { return nil }
                    return SweptPose(p.0).value(key)
                }
                return ValueRun(key: key, fps: fps, values: values)
            }
            // Posed by its acts: a simulated thing only as far as the bake has reached, past which its acts are not
            // where it is.
            let reached = a.simulation == nil ? Double.infinity : bakedUntil
            let values = FrameLetMemo.during(keepsFrames) {
                times.map { t -> Bingo.Value? in
                    guard t <= reached + 1e-9, let p = pose(a, t)?.0 else { return nil }
                    return given(a, key: key, in: p, at: t)
                }
            }
            return ValueRun(key: key, fps: fps, values: values)
        }
        guard let i = a.simulation else { return nil }
        switch key {
        case "place":
            return ValueRun(key: key, fps: fps, values: times.map { t in
                guard t <= bakedUntil + 1e-9 else { return nil }
                // Let go, it is where its acts have it from where it lay.
                if letGo(i, at: t) { return framePose(a, t).map { .point($0.0.x, $0.0.y) } }
                return simulatedPlace(i, at: t).map { .point($0.x, $0.y) }
            })
        case "velocity":
            return ValueRun(key: key, fps: fps, values: times.map { t in
                guard t <= bakedUntil + 1e-9 else { return nil }
                return simulatedVelocity(i, at: t).map { .point($0.x, $0.y) }
            })
        default:
            guard simulation!.things[i].physics.state[key] != nil else { return nil }
            guard let s = store else { return ValueRun(key: key, fps: fps, values: Array(repeating: nil, count: count)) }
            return ValueRun(key: key, fps: fps, values: times.map { t in
                guard t <= bakedUntil + 1e-9 else { return nil }
                return s.stateValues(i, at: t, segment: { self.state(at: $0, in: s) })?[key]
            })
        }
    }

    /// The last moment the bake has worked out, without end once it is all worked out; before the first step while
    /// none is.
    var bakedUntil: Double {
        guard let simulation else { return .infinity }
        guard let s = store else { return -.infinity }
        if s.frontier >= simulation.last(through: until) { return .infinity }
        return Double(s.frontier) / simulation.rate
    }
}

extension Scene {
    /// The sweep's poses by thing, a value a swept frame, nil where the thing was not in the frame: what a test
    /// compares of two loads.
    func sweptPoseView() -> [Target: [SweptPose?]] {
        storeLock.lock()
        let rows = sweptFrames
        storeLock.unlock()
        var view: [Target: [SweptPose?]] = [:]
        for row in rows {
            let t = Double(row.frame) / env.fps
            for x in row.segment.runs.keys {
                view[x, default: []].append((sweptPose(row, x, at: t) ?? nil).map { SweptPose($0.0) })
            }
        }
        return view
    }

    /// A thing's pose at a swept frame `row`, whose exact time is `t`, and its time at rest, as the sweep kept it: nil
    /// where the thing has no `frame` formula, an inner nil where it was not in the frame. Posed at that frame, it is
    /// the pose as worked out; else the pose it was last posed at, its time at rest `ownTime − landing`.
    func sweptPose(_ row: SweptFrame, _ x: Target, at t: Double, actor given: Actor? = nil) -> (Pose, Double?)?? {
        guard let (e, exact) = row.segment.runs[x]?.entry(at: row.frame) else { return nil }
        guard let (p, since) = e.pose else { return .some(nil) }
        if exact || since == nil { return .some((p, since)) }
        guard let landing = e.landing else { return .some((p, nil)) }
        return .some((p, (given.map { ownTime($0, t) } ?? ownTime(actorAt(x), t)) - landing))
    }
}
