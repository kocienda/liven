import Foundation
import ImageIO

/// The looks at a subject, the `look` lines of its ledger (`Ledger`), a line a look:
///
///     <date> look raw <digest> <construction> <the user's words>
///     <date> look cold <digest> <construction> 1=yes 2=no … secs=<n> cost=<usd> model=<m> -- <the agent's answer>
///     <date> look paired <digest> <construction> pass=<p> pick=a|b better=after|before secs=… -- fault: <its first fault> -- <the answer>
///     <date> look captionless <digest> <construction> pass=<p> real=yes|no secs=… -- <the answer>
///
/// A raw look is the user's, at the first stills of a construction, before any cold look, recorded from their prompt
/// (`UserWord`). The other three are a fresh agent's, which the tool starts, hands the words whole and the pictures
/// under neutral names, and reads back (`LookAgent`): the tool writes the line, and a typed answer is refused. A look
/// whose agent read no picture, or did not answer in the form asked, records nothing.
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
        return entries.contains { $0.kind == "raw" && $0.construction == construction }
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
        if let last = entries.last(where: { $0.kind == "cold" }), last.digest == subject.digest() {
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
        Read the picture at {judge}. Each row is one view: on the left a rough model of a \(subject.name), on the right a photograph of a real one. For each statement below, answer yes or no for the model, judging it against the photograph, and name the row that decided a no. Judge only the large shape; the model is rough on purpose. Give your answers first, one a line, as `<number>=yes` or `<number>=no`, then your reasons.

        \(list)
        """
    }

    /// The words a paired look's agent is given, whole: two sheets under the names `a` and `b`, in the order the
    /// ledger's `pair` line keeps and the agent never learns.
    public func pairedPrompt() -> String {
        """
        Read the two pictures at {a} and {b}; call them A and B. In each, every row is one view: a rough model of a \(subject.name) beside photographs of a real one. Which picture's model looks more like the real thing? Judge only the large shape. Answer on the first line `pick=a` or `pick=b`, on the second line `fault: <the one fault that most keeps the picked model from looking real, in one sentence>`, then your reasons.
        """
    }

    /// The words a captionless look's agent is given, whole: no caption, no name, no subject.
    public static let captionlessPrompt = """
        Read the picture at {picture}. In one sentence, say what it is a picture of. Then, on a line of its own, write `real=yes` if it looks like a real thing of that kind, or `real=no` if it does not.
        """

    /// Runs a cold look of the aim as it stands: refused where the chain forbids it, else the agent is handed the
    /// aim's judge sheet and the list, and its answers to every statement are written to the ledger.
    @discardableResult
    public mutating func cold(agent: LookAgent, date: String) throws -> Entry {
        if let refusal = try refusal() { throw PartsError("look refused: \(refusal)") }
        let judge = "\(subject.scratch)/judge.png"
        guard FileManager.default.fileExists(atPath: judge) else { throw PartsError("look refused: no judge sheet \(judge): `just parts sheet \(subject.name)`") }
        let count = try statements().count
        let reply = try agent.look(prompt: try coldPrompt(), pictures: [("judge", judge)])
        var answers: [Int: String] = [:]
        for line in reply.text.components(separatedBy: "\n") {
            let words = line.trimmingCharacters(in: CharacterSet(charactersIn: " `*-")).split(separator: "=")
            if words.count == 2, let number = Int(words[0]), (1...count).contains(number), answers[number] == nil,
               words[1] == "yes" || words[1] == "no" { answers[number] = String(words[1]) }
        }
        return try record("cold", reply, fields: (1...count).map { "\($0)=\(answers[$0] ?? "")" }, needs: answers.count == count, date: date)
    }

    /// Runs the paired look of a pass: the two judge sheets `parts pair` put as `a.png` and `b.png`, handed in under
    /// the names `a` and `b`; its pick is turned into which pass won by the ledger's `pair` line.
    @discardableResult
    public mutating func paired(pass: String, agent: LookAgent, date: String) throws -> Entry {
        let folder = Sheets(subject: subject).folder(pass)
        guard let order = Ledger(subject: subject).lines("pair").last(where: { $0.rest.hasPrefix("\(pass) ") }),
              let aIs = order.rest.split(separator: " ").last.map({ String($0.dropFirst(2)) })
        else { throw PartsError("look refused: no pair is recorded for the pass `\(pass)`: `just parts pair \(subject.name) <before> \(pass)`") }
        if entries.contains(where: { $0.kind == "paired" && $0.field("pass") == pass }) {
            throw PartsError("look refused: a paired look of the pass `\(pass)` is already recorded")
        }
        let reply = try agent.look(prompt: pairedPrompt(), pictures: [("a", "\(folder)/a.png"), ("b", "\(folder)/b.png")])
        let lines = reply.text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " `*")) }
        let pick = lines.first { $0 == "pick=a" || $0 == "pick=b" }.map { String($0.dropFirst(5)) }
        let fault = lines.first { $0.hasPrefix("fault:") }.map { $0.dropFirst(6).trimmingCharacters(in: .whitespaces) } ?? ""
        let better = pick.map { $0 == "a" ? aIs : (aIs == "after" ? "before" : "after") } ?? ""
        return try record("paired", reply, fields: ["pass=\(pass)", "pick=\(pick ?? "")", "better=\(better)"],
                          fault: fault, needs: pick != nil && !fault.isEmpty, date: date)
    }

    /// Runs the captionless look of a pass: the picture of the model alone, with no word of what it is.
    @discardableResult
    public mutating func captionless(pass: String, agent: LookAgent, date: String) throws -> Entry {
        let alone = "\(Sheets(subject: subject).folder(pass))/alone.png"
        guard FileManager.default.fileExists(atPath: alone) else {
            throw PartsError("look refused: no picture of the model alone \(alone): `just parts sheet \(subject.name) \(pass)`")
        }
        if entries.contains(where: { $0.kind == "captionless" && $0.field("pass") == pass }) {
            throw PartsError("look refused: a captionless look of the pass `\(pass)` is already recorded")
        }
        let reply = try agent.look(prompt: Self.captionlessPrompt, pictures: [("picture", alone)])
        let real = reply.text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " `*")) }
            .first { $0 == "real=yes" || $0 == "real=no" }
        return try record("captionless", reply, fields: ["pass=\(pass)", real ?? "real="], needs: real != nil, date: date)
    }

    /// Writes the user's raw look, their words whole, from their own prompt (`UserWord`) and nowhere else.
    mutating func recordRaw(_ words: String, date: String) throws {
        var ledger = Ledger(subject: subject)
        try ledger.append("look", "raw \(subject.digest()) \(subject.construction()) \(words)", date: date)
        self = Looks(subject: subject)
    }

    /// Writes an agent's look to the ledger: refused where it read no picture or did not answer in the form asked,
    /// so nothing is recorded but what an agent was seen to do.
    mutating func record(_ kind: String, _ reply: AgentReply, fields: [String], fault: String? = nil, needs answered: Bool, date: String) throws -> Entry {
        guard reply.readPictures else { throw PartsError("the look's agent did not read every picture it was handed; nothing is recorded. It said: \(reply.text)") }
        guard answered else { throw PartsError("the look's agent did not answer in the form asked; nothing is recorded. It said: \(reply.text)") }
        let measured = String(format: "secs=%.1f cost=%.4f model=%@", reply.seconds, reply.costUSD, reply.model.isEmpty ? "unknown" : reply.model)
        let answer = (fault.map { ["fault: \($0)"] } ?? []) + [reply.text.replacingOccurrences(of: "\n", with: " ")]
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
        case ("part", "block"): out += MapGates.blockWaitsOnSkeleton(subject, baton: baton)
        default: break
        }
        if step.builds { out += building(step, subject: subject, baton: baton, running: running && out.isEmpty) }
        return out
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
        if !looks.rawStands() { out.append("the user has not seen this construction raw") }
        if let cold = looks.coldStanding() {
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
            }
            let faults = Gate.faults(step: step, subject: subject, baton: baton)
            if faults.isEmpty {
                out.append(step.name == "close"
                    ? "Next: `just parts state \(subject.name) pass`, which runs \(closeChecks.map { "`\($0)`" }.joined(separator: ", ")) itself and moves on only where all are green."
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
        if !looks.rawStands() {
            let showing = method.rawShowing().map { "\n  - \($0)" }.joined()
            return "STOP for the user's raw look, now, before any check is made to pass. Show them the stills in \(method.stills)/ by path, and this, whole:\(showing)\nSay plainly what you see wrong, and ask nothing else. Their answer is their own prompt, `/part \(subject.name) raw: <their words>`, which its hook records."
        }
        if !subject.checkStands() { return "`just parts check \(subject.name)`, and mend the aim until it passes, by what the user said at their raw look." }
        if !FileManager.default.fileExists(atPath: "\(method.folder)/list.txt") {
            return "write the list, \(method.folder)/list.txt: eight statements at most, a line each."
        }
        if !FileManager.default.fileExists(atPath: "\(subject.scratch)/judge.png") { return "draw the judge sheet, \(subject.scratch)/judge.png." }
        if looks.coldStanding() == nil { return "`just parts look \(subject.name) cold`: the tool runs the cold look and records it." }
        return nil
    }
}
