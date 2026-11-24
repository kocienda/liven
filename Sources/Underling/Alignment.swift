// A narration from a script: its words given the times a take was heard at, or times estimated from a speaking rate.
//
// Both are pure functions over the words type. With a script and a take, the script's text wins and the take's times are
// kept: the two sequences of words are aligned, word against word, as an edit distance aligns two strings, comparing
// words with case and punctuation ignored. A script word paired with a heard word takes its times, a script word the
// speaker dropped takes a share of the gap between its neighbors, and a heard word the script does not have is kept,
// marked `heard`. With a script alone, each word is given an even share of a minute at the speaking rate, with a pause
// after a comma and a longer one at a sentence's end, and the narration is marked `estimated`.
import Foundation

extension Narration {
    /// What aligning a script with a take gave: the narration, and the words that found no partner.
    public struct Alignment: Equatable, Sendable {
        /// The script's words with the take's times, and the take's words the script does not have.
        public var narration: Narration
        /// Script words the take has no partner for, with the times they were given from the gap they fell in.
        public var unheard: [Word]
        /// Heard words the script has no partner for, kept in the narration and marked `heard`.
        public var unscripted: [Word]
    }

    /// The speaking rate an estimate uses when none is given, in words per minute.
    public static let defaultRate: Double = 150
    /// The pause an estimate leaves after a word that ends with a comma, a semicolon, a colon or a dash.
    public static let commaPause: Double = 0.25
    /// The pause an estimate leaves after a word that ends a sentence.
    public static let sentencePause: Double = 0.45

    /// A word as it is compared: its letters and digits, in lowercase, with everything else dropped.
    public static func comparable(_ word: String) -> String {
        String(String.UnicodeScalarView(word.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }))
    }

    /// The words of a script, split at whitespace and written as the script writes them. A token with no letter or
    /// digit in it, a dash standing alone, is not a word; its punctuation goes to the word before it.
    public static func words(ofScript script: String) -> [String] {
        var words: [String] = []
        for token in script.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            if comparable(token).isEmpty {
                if let last = words.indices.last { words[last] += token }
            } else {
                words.append(token)
            }
        }
        return words
    }

    /// The script's words with the times the take heard them at.
    public static func aligned(script: String, take: Narration) -> Alignment {
        aligned(script: words(ofScript: script), take: take)
    }

    /// The script's words with the times the take heard them at.
    public static func aligned(script: [String], take: Narration) -> Alignment {
        let heard = take.words
        let a = script.map(comparable)
        let b = heard.map { comparable($0.text) }
        let rows = a.count + 1, columns = b.count + 1
        // cost[i][j]: the fewest edits that turn the first i script words into the first j heard words. A word
        // dropped, a word added and a word misheard cost one each.
        var cost = Array(repeating: Array(repeating: 0, count: columns), count: rows)
        for i in 0..<rows { cost[i][0] = i }
        for j in 0..<columns { cost[0][j] = j }
        if rows > 1 && columns > 1 {
            for i in 1..<rows {
                for j in 1..<columns {
                    let pair = cost[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)
                    cost[i][j] = min(pair, cost[i - 1][j] + 1, cost[i][j - 1] + 1)
                }
            }
        }
        // Walked back from the end, a pair preferred wherever it is as cheap as a gap.
        enum Step { case paired(Int, Int), unheard(Int), unscripted(Int) }
        var steps: [Step] = []
        var i = a.count, j = b.count
        while i > 0 || j > 0 {
            if i > 0 && j > 0 && cost[i][j] == cost[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1) {
                steps.append(.paired(i - 1, j - 1))
                i -= 1
                j -= 1
            } else if i > 0 && cost[i][j] == cost[i - 1][j] + 1 {
                steps.append(.unheard(i - 1))
                i -= 1
            } else {
                steps.append(.unscripted(j - 1))
                j -= 1
            }
        }
        steps.reverse()

        var words: [Word] = []
        var timed: [Bool] = []
        var unheardAt: [Int] = []
        var unscripted: [Word] = []
        for step in steps {
            switch step {
            case .paired(let s, let h):
                words.append(Word(script[s], heard[h].start, heard[h].end, break: heard[h].break))
                timed.append(true)
            case .unheard(let s):
                unheardAt.append(words.count)
                words.append(Word(script[s], 0, 0))
                timed.append(false)
            case .unscripted(let h):
                var word = heard[h]
                word.heard = true
                words.append(word)
                unscripted.append(word)
                timed.append(true)
            }
        }
        shareGaps(&words, timed: timed, end: max(take.duration, words.last.map(\.end) ?? 0))
        let narration = Narration(source: take.source, duration: take.duration, locale: take.locale, words: words)
        return Alignment(narration: narration, unheard: unheardAt.map { words[$0] }, unscripted: unscripted)
    }

    /// Gives each run of untimed words a share of the gap between the timed words either side of it, in proportion to
    /// their lengths: from the end of the one before (or the start) to the start of the one after (or `end`).
    static func shareGaps(_ words: inout [Word], timed: [Bool], end: Double) {
        var i = 0
        while i < words.count {
            guard !timed[i] else {
                i += 1
                continue
            }
            var j = i
            while j < words.count && !timed[j] { j += 1 }
            let from = i > 0 ? words[i - 1].end : 0
            let to = max(from, j < words.count ? words[j].start : end)
            let lengths = (i..<j).map { Double(max(comparable(words[$0].text).count, 1)) }
            let total = lengths.reduce(0, +)
            var t = from
            for (k, length) in zip(i..<j, lengths) {
                let share = (to - from) * length / total
                words[k].start = t
                words[k].end = t + share
                t += share
            }
            i = j
        }
    }

    /// The script's words timed at a speaking rate in words per minute, `defaultRate` when the rate is not positive,
    /// each word an even share of a minute, with `commaPause` after a comma, semicolon, colon or dash and
    /// `sentencePause` after a full stop, a question mark or an exclamation mark. The narration is marked `estimated`
    /// and lasts until its last word ends.
    public static func estimated(script: String, rate: Double = defaultRate, source: String,
                                 locale: String = "en-US") -> Narration {
        let perWord = 60 / (rate > 0 ? rate : defaultRate)
        var words: [Word] = []
        var t: Double = 0
        for text in Self.words(ofScript: script) {
            words.append(Word(text, t, t + perWord))
            t += perWord + pause(after: text)
        }
        return Narration(source: source, duration: words.last?.end ?? 0, locale: locale, words: words, estimated: true)
    }

    /// The pause an estimate leaves after a word, read from its last mark, closing quotes and brackets passed over.
    static func pause(after word: String) -> Double {
        let closing: Set<Character> = ["\"", "'", "”", "’", ")", "]", "*", "_"]
        guard let mark = word.reversed().first(where: { !closing.contains($0) }) else { return 0 }
        if ".!?…".contains(mark) { return sentencePause }
        if ",;:—–-".contains(mark) { return commaPause }
        return 0
    }
}
