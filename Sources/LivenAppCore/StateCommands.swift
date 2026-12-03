// The States section's commands, each one edit and so one undo step: New State… writes an empty `[state.<name>]`,
// refusing `rest` and a name taken; Rename State… renames the table and carries the name through every `[[go]]` that
// goes to it; Delete State… takes out the table and every go that goes to it; Add Go to This State writes a `[[go]]`
// to the state at the playhead. Choosing the state after each is the window's.

import Foundation
import LivenKit

public enum StateCommands {
    static func table(_ name: String) -> SceneFile.Address { SceneFile.Address([.key("state"), .key(name)]) }

    /// Why `name` cannot name a new state (or be a state's new name) in `file`, or nil where it can.
    public static func refusal(of name: String, in file: SceneFile, renaming old: String? = nil) -> Placing.Refusal? {
        let name = name.trimmingCharacters(in: .whitespaces)
        if name.isEmpty { return Placing.Refusal(message: "A state needs a name") }
        if name == "rest" || name == StateChoice.rest {
            return Placing.Refusal(message: "`rest` is the movie as written: give the state another name")
        }
        if name.contains(where: { $0.isWhitespace || $0 == "." || $0 == "\"" }) {
            return Placing.Refusal(message: "A state's name is one word, with no dots or quotes")
        }
        if name != old, StateChoice.states(in: file).contains(name) {
            return Placing.Refusal(message: "The movie has a state `\(name)` already")
        }
        return nil
    }

    /// The indices of the gos that go to `state`, in the file's order.
    public static func gos(to state: String, in file: SceneFile) -> [Int] {
        let count = (file.values["go"] as? [Any])?.count ?? (file.values["go"] is [String: Any] ? 1 : 0)
        return (0..<count).filter { Goes.state(of: $0, in: file) == state }
    }

    /// What New State… says in a movie with shots, whose things are its shots' and not the scene's own.
    public static let notInShots = "States are not in a movie with shots yet: a state names the movie's own sprites."

    /// New State…: an empty `[state.<name>]`, written under a header of its own after the last state's table, or,
    /// in a scene with none, before its first array of tables (its gos and shapes). Refused in a movie with shots.
    public static func new(_ name: String) -> Edit {
        Edit("New State") { file in
            if ShapeList.hasShots(file) { throw Placing.Refusal(message: notInShots) }
            if let refusal = refusal(of: name, in: file) { throw refusal }
            guard let text = withTable(name, in: file.text) else { return try file.set([String: Any](), at: table(name)) }
            try file.setText(text)
        }
    }

    /// `text` with an empty `[state.<name>]` put in: after the last `[state.…]` table, before the header that follows
    /// it and that header's note, or, with no state table, before the first `[[…]]` header and its note, else at the
    /// end. Nil where the file writes its states some other way (`[state]`, dotted keys), which `set` writes into.
    static func withTable(_ name: String, in text: String) -> String? {
        var lines = text.components(separatedBy: "\n")
        func header(_ i: Int) -> Bool { lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("[") }
        if text.range(of: #"(^|\n)\s*state\s*[.=]|(^|\n)\s*\[\s*state\s*\]"#, options: .regularExpression) != nil { return nil }
        let lastState = lines.indices.last { lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("[state.") }
        var at: Int
        if let lastState {
            at = (lastState + 1..<lines.count).first(where: header) ?? lines.count
        } else {
            at = lines.indices.first { lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("[[") } ?? lines.count
        }
        // Back over the next header's note and the blank lines before it.
        if at < lines.count {
            while at > 0, lines[at - 1].trimmingCharacters(in: .whitespaces).hasPrefix("#") { at -= 1 }
        }
        while at > 0, lines[at - 1].trimmingCharacters(in: .whitespaces).isEmpty { at -= 1 }
        lines.insert(contentsOf: ["", "[state.\(name)]"], at: at)
        return lines.joined(separator: "\n")
    }

    /// Rename State…: the table renamed wherever the file writes it, and every go to it sent to the new name.
    public static func rename(_ old: String, to new: String) -> Edit {
        Edit("Rename State", needs: [table(old)]) { file in
            if new == old { return }
            if let refusal = refusal(of: new, in: file, renaming: old) { throw refusal }
            for k in gos(to: old, in: file) {
                guard let go = Goes.address(k, in: file) else { continue }
                try file.set(new, at: go + "to")
            }
            try file.renameEverywhere(at: table(old), to: new)
        }
    }

    /// The question Delete State… asks: what goes with the state.
    public static func question(deleting state: String, in file: SceneFile) -> (message: String, detail: String) {
        let n = gos(to: state, in: file).count
        let gos = n == 0 ? "No go goes to it." : n == 1 ? "The one go that goes to it is deleted with it." : "The \(n) gos that go to it are deleted with it."
        return ("Delete the state \u{201C}\(state)\u{201D}?", gos + " Its values are taken out of the movie; the things themselves stay as written.")
    }

    /// Delete State…: every go to the state taken out, last first so the others keep their places, then the table.
    public static func delete(_ state: String) -> Edit {
        Edit("Delete State", needs: [table(state)]) { file in
            for k in gos(to: state, in: file).reversed() {
                guard case .success(let edit) = Goes.remove(k, in: file) else { continue }
                try edit.make(&file)
            }
            try removeTree(table(state), in: &file)
            // A `[state]` left with no state is taken out too.
            let all = SceneFile.Address([.key("state")])
            if let left = file.keys(at: all), left.isEmpty { try? file.remove(at: all) }
        }
    }

    /// The value at `address` taken out whatever way the file writes it: as one key, or key by key down to its
    /// leaves, the table with its last key.
    static func removeTree(_ address: SceneFile.Address, in file: inout SceneFile) throws {
        if (try? file.remove(at: address)) != nil, file.value(at: address) == nil { return }
        for key in file.keys(at: address) ?? [] { try removeTree(address + key, in: &file) }
        if file.value(at: address) != nil { try file.remove(at: address) }
    }

    /// Add Go to This State: a `[[go]]` to `state` at `time` (to two places, not below 0), after the other gos, its
    /// `dur` left to the style's move.
    public static func addGo(to state: String, at time: Double) -> Edit {
        Edit("Add Go") { file in
            guard StateChoice.states(in: file).contains(state) else { throw Placing.Refusal(message: "The movie has no state `\(state)`") }
            if file.values["go"] is [String: Any] {
                throw Placing.Refusal(message: "The movie writes its one go as `[go]`: write it as `[[go]]` to add a second")
            }
            try file.append([("to", state), ("at", Placing.hundredths(max(time, 0)))], to: SceneFile.Address([.key("go")]))
        }
    }
}
