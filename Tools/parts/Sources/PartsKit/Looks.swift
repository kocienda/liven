import Foundation
import ImageIO

/// The looks at a subject, the `look` lines of its ledger (`Ledger`), a line a look:
///
///     <date> look raw <digest> <construction> held=<n> -- <the user's words>
///     <date> look cold <digest> <construction> 1=yes 2=no … drawn=<picture> secs=<n> cost=<usd> model=<m> -- <the agent's answer>
///     <date> look paired <digest> <construction> pass=<p> round=1|2 pick=a|b|none better=after|before|none drawn=<a>,<b> secs=… -- fault: <its first fault> -- <the answer>
///     <date> look captionless <digest> <construction> pass=<p> real=yes|no drawn=<picture> secs=… -- <the answer>
///
/// Every picture an agent is shown is drawn by the tool in the same process as the look, the moment before it is
/// handed over, and `drawn=` is the digest of each picture's bytes as handed, in order: nothing a looker sees is read
/// from scratch as it lies.
///
/// Any of the three may instead carry `objection=yes` and `-- objection: <why>`: the agent said the picture is not as
/// described, which is recorded as a failing look (a cold look with no yes, a paired look that picks neither, a
/// captionless look that is not real).
///
/// A raw look is the user's, at the first stills of a construction, before any cold look, recorded from their prompt
/// (`UserWord`). The other three are a fresh agent's, which the tool starts, hands the words whole and the pictures
/// under neutral names, and reads back (`LookAgent`): the tool writes the line, and a typed answer is refused. An
/// answer is read from the reply's first lines in the form asked and nothing later counts, so a reply that objects in
/// prose and writes `1=yes` further down is no answer. A look whose agent read no picture, or did not answer in the
/// form asked, records nothing.
public struct Looks {
    public struct Entry {
        public var date: String
        public var kind: String
        public var digest: String
        public var construction: String
        public var rest: String

        /// The words before the agent's answer, where the tool's fields are.
        var head: String { rest.components(separatedBy: " -- ").first ?? rest }

        /// A field the tool wrote, `<key>=<value>`, before the answer.
        public func field(_ key: String) -> String? {
            head.split(separator: " ").first { $0.hasPrefix("\(key)=") }.map { String($0.dropFirst(key.count + 1)) }
        }

        /// A paired look's first fault of the sheet it picked.
        public var fault: String? {
            rest.components(separatedBy: " -- ").dropFirst().first { $0.hasPrefix("fault: ") }.map { String($0.dropFirst(7)) }
        }

        /// Why the look's agent said the picture is not as described, where it did.
        public var objection: String? {
            guard field("objection") == "yes" else { return nil }
            return rest.components(separatedBy: " -- ").dropFirst().first { $0.hasPrefix("objection: ") }.map { String($0.dropFirst(11)) } ?? ""
        }

        /// A cold look's answers by statement.
        public var answers: [Int: Bool] {
            var out: [Int: Bool] = [:]
            for word in head.split(separator: " ") {
                let pair = word.split(separator: "=")
                if pair.count == 2, let number = Int(pair[0]) { out[number] = pair[1] == "yes" }
            }
            return out
        }
    }

    public var entries: [Entry] = []
    let subject: Subject

