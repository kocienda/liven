import Foundation

extension Bingo {
    /// What a formula or a `let` reads in all, itself and through every `let` it reads and `fn` it calls: one value,
    /// read off the one pair of sets a `Program.Reach` holds, so a kept formula and a `let` are asked the same
    /// questions by the same code. Each field is one input a value may hang on; a value with none of them is the
    /// same at every time, for every copy and whatever stands around it.
    struct Inputs: Equatable {
        /// It reads `t`, or calls one of `Bingo.timed`: a reader of a thing, of an outline or of a pair, `vel`, or a
        /// moment, by its name, a file's own `fn` of an outline reader's name among them.
        /// A use's `travel` is read as `t` is: it moves in time, so what reads it is never still.
        var timed = false
        /// It reads the clock: `t`, or a call of `Bingo.clocked`. Such a value may change at any time.
        var clock = false
        /// It calls one of `Bingo.clocked`: it reads the clock otherwise than through `t`, so holding its `t` does
        /// not hold it (a behavior's `during` window bounds only a formula that reads the clock through `t` alone).
        var clockedCall = false
        /// The params of its use that move in time which it reads as `$name`; by name, the `$` dropped.
        var params: Set<String> = []
        /// It reads another thing's pose: a call of the five readers, or of an outline reader the program does not
        /// define itself.
        var things = false
        /// It calls `impact` or `squash`, which the program does not define itself: how a thing was struck, which
        /// changes from a strike until its give has eased away.
        var strikes = false
        /// It calls `vel`, `stretch`, `accel`, `carry` or `rolled`, which the program does not define itself, named or
        /// given no name: how fast a thing moves, which
        /// changes while that thing moves and a short step after.
        var speeds = false
        /// It calls a name of `readerNames`, each of which `Kept.reads()` gives a call for.
        var readers = false
        /// It reads `pose`.
        var pose = false
        /// It reads its thing's `place`; a file's own `let place` is that `let`, not the thing's place.
        var place = false
        /// It reads `travel`, the travel of the use on a route its thing is in; a file's own `let travel` is that
        /// `let`. Such a value changes where that use stirs.
        var travel = false
        /// It calls `route_at` or `route_heading`, which read a route off the scene.
        var routes = false
        /// The lists it reads by name, each the first value of a list function the program does not define itself.
        var lists: Set<String> = []
        /// It reads the copy it is of: `i` or `n`, or a call of `spread`, `stagger` or `grid` the program does not
        /// define itself.
        var copy = false
        /// It calls `ago` or `at_time`.
        var moment = false
        /// It calls `material`, `jaunt`, `hang` or `trip_time`, which the program does not define itself: a number of a thing's
        /// material or its jaunt, the one the formula is on where it names none, so its value is that thing's own and
        /// never shared with another's.
        var material = false
        /// Its value at a moment may hang on the simulation after it (`Program.walkedLater`). Set by whoever makes
        /// the inputs, since it is read off the bodies and not off their names.
        var later = false

        /// Whether the value hangs on nothing but the `pose` and the `place` it is given, the lists it reads and the
        /// copy it is of: it reads no time, no other thing, no other moment and no moving param.
        var still: Bool { !timed && params.isEmpty }

        /// Whether the value hangs on the time it is given and nothing else: it reads `t`, and no other thing, moment,
        /// speed, strike, route, travel, moving param, `pose`, `place`, copy, material or jaunt, itself or through what
        /// it reaches. Its scope's lists and light are the scope's own, so every holder of one kept formula (one
        /// `Kept.id`) gives it one value at one time (`FrameLetMemo.alone`).
        var timeAlone: Bool {
            clock && !clockedCall && !things && !strikes && !speeds && !readers && !pose && !place && !travel && !routes
                && params.isEmpty && !copy && !moment && !material && !later
        }

        /// Whether the value hangs on nothing at all: it reads no time, no clock, no moving param, no other thing,
        /// moment, speed, strike, route or `travel`, no `pose` and no `place`, and neither its material nor its jaunt,
        /// itself or through what it reaches. What else it may read, its scope's lists, beats, light and copy, is fixed
        /// in the scope it is kept with, so it gives one value wherever and whenever it is read (`Kept.folded`).
        var readsNothing: Bool {
            still && !clock && !clockedCall && !things && !strikes && !speeds && !readers && !pose && !place && !travel
                && !routes && !moment && !material && !later
        }

        init() {}

