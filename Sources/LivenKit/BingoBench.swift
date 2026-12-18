import Foundation

/// `liven bingo --bench`: small workloads over every path of Bingo a formula runs, each timed as processor
/// nanoseconds an operation, the least of `runs` runs. `Scripts/bench-bingo.sh` builds this file into a base commit's
/// `liven` as well as the head's, so base and head run the very same workloads; it reads nothing of Bingo that the
/// commit `75604be2` lacks. A workload whose formula a build cannot read prints `skip` and why rather than a time.
///
/// It is a ruler and no test: `./check-tests` runs a shard a core, which no reading of a few percent survives.
public enum BingoBench {
    /// One workload: its name, how many operations a run makes, and the run, given the run's number so a workload
    /// that must not meet a memo can make its inputs new each time. A run that throws skips the workload.
    struct Workload {
        let name: String
        let operations: Int
        let run: (Int) throws -> Void
    }

    /// One reading: a workload's nanoseconds an operation, or why it was skipped.
    public struct Reading {
        public let name: String
        public let nanoseconds: Double?
        public let skipped: String?
    }

    /// Every workload's reading, the least of `runs` runs each, those `only` names alone where it names any.
    public static func readings(runs: Int = 7, only: Set<String> = []) -> [Reading] {
        workloads().filter { only.isEmpty || only.contains($0.name) }.map { w in
            var least = Double.infinity
            do {
                try w.run(-1)  // once to warm what a first run makes, and to find a workload this build cannot read
                for r in 0..<runs {
                    let start = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
                    try w.run(r)
                    let spent = Double(clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - start)
                    least = min(least, spent / Double(w.operations))
                }
            } catch {
                return Reading(name: w.name, nanoseconds: nil, skipped: "\(error)".replacingOccurrences(of: "\n", with: " "))
            }
            return Reading(name: w.name, nanoseconds: least, skipped: nil)
        }
    }

    /// The lines `liven bingo --bench` prints: a workload a line, its name and nanoseconds an operation, tab apart, or
    /// its name, `skip` and why.
    public static func lines(runs: Int = 7, only: Set<String> = []) -> [String] {
        readings(runs: runs, only: only).map { r in
            r.nanoseconds.map { "\(r.name)\t\(String(format: "%.1f", $0))" } ?? "\(r.name)\tskip\t\(r.skipped ?? "")"
        }
    }

    /// The names of the workloads, in the order they run.
    public static var names: [String] { workloads().map(\.name) }

    /// `liven bingo --bench [--runs <n>] [--only <name>]… [--list]`, as one call, so the one line that hands it the
    /// arguments is all a base's `main.swift` needs to run it. Gives the exit status.
    public static func command(_ args: [String]) -> Int32 {
        var runs = 7, only: Set<String> = [], list = false
        var rest = args[...]
        while let a = rest.popFirst() {
            switch a {
            case "--runs":
                guard let n = rest.popFirst().flatMap(Int.init), n > 0 else { print("liven: --runs takes a count of 1 or more"); return 2 }
                runs = n
            case "--only":
                guard let name = rest.popFirst() else { print("liven: --only takes a workload's name"); return 2 }
                only.insert(name)
            case "--list": list = true
            default: print("liven: bingo --bench takes --runs <n>, --only <name> and --list, not \(a)"); return 2
            }
        }
        if let unknown = only.first(where: { !names.contains($0) }) { print("liven: no workload is named `\(unknown)`"); return 2 }
        for line in list ? names : lines(runs: runs, only: only) { print(line) }
        return 0
    }

    struct Unread: Error, CustomStringConvertible {
        let description: String
    }

    /// `text` worked out `count` times in `scope`, parsed once (the parse is kept for the process by its text).
    static func evaluating(_ text: String, _ count: Int, in scope: Bingo.Scope) -> (Int) throws -> Void {
        { _ in
            for _ in 0..<count { _ = try Bingo.evaluate(text, in: scope) }
        }
    }

    static func program(_ text: String) -> Bingo.Scope {
        Bingo.Scope(program: (try? Bingo.Program(parsing: text)) ?? Bingo.Program())
    }

