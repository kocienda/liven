import Foundation
import LivenEngine

extension Bingo.Program {
    /// The names a `let` must not read to be kept: what a step formula, an `each` or a frame gives a scope beside the
    /// file's `let`s, any of which stands in for a `let` of that name where it is given.
    static let unkeptNames: Set<String> = Physics.stepNames.union(["t", "pose", "i", "n"])

    /// The names of the `let`s whose value cannot differ between two reads in one scope: each reads, itself and
    /// through every `let` it reads and `fn` it calls, nothing but its `fn`s' parameters and `sum`s' indices, other
    /// such `let`s, the beats in `beats`, `pi`, and the frame's size where `frame` says the scope has one; and calls
    /// no reader, no moment and none of `spread`, `stagger` and `grid`, which read the copy. A list function it may
    /// call, of a list read by its name: a scope's lists are fixed when it is made, as its beats are. Each name comes
    /// after every kept `let` its body reads, so they can be worked out in order.
    func keepable(beats: Set<String>, frame: Bool) -> [String] {
        keepableWalk(beats: beats, frame: frame, time: false).lets
    }

    /// The beats and frame a scope's kept names are worked out for.
    struct KeepableKey: Hashable {
        let beats: Set<String>
        let frame: Bool
    }

    /// What a scope keeps: `keepable`'s `let`s, `frameKeepable`'s and `keepableFunctions`' names.
    struct Keepable {
        let lets: [String]
        let frameLets: Set<String>
        let fns: Set<String>
    }

    /// `keepable`, `frameKeepable` and `keepableFunctions` for one scope, each walk made once: from the family's memo
    /// where the program has one (`inputsMemo`), so the uses of a member filled alike walk its block once and not
    /// once a use, else walked here.
    func keepableNames(beats: Set<String>, frame: Bool) -> Keepable {
        func make() -> Keepable {
            let kept = keepableWalk(beats: beats, frame: frame, time: false)
            let timed = keepableWalk(beats: beats, frame: frame, time: true)
            return Keepable(lets: kept.lets,
                            frameLets: Set(timed.lets).subtracting(kept.lets),
                            fns: weighty(kept.fns))
        }
        guard let memo = inputsMemo else { return make() }
        return memo.keepable(KeepableKey(beats: beats, frame: frame), make: make)
    }

    /// `names`, kept `let`s in `keepable`'s order, as waves to work out across the cores: a `let` stands one wave
    /// past the last of the kept `let`s before it in `names` that it reaches (`reaches`), each wave in `names`'
    /// order. So it finds in the table every kept `let` one thread in order would have found there; one after it,
    /// which one thread would have worked out where it is read, it may find there too, and its value is the same.
    /// Nil where there are no reaches, or where every wave holds one `let`, which gains nothing.
    func keptWaves(_ names: [String]) -> [[String]]? {
        guard let reaches, names.count > 1 else { return nil }
        var level: [String: Int] = [:]
        for name in names {
            let reached = reaches.lets[name]?.names ?? []
            level[name] = 1 + reached.reduce(-1) { most, other in
                other != name ? max(most, level[other] ?? -1) : most
            }
        }
        let count = (level.values.max() ?? 0) + 1
        guard count < names.count else { return nil }
        var waves = [[String]](repeating: [], count: count)
        for name in names { waves[level[name]!].append(name) }
        return waves
    }

    /// The `fn`s whose value for the same numbers cannot differ between two calls in one scope, each reading what a
    /// kept `let` may, and each large enough, itself and through the `fn`s it calls, that keeping an answer costs
    /// less than working it out again (`callWeight` nodes or more): a call of one with numbers is worked out once
    /// for the scopes that share a kept table (`KeptToken.call`).
    func keepableFunctions(beats: Set<String>, frame: Bool) -> Set<String> {
        weighty(keepableWalk(beats: beats, frame: frame, time: false).fns)
    }

