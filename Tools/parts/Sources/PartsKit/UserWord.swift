import Foundation

/// The user's word: their approval or faults at a stop, and their raw look at a first form. It reaches the ledger from
/// the user's own prompt and from nowhere else (`Scripts/parts-word.sh`, `.claude/settings.json`'s UserPromptSubmit
/// hook). A prompt the user types reaches that hook verbatim, and a prompt the session makes through its own tools does
/// not, so a word recorded there is the user's. The session's commands that once wrote these, `parts state <part>
/// approved | faults` and `parts look <part> raw`, refuse, and the PreToolUse hook denies a shell command that runs the
/// word hook's own command (`Hook`).
///
/// A word is the prompt's start and never a phrase inside it, since the user's prose may quote one:
///
///     /part <subject> approved [<words>]
///     /part <subject> faults[:] <words>
///     /part <subject> raw[:] <words>
///
/// where a region's map is named `<region> map`, as `/part` takes it, or `<region>.map`, the subject's name.
///
/// Each is recorded as a `word` line of the subject's ledger, the user's words whole, and then as what it does: a state
/// move for `approved` and `faults`, a raw look for `raw`. A raw word is taken only while the subject stands at a step
/// its kind marks as a raw stop (`Step.raw`), and stands for that stay alone. An `approved` is first read against what git has committed
/// (`Audit`): a fault blocks it, and what judges the chain and has changed is shown to the user beside it.
public enum UserWord {
    public struct Said: Equatable {
        public var subject: String
        public var verb: String
        public var words: String
    }

    public static let verbs = ["approved", "faults", "raw"]

    /// The word a prompt starts with, or nil where it starts with none.
    public static func parse(_ prompt: String) -> Said? {
        let pattern = #"^\s*/part\s+([A-Za-z0-9_-]+)(\s+map|\.map)?\s+(approved|faults|raw)(?=[\s:,.!]|$)[:,.!]?\s*"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
              let match = regex.firstMatch(in: prompt, range: NSRange(prompt.startIndex..., in: prompt)),
              let name = Range(match.range(at: 1), in: prompt), let verb = Range(match.range(at: 3), in: prompt),
              let end = Range(match.range, in: prompt)
        else { return nil }
        let words = prompt[end.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        let map = match.range(at: 2).location != NSNotFound
        return Said(subject: String(prompt[name]) + (map ? ".map" : ""), verb: String(prompt[verb]), words: words)
    }

    /// What a recorded word answers: what the session is told, and what the user is shown directly, where anything is.
    public struct Recorded {
        public var context: String
        public var toUser: String?
    }

    /// Records the user's word, from the checkout's root, and says what it did; throws what refused it.
    public static func record(_ said: Said, date: String) throws -> String { try recording(said, date: date).context }

    /// Records the user's word, from the checkout's root, and says what it did, to the session and to the user.
    public static func recording(_ said: Said, date: String) throws -> Recorded {
        guard FileManager.default.fileExists(atPath: "parts/\(said.subject).md") else {
            throw PartsError("there is no subject `\(said.subject)`: no baton parts/\(said.subject).md")
        }
        let subject = try Subject(name: said.subject)
        let words = said.words.replacingOccurrences(of: "\n", with: " ")
        if said.verb == "raw", subject.kind == .map { throw PartsError("a map has no raw look; its stops take `approved` or `faults`") }
        switch said.verb {
        case "approved", "faults":
            if said.verb == "faults", words.count < 4 { throw PartsError("faults want the faults in your words: `/part \(subject.spoken) faults: <what is wrong>`") }
            let (_, standing) = try Ledger.agreeing(subject)
            guard case .forUser = standing else {
                throw PartsError("\(said.subject) stands at `\(standing.text)`, which waits on no answer of yours; nothing was recorded")
            }
            var toUser: String?
            if said.verb == "approved" {
                let audit = Audit.run(subject)
                guard audit.faults.isEmpty else {
                    throw PartsError((["the audit of \(said.subject) refuses your approval:"] + audit.faults.map { "  - \($0)" }).joined(separator: "\n"))
                }
                if !audit.changed.isEmpty {
                    toUser = (["parts: recorded your approval of \(said.subject). What judges the chain, or its spec, has changed since your last commit:"]
                        + audit.changed.map { "  \($0)" }).joined(separator: "\n")
                }
            }
            var ledger = Ledger(subject: subject)
            try ledger.append("word", "\(said.verb) \(words)".trimmingCharacters(in: .whitespaces), date: date)
            let moved = try Ledger.move(subject, verb: said.verb, [], date: date, byUser: true)
            return Recorded(context: "Recorded from the user's prompt: \(said.subject) \(said.verb), \(moved.from.text) -> \(moved.to.text).", toUser: toUser)
        default:
            guard words.count > 3 else { throw PartsError("a raw look wants your words: `/part \(said.subject) raw: <what you see>`") }
            let (_, standing) = try Ledger.agreeing(subject)
            let raws = subject.kind.steps.filter(\.raw).map(\.title).joined(separator: " and ")
            guard case .at(let step) = standing, step.raw else {
                throw PartsError("\(said.subject) stands at `\(standing.text)`, which is no raw stop; a raw look is taken only while the subject stands at \(raws), so nothing was recorded")
            }
            var looks = Looks(subject: subject)
            if step.name == "visualize" {
                let shortfall = looks.rawShortfall() != nil
                guard shortfall || !looks.entries.contains(where: { $0.kind == "cold" && $0.construction == subject.construction() }) else {
                    throw PartsError("this construction has already had a cold look; a raw look comes before any, so nothing was recorded")
                }
            } else if step.builds, !Passes(subject: subject).passes(in: step).contains(where: { $0.end == "keep" }) {
                throw PartsError("no pass is kept in \(step.title) yet, so there is no first form to look at; nothing was recorded")
            }
            var ledger = Ledger(subject: subject)
            try ledger.append("word", "raw \(words)", date: date)
            try looks.recordRaw(words, date: date)
            return Recorded(context: "Recorded from the user's prompt: their raw look of \(said.subject) at \(step.title), construction \(subject.construction()).", toUser: nil)
        }
    }

    /// The user's last word recorded for a subject, the `word` line's rest, or nil.
    public static func last(_ subject: Subject) -> Ledger.Line? { Ledger(subject: subject).lines("word").last }

    /// What a session's command for the user's word answers: it never records one.
    public static func refusal(_ subject: Subject, verb: String) -> String {
        var out = "the user's `\(verb)` is recorded from their own prompt, never by a command: they type `/part \(subject.spoken) \(verb)\(verb == "approved" ? "" : ": <their words>")` and the prompt's hook records it."
        if let last = last(subject), last.rest.hasPrefix(verb) {
            out += " Their last word on record, \(last.date): `\(last.rest)`."
        }
        return out
    }
}
