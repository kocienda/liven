// Make Breakdown for Script…: one prepared prompt sent in a scene's own conversation, which asks the assistant to
// break a script down into shots, written as `[breakdown]` and one `[shot.<name>]` a shot, each with its kind, its
// note and the words it starts on, to draw nothing, and to stop. The proposal is then in the Breakdown tab to be read
// and edited, which is the confirming step. The script is found as Make Cast for Script… finds it, but a script
// chosen from a panel becomes the scene's narration, since a shot's `cue` quotes the narration. Run on a scene that
// has shots, the prompt asks for the shots to be kept as they stand; with shots selected, for a new proposal for
// their stretch of the script alone.

import Foundation
import LivenKit

public enum BreakdownForScript {
    public static let title = "Make Breakdown for Script…"

    /// What the panel says where a script is chosen.
    public static let choosing = "Choose the script to break down. It becomes the scene's narration."

    /// What is said where the command is asked for while a request runs.
    public static let waiting = "A breakdown is asked for once the request running now has ended."

    /// Why a scene cannot be broken down: it has sprites of its own and no shots, and a breakdown holds every sprite
    /// in a shot. Nil for an empty scene and for one that is a breakdown already.
    public static func refusal(for file: SceneFile) -> String? {
        guard !ShapeList.hasShots(file) else { return nil }
        let root = ShapeList.root
        guard root.count(in: file) > 0 || !root.groups(in: file).isEmpty else { return nil }
        return "This scene has sprites of its own. A breakdown holds every sprite in a shot: make the breakdown in a new scene."
    }

    /// Whether the user is asked how the video is shot: the file does not say `breakdown.shoot`.
    public static func needsShoot(_ file: SceneFile) -> Bool {
        file.value(at: "breakdown.shoot") == nil
    }

    /// The shoot a file says, where it says one the engine reads.
    public static func shoot(in file: SceneFile) -> Breakdown.Shoot? {
        (file.value(at: "breakdown.shoot") as? String).flatMap(Breakdown.Shoot.init(rawValue:))
    }

    /// The prepared prompt. With no rows it asks for the first proposal: the tables, each shot's kind, note and
    /// cue, nothing drawn, the file checked, one line a shot and a stop. With rows it lists the shots as they stand
    /// and asks for them to be kept; with `selected` it names those shots and asks for a new proposal for their
    /// stretch of the script alone. `about` is the video's own line, where the file has one. Each form ends with the
    /// script's text.
    public static func prompt(script: CastForScript.Script, shoot: Breakdown.Shoot, about: String? = nil,
                              rows: [BreakdownList.Row] = [], selected: [String] = []) -> String {
        let how = shoot == .voiceOver
            ? "The video is a voice-over: there is no camera, so every shot is a `scene` or `footage`."
            : "The video is shot to camera: a shot is `camera`, `scene`, `split`, `overlay`, `pip` or `footage`."
        let own = about.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
            .map { "\n\nThis video's own line, which comes before the house rules: \($0)" } ?? ""
        let ending = "Draw nothing: write no `[[shot.<name>.shape]]` and no `[shot.<name>.group.<g>]`. Check the file, then answer with one line a shot, its name, its kind and its note, and stop."
        let text = "The script:\n\n" + script.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rows.isEmpty else {
            return """
            Make the breakdown for a script. This message holds the script and asks only for the shots; the drawing comes after I have read them.

            The script is \(script.source.named). \(how) Write `[breakdown]` with `shoot = "\(shoot.rawValue)"` and one `[shot.<name>]` a shot in the script's order, each with its `kind`, a `note` saying what it shows and, after the first, a `cue` quoting the words it starts on.\(own)

            \(ending)

            \(text)
            """
        }
        let list = rows.map { row -> String in
            var line = "\(row.number). `\(row.name)` (\(row.kind.rawValue))"
            if !row.note.isEmpty { line += ": " + row.note }
            if !row.firstWords.isEmpty { line += "; starts on “\(row.firstWords)”" }
            return line
        }.joined(separator: "\n")
        let names = rows.map(\.name).filter(Set(selected).contains)
        let asked: String
        if names.isEmpty {
            asked = "Keep every shot as it stands, its name, kind, note and cue unchanged, and everything drawn in it, unless I ask otherwise. Propose shots only for a stretch of the script no shot covers as it should, and say which you added."
        } else {
            let named = names.map { "`\($0)`" }.joined(separator: ", ")
            asked = "Propose again for \(names.count == 1 ? "the shot" : "the shots") \(named) alone: break the stretch of the script \(names.count == 1 ? "it covers" : "they cover") down anew, into as many shots as it wants. Keep a shot's name where the shot survives, since its name is what holds what is drawn in it, and keep every other shot as it stands, its name, kind, note and cue unchanged."
        }
        return """
        Make the breakdown for a script again. This message holds the script and the shots as they stand, and asks only for shots.

        The script is \(script.source.named). \(how) The scene has these shots, with `breakdown.shoot = "\(shoot.rawValue)"`:

        \(list)

        \(asked)\(own)

        \(ending)

        \(text)
        """
    }
}
