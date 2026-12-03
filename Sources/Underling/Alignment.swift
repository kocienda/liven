// A narration from a script: its words given the times a take was heard at, or times estimated from a speaking rate.
//
// Both are pure functions over the words type. With a script and a take, the script's text wins and the take's times are
// kept: the two sequences of words are aligned as an edit distance aligns two strings, comparing words with case and
// punctuation ignored and each divided at its hyphens and dashes, so a script's `on-device` pairs with a take's "on" and
// "device". A script word paired with heard words takes their times, from the first's start to the last's end, and
// script words paired with one heard word share its span; a script word the speaker dropped takes a share of the gap
// between its neighbors, and a heard word the script does not have is kept, marked `heard`. With a script alone, each
// word is given an even share of a minute at the speaking rate, with a pause after a comma and a longer one at a
// sentence's end, and the narration is marked `estimated`.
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
        /// For each word of the narration, the place in the script of the word it is, or nil for a heard word the
        /// script does not have.
        public var origins: [Int?]
        /// The runs of script and heard words paired with one another, in the order they are spoken: a script word
        /// heard as one word, as several, or several heard as one, each as places in the script and in the take.
        public var runs: [Run]
    }

    /// Script words and the heard words they were paired with, directly or through each other.
    public struct Run: Equatable, Sendable {
        public var script: [Int]
        public var heard: [Int]
    }

    /// The speaking rate an estimate uses when none is given, in words per minute.
    public static let defaultRate: Double = 150
    /// The pause an estimate leaves after a word that ends with a comma, a semicolon, a colon or a dash.
    public static let commaPause: Double = 0.25
    /// The pause an estimate leaves after a word that ends a sentence.
    public static let sentencePause: Double = 0.45

    /// A word as it is compared: its letters and digits, in lowercase, with everything else dropped. LivenKit's
    /// `NarrationWords.comparable` is the same rule, written again because the engine imports nothing of Underling,
    /// and a test holds the two equal.
    public static func comparable(_ word: String) -> String {
        String(String.UnicodeScalarView(word.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }))
    }

    /// A word as it is compared, divided at each hyphen or dash inside it: `on-device` is `on` and `device`. A part
    /// with no letter or digit is left out, so a word with none gives no parts. An apostrophe or a slash divides
    /// nothing. LivenKit's `NarrationWords.comparableParts` is the same rule, and a test holds the two equal.
    public static func comparableParts(_ word: String) -> [String] {
        word.split(whereSeparator: { $0.unicodeScalars.contains { $0.properties.generalCategory == .dashPunctuation } })
            .map { comparable(String($0)) }.filter { !$0.isEmpty }
    }

    /// The words two lists share, as pairs of places in the first and in the second, each list compared under
    /// `comparable`: the start and the end the two have in common, and between them the longest run of words both say
    /// in order. It is a longest common subsequence at any length, with no size past which it gives up; its memory is
    /// one row of the table for each halving, never the table, and its time the table's at most once per halving.
    ///
    /// Where two pairings are equally long, it takes the one a walk down the full table takes: a shared word is paired
    /// as soon as it is met, and at a word the two do not share the first list's word is passed over before the
    /// second's, so each pair is made on the earliest word of the second list it can, then the earliest of the first.
    public static func pairs(_ a: [String], _ b: [String]) -> [(old: Int, new: Int)] {
        var ids: [String: Int32] = [:]
        func id(_ word: String) -> Int32 {
            let key = comparable(word)
            if let known = ids[key] { return known }
            let next = Int32(ids.count)
            ids[key] = next
            return next
        }
        let x = a.map(id), y = b.map(id)
        var prefix = 0
        while prefix < min(x.count, y.count), x[prefix] == y[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < min(x.count, y.count) - prefix, x[x.count - 1 - suffix] == y[y.count - 1 - suffix] { suffix += 1 }
        var out: [(old: Int, new: Int)] = (0..<prefix).map { ($0, $0) }
        let n = x.count - prefix - suffix, m = y.count - prefix - suffix
        if n > 0, m > 0 {
            var walk = SharedWalk(x: Array(x[prefix..<(prefix + n)]), y: Array(y[prefix..<(prefix + m)]))
            _ = walk.solve(0, n, 0, [Int32](repeating: 0, count: m + 1))
            out += walk.pairs.map { (prefix + $0.0, prefix + $0.1) }
        }
        out += (0..<suffix).map { (x.count - suffix + $0, y.count - suffix + $0) }
        return out
    }

    /// The spoken words of a script, as `spoken(script:)` reads them: headings, table rows, rules, fenced code and
    /// HTML comments left out, the rest split at whitespace and written as the script writes them, without emphasis
    /// marks at a word's ends.
    public static func words(ofScript script: String) -> [String] {
        spoken(script: script).words
    }

    /// The script's words with the times the take heard them at.
    public static func aligned(script: String, take: Narration) -> Alignment {
        aligned(script: words(ofScript: script), take: take)
    }

    /// A word's compared parts with the word each belongs to; a word with no letter or digit is one empty part, so
    /// every word has a place in the alignment.
    static func parts(of texts: [String]) -> (parts: [String], owner: [Int]) {
        var parts: [String] = [], owner: [Int] = []
        for (i, text) in texts.enumerated() {
            let p = comparableParts(text)
            parts += p.isEmpty ? [""] : p
            owner += Array(repeating: i, count: max(p.count, 1))
        }
        return (parts, owner)
    }

    /// The script's words with the times the take heard them at. The words are aligned part against part, each word
    /// divided at its hyphens and dashes; script and heard words linked by a pair of parts, directly or through each
    /// other, form a run, and the run's script words share the span of its heard words in proportion to their lengths.
    public static func aligned(script: [String], take: Narration) -> Alignment {
        let heard = take.words
        let (a, scriptOf) = parts(of: script)
        let (b, heardOf) = parts(of: heard.map(\.text))
        let rows = a.count + 1, columns = b.count + 1
        // cost[i][j]: the fewest edits that turn the first i script parts into the first j heard parts. A part
        // dropped, a part added and a part misheard cost one each.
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

        // The runs: script word s is node s and heard word h is node script.count + h, joined wherever a pair of
        // their parts was made.
        var root = Array(0..<(script.count + heard.count))
        func find(_ n: Int) -> Int {
            var n = n
            while root[n] != n { root[n] = root[root[n]]; n = root[n] }
            return n
        }
        var paired = Set<Int>()
        for case .paired(let p, let q) in steps {
            let s = scriptOf[p], h = script.count + heardOf[q]
            paired.formUnion([s, h])
            root[find(s)] = find(h)
        }
        // A heard word the script has no partner for, said between two heard words of one run, is inside a written
        // word's span: it joins the run rather than standing in the narration out of time order.
        var before: Int?
        for h in heard.indices {
            let node = script.count + h
            if paired.contains(node) { before = node; continue }
            guard let b = before, let after = (h + 1..<heard.count).first(where: { paired.contains(script.count + $0) }),
                  find(b) == find(script.count + after) else { continue }
            paired.insert(node)
            root[find(node)] = find(b)
        }
        var runScript: [Int: [Int]] = [:], runHeard: [Int: [Int]] = [:]
        for s in script.indices where paired.contains(s) { runScript[find(s), default: []].append(s) }
        for h in heard.indices where paired.contains(script.count + h) { runHeard[find(script.count + h), default: []].append(h) }
        // Each paired script word's times and break: the run's span shared among its script words by their lengths,
        // the break of its last heard word on its last script word.
        var spans: [Int: (start: Double, end: Double, break: Bool)] = [:]
        for (run, ss) in runScript {
            let hs = runHeard[run] ?? []
            guard let first = hs.first, let last = hs.last else { continue }
            let from = heard[first].start, to = max(from, heard[last].end)
            let lengths = ss.map { Double(max(comparable(script[$0]).count, 1)) }
            let total = lengths.reduce(0, +)
            var t = from
            for (k, s) in ss.enumerated() {
                let end = k == ss.count - 1 ? to : t + (to - from) * lengths[k] / total
                spans[s] = (t, end, k == ss.count - 1 && heard[last].break)
                t = end
            }
        }

        var words: [Word] = []
        var timed: [Bool] = []
        var unheardAt: [Int] = []
        var unscripted: [Word] = []
        var origins: [Int?] = []
        var placed = Set<Int>()
        for step in steps {
            switch step {
            case .paired(let p, _), .unheard(let p):
                let s = scriptOf[p]
                guard placed.insert(s).inserted else { continue }
                origins.append(s)
                if let span = spans[s] {
                    words.append(Word(script[s], span.start, span.end, break: span.break))
                    timed.append(true)
                } else {
                    unheardAt.append(words.count)
                    words.append(Word(script[s], 0, 0))
                    timed.append(false)
                }
            case .unscripted(let q):
                let h = heardOf[q]
                guard !paired.contains(script.count + h), placed.insert(script.count + h).inserted else { continue }
                var word = heard[h]
                word.heard = true
                words.append(word)
                unscripted.append(word)
                origins.append(nil)
                timed.append(true)
            }
        }
        shareGaps(&words, timed: timed, end: max(take.duration, words.last.map(\.end) ?? 0))
        let narration = Narration(source: take.source, duration: take.duration, locale: take.locale, words: words)
        let runs = runScript.map { Run(script: $0.value, heard: runHeard[$0.key] ?? []) }.sorted { ($0.heard.first ?? 0) < ($1.heard.first ?? 0) }
        return Alignment(narration: narration, unheard: unheardAt.map { words[$0] }, unscripted: unscripted, origins: origins, runs: runs)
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

    /// The words of a script rewritten after a take: the words outside each changed stretch kept with their times and
    /// marks. A stretch that swaps words one for one, each old word heard as one word of `present` whose time is not
    /// estimated, is a correction: each new word takes the start, end and break of the word it replaces, unmarked,
    /// with `heard` cleared as setting a word's text clears it. Any other stretch is a rewrite: its new words timed
    /// across the gap between its heard neighbors, from the end of the word before (or 0) to the start of the word
    /// after (or `duration`), in proportion to their lengths, each marked `estimated`; the old words of the stretch,
    /// heard or not, dropped. The stretches are where the spoken words of `before` and `after` differ, compared as a
    /// cue compares them, and are found in `present` through the runs of `before` aligned against it. A card break on
    /// the last word dropped goes to the last word put in.
    public static func revised(present: Narration, before: String, after: String) -> Narration {
        let old = words(ofScript: before), new = words(ofScript: after)
        let changes = stretches(old, new)
        guard !changes.isEmpty else { return present }
        // The present words each old script word was heard as.
        var heardAs = [[Int]](repeating: [], count: old.count)
        for run in aligned(script: old, take: present).runs {
            for s in run.script { heardAs[s] = run.heard }
        }
        var words: [Word] = []
        var next = 0
        for change in changes {
            // The present words between the last word heard before the stretch and the first heard after it.
            let heardBefore = old[..<change.old.lowerBound].indices.reversed().lazy.compactMap { heardAs[$0].max() }.first
            let heardAfter = old[change.old.upperBound...].indices.lazy.compactMap { heardAs[$0].min() }.first
            let from = max(next, heardBefore.map { $0 + 1 } ?? 0), to = max(from, heardAfter ?? present.words.count)
            words += present.words[next..<from]
            if let corrected = correction(change, present: present, heardAs: heardAs, from: from, to: to, new: new) {
                words += corrected
                next = to
                continue
            }
            let start = words.last?.end ?? 0
            let end = max(start, to < present.words.count ? present.words[to].start : present.duration)
            let lengths = change.new.map { Double(max(comparable(new[$0]).count, 1)) }
            let total = lengths.reduce(0, +)
            var t = start
            for (k, length) in zip(change.new, lengths) {
                let share = total > 0 ? (end - start) * length / total : 0
                words.append(Word(new[k], t, t + share, estimated: true))
                t += share
            }
            if !change.new.isEmpty, to > from, present.words[to - 1].break { words[words.count - 1].break = true }
            next = to
        }
        words += present.words[next...]
        var revised = present
        revised.words = words
        return revised
    }

    /// The words a stretch's new words are as a correction: each the present word its old word was heard as, with the
    /// new text, its times and break kept, `heard` and `estimated` clear. Nil unless the stretch swaps as many words
    /// as it had, every old word heard as exactly the one present word at its place in `from..<to`, none estimated.
    static func correction(_ change: (old: Range<Int>, new: Range<Int>), present: Narration, heardAs: [[Int]],
                           from: Int, to: Int, new: [String]) -> [Word]? {
        guard !change.old.isEmpty, change.old.count == change.new.count, to - from == change.old.count else { return nil }
        var out: [Word] = []
        for (k, (s, n)) in zip(change.old, change.new).enumerated() {
            guard heardAs[s] == [from + k], !present.words[from + k].estimated else { return nil }
            var word = present.words[from + k]
            word.text = new[n]
            word.heard = false
            out.append(word)
        }
        return out
    }

    /// The stretches where two lists of words differ, each as places in the first and in the second: what lies
    /// between the words `pairs` says the two share.
    static func stretches(_ x: [String], _ y: [String]) -> [(old: Range<Int>, new: Range<Int>)] {
        var out: [(old: Range<Int>, new: Range<Int>)] = []
        var a = 0, b = 0
        for (i, j) in pairs(x, y) + [(x.count, y.count)] {
            if i > a || j > b { out.append((a..<i, b..<j)) }
            a = i + 1
            b = j + 1
        }
        return out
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

/// The walk `Narration.pairs` makes over the middle of two lists of word ids, the start and end they share trimmed.
///
/// `B(i, j)` is the length of the longest run `x[i...]` and `y[j...]` share. The walk starts at `(0, 0)`: where
/// `x[i] == y[j]` it pairs them and steps both on; otherwise it steps `i` on while `B(i + 1, j) >= B(i, j + 1)` and `j`
/// on else, which is the walk down the full table. Each step reads only the rows at and below it, so the rows from
/// `a` down are fixed by the row at `b` alone: `solve` is handed that row, works out the row halfway, walks the top
/// half to find the column it leaves it by, then walks the bottom half from there. Every row reaches the right end,
/// where `B` is 0, so no other boundary is needed.
struct SharedWalk {
    let x: [Int32]
    let y: [Int32]
    var pairs: [(Int, Int)] = []

    init(x: [Int32], y: [Int32]) {
        self.x = x
        self.y = y
    }

    /// The row `B(i, c...)` from the row `B(i + 1, c...)` below it, each over the columns `c...y.count`.
    private func row(_ i: Int, _ c: Int, below: [Int32]) -> [Int32] {
        let w = y.count - c + 1
        var cur = [Int32](repeating: 0, count: w)
        let xi = x[i]
        cur.withUnsafeMutableBufferPointer { cur in
            below.withUnsafeBufferPointer { next in
                y.withUnsafeBufferPointer { y in
                    var jj = w - 2
                    while jj >= 0 {
                        cur[jj] = xi == y[c + jj] ? next[jj + 1] + 1 : max(next[jj], cur[jj + 1])
                        jj -= 1
                    }
                }
            }
        }
        return cur
    }

    /// Walks rows `a..<b` from `(a, c)`, given `bottom`, the row `B(b, c...)`, appending the pairs made, and returns
    /// the column the walk reaches row `b` at: the right end where it ran out of `y` first.
    mutating func solve(_ a: Int, _ b: Int, _ c: Int, _ bottom: [Int32]) -> Int {
        if c >= y.count || a >= b { return c }
        let w = y.count - c + 1
        if b - a == 1 || (b - a) * w <= 1 << 16 {
            // Small enough to hold: the rows from `b` up to `a`, then the walk down them.
            var rows = [[Int32]](repeating: [], count: b - a + 1)
            rows[b - a] = bottom
            for i in stride(from: b - 1, through: a, by: -1) { rows[i - a] = row(i, c, below: rows[i - a + 1]) }
            var i = a, j = c
            while i < b, j < y.count {
                if x[i] == y[j] {
                    pairs.append((i, j))
                    i += 1
                    j += 1
                } else if rows[i + 1 - a][j - c] >= rows[i - a][j + 1 - c] {
                    i += 1
                } else {
                    j += 1
                }
            }
            return i < b ? y.count : j
        }
        let mid = (a + b) / 2
        var half = bottom
        for i in stride(from: b - 1, through: mid, by: -1) { half = row(i, c, below: half) }
        let k = solve(a, mid, c, half)
        return solve(mid, b, k, Array(bottom[(k - c)...]))
    }
}
