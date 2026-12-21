import Foundation

/// The stretches of a movie's time in which its picture may change, and the quiet spans between them.
///
/// A **stir** is a closed stretch of the movie's time in which something may change the picture: an act running,
/// a cut, a ground clearing, a cell lighting. Two times `a ≤ b` show the same picture, and the same layout, exactly
/// when no stir meets the closed stretch `[a, b]`; a time inside a stir shares its picture with no other time, and a
/// stir's two ends are its own, since an act's value at its ends may already differ from outside it. Every gap
/// between stirs is a **quiet span**, numbered by how many stirs lie wholly before it.
///
/// What is kept across a quiet span (a frame's picture, a layout) is only ever a shortcut to the frame drawn alone,
/// never a different picture, so the rules that find the stirs are conservative: a thing whose change in time cannot
/// be read off its acts stirs the whole movie, and then no two times share.
struct ChangeSpans {
    /// Every time its own span: what a scene holds until `init` has worked its spans out.
    static let unknown = ChangeSpans(stirs: [], whole: true)

    /// The stirs, merged where they touch or overlap and sorted; empty for a movie in which nothing changes.
    let stirs: [ClosedRange<Double>]
    /// True where something stirs the whole movie: no time shares a picture with another.
    let whole: Bool

    /// The stirs given, in any order, merged; a stretch with a bound that is not a number stirs the whole movie.
    init(stirs given: [ClosedRange<Double>], whole: Bool) {
        if whole || given.contains(where: { $0.lowerBound.isNaN || $0.upperBound.isNaN }) {
            self.stirs = []
            self.whole = true
            return
        }
        var merged: [ClosedRange<Double>] = []
        for s in given.sorted(by: { ($0.lowerBound, $0.upperBound) < ($1.lowerBound, $1.upperBound) }) {
            if let last = merged.last, s.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, s.upperBound)
            } else {
                merged.append(s)
            }
        }
        // A stir that covers every time leaves no quiet span.
        if merged.contains(where: { $0.lowerBound == -.infinity && $0.upperBound == .infinity }) {
            self.stirs = []
            self.whole = true
            return
        }
        self.stirs = merged
        self.whole = false
    }

    /// The quiet span `t` is in: the number of stirs wholly before it, or nil inside a stir or where `whole`.
    func span(at t: Double) -> Int? {
        guard !whole, !t.isNaN else { return nil }
        // The first stir whose upper bound is at or past `t`: every stir before it lies wholly before `t`.
        var lo = 0, hi = stirs.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if stirs[mid].upperBound < t { lo = mid + 1 } else { hi = mid }
        }
        if lo < stirs.count, stirs[lo].lowerBound <= t { return nil }
        return lo
    }

    /// Whether some time from `lo` to `hi` lies in a quiet span: at either end, or just past a stir that ends
    /// before `hi`, since the stirs are merged and the next begins strictly later.
    func quiet(from lo: Double, to hi: Double) -> Bool {
        guard !whole else { return false }
        return span(at: lo) != nil || span(at: hi) != nil || stirs.contains { $0.upperBound >= lo && $0.upperBound < hi }
    }

    /// For each frame `0 ..< count` at `fps`, the first frame of its span: a frame and the one before it share a
    /// span where both have one and it is the same. A frame inside a stir is its own.
    func frameKeys(fps: Double, count: Int) -> [Int] {
        guard count > 0 else { return [] }
        guard !whole, fps > 0 else { return Array(0..<count) }
        var keys = [Int](repeating: 0, count: count)
        var before = span(at: 0)
        for f in 1..<count {
            let now = span(at: Double(f) / fps)
            keys[f] = now != nil && now == before ? keys[f - 1] : f
            before = now
        }
        return keys
    }
}

