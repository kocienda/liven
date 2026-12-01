// The Script's cast annotations as they are typed: each problem `CastForScript.annotations` finds put on the line it
// names, counted as the ruler counts lines, and the cast's names completed inside a `cast:` or `not cast:` comment.

import Foundation
import Underling

public enum ScriptAnnotating {
    /// Line `line` of a text, counted from 1 as the ruler counts, without its break; nil past the last line.
    public static func range(ofLine line: Int, in text: String) -> NSRange? {
        let starts = Narration.lineStarts(of: text)
        guard line >= 1, line <= starts.count else { return nil }
        let string = text as NSString
        let start = starts[line - 1]
        var end = line < starts.count ? starts[line] : string.length
        while end > start, let c = Unicode.Scalar(string.character(at: end - 1)), CharacterSet.newlines.contains(c) { end -= 1 }
        return NSRange(location: start, length: end - start)
    }

    /// Each problem with the text's annotations as a range and its words; none where the annotations read cleanly.
    public static func problems(in text: String, cast: CastList) -> [(range: NSRange, text: String)] {
        do {
            _ = try CastForScript.annotations(in: text, cast: cast)
            return []
        } catch let found as CastForScript.AnnotationProblems {
            return found.problems.compactMap { problem in range(ofLine: problem.line, in: text).map { ($0, problem.text) } }
        } catch {
            return []
        }
    }

    /// The name being typed at `caret` inside a `cast:` or `not cast:` comment: the run of name characters before the
    /// caret, its range and the query it is; nil where the caret is in no such comment's list.
    public static func castToken(in text: String, caret: Int, comments: [NSRange],
                                 isName: (unichar) -> Bool) -> (range: NSRange, query: String)? {
        let string = text as NSString
        guard let comment = comments.first(where: { caret > $0.location + 4 && caret <= NSMaxRange($0) }) else { return nil }
        // The comment's body before the caret, past its `<!--`.
        let bodyStart = comment.location + 4
        let before = string.substring(with: NSRange(location: bodyStart, length: caret - bodyStart))
        let leading = before.drop { $0.isWhitespace }
        guard let colon = leading.firstIndex(of: ":") else { return nil }
        let word = leading[..<colon]
        guard word == "cast" || word == "not cast" else { return nil }
        // A note after `=` names no member, and the closing `-->` ends the list.
        let list = leading[leading.index(after: colon)...]
        guard !list.contains("="), !list.contains("-->") else { return nil }
        var start = caret
        while start > bodyStart, isName(string.character(at: start - 1)) { start -= 1 }
        let range = NSRange(location: start, length: caret - start)
        return (range, string.substring(with: range))
    }
}
