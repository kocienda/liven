import Foundation

/// The PreToolUse hook's rule (`Scripts/parts-hook.sh`, `.claude/settings.json`). It guards two things, each by an
/// exact path and never by words found in a call:
///
/// - a subject's ledger, `parts/<subject>.ledger`, which the tool alone writes: an edit of it by Edit, MultiEdit,
///   Write or NotebookEdit is denied, and so is a shell command that writes a path of that shape by one of the
///   writing verbs (`tugtool file edit|cp|mv|rm|run`, `tugedit`, `sed -i`, `perl -i`, `tee`, a redirect);
/// - the tool itself, `Tools/parts/`, the two hook scripts that run it, `Scripts/parts-hook.sh` and
///   `Scripts/parts-word.sh`, and the digest they check it by, `Scripts/parts-digest.sh`: an edit there is denied unless some subject's ledger last moved it to Close, the one
///   step that adds to the tool. The user's commit is the second guard;
/// - the user's word (`UserWord`): a shell command that runs the prompt hook's own command, `parts word` or
///   `parts-word.sh`, is denied, since only the user's prompt may reach it.
///
/// A baton's state line is not guarded here: any edit of it is caught by the ledger, since `next` and `state` refuse
/// while the two disagree (`Ledger.agreeing`).
public enum Hook {
    static let editors: Set<String> = ["Edit", "MultiEdit", "Write", "NotebookEdit"]
    static let writingVerbs = ["file edit", "tugedit", "file cp", "file mv", "file rm", "file run", "sed -i", "perl -i", "tee "]

    /// Why the call is denied, or nil.
    public static func refusal(_ event: [String: Any], root: String) -> String? {
        guard let input = event["tool_input"] as? [String: Any] else { return nil }
        let name = event["tool_name"] as? String ?? ""
        if editors.contains(name) {
            guard let written = (input["file_path"] ?? input["notebook_path"]) as? String else { return nil }
            let path = absolute(written, root: root)
            if isLedger(path, root: root) { return ledgerWords }
            if isTool(path, root: root) { return toolRefusal(root: root) }
            return nil
        }
        if name == "Bash", let command = input["command"] as? String {
            if runsWordHook(command) { return wordWords }
            let writes = writingVerbs.contains { command.contains($0) } || redirects(command)
            guard writes else { return nil }
            let tokens = command.split(whereSeparator: { " \t\n\"'<>|;&()".contains($0) }).map(String.init)
            if tokens.contains(where: { isLedger(absolute($0, root: root), root: root) }) { return ledgerWords }
            if tokens.contains(where: { isTool(absolute($0, root: root), root: root) }) { return toolRefusal(root: root) }
        }
        return nil
    }

    static let wordWords = "The user's word, `approved`, `faults` or a raw look, is recorded from the user's own prompt by its hook and never by a command the session runs. Ask the user, and they type `/part <part> approved`, `/part <part> faults: …` or `/part <part> raw: …`."

    /// Whether a shell command runs the prompt hook's command: `parts word`, by any path to the tool, or its script.
    static func runsWordHook(_ command: String) -> Bool {
        command.contains("parts-word.sh")
            || command.range(of: #"(^|[\s/"'])parts["']?\s+["']?word([\s"';|&)]|$)"#, options: .regularExpression) != nil
    }

    static let ledgerWords = "A subject's ledger is written by `just parts` alone: its state moves, checks and looks are recorded by the command that makes them. Run `just parts next <part>` to see what is wanted."

    static func absolute(_ path: String, root: String) -> String {
        let whole = path.hasPrefix("/") ? path : root + "/" + path
        return (whole as NSString).standardizingPath
    }

    static func isLedger(_ path: String, root: String) -> Bool {
        (path as NSString).deletingLastPathComponent == (root as NSString).standardizingPath + "/parts"
            && (path as NSString).pathExtension == "ledger"
    }

    static func isTool(_ path: String, root: String) -> Bool {
        let root = (root as NSString).standardizingPath
        return path.hasPrefix(root + "/Tools/parts/") || [root + "/Scripts/parts-hook.sh", root + "/Scripts/parts-word.sh", root + "/Scripts/parts-digest.sh"].contains(path)
    }

    /// Whether a shell command redirects its output into a file: `>` or `>>` that is not a descriptor's (`2>&1`).
    static func redirects(_ command: String) -> Bool {
        command.range(of: #"(^|[^0-9&>])>>?\s*[^&\s]"#, options: .regularExpression) != nil
    }

    /// Denied unless a subject's ledger stands at Close.
    static func toolRefusal(root: String) -> String? {
        let folder = root + "/parts"
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [])
            .filter { $0.hasSuffix(".ledger") }.map { ($0 as NSString).deletingPathExtension }
        let was = FileManager.default.currentDirectoryPath
        FileManager.default.changeCurrentDirectoryPath(root)
        defer { FileManager.default.changeCurrentDirectoryPath(was) }
        for name in names {
            guard let subject = try? Subject(name: name),
                  case .at(let step)? = try? Ledger(subject: subject).standing(kind: subject.kind), step.name == "close"
            else { continue }
            return nil
        }
        return "The parts tool, `Tools/parts/`, is changed only in a subject's Close, where what the part taught goes into it; no subject's ledger stands at Close. A fault in the tool met in another step is said to the user, not mended."
    }
}