extension Scene {
    /// A thing's own stirs in the movie's time: each act's stretch, taken out through the clocks above it, each end
    /// pushed one frame later in a style whose hand bends what moves. A path built by `op` stands where its operands'
    /// outlines are in the frame, so it stirs too wherever an operand, or a group above one, does. Nil where it stirs
    /// the whole movie: a `frame` formula that is not still, a simulation, a shape kind that moves while it stands,
    /// an echo, a move along another shape, or a clock above it whose times do not map back to the movie's.
    func stirs(of a: Actor) -> [ClosedRange<Double>]? {
        if let x = a.target, let kept = thingStirs, let s = kept[x] { return s }
        var memo: [Target: [ClosedRange<Double>]?] = [:]
        var path = Set<Target>()
        return stirs(of: a, memo: &memo, path: &path)
    }

    /// The stirs of art `a` laid on a mesh, as flat art in its part's space: its own acts' and formulas', and those of
    /// its operands and its clip, but not its use's, its parts' or the camera's, which carry the art where the surface
    /// goes and leave its outline as it is. Nil where its outline changes throughout.
    func flatArtStirs(of a: Actor) -> [ClosedRange<Double>]? {
        var memo: [Target: [ClosedRange<Double>]?] = [:]
        var path = Set<Target>()
        func walk(_ a: Actor, depth: Int) -> [ClosedRange<Double>]? {
            guard depth <= actors.count, var own = actStirs(of: a, memo: &memo, path: &path, asForm: false) else { return nil }
            for m in a.operands {
                guard let operand = walk(actors[m], depth: depth + 1) else { return nil }
                own += operand
            }
            if let c = a.clip {
                guard let clip = walk(actors[c], depth: depth + 1) else { return nil }
                own += clip
            }
            return own
        }
        return walk(a, depth: 0)
    }

    /// The stirs of a form's own acts and formulas, not its use's, its parts' or the camera's: what changes its
    /// shadow on its floor but for where its use's joints stand. Nil where it stirs throughout.
    func formOwnStirs(of a: Actor) -> [ClosedRange<Double>]? {
        var memo: [Target: [ClosedRange<Double>]?] = [:]
        var path = Set<Target>()
        return actStirs(of: a, memo: &memo, path: &path, asForm: false)
    }

    /// Every shape's and group's stirs (`stirs(of:)`), worked out once, each thing read many times by the things
    /// that read it sharing one walk.
    func workThingStirs() -> [Target: [ClosedRange<Double>]?] {
        var memo: [Target: [ClosedRange<Double>]?] = [:]
        var path = Set<Target>()
        // Each thing read through its array, and copied only where its stirs are still to be worked out.
        for k in 0 ..< groups.count + actors.count {
            let x: Target = k < groups.count ? .group(k) : .shape(k - groups.count)
            guard memo[x] == nil else { continue }
            let s = stirs(of: actor(x), memo: &memo, path: &path)
            // `updateValue`, since a subscript set to nil would take the key out rather than keep the whole movie.
            memo.updateValue(s, forKey: x)
        }
        return memo
    }

    /// `stirs(of:)`, each answer kept in `memo` by thing; `path` holds the things whose stirs are being worked out,
    /// so a thing met again on its own walk answers nil, the whole movie, and every walk ends.
    private func stirs(of a: Actor, memo: inout [Target: [ClosedRange<Double>]?], path: inout Set<Target>) -> [ClosedRange<Double>]? {
        guard let x = a.target else { return work(a, memo: &memo, path: &path) }
        if let kept = thingStirs, let s = kept[x] { return s }
        if let s = memo[x] { return s }
        guard path.insert(x).inserted else { return nil }
        let s = work(a, memo: &memo, path: &path)
        path.remove(x)
        memo.updateValue(s, forKey: x)
        return s
    }

