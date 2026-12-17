import Foundation
import PartsKit

// parts: the commands the parts chain is held by. Run from the checkout's root, through `just parts`.
//
//   parts lists <part>   write the part's traced contours into its maquette, as the lists its points read
//   parts cage <part>    write the maquette's cage, its points and faces, from its grid of rows
//   parts check <part>   is the maquette the shape that was traced? Fails where a contour is unread or strays
//   parts look <part> …  the ledger of looks: the user's raw look, and a cold look's prompt and answers
//   parts state <part> … a part's state, moved only through its step's gate
//   parts next <part>    the one next thing to do, from what is on disk
//   parts hold <part>    take the model file for a building step
//   parts hook           a PreToolUse hook: refuses a hand edit of a baton's state line

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("parts: \(message)\n".utf8))
    exit(1)
}

func today() -> String {
    let format = DateFormatter()
    format.dateFormat = "yyyy-MM-dd"
    return format.string(from: Date())
}

/// Reads a PreToolUse event on stdin and denies a tool call that would write a baton's state line by hand.
func hook() -> Never {
    let input = FileHandle.standardInput.readDataToEndOfFile()
    guard let event = try? JSONSerialization.jsonObject(with: input) as? [String: Any],
          let tool = event["tool_input"] as? [String: Any]
    else { exit(0) }
    let name = event["tool_name"] as? String ?? ""
    let path = tool["file_path"] as? String ?? ""
    let isBaton = path.contains("/parts/") && path.hasSuffix(".md") && !path.contains("/steps/")
        && !["README.md", "TEMPLATE.md", "MAP-TEMPLATE.md", "tools.md"].contains((path as NSString).lastPathComponent)
    var deny = false
    func state(_ text: String) -> String? {
        guard let from = text.range(of: "**State:** ") else { return nil }
        let rest = text[from.upperBound...]
        return String(rest[..<(rest.range(of: " · ")?.lowerBound ?? rest.firstIndex(of: "\n") ?? rest.endIndex)])
    }
    switch name {
    case "Edit", "MultiEdit":
        let old = (tool["old_string"] as? String ?? "") + ((tool["edits"] as? [[String: Any]])?.map { "\($0["old_string"] ?? "")" }.joined() ?? "")
        deny = isBaton && old.contains("**State:**")
    case "Write":
        if isBaton, let now = try? String(contentsOfFile: path, encoding: .utf8) {
            deny = state(now) != state(tool["content"] as? String ?? "")
        }
    case "Bash":
        let command = tool["command"] as? String ?? ""
        deny = command.contains("**State:**") && command.contains("parts/") && command.contains("file edit")
    default:
        break
    }
    guard deny else { exit(0) }
    let answer: [String: Any] = ["hookSpecificOutput": [
        "hookEventName": "PreToolUse", "permissionDecision": "deny",
        "permissionDecisionReason": "A baton's state line is moved only by `just parts state <part> pass | approved | faults | back <step> \"<why>\"`, which runs the step's gate. Run `just parts next <part>` to see what the gate wants.",
    ]]
    FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: answer))
    exit(0)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { fail("usage: parts lists <part>") }