    public init(subject: Subject) {
        self.subject = subject
        for line in Ledger(subject: subject).lines("look") {
            let words = line.rest.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true).map(String.init)
            guard words.count >= 3 else { continue }
            entries.append(Entry(
                date: line.date, kind: words[0], digest: words[1], construction: words[2], rest: words.count > 3 ? words[3] : ""))
        }
    }

    /// The statements a cold look answers, `list.txt`, a line each.
    public func statements() throws -> [String] {
        let method = try subject.requireMethod()
        let path = "\(method.folder)/list.txt"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            throw PartsError("no \(path): the statements a cold look answers, a line each, eight at most, written before the first look")
        }
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        guard (1...8).contains(lines.count) else { throw PartsError("\(path): wants one to eight statements, has \(lines.count)") }
        return lines
    }

    public func rawStands() -> Bool {
        let construction = subject.construction()
        return entries.contains { $0.kind == "raw" && $0.construction == construction } && rawShortfall() == nil
    }

    /// Where the aim now holds less than it did at the user's last raw look of this construction: what it held then
    /// and what it holds now. A check made to pass by setting things aside is then not the aim the user saw, so a new
    /// raw look is wanted. Nil where it holds as much or more, or the raw look recorded no count.
    public func rawShortfall() -> (then: Int, now: Int)? {
        let construction = subject.construction()
        guard let raw = entries.last(where: { $0.kind == "raw" && $0.construction == construction }),
              let then = raw.field("held").flatMap(Int.init), let method = subject.method()
        else { return nil }
        let now = method.holding().held.count
        return now < then ? (then, now) : nil
    }

    /// The last cold look, where it was of the aim as it stands.
    public func coldStanding() -> Entry? {
        guard let last = entries.last(where: { $0.kind == "cold" }), last.digest == subject.digest() else { return nil }
        return last
    }

    /// The statements that have had two no's on this construction, at two different digests: a third mend of the
    /// same construction is refused.
    public func spent() -> [Int] {
        let construction = subject.construction()
        let cold = entries.filter { $0.kind == "cold" && $0.construction == construction }
        var count: [Int: Set<String>] = [:]
        for entry in cold {
            for (number, yes) in entry.answers where !yes { count[number, default: []].insert(entry.digest) }
        }
        return count.filter { $0.value.count >= 2 }.keys.sorted()
    }

    /// Why a cold look may not be asked for now, or nil.
    public func refusal() throws -> String? {
        let method = try subject.requireMethod()
        if !subject.checkStands() { return "the check has not passed on the aim as it stands: `just parts check \(subject.name)`" }
        if !rawStands() {
            return "the user has not seen this construction raw: show them the stills in \(method.stills)/, with what you see wrong; their answer, `/part \(subject.name) raw: <their words>`, is recorded from their prompt"
        }
        if let last = entries.last(where: { $0.kind == "cold" }), last.digest == subject.digest(), last.objection == nil {
            return "a cold look of the aim as it stands is already recorded; change it before asking again"
        }
        let spent = spent()
        if !spent.isEmpty {
            let list = try statements()
            let names = spent.map { "\($0) (\(list.indices.contains($0 - 1) ? list[$0 - 1] : "?"))" }.joined(separator: "; ")
            return "two mends of this construction did not turn a no: statement \(names). Mending it a third time is refused. Change the construction (\(method.constructionHint)) and show the user the new one raw, or send the baton back: `just parts state \(subject.name) back <step> \"<why>\"`"
        }
        return nil
    }

    /// The words a cold look's agent is given, whole, `{judge}` standing for where its picture is put.
    public func coldPrompt() throws -> String {
        let list = try statements().enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        return """
        Read the picture at {judge}. Each row is one view: on the left a rough model of a \(subject.name), on the right a photograph of a real one. For each statement below, answer yes or no for the model, judging it against the photograph, and name the row that decided a no. Judge only the large shape; the model is rough on purpose. Give your answers first, one a line and nothing before them, as `<number>=yes` or `<number>=no`, then your reasons. If the picture is not as described, write instead on the first line `objection: <what is wrong with the picture>`, and no answer.

        \(list)
        """
    }

    /// The words a paired look's agent is given, whole: two sheets under the names `a` and `b`, in the order the
    /// ledger's `pair` line keeps and the agent never learns.
    public func pairedPrompt() -> String {
        """
        Read the two pictures at {a} and {b}; call them A and B. In each, every row is one view: a rough model of a \(subject.name) beside photographs of a real one. Which picture's model looks more like the real thing? Judge only the large shape. Answer on the first line `pick=a`, `pick=b`, or `pick=none` where neither looks more real than the other, on the second line `fault: <the one fault that most keeps the picked model, or with none both, from looking real, in one sentence>`, then your reasons. If the pictures are not as described, write instead on the first line `objection: <what is wrong with them>`, and no pick.
        """
    }

    /// The words a captionless look's agent is given, whole: no caption, no name, no subject.
    public static let captionlessPrompt = """
        Read the picture at {picture}. On the first line, in one sentence, say what it is a picture of. On the second line, write `real=yes` if it looks like a real thing of that kind, or `real=no` if it does not. If there is no picture there to judge, write instead on the first line `objection: <what is wrong with it>`.
        """

    /// The lines of a reply as the tool reads an answer: blank lines skipped, and markdown's backticks, stars and a
    /// list's leading dash trimmed. Only the first of them are read.
    static func leading(_ text: String) -> [String] {
        text.components(separatedBy: "\n").map { line -> String in
            var line = line.trimmingCharacters(in: CharacterSet(charactersIn: " \t`*"))
            if line.hasPrefix("- ") { line = String(line.dropFirst(2)).trimmingCharacters(in: CharacterSet(charactersIn: " \t`*")) }
            return line
        }.filter { !$0.isEmpty }
    }

    /// The agent's objection, where the reply's first line is `objection: <why>`.
    static func objection(_ lines: [String]) -> String? {
        guard let first = lines.first, first.lowercased().hasPrefix("objection:") else { return nil }
        let why = first.dropFirst(10).trimmingCharacters(in: .whitespaces)
        return why.isEmpty ? nil : why
    }

    /// Runs a cold look of the aim as it stands: refused where the chain forbids it, else the aim's judge sheet is
    /// drawn now (`draw`, which writes it), the agent is handed it and the list, and its answers to every statement are
    /// written to the ledger.
    @discardableResult
    public mutating func cold(agent: LookAgent, date: String, draw: () throws -> Void) throws -> Entry {
        if let refusal = try refusal() { throw PartsError("look refused: \(refusal)") }
        let judge = "\(subject.scratch)/judge.png"
        try? FileManager.default.removeItem(atPath: judge)
        try draw()
        guard FileManager.default.fileExists(atPath: judge) else { throw PartsError("look refused: the judge sheet \(judge) was not drawn") }
        let drawn = Self.drawn([judge])
        let count = try statements().count
        let reply = try agent.look(prompt: try coldPrompt(), pictures: [("judge", judge)])
        let lines = Self.leading(reply.text)
        if let why = Self.objection(lines) {
            return try record("cold", reply, fields: ["objection=yes", drawn], said: ["objection: \(why)"], needs: true, date: date)
        }
        var answers: [Int: String] = [:]
        for line in lines.prefix(count) {
            let words = (line.split(separator: " ").first ?? "").split(separator: "=")
            if words.count == 2, let number = Int(words[0]), (1...count).contains(number), answers[number] == nil,
               words[1] == "yes" || words[1] == "no" { answers[number] = String(words[1]) }
        }
        return try record("cold", reply, fields: (1...count).map { "\($0)=\(answers[$0] ?? "")" } + [drawn], needs: answers.count == count, date: date)
    }

    /// Runs the paired look of a pass: the two judge sheets `Passes.keep` has just drawn and paired as `a.png` and
    /// `b.png`, handed in under the names `a` and `b`; its pick is turned into which pass won by the ledger's `pair`
    /// line. Only `keep` calls it, in the same process as the drawing. A pass has one look for each order it was
    /// paired in, `round=1` and, where `keep` pairs it again the other way round, `round=2`: a looker that favors a
    /// place, the first picture or the second, picks different passes in the two.
    @discardableResult
    mutating func paired(pass: String, agent: LookAgent, date: String) throws -> Entry {
        let folder = Sheets(subject: subject).folder(pass)
        let orders = Ledger(subject: subject).lines("pair").filter { $0.rest.hasPrefix("\(pass) ") }
        guard let order = orders.last,
              let aIs = order.rest.split(separator: " ").last.map({ String($0.dropFirst(2)) })
        else { throw PartsError("look refused: no pair is recorded for the pass `\(pass)`: `just parts pair \(subject.name) <before> \(pass)`") }
        let looked = entries.filter { $0.kind == "paired" && $0.field("pass") == pass }.count
        if looked >= orders.count {
            throw PartsError("look refused: a paired look of the pass `\(pass)` is already recorded for each order it was paired in")
        }
        let round = "round=\(looked + 1)"
        let drawn = Self.drawn(["\(folder)/a.png", "\(folder)/b.png"])
        let reply = try agent.look(prompt: pairedPrompt(), pictures: [("a", "\(folder)/a.png"), ("b", "\(folder)/b.png")])
        let lines = Self.leading(reply.text)
        if let why = Self.objection(lines) {
            return try record("paired", reply, fields: ["pass=\(pass)", round, "pick=none", "better=none", "objection=yes", drawn],
                              said: ["fault: objection: \(why)", "objection: \(why)"], needs: true, date: date)
        }
        let pick = lines.first.flatMap { ["pick=a", "pick=b", "pick=none"].contains($0) ? String($0.dropFirst(5)) : nil }
        let fault = lines.dropFirst().first.flatMap { $0.hasPrefix("fault:") ? $0.dropFirst(6).trimmingCharacters(in: .whitespaces) : nil } ?? ""
        let better = pick.map { $0 == "none" ? "none" : $0 == "a" ? aIs : (aIs == "after" ? "before" : "after") } ?? ""
        return try record("paired", reply, fields: ["pass=\(pass)", round, "pick=\(pick ?? "")", "better=\(better)", drawn],
                          said: ["fault: \(fault)"], needs: pick != nil && !fault.isEmpty, date: date)
    }

    /// Runs the captionless look of a pass: the picture of the model alone, with no word of what it is, drawn now from
    /// the model as it stands (`draw`, which draws the pass's pictures). The model stands as the pass only while no
    /// pass is in flight and no later pass was kept, so the look is refused otherwise.
    @discardableResult
    public mutating func captionless(pass: String, agent: LookAgent, date: String, draw: (String) throws -> Void) throws -> Entry {
        let alone = "\(Sheets(subject: subject).folder(pass))/alone.png"
        if entries.contains(where: { $0.kind == "captionless" && $0.field("pass") == pass }) {
            throw PartsError("look refused: a captionless look of the pass `\(pass)` is already recorded")
        }
        let passes = Passes(subject: subject)
        if let flight = passes.inFlight {
            throw PartsError("look refused: the pass `\(flight.name)` is in flight, so the model file is not the pass `\(pass)`; keep or drop it first")
        }
        if let kept = passes.lastKept, kept.name != pass {
            throw PartsError("look refused: the model file stands as the last kept pass, `\(kept.name)`, not `\(pass)`")
        }
        try? FileManager.default.removeItem(atPath: alone)
        try draw(pass)
        guard FileManager.default.fileExists(atPath: alone) else { throw PartsError("look refused: the picture of the model alone \(alone) was not drawn") }
        let drawn = Self.drawn([alone])
        let reply = try agent.look(prompt: Self.captionlessPrompt, pictures: [("picture", alone)])
        let lines = Self.leading(reply.text)
        if let why = Self.objection(lines) {
            return try record("captionless", reply, fields: ["pass=\(pass)", "real=no", "objection=yes", drawn],
                              said: ["objection: \(why)"], needs: true, date: date)
        }
        let real = lines.count >= 2 && (lines[1] == "real=yes" || lines[1] == "real=no") ? lines[1] : nil
        return try record("captionless", reply, fields: ["pass=\(pass)", real ?? "real=", drawn], needs: real != nil, date: date)
    }

    /// The `drawn=` field: the digest of each picture's bytes, in the order the agent is handed them.
    static func drawn(_ pictures: [String]) -> String {
        "drawn=" + pictures.map(Passes.digest).joined(separator: ",")
    }

    /// Writes the user's raw look, their words whole, from their own prompt (`UserWord`) and nowhere else.
    mutating func recordRaw(_ words: String, date: String) throws {
        var ledger = Ledger(subject: subject)
        let held = subject.method().map { "held=\($0.holding().held.count) -- " } ?? ""
        try ledger.append("look", "raw \(subject.digest()) \(subject.construction()) \(held)\(words)", date: date)
        self = Looks(subject: subject)
    }

    /// Writes an agent's look to the ledger: refused where it read no picture or did not answer in the form asked,
    /// so nothing is recorded but what an agent was seen to do. `said` are the parts of its answer the tool read out,
    /// each written before the answer whole.
    mutating func record(_ kind: String, _ reply: AgentReply, fields: [String], said: [String] = [], needs answered: Bool, date: String) throws -> Entry {
        guard reply.readPictures else { throw PartsError("the look's agent did not read every picture it was handed; nothing is recorded. It said: \(reply.text)") }
        guard answered else { throw PartsError("the look's agent did not answer in the form asked; nothing is recorded. It said: \(reply.text)") }
        let measured = String(format: "secs=%.1f cost=%.4f model=%@", reply.seconds, reply.costUSD, reply.model.isEmpty ? "unknown" : reply.model)
        let answer = said + [reply.text.replacingOccurrences(of: "\n", with: " ")]
        var ledger = Ledger(subject: subject)
        try ledger.append("look", "\(kind) \(subject.digest()) \(subject.construction()) \((fields + [measured]).joined(separator: " ")) -- \(answer.joined(separator: " -- "))", date: date)
        self = Looks(subject: subject)
        return entries.last!
    }
}

