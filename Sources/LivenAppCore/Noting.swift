// The note of a shape, a group or a cast member's use: the comment lines above its table in the file, which the inspector
// shows and changes. `SceneFile` reads and writes the comments; here is what the field holds and the one edit it
// makes.

import Foundation
import LivenKit

public enum Noting {
    /// The note of the thing at `address` as the field shows it, a line of text for each comment line; empty where
    /// it has none.
    public static func text(of address: SceneFile.Address, in file: SceneFile) -> String {
        file.note(at: address) ?? ""
    }

    /// What is typed, as it is written: no spaces trailing a line, and no blank lines at either end.
    public static func tidy(_ typed: String) -> String {
        var lines = typed.components(separatedBy: .newlines).map { line -> String in
            var s = Substring(line)
            while let last = s.last, last == " " || last == "\t" { s.removeLast() }
            return String(s)
        }
        while lines.first?.isEmpty == true { lines.removeFirst() }
        while lines.last?.isEmpty == true { lines.removeLast() }
        return lines.joined(separator: "\n")
    }

    /// The note set to what was typed, as one edit named "Note"; an emptied field removes the note.
    public static func edit(_ typed: String, of address: SceneFile.Address) -> Edit {
        let note = tidy(typed)
        return Edit("Note", needs: [address]) { file in
            guard note != text(of: address, in: file) else { return }
            try file.setNote(note.isEmpty ? nil : note, at: address)
        }
    }
}