    private func work(_ a: Actor, memo: inout [Target: [ClosedRange<Double>]?], path: inout Set<Target>) -> [ClosedRange<Double>]? {
        guard var own = actStirs(of: a, memo: &memo, path: &path) else { return nil }
        // The groups above the operands are mostly the same groups: each one's own stirs are worked out once for this
        // walk, which, under the same path and with every thing it reaches already kept in `memo`, is the answer
        // working it out again would give.
        var groupStirs: [Int: [ClosedRange<Double>]?] = [:]
        // The read refuses an operand built, however far down, from the path it builds, so this walk ends.
        for m in a.operands {
            guard let operand = stirs(of: actors[m], memo: &memo, path: &path) else { return nil }
            own += operand
            var up = actors[m].parent, steps = 0
            while let g = up, steps <= groups.count {
                let found: [ClosedRange<Double>]?
                if let known = groupStirs[g] {
                    found = known
                } else {
                    found = actStirs(of: groups[g], memo: &memo, path: &path)
                    groupStirs.updateValue(found, forKey: g)
                }
                guard let above = found else { return nil }
                own += above
                up = groups[g].parent
                steps += 1
            }
        }
        return own
    }

    /// A thing's stirs from its own acts alone, or nil where it stirs the whole movie.
    private func actStirs(of a: Actor, memo: inout [Target: [ClosedRange<Double>]?], path: inout Set<Target>, asForm: Bool = true) -> [ClosedRange<Double>]? {
        let push = env.style.drawing.wobble > 0 ? 1 / env.fps : 0
        var eased: [ClosedRange<Double>] = []
        var readsThings = false
        // Whether a formula reads this thing's own speed, which lasts a short step past each of its acts.
        var ownReach: Double?
        for chain in a.frame.values {
            // A still formula is passed over in place, so it is never copied.
            for k in chain.indices where !chain[k].still {
                let kept = chain[k]
                guard let own = formulaStirs(kept, of: a, push: push), let struck = strikeStirs(kept, push: push, own: a.target),
                      let sped = speedStirs(kept, within: a.target, push: push, memo: &memo, path: &path) else { return nil }
                eased += own + struck + sped.stirs
                if let reach = sped.own { ownReach = max(ownReach ?? 0, reach) }
                // A formula that reads `travel` changes where the use it rides with stirs, a group above it, as a
                // reader's does where the groups above it stir; a strike's line where the group it was struck in does.
                // A speed is taken into the reader's space, so it changes where the groups above the reader stir too.
                if kept.readsThings || kept.readsTravel || kept.readsStrikes || kept.readsSpeeds { readsThings = true }
            }
        }
        // A use in depth stirs where its reaches' and looks' formulas do: they turn its parts.
        if case .group(let u)? = a.target, let rig = useRigs[u] {
            for (_, kept) in rig.formulas where !kept.still {
                guard let own = formulaStirs(kept, of: a, push: push), let struck = strikeStirs(kept, push: push, own: nil),
                      let sped = speedStirs(kept, within: nil, push: push, memo: &memo, path: &path) else { return nil }
                eased += own + struck + sped.stirs
                if kept.readsThings || kept.readsStrikes || kept.readsSpeeds { readsThings = true }
            }
        }
        // A flat use held in a part of a use in depth stands at the part's joint: it stirs wherever its holder does.
        if case .group(let g)? = a.target, let h = heldFlat[g] {
            for u in formGroups(ofUse: h.use) {
                guard let s = stirs(of: groups[u], memo: &memo, path: &path) else { return nil }
                eased += s
            }
        }
        // A form stands where its use's joints put it, seen by the camera: it stirs wherever its use, any part of it,
        // a use it is held by or the camera does, whichever of them is above it.
        if asForm, case .shape(let n)? = a.target, let place = formPlaces[n] {
            for g in formGroups(ofUse: place.use) {
                guard let s = stirs(of: groups[g], memo: &memo, path: &path) else { return nil }
                eased += s
            }
            guard let seen = cameraStirs else { return nil }
            eased += seen
            // A mark laid on a mesh and a mesh grown from one stand where their host stands as drawn: they stir
            // wherever it does, a cage whose `frame.points` move it among them.
            if let host = place.over ?? place.root, host != n {
                guard let s = stirs(of: actors[host], memo: &memo, path: &path) else { return nil }
                eased += s
            }
            // A mesh pressed on its use's floor stands by where the floor is, and its art and the meshes grown from
            // it by how far it gives: it stirs wherever the floor does, and they wherever it does besides.
            if let top = pressHost(n), presses(top), let (_, floor) = pressFloor(ofUse: place.use) {
                guard let s = stirs(of: actors[floor], memo: &memo, path: &path) else { return nil }
                eased += s
                if top != n {
                    guard let own = stirs(of: actors[top], memo: &memo, path: &path) else { return nil }
                    eased += own
                }
            }
        }
        if readsThings {
            guard let read = readStirs(of: a, memo: &memo, path: &path) else { return nil }
            eased += read
        }
        if a.simulation != nil { return nil }
        if a.shape?.moves == true { return nil }
        if a.echo != nil { return nil }
        if a.moves.contains(where: { if case .shape = $0.along { return true } else { return false } }) { return nil }
        // Every clock it runs under: a group's own clock runs what is inside it, never the group itself.
        var up = a.parent, steps = 0
        while let i = up, steps <= groups.count {
            if let c = groups[i].clock {
                guard c.formula == nil, c.speed != 0, c.mode == .once || c.mode == .hold else { return nil }
            }
            up = groups[i].parent
            steps += 1
        }
        var acts = Scene.actList(a)
        guard !acts.isEmpty else { return eased }
        // An appearance draws nothing until `dur · 0.3` past its `at`, as nothing is drawn before it: its picture first
        // changes there. It is always the first act `actList` gives.
        if case .appear(let e) = a.enter, acts[0].name == "appear" {
            let a0 = acts[0]
            acts[0] = SceneSchedule.Act(name: a0.name, move: a0.move, address: a0.address, start: e.at + e.dur * 0.3, end: a0.end, dark: a0.dark, named: a0.named, state: a0.state)
        }
        let map = timeMap(above: a.parent)
        if map.formula { return nil }
        return eased + acts.map { act in
            let m = map.map.map { Scene.mapped(act, $0) } ?? act
            let lo = min(m.start, m.end), hi = max(m.start, m.end)
            return lo...(hi + push + (ownReach ?? 0))
        }
    }