    /// Those of `kept`, `fn`s, large enough, themselves and through the `fn`s they call, to keep (`callWeight`).
    private func weighty(_ kept: Set<String>) -> Set<String> {
        var sizes: [String: Int] = [:]
        var busy: Set<String> = []
        func size(fn name: String) -> Int {
            if let s = sizes[name] { return s }
            guard let f = functions[name], !busy.contains(name) else { return 0 }
            busy.insert(name)
            let s = size(f.body)
            busy.remove(name)
            sizes[name] = s
            return s
        }
        func size(_ e: Bingo.Expression) -> Int {
            if Cores.stackLow() { return 100_000 }
            switch e.kind {
            case .number, .quoted, .local, .reserved, .name: return 1
            case .call(let callee, let args):
                return min(100_000, 1 + size(fn: callee.name) + args.reduce(0) { $0 + size($1) })
            case .moment(_, let a, let b), .point(let a, let b), .compare(_, let a, let b), .index(let a, let b):
                return 1 + size(a) + size(b)
            case .chain(let first, let links): return min(100_000, size(first) + links.reduce(0) { $0 + 1 + size($1.operand) })
            case .total(_, _, let count, let body), .gather(_, _, let count, let body):
                // A `sum` runs its body once a term: counted as eight, since the count is a formula.
                return min(100_000, 1 + size(count) + 8 * size(body))
            case .list(let parts): return 1 + parts.reduce(0) { $0 + size($1) }
            case .negate(let a): return 1 + size(a)
            case .choose(let c, let a, let b): return 1 + size(c) + size(a) + size(b)
            }
        }
        return kept.filter { size(fn: $0) >= Self.callWeight }
    }

    /// The least size of a `fn`, in nodes of its tree with those of the `fn`s it calls, whose calls are kept.
    static let callWeight = 40

    /// The names of the `let`s that may be kept for a use for one moment (`FrameLets`): each reads what a kept `let`
    /// may, and may read `t` besides, itself or through what it reads. A `let` `keepable` names is not among them,
    /// since it is kept for the whole movie; `pose`, `place`, `i`, `n`, a step's names, every reader and moment, and
    /// `spread`, `stagger` and `grid` stay refused, each read where it is used.
    func frameKeepable(beats: Set<String>, frame: Bool) -> Set<String> {
        Set(keepableWalk(beats: beats, frame: frame, time: true).lets).subtracting(keepable(beats: beats, frame: frame))
    }

    /// Whether a call of the built-in `f` with `args` reads a number of the thing its formula is on: `material('key')`,
    /// `jaunt()` and `trip_time`, whose value is that thing's own (`Bingo.Inputs.material`).
    static func readsOwnThing(_ f: String, _ args: [Bingo.Expression]) -> Bool {
        (f == "material" && args.count == 1) || (f == "jaunt" && args.isEmpty) || f == "trip_time"
    }