/// A step's gate: what must be true before the state moves on from it. A gate's answer is a list of what is not. The
/// generic check of the step's section holds for every kind; what more a step asks is looked up by its kind and name.
public enum Gate {
    public static func faults(step: Step, subject: Subject, baton: Baton, running: Bool = false) -> [String] {
        if subject.kind == .map { return MapGates.faults(step: step, subject: subject, baton: baton) }
        var out = baton.faults(in: step) + length(step, baton: baton)
        switch (subject.kind.name, step.name) {
        case ("part", "gather"): out += gather(subject, baton: baton)
        case ("part", "look"): out += look(subject)
        case ("part", "measure"): out += measure(subject)
        case ("part", "visualize"): out += visualize(subject)
        case ("part", "design"): out += design(subject, baton: baton)
        case ("part", "block"): out += MapGates.blockWaitsOnSkeleton(subject, baton: baton) + rawStop(step, subject: subject)
        default: break
        }
        if step.builds { out += building(step, subject: subject, baton: baton, running: running && out.isEmpty) }
        return out
    }

    /// A raw stop's gate: the user's raw look of the first form, recorded from their own prompt in this stay at the
    /// step, and not one from an earlier stay.
    static func rawStop(_ step: Step, subject: Subject) -> [String] {
        guard step.raw, Ledger(subject: subject).rawLook(in: step, kind: subject.kind) == nil else { return [] }
        return ["the user has not given their raw look of the \(step.title.lowercased())'s first form in this stay: show it to them, and their answer, `/part \(subject.spoken) raw: <their words>`, is recorded from their prompt"]
    }

