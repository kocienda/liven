// Make Breakdown for Script…: one prepared prompt sent in a scene's own conversation, which asks the assistant to
// break a script down into shots, written as `[breakdown]` and one `[shot.<name>]` a shot, each with its kind, its
// note and the words it starts on, to draw nothing, and to stop. The proposal is then in the Breakdown tab to be read
// and edited, which is the confirming step. The script is found as Make Cast for Script… finds it, but a script
// chosen from a panel becomes the scene's narration, since a shot's `cue` quotes the narration. Run on a scene that
// has shots, the prompt asks for the shots to be kept as they stand; with shots selected, for a new proposal for
// their stretch of the script alone. Where the script has headings, each heading is proposed as a scene,
// `[scene.<name>]` opening on the first shot under it, and where it has none, shots past about twelve are grouped into
// scenes; a breakdown's scenes are listed and kept as they stand, and a scene is never a comment in the movie file.

import Foundation
import LivenKit
import Underling

public enum BreakdownForScript {
    public static let title = "Make Breakdown for Script…"

    /// What the panel says where a script is chosen.
    public static let choosing = "Choose the script to break down. It becomes the movie's narration."

    /// What is said where the command is asked for while a request runs.
    public static let waiting = "A breakdown is asked for once the request running now has ended."

    /// Why a scene cannot be broken down: it has sprites of its own and no shots, and a breakdown holds every sprite
    /// in a shot. Nil for an empty scene and for one that is a breakdown already.
    public static func refusal(for file: SceneFile) -> String? {
        guard !ShapeList.hasShots(file) else { return nil }
        let root = ShapeList.root
        guard root.count(in: file) > 0 || !root.groups(in: file).isEmpty else { return nil }
        return "This movie has sprites of its own. A breakdown holds every sprite in a shot: make the breakdown in a new movie."
    }

    /// Whether the user is asked how the video is shot: the file does not say `breakdown.shoot`.
    public static func needsShoot(_ file: SceneFile) -> Bool {
        file.value(at: "breakdown.shoot") == nil
    }

    /// The shoot a file says, where it says one the engine reads.
    public static func shoot(in file: SceneFile) -> Breakdown.Shoot? {
        (file.value(at: "breakdown.shoot") as? String).flatMap(Breakdown.Shoot.init(rawValue:))
    }

    /// The most shots a breakdown of a script with no headings holds before its shots are grouped into scenes.
    public static let grouping = 12

    /// What is said wherever scenes are asked for: a section is a table, never a comment.
    static let sectioned = " A scene is only ever a `[scene.<name>]` table: never write a section, a scene's name or a heading as a comment in the movie file."

