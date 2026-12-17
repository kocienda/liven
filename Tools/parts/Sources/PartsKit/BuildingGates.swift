import Foundation

/// The gates of the building steps, and the cap on a section's length, which every gate holds.
extension Gate {
    /// A section is one screen at most: this many lines, and this many characters.
    public static let sectionLines = 50
    public static let sectionCharacters = 5_000

    /// Runs one of Close's checks from the checkout's root by its script's absolute path (`closeScripts`) with the set
    /// environment, never through a shell, its output passing through, and says whether it passed. A test hands in its
    /// own.
    public static var runCheck: (String) -> Bool = { command in
        guard let script = closeScripts[command] else { return false }
        let process = Ground.process("\(Ground.here)/\(script)", [])
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    /// The checks Close's gate runs itself, in order.
    public static let closeChecks = ["./check-tests", "./check-looks", "just skin"]

    /// The script each of Close's checks runs, from the checkout's root: `just skin` is `Scripts/check-skin.sh`, run
    /// directly so no `just` on a `PATH` stands between.
    public static let closeScripts = ["./check-tests": "check-tests", "./check-looks": "check-looks", "just skin": "Scripts/check-skin.sh"]

    /// A section longer than one screen.
    static func length(_ step: Step, baton: Baton) -> [String] {
        guard let section = baton.section(step) else { return [] }
        let body = section.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = body.components(separatedBy: "\n").count
        guard lines > sectionLines || body.count > sectionCharacters else { return [] }
        return ["section \(step.number) is \(lines) lines and \(body.count) characters; a section is one screen, \(sectionLines) lines and \(sectionCharacters) characters at most: move the rest to an appendix or a note and name it"]
    }

    /// What a building step holds before its state moves on: the lock taken by this subject; for Block, Refine and Vary
    /// no pass in flight, a pass kept in this stay at the step, and a model file changed since the step's first pass
    /// began; for Refine and Vary, the captionless look of its last kept pass saying it reads as real, Vary's shown to
    /// the user first, since a step that ends at a stop for the user ends on a look that says yes; for Close,
    /// `./check-tests`, `./check-looks` and `just skin`, run by the gate itself where `running`, and only once nothing
    /// else stands in the way, the gate then passing Close to the user's word.
    static func building(_ step: Step, subject: Subject, baton: Baton, running: Bool) -> [String] {
        var out: [String] = []
        let held = ((try? String(contentsOfFile: "scratch/building.txt", encoding: .utf8)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if held.isEmpty {
            out.append("the model file is not held: `just parts hold \(subject.name)` or `just parts pass begin \(subject.name)` takes it")
        } else if !held.hasPrefix("\(subject.name),") {
            out.append("another part holds the model file: \(held)")
        }
        if step.name == "close" {
            if Passes(subject: subject).lastKept == nil { out.append("no pass was ever kept on the model: Block, Refine and Vary build it") }
            if !baton.named(in: step).contains(where: { ["Tests/", "Tools/", "reels/measure/"].contains(where: $0.hasPrefix) }) {
                out.append("section 9 names no test or measure file the part's standing gate is in, under `Tests/`, `Tools/` or `reels/measure/`")
            }
            if running, out.isEmpty {
                for command in closeChecks where !runCheck(command) { out.append("`\(command)` is red") }
            }
            return out
        }
        let passes = Passes(subject: subject)
        if let pass = passes.inFlight { out.append("the pass `\(pass.name)` is in flight: keep it or drop it") }
        let here = passes.passes(in: step)
        guard let last = here.last(where: { $0.end == "keep" }) else {
            out.append("no pass is kept in \(step.title): `just parts pass begin \(subject.name)`, one change, then `just parts pass keep \(subject.name)`")
            return out
        }
        if let model = subject.model, let first = here.first, Passes.digest(model) == first.model {
            out.append("the model file \(model) is as it was when \(step.title)'s first pass began")
        }
        guard step.name == "refine" || step.name == "vary" else { return out }
        let looks = Looks(subject: subject)
        if let look = looks.entries.last(where: { $0.kind == "captionless" && $0.field("pass") == last.name }) {
            if look.field("real") != "yes" {
                out.append("the captionless look of `\(last.name)` did not read it as real: \(Self.sentence(look))")
            }
        } else {
            out.append("no captionless look of the last kept pass `\(last.name)`: `just parts sheet \(subject.name) \(last.name)`, then `just parts look \(subject.name) captionless \(last.name)`")
        }
        return out
    }

    /// A captionless look's one sentence, what the stranger said the picture is.
    static func sentence(_ look: Looks.Entry) -> String {
        let answer = look.rest.components(separatedBy: " -- ").last ?? ""
        return answer.components(separatedBy: "real=").first?.trimmingCharacters(in: .whitespaces) ?? answer
    }

    /// At a building step's stop for the user, the picture of the model alone and what a stranger said it is, shown
    /// before anything else.
    static func aloneFirst(_ step: Step, subject: Subject) -> [String] {
        guard let last = Passes(subject: subject).passes(in: step).last(where: { $0.end == "keep" }) else { return [] }
        let alone = "\(Sheets(subject: subject).folder(last.name))/alone.png"
        var out = ["Show the user first, before any other sheet, the model alone: \(alone)"]
        if let look = Looks(subject: subject).entries.last(where: { $0.kind == "captionless" && $0.field("pass") == last.name }) {
            out.append("and what a stranger, shown it with no caption, said it is: \(sentence(look))")
        }
        return out
    }
}
