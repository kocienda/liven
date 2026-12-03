// The timeline's narration lane, under the ruler's band: the take's waveform and each word of the narration at its
// time, read from the words file beside the scene, with each beat that quotes the narration tied to the word it lands
// on. A beat dragged on the ruler snaps to the words' starts; carried down onto a word on the lane, it is written as a
// cue of that word,
// quoting as few words as say it once (`cue`, with `on` for a word inside the quote, or `nth` where no short quote is
// said once); a cued beat dropped on no word stays as it was, since its time is its word's. The words stand at the
// video's times, which in a movie with shots whose shots add time are later than the take's (`TakeMap`), and each shot that
// starts on a cue is tied to its word as a cued beat is.
import Foundation
import LivenKit
import Underling

public struct NarrationLane: Equatable {
    /// The lane's height on the timeline.
    public static let height = 30.0

    /// One word on the lane: its text, its time and whether it was heard and not confirmed.
    public struct Word: Equatable {
        public var text: String
        public var start: Double
        public var end: Double
        public var heard: Bool
    }

    /// A beat that quotes the narration, by name, the place of the word it lands on, and whether on the word's end,
    /// as `edge = "end"` says, rather than its start; or a shot that starts on a cue, by its name, marked `shot`.
    public struct Tie: Equatable {
        public var beat: String
        public var word: Int
        public var atEnd: Bool
        public var shot: Bool

        public init(beat: String, word: Int, atEnd: Bool = false, shot: Bool = false) {
            self.beat = beat
            self.word = word
            self.atEnd = atEnd
            self.shot = shot
        }
    }

    public let words: [Word]
    public let ties: [Tie]
    /// The take whose waveform the lane draws, where the words were heard in one and it is there.
    public let take: URL?

    public init(words: [Word], ties: [Tie], take: URL?) {
        self.words = words
        self.ties = ties
        self.take = take
    }

    /// The lane of the scene at `scene`, whose text is `file`'s: nil where it has no words file that reads. Each
    /// word stands at the video's time `map` gives its take's.
    public static func read(scene: URL, file: SceneFile?, map: TakeMap = TakeMap(nil)) -> NarrationLane? {
        let block = NarrationBlock.read(scene: scene, sceneText: file?.text)
        guard let narration = block.narration else { return nil }
        let marks = NarrationBlock.beats(on: narration, sceneText: file?.text)
        var ties = marks.flatMap { word, beats in
            beats.map { name in
                let edge = (file?.value(at: TimelineBeats.address(name)) as? [String: Any])?["edge"] as? String
                return Tie(beat: name, word: word, atEnd: edge == "end")
            }
        }
        // Each shot that starts on a cue, tied to the word it lands on; a cue that lands nowhere makes no tie.
        let spoken = NarrationWords(words: narration.words.map { NarrationWords.Word($0.text, $0.start, $0.end) })
        for name in file?.keys(at: "shot") ?? [] {
            guard let shot = file?.value(at: TimelineShots.address(name)) as? [String: Any], shot["cue"] != nil else { continue }
            let cue = shot.filter { ["cue", "on", "edge", "nth"].contains($0.key) }
            guard let word = try? spoken.landing(ofBeat: name, cue: cue) else { continue }
            ties.append(Tie(beat: name, word: word, atEnd: cue["edge"] as? String == "end", shot: true))
        }
        ties.sort { ($0.word, $0.beat) < ($1.word, $1.beat) }
        let words = narration.words.map {
            // A word ends before time a shot adds at its end, and never before it starts.
            Word(text: $0.text, start: map.video(take: $0.start), end: max(map.video(take: $0.start), map.video(takeEnd: $0.end)), heard: $0.heard)
        }
        return NarrationLane(words: words,
                             ties: ties, take: block.take)
    }

    /// The times a beat's drag snaps to: each word's start.
    public var targets: [Double] { words.map(\.start) }

    /// The time a tie stands at: its word's start, or its end for a beat that lands on the end, where the beat's
    /// marker is on the ruler.
    public func time(of tie: Tie) -> Double? {
        guard words.indices.contains(tie.word) else { return nil }
        return tie.atEnd ? words[tie.word].end : words[tie.word].start
    }