    /// The prepared prompt. With no rows it asks for the first proposal: the tables, each shot's kind, note and
    /// cue, nothing drawn, the file checked, one line a shot and a stop. With rows it lists the shots as they stand
    /// and asks for them to be kept; with `selected` it names those shots and asks for a new proposal for their
    /// stretch of the script alone. `about` is the video's own line, where the file has one. `scenes` are the
    /// breakdown's scenes, listed and kept; with none, the script's headings are proposed as scenes, and with no headings either the shots are grouped into scenes past `grouping` of them. Each form ends
    /// with the script's text and the sentence that chains it to the next rung.
    public static func prompt(script: CastForScript.Script, shoot: Breakdown.Shoot, about: String? = nil,
                              rows: [BreakdownList.Row] = [], scenes: [BreakdownList.SceneRow] = [], selected: [String] = []) -> String {
        let how = shoot == .voiceOver
            ? Rungs.voiceOver
            : Rungs.toCamera
        let own = about.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
            .map { "\n\nThis video's own line, which comes before the house rules: \($0)" } ?? ""
        let headings = Narration.headings(script: script.text).map(\.title).filter { !$0.isEmpty }
        // A script with no headings has its shots grouped into scenes past `grouping` of them: asked outright once
        // the shots are there, and as a condition of the first proposal.
        let unheaded = scenes.isEmpty && headings.isEmpty
        let maybe = unheaded && rows.isEmpty, grouped = unheaded && rows.count > grouping
        let scened = !unheaded || grouped
        let lines = scened ? "one line a scene, its name and note, before its first shot's line, and one line a shot, its name, its kind and its note"
            : maybe ? "one line a shot, its name, its kind and its note, and where there are scenes, one line a scene, its name and note, before its first shot's line"
            : "one line a shot, its name, its kind and its note"
        let ending = "\(Rungs.drawNothing) Check the file, then answer with \(lines), and stop."
        let group = "group the shots into scenes as a viewer follows them: write one `[scene.<name>]` a group, named as a shot is named, with `from` its first shot and a `note` of a few words saying what it is about."
        var fromHeadings = headings.isEmpty ? "" : "\n\nThe script's headings open its scenes: write one `[scene.<name>]` a heading, named for it as a shot is named, with `from` the first shot under the heading and a `note` that is the heading's words. A shot before the first heading is in no scene. The headings, in order: "
            + headings.map { "“\($0)”" }.joined(separator: ", ") + "." + sectioned
        if maybe {
            fromHeadings = "\n\nThe script has no headings. Where it breaks into more than about \(grouping) shots, \(group) With \(grouping) shots or fewer, write no scene." + sectioned
        } else if grouped {
            fromHeadings = "\n\nThe movie has no scenes and the script no headings, and its \(rows.count) shots want grouping: \(group)" + sectioned
        }
        let text = "The script:\n\n" + script.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pending = ScriptShotComments.pending(in: script.text, shots: Set(rows.map(\.name)))
        let asked = pending.isEmpty ? "" : "\n\n" + ScriptShotComments.fixedList(pending)
        guard !rows.isEmpty else {
            return """
            Make the breakdown for a script. This message holds the script and asks only for the shots; the drawing comes after I have read them.

            The script is \(script.source.named). \(how) Write `[breakdown]` with `shoot = "\(shoot.rawValue)"` and \(Rungs.shots)\(fromHeadings)\(own)\(asked)

            \(ending)

            \(text)

            \(Rungs.chain)
            """
        }
        let list = rows.map { row -> String in
            var line = "\(row.number). `\(row.name)` (\(row.kind.rawValue))"
            if !row.note.isEmpty { line += ": " + row.note }
            if !row.firstWords.isEmpty { line += "; starts on “\(row.firstWords)”" }
            return line
        }.joined(separator: "\n")
        let names = rows.map(\.name).filter(Set(selected).contains)
        var sceneList = ""
        if !scenes.isEmpty {
            sceneList = "\n\nIts scenes, each running from its `from` shot to the shot before the next scene's:\n\n" + scenes.map { scene -> String in
                let first = rows.indices.contains(scene.shots.lowerBound) ? rows[scene.shots.lowerBound].number : scene.shots.lowerBound + 1
                let last = rows.indices.contains(scene.shots.upperBound - 1) ? rows[scene.shots.upperBound - 1].number : scene.shots.upperBound
                return "- `\(scene.name)`, " + (first == last ? "shot \(first)" : "shots \(first)–\(last)") + (scene.note.isEmpty ? "" : ": " + scene.note)
            }.joined(separator: "\n")
        }
        let keepScenes = scenes.isEmpty ? fromHeadings
            : " Keep every scene as it stands, its name and note unchanged; where the shot a scene opens on is replaced, set its `from` to the shot that opens it now."
        let keep: String
        if names.isEmpty {
            keep = "Keep every shot as it stands, its name, kind, note and cue unchanged, and everything drawn in it, unless I ask otherwise. Propose shots only for a stretch of the script no shot covers as it should, and say which you added."
        } else {
            let named = names.map { "`\($0)`" }.joined(separator: ", ")
            keep = "Propose again for \(names.count == 1 ? "the shot" : "the shots") \(named) alone: break the stretch of the script \(names.count == 1 ? "it covers" : "they cover") down anew, into as many shots as it wants. Keep a shot's name where the shot survives, since its name is what holds what is drawn in it, and keep every other shot as it stands, its name, kind, note and cue unchanged."
        }
        return """
        Make the breakdown for a script again. This message holds the script and the shots as they stand, and asks only for shots.

        The script is \(script.source.named). \(how) The movie has these shots, with `breakdown.shoot = "\(shoot.rawValue)"`:

        \(list)\(sceneList)

        \(keep)\(keepScenes)\(own)\(asked)

        \(ending)

        \(text)

        \(Rungs.chain)
        """
    }
}
