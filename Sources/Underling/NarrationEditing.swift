// A narration's words corrected one change at a time, as Phraso corrects them: a word's text set, a heard word
// confirmed, a word taken out, or a word put in between two, which takes the pause between its neighbors or, where they
// abut, the second half of the word before, so no other word moves. Setting a word's text confirms it, since a person
// has now read it; a word left with no text is taken out. A run of words may be marked as rewritten after the take, or
// its mark cleared because the take says them after all, their times kept either way. Each change is one step for
// whoever keeps the file.
import Foundation

/// One change to a narration's words, by each word's place in them.
public enum NarrationEdit: Equatable, Sendable {
    /// A word's text, as typed; a word left empty is taken out.
    case text(Int, String)
    /// A heard word confirmed as it is.
    case confirm(Int)
    /// A word taken out; the words either side keep their times.
    case remove(Int)
    /// A word put in before the word at this place, or after the last where it is the count, with its text.
    case insert(Int, String)
    /// The words at these places marked `estimated`: rewritten after the take, which wants recording again. Their
    /// times are kept, since they are the best there are.
    case rewritten(ClosedRange<Int>)
    /// The `estimated` mark cleared on the words at these places: the take says them. Their times are kept.
    case taken(ClosedRange<Int>)

    /// What the change is called on the Edit menu.
    public var name: String {
        switch self {
        case .text(_, let s): s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Delete Word" : "Correct Word"
        case .confirm: "Confirm Word"
        case .remove: "Delete Word"
        case .insert: "Insert Word"
        case .rewritten: "Mark as Rewritten"
        case .taken: "The Take Says This"
        }
    }

    /// The word that takes the keyboard once the word at `i` of `count` is taken out by Delete: the one after it, or
    /// the one before where it was the last; none where it was the only word.
    public static func focusAfterRemoving(_ i: Int, count: Int) -> Int? {
        count > 1 ? min(i, count - 2) : nil
    }
}

extension Narration {
    /// The words with `edit` made, or nil where it changes nothing or names no word.
    public func applying(_ edit: NarrationEdit) -> Narration? {
        var out = self
        switch edit {
        case .text(let i, let typed):
            guard words.indices.contains(i) else { return nil }
            let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { return applying(.remove(i)) }
            guard text != words[i].text || words[i].heard else { return nil }
            out.words[i].text = text
            out.words[i].heard = false
        case .confirm(let i):
            guard words.indices.contains(i), words[i].heard else { return nil }
            out.words[i].heard = false
        case .remove(let i):
            guard words.indices.contains(i) else { return nil }
            out.words.remove(at: i)
        case .insert(let i, let typed):
            let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (0...words.count).contains(i), !text.isEmpty else { return nil }
            out.insertWord(text, at: i)
        case .rewritten(let places), .taken(let places):
            let mark: Bool
            if case .rewritten = edit { mark = true } else { mark = false }
            guard words.indices.contains(places.lowerBound), words.indices.contains(places.upperBound),
                  places.contains(where: { words[$0].estimated != mark }) else { return nil }
            for i in places { out.words[i].estimated = mark }
        }
        return out
    }

    /// Puts `text` in before word `i`. It takes the pause between its neighbors, or when they abut the second half of
    /// the word before, whose end moves to the middle. At the ends it takes up to half a second before the first word
    /// or after the last, within the take's length.
    private mutating func insertWord(_ text: String, at i: Int) {
        let w = words
        let limit = max(duration, w.last?.end ?? 0)
        var start: Double, end: Double
        if i > 0, i < w.count, w[i].start > w[i - 1].end {
            (start, end) = (w[i - 1].end, w[i].start)
        } else if i == 0, let first = w.first, first.start > 0 {
            (start, end) = (max(0, first.start - 0.5), first.start)
        } else if i == w.count, let last = w.last, last.end < limit {
            (start, end) = (last.end, min(limit, last.end + 0.5))
        } else if i > 0 {
            // Abutting, or the last word runs to the end: halve the word before.
            let mid = (w[i - 1].start + w[i - 1].end) / 2
            (start, end) = (mid, w[i - 1].end)
            words[i - 1].end = mid
        } else if let first = w.first {
            // The first word starts at zero: take its first half.
            let mid = (first.start + first.end) / 2
            (start, end) = (first.start, mid)
            words[0].start = mid
        } else {
            (start, end) = (0, min(0.5, max(limit, 0.5)))
        }
        words.insert(Word(text, start, end), at: i)
    }
}
