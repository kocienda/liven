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

    // MARK: - Slow formulas

    /// One formula that took more processor time than `slowMilliseconds` in a load: where it is written, its text, and
    /// the milliseconds it took in all, every time it was worked out added together and the formulas it read through
    /// another thing taken out.
    public struct SlowFormula: Equatable {
        public let place: String
        public let text: String
        public let milliseconds: Double
    }

    /// The processor time past which `liven check` notes a formula.
    public static let slowMilliseconds = 250.0

    /// Whether formulas are timed. Read where a formula is worked out; written only by `slowFormulas`.
    static var timingFormulas = false

    /// One thread's formula times by place, and for each formula under way on it the time the formulas it reached
    /// have taken, so each is charged its own time alone.
    final class FormulaClock {
        fileprivate var spent: [String: (text: String, nanoseconds: UInt64)] = [:]
        fileprivate var inner: [UInt64] = []
    }

    private static var clocks: [FormulaClock] = []
    private static let clockKey: pthread_key_t = {
        var k = pthread_key_t()
        pthread_key_create(&k, nil)
        return k
    }()

    private static func clock() -> FormulaClock {
        if let raw = pthread_getspecific(clockKey) { return Unmanaged<FormulaClock>.fromOpaque(raw).takeUnretainedValue() }
        let made = FormulaClock()
        lock.lock()
        clocks.append(made)
        lock.unlock()
        pthread_setspecific(clockKey, Unmanaged.passRetained(made).toOpaque())
        return made
    }

    /// `body`, the working out of the formula `text` written at `place`, charged with the thread's processor time it
    /// took while formulas are timed; with none timed, `body` alone.
    @inline(__always) static func timed<T>(_ place: @autoclosure () -> String, _ text: @autoclosure () -> String, _ body: () throws -> T) rethrows -> T {
        guard let start = formulaStart() else { return try body() }
        defer { formulaEnd(start, place(), text()) }
        return try body()
    }

    /// Where a formula's working out starts, the thread's processor time, while formulas are timed; nil otherwise.
    /// Paired with `formulaEnd`, for a path too hot to hand its work to `timed` as a closure: the sweep's, whose
    /// closure cost a load of the target movie half a second of processor time with no formula timed.
    @inline(__always) static func formulaStart() -> UInt64? {
        guard timingFormulas else { return nil }
        clock().inner.append(0)
        return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
    }

    /// Charges the formula `text` written at `place`, started at `start`, with its own time: what it took less what
    /// the formulas it reached took, which are charged to their own places.
    static func formulaEnd(_ start: UInt64, _ place: String, _ text: String) {
        let c = clock()
        let took = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start
        let within = c.inner.removeLast()
        if !c.inner.isEmpty { c.inner[c.inner.count - 1] += took }
        let own = took > within ? took - within : 0
        if let was = c.spent[place] { c.spent[place] = (was.text, was.nanoseconds + own) } else { c.spent[place] = (text, own) }
    }

    /// Runs `body`, a load, with formulas timed, and gives each formula that took more than `slowMilliseconds`, the
    /// slowest first. One at a time, as `during` is.
    public static func slowFormulas<T>(_ body: () throws -> T) rethrows -> (T, [SlowFormula]) {
        lock.lock()
        let outer = timingFormulas
        if !outer { for c in clocks { c.spent = [:]; c.inner = [] } }
        timingFormulas = true
        lock.unlock()
        defer { if !outer { timingFormulas = false } }
        let result = try body()
        if outer { return (result, []) }
        timingFormulas = false
        lock.lock()
        var all: [String: (text: String, nanoseconds: UInt64)] = [:]
        for c in clocks {
            for (place, s) in c.spent { all[place] = (all[place]?.text ?? s.text, (all[place]?.nanoseconds ?? 0) + s.nanoseconds) }
            c.spent = [:]
        }
        lock.unlock()
        let slow = all.compactMap { place, s -> SlowFormula? in
            let ms = Double(s.nanoseconds) / 1_000_000
            return ms > slowMilliseconds ? SlowFormula(place: place, text: s.text, milliseconds: ms) : nil
        }
        return (result, slow.sorted { ($0.milliseconds, $1.place) > ($1.milliseconds, $0.place) })
    }

    /// The note `liven check` prints of the slow formulas, a line each; none for none.
    public static func notes(_ slow: [SlowFormula]) -> [String] {
        guard !slow.isEmpty else { return [] }
        let head = String(format: "note: formulas that took more than %.0f ms of processor time to work out (the movie draws as it is):", slowMilliseconds)
        return [head] + slow.map { f in
            let text = f.text.count > 80 ? String(f.text.prefix(79)) + "…" : f.text
            return "  \(f.place)\(text.isEmpty ? "" : " `\(text)`"): \(Int(f.milliseconds.rounded())) ms"
        }
    }
}