    /// The word a time falls on: the last whose span holds it, or nil between words and past them.
    public func word(at time: Double) -> Int? {
        words.indices.last { words[$0].start <= time && time <= words[$0].end }
    }

    /// The word a beat's drag is over: the one at `time` while the pointer is on the lane, else none.
    public func target(at time: Double, onLane: Bool) -> Int? {
        onLane ? word(at: time) : nil
    }

    /// What a beat's drag to `time` writes: carried onto a word on the lane, a cue of that word; anywhere else, Move
    /// Beat, which leaves a cued beat as it was.
    public func drop(_ name: String, at time: Double, onLane: Bool, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let i = target(at: time, onLane: onLane) { return cue(name, onto: i, in: file) }
        return TimelineBeats.move(name, to: time, in: file)
    }

    // MARK: Cueing

    /// Whether the beat `name` is written as a cue.
    public static func isCued(_ name: String, in file: SceneFile) -> Bool {
        file.value(at: TimelineBeats.address(name)) is [String: Any]
    }

    /// The edit a beat dropped on word `i` makes: the beat written as a cue of it, keeping a cued beat's `edge`.
    public func cue(_ name: String, onto i: Int, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard words.indices.contains(i) else { return .failure(Placing.Refusal(message: "There is no word there")) }
        guard let quote = quote(of: i) else {
            return .failure(Placing.Refusal(message: "“\(words[i].text)” has no letters or digits for a marker to quote"))
        }
        return .success(Self.cueEdit(name, quote: quote, in: file))
    }

    /// What a beat's quote writes: the beat as a cue table of it, keeping a cued beat's `edge`.
    public static func cueEdit(_ name: String, quote: (cue: String, on: String?, nth: Int?), in file: SceneFile) -> Edit {
        let edge = (file.value(at: TimelineBeats.address(name)) as? [String: Any])?["edge"] as? String
        var pairs: [(String, Any)] = [("cue", quote.cue)]
        if let on = quote.on { pairs.append(("on", on)) }
        if let edge { pairs.append(("edge", edge)) }
        if let nth = quote.nth { pairs.append(("nth", nth)) }
        let address = TimelineBeats.address(name)
        let named = isCued(name, in: file) ? "Cue Marker" : "Cue Marker on Word"
        return Edit(named, needs: [address]) { file in try file.set(pairs, at: address) }
    }

    /// The fewest words around word `i` the narration says once: the word alone, then two words, then three and
    /// four, starting at the word and then reaching back; `on` names the word where the quote does not start with it.
    /// Where no such quote is said once, the word with the `nth` of its places. Nil for a word with no letter or digit.
    public func quote(of i: Int) -> (cue: String, on: String?, nth: Int?)? {
        // The word as `on` writes it: its compared parts, joined by a hyphen where a hyphen or a dash divides it.
        let parts = NarrationWords.comparableParts(words[i].text)
        guard !parts.isEmpty else { return nil }
        let narration = NarrationWords(words: words.map { NarrationWords.Word($0.text, $0.start, $0.end) })
        for length in 1...4 {
            for first in stride(from: i, through: max(0, i - length + 1), by: -1) where first + length <= words.count {
                let range = first..<(first + length)
                guard range.allSatisfy({ !NarrationWords.comparableParts(words[$0].text).isEmpty }) else { continue }
                let text = range.map { Self.bare(words[$0].text) }.joined(separator: " ")
                // `on` reads the first place in the quote the word is said, which the landing below checks is this one.
                let on = first == i ? nil : parts.joined(separator: "-")
                var cue: [String: Any] = ["cue": text]
                if let on { cue["on"] = on }
                guard narration.find(text).count == 1, (try? narration.landing(ofBeat: "b", cue: cue)) == i else { continue }
                return (text, on, nil)
            }
        }
        let matches = narration.find(words[i].text)
        guard let k = matches.firstIndex(where: { $0.words.contains(i) }) else { return nil }
        return (Self.bare(words[i].text), nil, k + 1)
    }

    /// A word as a quote writes it: without the punctuation at its ends, which the cue does not compare.
    static func bare(_ word: String) -> String {
        let trimmed = word.trimmingCharacters(in: .punctuationCharacters.union(.symbols).union(.whitespaces))
        return trimmed.isEmpty ? word : trimmed
    }
}
