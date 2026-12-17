import Foundation

/// A subject's ledger, `parts/<subject>.ledger`: tracked, beside its baton, a line a thing the chain records, oldest
/// first:
///
///     <date> state <from> -> <to>
///     <date> check pass|fail <digest>
///     <date> look raw|cold <digest> <construction> <the rest>
///     <date> word approved|faults|raw <the user's words, whole>
///     <date> pair <after> <before> a=before|after   which pass's judge sheet the paired look's `a.png` is (`Sheets.pair`)
///     <date> pass begin|keep|drop|diagnosis …        a building step's passes and diagnoses (`Passes`)
///
/// It is written by the tool alone, and the PreToolUse hook denies an edit of it (`Hook`). The baton's state line is a
/// copy the tool keeps in step with the ledger's last move: where the two differ the baton was changed by some other
/// route, and `next`, `state`, `look` and `hold` refuse until it is put back (`Ledger.agreeing`).
public struct Ledger {
    public struct Line: Equatable {
        public var date: String
        public var kind: String
        public var rest: String
    }

    public let path: String
    public private(set) var lines: [Line] = []

    public init(path: String) {
        self.path = path
        let text = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
        for raw in text.components(separatedBy: "\n") {
            let words = raw.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true).map(String.init)
            guard words.count == 3 else { continue }
            lines.append(Line(date: words[0], kind: words[1], rest: words[2]))
        }
    }

    public init(subject: Subject) { self.init(path: subject.ledger) }

    public func lines(_ kind: String) -> [Line] { lines.filter { $0.kind == kind } }

    public mutating func append(_ kind: String, _ rest: String, date: String) throws {
        let line = Line(date: date, kind: kind, rest: rest.replacingOccurrences(of: "\n", with: " "))
        let text = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "") + "\(line.date) \(line.kind) \(line.rest)\n"
        try text.write(toFile: path, atomically: true, encoding: .utf8)
        lines.append(line)
    }

    /// Carries a subject begun before the ledger onto it, once, running no step: one state line from its kind's first
    /// step to where its baton stands, then each look of the old ledger of looks (`<date> raw|cold <digest>
    /// <construction> <the rest>`, a line a look) under its own date, a raw look with the user's word beside it. A
    /// subject that already has a ledger, or whose baton stands at its first step, is refused.
    public static func carry(_ subject: Subject, looks old: String, date: String) throws -> [String] {
        guard (try? String(contentsOfFile: subject.ledger, encoding: .utf8))?.isEmpty ?? true else {
            throw PartsError("\(subject.ledger) is already begun; a subject is carried onto its ledger once")
        }
        let standing = try Baton(subject: subject).standing()
        guard standing != .at(subject.kind.steps[0]) else {
            throw PartsError("\(subject.baton) stands at its first step; there is nothing to carry")
        }
        guard let text = try? String(contentsOfFile: old, encoding: .utf8) else { throw PartsError("no \(old)") }
        var ledger = Ledger(path: subject.ledger)
        try ledger.append("state", "\(subject.kind.steps[0].title) -> \(standing.text)", date: date)
        var out = ["\(subject.ledger): state \(subject.kind.steps[0].title) -> \(standing.text)"]
        for raw in text.components(separatedBy: "\n") where !raw.trimmingCharacters(in: .whitespaces).isEmpty {
            let words = raw.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true).map(String.init)
            guard words.count == 5, ["raw", "cold"].contains(words[1]) else { throw PartsError("\(old): `\(raw)` is no look") }
            if words[1] == "raw" { try ledger.append("word", "raw \(words[4])", date: words[0]) }
            try ledger.append("look", words[1...].joined(separator: " "), date: words[0])
            out.append("\(subject.ledger): look \(words[1]) of the construction \(words[3]), \(words[0])")
        }
        return out
    }

    /// The state the ledger last moved the subject to; with no move recorded, its kind's first step.
    public func standing(kind: Kind) throws -> Standing {
        guard let last = lines("state").last else { return .at(kind.steps[0]) }
        guard let arrow = last.rest.range(of: " -> ", options: .backwards),
              let standing = Standing(String(last.rest[arrow.upperBound...]), kind: kind)
        else { throw PartsError("\(path): its last state line, `\(last.rest)`, names no state") }
        return standing
    }

    /// The user's last word since the subject came to a step from another, or nil: what `next` prints back until the
    /// step ends. A word that moved the subject into the step, an approval of the one before, is not counted.
    public func lastWord(in step: Step, kind: Kind) -> Line? {
        lines[(start(of: step, kind: kind) + 1)...].last { $0.kind == "word" }
    }

    /// The index of the state line that last brought the subject to a step from another, or -1 where none did: what
    /// was recorded after it was recorded in this stay at the step.
    public func start(of step: Step, kind: Kind) -> Int {
        func stepOf(_ text: Substring) -> Step? {
            switch Standing(String(text), kind: kind) {
            case .at(let found), .forUser(let found): return found
            default: return nil
            }
        }
        var start = -1
        for (index, line) in lines.enumerated() where line.kind == "state" {
            guard let arrow = line.rest.range(of: " -> ", options: .backwards) else { continue }
            if stepOf(line.rest[arrow.upperBound...]) == step, stepOf(line.rest[..<arrow.lowerBound]) != step { start = index }
        }
        return start
    }

    /// The last check recorded: whether it passed, and the digest of the aim it read.
    public var lastCheck: (passed: Bool, digest: String)? {
        guard let last = lines("check").last else { return nil }
        let words = last.rest.split(separator: " ").map(String.init)
        guard words.count == 2 else { return nil }
        return (words[0] == "pass", words[1])
    }

    /// Records a check's verdict on the aim as it stands, unless the last check line already says the same of it, so
    /// a check run again and again while the aim is mended adds a line only when its answer changes.
    public mutating func recordCheck(passed: Bool, digest: String, date: String) throws {
        if let last = lastCheck, last.passed == passed, last.digest == digest { return }
        try append("check", "\(passed ? "pass" : "fail") \(digest)", date: date)
    }

    /// The baton, where its state line says what the ledger's last move says; else a refusal naming both.
    public static func agreeing(_ subject: Subject) throws -> (Baton, Standing) {
        let baton = try Baton(subject: subject)
        let recorded = try Ledger(subject: subject).standing(kind: subject.kind)
        let written = try? baton.standing()
        guard written == recorded else {
            let says = written.map { "`\($0.text)`" } ?? "a state that is no state"
            throw PartsError("\(baton.path) says \(says), but the ledger \(subject.ledger) last moved it to `\(recorded.text)`: the state line was changed by some other route than `just parts state`. Put it back to `\(recorded.text)`; nothing else is done until it is.")
        }
        return (baton, recorded)
    }

    /// Moves a subject's state by one of the user's or the gate's verbs, writing the baton and then the ledger. A
    /// gate that refuses throws its faults, a line each. `approved` and `faults` are the user's word and move only
    /// `byUser`, from the prompt's hook (`UserWord`); asked by a command they refuse.
    @discardableResult
    public static func move(_ subject: Subject, verb: String, _ arguments: [String], date: String, byUser: Bool = false) throws -> (from: Standing, to: Standing) {
        if UserWord.verbs.contains(verb), !byUser { throw PartsError(UserWord.refusal(subject, verb: verb)) }
        var (baton, standing) = try agreeing(subject)
        let kind = subject.kind
        switch (verb, standing) {
        case ("pass", .at(let step)):
            let faults = Gate.faults(step: step, subject: subject, baton: baton, running: true)
            if !faults.isEmpty {
                throw PartsError((faults.map { "FAIL \($0)" } + ["\(step.title)'s gate refuses; the state stays `\(standing.text)`"]).joined(separator: "\n"))
            }
            try baton.set(step.asksUser ? .forUser(step) : kind.next(after: step).map { .at($0) } ?? .done)
            if step.builds { try? FileManager.default.removeItem(atPath: "scratch/building.txt") }
        case ("approved", .forUser(let step)):
            try baton.set(kind.next(after: step).map { .at($0) } ?? .done)
        case ("faults", .forUser(let step)):
            try baton.set(.at(step))
        case ("back", .at(let step)), ("back", .forUser(let step)):
            guard arguments.count == 2, let to = kind.step(named: arguments[0]), to.number < step.number, arguments[1].count > 3 else {
                throw PartsError("usage: parts state <part> back <an earlier step> \"<why>\"")
            }
            try baton.sendBack(from: step, to: to, why: arguments[1], date: date)
            try baton.set(.at(to))
        default:
            throw PartsError("`\(verb)` does not apply while the state is `\(standing.text)`")
        }
        let to = try baton.standing()
        try baton.write()
        var ledger = Ledger(subject: subject)
        try ledger.append("state", "\(standing.text) -> \(to.text)", date: date)
        return (standing, to)
    }
}