do {
    switch command {
    case "lists":
        guard arguments.count == 2 else { fail("usage: parts lists <part>") }
        let part = arguments[1]
        let folder = "notebooks/\(part)/maquette"
        let specPath = "\(folder)/contours.spec"
        let memberPath = "\(folder)/\(part).toml"
        guard let spec = try? String(contentsOfFile: specPath, encoding: .utf8) else { fail("no \(specPath)") }
        guard let member = try? String(contentsOfFile: memberPath, encoding: .utf8) else { fail("no \(memberPath)") }
        let lists = try ContourLists.lines(spec: spec, specPath: specPath, contoursFolder: "scratch/\(part)/contours")
        let written = try ContourLists.written(member: member, memberPath: memberPath, lists: lists)
        if written != member { try written.write(toFile: memberPath, atomically: true, encoding: .utf8) }
        print("\(memberPath): \(lists.count / 2) lists from \(specPath)")
    case "cage":
        guard arguments.count == 2 else { fail("usage: parts cage <part>") }
        let part = arguments[1]
        let folder = "notebooks/\(part)/maquette"
        let specPath = "\(folder)/cage.spec"
        let memberPath = "\(folder)/\(part).toml"
        guard let spec = try? String(contentsOfFile: specPath, encoding: .utf8) else { fail("no \(specPath)") }
        guard let member = try? String(contentsOfFile: memberPath, encoding: .utf8) else { fail("no \(memberPath)") }
        let grid = try CageGrid(spec: spec, specPath: specPath)
        let written = try ContourLists.written(
            member: member, memberPath: memberPath, lists: grid.lines(), begin: CageGrid.begin, end: CageGrid.end)
        if written != member { try written.write(toFile: memberPath, atomically: true, encoding: .utf8) }
        print("\(memberPath): a cage of \(grid.pointCount) points and \(grid.faceCount) faces from \(specPath)")
    case "check":
        guard arguments.count == 2 else { fail("usage: parts check <part>") }
        let files = PartFiles(part: arguments[1])
        try FileManager.default.createDirectory(atPath: files.scratch, withIntermediateDirectories: true)
        let check = try ContourCheck(part: files.part, files: files)
        let report = check.report()
        report.forEach { print($0) }
        let verdict = "\(check.passed ? "pass" : "fail") \(files.digest())"
        try ([verdict] + report).joined(separator: "\n").write(toFile: files.checkRecord, atomically: true, encoding: .utf8)
        print(check.passed ? "check: pass" : "check: FAIL")
        if !check.passed { exit(1) }
    case "look":
        // parts look <part> ask | raw "<words>" | cold 1=yes 2=no …
        guard arguments.count >= 3 else { fail("usage: parts look <part> ask | raw \"<the user's words>\" | cold 1=yes 2=no …") }
        let files = PartFiles(part: arguments[1])
        var looks = Looks(files: files)
        switch arguments[2] {
        case "ask":
            if let refusal = try looks.refusal() { fail("look refused: \(refusal)") }
            print(try looks.prompt(judge: FileManager.default.currentDirectoryPath + "/\(files.scratch)/judge.png"))
        case "raw":
            guard arguments.count == 4, arguments[3].count > 3 else { fail("usage: parts look <part> raw \"<the user's words>\"") }
            guard !looks.entries.contains(where: { $0.kind == "cold" && $0.construction == files.construction() }) else {
                fail("look refused: this construction has had a cold look; a raw look comes before any")
            }
            try looks.record(kind: "raw", rest: arguments[3], date: today())
            print("recorded the user's raw look of construction \(files.construction())")
        case "cold":
            if let refusal = try looks.refusal() { fail("look refused: \(refusal)") }
            let count = try looks.statements().count
            let answers = arguments.dropFirst(3)
            let numbers = answers.compactMap { word -> Int? in
                let pair = word.split(separator: "=")
                return pair.count == 2 && (pair[1] == "yes" || pair[1] == "no") ? Int(pair[0]) : nil
            }
            guard numbers.sorted() == Array(1...count) else { fail("a cold look answers every statement, 1 to \(count), each `<n>=yes` or `<n>=no`") }
            try looks.record(kind: "cold", rest: answers.joined(separator: " "), date: today())
            print(answers.allSatisfy { $0.hasSuffix("=yes") } ? "recorded: every statement yes" : "recorded: not every statement is yes")
        default:
            fail("usage: parts look <part> ask | raw \"<the user's words>\" | cold 1=yes 2=no …")
        }
    case "next":
        guard arguments.count == 2 else { fail("usage: parts next <part>") }
        try Gate.next(files: PartFiles(part: arguments[1])).forEach { print($0) }
    case "state":
        // parts state <part> [pass | approved | faults | back <step> "<why>"]
        guard arguments.count >= 2 else { fail("usage: parts state <part> [pass | approved | faults | back <step> \"<why>\"]") }
        let files = PartFiles(part: arguments[1])
        var baton = try Baton(files: files)
        let standing = try baton.standing()
        guard arguments.count > 2 else { print(standing.text); break }
        switch (arguments[2], standing) {
        case ("pass", .at(let step)):
            let faults = Gate.faults(step: step, files: files, baton: baton)
            if !faults.isEmpty {
                faults.forEach { print("FAIL \($0)") }
                fail("\(step.title)'s gate refuses; the state stays `\(standing.text)`")
            }
            try baton.set(step.asksUser ? .forUser(step) : step.next.map { .at($0) } ?? .done)
            if step.builds { try? FileManager.default.removeItem(atPath: "scratch/building.txt") }
        case ("approved", .forUser(let step)):
            try baton.set(step.next.map { .at($0) } ?? .done)
        case ("faults", .forUser(let step)):
            try baton.set(.at(step))
        case ("back", .at(let step)), ("back", .forUser(let step)):
            guard arguments.count == 5, let to = Step(named: arguments[3]), to.number < step.number, arguments[4].count > 3 else {
                fail("usage: parts state <part> back <an earlier step> \"<why>\"")
            }
            try baton.sendBack(from: step, to: to, why: arguments[4], date: today())
            try baton.set(.at(to))
        default:
            fail("`\(arguments[2])` does not apply while the state is `\(standing.text)`")
        }
        try baton.write()
        print("\(files.baton): \(standing.text) -> \(try baton.standing().text)")
    case "hold":
        guard arguments.count == 2 else { fail("usage: parts hold <part>") }
        let files = PartFiles(part: arguments[1])
        guard case .at(let step) = try Baton(files: files).standing(), step.builds else { fail("only a building step holds the model file") }
        let held = ((try? String(contentsOfFile: "scratch/building.txt", encoding: .utf8)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !held.isEmpty, !held.hasPrefix("\(files.part),") { fail("another part holds the model file: \(held)") }
        try "\(files.part), \(step.title), \(today())\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
        print("scratch/building.txt: \(files.part), \(step.title)")
    case "hook":
        hook()
    default:
        fail("no command `\(command)`; there are `lists`, `cage`, `check`, `look`, `state`, `next` and `hold`")
    }
} catch let error as PartsError {
    fail(error.description)
} catch {
    fail("\(error)")
}
