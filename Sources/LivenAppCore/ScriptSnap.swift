// Where a head dragged in the Script lands: always on the start of a spoken word, since a shot starts on one. The
// start nearest the pointer is the plain answer; a start that opens a sentence pulls harder, and one that opens a
// paragraph harder still, so a drag near either lands there. Within a few points of any start the pointer takes that
// start, so every word stays reachable however near a stronger one stands. The Script measures the distances; these
// are the rules, over the script's text and those distances alone.

import CoreGraphics
import Foundation

public enum ScriptSnap {
    /// How strongly a word's start pulls a dragged head.
    public enum Pull: Equatable, Sendable {
        case word, sentence, paragraph

        /// The points the start reaches past its own place: a start this much farther than the nearest still wins.
        public var points: CGFloat {
            switch self {
            case .word: return 0
            case .sentence: return 14
            case .paragraph: return 28
            }
        }
    }

    /// The distance within which the pointer takes the start it is on, whatever pulls nearby.
    public static let reach: CGFloat = 4

    /// What each spoken word's start is: a paragraph's opening where a blank line, or the text's start, stands before
    /// it; a sentence's where the text before it ends a sentence (`.`, `!`, `?`, past closing quotes, brackets and
    /// emphasis marks) or a line break stands between them; else a word's.
    public static func pulls(text: String, words: [NSRange]) -> [Pull] {
        let s = text as NSString
        return words.indices.map { i in
            let start = words[i].location
            let from = i == 0 ? 0 : NSMaxRange(words[i - 1])
            guard i > 0, from <= start else { return .paragraph }
            let gap = s.substring(with: NSRange(location: from, length: start - from))
            let breaks = gap.filter { $0 == "\n" }.count
            if breaks >= 2 { return .paragraph }
            if breaks == 1 { return .sentence }
            // The last character before the start that is not a space, a closing quote, bracket or emphasis mark.
            var j = start - 1
            let skipped = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"'”’)]*_"))
            while j >= 0, let scalar = UnicodeScalar(s.character(at: j)), skipped.contains(scalar) { j -= 1 }
            guard j >= 0, let scalar = UnicodeScalar(s.character(at: j)) else { return .paragraph }
            return CharacterSet(charactersIn: ".!?").contains(scalar) ? .sentence : .word
        }
    }

    /// The start a pointer lands on among candidates, each a word, its pull and its distance from the pointer in
    /// points: the one within `reach` where there is one, else the one whose distance less its pull is least, the
    /// nearer on a tie. Nil where there are none.
    public static func snap(_ candidates: [(word: Int, pull: Pull, distance: CGFloat)]) -> Int? {
        if let on = candidates.filter({ $0.distance <= reach }).min(by: { $0.distance < $1.distance }) { return on.word }
        return candidates.min { a, b in
            let x = a.distance - a.pull.points, y = b.distance - b.pull.points
            return x != y ? x < y : a.distance < b.distance
        }?.word
    }
}
