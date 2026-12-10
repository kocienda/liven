import Foundation

/// Where Bingo's time went, by function: what `liven timing --load --bingo` prints under a load. While one is on
/// (`BingoProfile.during`), every call the evaluator makes of a file's `fn` or of a built-in function is counted on
/// its own thread, with the time it took in all (`whole`) and less the calls it made (`own`), and how many calls of
/// a `fn` were answered from what was kept by their arguments (`kept`). With none on, a call reads one flag and
/// measures nothing. The time is each thread's wall time inside the call, so across a load's workers the times sum
/// to about the load's processor time in Bingo's calls.
public final class BingoProfile {
    /// One function's reading.
    public struct Row: Equatable {
        public let name: String
        /// Whether it is a file's own `fn`, not a built-in.
        public let fn: Bool
        /// The calls worked out.
        public var calls: Int
        /// The calls answered from what was kept by their arguments, none of them in `calls`.
        public var kept: Int
        /// Milliseconds inside its calls, the calls they made included.
        public var whole: Double
        /// Milliseconds inside its calls, less the calls they made.
        public var own: Double
    }

    /// Two rows that are no function: asking the table of answers kept by arguments, and storing one in it.
    static let keptAsk = Bingo.Symbol("(kept: ask)")
    static let keptStore = Bingo.Symbol("(kept: store)")
    /// Two rows for formulas worked out flat where the file is read (`Bingo.Compiled.load`): the formulas with the
    /// time they took, and the calls of a file's `fn` they made, which take no time of their own here.
    static let flat = Bingo.Symbol("(flat formulas)")
    static let flatCalls = Bingo.Symbol("(flat fn calls)")

    /// Whether a profile is on. Read at each call; written only by `during`, before and after its body.
    static var on = false

    fileprivate struct Counts {
        var fn = false
        var calls = 0
        var kept = 0
        var whole: UInt64 = 0
        var own: UInt64 = 0
    }

    /// One thread's table. `inner` is, for each call under way on the thread, the time its own calls have taken.
    final class Local {
        fileprivate var counts: [Bingo.Symbol: Counts] = [:]
        fileprivate var inner: [UInt64] = []
        /// The depth of each `fn` under way, so a `fn` that is reached again inside itself adds its whole time once.
        fileprivate var depth: [Bingo.Symbol: Int] = [:]

        /// A call starts: the clock's reading to hand back to `leave`.
        @inline(__always) func enter(_ symbol: Bingo.Symbol) -> UInt64 {
            inner.append(0)
            depth[symbol, default: 0] += 1
            return DispatchTime.now().uptimeNanoseconds
        }

        /// The call that started at `start` ends.
        func leave(_ symbol: Bingo.Symbol, fn: Bool, _ start: UInt64) {
            let took = DispatchTime.now().uptimeNanoseconds - start
            let within = inner.removeLast()
            if !inner.isEmpty { inner[inner.count - 1] += took }
            let outermost = (depth[symbol] ?? 1) <= 1
            depth[symbol] = (depth[symbol] ?? 1) - 1
            var c = counts[symbol] ?? Counts()
            c.fn = fn
            c.calls += 1
            if outermost { c.whole += took }
            c.own += took > within ? took - within : 0
            counts[symbol] = c
        }

        /// `calls` calls worked out and `kept` answered from what was kept, counted against `symbol` with no time of
        /// their own.
        func add(_ symbol: Bingo.Symbol, calls: Int, kept: Int = 0) {
            var c = counts[symbol] ?? Counts()
            c.calls += calls
            c.kept += kept
            counts[symbol] = c
        }

        /// A call of a `fn` answered from what was kept.
        func keptAnswer(_ symbol: Bingo.Symbol) {
            var c = counts[symbol] ?? Counts()
            c.fn = true
            c.kept += 1
            counts[symbol] = c
        }
    }

    private static let lock = NSLock()
    private static var locals: [Local] = []
    private static let key: pthread_key_t = {
        var k = pthread_key_t()
        pthread_key_create(&k, nil)
        return k
    }()

    /// This thread's table, made and listed the first time the thread asks.
    static func local() -> Local {
        if let raw = pthread_getspecific(key) { return Unmanaged<Local>.fromOpaque(raw).takeUnretainedValue() }
        let made = Local()
        lock.lock()
        locals.append(made)
        lock.unlock()
        pthread_setspecific(key, Unmanaged.passUnretained(made).toOpaque())
        return made
    }

    /// Runs `body` with the profile on and gives what it counted, the largest `own` first. One at a time: a second
    /// `during` inside the first is counted into it and gives nothing of its own.
    public static func during<T>(_ body: () throws -> T) rethrows -> (T, [Row]) {
        lock.lock()
        let outer = on
        if !outer { for l in locals { l.counts = [:] } }
        on = true
        lock.unlock()
        defer { if !outer { on = false } }
        let result = try body()
        if outer { return (result, []) }
        on = false
        lock.lock()
        var all: [Bingo.Symbol: Counts] = [:]
        for l in locals {
            for (s, c) in l.counts {
                var a = all[s] ?? Counts()
                a.fn = a.fn || c.fn
                a.calls += c.calls
                a.kept += c.kept
                a.whole += c.whole
                a.own += c.own
                all[s] = a
            }
            l.counts = [:]
        }
        lock.unlock()
        let rows = all.map { Row(name: $0.key.text, fn: $0.value.fn, calls: $0.value.calls, kept: $0.value.kept, whole: Double($0.value.whole) / 1_000_000, own: Double($0.value.own) / 1_000_000) }
        return (result, rows.sorted { ($0.own, $1.name) > ($1.own, $0.name) })
    }

    /// The lines `liven timing --load --bingo` prints: a total, then the `most` largest rows by their own time.
    public static func lines(_ rows: [Row], most: Int = 30) -> [String] {
        guard !rows.isEmpty else { return ["  bingo: no call was made"] }
        let calls = rows.reduce(0) { $0 + $1.calls }, kept = rows.reduce(0) { $0 + $1.kept }
        let own = rows.reduce(0) { $0 + $1.own }
        let fns = rows.filter(\.fn), fnOwn = fns.reduce(0) { $0 + $1.own }
        var out = [String(format: "  bingo: %d calls worked out, %d answered from kept; %.0f ms in calls, %.0f in the file's own fns and %.0f in built-ins", calls, kept, own, fnOwn, own - fnOwn)]
        out.append("    " + "function".padding(toLength: 16, withPad: " ", startingAt: 0) + "     calls      kept   own ms  whole ms")
        // The flat program's two rows are shown wherever they sort, the calls having no time of their own.
        for r in rows.prefix(most) + rows.dropFirst(most).filter({ $0.name.hasPrefix("(flat") }) {
            let name = (r.fn ? "fn " : "   ") + r.name
            out.append("    " + name.padding(toLength: 16, withPad: " ", startingAt: 0) + String(format: "%10d%10d%9.1f%10.1f", r.calls, r.kept, r.own, r.whole))
        }
        let more = rows.dropFirst(most).filter { !$0.name.hasPrefix("(flat") }.count
        if more > 0 { out.append("    … and \(more) more") }
        return out
    }
}