    /// The stirs of what one formula of `a` reads beside other things, or nil where it stirs the whole movie: a
    /// formula that reads the clock stirs the whole movie; one that reads params its use's gos ease, while each of
    /// those gos runs, each end `push` later; a param a `with` formula gives, or one with no track, the whole movie.
    /// What a thing's stirs and a value's stamp both read, so the two cannot drift.
    func formulaStirs(_ kept: Bingo.Kept, of a: Actor, push: Double) -> [ClosedRange<Double>]? {
        var eased: [ClosedRange<Double>] = []
        if kept.readsClock {
            // A behavior's `during` window holds its `t`: a link of a thing under no clock that reads the clock
            // through `t` alone changes inside its window and nowhere else.
            guard let w = kept.window, w.upperBound.isFinite, !kept.readsClockedCall, !a.underClock else { return nil }
            eased.append(w.lowerBound...(w.upperBound + push))
        }
        if kept.params.isEmpty { return eased }
        guard let use = a.paramUse, let tracks = paramTracks[use] else { return nil }
        for p in kept.params {
            guard let track = tracks[p], track.formula == nil else { return nil }
            eased += track.segments.map { $0.scene.lowerBound...($0.scene.upperBound + push) }
        }
        return eased
    }

    /// The stirs of what `kept`'s speed readers give, `vel`, `stretch`, `accel`, `carry` and `rolled`, or nil where
    /// they stir the whole movie: wherever each thing it names, or a group above that thing, stirs, each stretch
    /// longer by how far back the reader reads (`Scene.speedReach`), and `push` longer than that. A simulated thing's
    /// speed is the bake's, at any step, so it stirs the whole movie; so does a name that cannot be resolved. A
    /// formula of the thing `within` that reads that thing's own speed reads its acts', which are being worked out:
    /// `own` is the longest such reach, the groups above it are counted here, and its own acts' stretches are the
    /// caller's to lengthen by it. A reader given no name reads `within`, else `own`, the thing the formula is on.
    func speedStirs(_ kept: Bingo.Kept, within: Target?, own on: Target? = nil, push: Double, memo: inout [Target: [ClosedRange<Double>]?], path: inout Set<Target>) -> (stirs: [ClosedRange<Double>], own: Double?)? {
        guard kept.readsSpeeds else { return ([], nil) }
        var ownReach: Double?
        var eased: [ClosedRange<Double>] = []
        for r in kept.reads() where Bingo.speedReaders.contains(r.what) {
            guard let targets = try? reached(r, for: kept, own: within ?? on) else { return nil }
            let reach = Scene.speedReach(r.what)
            for y in targets {
                let a = actor(y)
                if a.simulation != nil { return nil }
                if y == within {
                    ownReach = max(ownReach ?? 0, reach)
                } else {
                    guard let own = stirs(of: a, memo: &memo, path: &path) else { return nil }
                    eased += own.map { $0.lowerBound...($0.upperBound + reach) }
                }
                var up = a.parent, steps = 0
                while let g = up, steps <= groups.count {
                    guard let above = stirs(of: groups[g], memo: &memo, path: &path) else { return nil }
                    eased += above.map { $0.lowerBound...($0.upperBound + reach) }
                    up = groups[g].parent
                    steps += 1
                }
            }
        }
        return (eased.map { $0.lowerBound...($0.upperBound + push) }, ownReach)
    }

