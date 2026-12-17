import Foundation
import PartsKit

// parts: the commands the parts chain is held by. Run from the checkout's root, through `just parts`.
//
//   parts lists <part>   (cage-grid) write the part's traced contours into its maquette, as the lists its points read
//   parts cage <part>    (cage-grid) write the maquette's cage, its points and faces, from its grid of rows
//   parts check <part>   the part's method checks its aim, and says what it cannot check
//   parts sheet <part> [<pass>]  draw the aim's stills and judge sheet, or a pass's model stills and its sheets
//   parts pair <part> <before> <after>  the paired sheets, a.png and b.png, in an order the ledger keeps
//   parts look <part> cold | paired <pass> | captionless <pass>  the tool runs a fresh agent's look and records it
//   parts state <part> … a part's state, moved only through its step's gate
//   parts next <part>    the one next thing to do, from what is on disk
//   parts hold <part>    take the model file for a building step
//   parts pass begin | keep | drop "<why>" | diagnose "<words>" <part>  a building step's passes, each recorded (`Passes`)
//   parts carry <part> <looks.txt>  once: a part begun before the ledger carried onto it, at the step it stands
//   parts hook [<root>]  a PreToolUse hook: refuses an edit of a ledger, and of this tool outside Close
//   parts word [<root>]  a UserPromptSubmit hook: records the user's word from their own prompt (`UserWord`)

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("parts: \(message)\n".utf8))
    exit(1)
}

func today() -> String {
    let format = DateFormatter()
    format.dateFormat = "yyyy-MM-dd"
    return format.string(from: Date())
}

/// Reads a PreToolUse event on stdin and denies, by `Hook`'s rule, a call that would write a ledger or the tool. The
/// checkout's root is the argument the hook's script passes, else the event's `cwd`, else this process's.
func hook(root given: String?) -> Never {
    let input = FileHandle.standardInput.readDataToEndOfFile()
    guard let event = try? JSONSerialization.jsonObject(with: input) as? [String: Any] else { exit(0) }
    let root = given ?? event["cwd"] as? String ?? FileManager.default.currentDirectoryPath
    guard let reason = Hook.refusal(event, root: root) else { exit(0) }
    let answer: [String: Any] = ["hookSpecificOutput": [
        "hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": reason,
    ]]
    FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: answer))
    exit(0)
}

/// Reads a UserPromptSubmit event on stdin and records the user's word where their prompt starts with one
/// (`UserWord`). A recorded word is told the session as context; a refused one blocks the prompt with the reason, so
/// the user sees it and the session never acts on a word that was not recorded.
func word(root given: String?) -> Never {
    let input = FileHandle.standardInput.readDataToEndOfFile()
    guard let event = try? JSONSerialization.jsonObject(with: input) as? [String: Any],
          event["hook_event_name"] as? String == "UserPromptSubmit",
          let prompt = event["prompt"] as? String, let said = UserWord.parse(prompt)
    else { exit(0) }
    let root = given ?? event["cwd"] as? String ?? FileManager.default.currentDirectoryPath
    FileManager.default.changeCurrentDirectoryPath(root)
    let answer: [String: Any]
    do {
        let done = try UserWord.record(said, date: today())
        answer = ["hookSpecificOutput": ["hookEventName": "UserPromptSubmit", "additionalContext": done]]
    } catch {
        answer = ["decision": "block", "reason": "parts: nothing was recorded. \(error)"]
    }
    FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: answer))
    exit(0)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { fail("usage: parts <command> <part> …") }

func subject(_ usage: String, count: ClosedRange<Int>) throws -> Subject {
    guard count.contains(arguments.count) else { fail("usage: parts \(usage)") }
    return try Subject(name: arguments[1])
}

