// The words selected in the narration, a run of them from the word first pressed to the word the press reached, in the
// block or the lane alike. It is kept beside the canvas's selection, never in place of it, so a shape and a phrase can
// both be selected at once. A click takes one word and Shift-click or a drag reaches from the first to another; a
// click on a word puts the playhead on its start. The run is the words' places, so a correction that leaves the count
// keeps it and one that takes words out past its end lets it go.
import Foundation
import LivenKit
import Underling

public struct WordSelection: Equatable {
    /// The word the selection started at, and the word it reaches to.
    public private(set) var anchor: Int?
    public private(set) var head: Int?

    public init() {}

    public var isEmpty: Bool { anchor == nil }

    /// The words selected, in reading order.
    public var range: ClosedRange<Int>? {
        guard let anchor, let head else { return nil }
        return min(anchor, head)...max(anchor, head)
    }

    /// A press on word `i`: without Shift it alone is selected; with Shift the selection reaches from its first word
    /// to `i`.
    public mutating func press(_ i: Int, shift: Bool) {
        if shift, anchor != nil { head = i } else { anchor = i; head = i }
    }

    /// A drag from the pressed word reaching word `i`.
    public mutating func drag(to i: Int) {
        guard anchor != nil else { return press(i, shift: false) }
        head = i
    }

    public mutating func clear() { self = WordSelection() }

    /// The selection against words read again: kept while every word it holds is still there.
    public mutating func resolve(count: Int) {
        if let range, range.upperBound >= count { clear() }
    }

    /// The selected words as the narration says them, one space between each.
    public func phrase(in narration: Narration) -> String? {
        guard let range, range.upperBound < narration.words.count else { return nil }
        return range.map { narration.words[$0].text }.joined(separator: " ")
    }

    /// The frame a click on word `i` puts the playhead on: the first frame at or after the word's start, in the
    /// video's time `map` gives the take's.
    public static func playhead(onWord i: Int, of narration: Narration, in timeline: Timeline, map: TakeMap = TakeMap(nil)) -> Int? {
        guard narration.words.indices.contains(i) else { return nil }
        return timeline.clamp(Int((map.video(take: narration.words[i].start) * timeline.fps - 1e-9).rounded(.up)))
    }
}