    /// `keepable`'s walk, admitting the bare name `t` where `time`.
    private func keepableWalk(beats: Set<String>, frame: Bool, time: Bool) -> (lets: [String], fns: Set<String>) {
        var order: [String] = []
        var lets: [String: Bool] = [:]
        var fns: [String: Bool] = [:]
        var busy: Set<String> = []

        func keeps(letNamed name: String) -> Bool {
            if let known = lets[name] { return known }
            guard let l = self.lets[name], !Self.unkeptNames.contains(name), !busy.contains("let " + name) else { return false }
            busy.insert("let " + name)
            let ok = keeps(l.body, bound: [])
            busy.remove("let " + name)
            lets[name] = ok
            if ok { order.append(name) }
            return ok
        }

        func keeps(fnNamed name: String) -> Bool {
            if let known = fns[name] { return known }
            guard let f = functions[name], !busy.contains("fn " + name) else { return false }
            busy.insert("fn " + name)
            let ok = keeps(f.body, bound: Set(f.params))
            busy.remove("fn " + name)
            fns[name] = ok
            return ok
        }

        /// Whether `e` is written as a list argument, which `Context.list(_:)` reads rather than works out: a name
        /// bound to no parameter that is no `let` of the program, a list's own, checked when it is worked out; a
        /// `let` whose body is a list argument; or `column(rows, 'field')` of a list argument.
        func listArgument(_ e: Bingo.Expression, bound: Set<String>) -> Bool {
            switch e.kind {
            case .name(let symbol), .local(_, let symbol):
                let s = symbol.text
                if bound.contains(s) || symbol.hole { return false }
                guard let l = self.lets[s] else { return true }
                guard !busy.contains("list " + s) else { return false }
                busy.insert("list " + s)
                defer { busy.remove("list " + s) }
                return listArgument(l.body, bound: [])
            case .call(let callee, let args):
                guard callee.name == "column", functions["column"] == nil, args.count == 2, case .quoted = args[1].kind else { return false }
                return listArgument(args[0], bound: bound)
            default:
                return false
            }
        }

        func keeps(_ e: Bingo.Expression, bound: Set<String>) -> Bool {
            if Cores.stackLow() { return false }
            switch e.kind {
            case .number, .quoted:
                return true
            case .local:
                // A `fn`'s parameter or a `sum`'s index: bound where it is read.
                return true
            case .reserved(let r):
                // No `let` takes such a name, so a bare `t` is the moment's time.
                return (time && r == .t) || beats.contains(r.text) || r == .pi || (frame && (r == .frameW || r == .frameH))
                    // A scope's light, its own or the manner's, is fixed for the load.
                    || r == .lightFrom || r == .lightAmount || r == .lightSky || r == .lightShine
            case .name(let symbol):
                let s = symbol.text
                if bound.contains(s) { return true }
                // A param a use moves in time is the frame's: never kept for the movie, kept for a moment as `t` is.
                if symbol.hole { return time }
                if self.lets[s] != nil { return keeps(letNamed: s) }
                return beats.contains(s)
            case .call(let callee, let args):
                let f = callee.name
                // A reader is reached before a file's `fn` of its name, as `Context.call` reaches it.
                if Bingo.readers.contains(f) || Bingo.jointReaders.contains(f) { return false }
                let fnKeeps: Bool
                if functions[f] != nil {
                    fnKeeps = keeps(fnNamed: f)
                } else if Bingo.listFunctions.contains(f) {
                    // A list is fixed for its scope, so what reads one keeps where its other values do; a list
                    // worked out keeps where its own formula does. `column` called for a value gives none.
                    guard f != "column", let first = args.first,
                          listArgument(first, bound: bound) || keeps(first, bound: bound) else { return false }
                    return args.dropFirst().allSatisfy { keeps($0, bound: bound) }
                } else if Bingo.outlineReaders.contains(f) || Bingo.pairReaders.contains(f) || Bingo.strikeReaders.contains(f) || ["vel", "world_vel", "stretch", "accel", "carry", "rolled", "hang", "spread", "stagger", "grid"].contains(f) {
                    return false
                } else if time, Self.readsOwnThing(f, args) {
                    // The thing the formula is on is no part of a moment's key, which is the scope's token, the name
                    // and the time: two things that share a token, two uses of one member or one behavior, would share
                    // the first one's material or jaunt.
                    return false
                } else {
                    fnKeeps = Bingo.functions[f] != nil
                }
                return fnKeeps && args.allSatisfy { keeps($0, bound: bound) }
            case .moment:
                return false
            case .total(let k, _, let count, let body), .gather(let k, _, let count, let body):
                return keeps(count, bound: bound) && keeps(body, bound: bound.union([k]))
            case .point(let a, let b), .compare(_, let a, let b):
                return keeps(a, bound: bound) && keeps(b, bound: bound)
            case .chain(let first, let links):
                return keeps(first, bound: bound) && links.allSatisfy { keeps($0.operand, bound: bound) }
            case .list(let parts):
                return parts.allSatisfy { keeps($0, bound: bound) }
            case .index(let v, let k):
                return keeps(v, bound: bound) && keeps(k, bound: bound)
            case .negate(let a):
                return keeps(a, bound: bound)
            case .choose(let c, let a, let b):
                return keeps(c, bound: bound) && keeps(a, bound: bound) && keeps(b, bound: bound)
            }
        }

        for name in self.lets.keys.sorted() { _ = keeps(letNamed: name) }
        for name in functions.keys.sorted() { _ = keeps(fnNamed: name) }
        return (order, Set(fns.filter(\.value).keys))
    }
}

