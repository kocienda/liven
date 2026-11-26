// Make Cast for Script…: one prepared prompt sent in a scene's own conversation, which asks the assistant to list
// the things a script names and say which the cast already has, and, once the user confirms the list, to draw
// each missing member as a prop beside the scene, one at a time, by the loop a member is drawn by. The scene's
// own file is not changed by the job. What the script is comes from the scene: the text `[narration].script`
// names, else the lines of the words file beside it, else a file the user chooses, read as a script attached to
// the prompt is, which changes nothing in `[narration]`.

import Foundation
import LivenKit

public enum CastForScript {
    public static let title = "Make Cast for Script…"

    /// Where a script came from: the file `[narration].script` names, the words file beside the scene, or a file
    /// chosen for this one job.
    public enum Source: Equatable, Sendable {
        case narration(String)
        case words
        case chosen(String)

        /// How the prompt names it.
        public var named: String {
            switch self {
            case .narration(let name): return "the scene's script, `\(name)`"
            case .words: return "the scene's narration, as its words file holds it"
            case .chosen(let name): return "the script `\(name)`, chosen for this job and not the scene's narration"
            }
        }
    }

    public struct Script: Equatable, Sendable {
        public var text: String
        public var source: Source

        public init(text: String, source: Source) {
            self.text = text
            self.source = source
        }
    }

    /// The scene's script as it stands: the text `[narration].script` names, read beside the scene, else the words
    /// file's lines; nil where the scene has neither, which is when a file is asked for. A `[narration].script`
    /// that names a file that is not there is an error, as `liven transcribe` makes it one.
    public static func script(for scene: URL) throws -> Script? {
        if let path = try NarrationSettings.read(scene: scene)?.script {
            let url = scene.deletingLastPathComponent().appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.script` names \(path), which is not there") }
            return Script(text: try String(contentsOf: url, encoding: .utf8), source: .narration(path))
        }
        let words = FolderExport.wordsFile(for: scene)
        guard FileManager.default.fileExists(atPath: words.path) else { return nil }
        let lines = try NarrationWords.read(words).lines().map(\.text).filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        return Script(text: lines.joined(separator: "\n"), source: .words)
    }

    /// A file chosen for the job, read as a script attached to the prompt is: as text. Nothing of the scene is
    /// changed by it.
    public static func script(chosen file: URL) throws -> Script {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else {
            throw LivenError("\(file.lastPathComponent) can’t be read as a script: a script is a text file.")
        }
        return Script(text: text, source: .chosen(file.lastPathComponent))
    }

    /// The prepared prompt: the script's text, the three parts of the cast the list is checked against, the two
    /// halves of the job with the user's confirmation between them, and the rule that the scene file is not changed.
    public static func prompt(_ script: Script) -> String {
        """
        Make the cast for a script. This message holds the script and asks only for a list; the drawing comes after I confirm it.

        The script is \(script.source.named). Read it and list the things it names that a scene of it would show: the objects, the people and the animals, one line each, named as a member of the cast is named (lowercase words joined by hyphens). Mark each as already in the cast or missing. The cast as it stands is listed with this message in its three parts, Internal Cast, External Cast and Built-In Cast; a thing one of them has by name or plainly as another name is in the cast, say which part, and anything else is missing. Draw nothing yet, and change nothing: answer with the list and stop.

        When I confirm the list, or confirm it with changes, make each missing member as its own cast member beside the scene, in `props/`, one at a time: draw it alone on the ground of the scene's manner, and on each where the manner has a day and a night, look at it, fix it, and finish it before the next is begun. Never change the scene's own file in this job; the members go beside it, and I will use them in the scene myself.

        The script:

        \(script.text.trimmingCharacters(in: .whitespacesAndNewlines))
        """
    }
}