    /// Every photographs folder section 1 names holds at least one picture, and it names one.
    static func gather(_ subject: Subject, baton: Baton) -> [String] {
        let photos = "scratch/\(subject.name)/photos/"
        let folders = baton.named(in: subject.kind.step("gather")).filter { $0.hasPrefix(photos) }
        if folders.isEmpty { return ["section 1 names no folder of photographs under `\(photos)`"] }
        return folders.compactMap { folder in
            let inside = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
            return inside.contains { picture("\(folder)/\($0)") } ? nil : "`\(folder)` holds no photograph"
        }
    }

    /// Every declared view has its chosen photograph.
    static func look(_ subject: Subject) -> [String] {
        if subject.views.isEmpty { return ["\(subject.spec) declares no view: a `view <name>` line for each view a photograph is chosen for"] }
        return subject.views.compactMap { view in
            guard let file = subject.file(in: subject.pairs, for: view) else {
                return "the view `\(view)` has no chosen photograph \(subject.pairs)/\(view).<ext>"
            }
            return picture(file) ? nil : "the chosen photograph \(file) is not a picture"
        }
    }

    /// Whether a file reads as a picture.
    static func picture(_ path: String) -> Bool {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return false }
        return CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
    }

    /// Design's trial members: at least one, under the subject's `small/` folder, named in its section.
    static func design(_ subject: Subject, baton: Baton) -> [String] {
        let small = "scratch/\(subject.name)/small/"
        if baton.named(in: subject.kind.step("design")).contains(where: { $0.hasPrefix(small) && $0 != small }) { return [] }
        return ["section 5 names no trial member under `\(small)`: each thing the construction leans on is tried there first"]
    }

    /// Every declared view has its traced contours, and they trace a curve.
    static func measure(_ subject: Subject) -> [String] {
        if subject.views.isEmpty { return ["\(subject.spec) declares no view"] }
        var out: [String] = []
        for view in subject.views {
            let path = "\(subject.contours)/\(view).txt"
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
                out.append("the declared view `\(view)` has no contour file \(path)")
                continue
            }
            do {
                let curves = try ContourFile(text: text, file: path).curves
                if curves.isEmpty { out.append("\(path): traces no curve") }
                for curve in curves where curve.points.count < 2 { out.append("\(path): `\(curve.name)` traces \(curve.points.count) points") }
            } catch { out.append("\(error)") }
        }
        return out
    }

    static func visualize(_ subject: Subject) -> [String] {
        guard subject.method() != nil else { return ["\(subject.spec) names no method: add `method <method>`, one of \(Methods.names.joined(separator: ", "))"] }
        var out: [String] = []
        let looks = Looks(subject: subject)
        if !subject.checkStands() { out.append("the check has not passed on the aim as it stands: `just parts check \(subject.name)`") }
        if let short = looks.rawShortfall() {
            out.append("the check holds \(short.now), less than the \(short.then) it held at the user's raw look: a new raw look is wanted")
        } else if !looks.rawStands() {
            out.append("the user has not seen this construction raw")
        } else if Ledger(subject: subject).rawLook(in: subject.kind.step("visualize"), kind: subject.kind) == nil {
            out.append("the user's raw look of this construction was given in an earlier stay at Visualize; a raw look stands for its stay alone, so a new one is wanted")
        }
        if let cold = looks.coldStanding() {
            if let why = cold.objection {
                out.append("the last cold look objected that its picture is not as described: \(why)")
                return out
            }
            let count = (try? looks.statements().count) ?? 0
            let answers = cold.answers
            for number in 1...max(count, 1) where answers[number] != true {
                out.append("the last cold look did not say yes to statement \(number)")
            }
        } else {
            out.append("no cold look is recorded of the aim as it stands: `just parts look \(subject.name) cold`, which runs it")
        }
        if !picture("\(subject.scratch)/judge.png") { out.append("no judge sheet \(subject.scratch)/judge.png") }
        return out
    }

    /// The one next thing to do, from what is on disk.
    public static func next(subject: Subject) throws -> [String] {
        let (baton, standing) = try Ledger.agreeing(subject)
        switch standing {
        case .done:
            return ["\(subject.name): done."]
        case .forUser(let step):
            var out = [
                "\(subject.name): \(step.title), waiting on the user. Run nothing.",
                "Their answer is their own prompt, `/part \(subject.spoken) approved` or `/part \(subject.spoken) faults: <the faults>`, which its hook records; no command of yours records it.",
            ]
            if step.builds { out.insert(contentsOf: aloneFirst(step, subject: subject), at: 1) }
            if let word = Ledger(subject: subject).lastWord(in: step, kind: subject.kind) { out.append(said(word)) }
            return out
        case .at(let step):
            var out = ["\(subject.name): \(step.title). Its page: \(step.page)"]
            if let word = Ledger(subject: subject).lastWord(in: step, kind: subject.kind) { out.append(said(word)) }
            if subject.kind.name == "part", step.name == "visualize", let action = visualizeRung(subject) {
                out.append("Next: \(action)")
                return out
            }
            if step.builds {
                let passes = Passes(subject: subject)
                out += passes.status()
                if passes.inFlight != nil || passes.stall != nil { return out }
                if step.raw, Ledger(subject: subject).rawLook(in: step, kind: subject.kind) == nil,
                   let kept = passes.passes(in: step).last(where: { $0.end == "keep" }) {
                    let alone = "\(Sheets(subject: subject).folder(kept.name))/alone.png"
                    out.append("STOP for the user's raw look of the \(step.title.lowercased())'s first form, before any more passes: show them the model alone, \(alone), by path, say plainly what you see wrong, and ask nothing else. Their answer is their own prompt, `/part \(subject.spoken) raw: <their words>`, which its hook records.")
                    return out
                }
            }
            let faults = Gate.faults(step: step, subject: subject, baton: baton)
            if faults.isEmpty {
                out.append(step.name == "close"
                    ? "Next: `just parts state \(subject.name) pass`, which runs \(closeChecks.map { "`\($0)`" }.joined(separator: ", ")) itself and moves it to Close, for the user, only where all are green; the user's word ends it."
                    : "Next: its gate passes. `just parts state \(subject.name) pass`, then stop.")
            } else {
                out.append("Next: carry out the page. Its gate, `just parts state \(subject.name) pass`, now refuses for:")
                out += faults.map { "  - \($0)" }
            }
            return out
        }
    }

    /// The user's word as `next` prints it back, whole.
    static func said(_ word: Ledger.Line) -> String {
        let verb = word.rest.prefix { $0 != " " }
        let words = word.rest.dropFirst(verb.count).trimmingCharacters(in: .whitespaces)
        return "The user's last word in this step, \(verb), \(word.date): \(words.isEmpty ? "(no words)" : words)"
    }

    static func visualizeRung(_ subject: Subject) -> String? {
        guard let method = subject.method() else { return "choose the method that makes the aim: `method <method>` in \(subject.spec), one of \(Methods.names.joined(separator: ", "))." }
        if let rung = method.nextRung() { return rung }
        let looks = Looks(subject: subject)
        if let short = looks.rawShortfall() {
            let showing = method.rawShowing().map { "\n  - \($0)" }.joined()
            return "STOP for a new raw look: the check now holds \(short.now) of the aim, less than the \(short.then) it held at the user's raw look, so a check that passes is not of the aim they saw. Show them the stills in \(method.stills)/ by path, and this, whole:\(showing)\nSay what was set aside since and why, and ask nothing else. Their answer is their own prompt, `/part \(subject.name) raw: <their words>`, which its hook records."
        }
        if !looks.rawStands() {
            let showing = method.rawShowing().map { "\n  - \($0)" }.joined()
            return "STOP for the user's raw look, now, before any check is made to pass. Show them the stills in \(method.stills)/ by path, and this, whole:\(showing)\nSay plainly what you see wrong, and ask nothing else. Their answer is their own prompt, `/part \(subject.name) raw: <their words>`, which its hook records."
        }
        if !subject.checkStands() { return "`just parts check \(subject.name)`, and mend the aim until it passes, by what the user said at their raw look." }
        if !FileManager.default.fileExists(atPath: "\(method.folder)/list.txt") {
            return "write the list, \(method.folder)/list.txt: eight statements at most, a line each."
        }
        if looks.coldStanding() == nil { return "`just parts look \(subject.name) cold`: the tool runs the cold look and records it." }
        if let why = looks.coldStanding()?.objection {
            return "the cold look objected that its picture is not as described: \(why). Mend what the judge sheet is drawn from (\(subject.spec), the views' photographs), then `just parts look \(subject.name) cold` again, which draws it afresh."
        }
        return nil
    }
}