        /// The inputs `reach` holds, of a formula or a definition of `program`. `later` is left false.
        init(reach: Program.Reach, program: Program) {
            timed = reach.names.contains("t") || !reach.calls.isDisjoint(with: Bingo.timed)
                || (program.lets["travel"] == nil && reach.names.contains("travel"))
            travel = program.lets["travel"] == nil && reach.names.contains("travel")
            routes = !reach.calls.isDisjoint(with: Bingo.routeReaders)
            clockedCall = !reach.calls.isDisjoint(with: Bingo.clocked)
            clock = reach.names.contains("t") || clockedCall
            things = Inputs.callsThings(reach.calls, program: program)
            strikes = reach.calls.contains { Bingo.strikeReaders.contains($0) && program.functions[$0] == nil }
            speeds = reach.calls.contains { Bingo.speedReaders.contains($0) && program.functions[$0] == nil }
            for s in reach.names where s.hasPrefix("$") { params.insert(String(s.dropFirst())) }
            pose = reach.names.contains("pose")
            place = program.lets["place"] == nil && reach.names.contains("place")
            moment = reach.calls.contains("ago") || reach.calls.contains("at_time")
            material = ["material", "jaunt", "hang", "trip_time"].contains { reach.calls.contains($0) && program.functions[$0] == nil }
            readers = !reach.calls.isDisjoint(with: Inputs.readerNames)
            copy = reach.names.contains("i") || reach.names.contains("n")
                || reach.calls.contains { Inputs.copyCalls.contains($0) && program.functions[$0] == nil }
            lists = reach.lists.filter { program.lets[$0] == nil }
        }

        /// Whether the bodies must be walked to say `later`: only a call of `hit` the file does not define, or a
        /// moment, can make a value read later, and a still value calls neither.
        func mayReadLater(_ reach: Program.Reach, program: Program) -> Bool {
            !still && (moment || (reach.calls.contains("hit") && program.functions["hit"] == nil))
        }

        /// Whether `calls` hold a reader of another thing's pose: one of the five readers, or an outline reader
        /// `program` does not define itself.
        static func callsThings(_ calls: Set<String>, program: Program) -> Bool {
            !calls.isDisjoint(with: Bingo.readers) || !calls.isDisjoint(with: Bingo.jointReaders) || calls.contains { Bingo.outlineReaders.contains($0) && program.functions[$0] == nil }
        }

        /// Every name `Kept.reads()` gives a call for: the readers of a pose, of an outline and of a pair, and `vel`.
        static let readerNames = Bingo.readers.union(Bingo.outlineReaders).union(Bingo.pairReaders).union(Bingo.jointReaders).union(Bingo.velReaders).union(Bingo.strikeReaders)

        /// The functions that read the copy.
        static let copyCalls: Set<String> = ["spread", "stagger", "grid"]
    }
}

/// What each formula of a family of programs reads, worked out once for the family: the programs share one table of
/// reaches (the same definitions by name, each reaching the same names and calls), so a formula's `reach(of:)`, and
/// every input read off it but `later`, is the same in each. A member's uses filled from one template with the same
/// params left moving are such a family, so a formula of the member is joined once and not once a use. Kept by the
/// expression, which the memo holds so its identifier is given to no other; safe on any thread.
final class InputsMemo: @unchecked Sendable {
    private let lock = NSLock()
    private var known: [ObjectIdentifier: (expression: Bingo.Expression, inputs: Bingo.Inputs, mayReadLater: Bool)] = [:]
    private var keepables: [Bingo.Program.KeepableKey: Bingo.Program.Keepable] = [:]

    /// What the family keeps for a scope of `key`'s beats and frame (`Program.keepableNames`): from the memo, or
    /// `make` the first time. The walks read the definitions' shapes alone, which every program of the family shares,
    /// a hole filled by a number being a number to them whatever its value.
    func keepable(_ key: Bingo.Program.KeepableKey, make: () -> Bingo.Program.Keepable) -> Bingo.Program.Keepable {
        lock.lock()
        if let hit = keepables[key] {
            lock.unlock()
            return hit
        }
        lock.unlock()
        let made = make()
        lock.lock()
        keepables[key] = made
        lock.unlock()
        return made
    }

    /// `e`'s inputs, less `later`, and whether `later` must be walked: from the memo, or `make` the first time.
    func answer(_ e: Bingo.Expression, make: () -> (Bingo.Inputs, Bool)) -> (inputs: Bingo.Inputs, mayReadLater: Bool) {
        let id = ObjectIdentifier(e)
        lock.lock()
        if let hit = known[id] {
            lock.unlock()
            return (hit.inputs, hit.mayReadLater)
        }
        lock.unlock()
        let (inputs, may) = make()
        lock.lock()
        known[id] = (e, inputs, may)
        lock.unlock()
        return (inputs, may)
    }
}

/// A template's memos of inputs, one for each set of holes its programs fill with numbers: every program filled with
/// the same set shares one table of reaches, the template's less those holes.
final class InputsFamilies: @unchecked Sendable {
    private let lock = NSLock()
    private var memos: [Set<String>: InputsMemo] = [:]

