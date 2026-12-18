import Foundation

extension Bingo {
    /// A cast member's `bingo` block that reads its use's params, parsed once for the member: each `$name` a hole,
    /// filled for a use in the parsed tree rather than in the text. A `let` or `fn` whose body holds no hole is the
    /// template's own in every program it gives, so a hundred uses with different params parse the block once and
    /// share every body their params do not reach.
    ///
    /// It is exact or it is nothing. Where the template cannot give what filling the text and reading it again gives,
    /// `init` gives nil (the member is read by filling its text for each use) or `program(for:)` does (that use is),
    /// so every refusal of a slip in a filled block is still today's, in today's words.
    struct Template {
        /// The block read with its holes, over the shared program.
        let program: Program
        /// The `let`s and `fn`s whose bodies hold a hole: what a use rebuilds.
        let holedLets: Set<String>
        let holedFunctions: Set<String>
        /// The params a bare hole names, each exactly.
        let bareHoles: Set<String>
        /// Whether a quoted literal of a definition holds a hole, which no reach names: a use's kept table is then
        /// keyed by every param the block reads rather than by the holes its definitions name.
        let quotedHoles: Bool
        /// The memo of each formula's inputs given to every program filled with the same holes made numbers: those
        /// programs share one table of reaches, so a formula of the member is joined once for them all.
        private let families = InputsFamilies()

        /// `block` (the member's block as written) read as a template, its `$name`s holes for `params` (the member's
        /// params' names); `reserved` are the scene's beats, `file` names the member in a refusal and `shared` is the
        /// shared program laid under it, `leaving` the beats. Nil where the template could read the block otherwise
        /// than its filled text would be read.
        init?(block: String, params: Set<String>, reserved: Set<String>, file: String, shared: Program, leaving: Set<String>) {
            let bare = Bingo.uncommented(block)
            // A `"…"` literal on a line with a hole: the filler reads `"` as no quote, so its `$name` would be bare.
            if bare.components(separatedBy: "\n").contains(where: { $0.contains("$") && $0.contains("\"") }) { return nil }
            guard let own = try? Program(parsing: bare, reserved: reserved, source: nil, template: true) else { return nil }
            // A hole that names a definition, a parameter or an index, or that is called: its filled text would read
            // otherwise, so it is the text's to read.
            if own.lets.keys.contains(where: { $0.hasPrefix("$") }) || own.functions.keys.contains(where: { $0.hasPrefix("$") }) { return nil }
            if own.functions.values.contains(where: { f in f.params.contains { $0.hasPrefix("$") } }) { return nil }
            var bareHoles = Set<String>()
            var fits = true
            func walk(_ e: Expression) {
                // Nested past what the stack holds: the filled text is parsed instead, which refuses it in words.
                if Cores.stackLow() { fits = false; return }
                switch e.kind {
                case .name(let s) where s.hole:
                    let name = String(s.text.dropFirst())
                    if params.contains(name) { bareHoles.insert(name) } else { fits = false }
                case .quoted(let s) where s.contains("$"):
                    for run in Template.runs(in: s) where !params.contains(where: { run.hasPrefix($0) }) { fits = false }
                case .call(let f, let args):
                    if f.name.hasPrefix("$") { fits = false }
                    args.forEach(walk)
                case .total(let k, _, let count, let body), .gather(let k, _, let count, let body):
                    if k.hasPrefix("$") { fits = false }
                    walk(count)
                    walk(body)
                case .number, .name, .local, .reserved, .quoted: break
                case .point(let a, let b), .index(let a, let b), .compare(_, let a, let b), .moment(_, let a, let b):
                    walk(a)
                    walk(b)
                case .chain(let first, let links):
                    walk(first)
                    for l in links { walk(l.operand) }
                case .list(let parts): parts.forEach(walk)
                case .negate(let a): walk(a)
                case .choose(let c, let a, let b):
                    walk(c)
                    walk(a)
                    walk(b)
                }
            }
            own.lets.values.forEach { walk($0.body) }
            own.functions.values.forEach { walk($0.body) }
            guard fits, let program = try? own.over(shared, leaving: leaving) else { return nil }
            self.program = program
            self.holedLets = Set(own.lets.values.filter { Template.holed($0.body) }.map(\.name))
            self.holedFunctions = Set(own.functions.values.filter { Template.holed($0.body) }.map(\.name))
            self.bareHoles = bareHoles
            self.quotedHoles = (own.lets.values.map(\.body) + own.functions.values.map(\.body)).contains { body in
                body.contains { x in if case .quoted(let s) = x.kind { return s.contains("$") } else { return false } }
            }
        }