    /// The stirs of the other things `a`'s formulas read, or nil where they stir the whole movie: where each thing
    /// it reads, a group above that thing or a group above the reader stirs, since a reader answers in the reader's
    /// group's space from the read thing's pose in the frame.
    func readStirs(of a: Actor, memo: inout [Target: [ClosedRange<Double>]?], path: inout Set<Target>) -> [ClosedRange<Double>]? {
        guard let x = a.target else { return nil }
        var eased: [ClosedRange<Double>] = []
        func above(_ start: Int?) -> Bool {
            var up = start, steps = 0
            while let g = up, steps <= groups.count {
                guard let s = stirs(of: groups[g], memo: &memo, path: &path) else { return false }
                eased += s
                up = groups[g].parent
                steps += 1
            }
            return true
        }
        guard above(a.parent) else { return nil }
        var seen = Set<Target>()
        for y in frameReadEdges[x] ?? [] where seen.insert(y).inserted {
            guard let s = stirs(of: actor(y), memo: &memo, path: &path) else { return nil }
            eased += s
            guard above(actor(y).parent) else { return nil }
        }
        return eased
    }

    /// The table a value's stamp is read from (`valueSpans`, `letSpans`), made once every thing's stirs are known:
    /// for each formula of each framed thing that is not still and reads no clock, its stirs as `formulaStirs` and
    /// `readStirs` give them, with no push, since the frame a bending hand adds is the picture's and no value's; and
    /// for each `let` kept for a moment that a use's formulas read, the stirs of the params it reads. A formula under
    /// a clock stirs the whole movie. A formula with no stirs has no entry. One whose stirs leave no quiet span
    /// between the movie's start and its last frame is each moment's own, and such a `let` has no entry: nothing in
    /// the movie would be kept by them, and each would be asked at every frame.
    func makeValueSpans() -> (values: [ValueKey: ChangeSpans], lets: [LetSpansKey: [Bingo.Symbol: ChangeSpans]]) {
        var values: [ValueKey: ChangeSpans] = [:]
        var lets: [LetSpansKey: [Bingo.Symbol: ChangeSpans]] = [:]
        let last = max(until, Double(max(frames - 1, 0)) / env.fps)
        var memo: [Target: [ClosedRange<Double>]?] = [:]
        var path = Set<Target>()
        // Each thing read through its array, and copied only where it has formulas.
        for j in 0 ..< groups.count + actors.count {
            let x: Target = j < groups.count ? .group(j) : .shape(j - groups.count)
            guard framed(x) else { continue }
            let a = actor(x)
            var read: [ClosedRange<Double>]??
            for (key, chain) in a.frame {
                guard let keyIndex = Scene.frameKeyPlaces[key] else { continue }
                for (k, kept) in chain.enumerated() where !kept.still && !kept.readsClock {
                    var stirs = a.underClock ? nil : formulaStirs(kept, of: a, push: 0)
                    if stirs != nil { stirs = strikeStirs(kept, push: 0, own: x).map { stirs! + $0 } }
                    if stirs != nil { stirs = speedStirs(kept, within: nil, own: x, push: 0, memo: &memo, path: &path).map { stirs! + $0.stirs } }
                    if stirs != nil, kept.readsThings || kept.readsTravel || kept.readsStrikes || kept.readsSpeeds {
                        if read == nil { read = .some(readStirs(of: a, memo: &memo, path: &path)) }
                        stirs = read!.map { stirs! + $0 }
                    }
                    var spans = ChangeSpans(stirs: stirs ?? [], whole: stirs == nil)
                    if !spans.stirs.isEmpty, !spans.quiet(from: 0, to: last) { spans = ChangeSpans(stirs: [], whole: true) }
                    if spans.whole || !spans.stirs.isEmpty { values[ValueKey(thing: x, key: keyIndex, link: k)] = spans }
                }
            }
            guard let use = a.paramUse, let tracks = paramTracks[use] else { continue }
            for chain in a.frame.values {
                for kept in chain where !kept.params.isEmpty {
                    guard let token = kept.scope.frameLets else { continue }
                    let slot = LetSpansKey(lets: ObjectIdentifier(token), use: use)
                    guard lets[slot] == nil else { continue }
                    var table: [Bingo.Symbol: ChangeSpans] = [:]
                    for name in token.names {
                        // Only a `let` whose value hangs on nothing but the use's moving params is kept past a pass.
                        guard let inputs = kept.scope.program.inputs(ofLet: name.text),
                              !inputs.clock, !inputs.things, !inputs.strikes, !inputs.speeds, !inputs.moment, !inputs.later, !inputs.pose, !inputs.place, !inputs.travel, !inputs.copy else { continue }
                        var stirs: [ClosedRange<Double>]? = []
                        for p in inputs.params {
                            guard let track = tracks[p], track.formula == nil else { stirs = nil; break }
                            stirs! += track.segments.map(\.scene)
                        }
                        guard let stirs else { continue }
                        let spans = ChangeSpans(stirs: stirs, whole: false)
                        guard spans.stirs.isEmpty || spans.quiet(from: 0, to: last) else { continue }
                        table[name] = spans
                    }
                    lets[slot] = table
                }
            }
        }
        return (values, lets)
    }