    func memo(for gone: Set<String>) -> InputsMemo {
        lock.lock()
        defer { lock.unlock() }
        if let known = memos[gone] { return known }
        let made = InputsMemo()
        memos[gone] = made
        return made
    }
}

extension Bingo.Program {
    /// The lists `e` reads by name, in its own text: the first value of each call of a list function the program
    /// does not define itself, where it is a bare name. A `let` among them stands for the list its body names, which
    /// its own reach holds.
    func listNames(in e: Bingo.Expression, into out: inout Set<String>) {
        _ = e.contains { x in
            if case .call(let f, let args) = x.kind, Bingo.listFunctions.contains(f.name), functions[f.name] == nil,
               let first = args.first, case .name(let s) = first.kind {
                out.insert(s.text)
            }
            return false
        }
    }

    /// Whether `e`'s value at a moment may hang on the simulation after it: it reads `hit`, when two things first
    /// touch in the whole scene, or works something out as of a moment that may be later than its own, with
    /// `at_time` or an `ago` whose seconds are not a plain number of 0 or more; itself or through a `let` or `fn` it
    /// reads. A walk of `e` and every definition it reaches.
    func walkedLater(_ e: Bingo.Expression) -> Bool {
        let ownHit = functions["hit"] != nil
        var seen = Set<String>()
        func later(_ e: Bingo.Expression) -> Bool {
            let found = e.contains { x in
                switch x.kind {
                case .call(let f, _): return f.name == "hit" && !ownHit
                case .moment(back: false, _, _): return true
                case .moment(back: true, let when, _):
                    if case .number(let s) = when.kind, s >= 0 { return false }
                    return true
                default: return false
                }
            }
            if found { return true }
            var names = Set<String>(), calls = Set<String>()
            e.references(names: &names, calls: &calls)
            for s in names where lets[s] != nil && seen.insert("let " + s).inserted {
                if later(lets[s]!.body) { return true }
            }
            for f in calls where functions[f] != nil && seen.insert("fn " + f).inserted {
                if later(functions[f]!.body) { return true }
            }
            return false
        }
        return later(e)
    }

    /// What `e` reads in all, a formula read in this program: its reach's inputs, with `later` walked where it may
    /// hold.
    func inputs(of e: Bingo.Expression) -> Bingo.Inputs {
        guard let memo = inputsMemo else {
            let reach = reach(of: e)
            var inputs = Bingo.Inputs(reach: reach, program: self)
            if inputs.mayReadLater(reach, program: self) { inputs.later = walkedLater(e) }
            return inputs
        }
        let known = memo.answer(e) {
            let reach = reach(of: e)
            let inputs = Bingo.Inputs(reach: reach, program: self)
            return (inputs, inputs.mayReadLater(reach, program: self))
        }
        var inputs = known.inputs
        // Whether it reads later is the bodies', which a hole filled by a number may change: walked for this program.
        if known.mayReadLater { inputs.later = walkedLater(e) }
        return inputs
    }

    /// What the `let` called `name` reads in all, itself and through every definition it reaches: from the table
    /// where the program has one, else worked out as the program stands. Nil for a name that is no `let`.
    func inputs(ofLet name: String) -> Bingo.Inputs? {
        if let known = letInputs?[name] { return known }
        guard let l = lets[name] else { return nil }
        return inputs(of: l.body)
    }

    /// Makes the table of each `let`'s inputs from `reaches`, which holds each `let`'s reach.
    mutating func keepInputs() {
        guard let reaches else { return }
        var table: [String: Bingo.Inputs] = Dictionary(minimumCapacity: lets.count)
        for (name, l) in lets {
            guard let reach = reaches.lets[name] else { continue }
            var inputs = Bingo.Inputs(reach: reach, program: self)
            if inputs.mayReadLater(reach, program: self) { inputs.later = walkedLater(l.body) }
            table[name] = inputs
        }
        letInputs = table
    }

    /// Carries `template`'s table of inputs to this program, which is `template` with the bare holes `gone` (each
    /// with its `$`) filled by numbers, which hold no name: each `let`'s inputs less those params, and `later` walked
    /// again where a moment's time may have been a hole and is now a number.
    mutating func carryInputs(from template: Bingo.Program, less gone: Set<String>) {
        guard var table = template.letInputs else { return }
        if !gone.isEmpty {
            let params = Set(gone.map { String($0.dropFirst()) })
            for (name, inputs) in table where !inputs.params.isDisjoint(with: params) || inputs.later {
                var inputs = inputs
                inputs.params.subtract(params)
                if inputs.later, let l = lets[name] { inputs.later = !inputs.still && walkedLater(l.body) }
                table[name] = inputs
            }
        }
        letInputs = table
    }
}
