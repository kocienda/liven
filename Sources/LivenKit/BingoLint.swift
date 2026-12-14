import Foundation

/// The rule that a file never declares again what Bingo has built in, as notes `liven check` prints. Two things are
/// noted of a `bingo` block's `fn`s, and neither fails the file, since a file's own `fn` still wins over a built-in
/// of its name:
///
/// - a `fn` that takes a built-in's name, as `fn ceil(x) = …` does;
/// - a `fn` that gives what a built-in gives, as `fn dot2(a, b) = x(a) * x(b) + y(a) * y(b)` gives `dot(a, b)`,
///   found by working both out on a few sample values of every kind its parameters may take.
///
/// A block is read as it is written, a cast member's `$name` holes unfilled, so a `fn` that reads a param is never
/// worked out here and never noted; a helper that restates a built-in reads none. Each block's notes are kept for the
/// process by its text.
enum BingoLint {
    /// The built-ins a `fn` is compared with: those that are numbers and points in and out and read nothing else.
    static let compared = ["sin", "cos", "tan", "abs", "min", "max", "mix", "clamp", "remap", "round", "floor", "ceil", "fract", "sqrt", "exp", "len",
                           "x", "y", "z", "angle", "unit", "dot", "cross", "gauss", "superellipse", "dist", "rotx", "roty", "rotz", "project",
                           "smooth", "pulse", "mod", "pow", "sign", "polar", "turn",
                           "asin", "acos", "atan", "atan2", "hypot", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", "log", "log2", "log10",
                           "exp2", "cbrt", "trunc", "deg", "rad", "step", "wrap"]

    /// The most parameters a `fn` may have and still be compared: every kind is tried at every parameter.
    static let mostParams = 4

    private static let lock = NSLock()
    private static var known: [String: [String]] = [:]

    /// The notes of every block of `blocks`, each said with where it is from: `what` is `the movie` or
    /// "cast member `skull`".
    static func notes(_ blocks: [(what: String, text: String)]) -> [String] {
        blocks.flatMap { block in notes(block.text).map { "\(block.what): \($0)" } }
    }

    /// One block's notes, in the order its `fn`s are written.
    static func notes(_ text: String) -> [String] {
        lock.lock()
        if let kept = known[text] {
            lock.unlock()
            return kept
        }
        lock.unlock()
        let made = work(text)
        lock.lock()
        known[text] = made
        lock.unlock()
        return made
    }

    /// Four sets of sample numbers, of mixed sign and no round value, so two functions that differ anywhere a
    /// formula is likely to be used differ on one of them. A parameter takes three from a set by its place.
    private static let samples: [[Double]] = [
        [0.3719, -1.2137, 2.6311, 0.8329, 1.1903, -0.5741, 3.4127, 0.2917, -2.0743, 1.5331, 0.7109, -0.9349],
        [-2.3113, 0.7151, 1.9307, -0.4423, 2.8739, 1.0717, -1.6331, 0.5903, 0.2341, -3.1109, 1.3729, 2.0947],
        [1.7321, 3.1337, -0.6143, 2.2109, -0.8713, 0.4127, 0.9719, -2.5331, 1.6103, 0.3359, -1.4923, 2.7701],
        [-0.9137, -0.2311, 0.5347, 4.1129, 0.6703, 2.3917, -1.1341, 1.8719, -0.3109, 2.6113, 3.0727, -1.7933],
    ]

    private static func work(_ text: String) -> [String] {
        // A cast member's holes are read as names nothing defines, so a `fn` that reaches one is refused when it is
        // worked out and compared with nothing.
        let whole = text.replacingOccurrences(of: "$", with: "hole_unfilled_")
        guard let program = try? Bingo.Program(parsing: whole) else { return [] }
        let scope = Bingo.Scope(program: program)
        let bare = Bingo.Scope(program: Bingo.Program())
        var out: [String] = []
        for fn in program.functions.values.sorted(by: { ($0.line, $0.name) < ($1.line, $1.name) }) where fn.source == nil {
            if let builtIn = Bingo.functions[fn.name] {
                out.append("`fn \(fn.signature)` takes the name of the built-in `\(builtIn.signature)`: give it a name of its own, or call the built-in")
                continue
            }
            guard (1...mostParams).contains(fn.params.count) else { continue }
            if let same = restated(fn, scope: scope, bare: bare) {
                out.append("`fn \(fn.signature)` gives what the built-in `\(Bingo.functions[same]!.signature)` gives: call `\(same)` and take the `fn` out")
            }
        }
        return out
    }

    /// The built-in `fn` gives the same values as, on every sample of some kinds of its parameters, or nil.
    private static func restated(_ fn: Bingo.Program.Function, scope: Bingo.Scope, bare: Bingo.Scope) -> String? {
        let count = fn.params.count
        var kinds = [Int](repeating: 0, count: count)
        // Every way of giving each parameter a number, a point or a point in depth, on the samples as they are and
        // then all above 0, for a built-in that takes none below it.
        repeat {
            var refusedSigned: Set<String> = []
            for signed in [true, false] {
                let calls = samples.map { set in
                    (0..<count).map { p -> String in
                        let a = signed ? set[3 * p] : abs(set[3 * p]), b = signed ? set[3 * p + 1] : abs(set[3 * p + 1]), c = signed ? set[3 * p + 2] : abs(set[3 * p + 2])
                        switch kinds[p] {
                        case 0: return "\(a)"
                        case 1: return "[\(a), \(b)]"
                        default: return "[\(a), \(b), \(c)]"
                        }
                    }.joined(separator: ", ")
                }
                if signed { refusedSigned = Set(compared.filter { values($0, calls, bare) == nil }) }
                if let own = values("\(fn.name)", calls, scope) {
                    for name in compared {
                        // Above 0 alone, only a built-in that refused the samples as they are is compared.
                        if !signed, refusedSigned.contains(name) == false { continue }
                        guard let theirs = values(name, calls, bare) else { continue }
                        if zip(own, theirs).allSatisfy({ close($0, $1) }) { return name }
                    }
                }
            }
        } while next(&kinds)
        return nil
    }

    /// `kinds` counted on by one in base 3; false once every way has been given.
    private static func next(_ kinds: inout [Int]) -> Bool {
        for p in kinds.indices {
            if kinds[p] < 2 {
                kinds[p] += 1
                return true
            }
            kinds[p] = 0
        }
        return false
    }

    /// `name` called on each of `calls`, or nil where any call is refused or gives no number or point.
    private static func values(_ name: String, _ calls: [String], _ scope: Bingo.Scope) -> [Bingo.Value]? {
        var out: [Bingo.Value] = []
        for call in calls {
            guard let v = try? Bingo.evaluate("= \(name)(\(call))", in: scope) else { return nil }
            switch v {
            case .number, .point, .point3: out.append(v)
            default: return nil
            }
        }
        return out
    }

    /// Whether two values are one kind and equal to within rounding.
    private static func close(_ a: Bingo.Value, _ b: Bingo.Value) -> Bool {
        func near(_ x: Double, _ y: Double) -> Bool { abs(x - y) <= 1e-9 * max(1, abs(x), abs(y)) }
        switch (a, b) {
        case (.number(let x), .number(let y)): return near(x, y)
        case (.point(let ax, let ay), .point(let bx, let by)): return near(ax, bx) && near(ay, by)
        case (.point3(let ax, let ay, let az), .point3(let bx, let by, let bz)): return near(ax, bx) && near(ay, by) && near(az, bz)
        default: return false
        }
    }
}