do {
    switch command {
    case "lists", "cage":
        let subject = try subject("\(command) <part>", count: 2...2)
        let method = try subject.requireMethod()
        guard method.commands.contains(command) else { fail("the method \(method.name) has no command `\(command)`") }
        try method.run(command).forEach { print($0) }
    case "check":
        let subject = try subject("check <part>", count: 2...2)
        let method = try subject.requireMethod()
        try FileManager.default.createDirectory(atPath: subject.scratch, withIntermediateDirectories: true)
        let (report, passed) = try method.check()
        report.forEach { print($0) }
        var ledger = Ledger(subject: subject)
        try ledger.recordCheck(passed: passed, digest: subject.digest(), date: today())
        print("cannot check, by the method \(method.name):")
        method.cannotCheck.forEach { print("  - \($0)") }
        print(passed ? "check: pass" : "check: FAIL")
        if !passed { exit(1) }
    case "sheet":
        let subject = try subject("sheet <part> [<pass>]", count: 2...3)
        let sheets = Sheets(subject: subject)
        if arguments.count == 2 {
            print(try sheets.aimJudge())
        } else {
            try sheets.pass(arguments[2]).forEach { print($0) }
        }
    case "pair":
        let subject = try subject("pair <part> <before> <after>", count: 4...4)
        _ = try Ledger.agreeing(subject)
        let (a, b) = try Sheets(subject: subject).pair(before: arguments[2], after: arguments[3], date: today())
        print(a)
        print(b)
    case "look":
        // parts look <part> cold | paired <pass> | captionless <pass>: the tool starts the agent and records its answer
        let usage = "look <part> cold | paired <pass> | captionless <pass>"
        guard arguments.count >= 3 else { fail("usage: parts \(usage)") }
        let subject = try Subject(name: arguments[1])
        _ = try Ledger.agreeing(subject)
        var looks = Looks(subject: subject)
        let entry: Looks.Entry
        switch (arguments[2], arguments.count) {
        case ("raw", _):
            fail("look refused: \(UserWord.refusal(subject, verb: "raw"))")
        case ("cold", 3):
            entry = try looks.cold(agent: HeadlessAgent(), date: today())
            print(entry.answers.values.allSatisfy { $0 } ? "recorded: every statement yes" : "recorded: not every statement is yes")
        case ("paired", 4):
            entry = try looks.paired(pass: arguments[3], agent: HeadlessAgent(), date: today())
            print("recorded: the \(entry.field("better") ?? "?") pass looks more real; its first fault: \(entry.fault ?? "")")
        case ("captionless", 4):
            entry = try looks.captionless(pass: arguments[3], agent: HeadlessAgent(), date: today())
            print("recorded: \(entry.field("real") == "yes" ? "it reads as real" : "it does not read as real"): \(entry.rest.components(separatedBy: " -- ").last ?? "")")
        case ("cold", _), ("ask", _):
            fail("look refused: a look's answer is never typed and its words are never handed out; `just parts look \(subject.name) cold` starts the agent and records what it answers")
        default:
            fail("usage: parts \(usage)")
        }
        print(entry.field("secs").map { "took \($0) s, cost $\(entry.field("cost") ?? "?"), by \(entry.field("model") ?? "?")" } ?? "")
    case "next":
        try Gate.next(subject: try subject("next <part>", count: 2...2)).forEach { print($0) }
    case "state":
        // parts state <part> [pass | approved | faults | back <step> "<why>"]
        let subject = try subject("state <part> [pass | approved | faults | back <step> \"<why>\"]", count: 2...5)
        let (_, standing) = try Ledger.agreeing(subject)
        guard arguments.count > 2 else { print(standing.text); break }
        let moved = try Ledger.move(subject, verb: arguments[2], Array(arguments.dropFirst(3)), date: today())
        print("\(subject.baton): \(moved.from.text) -> \(moved.to.text)")
    case "hold":
        let subject = try subject("hold <part>", count: 2...2)
        guard case .at(let step) = try Ledger.agreeing(subject).1, step.builds else { fail("only a building step holds the model file") }
        let held = ((try? String(contentsOfFile: "scratch/building.txt", encoding: .utf8)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !held.isEmpty, !held.hasPrefix("\(subject.name),") { fail("another part holds the model file: \(held)") }
        try "\(subject.name), \(step.title), \(today())\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
        print("scratch/building.txt: \(subject.name), \(step.title)")
    case "pass":
        // parts pass begin <part> | keep <part> | drop <part> "<why>" | diagnose <part> "<words>"
        let usage = "pass begin <part> | keep <part> | drop <part> \"<why>\" | diagnose <part> \"<words>\""
        guard arguments.count >= 3 else { fail("usage: parts \(usage)") }
        let subject = try Subject(name: arguments[2])
        var passes = Passes(subject: subject)
        let draw: (String) throws -> Void = { _ = try Sheets(subject: subject).pass($0) }
        switch (arguments[1], arguments.count) {
        case ("begin", 3):
            let pass = try passes.begin(date: today(), draw: draw)
            print("pass \(pass.name) begun, judged against `\(pass.before)`; the model file is held and copied. Make one change, then `just parts pass keep \(subject.name)`.")
        case ("keep", 3):
            let (kept, fault) = try passes.keep(agent: HeadlessAgent(), date: today(), draw: draw)
            print(kept ? "kept: the paired look picked this pass. Its first fault: \(fault)" : "dropped: the paired look picked the pass before, and the model file is put back. Its first fault: \(fault)")
        case ("drop", 4):
            try passes.drop(why: arguments[3], date: today())
            print("dropped, and the model file is put back")
        case ("diagnose", 4):
            try passes.diagnose(arguments[3], date: today())
            print("diagnosis recorded; a pass may begin")
        default:
            fail("usage: parts \(usage)")
        }
    case "carry":
        let subject = try subject("carry <part> <the old looks.txt>", count: 3...3)
        try Ledger.carry(subject, looks: arguments[2], date: today()).forEach { print($0) }
    case "hook":
        hook(root: arguments.count > 1 ? arguments[1] : nil)
    case "word":
        word(root: arguments.count > 1 ? arguments[1] : nil)
    default:
        fail("no command `\(command)`; there are `lists`, `cage`, `check`, `sheet`, `pair`, `look`, `state`, `next`, `hold`, `pass` and `carry`")
    }
} catch let error as PartsError {
    fail(error.description)
} catch {
    fail("\(error)")
}