    /// A scope that runs flat, as a cast member's use does where the file is read: its kept table and flat program
    /// made by `keepingLets(flat:)`.
    static func flat(_ text: String, keepsCalls: Bool = true) throws -> Bingo.Scope {
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: text)).keepingLets(flat: true)
        scope.flat = true
        scope.keepsCalls = keepsCalls
        return scope
    }

    static func workloads() -> [Workload] {
        var out: [Workload] = []
        func add(_ name: String, _ operations: Int, _ run: @escaping (Int) throws -> Void) {
            out.append(Workload(name: name, operations: operations, run: run))
        }

        // Parsing: distinct formulas, each new to the process, so the memo never answers.
        var parsed = 0
        add("parse", 2_000) { _ in
            parsed += 1
            for i in 0..<2_000 {
                try Bingo.parse("= (\(parsed) * 0.5 + \(i)) * sin(t * 2 + \(i)) - [\(i), 3][0] / max(1, \(parsed) - 4) + clamp(t, 0, 1) * 10")
            }
        }

        // A member's template filled for a use: holes made numbers in the parsed tree.
        let block = """
        let reach = $size * 2 + $lift
        let swing = sin($size * 0.1) * $lift + reach / 3
        let place = [reach * 0.5, swing - $size]
        fn arm(k) = [cos(k * $lift) * reach, sin(k * $size) * swing] + place
        fn spread(k) = k * reach + swing * 2 - $lift / 3
        """
        if let template = Bingo.Template(block: block, params: ["size", "lift"], reserved: [], file: "bench", shared: Bingo.Program(), leaving: []) {
            var fill = 0
            add("template fill", 1_000) { _ in
                for _ in 0..<1_000 {
                    fill += 1
                    let size = Filler.Value(plain: Double(fill), text: "\(fill)", formula: "\(fill)")
                    let lift = Filler.Value(plain: 2.5, text: "2.5", formula: "2.5")
                    guard template.program(for: ["size": size, "lift": lift]) != nil else { throw Unread(description: "the template gave no program") }
                }
            }
        } else {
            add("template fill", 1) { _ in throw Unread(description: "the block read as no template") }
        }

        // The tree: arithmetic on numbers and on points, indexing a point, a written list and an item of one.
        let numbers = program("let a = 3\nlet b = 4.5\nlet c = 7")
        add("tree numbers", 20_000, evaluating("= a * 2 + b - c / 3 + a * b - c + 1 - a / b + c * 0.5", 20_000, in: numbers))
        let points = program("let p = [3, 4]\nlet q = [1.5, -2]")
        add("tree points", 20_000, evaluating("= p + q * 2 - p / 3 + [1, 1] * 0.5 - q", 20_000, in: points))
        add("point index", 20_000, evaluating("= p[0] + p[1] * q[0] - q[1]", 20_000, in: points))
        let listed = program("let xs = [1, 2, 3, 4, 5, 6, 7, 8]")
        add("written list", 20_000, evaluating("= [1, 2, 3, 4, 5, 6, 7, 8][5] + [1, 2, 3][1]", 20_000, in: listed))
        add("list index", 20_000, evaluating("= xs[5] + xs[2] * xs[7]", 20_000, in: listed))
        var data = Bingo.Scope()
        data.lists = ["ys": DataList(items: (1...8).map { .number(Double($0)) })]
        add("list item", 20_000, evaluating("= item(ys, 5) + count(ys)", 20_000, in: data))

        // `list()` of numbers, of points and of mixed kinds, and `sum`, on the tree.
        let plain = Bingo.Scope()
        add("list numbers", 2_000, evaluating("= list(k, 50, k * 2 + 1)[49]", 2_000, in: plain))
        add("list points", 2_000, evaluating("= list(k, 50, [k, k * 2])[49]", 2_000, in: plain))
        add("list mixed", 2_000, evaluating("= list(k, 50, if k < 25 then [k, k] else [k, k, k])[49]", 2_000, in: plain))
        add("sum under 64", 5_000, evaluating("= sum(k, 40, k * 2 + 1)", 5_000, in: plain))
        add("sum over 64", 1_000, evaluating("= sum(k, 200, k * 2 + 1)", 1_000, in: plain))
        let looped = program("fn f(x) = sum(j, 64, x * j + 1)")
        add("fn with sum 64", 1_000, evaluating("= sum(k, 40, f(k))", 1_000, in: looped))

        // The flat program and the bare form, as a member's formulas run where the file is read.
        do {
            let lets = try flat("let a = 3\nlet b = 4.5\nfn g(x) = x * a + b\nfn h(x) = sum(j, 200, x * j + a)", keepsCalls: false)
            add("flat formula", 20_000, evaluating("= a * 2 + b - g(a) / 3 + a * b", 20_000, in: lets))
            add("flat loop", 1_000, evaluating("= sum(k, 200, k * a + b)", 1_000, in: lets))
            add("bare loop", 1_000, evaluating("= h(2.5)", 1_000, in: lets))
        } catch {
            for name in ["flat formula", "flat loop", "bare loop"] { add(name, 1) { _ in throw error } }
        }

        // A kept `fn`'s answers, hit from one thread and from eight sharing one table.
        do {
            let kept = try flat("let a = 3\nfn f(x) = x * x * a + 1")
            for k in 0..<64 { _ = try Bingo.evaluate("= f(\(k))", in: kept) }
            let texts = (0..<64).map { "= f(\($0))" }
            add("kept answers 1", 64_000) { _ in
                for _ in 0..<1_000 { for t in texts { _ = try Bingo.evaluate(t, in: kept) } }
            }
            add("kept answers 8", 8 * 64_000) { _ in
                let failed = NSLock()
                var failure: Error?
                DispatchQueue.concurrentPerform(iterations: 8) { _ in
                    do { for _ in 0..<1_000 { for t in texts { _ = try Bingo.evaluate(t, in: kept) } } } catch {
                        failed.lock(); failure = error; failed.unlock()
                    }
                }
                if let failure { throw failure }
            }
        } catch {
            for name in ["kept answers 1", "kept answers 8"] { add(name, 1) { _ in throw error } }
        }
        return out
    }
}