extension Bingo.Scope {
    /// This scope with `kept` holding the value of each `let` `keepable` names, worked out once in order with no
    /// frame, no copy and no `missing`. A `let` that fails there is left out and worked out where it is read, so its
    /// refusal is the read's, in today's words. Where `flat`, the scope's flat program (`Bingo.Compiled`) is made
    /// first, from the program, beats, frame, lists and light alone, and each `let` is worked out through it, on the
    /// tree only where it yields; the values are the tree's either way.
    ///
    /// Where `cell` gives one for a `let`, the value is the cell's, worked out here only if no scope worked it out
    /// first: the cell is shared by every scope whose inputs to that `let` are the same (`Program.letReads`). The
    /// value is kept into the flat program as one worked out here is.
    ///
    /// With `workers` above 1, the `let`s are worked out in waves across the cores (`Program.keptWaves`): each wave
    /// the `let`s none of whose kept `let`s is in it or after it, so every one reads its kept `let`s from the table
    /// as one thread in order would, and the values are one thread's. A wave's values are kept into the flat program
    /// on this thread before the next wave starts, and `cell` is asked on this thread alone.
    func keepingLets(flat: Bool = false, workers: Int = 1, cell: ((String) -> CastMembers.KeptCell?)? = nil) -> Bingo.Scope {
        var out = self
        var base = self
        base.now = nil
        base.each = nil
        base.missing = nil
        base.kept = [:]
        let keepable = program.keepableNames(beats: Set(beats.keys), frame: frame != nil)
        let names = keepable.lets
        let frameNames = keepable.frameLets
        let frameLets = frameNames.isEmpty ? nil : FrameLets(names: Set(frameNames.map { Bingo.Symbol($0) }))
        let token = KeptToken(fns: Set(keepable.fns.map { Bingo.Symbol($0) }))
        var compiled: Bingo.Compiled? = nil
        if flat, !names.isEmpty {
            var shared = base
            shared.frameLets = frameLets
            compiled = token.compiling(shared)
        }
        func worked(_ name: String, in base: Bingo.Scope) -> () -> Bingo.Value? {
            { [compiled] in
                BingoProfile.timed("`let \(name)`", "") {
                    let symbol = Bingo.Symbol(name)
                    if let compiled, let v = compiled.work(symbol, Bingo.Context.Held(base)) { return v }
                    var context = Bingo.Context(scope: base, active: [.init(fn: false, name: symbol)])
                    return try? context.value(base.program.lets[name]!.body)
                }
            }
        }
        var table: [Bingo.Symbol: Bingo.Value] = [:]
        let waves = (workers > 1 ? program.keptWaves(names) : nil) ?? names.map { [$0] }
        for wave in waves {
            // A stopped load keeps no more: what it has kept stands, and the load ends at its next phase.
            if LoadStop.stopping { break }
            base.kept = table
            let cells = wave.map { cell?($0) }
            let values: [Bingo.Value?]
            if wave.count == 1 {
                let make = worked(wave[0], in: base)
                values = [cells[0].map { $0.value(make) } ?? make()]
            } else {
                let here = base
                compiled?.prepare(wave.map { Bingo.Symbol($0) }, Bingo.Context.Held(here))
                values = Cores.each(wave.count, workers: workers) { k -> Bingo.Value? in
                    let make = worked(wave[k], in: here)
                    return cells[k].map { $0.value(make) } ?? make()
                }
            }
            for (name, value) in zip(wave, values) {
                guard let value else { continue }
                let symbol = Bingo.Symbol(name)
                table[symbol] = value
                compiled?.keep(value, for: symbol)
            }
        }
        if let compiled {
            base.kept = table
            compiled.seal(Bingo.Context.Held(base))
        }
        out.kept = table
        out.frameLets = frameLets
        out.keptToken = token
        return out
    }

    /// The values `keepingLets` keeps, worked out in this scope, as it works them out.
    func keptTable(workers: Int = 1, flat: Bool = false, cell: ((String) -> CastMembers.KeptCell?)? = nil) -> [Bingo.Symbol: Bingo.Value] {
        keepingLets(flat: flat, workers: workers, cell: cell).kept
    }

    /// The part of a kept `let`'s key that this scope's inputs give (`Program.letReads`): the value of each beat it
    /// reads, and the light and shine where it reads the light. Two scopes of programs whose `let` of one name reads
    /// alike and give equal parts work it out alike.
    func keptInputs(reading reads: Bingo.Program.LetReads) -> String {
        let read = beats.keys.filter { reads.names.contains($0) }.sorted()
        var out = read.map { "\($0)=\(beats[$0]!.bitPattern)" }.joined(separator: ",")
        if reads.light {
            let f = lightRead.from
            out += "\nlight=\(f.x.bitPattern),\(f.y.bitPattern),\(f.z.bitPattern)|\(lightRead.amount.bitPattern)|\(lightRead.sky)|\((shine ?? lightRead.shine).bitPattern)"
        }
        return out
    }

    /// This scope with `kept` and `frameLets` set to `held`'s, which `keepingLets()` made for a scope of the same
    /// program, beats, frame, style and shots.
    func keeping(_ held: Bingo.Scope) -> Bingo.Scope {
        var out = self
        out.keptValues = held.keptValues
        out.frameLets = held.frameLets
        out.keptToken = held.keptToken
        return out
    }
}

