// The Script's word menu: what a click on its words offers where they were heard from a take. A word fixed one for
// one is kept as a correction and an added or cut word is a rewrite, and either guess can be wrong, so the menu
// overrules it: Mark as Rewritten on words the take is taken to say, The Take Says This on words marked rewritten,
// each one write of the words file with the times kept. Play This Stretch plays the take across the same words, the
// check a person can make by ear.
//
// The words are the narration words of the selection where the click is inside it, else of the word under the click;
// a click on a word marked rewritten takes in the whole run it belongs to.

import Foundation
import LivenKit
import Underling

public enum ScriptWordMenu {
    public static let markRewrittenTitle = "Mark as Rewritten"
    public static let takeSaysThisTitle = "The Take Says This"
    public static let playStretchTitle = "Play This Stretch"

    /// What the menu offers for a stretch of the narration's words.
    public struct Offer: Equatable {
        /// The narration words the items act on.
        public let words: ClosedRange<Int>
        /// Mark as Rewritten, where any of the words is not marked.
        public let markRewritten: NarrationEdit?
        /// The Take Says This, where any of the words is marked.
        public let takeSaysThis: NarrationEdit?
        /// The stretch's times in the take: its first word's start and its last word's end.
        public let start: Double
        public let end: Double
    }

    /// What a click at `character` of the Script offers, with `selection` the Script's selection: nil where the
    /// words were not heard from a take, or the click stands for no narration word.
    public static func offer(at character: Int, selection: NSRange, place: ScriptPlace) -> Offer? {
        guard let narration = place.narration, !narration.estimated, !narration.words.isEmpty else { return nil }
        let words = narration.words
        let range: ClosedRange<Int>
        if selection.length > 0, character >= selection.location, character <= NSMaxRange(selection) {
            let touched = place.places.words.indices
                .filter { NSIntersectionRange(place.places.words[$0].range, selection).length > 0 }
                .compactMap(place.narrationWord(ofScriptWord:))
            guard let first = touched.min(), let last = touched.max() else { return nil }
            range = first...last
        } else {
            guard let s = place.scriptWord(atCaret: character), let w = place.narrationWord(ofScriptWord: s),
                  words.indices.contains(w) else { return nil }
            if words[w].estimated {
                var first = w, last = w
                while first > 0 && words[first - 1].estimated { first -= 1 }
                while last + 1 < words.count && words[last + 1].estimated { last += 1 }
                range = first...last
            } else {
                range = w...w
            }
        }
        let marked = range.contains { words[$0].estimated }, unmarked = range.contains { !words[$0].estimated }
        return Offer(words: range,
                     markRewritten: unmarked ? .rewritten(range) : nil,
                     takeSaysThis: marked ? .taken(range) : nil,
                     start: words[range.lowerBound].start,
                     end: max(words[range.lowerBound].start, words[range.upperBound].end))
    }

    /// The frames Play This Stretch holds Play inside: the stretch's times carried from the take to the video.
    public static func frames(of offer: Offer, map: TakeMap, timeline: Timeline) -> ClosedRange<Int> {
        ShotFrames.range(start: map.video(take: offer.start), end: map.video(takeEnd: offer.end), in: timeline)
    }
}
