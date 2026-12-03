// A script made from a take: the words heard in it written as prose in paragraphs, so a movie that was given a take
// alone still has a script, the place every later step lives (the Script, its shot comments, its headings and its cast
// comments). The words are written as they were heard, joined by spaces, so the script's spoken words are the take's,
// one for one, and the words file does not change when the script is written; a word heard with no letter or digit in
// it, an `@` or a lone dash, is the one exception, since the script reader joins such a token to the word before. A
// paragraph ends after a sentence that is followed by a pause, or after five sentences, and a long pause or a long run
// of words ends one wherever it falls.
import Foundation
import Underling

public enum TakeScript {
    /// A sentence end followed by a pause at least this long, in seconds, ends the paragraph.
    public static let pause = 0.8
    /// A pause at least this long ends the paragraph mid-sentence.
    public static let longPause = 2.0
    /// A paragraph holds at most this many sentences.
    public static let sentences = 5
    /// And at most this many words, for a take heard with no sentence ends.
    public static let most = 150

    /// The take's words as paragraphs, each a line, a blank line between them, ending in a newline; empty for no
    /// words. A paragraph is never started on a word that would read as markdown rather than speech (a heading, a
    /// rule, a quote, a list item or a table row), so the script's spoken words stay the take's.
    public static func text(_ words: [Narration.Word]) -> String {
        guard !words.isEmpty else { return "" }
        var paragraphs: [[String]] = [[]]
        var sentencesIn = 0
        for (i, word) in words.enumerated() {
            paragraphs[paragraphs.count - 1].append(word.text)
            let ends = endsSentence(word.text)
            if ends { sentencesIn += 1 }
            guard i + 1 < words.count, startsSafely(words[i + 1].text) else { continue }
            let gap = words[i + 1].start - word.end
            let breaks = (ends && (gap >= pause || sentencesIn >= sentences)) || gap >= longPause
                || paragraphs[paragraphs.count - 1].count >= most
            if breaks {
                paragraphs.append([])
                sentencesIn = 0
            }
        }
        return paragraphs.map { $0.joined(separator: " ") }.joined(separator: "\n\n") + "\n"
    }

    /// Whether `script` is the one `text` makes from `words`: a script Liven made from the take and nobody has edited
    /// since. A script whose words were rewritten after the take is not, as one whose breaks or punctuation changed is
    /// not, and neither is one written by hand.
    public static func isMade(_ script: String, from words: [Narration.Word]) -> Bool {
        !words.isEmpty && !words.contains(where: \.estimated) && script == text(words)
    }

    static func endsSentence(_ text: String) -> Bool {
        let closing: Set<Character> = ["\"", "'", "”", "’", ")", "]"]
        guard let mark = text.reversed().first(where: { !closing.contains($0) }) else { return false }
        return ".!?…".contains(mark)
    }

    /// Whether a word may start a line of the script and still be read as a spoken word.
    static func startsSafely(_ text: String) -> Bool {
        guard let first = text.first else { return false }
        if "#>|-*+=_`<~".contains(first) { return false }
        // `1.` or `1)` starts an ordered list item.
        let digits = text.prefix { $0.isNumber }
        if !digits.isEmpty, let after = text.dropFirst(digits.count).first, after == "." || after == ")" { return false }
        return true
    }
}
