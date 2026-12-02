// A breakdown's shots in the Script. Each shot has a head drawn above the line of its first word, at that word, and
// never as a character of the file. A shot with no words of its own, one that adds its own time, stands just before
// the head of the next shot that has words, or after the last line where none follows. The heads keep the
// breakdown's order, so heads at one place stack as the shots run.
//
// The Script's places are characters, and a shot's start is a word of the narration: these are the turns between
// the two for New Shot Here, which splits the shot holding the caret's word on that word, and for a head dragged to
// a character, which cues the shot on the word that character stands for.

import Foundation
import LivenKit

public enum ScriptHeads {
    public struct Head: Equatable {
        /// The character of the script the head stands above.
        public var location: Int
        /// The shot as the Breakdown list shows it.
        public var row: BreakdownList.Row
        /// Whether it stands where the next shot's words start, having none of its own.
        public var beforeNext: Bool
    }

    /// One head for each shot of the breakdown, in its order, at its first word's place in the script.
    public static func heads(breakdown: Breakdown, rows: [BreakdownList.Row], place: ScriptPlace, textLength: Int) -> [Head] {
        let byName = Dictionary(rows.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        let own: [Int?] = breakdown.shots.map { place.range(ofShot: $0.name)?.location }
        return breakdown.shots.indices.compactMap { k in
            guard let row = byName[breakdown.shots[k].name] else { return nil }
            if let location = own[k] { return Head(location: location, row: row, beforeNext: false) }
            let next = own[(k + 1)...].lazy.compactMap { $0 }.first
            return Head(location: next ?? textLength, row: row, beforeNext: true)
        }
    }

    /// The narration word a character of the script stands for: its spoken word's, or the next spoken word's.
    public static func narrationWord(atCharacter character: Int, place: ScriptPlace) -> Int? {
        place.scriptWord(atCaret: character).flatMap(place.narrationWord(ofScriptWord:))
    }

    /// The shot whose words hold narration word `word`.
    public static func shot(holding word: Int, in breakdown: Breakdown) -> Breakdown.Shot? {
        breakdown.shots.first { $0.words?.contains(word) ?? false }
    }

    /// New Shot Here: the shot holding the caret's word split on that word, the new shot cued there. Refused where
    /// the caret stands for no word, or for a shot's first word, which a shot starts on already.
    public static func split(atCharacter character: Int, place: ScriptPlace, lane: NarrationLane?,
                             in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        guard let lane, let breakdown = place.breakdown else {
            return .failure(Placing.Refusal(message: "A shot is made at a word of the script, and this movie has no words yet"))
        }
        guard let word = narrationWord(atCharacter: character, place: place), let shot = shot(holding: word, in: breakdown) else {
            return .failure(Placing.Refusal(message: "Put the caret on a word of the script that a shot holds"))
        }
        if word == shot.words?.first {
            return .failure(Placing.Refusal(message: "`\(shot.name)` starts on that word already"))
        }
        return BreakdownEditing.split(shot.name, atWord: word, lane: lane, start: shot.start, in: file)
    }

    /// A shot's head dropped on a character of the script: the shot cued on the word that character stands for.
    public static func cue(_ shot: String, atCharacter character: Int, place: ScriptPlace, lane: NarrationLane?,
                           in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = TimelineShots.held(shot, in: file) { return .failure(refusal) }
        guard let lane else {
            return .failure(Placing.Refusal(message: "A shot starts on a word of the script, and this movie has no words yet"))
        }
        guard let word = narrationWord(atCharacter: character, place: place) else {
            return .failure(Placing.Refusal(message: "Drop a shot's head on a word of the script"))
        }
        return TimelineShots.cue(shot, onto: word, lane: lane, in: file)
    }
}
