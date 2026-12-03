// A movie's shots on the Score's ruler: each shot's stretch of the video, each scene's over its run of shots, the
// markers the ruler shows less the shots' own (the engine writes every shot's name into the scene's beats, and a
// shot's marker is its own kind), and
// what a shot's marker dropped on a word writes. A shot has no time to type: its start is the words its `cue` quotes
// or the `length` it adds, so its marker moves only onto a word, and the first shot's not at all.

import Foundation
import LivenKit

public enum TimelineShots {
    /// One shot's stretch of the video, as the ruler draws it.
    public struct Stretch: Equatable {
        public var name: String
        /// Its place among the shots, from 1.
        public var number: Int
        public var kind: Shots.Kind
        /// Where it starts and ends, in the video's seconds.
        public var start: Double
        public var end: Double

        /// What its tag says: "2 hello · camera".
        public var label: String { "\(number) \(name) · \(kind.rawValue)" }
    }

    /// The shots' stretches, in order; none for a scene with no shots.
    public static func stretches(of shots: Shots?) -> [Stretch] {
        (shots?.shots ?? []).map { Stretch(name: $0.name, number: $0.number, kind: $0.kind, start: $0.start, end: $0.end) }
    }

    /// One scene's stretch of the video, as the band over the shots' draws it: from its first shot's start to its
    /// last shot's end.
    public struct SceneStretch: Equatable {
        public var name: String
        public var note: String?
        public var start: Double
        public var end: Double

        public init(name: String, note: String? = nil, start: Double, end: Double) {
            self.name = name
            self.note = note
            self.start = start
            self.end = end
        }
    }

    /// The scenes' stretches, in shot order; none for a movie with shots with no scenes or a scene with no shots. The
    /// shots before the first scene stand under no scene's stretch.
    public static func scenes(of shots: Shots?) -> [SceneStretch] {
        guard let shots else { return [] }
        return shots.scenes.map { s in
            SceneStretch(name: s.name, note: s.note, start: shots.shots[s.shots.lowerBound].start,
                         end: shots.shots[s.shots.upperBound - 1].end)
        }
    }

    /// The beats the ruler shows as markers: the scene's, less the shots' names, which the engine put among them.
    public static func beats(_ beats: [SceneSchedule.Beat], without shots: Shots?) -> [SceneSchedule.Beat] {
        guard let shots else { return beats }
        let names = Set(shots.shots.map(\.name))
        return beats.filter { !names.contains($0.name) }
    }

    static func address(_ shot: String) -> SceneFile.Address { SceneFile.Address([.key("shot"), .key(shot)]) }

    /// Why the marker of the shot `name` does not drag: it is the first shot, which starts at 0. Nil for any other.
    public static func held(_ shot: String, in file: SceneFile) -> Placing.Refusal? {
        guard file.keys(at: "shot")?.first == shot else { return nil }
        return Placing.Refusal(message: "The first shot starts at 0.")
    }

    /// What a shot's marker dragged to `time` writes: a cue of the word under that time, wherever the pointer is,
    /// since a shot starts on a word; and why it writes nothing where the scene has no words, the time is between
    /// two words, or the shot is the first.
    public static func drop(_ shot: String, at time: Double, lane: NarrationLane?, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = held(shot, in: file) { return .failure(refusal) }
        guard let lane else {
            return .failure(Placing.Refusal(message: "A shot starts on a word of the Sound channel, and this movie has no words yet"))
        }
        guard let word = lane.word(at: time) else {
            return .failure(Placing.Refusal(message: "Drop a shot's marker on a word of the Sound channel"))
        }
        return cue(shot, onto: word, lane: lane, in: file)
    }

    /// Cue Shot on Word: the shot's marker dropped on word `word` of the lane. Its `cue` quotes the fewest words that
    /// say the word once, with `on` or `nth` where the quote needs one and neither where it does not; its `edge` is
    /// kept; and a `length` it had is taken out, since a shot that starts on its words adds no time of its own, but
    /// for a silent shot, cued on a word's end, whose `length` is kept.
    public static func cue(_ shot: String, onto word: Int, lane: NarrationLane, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let at = address(shot)
        guard file.value(at: at) is [String: Any] else { return .failure(Placing.Refusal(message: "The file has no shot `\(shot)`")) }
        if let refusal = held(shot, in: file) { return .failure(refusal) }
        guard lane.words.indices.contains(word) else { return .failure(Placing.Refusal(message: "There is no word there")) }
        guard let quote = lane.quote(of: word) else {
            return .failure(Placing.Refusal(message: "“\(lane.words[word].text)” has no letters or digits for a shot to quote"))
        }
        return .success(cueEdit(shot, quote: quote, in: file))
    }

    /// What a shot's quote writes: its `cue`, with `on` and `nth` where the quote has them and neither where it does
    /// not, its `edge` kept and a `length` taken out, but a silent shot's, whose `edge` is `"end"`.
    public static func cueEdit(_ shot: String, quote: (cue: String, on: String?, nth: Int?), in file: SceneFile) -> Edit {
        let at = address(shot)
        return Edit("Cue Shot on Word", needs: [at]) { file in
            try file.set(quote.cue, at: at + "cue")
            for (key, value) in [("on", quote.on as Any?), ("nth", quote.nth as Any?)] {
                if let value {
                    try file.set(value, at: at + key)
                } else if file.value(at: at + key) != nil {
                    try file.remove(at: at + key)
                }
            }
            let silent = file.value(at: at + "edge") as? String == "end"
            if !silent, file.value(at: at + "length") != nil { try file.remove(at: at + "length") }
        }
    }
}