    /// The scene's stirs: every shape's and group's own, hidden or not (a hidden shape still clips or traces another),
    /// and the scene's own: each shot's cut, a ground clearing and a cell's light.
    func makeChangeSpans() -> ChangeSpans {
        var all: [ClosedRange<Double>] = []
        // Each thing's stirs read by its place, kept where the load kept them, so no actor is copied out.
        func own(_ x: Target) -> [ClosedRange<Double>]? {
            if let kept = thingStirs, let s = kept[x] { return s }
            return stirs(of: actor(x))
        }
        for x in groups.indices.lazy.map(Target.group) + actors.indices.lazy.map(Target.shape) {
            guard let s = own(x) else { return ChangeSpans(stirs: [], whole: true) }
            all.append(contentsOf: s)
        }
        // A camera that moves changes the whole picture while it does.
        guard let seen = cameraStirs else { return ChangeSpans(stirs: [], whole: true) }
        all += seen
        if let shots = env.shots {
            // A cut changes the ground, the card, the split's half and which things are drawn.
            for s in shots.shots { all.append(s.start...s.start) }
        }
        if let clearAt { all.append(clearAt...(clearAt + env.style.motion.clear)) }
        for n in actors.indices {
            guard let k = actors[n].tuck, k.light else { continue }
            let arrive = k.at + actors[n].index * k.stagger + k.dur
            all.append((arrive - 0.12)...arrive)
        }
        if let allIn { all.append(allIn...(allIn + Scene.glow)) }
        return ChangeSpans(stirs: all, whole: false)
    }
}
