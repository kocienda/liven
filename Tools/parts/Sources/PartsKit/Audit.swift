import Foundation

/// The audit the user's `approved` runs before it is recorded (`UserWord`), from the checkout's root, against what git
/// has committed. The user's commit is the one record the session cannot write, so the audit reads the work against it:
///
/// - the subject's ledger extends the committed one, line for line, so no line the user committed was changed or taken
///   out;
/// - every state line follows from the one before, each move's `from` the last move's `to`, and every move not yet
///   committed is one the chain makes: a step's gate passing it to its stop or the next step, the user's `approved` or
///   `faults` right after a `word` line of theirs saying it, or a `back` to an earlier step;
/// - what judges the chain, `Tools/parts`, the hook scripts, `.claude/settings.json`, the gate scripts and the `Justfile`
///   that runs them, and the subject's spec, are as committed, or their changes are listed.
///
/// A fault of the first two blocks the user's prompt with its reasons, which reach the user directly; changes of the
/// third are shown to the user beside the recorded word (`UserWord.record`), never to the session alone.
public enum Audit {
    public struct Report: Equatable {
        /// What blocks the word, a line each.
        public var faults: [String] = []
        /// What judges the chain and has changed since the last commit, a line each as git's status gives it.
        public var changed: [String] = []
    }

    /// The paths that judge the chain, beside a subject's spec, from the checkout's root.
    public static let judges = [
        "Tools/parts", "Scripts/parts-hook.sh", "Scripts/parts-word.sh", "Scripts/parts-digest.sh", ".claude/settings.json",
        "check-tests", "check-looks", "Scripts/check-skin.sh", "Justfile",
    ]

    public static func run(_ subject: Subject) -> Report {
        var report = Report()
        guard let top = git(["rev-parse", "--show-toplevel"]), !top.isEmpty else {
            report.faults.append("the checkout is not a git repository, so the ledger cannot be read against the one you committed")
            return report
        }
        let committed = git(["show", "HEAD:./\(subject.ledger)"]) ?? ""
        let current = (try? String(contentsOfFile: subject.ledger, encoding: .utf8)) ?? ""
        let committedLines = lines(committed)
        let currentLines = lines(current)
        if !currentLines.starts(with: committedLines) {
            let at = zip(committedLines, currentLines).enumerated().first { $0.element.0 != $0.element.1 }?.offset ?? min(committedLines.count, currentLines.count)
            let was = at < committedLines.count ? "`\(committedLines[at])`" : "nothing"
            let now = at < currentLines.count ? "`\(currentLines[at])`" : "nothing"
            report.faults.append("\(subject.ledger) does not extend the ledger you committed: its line \(at + 1) was \(was) and is now \(now)")
        }
        report.faults += chain(currentLines, committed: committedLines.count, kind: subject.kind, ledger: subject.ledger)
        let paths = judges + [subject.spec]
        if let status = git(["status", "--porcelain", "--untracked-files=all", "--"] + paths) {
            report.changed = status.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        } else {
            report.faults.append("git could not say whether \(paths.joined(separator: ", ")) are as committed")
        }
        report.changed += sinceClose(subject, paths: paths)
        return report
    }

    /// At Close's stop, what changed in what judges the chain since the subject reached Close and was committed there:
    /// a line each, `since Close began: <status> <path>`, so changes the user has already committed in the stay are
    /// listed too. Where the move into Close is not yet committed, git's status above already says it all.
    static func sinceClose(_ subject: Subject, paths: [String]) -> [String] {
        let ledger = Ledger(subject: subject)
        guard case .forUser(let step)? = try? ledger.standing(kind: subject.kind), step.name == "close" else { return [] }
        let start = ledger.start(of: step, kind: subject.kind)
        guard start >= 0 else { return [] }
        let line = ledger.lines[start]
        let text = "\(line.date) \(line.kind) \(line.rest)"
        guard let found = git(["log", "--reverse", "--format=%H", "-S", text, "--", subject.ledger]),
              let base = found.components(separatedBy: "\n").first(where: { !$0.isEmpty }),
              let diff = git(["diff", "--name-status", base, "--"] + paths)
        else { return [] }
        return diff.components(separatedBy: "\n").filter { !$0.isEmpty }.map { "since Close began: \($0.replacingOccurrences(of: "\t", with: " "))" }
    }