        /// The program for a use whose params are `values`: the template with each hole filled, or nil where a value
        /// cannot fill it exactly as the filled text would read it. A bare hole takes a number, as the text writes it;
        /// a quoted one the filler's text for the literal it stands in.
        /// A bare hole of a param the use moves in time (`live`) is left a hole, read in each frame; a quoted one
        /// gives nil, for the filled text to refuse.
        func program(for values: [String: Filler.Value], live: Set<String> = []) -> Program? {
            var numbers: [String: Expression.Kind] = [:]
            for name in bareHoles where !live.contains(name) {
                guard let formula = values[name]?.formula, let e = try? Bingo.expression("= " + formula) else { return nil }
                switch e.kind {
                case .number: numbers[name] = e.kind
                case .negate(let inner):
                    guard case .number = inner.kind else { return nil }
                    numbers[name] = e.kind
                default: return nil
                }
            }
            var failed = false
            // The thread's stack floor, read once for the whole fill rather than at every node it asks about.
            let floor = Cores.stackFloor()
            func filled(_ e: Expression) -> Expression {
                guard !failed, Template.holed(e, floor: floor) else { return e }
                if Cores.stackBelow(floor) { failed = true; return e }
                switch e.kind {
                case .name(let s) where s.hole:
                    if live.contains(String(s.text.dropFirst())) { return e }
                    switch numbers[String(s.text.dropFirst())]! {
                    case .negate(let inner):
                        guard case .number(let v) = inner.kind else { failed = true; return e }
                        return Expression(.negate(Expression(.number(v), at: e.offset + 1)), at: e.offset)
                    case let kind:
                        return Expression(kind, at: e.offset)
                    }
                case .quoted(let s):
                    let refuse: (String) -> Error = { _ in LivenError("") }
                    guard let any = try? Filler.fill("'" + s + "'", values, formula: true, missing: refuse, bare: { _, _ in LivenError("") }),
                          let text = any as? String, text.count >= 2, text.first == "'", text.last == "'" else { failed = true; return e }
                    let inside = String(text.dropFirst().dropLast())
                    if inside.contains("'") || inside.contains("\n") || inside.contains("\r") { failed = true; return e }
                    return Expression(.quoted(inside), at: e.offset)
                case .number, .name, .local, .reserved: return e
                case .call(let f, let args): return Expression(.call(f, args.map(filled)), at: e.offset)
                case .point(let a, let b): return Expression(.point(filled(a), filled(b)), at: e.offset)
                case .list(let parts): return Expression(.list(parts.map(filled)), at: e.offset)
                case .index(let v, let k): return Expression(.index(filled(v), filled(k)), at: e.offset)
                case .negate(let a): return Expression(.negate(filled(a)), at: e.offset)
                case .chain(let first, let links):
                    return Expression(.chain(filled(first), links.map(operands: filled)), at: e.offset)
                case .compare(let op, let a, let b): return Expression(.compare(op, filled(a), filled(b)), at: e.offset)
                case .choose(let c, let a, let b): return Expression(.choose(filled(c), filled(a), filled(b)), at: e.offset)
                case .total(let k, let slot, let count, let body): return Expression(.total(k, slot, filled(count), filled(body)), at: e.offset)
                case .gather(let k, let slot, let count, let body): return Expression(.gather(k, slot, filled(count), filled(body)), at: e.offset)
                case .moment(let back, let when, let body): return Expression(.moment(back: back, filled(when), filled(body)), at: e.offset)
                }
            }
            var out = program
            for name in holedLets {
                let l = program.lets[name]!
                out.setLet(name, Program.Let(name: l.name, body: filled(l.body), line: l.line, source: l.source))
            }
            for name in holedFunctions {
                let f = program.functions[name]!
                out.setFunction(name, Program.Function(name: f.name, params: f.params, body: filled(f.body), line: f.line, source: f.source))
            }
            if failed { return nil }
            // Filling changed only holed bodies, each bare hole not `live` made a number and each quoted one a
            // literal, neither of which is a name: so what each definition reads is the template's, less those holes.
            let gone = Set(numbers.keys.map { "$" + $0 })
            out.reaches = program.reaches?.removing(gone)
            out.carryInputs(from: program, less: gone)
            if out.reaches != nil { out.inputsMemo = families.memo(for: gone) }
            return out
        }

        /// Whether `e` holds a hole: a bare `$name`, or a quoted literal with a `$` in it.
        static func holed(_ e: Expression, floor: UInt = Cores.stackFloor()) -> Bool {
            e.contains(where: { x in
                switch x.kind {
                case .name(let s): return s.hole
                case .quoted(let s): return s.contains("$")
                default: return false
                }
            }, floor: floor)
        }

        /// The runs of name characters after each `$` of `s` that is not `$$`, as the filler reads them.
        static func runs(in s: String) -> [String] {
            let chars = Array(s)
            var out: [String] = []
            var i = 0
            func starts(_ c: Character) -> Bool { c == "_" || (c.isASCII && c.isLetter) }
            while i < chars.count {
                if chars[i] == "$", i + 1 < chars.count, chars[i + 1] == "$" { i += 2; continue }
                if chars[i] == "$", i + 1 < chars.count, starts(chars[i + 1]) {
                    var j = i + 1
                    while j < chars.count, starts(chars[j]) || (chars[j].isASCII && chars[j].isNumber) { j += 1 }
                    out.append(String(chars[(i + 1)..<j]))
                    i = j
                    continue
                }
                i += 1
            }
            return out
        }
    }
}