/// The `let`s of a scope that are worked out once for each moment (`Program.frameKeepable`), and the token their
/// values are kept under in a pass (`FrameLetMemo`). Made by `Scope.keepingLets()` and carried by every copy of the
/// scope, so the formulas that read the same `let`s with the same inputs share one token, and no others do: a scope
/// whose program, beats, frame, style or shots are set again drops it (`Bingo.Scope`).
final class FrameLets {
    let names: Set<Bingo.Symbol>
    /// `names` by number, which a read of a `let` asks (`Bingo.SymbolMap`).
    let lookup: Bingo.SymbolMap<Bool>
    init(names: Set<Bingo.Symbol>) {
        self.names = names
        var lookup = Bingo.SymbolMap<Bool>(minimumCapacity: names.count)
        for n in names { lookup[n] = true }
        self.lookup = lookup
    }
}

/// Whether a load shares a cast member's kept `let`s between its uses, each `let`'s value with every use whose inputs
/// to it are the same (`Program.letReads`, `CastMembers.KeptCell`). On by default; a test withholds it for the length
/// of a body, so each use works its kept `let`s out alone, to compare the two value for value. Read on the loading
/// thread when the render is made (`Env.sharesKept`). Nothing in the app or the command sets it.
enum KeptSharing {
    private static let slot = "liven.kept-sharing-off"

    /// Whether sharing is on for a load made on this thread now.
    static var isOn: Bool { Thread.current.threadDictionary[slot] == nil }

    /// Runs `body` with sharing off for every load it makes on this thread.
    static func withheld<T>(_ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = true
        defer { if outer == nil { dictionary.removeObject(forKey: slot) } }
        return try body()
    }
}

extension Bingo.Program {
    /// What a `let` reads in all, through every definition it reaches (`Reach`): its names, the holes among them,
    /// the lists read by name, and whether it reads the scope's light, by a light's name or by `facing` or `shade`.
    /// A kept `let`'s value is worked out from its body and these alone, with the frame, style and shots the load
    /// gives every use, so two uses of one member whose `let` of a name reads alike and gives these the same values
    /// share one value (`CastMembers.KeptCell`). A beat that stands in for a definition is a name the `let` reads.
    struct LetReads {
        var names = Set<String>()
        /// The lists read by name (`Reach.lists`).
        var lists = Set<String>()
        var light = false
        /// The params whose holes, written `$name`, it reads, sorted.
        var holes: [String] = []
    }

    /// Each `let`'s reads, by name, from the table of reaches; nil where the program has none.
    func letReads() -> [String: LetReads]? {
        guard let reaches else { return nil }
        let lightNames: [Bingo.Reserved] = [.lightFrom, .lightAmount, .lightSky, .lightShine]
        return reaches.lets.mapValues { r in
            LetReads(names: r.names, lists: r.lists,
                     light: lightNames.contains { r.names.contains($0.text) } || r.calls.contains("facing") || r.calls.contains("shade"),
                     holes: r.names.filter { $0.hasPrefix("$") }.map { String($0.dropFirst()) }.sorted())
        }
    }
}

extension CastMembers {
    /// A kept `let`'s value worked out once for the uses that share its key, the first to ask making it while any
    /// other that asks at once waits: the uses of one member given different `with`s are expanded in one wave across
    /// the cores. Nil where the `let` fails, which each use then works out where it is read. Where the cell has a
    /// name on disk (`KeptDisk`), the first to ask reads the value there before working it out, and writes what it
    /// worked out; a failed `let` is never written.
    final class KeptCell: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        private var kept: Bingo.Value?
        private let disk: String?

        init(disk: String? = nil) { self.disk = disk }