    /// Whether each state line follows from the one before, and each move past the committed lines is one the chain
    /// makes. A line here is a ledger line whole, `<date> <kind> <rest>`.
    static func chain(_ text: [String], committed: Int, kind: Kind, ledger: String) -> [String] {
        var faults: [String] = []
        var standing: Standing?
        var previous: (kind: String, rest: String)?
        for (index, line) in text.enumerated() {
            let words = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true).map(String.init)
            guard words.count == 3 else { continue }
            defer { previous = (words[1], words[2]) }
            guard words[1] == "state" else { continue }
            let place = "\(ledger):\(index + 1)"
            guard let arrow = words[2].range(of: " -> ", options: .backwards),
                  let from = Standing(String(words[2][..<arrow.lowerBound]), kind: kind),
                  let to = Standing(String(words[2][arrow.upperBound...]), kind: kind)
            else {
                faults.append("\(place): `\(words[2])` is no move between two states")
                continue
            }
            let left = standing ?? (index >= committed ? .at(kind.steps[0]) : from)
            if from != left {
                faults.append("\(place): moves from `\(from.text)`, but \(standing == nil ? "the subject starts" : "the move before left it") at `\(left.text)`")
            } else if index >= committed, !legal(from: from, to: to, kind: kind, before: previous) {
                faults.append("\(place): `\(from.text) -> \(to.text)` is no move the chain makes\(userMove(from: from, to: to, kind: kind).map { ", unless right after your `word \($0)`" } ?? "")")
            }
            standing = to
        }
        return faults
    }

    /// The user's verb a move is, where it is one of theirs.
    static func userMove(from: Standing, to: Standing, kind: Kind) -> String? {
        guard case .forUser(let step) = from else { return nil }
        if to == (kind.next(after: step).map { .at($0) } ?? .done) { return "approved" }
        if to == .at(step) { return "faults" }
        return nil
    }

    static func legal(from: Standing, to: Standing, kind: Kind, before: (kind: String, rest: String)?) -> Bool {
        if let verb = userMove(from: from, to: to, kind: kind) {
            return before?.kind == "word" && (before?.rest == verb || before?.rest.hasPrefix("\(verb) ") == true)
        }
        let step: Step
        switch from {
        case .at(let found): step = found
        case .forUser(let found): step = found
        case .done: return false
        }
        if case .at(let back) = to, back.number < step.number { return true }
        guard case .at = from else { return false }
        return to == (step.asksUser ? .forUser(step) : kind.next(after: step).map { .at($0) } ?? .done)
    }

    static func lines(_ text: String) -> [String] {
        text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// Git's answer from the checkout's root, or nil where it fails.
    static func git(_ arguments: [String]) -> String? {
        let process = Ground.process("/usr/bin/git", ["-C", Ground.here] + arguments)
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}

/// What the user is shown of a subject at a stop, by their own `just parts show <subject>`: what waits on them, the
/// pictures by path, what the check set aside and each look's answer whole. It is read from disk and the ledger, never
/// from what the session says, and writes nothing.
public enum Show {
    public static func lines(_ subject: Subject) throws -> [String] {
        let (_, standing) = try Ledger.agreeing(subject)
        let ledger = Ledger(subject: subject)
        var out = ["\(subject.name): \(standing.text)"]
        switch standing {
        case .forUser(let step):
            out.append("Waits on your word at \(step.title): `/part \(subject.spoken) approved` or `/part \(subject.spoken) faults: <the faults>`.")
        case .at(let step):
            out.append("Waits on the session, at \(step.title); nothing waits on you.")
        case .done:
            out.append("Done; nothing waits.")
        }
        if let word = ledger.lines("word").last { out.append("Your last word, \(word.date): \(word.rest)") }

        out.append("")
        out.append("Pictures:")
        let pictures = pictures(subject)
        out += pictures.isEmpty ? ["  none"] : pictures.map { "  \($0)" }

        out.append("")
        if let check = ledger.lastCheck {
            out.append("Last check: \(check.passed ? "pass" : "fail") of the aim \(check.digest)\(check.digest == subject.digest() ? ", as it stands" : ", which has changed since") \(check.fields)")
        } else {
            out.append("Last check: none recorded")
        }
        if let method = subject.method() {
            let holding = method.holding()
            out.append("Held: \(holding.held.count)")
            out.append("Set aside:")
            out += holding.setAside.isEmpty ? ["  nothing"] : holding.setAside.map { "  \($0)" }
            out.append("Views the check did not hold: \(holding.unchecked.isEmpty ? "none" : holding.unchecked.joined(separator: ", "))")
        }

        out.append("")
        out.append("Looks:")
        let looks = Looks(subject: subject).entries
        if looks.isEmpty { out.append("  none") }
        for look in looks {
            out.append("  \(look.date) \(look.kind) of \(look.digest), construction \(look.construction):")
            out.append("    \(look.rest)")
        }
        return out
    }

    /// Every picture the subject's commands have drawn, by path from the checkout's root.
    static func pictures(_ subject: Subject) -> [String] {
        var folders = ["scratch/\(subject.name)/out"]
        if let stills = subject.method()?.stills { folders.insert(stills, at: 0) }
        var out: [String] = []
        for folder in folders {
            guard let walk = FileManager.default.enumerator(atPath: folder) else { continue }
            let found = walk.compactMap { $0 as? String }.filter { $0.hasSuffix(".png") }.sorted()
            out += found.map { "\(folder)/\($0)" }
        }
        return out
    }
}