        func value(_ make: () -> Bingo.Value?) -> Bingo.Value? {
            lock.lock()
            defer { lock.unlock() }
            if done { return kept }
            let cache = disk.flatMap { _ in DiskCache.shared }
            let made: Bingo.Value?
            if let cache, let disk, let read = cache.read(kind: KeptDisk.kind, name: disk).flatMap(KeptDisk.decode) {
                made = read
            } else {
                made = make()
                // A `let` cut short by a stopped load has no value of its own: the cell stays to be made by the next load.
                if made == nil, LoadStop.stopping { return nil }
                if let cache, let disk, let made { cache.write(kind: KeptDisk.kind, name: disk, payload: KeptDisk.encode(made)) }
            }
            kept = made
            done = true
            return made
        }
    }

    /// Where a use's kept `let`s come from, beside what its scope gives each (`Scope.keptInputs`): the program's
    /// source, read for what each `let` reads (`Program.letReads`), and which holes go in each one's key: none where
    /// the filled program's key holds them, each `let`'s own where its reach names them, or every param the block
    /// reads where a quoted hole no reach names may be among them.
    struct KeptOrigin {
        /// The key of the program whose reaches are read, and the program where it is not the use's own.
        var reads: String
        var program: Bingo.Program?
        /// What every cell's key starts with: the member, or the filled program's key.
        var kept: String
        /// The same with the member written as its name and its text's digest (`KeptDisk.member`), which names a
        /// cell's entry on disk where the load's serial number for the text cannot.
        var disk: String
        var holesPerLet: Bool?

        /// A member's program that reads no param, or the shared names.
        init(member keyName: String, disk diskName: String) {
            reads = "program\n\(keyName)"
            kept = reads
            disk = "program\n\(diskName)"
        }

        /// A use's own program filled from the member's template, its holes read by name.
        init(member keyName: String, disk diskName: String, template: Bingo.Template, key templateKey: String) {
            reads = "template\n\(templateKey)"
            program = template.program
            kept = "template\n\(keyName)"
            disk = "template\n\(diskName)"
            holesPerLet = !template.quotedHoles
        }

        /// A use's own program read from its filled text, whose key holds every value filled, and the same key with
        /// the member written for the disk.
        init(text key: String, disk diskKey: String) {
            reads = key
            kept = key
            disk = diskKey
        }
    }

    /// The use's own inputs a kept `let`'s key reads beside its scope's: its params' values and which move, the
    /// params its member's block reads and its lists with their marks.
    struct KeptUse {
        let alone: [String: Filler.Value]
        let moving: Set<String>
        let blockParams: [String]
        let lists: [String: DataList]
        let listMarks: [String: String]

        /// The holes `reads` names, with their values, as `origin` keys them.
        func holes(_ reads: Bingo.Program.LetReads, _ origin: KeptOrigin) -> String {
            let names = origin.holesPerLet == true ? reads.holes.filter { alone[$0] != nil } : origin.holesPerLet == false ? blockParams : []
            return names.map { moving.contains($0) ? "\($0)=~" : "\($0)=\(alone[$0]!.text)|\(alone[$0]!.word)" }.joined(separator: "\n")
        }

        /// The lists `reads` reads by name, each by its whole text, as the scope's own key keys it.
        func lists(_ reads: Bingo.Program.LetReads) -> String {
            lists.keys.filter { reads.names.contains($0) || reads.lists.contains($0) }.sorted()
                .map { "\($0.utf8.count):\($0)=\(listMarks[$0] ?? lists[$0]!.mark)" }.joined(separator: "\n")
        }
    }
}

extension CastMembers.ExpandMemos {
    /// `scope` with its kept `let`s, kept under `key` for the uses that read the same program with the same beats,
    /// lists and light, whose tokens they share. Its values are shared wider, where `sharing`: each kept `let`'s with
    /// every use whose inputs to that `let` are the same (`Program.letReads`), whatever else the uses' programs and
    /// beats are. A scope taken from the memos carries the cells it was made from, so a later load whose scope misses
    /// still finds them.
    func keptScope(_ scope: Bingo.Scope, key: String, origin: CastMembers.KeptOrigin, program: Bingo.Program, sharing: Bool, workers: Int, flat: Bool,
                   use: CastMembers.KeptUse, disk: String? = nil) -> Bingo.Scope {
        if let held = kept(key) {
            if let source = held.reads, reads(source, { nil }) != nil { for cell in held.cells { _ = keptCell(cell) } }
            return scope.keeping(held.scope)
        }
        guard sharing, let letReads = reads(origin.reads, { (origin.program ?? program).letReads() }) else {
            let made = scope.keepingLets(flat: flat, workers: workers)
            keep(kept: made, cells: [], reads: nil, for: key)
            return made
        }
        var cells: [String] = []
        let made = scope.keepingLets(flat: flat, workers: workers) { name in
            guard let r = letReads[name] else { return nil }
            let rest = "let \(name)\n\(use.holes(r, origin))\n\(scope.keptInputs(reading: r))\nlists\n\(use.lists(r))"
            let cell = "\(origin.kept)\n\(rest)"
            cells.append(cell)
            return self.keptCell(cell, disk: disk.map { KeptDisk.name(context: $0, member: origin.disk, rest: rest) })
        }
        keep(kept: made, cells: cells, reads: origin.reads, for: key)
        return made
    }
}
